import Foundation
import ProviderMessage
import Testing
@testable import ProviderMessageStreaming

/// 只实现协议必需成员的最小实现：观察者注册走扩展里的默认空实现。
@MainActor
private final class MinimalMessageStreamingProvider: MessageStreamingProviding {
    private var rows: [UUID: Message] = [:]
    private var stages: [UUID: MessageStreamingStage] = [:]

    func streamingMessage(for conversationID: UUID) -> Message? { rows[conversationID] }

    func stage(for conversationID: UUID) -> MessageStreamingStage {
        stages[conversationID] ?? .idle
    }

    func start(conversationID: UUID) {
        rows[conversationID] = Message(conversationID: conversationID, role: .assistant, content: "")
        stages[conversationID] = .sending
    }

    func appendContent(_ content: String, conversationID: UUID) {
        guard rows[conversationID] != nil else { return }
        rows[conversationID]?.content += content
        stages[conversationID] = .generating
    }

    func appendThinking(_ content: String, conversationID: UUID) {
        guard rows[conversationID] != nil else { return }
        let existing = rows[conversationID]?.reasoningContent ?? ""
        rows[conversationID]?.reasoningContent = existing + content
        stages[conversationID] = .thinking
    }

    func end(conversationID: UUID) {
        rows[conversationID] = nil
        stages[conversationID] = .idle
    }
}

@Test @MainActor func protocolExtensionProvidesNoopObserverHandle() {
    let provider = MinimalMessageStreamingProvider()
    let conversationID = UUID()

    // 默认实现返回空句柄：取消安全且可重复，不触发任何回调。
    let handle = provider.addMessageStreamingObserver { _ in
        Issue.record("默认实现不应触发回调")
    }
    handle.cancel()
    handle.cancel()

    #expect(provider.stage(for: conversationID) == .idle)
    #expect(provider.streamingMessage(for: conversationID) == nil)

    provider.start(conversationID: conversationID)
    #expect(provider.stage(for: conversationID) == .sending)
    provider.appendContent("x", conversationID: conversationID)
    #expect(provider.stage(for: conversationID) == .generating)
    provider.appendThinking("y", conversationID: conversationID)
    #expect(provider.stage(for: conversationID) == .thinking)
    provider.end(conversationID: conversationID)
    #expect(provider.stage(for: conversationID) == .idle)

    // 通过存在类型访问同样走默认实现。
    let existential: any MessageStreamingProviding = provider
    let secondHandle = existential.addMessageStreamingObserver { _ in }
    secondHandle.cancel()
}

@Test @MainActor func stageAndChangeEnumsExposeStableRawValues() {
    #expect(MessageStreamingStage.idle.rawValue == "idle")
    #expect(MessageStreamingStage.sending.rawValue == "sending")
    #expect(MessageStreamingStage.thinking.rawValue == "thinking")
    #expect(MessageStreamingStage.generating.rawValue == "generating")
    #expect(MessageStreamingStage(rawValue: "thinking") == .thinking)
    #expect(MessageStreamingStage(rawValue: "nope") == nil)

    let id = UUID()
    #expect(MessageStreamingChange.updated(id) == .updated(id))
    #expect(MessageStreamingChange.updated(id) != .updated(UUID()))
}
