import Foundation
import KitAgentTool
import ProviderConversation
import ProviderMessage
import SwiftUI
import Testing
@testable import ProviderMessageRendering

// MARK: - Test doubles

/// 只实现协议必需成员的最小实现：观察者注册走扩展里的默认空实现。
@MainActor
private final class MinimalMessageRenderingProvider: MessageRenderingProviding {
    var allRenderers: [MessageRendererItem] = []

    func register(_ renderer: MessageRendererItem) {
        allRenderers.append(renderer)
    }

    func unregister(id: String) {
        allRenderers.removeAll { $0.id == id }
    }

    func renderer(for message: Message) -> MessageRendererItem? {
        allRenderers.first { $0.canRender(message) }
    }
}

@MainActor
private final class MinimalToolCallRenderingProvider: ToolCallRenderingProviding {
    var allRenderers: [any ToolCallRowRenderer] = []

    func register(_ renderer: any ToolCallRowRenderer) {
        allRenderers.append(renderer)
    }

    func unregister(id: String) {
        allRenderers.removeAll { type(of: $0).id == id }
    }

    func renderer(for toolCall: ToolCall) -> (any ToolCallRowRenderer)? {
        allRenderers.first { $0.canRender(toolCall: toolCall) }
    }
}

/// 不声明 `priority`，走协议扩展里的默认值。
private struct DefaultPriorityToolCallRenderer: ToolCallRowRenderer {
    static var id: String { "default-priority" }

    func canRender(toolCall: ToolCall) -> Bool { toolCall.name == "shell" }

    @MainActor
    func render(toolCall: ToolCall, message: ToolCallRowMessageContext) -> AnyView {
        AnyView(EmptyView())
    }
}

private struct ShellOnlyToolCallRenderer: ToolCallRowRenderer {
    static var id: String { "shell-only" }
    static var priority: Int { 5 }

    func canRender(toolCall: ToolCall) -> Bool { toolCall.name == "shell" }

    @MainActor
    func render(toolCall: ToolCall, message: ToolCallRowMessageContext) -> AnyView {
        AnyView(EmptyView())
    }
}

private struct NeverToolCallRenderer: ToolCallRowRenderer {
    static var id: String { "never" }
    static var priority: Int { 9 }

    func canRender(toolCall: ToolCall) -> Bool { false }

    @MainActor
    func render(toolCall: ToolCall, message: ToolCallRowMessageContext) -> AnyView {
        AnyView(EmptyView())
    }
}

// MARK: - Message renderer selection

@MainActor
struct MessageRendererSelectionTests {

    private func makeMessage(preferredRendererID: String? = nil, role: MessageRole = .assistant) -> Message {
        Message(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            conversationID: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            role: role,
            content: "hello",
            createdAt: Date(timeIntervalSince1970: 0),
            preferredRendererID: preferredRendererID
        )
    }

    private func makeItem(
        id: String,
        order: Int = 0,
        canRender: (@Sendable (Message) -> Bool)? = nil
    ) -> MessageRendererItem {
        if let canRender {
            return MessageRendererItem(id: id, order: order, canRender: canRender) { _, _ in
                AnyView(EmptyView())
            }
        }
        // 省略 canRender，走默认值 `{ _ in true }`。
        return MessageRendererItem(id: id, order: order) { _, _ in
            AnyView(EmptyView())
        }
    }

    @Test("按 order 降序排列，无偏好时取第一个可渲染者")
    func picksHighestOrderRenderer() {
        let provider = DefaultMessageRenderingProviding()
        provider.register(makeItem(id: "low", order: 1))
        provider.register(makeItem(id: "high", order: 5))

        #expect(provider.allRenderers.map(\.id) == ["high", "low"])
        #expect(provider.renderer(for: makeMessage())?.id == "high")
    }

    @Test("preferredRendererID 命中时优先使用")
    func prefersExplicitRendererID() {
        let provider = DefaultMessageRenderingProviding()
        provider.register(makeItem(id: "low", order: 1))
        provider.register(makeItem(id: "high", order: 5))

        #expect(provider.renderer(for: makeMessage(preferredRendererID: "low"))?.id == "low")
        #expect(provider.renderer(for: makeMessage(preferredRendererID: "high"))?.id == "high")
    }

    @Test("preferredRendererID 未注册或不可渲染时回退到顺序匹配")
    func fallsBackWhenPreferredUnavailable() {
        let provider = DefaultMessageRenderingProviding()
        provider.register(makeItem(id: "low", order: 1))
        provider.register(makeItem(id: "high", order: 5))
        provider.register(makeItem(id: "picky", order: 10, canRender: { $0.role == .user }))

        // 偏好 ID 不存在。
        #expect(provider.renderer(for: makeMessage(preferredRendererID: "ghost"))?.id == "high")
        // 偏好 ID 存在但 canRender 返回 false。
        #expect(provider.renderer(for: makeMessage(preferredRendererID: "picky"))?.id == "high")
        // 偏好渲染器在 user 角色下可用。
        #expect(provider.renderer(for: makeMessage(preferredRendererID: "picky", role: .user))?.id == "picky")
    }

    @Test("没有任何渲染器时返回 nil")
    func returnsNilWithoutRenderers() {
        let provider = DefaultMessageRenderingProviding()
        #expect(provider.renderer(for: makeMessage()) == nil)

        provider.register(makeItem(id: "picky", order: 1, canRender: { _ in false }))
        #expect(provider.renderer(for: makeMessage()) == nil)
    }

