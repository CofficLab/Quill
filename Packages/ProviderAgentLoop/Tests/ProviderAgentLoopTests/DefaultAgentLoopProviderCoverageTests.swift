import Combine
import Foundation
import KitAgentTool
import KitLLM
import ProviderConversation
import ProviderLifecycleHooks
import ProviderLLMManager
import ProviderMessage
import ProviderMessageStreaming
import ProviderToolManager
import Testing
@testable import ProviderAgentLoop

/// `DefaultAgentLoopProvider` 的补测：覆盖既有测试没有走到的分支
/// （取消、并发保护、生命周期钩子、模型能力过滤、失败落库、批次续跑等）。
///
/// 全部使用内存替身，不发任何真实 LLM 请求。
@Suite("AgentLoop 回合执行器分支覆盖")
@MainActor
struct DefaultAgentLoopProviderCoverageTests {

    // 消除 KitLLMVendors.ToolCall 与 KitAgentTool.ToolCall 的歧义
    private typealias ToolCall = KitAgentTool.ToolCall

    // MARK: - Test Doubles

    /// 可编排响应序列的供应商（非流式，走 `complete` 路径）。
    @MainActor
    private final class ScriptedProvider: SuperLLMProvider {
        nonisolated let providerID = "scripted"
        nonisolated let providerInfo: LLMProviderInfo

        var responses: [LLMResponse] = []
        var failure: (any Error)?
        var gate: AsyncGate?
        private(set) var receivedRequests: [LLMRequest] = []

        init(
            modelID: String = "scripted-model",
            supportsTools: Bool = true,
            supportsVision: Bool = true,
            responses: [LLMResponse] = []
        ) {
            providerInfo = LLMProviderInfo(
                id: "scripted",
                displayName: "Scripted",
                defaultModel: modelID,
                models: [
                    LLMModelInfo(
                        id: modelID,
                        supportsVision: supportsVision,
                        supportsTools: supportsTools
                    )
                ],
                isLocal: true
            )
            self.responses = responses
        }

        func complete(_ request: LLMRequest) async throws -> LLMResponse {
            receivedRequests.append(request)
            if let gate {
                gate.markEntered()
                await gate.waitForRelease()
            }
            if let failure { throw failure }
            guard !responses.isEmpty else { return LLMResponse(content: "fallback") }
            return responses.removeFirst()
        }
    }

    /// 记录请求的 LLM 管理器替身（不实现流式，走非流式路径）。
    @MainActor
    private final class RecordingLLMManager: LLMManaging {
        private let scripted: ScriptedProvider

        init(provider: ScriptedProvider) {
            self.scripted = provider
        }

        var providerID: String { scripted.providerInfo.id }
        var providerInfo: LLMProviderInfo { scripted.providerInfo }

        func complete(_ request: LLMRequest) async throws -> LLMResponse {
            try await scripted.complete(request)
        }

        func allProviders() -> [any SuperLLMProvider] { [scripted] }
        func provider(id: String) -> (any SuperLLMProvider)? {
            id == scripted.providerInfo.id ? scripted : nil
        }
        var providerCount: Int { 1 }
        func register(_ provider: any SuperLLMProvider) throws {}
        func unregister(id: String) {}
        var selectedProviderID: String? { scripted.providerInfo.id }
        var selectedModel: String? { scripted.providerInfo.defaultModel }
        func models(for providerID: String) -> [String] { scripted.providerInfo.modelIDs }
        func select(providerID: String, model: String?, reason: ModelSelectionReason) {}
    }

    /// 可编程工具。
    private final class ScriptedTool: SuperAgentTool, @unchecked Sendable {
        let name: String
        let risk: CommandRiskLevel
        var result: ToolCallResult
        var executionCount = 0

        init(
            name: String,
            risk: CommandRiskLevel = .safe,
            result: ToolCallResult = ToolCallResult(content: "ok")
        ) {
            self.name = name
            self.risk = risk
            self.result = result
        }

