import Foundation
import Testing
@testable import ProviderMessage

/// `MessageModels` 编解码与 `MessageManaging` 默认实现的补测。
@Suite("ProviderMessage 模型编解码与管理器默认实现")
@MainActor
struct MessageModelAndManagerCoverageTests {

    // MARK: - Message Codable

    @Test("Message 编解码往返保留全部字段")
    func messageCodableRoundTrip() throws {
        let conversationID = UUID()
        let turnID = UUID()
        let message = Message(
            conversationID: conversationID,
            role: .assistant,
            content: "正文",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            turnID: turnID,
            metadata: ["k": "v"],
            isError: true,
            providerID: "openai",
            modelName: "gpt-4",
            rawErrorDetail: "detail",
            httpStatusCode: 500,
            httpBody: "body",
            renderKind: "turn-completed",
            preferredRendererID: "renderer",
            toolCallID: "call-1",
            reasoningContent: "thinking",
            redactedThinkingData: ["r1"],
            toolCalls: [
                MessageToolCall(
                    id: "call-1",
                    name: "read_file",
                    arguments: #"{"path":"a.txt"}"#,
                    result: MessageToolResult(
                        content: "ok",
                        duration: 1.5,
                        isError: true,
                        imageAttachments: [MessageImageAttachment(data: "QQ==", mimeType: "image/jpeg")],
                        awaitingUserResponse: true,
                        interactionState: .answered("是")
                    ),
                    displayDescription: "读取文件",
                    authorizationState: "userApproved"
                )
            ],
            inputTokenCount: 10,
            outputTokenCount: 20,
            cachedInputTokenCount: 1,
            cacheWriteInputTokenCount: 2,
            cacheTotalInputTokenCount: 3,
            responseID: "resp",
            requestID: "req",
            rawResponseJSON: "{}",
            rawStreamEventsJSON: "[]",
            stopReason: "end_turn",
            latencyMs: 100,
            timeToFirstTokenMs: 50,
            streamingDurationMs: 500,
            imageAttachments: [MessageImageAttachment(data: "AA==")]
        )

        let data = try JSONEncoder().encode(message)
        let decoded = try JSONDecoder().decode(Message.self, from: data)

        #expect(decoded == message)
        #expect(decoded.turnID == turnID)
        #expect(decoded.httpStatusCode == 500)
        #expect(decoded.redactedThinkingData == ["r1"])
        #expect(decoded.stopReason == "end_turn")
        #expect(decoded.streamingDurationMs == 500)
        #expect(decoded.toolCalls?.first?.displayDescription == "读取文件")
        #expect(decoded.toolCalls?.first?.authorizationState == "userApproved")
        #expect(decoded.toolCalls?.first?.result?.duration == 1.5)
        #expect(decoded.toolCalls?.first?.result?.awaitingUserResponse == true)
        #expect(decoded.toolCalls?.first?.result?.interactionState == .answered("是"))
        #expect(decoded.imageAttachments.first?.mimeType == "image/png")
    }

    @Test("旧数据缺少可选字段时解码为默认值")
    func messageDecodesLegacyJSON() throws {
        let json = """
        {"id":"\(UUID().uuidString)","conversationID":"\(UUID().uuidString)","role":"user","content":"hi","createdAt":0}
        """
        let decoded = try JSONDecoder().decode(Message.self, from: Data(json.utf8))

        #expect(decoded.role == .user)
        #expect(decoded.content == "hi")
        #expect(decoded.metadata.isEmpty)
        #expect(!decoded.isError)
        #expect(decoded.imageAttachments.isEmpty)
        #expect(decoded.toolCalls == nil)
        #expect(decoded.turnID == nil)
        #expect(decoded.latencyMs == nil)
    }

