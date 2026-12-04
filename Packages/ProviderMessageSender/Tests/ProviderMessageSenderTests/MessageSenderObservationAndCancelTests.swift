import Foundation
import ProviderAgentLoop
import ProviderConversation
import ProviderMessage
import Testing
@testable import ProviderMessageSender

/// 发送状态观察者、附件挂起池移除、待发队列取消、回合取消与事件映射的补测。
@Suite("DefaultMessageSender 观察者与取消分支")
@MainActor
struct MessageSenderObservationAndCancelTests {

    // MARK: - 发送状态观察者

    @Test("发送状态观察者收到 isSending 变化")
    func sendingStateObserverReceivesChanges() async throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.resumeOutcome = .completed

        var states: [Bool] = []
        let handle = fixture.sender.addSendingStateObserver { states.append($0) }

        _ = try await fixture.sender.resumeTurn(
            in: conversationID,
            request: AgentTurnResumeRequest(suspensionID: "s-1", answer: "ok")
        )

        #expect(states == [true, false])
        handle.cancel()
    }

    @Test("注销后的发送状态观察者不再收到通知，且重复注销无副作用")
    func cancelledSendingStateObserverStopsReceiving() async throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.resumeOutcome = .completed

        var states: [Bool] = []
        let handle = fixture.sender.addSendingStateObserver { states.append($0) }
        handle.cancel()
        handle.cancel()

        _ = try await fixture.sender.resumeTurn(
            in: conversationID,
            request: AgentTurnResumeRequest(suspensionID: "s-1", answer: "ok")
        )

        #expect(states.isEmpty)
    }

    @Test("通知过程中被注销的观察者不会被调用")
    func observerCancelledDuringNotificationIsSkipped() async throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.resumeOutcome = .completed

        let box = HandleBox()
        var secondStates: [Bool] = []
        // 先注册的观察者先被调用：它在回调里注销后注册的观察者。
        let firstHandle = fixture.sender.addSendingStateObserver { _ in
            box.handle?.cancel()
        }
        box.handle = fixture.sender.addSendingStateObserver { secondStates.append($0) }

        _ = try await fixture.sender.resumeTurn(
            in: conversationID,
            request: AgentTurnResumeRequest(suspensionID: "s-1", answer: "ok")
        )

        #expect(secondStates.isEmpty)
        firstHandle.cancel()
        box.handle?.cancel()
    }

    @Test("令牌释放后自动停止接收")
    func releasedSendingStateObserverIsDropped() async throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.resumeOutcome = .completed

        var states: [Bool] = []
        var handle: (any SendingStateObserverHandle)? = fixture.sender
            .addSendingStateObserver { states.append($0) }
        handle = nil

        _ = try await fixture.sender.resumeTurn(
            in: conversationID,
            request: AgentTurnResumeRequest(suspensionID: "s-1", answer: "ok")
        )

        #expect(states.isEmpty)
    }

    // MARK: - 附件挂起池移除

    @Test("移除图片附件仅在命中时发出变更通知")
    func removingImageAttachmentNotifiesOnlyWhenRemoved() {
        let fixture = SenderFixture()
        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        let image = UserImageAttachment(mimeType: "image/png", base64Data: "AAAA")
        fixture.sender.addImageAttachment(image)
        #expect(fixture.sender.pendingImageAttachments == [image])

        fixture.sender.removeImageAttachment(id: image.id)
        #expect(fixture.sender.pendingImageAttachments.isEmpty)

        // 未命中：不得通知。
        fixture.sender.removeImageAttachment(id: UUID())
        #expect(fixture.sender.pendingImageAttachments.isEmpty)
        #expect(Self.attachmentChangeCount(in: events) == 2)
        handle.cancel()
    }

    @Test("移除文件附件仅在命中时发出变更通知")
    func removingFileAttachmentNotifiesOnlyWhenRemoved() {
        let fixture = SenderFixture()
        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        let file = UserFileAttachment(fileName: "a.txt", mimeType: "text/plain", textContent: "hi")
        fixture.sender.addFileAttachment(file)
        #expect(fixture.sender.pendingFileAttachments == [file])

        fixture.sender.removeFileAttachment(id: file.id)
        #expect(fixture.sender.pendingFileAttachments.isEmpty)

        fixture.sender.removeFileAttachment(id: UUID())
        #expect(fixture.sender.pendingFileAttachments.isEmpty)
        #expect(Self.attachmentChangeCount(in: events) == 2)
        handle.cancel()
    }

    // MARK: - 待发队列取消

    @Test("取消待发消息会更新队列并发出通知")
    func cancellingPendingMessageUpdatesQueue() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.currentState = .running

        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        // 未知会话：直接返回，不通知。
        fixture.sender.cancelPendingMessage(id: UUID(), in: UUID())
        #expect(events.isEmpty)

        _ = try fixture.sender.commitUserMessage("first", conversationID: conversationID)
        _ = try fixture.sender.commitUserMessage("second", conversationID: conversationID)
        let queue = fixture.sender.pendingMessages(for: conversationID)
        #expect(queue.map(\.content) == ["first", "second"])

        events.removeAll()
        // 移除队首：队列保留剩余条目。
        fixture.sender.cancelPendingMessage(id: queue[0].id, in: conversationID)
        #expect(fixture.sender.pendingMessages(for: conversationID).map(\.content) == ["second"])
        // 移除最后一条：队列条目整体删除。
        fixture.sender.cancelPendingMessage(id: queue[1].id, in: conversationID)
        #expect(fixture.sender.pendingMessages(for: conversationID).isEmpty)
        #expect(Self.pendingChangeCount(in: events) == 2)
        handle.cancel()
    }

    @Test("排空队列时保留尚未发出的条目")
    func drainingQueueKeepsRemainingEntries() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.currentState = .running
        _ = try fixture.sender.commitUserMessage("first", conversationID: conversationID)
        _ = try fixture.sender.commitUserMessage("second", conversationID: conversationID)
        #expect(fixture.sender.pendingMessages(for: conversationID).map(\.content) == ["first", "second"])

        fixture.agentLoop.currentState = .completed
        fixture.sender.handleAgentLoopEvent(.completed(conversationID: conversationID, turnID: UUID()))

        #expect(fixture.sender.pendingMessages(for: conversationID).map(\.content) == ["second"])
        #expect(fixture.messages.messages(for: conversationID).map(\.content) == ["first"])
    }

    @Test("显式指定其他会话时提交会切换选中会话")
    func explicitConversationBecomesSelection() throws {
        let fixture = SenderFixture()
        let first = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        let second = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        #expect(fixture.conversations.selectedConversationID == second)

        _ = try fixture.sender.commitUserMessage("hello", conversationID: first)

        #expect(fixture.conversations.selectedConversationID == first)
        #expect(fixture.messages.messages(for: first).map(\.content) == ["hello"])
        #expect(fixture.messages.messages(for: second).isEmpty)
    }

    // MARK: - AgentLoop 事件映射

    @Test("AgentLoop 事件映射到发送器观察者事件")
    func agentLoopEventsNotifySenderObservers() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        // 过程事件不产生发送器通知。
        fixture.sender.handleAgentLoopEvent(.started(conversationID: conversationID, turnID: UUID()))
        fixture.sender.handleAgentLoopEvent(.toolCallsReceived(
            conversationID: conversationID,
            turnID: UUID(),
            assistantMessageID: UUID(),
            toolCalls: []
        ))
        fixture.sender.handleAgentLoopEvent(.llmResponseReceived(
            conversationID: conversationID,
            turnID: UUID(),
            toolCalls: []
        ))
        #expect(events.isEmpty)

        fixture.sender.handleAgentLoopEvent(.cancelled(conversationID: conversationID, turnID: nil))
        fixture.sender.handleAgentLoopEvent(.failed(
            conversationID: conversationID,
            turnID: UUID(),
            reason: "boom"
        ))

        #expect(events.count == 2)
        if case .turnCompleted(_, let outcome) = events[0] {
            #expect(outcome == .cancelled)
        } else {
            Issue.record("取消事件应映射为 turnCompleted(.cancelled)")
        }
        if case .turnFailed(_, let reason) = events[1] {
            #expect(reason == "boom")
        } else {
            Issue.record("失败事件应映射为 turnFailed")
        }
        handle.cancel()
    }

    // MARK: - 取消当前回合

    @Test("没有选中会话时取消是无操作")
    func cancelCurrentRequestWithoutSelectionIsNoop() {
        let fixture = SenderFixture()
        #expect(fixture.conversations.selectedConversationID == nil)
        fixture.sender.cancelCurrentRequest()
        #expect(fixture.sender.isSending == false)
    }

    @Test("会话空闲且没有在途回合时取消是无操作")
    func cancelCurrentRequestWithIdleSessionIsNoop() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        fixture.sender.cancelCurrentRequest()

        #expect(events.isEmpty)
        #expect(fixture.sender.isSending == false)
        #expect(fixture.sender.pendingMessages(for: conversationID).isEmpty)
        handle.cancel()
    }

    @Test("外部拉起的回合期间取消不合成事件，队列保持不动")
    func cancelCurrentRequestWithExternalAgentTurnKeepsQueue() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        fixture.agentLoop.currentState = .running
        _ = try fixture.sender.commitUserMessage("queued", conversationID: conversationID)

        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        fixture.sender.cancelCurrentRequest()

        #expect(events.isEmpty, "发送器没有在途回合时不应合成 cancelled 事件")
        #expect(fixture.sender.pendingMessages(for: conversationID).map(\.content) == ["queued"])
        #expect(fixture.sender.isSending == false)
        handle.cancel()
    }

    @Test("发送器有在途回合时取消会合成 cancelled 事件并清空账本")
    func cancelCurrentRequestWithSenderWorkSynthesizesCancelledEvent() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )
        _ = try fixture.sender.commitUserMessage("hello", conversationID: conversationID)

        var events: [MessageSenderEvent] = []
        let handle = fixture.sender.addMessageSenderObserver { events.append($0) }

        fixture.sender.cancelCurrentRequest()

        #expect(events.count == 1)
        if case .turnCompleted(_, let outcome) = events[0] {
            #expect(outcome == .cancelled)
        } else {
            Issue.record("应合成 turnCompleted(.cancelled)")
        }
        #expect(fixture.sender.isSending == false)
        // 合成事件是终态：已排队的消息会被排空（本例队列为空）。
        #expect(fixture.sender.pendingMessages(for: conversationID).isEmpty)
        handle.cancel()
    }

    // MARK: - Helpers

    private static func attachmentChangeCount(in events: [MessageSenderEvent]) -> Int {
        events.filter { event in
            if case .attachmentsChanged = event { return true }
            return false
        }.count
    }

    private static func pendingChangeCount(in events: [MessageSenderEvent]) -> Int {
        events.filter { event in
            if case .pendingMessagesChanged = event { return true }
            return false
        }.count
    }
}

@MainActor
private final class HandleBox {
    var handle: (any SendingStateObserverHandle)?
}