        func description(for language: LanguagePreference) -> String { "Tool \(name)" }
        func inputSchema(for language: LanguagePreference) -> [String: Any] { [:] }
        func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { risk }
        func displayDescription(for arguments: [String: ToolArgument]) -> String { "执行 \(name)" }
        func execute(arguments: [String: ToolArgument]) async throws -> String {
            executionCount += 1
            return result.content
        }
    }

    /// 内存 ToolManager：支持按 toolCallID 预设批次结果。
    @MainActor
    private final class ScriptedToolManager: ToolManagerProviding {
        private var tools: [String: any SuperAgentTool] = [:]
        private var order: [String] = []
        private var observers: [UUID: (ToolManagerEvent) -> Void] = [:]
        /// 按 toolCall.id 覆盖批次结果（优先于策略推导）。
        var batchResults: [String: BatchToolResult] = [:]

        private final class ObserverHandle: ToolManagerObserverHandle {
            private var cancellation: (() -> Void)?
            init(_ cancellation: @escaping () -> Void) { self.cancellation = cancellation }
            func cancel() { cancellation?(); cancellation = nil }
        }

        func register(_ tool: any SuperAgentTool) {
            if tools[tool.name] == nil { order.append(tool.name) }
            tools[tool.name] = tool
        }

        @discardableResult
        func addToolManagerObserver(
            _ callback: @escaping (ToolManagerEvent) -> Void
        ) -> any ToolManagerObserverHandle {
            let id = UUID()
            observers[id] = callback
            return ObserverHandle { [weak self] in self?.observers.removeValue(forKey: id) }
        }

        func allTools() -> [any SuperAgentTool] { order.compactMap { tools[$0] } }
        func add(_ tool: any SuperAgentTool, pluginID: String) { register(tool) }
        func remove(id: String) {
            tools.removeValue(forKey: id)
            order.removeAll { $0 == id }
        }
        func toolsGroupedByPlugin() -> [(pluginID: String, tools: [any SuperAgentTool])] {
            [("test", allTools())]
        }
        func tool(named name: String) -> (any SuperAgentTool)? { tools[name] }
        func displayDescription(for toolCall: ToolCall) -> String? {
            tools[toolCall.name]?.displayDescription(for: [:])
        }
        func riskLevel(for toolCall: ToolCall) -> CommandRiskLevel? {
            tools[toolCall.name]?.permissionRiskLevel(arguments: [:])
        }
        func execute(
            _ toolCall: ToolCall,
            conversationID: UUID,
            turnID: UUID?
        ) async -> ToolCallResult {
            guard let tool = tools[toolCall.name] else {
                return ToolCallResult(content: "unknown tool", isError: true)
            }
            do {
                return try await tool.executeResult(arguments: [:])
            } catch {
                return ToolCallResult(content: String(describing: error), isError: true)
            }
        }
        func executeBatch(
            _ calls: [ToolCall],
            policy: ToolExecutionPolicy,
            conversationID: UUID,
            turnID: UUID?
        ) async -> [BatchToolResult] {
            var results: [BatchToolResult] = []
            for call in calls {
                if let override = batchResults[call.id] {
                    results.append(override)
                    continue
                }
                switch policy {
                case .blockAll:
                    results.append(.blocked(reason: "Tool execution was blocked because this conversation is in Chat mode."))
                case .autoExecute:
                    results.append(.executed(await execute(call, conversationID: conversationID, turnID: turnID)))
                case .requireApprovalForHighRisk:
                    let risk = riskLevel(for: call) ?? .high
                    if risk.requiresPermission {
                        let payload = "{\"toolCallId\":\"approval:\(call.id)\",\"kind\":\"permission\",\"question\":\"需要确认\"}"
                        results.append(.needsUserResponse(payload: payload))
                    } else {
                        results.append(.executed(await execute(call, conversationID: conversationID, turnID: turnID)))
                    }
                }
            }
            for observer in observers.values {
                observer(.batchCompleted(
                    conversationID: conversationID,
                    turnID: turnID,
                    toolCalls: calls,
                    results: results
                ))
            }
            return results
        }
        func toolCalls(for turnID: UUID) async -> [ToolCallRecord] { [] }
        func toolCallResult(for toolCallID: String) async -> ToolCallResult? { nil }
        func deleteToolCalls(for conversationID: UUID) async {}
    }

