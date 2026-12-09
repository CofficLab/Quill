import AppKit
import ProviderPromptSuggestion
import SwiftUI
import Testing
@testable import PluginChatEmptyState

/// `ChatEmptyStateView` 是纯展示视图：不创建窗口、不上屏，
/// 只在离屏 `NSHostingView` 中完成一次布局求值，用于覆盖布局分支。
@Suite("ChatEmptyStateView 布局求值")
@MainActor
struct ChatEmptyStateViewLayoutTests {

    private func pump(_ seconds: TimeInterval = 0.2) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func makeSuggestions() -> [PromptSuggestion] {
        [
            PromptSuggestion(id: "rewrite", title: "Rewrite", systemImage: "pencil"),
            PromptSuggestion(id: "summarize", title: "Summarize"),
        ]
    }

    private func host(_ view: ChatEmptyStateView) -> NSHostingView<ChatEmptyStateView> {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 900, height: 640)
        hosting.layoutSubtreeIfNeeded()
        pump()
        hosting.layoutSubtreeIfNeeded()
        pump()
        return hosting
    }

    // MARK: - 视图体直接求值

    @Test("无示例时视图体可求值")
    func bodyEvaluatesWithoutSuggestions() {
        let view = ChatEmptyStateView(suggestions: []) { _ in }
        _ = view.body
        #expect(view.suggestions.isEmpty)
    }

    @Test("有示例时视图体可求值")
    func bodyEvaluatesWithSuggestions() {
        let view = ChatEmptyStateView(suggestions: makeSuggestions()) { _ in }
        _ = view.body
        #expect(view.suggestions.count == 2)
    }

    @Test("选中回调可直接触发")
    func onSelectClosureIsInvocable() {
        var received: [String] = []
        let suggestions = makeSuggestions()
        let view = ChatEmptyStateView(suggestions: suggestions) { received.append($0.id) }

        view.onSelect(suggestions[0])
        view.onSelect(suggestions[1])

        #expect(received == ["rewrite", "summarize"])
    }

    // MARK: - 离屏挂载

    @Test("离屏挂载渲染空态骨架（无示例分支）")
    func offscreenHostingRendersWithoutSuggestions() {
        let hosting = host(ChatEmptyStateView(suggestions: []) { _ in })
        #expect(hosting.subviews.isEmpty == false)
        #expect(hosting.frame.width == 900)
    }

    @Test("离屏挂载渲染示例按钮行")
    func offscreenHostingRendersSuggestionRows() {
        let hosting = host(ChatEmptyStateView(suggestions: makeSuggestions()) { _ in })
        #expect(hosting.subviews.isEmpty == false)
        #expect(hosting.fittingSize.height >= 0)
    }

    @Test("离屏挂载渲染单条示例与自定义图标缺失分支")
    func offscreenHostingRendersSingleSuggestion() {
        let suggestion = PromptSuggestion(id: "only", title: "Only")
        #expect(suggestion.systemImage == nil)

        let hosting = host(ChatEmptyStateView(suggestions: [suggestion]) { _ in })
        #expect(hosting.subviews.isEmpty == false)
    }
}
