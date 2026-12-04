import Foundation
import KitLLM
import Testing
@testable import ProviderLifecycleHooks

/// 只实现协议「注册」成员的最小实现：`run*` / `notify*` 全部走默认空操作扩展。
@MainActor
private final class MinimalLifecycleHooksProvider: LifecycleHooksProviding {
    func addWillSendToLLMHook(_ hook: @escaping WillSendToLLMHook) -> any LifecycleHookHandle {
        NoopLifecycleHookHandle()
    }
    func addDidReceiveLLMResponseHook(_ hook: @escaping DidReceiveLLMResponseHook) {}
    func addTurnStartedHook(_ hook: @escaping TurnStartedHook) {}
    func addTurnFinishedHook(_ hook: @escaping TurnFinishedHook) {}
    func addWillExecuteToolHook(_ hook: @escaping WillExecuteToolHook) {}
    func addDidExecuteToolHook(_ hook: @escaping DidExecuteToolHook) {}
}

@MainActor
private final class NoopLifecycleHookHandle: LifecycleHookHandle {
    func cancel() {}
}

@Suite("LifecycleHooks 补充覆盖")
struct LifecycleHooksCoverageTests {

    private func makeResponse(content: String = "hi") -> LLMResponse {
        LLMResponse(content: content, model: "test-model", stopReason: "end_turn")
    }

    // MARK: - didReceiveLLMResponse

    @MainActor
    @Test("didReceiveLLMResponse 注册与广播")
    func didReceiveLLMResponseBroadcasts() async {
        let provider = DefaultLifecycleHooksProvider()
        let before = provider.revision

        var seen: [String] = []
        provider.addDidReceiveLLMResponseHook { context in
            seen.append(context.response.content)
        }
        provider.addDidReceiveLLMResponseHook { context in
            seen.append("\(context.requestMessages.count)-\(context.conversationID.uuidString.count)")
        }
        #expect(provider.revision == before + 2)

        let conversationID = UUID()
        let context = DidReceiveLLMResponseContext(
            response: makeResponse(content: "answer"),
            requestMessages: [LLMMessage(role: .user, content: "q")],
            conversationID: conversationID
        )
        #expect(context.response.content == "answer")
        #expect(context.requestMessages.count == 1)
        #expect(context.conversationID == conversationID)

        await provider.notifyDidReceiveLLMResponse(context)
        #expect(seen.count == 2)
        #expect(seen[0] == "answer")
        #expect(seen[1] == "1-\(conversationID.uuidString.count)")

        // 没有钩子时广播是安全的空操作。
        let empty = DefaultLifecycleHooksProvider()
        await empty.notifyDidReceiveLLMResponse(context)
    }

    // MARK: - 上下文构造

    @MainActor
    @Test("各上下文保留可选字段")
    func contextsCarryOptionalFields() {
        let conversationID = UUID()
        let turnID = UUID()

        let budgeted = WillSendToLLMContext(
            messages: [LLMMessage(role: .system, content: "s")],
            conversationID: conversationID,
            injectedContentTokenBudget: 512
        )
        #expect(budgeted.injectedContentTokenBudget == 512)
        #expect(budgeted.messages.count == 1)
        #expect(budgeted.conversationID == conversationID)

        let unbudgeted = WillSendToLLMContext(messages: [], conversationID: conversationID)
        #expect(unbudgeted.injectedContentTokenBudget == nil)

        for reason in [TurnEndReason.completed, .failed, .cancelled, .suspended] {
            let turn = TurnLifecycleContext(
                conversationID: conversationID,
                turnID: turnID,
                endReason: reason
            )
            #expect(turn.endReason == reason)
            #expect(turn.turnID == turnID)
        }
        #expect(TurnLifecycleContext(conversationID: conversationID, turnID: turnID).endReason == nil)
        #expect(TurnEndReason(rawValue: "completed") == .completed)
        #expect(TurnEndReason(rawValue: "nope") == nil)

        let willTool = ToolExecutionContext(
            conversationID: conversationID,
            turnID: turnID,
            toolCallID: "c1",
            toolName: "shell",
            arguments: #"{"command":"ls"}"#
        )
        #expect(willTool.result == nil)
        #expect(willTool.isError == nil)
        #expect(willTool.toolCallID == "c1")
        #expect(willTool.toolName == "shell")
        #expect(willTool.arguments == #"{"command":"ls"}"#)

        let didTool = ToolExecutionContext(
            conversationID: conversationID,
            turnID: turnID,
            toolCallID: "c1",
            toolName: "shell",
            arguments: "{}",
            result: "ok",
            isError: false
        )
        #expect(didTool.result == "ok")
        #expect(didTool.isError == false)
    }