    @Test("MessageToolResult 旧数据解码补齐默认值")
    func toolResultDecodesLegacyJSON() throws {
        let decoded = try JSONDecoder().decode(
            MessageToolResult.self,
            from: Data(#"{"content":"ok"}"#.utf8)
        )
        #expect(decoded.content == "ok")
        #expect(decoded.duration == nil)
        #expect(!decoded.isError)
        #expect(decoded.imageAttachments.isEmpty)
        #expect(!decoded.awaitingUserResponse)
        #expect(decoded.interactionState == nil)
    }

    @Test("MessageToolResult 编码会省略缺省的可选字段")
    func toolResultEncodingOmitsDefaults() throws {
        let minimal = MessageToolResult(content: "ok")
        let data = try JSONEncoder().encode(minimal)
        let object = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        #expect(object.keys.sorted() == ["content"])
        #expect(try JSONDecoder().decode(MessageToolResult.self, from: data) == minimal)
    }

    @Test("工具交互状态与图片附件的取值")
    func interactionStateAndImageAttachment() {
        #expect(MessageToolInteractionState.waiting.answer == nil)
        #expect(MessageToolInteractionState.answered("是").answer == "是")

        let attachment = MessageImageAttachment(data: "QQ==")
        #expect(attachment.mimeType == "image/png")
        #expect(MessageImageAttachment(data: "QQ==", mimeType: "image/jpeg").mimeType == "image/jpeg")

        let call = MessageToolCall(id: "1", name: "n", arguments: "{}")
        #expect(call.result == nil)
        #expect(call.displayDescription == nil)
        #expect(call.authorizationState == nil)
    }

    // MARK: - MessageManaging 默认实现

    /// 只实现协议必需成员的最小管理器；其余全部走 `MessageManaging` 的默认实现。
    @MainActor
    private final class MinimalMessageManager: MessageManaging {
        private var storage: [UUID: [Message]] = [:]
        private(set) var lastAuthorizationState: String? = "unset"

        func messages(for conversationID: UUID) -> [Message] {
            storage[conversationID, default: []].sorted { $0.createdAt < $1.createdAt }
        }

        func message(id: UUID, in conversationID: UUID) -> Message? {
            storage[conversationID]?.first { $0.id == id }
        }

        func lastMessage(in conversationID: UUID) -> Message? {
            messages(for: conversationID).last
        }

        func messageCount(for conversationID: UUID) -> Int {
            storage[conversationID]?.count ?? 0
        }

        func insertMessage(_ message: Message, to conversationID: UUID) {
            storage[conversationID, default: []].append(message)
        }

        func updateMessage(id: UUID, in conversationID: UUID, content: String) {
            guard let index = storage[conversationID]?.firstIndex(where: { $0.id == id }) else { return }
            storage[conversationID]?[index].content = content
        }

        func deleteMessage(id: UUID, in conversationID: UUID) {
            storage[conversationID]?.removeAll { $0.id == id }
        }

        func clearMessages(in conversationID: UUID) {
            storage[conversationID] = []
        }

        func updateToolCallResult(
            _ result: MessageToolResult,
            toolCallID: String,
            assistantMessageID: UUID,
            in conversationID: UUID,
            authorizationState: String?
        ) {
            lastAuthorizationState = authorizationState
            guard let index = storage[conversationID]?.firstIndex(where: { $0.id == assistantMessageID }),
                  let callIndex = storage[conversationID]?[index].toolCalls?
                      .firstIndex(where: { $0.id == toolCallID })
            else { return }
            storage[conversationID]?[index].toolCalls?[callIndex].result = result
        }
    }

    @Test("协议默认实现：快照、LLM 历史、首条用户消息与分页")
    func protocolDefaultSnapshotsAndPaging() async {
        let manager = MinimalMessageManager()
        let conversationID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        var inserted: [Message] = []
        for index in 0..<12 {
            let message = Message(
                conversationID: conversationID,
                role: index == 0 ? .user : .assistant,
                content: index == 0 ? "   " : "reply-\(index)",
                createdAt: base.addingTimeInterval(TimeInterval(index))
            )
            inserted.append(message)
            manager.insertMessage(message, to: conversationID)
        }
        let tool = Message(
            conversationID: conversationID,
            role: .tool,
            content: "tool-result",
            createdAt: base.addingTimeInterval(100)
        )
        manager.insertMessage(tool, to: conversationID)
        let firstRealUser = Message(
            conversationID: conversationID,
            role: .user,
            content: "真实提问",
            createdAt: base.addingTimeInterval(200)
        )
        manager.insertMessage(firstRealUser, to: conversationID)

        #expect(await manager.messagesSnapshot(in: conversationID).count == 14)
        #expect(await manager.messagesForLLM(in: conversationID).count == 14)
        // 默认实现跳过空白用户消息。
        #expect(await manager.firstUserMessage(in: conversationID)?.id == firstRealUser.id)

        // 默认分页排除 tool 消息。
        let latest = manager.messagePage(for: conversationID, limit: 3, beforeMessageID: nil)
        #expect(latest.count == 3)
        #expect(!latest.contains { $0.role == .tool })
        #expect(manager.messagePage(for: conversationID, limit: 3, beforeMessageID: nil, includesToolMessages: true).count == 3)

        let cursor = inserted[5]
        let before = manager.messagePage(for: conversationID, limit: 2, beforeMessageID: cursor.id)
        #expect(before.map(\.id) == [inserted[3].id, inserted[4].id])
        #expect(manager.messagePage(for: conversationID, limit: 2, beforeMessageID: UUID()).isEmpty)
        #expect(
            await manager.messagePageAsync(for: conversationID, limit: 2, beforeMessageID: nil).count == 2
        )
    }

