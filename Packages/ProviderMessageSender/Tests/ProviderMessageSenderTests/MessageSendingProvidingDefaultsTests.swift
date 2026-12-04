import Foundation
import ProviderAgentLoop
import ProviderMessage
import Testing
@testable import ProviderMessageSender

/// `MessageSendingProviding` 协议扩展默认实现的补测。
///
/// 默认实现让第三方 / 测试替身无需实现附件读取门禁、观察者注册与携带折叠块的
/// 提交变体。这里用一个只实现必需成员的最小发送器把它们全部跑一遍。
@Suite("MessageSendingProviding 默认实现")
@MainActor
struct MessageSendingProvidingDefaultsTests {

    @Test("默认实现：不跟踪附件读取")
    func defaultAttachmentReadGateIsNoop() async {
        let sender = MinimalMessageSender()

        #expect(sender.pendingAttachmentReadCount == 0)
        sender.beginAttachmentRead()
        sender.endAttachmentRead()
        await sender.waitForAttachmentReads()
        #expect(sender.pendingAttachmentReadCount == 0)
    }

    @Test("默认实现：观察者注册返回空句柄且可注销")
    func defaultObserverRegistrationReturnsNoopHandle() {
        let sender = MinimalMessageSender()

        let handle = sender.addMessageSenderObserver { _ in
            Issue.record("默认实现不应转发事件")
        }
        handle.cancel()
        handle.cancel()
    }

    @Test("默认实现：携带折叠块的提交退化为无折叠块提交")
    func defaultCollapsedBlockCommitsForwardToLegacyOverloads() async throws {
        let sender = MinimalMessageSender()

        let commit = try #require(
            try sender.commitUserMessage(
                "hello",
                imageAttachments: [],
                fileAttachments: [],
                collapsedBlocks: [CollapsedContentBlock(start: 0, length: 5, title: "粘贴的文本")],
                conversationID: nil
            )
        )
        #expect(sender.synchronousContents == ["hello"])
        #expect(commit.userMessageID != nil)
        #expect(!commit.wasQueued)

        let backgroundCommit = try #require(
            try await sender.commitUserMessageInBackground(
                "world",
                imageAttachments: [],
                fileAttachments: [],
                collapsedBlocks: [CollapsedContentBlock(start: 0, length: 5, title: "粘贴的文本")],
                conversationID: nil
            )
        )
        #expect(sender.backgroundContents == ["world"])
        #expect(backgroundCommit.userMessageID != nil)
    }

    @Test("提交结果与待发消息条目的取值")
    func commitAndPendingMessageValues() {
        let queued = MessageSendCommit(conversationID: UUID(), userMessageID: nil)
        #expect(queued.wasQueued)

        let messageID = UUID()
        let landed = MessageSendCommit(conversationID: UUID(), userMessageID: messageID)
        #expect(!landed.wasQueued)
        #expect(landed.userMessageID == messageID)

        let conversationID = UUID()
        let pending = PendingChatMessage(conversationID: conversationID, content: "hi")
        #expect(pending.conversationID == conversationID)
        #expect(pending.content == "hi")
        #expect(pending.imageAttachments.isEmpty)
        #expect(pending.fileAttachments.isEmpty)
        #expect(pending.collapsedBlocks.isEmpty)
    }
}

// MARK: - 最小发送器

/// 只实现协议必需成员的发送器；其余成员全部走 `MessageSendingProviding` 扩展默认实现。
@MainActor
private final class MinimalMessageSender: MessageSendingProviding {
    var isSending = false
    var pendingImageAttachments: [UserImageAttachment] = []
    var pendingFileAttachments: [UserFileAttachment] = []

    private(set) var synchronousContents: [String] = []
    private(set) var backgroundContents: [String] = []
    private(set) var startedCommits: [MessageSendCommit] = []

    @discardableResult
    func addSendingStateObserver(
        _ callback: @escaping (Bool) -> Void
    ) -> any SendingStateObserverHandle {
        MinimalSendingStateObserverHandle()
    }

    func addImageAttachment(_ attachment: UserImageAttachment) {
        pendingImageAttachments.append(attachment)
    }

    func removeImageAttachment(id: UUID) {
        pendingImageAttachments.removeAll { $0.id == id }
    }

    func clearImageAttachments() {
        pendingImageAttachments = []
    }

    func addFileAttachment(_ attachment: UserFileAttachment) {
        pendingFileAttachments.append(attachment)
    }

    func removeFileAttachment(id: UUID) {
        pendingFileAttachments.removeAll { $0.id == id }
    }

    func clearFileAttachments() {
        pendingFileAttachments = []
    }

    func pendingMessages(for conversationID: UUID) -> [PendingChatMessage] { [] }

    func cancelPendingMessage(id: UUID, in conversationID: UUID) {}

    @discardableResult
    func commitUserMessage(_ content: String, conversationID: UUID?) throws -> MessageSendCommit? {
        synchronousContents.append(content)
        return MessageSendCommit(conversationID: conversationID ?? UUID(), userMessageID: UUID())
    }

    @discardableResult
    func commitUserMessage(
        _ content: String,
        imageAttachments: [UserImageAttachment],
        fileAttachments: [UserFileAttachment],
        conversationID: UUID?
    ) throws -> MessageSendCommit? {
        synchronousContents.append(content)
        return MessageSendCommit(conversationID: conversationID ?? UUID(), userMessageID: UUID())
    }

    func commitUserMessageInBackground(
        _ content: String,
        imageAttachments: [UserImageAttachment],
        fileAttachments: [UserFileAttachment],
        conversationID: UUID?
    ) async throws -> MessageSendCommit? {
        backgroundContents.append(content)
        return MessageSendCommit(conversationID: conversationID ?? UUID(), userMessageID: UUID())
    }

    func startTurn(for commit: MessageSendCommit) async {
        startedCommits.append(commit)
    }

    func sendMessage(_ content: String, conversationID: UUID?) async throws {}

    func sendMessage(
        _ content: String,
        imageAttachments: [UserImageAttachment],
        fileAttachments: [UserFileAttachment],
        conversationID: UUID?
    ) async throws {}

    func cancelCurrentRequest() {}

    @discardableResult
    func resumeTurn(
        in conversationID: UUID,
        request: AgentTurnResumeRequest
    ) async throws -> AgentLoopOutcome {
        .completed
    }
}

@MainActor
private final class MinimalSendingStateObserverHandle: SendingStateObserverHandle {
    func cancel() {}
}