    /// 内存会话管理器：自动化级别与供应商/模型绑定可控。
    @MainActor
    private final class ScriptedConversationManager: ConversationManaging {
        var conversations: [ConversationSummary] = []
        var selectedConversationID: UUID?
        var currentTitle: String = "No conversation"
        var globalVerbosity: ResponseVerbosity = .standard
        var globalReasoningEffort: ReasoningEffort?
        var globalAutomationLevel: AutomationLevel = .build
        var globalLanguage: ConversationLanguage = .chinese

        @Published var tick = false

        private var automation: [UUID: AutomationLevel] = [:]
        private var providerIDs: [UUID: String] = [:]
        private var modelNames: [UUID: String] = [:]

        func setAutomation(_ level: AutomationLevel, for id: UUID) { automation[id] = level }
        func bind(providerID: String, modelName: String, for id: UUID) {
            providerIDs[id] = providerID
            modelNames[id] = modelName
        }

        func automationLevel(for conversationID: UUID?) -> AutomationLevel {
            guard let conversationID else { return globalAutomationLevel }
            return automation[conversationID] ?? globalAutomationLevel
        }
        func providerID(for conversationID: UUID?) -> String? {
            guard let conversationID else { return nil }
            return providerIDs[conversationID]
        }
        func modelName(for conversationID: UUID?) -> String? {
            guard let conversationID else { return nil }
            return modelNames[conversationID]
        }

        var dataDirectory: URL { URL(fileURLWithPath: "/tmp") }
        func createConversation(title: String?, projectPath: String?, providerID: String?, modelName: String?) throws -> UUID { UUID() }
        func createConversation(title: String?, projectPath: String?, providerID: String?, modelName: String?, parentConversationID: UUID?) throws -> UUID { UUID() }
        func selectConversation(id: UUID) { selectedConversationID = id }
        func deselectConversation() { selectedConversationID = nil }
        func deleteConversation(id: UUID) {}
        func updateConversationTitle(_ title: String, for conversationID: UUID) -> Bool { false }
        func markConversationActive(id: UUID, messageDate: Date) {}
        func isSending(for conversationID: UUID?) -> Bool { false }
        func addSelectedConversationObserver(_ callback: @escaping (UUID?) -> Void) -> any SelectedConversationObserverHandle {
            NoopSelectedConversationObserverHandle()
        }
        func selectProvider(id: String, model: String?, for conversationID: UUID?) {}
        func setGlobalVerbosity(_ verbosity: ResponseVerbosity) { globalVerbosity = verbosity }
        func setVerbosity(_ verbosity: ResponseVerbosity, for conversationID: UUID?) {}
        func verbosity(for conversationID: UUID?) -> ResponseVerbosity { globalVerbosity }
        func setGlobalReasoningEffort(_ reasoningEffort: ReasoningEffort?) { globalReasoningEffort = reasoningEffort }
        func reasoningEffort(for conversationID: UUID?) -> ReasoningEffort { globalReasoningEffort ?? .defaultEffort }
        func reasoningEffortOptional(for conversationID: UUID?) -> ReasoningEffort? { globalReasoningEffort }
        func setReasoningEffort(_ reasoningEffort: ReasoningEffort, for conversationID: UUID?) {}
        func clearReasoningEffort(for conversationID: UUID?) {}
        func setGlobalAutomationLevel(_ automationLevel: AutomationLevel) { globalAutomationLevel = automationLevel }
        func setAutomationLevel(_ automationLevel: AutomationLevel, for conversationID: UUID?) {}
        func setGlobalLanguage(_ language: ConversationLanguage) { globalLanguage = language }
        func language(for conversationID: UUID?) -> ConversationLanguage { globalLanguage }
        func setLanguage(_ language: ConversationLanguage, for conversationID: UUID?) {}
    }