    @Test("默认 canRender 对任何消息都返回 true，render 可被调用")
    func defaultCanRenderAndRender() {
        let item = makeItem(id: "default")
        #expect(item.id == "default")
        #expect(item.order == 0)
        #expect(item.canRender(makeMessage()))
        #expect(item.canRender(makeMessage(role: .user)))

        // render 返回 AnyView；这里只验证它可被安全调用。
        _ = item.render(makeMessage(), .standard)
        _ = item.render(makeMessage(), .zcode)
    }

    @Test("取消观察后不再收到事件，重复取消安全")
    func observerCancellation() {
        let provider = DefaultMessageRenderingProviding()
        var count = 0
        let handle = provider.addMessageRenderingObserver { _ in count += 1 }

        provider.register(makeItem(id: "a"))
        #expect(count == 1)

        provider.unregister(id: "a")
        #expect(count == 2)

        handle.cancel()
        provider.register(makeItem(id: "b"))
        #expect(count == 2)

        // 重复取消是幂等的。
        handle.cancel()
        handle.cancel()
    }

    @Test("协议扩展提供默认的空观察者句柄")
    func defaultObserverHandle() {
        let provider = MinimalMessageRenderingProvider()
        let handle = provider.addMessageRenderingObserver { _ in
            Issue.record("默认实现不应触发回调")
        }
        handle.cancel()
        handle.cancel()

        provider.register(makeItem(id: "a"))
        #expect(provider.allRenderers.count == 1)
        #expect(provider.renderer(for: makeMessage())?.id == "a")
        provider.unregister(id: "a")
        #expect(provider.allRenderers.isEmpty)
    }
}

// MARK: - Tool call renderer selection

@MainActor
struct ToolCallRendererSelectionTests {

    private func makeToolCall(name: String = "shell") -> ToolCall {
        ToolCall(id: "call-1", name: name, arguments: #"{"command":"ls"}"#)
    }

    private func makeContext(verbosityRawValue: String? = nil) -> ToolCallRowMessageContext {
        ToolCallRowMessageContext(
            conversationId: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
            assistantMessageId: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
            verbosityRawValue: verbosityRawValue
        )
    }

    @Test("行上下文保留全部字段，verbosityRawValue 默认 nil")
    func contextFields() {
        let explicit = makeContext(verbosityRawValue: "v2")
        #expect(explicit.verbosityRawValue == "v2")
        #expect(explicit.conversationId == UUID(uuidString: "00000000-0000-0000-0000-000000000003")!)
        #expect(explicit.assistantMessageId == UUID(uuidString: "00000000-0000-0000-0000-000000000004")!)

        let defaulted = makeContext()
        #expect(defaulted.verbosityRawValue == nil)
    }

    @Test("协议扩展提供的默认 priority 为 0")
    func defaultPriorityIsZero() {
        #expect(DefaultPriorityToolCallRenderer.priority == 0)
        #expect(ShellOnlyToolCallRenderer.priority == 5)
    }

    @Test("按 priority 降序排列并选出第一个可渲染者")
    func picksHighestPriorityRenderer() {
        let provider = DefaultToolCallRenderingProviding()
        provider.register(DefaultPriorityToolCallRenderer())
        provider.register(ShellOnlyToolCallRenderer())
        provider.register(NeverToolCallRenderer())

        #expect(provider.allRenderers.count == 3)
        #expect(provider.allRenderers.map { type(of: $0).id } == ["never", "shell-only", "default-priority"])

        let picked = provider.renderer(for: makeToolCall())
        #expect(picked != nil)
        #expect(type(of: picked!).id == "shell-only")

        // 没有渲染器能处理该工具调用。
        #expect(provider.renderer(for: makeToolCall(name: "python")) == nil)
    }

    @Test("同一 id 重复注册整体替换")
    func replacesSameID() {
        let provider = DefaultToolCallRenderingProviding()
        provider.register(ShellOnlyToolCallRenderer())
        provider.register(ShellOnlyToolCallRenderer())
        #expect(provider.allRenderers.count == 1)

        provider.unregister(id: "shell-only")
        #expect(provider.allRenderers.isEmpty)
        #expect(provider.renderer(for: makeToolCall()) == nil)
    }

    @Test("render 可被调用并返回视图")
    func renderIsCallable() {
        let provider = DefaultToolCallRenderingProviding()
        provider.register(DefaultPriorityToolCallRenderer())
        provider.register(ShellOnlyToolCallRenderer())

        for renderer in provider.allRenderers {
            _ = renderer.render(toolCall: makeToolCall(), message: makeContext(verbosityRawValue: "v4"))
        }
    }

    @Test("取消观察后不再收到事件，重复取消安全")
    func observerCancellation() {
        let provider = DefaultToolCallRenderingProviding()
        var count = 0
        let handle = provider.addToolCallRenderingObserver { _ in count += 1 }

        provider.register(ShellOnlyToolCallRenderer())
        #expect(count == 1)

        provider.unregister(id: "shell-only")
        #expect(count == 2)

        handle.cancel()
        provider.register(NeverToolCallRenderer())
        #expect(count == 2)

        handle.cancel()
        handle.cancel()
    }

    @Test("协议扩展提供默认的空观察者句柄")
    func defaultObserverHandle() {
        let provider = MinimalToolCallRenderingProvider()
        let handle = provider.addToolCallRenderingObserver { _ in
            Issue.record("默认实现不应触发回调")
        }
        handle.cancel()
        handle.cancel()

        provider.register(ShellOnlyToolCallRenderer())
        #expect(provider.allRenderers.count == 1)
        #expect(provider.renderer(for: makeToolCall()) != nil)
        provider.unregister(id: "shell-only")
        #expect(provider.allRenderers.isEmpty)
    }
}
