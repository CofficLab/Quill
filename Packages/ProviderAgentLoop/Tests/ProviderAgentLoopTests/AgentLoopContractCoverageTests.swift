import Foundation
import KitAgentTool
import KitLLM
import ProviderLifecycleHooks
import ProviderMessage
import Testing
@testable import ProviderAgentLoop

/// 纯逻辑契约补测：回合终态判定、挂起点判别、失败归类与协议默认实现。
///
/// 这些类型不依赖 LLM / 工具 / 流式 store，全部可以脱离网络直接断言。
@Suite("AgentLoop 契约与纯逻辑")
@MainActor
struct AgentLoopContractCoverageTests {

    // MARK: - AgentLoopOutcome

    @Test("回合终态判定：完成 / 失败 / 取消是终态，挂起不是")
    func outcomeTerminality() {
        #expect(AgentLoopOutcome.completed.isTerminal)
        #expect(AgentLoopOutcome.failed("boom").isTerminal)
        #expect(AgentLoopOutcome.cancelled.isTerminal)
        #expect(!AgentLoopOutcome.suspended("userInput:call-1").isTerminal)
        #expect(AgentLoopOutcome.completed == .completed)
        #expect(AgentLoopOutcome.failed("a") != .failed("b"))
    }

    // MARK: - AgentLoopSuspension

