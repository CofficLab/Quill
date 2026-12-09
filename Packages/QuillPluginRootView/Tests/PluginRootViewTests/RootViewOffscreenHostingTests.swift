import AppKit
import LumiUI
import ProviderPanelBottom
import ProviderRootView
import SwiftUI
import Testing
@testable import QuillPluginRootView

/// 离屏挂载（`NSHostingView`，不创建窗口、不上屏）触发的生命周期与懒加载分支测试。
///
/// 覆盖纯 `body` 求值无法到达的部分：`onAppear` / `onChange` 回调、
/// `GeometryReader` 内容闭包、`ForEach` 内容闭包与 `@State` 驱动的重绘。
@Suite("PluginRootView 离屏挂载")
@MainActor
struct RootViewOffscreenHostingTests {

    private func pump(_ seconds: TimeInterval = 0.15) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    @Test("根视图离屏挂载触发 onAppear 与叠层包装")
    func hostingRootViewTriggersLifecycle() {
        let provider = LumiRootViewProvider()
        provider.setToolbarView(AnyView(Text("toolbar")))
        provider.setActivityBarView(AnyView(Text("activity")))
        provider.setRailView(AnyView(Text("rail")))
        provider.setRailViewVisible(true)
        provider.setContentHeaderView(AnyView(Text("header")))
        provider.setContentView(AnyView(Text("content")))
        provider.setContentFooterView(AnyView(Text("footer")))
        provider.setTrailingPane(RootTrailingPane(id: "chat", content: AnyView(Text("chat"))))

        var wrapped = 0
        provider.addOverlays([
            RootOverlayItem(id: "wrap", order: 0) { root in
                wrapped += 1
                return root
            }
        ])

        let host = NSHostingView(rootView: provider.makeRootView())
        host.frame = NSRect(x: 0, y: 0, width: 1280, height: 800)
        host.layoutSubtreeIfNeeded()
        pump()
        host.layoutSubtreeIfNeeded()

        #expect(wrapped > 0)

        // 挂载后继续注入 / 撤回，驱动 onAppear 注册的观察者回调与叠层重建。
        provider.setToolbarView(nil)
        provider.setToolbarView(AnyView(Text("toolbar 2")))
        provider.setActivityBarView(nil)
        provider.setActivityBarView(AnyView(Text("activity 2")))
        provider.addOverlays([
            RootOverlayItem(id: "wrap2", order: 10) { root in
                wrapped += 1
                return root
            }
        ])
        provider.removeOverlays(ids: ["wrap2"])
        pump()
        host.layoutSubtreeIfNeeded()
        #expect(wrapped > 1)
    }

    @Test("无活跃内容时离屏挂载欢迎占位（含径向渐变背景）")
    func hostingWelcomePlaceholder() {
        let provider = LumiRootViewProvider()
        provider.setRailView(AnyView(Text("rail")))
        provider.setRailViewVisible(true)

        let host = NSHostingView(rootView: provider.makeRootView())
        host.frame = NSRect(x: 0, y: 0, width: 1280, height: 800)
        host.layoutSubtreeIfNeeded()
        pump()
        host.layoutSubtreeIfNeeded()

        #expect(!provider.hasActiveContent)
    }

    @Test("离屏挂载底部面板触发入口懒加载与切换")
    func hostingPanelBottomMountsActiveItem() {
        let provider = PanelBottomProvider()
        provider.addItems([
            PanelBottomItem(id: "preview", title: "Preview", ownerPluginID: "test") {
                AnyView(Text("preview"))
            },
            PanelBottomItem(id: "terminal", title: "Terminal", systemImage: "terminal", ownerPluginID: "test") {
                AnyView(Text("terminal"))
            },
        ])
        provider.selectItem(id: "terminal")

        let host = NSHostingView(rootView: PanelBottomView(provider: provider))
        host.frame = NSRect(x: 0, y: 0, width: 1280, height: 400)
        host.layoutSubtreeIfNeeded()
        pump()
        host.layoutSubtreeIfNeeded()

        #expect(provider.activeItemID == "terminal")

        // onChange(of: activeItemID)：切换到未挂载入口 → 新增挂载。
        provider.selectItem(id: "preview")
        pump()
        host.layoutSubtreeIfNeeded()

        // 再次切回已挂载入口 → mountActiveItem 幂等返回。
        provider.selectItem(id: "terminal")
        pump()
        host.layoutSubtreeIfNeeded()

        // 全部撤回 → activeItemID 变 nil。
        provider.removeItems(ownerPluginID: "test")
        pump()
        host.layoutSubtreeIfNeeded()
        #expect(provider.activeItemID == nil)
    }

    @Test("离屏挂载无入口的底部面板")
    func hostingEmptyPanelBottom() {
        let provider = PanelBottomProvider()
        let host = NSHostingView(rootView: PanelBottomView(provider: provider))
        host.frame = NSRect(x: 0, y: 0, width: 1280, height: 400)
        host.layoutSubtreeIfNeeded()
        pump()
        host.layoutSubtreeIfNeeded()

        #expect(provider.activeItemID == nil)
        #expect(!provider.hasVisibleItems)
    }
}
