import LumiUI
import ProviderPanelBottom
import ProviderRootView
import SwiftUI
import Testing
@testable import QuillPluginRootView

/// SwiftUI 视图体的确定性求值测试。
///
/// 视图体（`body`）是纯值构造：直接对视图实例求值 `body` 即可执行全部布局分支，
/// 无需挂载到真实窗口/屏幕，也不需要渲染后端参与。
@Suite("PluginRootView 视图体求值")
@MainActor
struct RootViewBodyEvaluationTests {

    @Test("ContentPlaceholderView 视图体可求值")
    func contentPlaceholderBodyEvaluates() {
        _ = ContentPlaceholderView().body
    }

    @Test("RootWelcomeView 视图体可求值")
    func rootWelcomeBodyEvaluates() {
        _ = RootWelcomeView().body
    }

    @Test("RootMainContentView 覆盖全部布局分支")
    func rootMainContentBodyEvaluatesAllBranches() {
        let visiblePane = RootViewPane(id: "pane", isVisible: true, content: AnyView(Text("pane")))
        let hiddenPane = RootViewPane(id: "pane", isVisible: false, content: AnyView(Text("pane")))

        // 1. 内容隐藏 + trailing pane 可见
        _ = RootMainContentView(
            contentHeaderView: nil,
            isContentHeaderViewHidden: false,
            contentView: nil,
            contentFooterView: nil,
            isContentViewHidden: true,
            trailingPane: visiblePane
        ).body

        // 2. 内容隐藏 + trailing pane 不可见
        _ = RootMainContentView(
            contentHeaderView: nil,
            isContentHeaderViewHidden: false,
            contentView: nil,
            contentFooterView: nil,
            isContentViewHidden: true,
            trailingPane: hiddenPane
        ).body

        // 3. 有主内容 + trailing pane 可见（header + footer + content 全注入）
        _ = RootMainContentView(
            contentHeaderView: AnyView(Text("header")),
            isContentHeaderViewHidden: false,
            contentView: AnyView(Text("content")),
            contentFooterView: AnyView(Text("footer")),
            isContentFooterViewHidden: false,
            contentFooterHeight: ContentFooterHeight(minHeight: 120, idealHeight: 280, maxHeight: 520),
            onContentFooterResize: { _ in },
            isContentViewHidden: false,
            trailingPane: visiblePane
        ).body

        // 4. 有主内容 + trailing pane 不可见
        _ = RootMainContentView(
            contentHeaderView: AnyView(Text("header")),
            isContentHeaderViewHidden: false,
            contentView: AnyView(Text("content")),
            contentFooterView: AnyView(Text("footer")),
            isContentFooterViewHidden: false,
            isContentViewHidden: false,
            trailingPane: hiddenPane
        ).body

        // 5. 无主内容 + trailing pane 可见（trailing pane 独占）
        _ = RootMainContentView(
            contentHeaderView: nil,
            isContentHeaderViewHidden: false,
            contentView: nil,
            contentFooterView: nil,
            isContentViewHidden: false,
            trailingPane: visiblePane
        ).body

        // 6. 无 trailing pane（nil → 内部占位 pane）+ 无主内容
        _ = RootMainContentView(
            contentHeaderView: nil,
            isContentHeaderViewHidden: false,
            contentView: nil,
            contentFooterView: nil,
            isContentViewHidden: false,
            trailingPane: nil
        ).body

        // 7. 仅 header（footer 隐藏）分支
        _ = RootMainContentView(
            contentHeaderView: AnyView(Text("header")),
            isContentHeaderViewHidden: false,
            contentView: nil,
            contentFooterView: AnyView(Text("footer")),
            isContentFooterViewHidden: true,
            isContentViewHidden: false,
            trailingPane: hiddenPane
        ).body

        // 8. header 被隐藏 → 走纯 mainContent 分支
        _ = RootMainContentView(
            contentHeaderView: AnyView(Text("header")),
            isContentHeaderViewHidden: true,
            contentView: AnyView(Text("content")),
            contentFooterView: nil,
            isContentViewHidden: false,
            trailingPane: hiddenPane
        ).body

        // 9. 仅 footer（被隐藏）+ 无 header / content → hasMainContent 需走完 footer 子句
        _ = RootMainContentView(
            contentHeaderView: nil,
            isContentHeaderViewHidden: false,
            contentView: nil,
            contentFooterView: AnyView(Text("footer")),
            isContentFooterViewHidden: true,
            isContentViewHidden: false,
            trailingPane: visiblePane
        ).body
    }

    @Test("WorkbenchSplitView 覆盖 Rail / 欢迎 / 主内容分支")
    func workbenchSplitViewBodyEvaluatesAllBranches() {
        let provider = LumiRootViewProvider()
        let view = WorkbenchSplitView(provider: provider)

        // 无 Rail、无内容 → 欢迎占位
        _ = view.body

        // 有内容、无 Rail
        provider.setContentView(AnyView(Text("content")))
        _ = view.body

        // 有 Rail + 有内容
        provider.setRailView(AnyView(Text("rail")))
        provider.setRailViewVisible(true)
        _ = view.body

        // 有 Rail、无内容
        provider.setContentView(nil)
        _ = view.body

        // Rail 视图被撤回（保留 lastRailViewVisibility）
        provider.setRailView(nil)
        _ = view.body
    }

    @Test("DefaultRootHostView 视图体可求值")
    func defaultRootHostViewBodyEvaluates() {
        let provider = LumiRootViewProvider()
        let view = DefaultRootHostView(provider: provider)
        _ = view.body

        provider.setToolbarView(AnyView(Text("toolbar")))
        provider.setActivityBarView(AnyView(Text("activity")))
        _ = view.body
    }

    @Test("PanelBottomView 视图体可求值")
    func panelBottomViewBodyEvaluates() {
        let provider = PanelBottomProvider()
        let view = PanelBottomView(provider: provider)

        _ = view.body

        provider.addItems([
            PanelBottomItem(id: "preview", title: "Preview", ownerPluginID: "test") {
                AnyView(Text("preview"))
            },
            PanelBottomItem(id: "terminal", title: "Terminal", systemImage: "terminal", ownerPluginID: "test") {
                AnyView(Text("terminal"))
            },
        ])

        _ = view.body
    }

    @Test("PanelBottomItemPresentation 激活与隐藏入口的呈现参数")
    func panelBottomItemPresentationValues() {
        let active = PanelBottomItemPresentation(itemID: "a", activeItemID: "a")
        let inactive = PanelBottomItemPresentation(itemID: "b", activeItemID: "a")
        let none = PanelBottomItemPresentation(itemID: "a", activeItemID: nil)

        #expect(active.isActive)
        #expect(active.opacity == 1)
        #expect(active.allowsHitTesting)
        #expect(active.zIndex == 1)

        #expect(!inactive.isActive)
        #expect(inactive.opacity == 0)
        #expect(!inactive.allowsHitTesting)
        #expect(inactive.zIndex == 0)

        #expect(!none.isActive)
    }
}