    // MARK: - 默认空操作扩展

    @MainActor
    @Test("协议扩展提供默认的空操作触发方法")
    func defaultTriggerMethodsAreNoops() async {
        let provider = MinimalLifecycleHooksProvider()

        let willContext = WillSendToLLMContext(
            messages: [LLMMessage(role: .user, content: "u")],
            conversationID: UUID()
        )
        let result = await provider.runWillSendToLLM(willContext)
        #expect(result.messages == willContext.messages)
        #expect(result.conversationID == willContext.conversationID)

        await provider.notifyDidReceiveLLMResponse(
            DidReceiveLLMResponseContext(
                response: makeResponse(),
                requestMessages: [],
                conversationID: UUID()
            )
        )
        await provider.notifyTurnStarted(
            TurnLifecycleContext(conversationID: UUID(), turnID: UUID())
        )
        await provider.notifyTurnFinished(
            TurnLifecycleContext(conversationID: UUID(), turnID: UUID(), endReason: .cancelled)
        )
        let toolContext = ToolExecutionContext(
            conversationID: UUID(),
            turnID: UUID(),
            toolCallID: "c1",
            toolName: "shell",
            arguments: "{}"
        )
        await provider.notifyWillExecuteTool(toolContext)
        await provider.notifyDidExecuteTool(toolContext)

        let handle = provider.addWillSendToLLMHook { $0 }
        handle.cancel()
        handle.cancel()
    }

    // MARK: - 广播顺序与 revision

    @MainActor
    @Test("各通知按注册顺序串行广播")
    func broadcastsInRegistrationOrder() async {
        let provider = DefaultLifecycleHooksProvider()
        var order: [String] = []

        provider.addTurnStartedHook { _ in order.append("start-1") }
        provider.addTurnStartedHook { _ in order.append("start-2") }
        provider.addTurnFinishedHook { _ in order.append("finish-1") }
        provider.addTurnFinishedHook { _ in order.append("finish-2") }
        provider.addWillExecuteToolHook { _ in order.append("will-1") }
        provider.addDidExecuteToolHook { _ in order.append("did-1") }
        provider.addDidReceiveLLMResponseHook { _ in order.append("response-1") }

        // 每种钩子各注册一次，revision 推进 7 次。
        #expect(provider.revision == 7)

        await provider.notifyTurnStarted(TurnLifecycleContext(conversationID: UUID(), turnID: UUID()))
        await provider.notifyTurnFinished(
            TurnLifecycleContext(conversationID: UUID(), turnID: UUID(), endReason: .completed)
        )
        let toolContext = ToolExecutionContext(
            conversationID: UUID(),
            turnID: UUID(),
            toolCallID: "c1",
            toolName: "shell",
            arguments: "{}"
        )
        await provider.notifyWillExecuteTool(toolContext)
        await provider.notifyDidExecuteTool(toolContext)
        await provider.notifyDidReceiveLLMResponse(
            DidReceiveLLMResponseContext(
                response: makeResponse(),
                requestMessages: [],
                conversationID: UUID()
            )
        )

        #expect(order == [
            "start-1", "start-2",
            "finish-1", "finish-2",
            "will-1", "did-1",
            "response-1",
        ])
    }

    @MainActor
    @Test("钩子点枚举覆盖全部生命周期")
    func hookPointsAreDeclared() {
        let points: [LifecycleHookPoint] = [
            .willSendToLLM,
            .didReceiveLLMResponse,
            .turnStarted,
            .turnFinished,
            .willExecuteTool,
            .didExecuteTool,
        ]
        #expect(points.count == 6)
    }

    @MainActor
    @Test("取消未生效的钩子句柄不改变已有钩子链")
    func cancellingHandleOnlyRemovesItsOwnHook() async {
        let provider = DefaultLifecycleHooksProvider()
        var kept = 0
        var removed = 0

        let removable = provider.addWillSendToLLMHook { context in
            removed += 1
            return context
        }
        provider.addWillSendToLLMHook { context in
            kept += 1
            return context
        }

        let context = WillSendToLLMContext(messages: [], conversationID: UUID())
        _ = await provider.runWillSendToLLM(context)
        #expect(removed == 1)
        #expect(kept == 1)

        removable.cancel()
        removable.cancel()
        _ = await provider.runWillSendToLLM(context)
        #expect(removed == 1)
        #expect(kept == 2)
    }
}