    @Test("协议默认实现：更早消息判定与按日统计占位")
    func protocolDefaultEarlierMessagesAndAggregates() async {
        let manager = MinimalMessageManager()
        let conversationID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        var inserted: [Message] = []
        for index in 0..<12 {
            let message = Message(
                conversationID: conversationID,
                role: .assistant,
                content: "reply-\(index)",
                createdAt: base.addingTimeInterval(TimeInterval(index))
            )
            inserted.append(message)
            manager.insertMessage(message, to: conversationID)
        }

        #expect(manager.hasEarlierMessages(for: conversationID, beforeMessageID: nil))
        #expect(!manager.hasEarlierMessages(for: conversationID, beforeMessageID: inserted[0].id))
        #expect(manager.hasEarlierMessages(for: conversationID, beforeMessageID: inserted[11].id))
        #expect(!manager.hasEarlierMessages(for: conversationID, beforeMessageID: UUID()))
        #expect(await manager.hasEarlierMessagesAsync(for: conversationID, beforeMessageID: nil))

        // 默认实现不提供统计能力。
        #expect(manager.dailyMessageCounts(since: base).isEmpty)
        #expect(await manager.dailyMessageCountsAsync(since: base).isEmpty)
        #expect(manager.dailyTokenCounts(since: base).isEmpty)
        #expect(await manager.dailyTokenCountsAsync(since: base).isEmpty)
        #expect(await manager.dailyMessageCountsAsync(since: base, conversationIDs: nil).isEmpty)
        #expect(await manager.dailyMessageCountsAsync(since: base, conversationIDs: []).isEmpty)
        #expect(await manager.dailyTokenCountsAsync(since: base, conversationIDs: nil).isEmpty)
        #expect(await manager.dailyTokenCountsAsync(since: base, conversationIDs: ["x"]).isEmpty)
    }

    @Test("协议默认实现：空观察者句柄与四参数工具结果更新")
    func protocolDefaultObserversAndToolResult() {
        let manager = MinimalMessageManager()
        let conversationID = UUID()

        let insertedHandle = manager.addMessageInsertedObserver { _, _ in }
        insertedHandle.cancel()
        let changeHandle = manager.addMessageChangeObserver { _ in }
        changeHandle.cancel()

        let assistant = Message(
            conversationID: conversationID,
            role: .assistant,
            content: "",
            toolCalls: [MessageToolCall(id: "call-1", name: "read_file", arguments: "{}")]
        )
        manager.insertMessage(assistant, to: conversationID)

        manager.updateToolCallResult(
            MessageToolResult(content: "done"),
            toolCallID: "call-1",
            assistantMessageID: assistant.id,
            in: conversationID
        )
        #expect(manager.lastAuthorizationState == nil)
        #expect(manager.message(id: assistant.id, in: conversationID)?.toolCalls?.first?.result?.content == "done")

        manager.clearMessages(in: conversationID)
        #expect(manager.messageCount(for: conversationID) == 0)
        #expect(manager.lastMessage(in: conversationID) == nil)
    }