    /// 一次性异步信号。
    @MainActor
    private final class AsyncSignal {
        private var signaled = false
        private var waiters: [CheckedContinuation<Void, Never>] = []

        var isSignaled: Bool { signaled }

        func signal() {
            guard !signaled else { return }
            signaled = true
            let pending = waiters
            waiters = []
            for waiter in pending { waiter.resume() }
        }

        func wait() async {
            if signaled { return }
            await withCheckedContinuation { continuation in
                waiters.append(continuation)
            }
        }
    }

    /// 可阻塞的闸门：让 LLM 请求停在半途以便测试并发保护。
    @MainActor
    private final class AsyncGate {
        private var entered = false
        private var released = false
        private var enteredWaiters: [CheckedContinuation<Void, Never>] = []
        private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

        func markEntered() {
            entered = true
            let pending = enteredWaiters
            enteredWaiters = []
            for waiter in pending { waiter.resume() }
        }

        func waitUntilEntered() async {
            if entered { return }
            await withCheckedContinuation { continuation in
                enteredWaiters.append(continuation)
            }
        }

        func release() {
            released = true
            let pending = releaseWaiters
            releaseWaiters = []
            for waiter in pending { waiter.resume() }
        }

        func waitForRelease() async {
            if released { return }
            await withCheckedContinuation { continuation in
                releaseWaiters.append(continuation)
            }
        }
    }

    /// 让生命周期钩子可以安全地持有并回调 AgentLoop。
    @MainActor
    private final class LoopCanceller: @unchecked Sendable {
        weak var loop: DefaultAgentLoopProvider?
        var conversationID: UUID?

        func cancel() {
            guard let loop, let conversationID else { return }
            loop.cancelTurn(in: conversationID)
        }
    }

    // MARK: - Factory

    private func makeLoop(
        messages: any MessageManaging,
        provider: ScriptedProvider,
        toolManager: any ToolManagerProviding = ScriptedToolManager(),
        conversations: any ConversationManaging = ScriptedConversationManager(),
        streaming: any MessageStreamingProviding = DefaultMessageStreamingProviding()
    ) -> DefaultAgentLoopProvider {
        DefaultAgentLoopProvider(
            messages: messages,
            llmManager: RecordingLLMManager(provider: provider),
            toolManager: toolManager,
            streaming: streaming,
            conversations: conversations
        )
    }

    private static func permissionPayload(id: String) -> String {
        "{\"toolCallId\":\"approval:\(id)\",\"kind\":\"permission\",\"question\":\"需要确认\"}"
    }

    // MARK: - 消息桥接

    @Test("用户图片附件转换为 LLM 图片块，非法 base64 被跳过")
    func userImageAttachmentsBecomeLLMImages() {
        let valid = Data([0x89, 0x50, 0x4E, 0x47])
        let message = Message(
            conversationID: UUID(),
            role: .user,
            content: "看图",
            metadata: UserAttachmentMetadata.encodeImageAttachments([
                UserImageAttachment(
                    mimeType: "image/png",
                    base64Data: valid.base64EncodedString(),
                    fileName: "a.png"
                ),
                UserImageAttachment(
                    mimeType: "image/png",
                    base64Data: "!!!not-base64!!!",
                    fileName: "b.png"
                ),
            ])
        )

        let llmMessage = message.llmMessage

        #expect(llmMessage.images == [MessageImage(data: valid, mimeType: "image/png")])
        #expect(llmMessage.role == .user)
    }

    // MARK: - 自动回复

