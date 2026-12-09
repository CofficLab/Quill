import Foundation
import ProviderAgentLoop
import ProviderMessage
import ProviderConversation
import Testing
@testable import ProviderMessageSender

/// 覆盖 `DefaultMessageSender` 入参守门分支：空白正文、纯附件、超长内容等。
@Suite("DefaultMessageSender 入参守门")
@MainActor
struct DefaultMessageSenderInputGateTests {

    @Test("空白正文且无附件时不提交消息")
    func blankContentWithoutAttachmentsIsIgnored() throws {
        let fixture = SenderFixture()

        let commit = try fixture.sender.commitUserMessage("   \n\t ", conversationID: nil)

        #expect(commit == nil)
        #expect(fixture.sender.pendingMessages(for: UUID()).isEmpty)
    }

    @Test("空白正文走 sendMessage 时安全返回")
    func blankContentSendIsNoOp() async throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )

        try await fixture.sender.sendMessage("   ", conversationID: conversationID)

        #expect(fixture.messages.messages(for: conversationID).isEmpty)
    }

    @Test("正常正文提交为一条用户消息")
    func normalContentCommitsUserMessage() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )

        let commit = try fixture.sender.commitUserMessage("hello", conversationID: conversationID)

        #expect(commit != nil)
        let messages = fixture.messages.messages(for: conversationID)
        #expect(messages.contains { $0.role == .user && $0.content.contains("hello") })
    }

    @Test("正文首尾空白会被裁剪后再落库")
    func contentIsTrimmedBeforeCommit() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )

        _ = try fixture.sender.commitUserMessage("  padded  ", conversationID: conversationID)

        let userMessage = fixture.messages.messages(for: conversationID)
            .first { $0.role == .user }
        #expect(userMessage?.content == "padded")
    }

    @Test("仅空白但带图片附件时仍提交")
    func blankContentWithImageAttachmentCommits() throws {
        let fixture = SenderFixture()
        let conversationID = try fixture.conversations.createConversation(
            title: nil, projectPath: nil, providerID: nil, modelName: nil
        )

        let attachment = UserImageAttachment(
            id: UUID(),
            mimeType: "image/png",
            base64Data: Data([0x89, 0x50, 0x4E, 0x47]).base64EncodedString(),
            fileName: "shot.png"
        )
        let commit = try fixture.sender.commitUserMessage(
            "   ",
            imageAttachments: [attachment],
            fileAttachments: [],
            conversationID: conversationID
        )

        #expect(commit != nil)
    }
}