    @Test("ask_user 提问判别：前缀、载荷结构、toolCallId 与 question 都要成立")
    func askUserSuspensionDetection() {
        let conversationID = UUID()
        func suspension(id: String, payload: String) -> AgentLoopSuspension {
            AgentLoopSuspension(
                suspensionID: id,
                conversationID: conversationID,
                toolCallID: "call-1",
                kind: "userInput",
                payload: payload
            )
        }

        // suspensionID 前缀不是 userInput:
        #expect(!suspension(id: "approval:call-1", payload: #"{"toolCallId":"ask_user","question":"?"}"#).isAskUserSuspension)
        // 载荷不是 JSON
        #expect(!suspension(id: "userInput:call-1", payload: "not json at all").isAskUserSuspension)
        // 载荷是 JSON 但不是对象
        #expect(!suspension(id: "userInput:call-1", payload: "[1,2,3]").isAskUserSuspension)
        // toolCallId 不是 ask_user
        #expect(!suspension(id: "userInput:call-1", payload: #"{"toolCallId":"other","question":"?"}"#).isAskUserSuspension)
        // question 缺失
        #expect(!suspension(id: "userInput:call-1", payload: #"{"toolCallId":"ask_user"}"#).isAskUserSuspension)
        // question 为空
        #expect(!suspension(id: "userInput:call-1", payload: #"{"toolCallId":"ask_user","question":""}"#).isAskUserSuspension)
        // 完整提问
        #expect(
            suspension(
                id: "userInput:call-1",
                payload: #"{"toolCallId":"ask_user","question":"要继续吗？"}"#
            ).isAskUserSuspension
        )
    }

    @Test("授权挂起判别：载荷带 kind 字段即为授权请求")
    func authorizationSuspensionDetection() {
        let conversationID = UUID()
        func suspension(payload: String) -> AgentLoopSuspension {
            AgentLoopSuspension(
                suspensionID: "userInput:call-1",
                conversationID: conversationID,
                toolCallID: "call-1",
                kind: "userInput",
                payload: payload
            )
        }

        #expect(suspension(payload: #"{"toolCallId":"approval:call-1","kind":"permission","question":"需要确认"}"#).isAuthorizationSuspension)
        #expect(suspension(payload: #"{"kind":"computer_use_authorization"}"#).isAuthorizationSuspension)
        #expect(!suspension(payload: #"{"toolCallId":"ask_user","question":"?"}"#).isAuthorizationSuspension)
        #expect(!suspension(payload: "plain text payload").isAuthorizationSuspension)
    }

    @Test("挂起点默认 toolCallID 为空且支持等值比较")
    func suspensionDefaultsAndEquality() {
        let conversationID = UUID()
        let a = AgentLoopSuspension(
            suspensionID: "userInput:call-1",
            conversationID: conversationID,
            kind: "userInput",
            payload: "p"
        )
        let b = AgentLoopSuspension(
            suspensionID: "userInput:call-1",
            conversationID: conversationID,
            toolCallID: nil,
            kind: "userInput",
            payload: "p"
        )
        #expect(a.toolCallID == nil)
        #expect(a == b)
        #expect(a != AgentLoopSuspension(suspensionID: "other", conversationID: conversationID, kind: "userInput", payload: "p"))
    }

    // MARK: - AgentLoopFailure

    @Test("流中断、解码失败与未知错误归类")
    func classifiesRemainingVendorErrors() {
        let incomplete = AgentLoopFailure.from(error: VendorAPIError.incompleteStream)
        #expect(incomplete.kind == .incompleteStream)
        #expect(incomplete.isRetryable)

        let decoding = AgentLoopFailure.from(error: VendorAPIError.decodingFailed("bad json"))
        #expect(decoding.kind == .decoding)
        #expect(decoding.isRetryable)

        let unknown = AgentLoopFailure.from(
            error: NSError(domain: "com.example.custom", code: 7, userInfo: nil),
            providerID: "p",
            modelName: "m"
        )
        #expect(unknown.kind == .unknown)
        #expect(!unknown.isRetryable)
        #expect(unknown.providerID == "p")
        #expect(unknown.modelName == "m")
        #expect(unknown.httpStatusCode == nil)
        #expect(unknown.retryAfterSeconds == nil)
    }

    @Test("读取 Key 失败归类为鉴权失败且不可自动重试")
    func apiKeyAccessFailureIsAuthentication() {
        let failure = AgentLoopFailure.from(
            error: VendorAPIError.apiKeyAccessFailed(provider: "openai", details: "keychain locked")
        )
        #expect(failure.kind == .authentication)
        #expect(!failure.isRetryable)
    }

    @Test("超时与兜底分类：系统超时、408/504、425/403、未分类状态码与超时文案")
    func classifiesTimeoutsAndFallbacks() {
        let systemTimeout = AgentLoopFailure.from(
            error: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: nil)
        )
        #expect(systemTimeout.kind == .timeout)
        #expect(systemTimeout.isRetryable)

        #expect(AgentLoopFailure.from(error: VendorAPIError.httpStatus(408, "request timeout")).kind == .timeout)
        #expect(AgentLoopFailure.from(error: VendorAPIError.httpStatus(504, "gateway timeout")).kind == .timeout)
        #expect(AgentLoopFailure.from(error: VendorAPIError.httpStatus(425, "too early")).kind == .rateLimited)
        #expect(AgentLoopFailure.from(error: VendorAPIError.httpStatus(403, "forbidden")).kind == .authentication)
        #expect(AgentLoopFailure.from(error: VendorAPIError.httpStatus(400, "bad request")).kind == .request)

        #expect(AgentLoopFailure.from(error: VendorAPIError.requestFailed("The request timed out")).kind == .timeout)
        #expect(AgentLoopFailure.from(error: VendorAPIError.requestFailed("TIMEOUT")).kind == .timeout)
        #expect(AgentLoopFailure.from(error: VendorAPIError.requestFailed("timedout")).kind == .timeout)
        #expect(AgentLoopFailure.from(error: VendorAPIError.requestFailed("connection reset")).kind == .network)
    }

    @Test("上下文超限文案识别覆盖全部关键词")
    func contextLimitSummaries() {
        let summaries = [
            "context length exceeded",
            "token limit reached",
            "maximum token count is 8192",
            "too many tokens in the request",
            "prompt is too long",
        ]
        for summary in summaries {
            let failure = AgentLoopFailure.from(error: VendorAPIError.httpStatus(400, summary))
            #expect(failure.kind == .contextLimit, "应识别为上下文超限: \(summary)")
            #expect(!failure.isRetryable)
        }
    }

    @Test("AgentLoopFailure 编解码往返保留全部字段")
    func failureCodableRoundTrip() throws {
        let failure = AgentLoopFailure(
            kind: .rateLimited,
            message: "rate limited",
            providerID: "minimax",
            modelName: "MiniMax-M3",
            httpStatusCode: 429,
            retryAfterSeconds: 12.5
        )
        let data = try JSONEncoder().encode(failure)
        let decoded = try JSONDecoder().decode(AgentLoopFailure.self, from: data)
        #expect(decoded == failure)
        #expect(decoded.retryAfterSeconds == 12.5)
        #expect(decoded.httpStatusCode == 429)
    }

    // MARK: - AgentLoopError

    @Test("AgentLoopError 提供可读描述")
    func agentLoopErrorDescriptions() {
        #expect(
            AgentLoopError.invalidResumeRequest.errorDescription
                == "The resume request does not match a suspended tool call."
        )
        #expect(
            AgentLoopError.invalidRetryRequest.errorDescription
                == "The retry request does not match a failed turn."
        )
        #expect(
            AgentLoopError.unsupportedStreaming.errorDescription
                == "The selected LLM provider does not support streaming."
        )
    }

    // MARK: - isTerminalToolBatch

    @Test("工具批次终态判定：全部调用都有结果才算终态")
    func terminalToolBatchDetection() {
        let done = MessageToolCall(
            id: "1",
            name: "n",
            arguments: "{}",
            result: MessageToolResult(content: "ok")
        )
        let pending = MessageToolCall(id: "2", name: "n", arguments: "{}")
        #expect([done].isTerminalToolBatch)
        #expect(![done, pending].isTerminalToolBatch)
        #expect([MessageToolCall]().isTerminalToolBatch)
    }

    // MARK: - 协议默认实现

    /// 只实现协议必需成员的最小桩；其余成员走 `AgentLoopProviding` 的默认实现。
    @MainActor
    private final class StubAgentLoop: AgentLoopProviding {
        var stubbedState: AgentLoopState = .idle
        var stubbedSuspension: AgentLoopSuspension?
        var runTurnCallCount = 0
        var runTurnOutcome: AgentLoopOutcome = .completed
        private(set) var injectedHooks: (any LifecycleHooksProviding)?

        func runTurn(in conversationID: UUID) async throws -> AgentLoopOutcome {
            runTurnCallCount += 1
            return runTurnOutcome
        }

        func resumeTurn(
            in conversationID: UUID,
            request: AgentTurnResumeRequest
        ) async throws -> AgentLoopOutcome {
            .completed
        }

        func cancelTurn(in conversationID: UUID) {}

        func state(for conversationID: UUID) -> AgentLoopState { stubbedState }

        func suspension(for conversationID: UUID) -> AgentLoopSuspension? { stubbedSuspension }

        func isRunning(for conversationID: UUID) -> Bool { stubbedState == .running }

        func currentTurnID(for conversationID: UUID) -> UUID? { nil }

        func setLifecycleHooks(_ hooks: (any LifecycleHooksProviding)?) {
            injectedHooks = hooks
        }
    }

    @Test("协议默认实现：空观察者句柄、无失败快照、自动回复默认不抑制")
    func protocolDefaultImplementations() {
        let loop = StubAgentLoop()
        let conversationID = UUID()

        let handle = loop.addAgentLoopObserver { _ in }
        handle.cancel()

        #expect(loop.lastFailure(for: conversationID) == nil)
        #expect(!loop.isAutoReplySuppressed(for: conversationID))
        loop.setAutoReplySuppressed(true, for: conversationID)
        #expect(!loop.isAutoReplySuppressed(for: conversationID))

        let hooks = DefaultLifecycleHooksProvider()
        loop.setLifecycleHooks(hooks)
        #expect(loop.injectedHooks != nil)
    }

    @Test("默认 retryTurn：仅失败态可重试，其余抛 invalidRetryRequest")
    func defaultRetryTurn() async throws {
        let loop = StubAgentLoop()
        let conversationID = UUID()

        loop.stubbedState = .completed
        do {
            _ = try await loop.retryTurn(in: conversationID, after: UUID())
            Issue.record("非失败态应抛出 invalidRetryRequest")
        } catch {
            #expect(
                (error as? AgentLoopError)?.errorDescription
                    == AgentLoopError.invalidRetryRequest.errorDescription
            )
        }
        #expect(loop.runTurnCallCount == 0)

        loop.stubbedState = .failed
        loop.runTurnOutcome = .completed
        let outcome = try await loop.retryTurn(in: conversationID, after: UUID())
        #expect(outcome == .completed)
        #expect(loop.runTurnCallCount == 1)
    }
}