    @Test("插入用户消息会自动触发回合")
    func insertingUserMessageAutoRunsTurn() async throws {
        let provider = ScriptedProvider(responses: [LLMResponse(content: "自动回复")])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        let loop = makeLoop(messages: messages, provider: provider)
        let completed = AsyncSignal()
        let observer = loop.addAgentLoopObserver { event in
            if case .completed = event { completed.signal() }
        }

        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "hi"),
            to: conversationID
        )
        await completed.wait()
        observer.cancel()

        #expect(messages.lastMessage(in: conversationID)?.content == "自动回复")
        #expect(loop.state(for: conversationID) == .completed)
    }

    // MARK: - 生命周期钩子

    @Test("生命周期钩子在回合各节点触发并可改写请求消息")
    func lifecycleHooksFireAroundTurn() async throws {
        let provider = ScriptedProvider(responses: [LLMResponse(content: "ok")])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "hi"),
            to: conversationID
        )

        let hooks = DefaultLifecycleHooksProvider()
        let loop = makeLoop(messages: messages, provider: provider)
        loop.setLifecycleHooks(hooks)

        let started = AsyncSignal()
        let willSend = AsyncSignal()
        let didReceive = AsyncSignal()
        hooks.addTurnStartedHook { _ in started.signal() }
        hooks.addWillSendToLLMHook { context in
            willSend.signal()
            var updated = context
            updated.messages.append(LLMMessage(role: .system, content: "注入指令"))
            return updated
        }
        hooks.addDidReceiveLLMResponseHook { _ in didReceive.signal() }

        let outcome = try await loop.runTurn(in: conversationID)

        #expect(outcome == .completed)
        #expect(started.isSignaled)
        #expect(willSend.isSignaled)
        #expect(didReceive.isSignaled)
        let request = try #require(provider.receivedRequests.first)
        #expect(request.messages.contains { $0.content == "注入指令" })

        // 重新注入 nil 钩子也必须安全。
        loop.setLifecycleHooks(nil)
    }

    @Test("回合开始钩子里取消会让本回合以取消收场")
    func turnStartedHookCancelEndsTurnCancelled() async throws {
        let provider = ScriptedProvider(responses: [LLMResponse(content: "不该被请求")])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "hi"),
            to: conversationID
        )

        let hooks = DefaultLifecycleHooksProvider()
        let loop = makeLoop(messages: messages, provider: provider)
        loop.setLifecycleHooks(hooks)

        let canceller = LoopCanceller()
        canceller.loop = loop
        canceller.conversationID = conversationID
        hooks.addTurnStartedHook { _ in canceller.cancel() }

        let outcome = try await loop.runTurn(in: conversationID)

        #expect(outcome == .cancelled)
        #expect(loop.state(for: conversationID) == .cancelled)
        #expect(provider.receivedRequests.isEmpty, "已取消的回合不应再发 LLM 请求")
    }

    // MARK: - 取消与并发保护

    @Test("取消挂起的回合会清空挂起点并通知观察者")
    func cancelTurnClearsSuspension() async throws {
        let toolManager = ScriptedToolManager()
        toolManager.register(ScriptedTool(name: "delete_file", risk: .high))
        toolManager.batchResults["call-1"] = .needsUserResponse(
            payload: Self.permissionPayload(id: "call-1")
        )

        let provider = ScriptedProvider(responses: [
            LLMResponse(content: "", toolCalls: [LLMToolCall(id: "call-1", name: "delete_file", arguments: "{}")])
        ])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "删掉它"),
            to: conversationID
        )
        let conversations = ScriptedConversationManager()
        conversations.setAutomation(.build, for: conversationID)

        let loop = makeLoop(
            messages: messages,
            provider: provider,
            toolManager: toolManager,
            conversations: conversations
        )

        let outcome = try await loop.runTurn(in: conversationID)
        #expect(outcome == .suspended("userInput:call-1"))
        #expect(loop.suspension(for: conversationID) != nil)
        #expect(loop.currentTurnID(for: conversationID) != nil)

        var cancelledEvents = 0
        let observer = loop.addAgentLoopObserver { event in
            if case .cancelled = event { cancelledEvents += 1 }
        }
        loop.cancelTurn(in: conversationID)
        observer.cancel()

        #expect(cancelledEvents == 1)
        #expect(loop.state(for: conversationID) == .cancelled)
        #expect(loop.suspension(for: conversationID) == nil)
    }

    @Test("空闲会话取消后状态为已取消且挂起点为空")
    func cancelIdleTurn() {
        let provider = ScriptedProvider()
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        let loop = makeLoop(messages: messages, provider: provider)

        #expect(loop.currentTurnID(for: conversationID) == nil)
        #expect(loop.suspension(for: conversationID) == nil)
        #expect(loop.state(for: conversationID) == .idle)

        loop.cancelTurn(in: conversationID)

        #expect(loop.state(for: conversationID) == .cancelled)
        #expect(loop.suspension(for: conversationID) == nil)
    }

    @Test("回合进行中再次 runTurn 直接返回 already running")
    func secondRunTurnWhileRunningFails() async throws {
        let gate = AsyncGate()
        let provider = ScriptedProvider(responses: [LLMResponse(content: "完成")])
        provider.gate = gate

        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "hi"),
            to: conversationID
        )
        let loop = makeLoop(messages: messages, provider: provider)

        let first = Task { @MainActor in
            try await loop.runTurn(in: conversationID)
        }
        await gate.waitUntilEntered()

        #expect(loop.isRunning(for: conversationID))
        let second = try await loop.runTurn(in: conversationID)
        #expect(second == .failed("turn already running"))

        gate.release()
        let outcome = try await first.value
        #expect(outcome == .completed)
    }

    // MARK: - 批次续跑

    @Test("恢复挂起后继续执行同批次剩余的工具调用")
    func resumeExecutesRemainingToolCalls() async throws {
        let toolManager = ScriptedToolManager()
        toolManager.register(ScriptedTool(name: "delete_file", risk: .high))
        toolManager.batchResults["call-1"] = .needsUserResponse(
            payload: Self.permissionPayload(id: "call-1")
        )
        toolManager.batchResults["call-2"] = .needsUserResponse(
            payload: Self.permissionPayload(id: "call-2")
        )

        let provider = ScriptedProvider(responses: [
            LLMResponse(content: "", toolCalls: [
                LLMToolCall(id: "call-1", name: "delete_file", arguments: "{}"),
                LLMToolCall(id: "call-2", name: "delete_file", arguments: "{}"),
            ])
        ])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "删掉它们"),
            to: conversationID
        )
        let conversations = ScriptedConversationManager()
        conversations.setAutomation(.build, for: conversationID)

        let loop = makeLoop(
            messages: messages,
            provider: provider,
            toolManager: toolManager,
            conversations: conversations
        )

        let first = try await loop.runTurn(in: conversationID)
        #expect(first == .suspended("userInput:call-1"))

        let suspension = try #require(loop.suspension(for: conversationID))
        let resumed = try await loop.resumeTurn(
            in: conversationID,
            request: AgentTurnResumeRequest(suspensionID: suspension.suspensionID, answer: "允许")
        )

        #expect(resumed == .suspended("userInput:call-2"))
        #expect(loop.suspension(for: conversationID)?.suspensionID == "userInput:call-2")
        #expect(loop.state(for: conversationID) == .suspended)

        // 用已失效的挂起点恢复必须被拒绝，而不是误用当前挂起点。
        do {
            _ = try await loop.resumeTurn(
                in: conversationID,
                request: AgentTurnResumeRequest(suspensionID: "userInput:call-1", answer: "允许")
            )
            Issue.record("过期的 suspensionID 应抛出 invalidResumeRequest")
        } catch {
            #expect(
                (error as? AgentLoopError)?.errorDescription
                    == AgentLoopError.invalidResumeRequest.errorDescription
            )
        }
    }

    @Test("挂起点对应的 assistant 消息缺失时恢复被拒绝")
    func resumeWithoutAssistantMessageThrows() async throws {
        let toolManager = ScriptedToolManager()
        toolManager.register(ScriptedTool(name: "delete_file", risk: .high))
        toolManager.batchResults["call-1"] = .needsUserResponse(
            payload: Self.permissionPayload(id: "call-1")
        )

        let provider = ScriptedProvider(responses: [
            LLMResponse(content: "", toolCalls: [LLMToolCall(id: "call-1", name: "delete_file", arguments: "{}")])
        ])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "删掉它"),
            to: conversationID
        )
        let conversations = ScriptedConversationManager()
        conversations.setAutomation(.build, for: conversationID)

        let loop = makeLoop(
            messages: messages,
            provider: provider,
            toolManager: toolManager,
            conversations: conversations
        )

        let outcome = try await loop.runTurn(in: conversationID)
        #expect(outcome == .suspended("userInput:call-1"))

        // 模拟时间线被外部截断：携带工具调用的 assistant 消息已不存在。
        let assistant = try #require(
            messages.messages(for: conversationID).first {
                $0.role == .assistant && !($0.toolCalls ?? []).isEmpty
            }
        )
        messages.deleteMessage(id: assistant.id, in: conversationID)

        do {
            _ = try await loop.resumeTurn(
                in: conversationID,
                request: AgentTurnResumeRequest(suspensionID: "userInput:call-1", answer: "允许")
            )
            Issue.record("assistant 消息缺失时应抛出 invalidResumeRequest")
        } catch {
            #expect(
                (error as? AgentLoopError)?.errorDescription
                    == AgentLoopError.invalidResumeRequest.errorDescription
            )
        }
    }

    // MARK: - 模型能力过滤

    @Test("声明不支持视觉的模型不会收到图片块")
    func nonVisionModelStripsImages() async throws {
        let imageData = Data([0x89, 0x50, 0x4E, 0x47])
        let metadata = UserAttachmentMetadata.encodeImageAttachments([
            UserImageAttachment(mimeType: "image/png", base64Data: imageData.base64EncodedString())
        ])

        func run(supportsVision: Bool) async throws -> [LLMMessage] {
            let provider = ScriptedProvider(
                supportsVision: supportsVision,
                responses: [LLMResponse(content: "ok")]
            )
            let messages = DefaultMessageManager()
            let conversationID = UUID()
            messages.insertMessage(
                Message(conversationID: conversationID, role: .user, content: "看图", metadata: metadata),
                to: conversationID
            )
            let loop = makeLoop(messages: messages, provider: provider)
            _ = try await loop.runTurn(in: conversationID)
            let request = try #require(provider.receivedRequests.first)
            return request.messages
        }

        let stripped = try await run(supportsVision: false)
        #expect(stripped.allSatisfy { $0.images.isEmpty })

        let kept = try await run(supportsVision: true)
        #expect(kept.contains { !$0.images.isEmpty })
    }

    // MARK: - 失败链路

    @Test("LLM 请求失败会落库错误消息并让回合失败")
    func llmFailureAppendsErrorMessage() async throws {
        let provider = ScriptedProvider()
        provider.failure = VendorAPIError.httpStatus(500, "boom")

        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "hi"),
            to: conversationID
        )
        let loop = makeLoop(messages: messages, provider: provider)

        let outcome = try await loop.runTurn(in: conversationID)

        if case .failed = outcome {
            // 预期
        } else {
            Issue.record("LLM 抛错时回合应失败，实际: \(outcome)")
        }
        #expect(loop.state(for: conversationID) == .failed)
        let last = messages.lastMessage(in: conversationID)
        #expect(last?.role == .error)
        #expect(last?.content.isEmpty == false)
    }

    // MARK: - 工具结果映射

    @Test("已执行结果携带 awaitingUserResponse 时由结果内容构造挂起点")
    func executedResultAwaitingUserResponseCreatesSuspension() async throws {
        let payload = #"{"toolCallId":"ask_user","question":"要继续吗？"}"#
        let toolManager = ScriptedToolManager()
        toolManager.register(ScriptedTool(name: "ask_user", risk: .safe))
        toolManager.batchResults["call-1"] = .executed(
            ToolCallResult(content: payload, awaitingUserResponse: true)
        )

        let provider = ScriptedProvider(responses: [
            LLMResponse(content: "", toolCalls: [LLMToolCall(id: "call-1", name: "ask_user", arguments: "{}")])
        ])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "问问我"),
            to: conversationID
        )
        let loop = makeLoop(messages: messages, provider: provider, toolManager: toolManager)

        let outcome = try await loop.runTurn(in: conversationID)

        #expect(outcome == .suspended("userInput:call-1"))
        let suspension = try #require(loop.suspension(for: conversationID))
        #expect(suspension.payload == payload)
        #expect(suspension.isAskUserSuspension)
    }

    @Test("工具结果的图片附件与交互状态会映射到消息层")
    func toolResultImagesAndInteractionStateAreConverted() async throws {
        let imageData = Data([0x01, 0x02, 0x03])
        let toolManager = ScriptedToolManager()
        toolManager.register(ScriptedTool(name: "read_image", risk: .safe))
        toolManager.batchResults["call-1"] = .executed(
            ToolCallResult(
                content: "已读取图片",
                images: [ImageAttachment(data: imageData, mimeType: "image/png")],
                interactionState: .waiting
            )
        )
        toolManager.batchResults["call-2"] = .executed(
            ToolCallResult(content: "已回答", interactionState: .answered("是"))
        )

        let provider = ScriptedProvider(responses: [
            LLMResponse(content: "", toolCalls: [
                LLMToolCall(id: "call-1", name: "read_image", arguments: "{}"),
                LLMToolCall(id: "call-2", name: "read_image", arguments: "{}"),
            ]),
            LLMResponse(content: "都处理完了"),
        ])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "读图"),
            to: conversationID
        )
        let loop = makeLoop(messages: messages, provider: provider, toolManager: toolManager)

        let outcome = try await loop.runTurn(in: conversationID)
        #expect(outcome == .completed)

        let assistant = try #require(
            messages.messages(for: conversationID).first { $0.role == .assistant && !($0.toolCalls ?? []).isEmpty }
        )
        let calls = try #require(assistant.toolCalls)
        #expect(calls.count == 2)
        #expect(calls[0].result?.imageAttachments == [
            MessageImageAttachment(data: imageData.base64EncodedString(), mimeType: "image/png")
        ])
        #expect(calls[0].result?.interactionState == .waiting)
        #expect(calls[1].result?.interactionState == .answered("是"))
    }

    // MARK: - 模型路由

    @Test("会话绑定的模型路由优先于全局选中项")
    func conversationBoundModelRouteIsUsed() async throws {
        let provider = ScriptedProvider(responses: [LLMResponse(content: "ok")])
        let messages = DefaultMessageManager()
        let conversationID = UUID()
        messages.insertMessage(
            Message(conversationID: conversationID, role: .user, content: "hi"),
            to: conversationID
        )
        let conversations = ScriptedConversationManager()
        conversations.bind(providerID: "scripted", modelName: "scripted-model", for: conversationID)

        let loop = makeLoop(messages: messages, provider: provider, conversations: conversations)
        let outcome = try await loop.runTurn(in: conversationID)

        #expect(outcome == .completed)
        let request = try #require(provider.receivedRequests.first)
        #expect(request.providerID == "scripted")
        #expect(request.model == "scripted-model")
        #expect(messages.lastMessage(in: conversationID)?.providerID == "scripted")
    }
}
