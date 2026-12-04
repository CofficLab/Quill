import Foundation
import Testing
@testable import ProviderMessage

/// `UserAttachments` 快照落盘失败、无法解码的二进制附件、图片附件抽取与折叠块标识的补测。
@Suite("ProviderMessage 附件快照与抽取边界")
@MainActor
struct UserAttachmentCoverageTests {

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumi-attachment-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("快照目录不可写时 materialize 返回 nil")
    func materializeReturnsNilWhenDirectoryIsUnwritable() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        // 用一个普通文件占位，使其下的子目录无法创建。
        let blocker = root.appendingPathComponent("blocker")
        try Data("x".utf8).write(to: blocker)
        let unwritable = blocker.appendingPathComponent("snapshots", isDirectory: true)

        let attachment = UserFileAttachment(
            fileName: "a.bin",
            mimeType: "application/octet-stream",
            base64Data: "AAEC"
        )
        #expect(UserAttachmentSnapshotStore.materialize(attachment, in: unwritable) == nil)
    }

    @Test("既无文本也无快照路径的附件只渲染占位说明")
    func attachmentWithoutTextOrSnapshotRendersPlaceholderOnly() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let content = UserAttachmentMetadata.appendingFileAttachments(
            [UserFileAttachment(fileName: "mystery.bin", mimeType: "application/octet-stream")],
            to: "检查附件",
            snapshotDirectory: root
        )

        #expect(content.contains(#"<attached_file name="mystery.bin""#))
        #expect(content.contains("[Binary file attachment; content is not decoded."))
        #expect(!content.contains("Local file path:"))
        #expect(content.hasPrefix("检查附件"))
    }

    @Test("extractImageAttachments 读取最近一条带图片附件的用户消息")
    func extractLatestUserImageAttachments() {
        let conversationID = UUID()
        let expected = [UserImageAttachment(mimeType: "image/png", base64Data: "QQ==", fileName: "a.png")]
        let older = Message(
            conversationID: conversationID,
            role: .user,
            content: "old",
            metadata: UserAttachmentMetadata.encodeImageAttachments([
                UserImageAttachment(mimeType: "image/jpeg", base64Data: "Qg==")
            ])
        )
        let assistant = Message(conversationID: conversationID, role: .assistant, content: "reply")
        let recent = Message(
            conversationID: conversationID,
            role: .user,
            content: "new",
            metadata: UserAttachmentMetadata.encodeImageAttachments(expected)
        )

        #expect(UserAttachmentMetadata.extractImageAttachments(from: [older, assistant, recent]) == expected)
        #expect(UserAttachmentMetadata.extractImageAttachments(from: [assistant]).isEmpty)
        #expect(
            UserAttachmentMetadata.extractImageAttachments(
                from: [Message(conversationID: conversationID, role: .user, content: "plain")]
            ).isEmpty
        )
        // 元数据存在但内容不是合法 JSON 时回退为空数组。
        let broken = Message(
            conversationID: conversationID,
            role: .user,
            content: "broken",
            metadata: [UserAttachmentMetadata.imageAttachmentsKey: "not-json"]
        )
        #expect(UserAttachmentMetadata.extractImageAttachments(from: [broken]).isEmpty)
    }

    @Test("extractFileAttachments 读取最近一条带文件附件的用户消息")
    func extractLatestUserFileAttachmentsFromHistory() {
        let conversationID = UUID()
        let expected = [UserFileAttachment(fileName: "a.txt", mimeType: "text/plain", textContent: "hi")]
        let message = Message(
            conversationID: conversationID,
            role: .user,
            content: "look",
            metadata: UserAttachmentMetadata.encodeFileAttachments(expected)
        )

        #expect(UserAttachmentMetadata.extractFileAttachments(from: [message]) == expected)
        #expect(UserAttachmentMetadata.extractFileAttachments(from: []).isEmpty)
        #expect(
            UserAttachmentMetadata.extractFileAttachments(
                from: [Message(conversationID: conversationID, role: .assistant, content: "reply")]
            ).isEmpty
        )
    }

    @Test("折叠块标识即起始偏移")
    func collapsedBlockIdentifier() {
        let block = CollapsedContentBlock(start: 7, length: 3, title: "粘贴的文本")
        #expect(block.id == 7)
        #expect(block.systemImage == nil)
        #expect(CollapsedContentBlock(start: 2, length: 1, title: "f", systemImage: "doc").id == 2)
    }
}