    // MARK: - DefaultMessageManager 其余接口

    @Test("默认管理器：LLM 历史、分页、更早消息、工具结果与清空")
    func defaultManagerRemainingApis() async {
        let manager = DefaultMessageManager()
        let conversationID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_000_000)

        var inserted: [Message] = []
        for index in 0..<12 {
            let message = Message(
                conversationID: conversationID,
                role: index == 0 ? .user : .assistant,
                content: "reply-\(index)",
                createdAt: base.addingTimeInterval(TimeInterval(index))
            )
            inserted.append(message)
            manager.insertMessage(message, to: conversationID)
        }
        let tool = Message(
            conversationID: conversationID,
            role: .tool,
            content: "tool-result",
            createdAt: base.addingTimeInterval(100)
        )
        manager.insertMessage(tool, to: conversationID)

        #expect(await manager.messagesForLLM(in: conversationID).count == 13)
        #expect(manager.lastMessage(in: conversationID)?.id == tool.id)

        let page = manager.messagePage(for: conversationID, limit: 3, beforeMessageID: nil)
        #expect(page.count == 3)
        #expect(!page.contains { $0.role == .tool })
        #expect(
            manager.messagePage(
                for: conversationID,
                limit: 3,
                beforeMessageID: nil,
                includesToolMessages: true
            ).contains { $0.id == tool.id }
        )
        let before = manager.messagePage(for: conversationID, limit: 2, beforeMessageID: inserted[5].id)
        #expect(before.map(\.id) == [inserted[3].id, inserted[4].id])
        #expect(manager.messagePage(for: conversationID, limit: 2, beforeMessageID: UUID()).isEmpty)

        #expect(manager.hasEarlierMessages(for: conversationID, beforeMessageID: nil))
        #expect(!manager.hasEarlierMessages(for: conversationID, beforeMessageID: inserted[0].id))
        #expect(manager.hasEarlierMessages(for: conversationID, beforeMessageID: inserted[11].id))
        #expect(!manager.hasEarlierMessages(for: conversationID, beforeMessageID: UUID()))

        // 工具结果更新：命中 / 未命中消息 / 未命中调用 / 带授权状态。
        let assistant = Message(
            conversationID: conversationID,
            role: .assistant,
            content: "",
            createdAt: base.addingTimeInterval(200),
            toolCalls: [MessageToolCall(id: "call-1", name: "read_file", arguments: "{}")]
        )
        manager.insertMessage(assistant, to: conversationID)
        manager.updateToolCallResult(
            MessageToolResult(content: "done"),
            toolCallID: "call-1",
            assistantMessageID: assistant.id,
            in: conversationID,
            authorizationState: "userApproved"
        )
        let updated = manager.message(id: assistant.id, in: conversationID)?.toolCalls?.first
        #expect(updated?.result?.content == "done")
        #expect(updated?.authorizationState == "userApproved")

        manager.updateToolCallResult(
            MessageToolResult(content: "ignored"),
            toolCallID: "call-1",
            assistantMessageID: UUID(),
            in: conversationID
        )
        manager.updateToolCallResult(
            MessageToolResult(content: "ignored"),
            toolCallID: "missing",
            assistantMessageID: assistant.id,
            in: conversationID
        )
        #expect(manager.message(id: assistant.id, in: conversationID)?.toolCalls?.first?.result?.content == "done")

        manager.clearMessages(in: conversationID)
        #expect(manager.messageCount(for: conversationID) == 0)
        #expect(manager.lastMessage(in: conversationID) == nil)
    }
}
