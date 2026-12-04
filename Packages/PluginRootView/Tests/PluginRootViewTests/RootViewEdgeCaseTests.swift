import Foundation
import KernelCore
import ProviderPanelBottom
import ProviderRailView
import ProviderRootView
import SwiftUI
import Testing
@testable import QuillPluginRootView

/// `LumiRootViewProvider` / `PanelBottomStateStore` / `RootViewPlugin` /
/// `PanelBottomPlugin` 的边界与守卫分支测试。
@Suite("PluginRootView 边界分支")
@MainActor
struct RootViewEdgeCaseTests {

    // MARK: - PanelBottomStateStore

    private func makeTemporaryDirectory() throws -> URL {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("PluginRootViewTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    @Test("PanelBottomStateStore 读写往返")
    func stateStoreRoundTripsActiveItemID() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = PanelBottomStateStore(directory: directory)
        #expect(store.loadActiveItemID() == nil)

        store.saveActiveItemID("editor.preview")
        #expect(store.loadActiveItemID() == "editor.preview")

        // 覆盖写
        store.saveActiveItemID("terminal.main")
        #expect(store.loadActiveItemID() == "terminal.main")

        // nil → 删除文件
        store.saveActiveItemID(nil)
        #expect(store.loadActiveItemID() == nil)
    }

    @Test("PanelBottomStateStore 遇到损坏文件时回退为 nil")
    func stateStoreReturnsNilForCorruptedPayload() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = PanelBottomStateStore(directory: directory)
        let fileURL = directory.appendingPathComponent("active-item.json", isDirectory: false)
        try Data("not-json".utf8).write(to: fileURL)

        #expect(store.loadActiveItemID() == nil)
    }

    @Test("PanelBottomStateStore 目录不存在时静默失败")
    func stateStoreToleratesMissingDirectory() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("PluginRootViewTests-missing-\(UUID().uuidString)", isDirectory: true)
        let store = PanelBottomStateStore(directory: missing)

        // 写入失败不崩溃；读取回退为 nil。
        store.saveActiveItemID("editor.preview")
        #expect(store.loadActiveItemID() == nil)
    }

    // MARK: - RootViewPlugin

    @Test("RootViewPlugin 默认构造器、元数据与覆盖注册")
    func rootViewPluginDefaultInitAndMetadata() throws {
        let plugin = RootViewPlugin()
        #expect(plugin.id == RootViewPlugin.pluginID)
        #expect(plugin.order == 0)
        #expect(plugin.metadata.id == RootViewPlugin.pluginID)
        #expect(plugin.metadata.name == "Root View")
        #expect(plugin.metadata.category == .system)
        #expect(plugin.metadata.stage == .stable)
        #expect(plugin.metadata.policy == .alwaysOn)
        #expect(plugin.provider is LumiRootViewProvider)

        let kernel = KernelCoreContainer()
        // 宿主预先注册的实现会被显式选择覆盖。
        let previous = LumiRootViewProvider()
        previous.setToolbarView(AnyView(Text("previous toolbar")))
        try kernel.registerProvider((any RootViewProviding).self, previous)

        try plugin.onBoot(kernel: kernel)
        let resolved = try #require(kernel.resolveProvider((any RootViewProviding).self))
        #expect(resolved.view(for: .toolbar) == nil)

        // 重复 boot 不触发 providerAlreadyRegistered。
        try plugin.onBoot(kernel: kernel)
        #expect(kernel.resolveProvider((any RootViewProviding).self) != nil)

        try plugin.onShutdown(kernel: kernel)
        #expect(kernel.resolveProvider((any RootViewProviding).self) == nil)
    }

    // MARK: - PanelBottomPlugin

    @Test("PanelBottomPlugin 元数据与重复 boot 复用 provider")
    func panelBottomPluginMetadataAndIdempotentBoot() throws {
        let kernel = KernelCoreContainer()
        let rootView = LumiRootViewProvider()
        try kernel.registerProvider((any RootViewProviding).self, rootView)

        let plugin = PanelBottomPlugin()
        #expect(plugin.id == PanelBottomPlugin.pluginID)
        #expect(plugin.order == 12)
        #expect(plugin.metadata.category == .core)
        #expect(plugin.metadata.policy == .alwaysOn)

        try plugin.onBoot(kernel: kernel)
        let first = try #require(kernel.resolveProvider((any PanelBottomProviding).self))
        first.addItems([
            PanelBottomItem(id: "test.terminal", title: "Terminal", ownerPluginID: "test") {
                AnyView(Text("terminal"))
            }
        ])

        // 重复 boot（不经过 shutdown）：走「已注册 → 复用」分支。
        try plugin.onBoot(kernel: kernel)
        let second = try #require(kernel.resolveProvider((any PanelBottomProviding).self))
        #expect(second.items.map(\.id) == ["test.terminal"])

        try plugin.onShutdown(kernel: kernel)
        // shutdown 后重复 shutdown 不崩溃（容器已卸载）。
        try plugin.onShutdown(kernel: kernel)
    }

    @Test("PanelBottomPlugin 入口未变化时不重复安装容器")
    func panelBottomPluginDoesNotReinstallContainer() throws {
        let kernel = KernelCoreContainer()
        let rootView = LumiRootViewProvider()
        try kernel.registerProvider((any RootViewProviding).self, rootView)

        let plugin = PanelBottomPlugin()
        try plugin.onBoot(kernel: kernel)
        let provider = try #require(kernel.resolveProvider((any PanelBottomProviding).self))

        provider.addItems([
            PanelBottomItem(id: "test.preview", title: "Preview", ownerPluginID: "test") {
                AnyView(Text("preview"))
            }
        ])
        #expect(rootView.view(for: .contentFooter) != nil)

        // 同 id 覆盖更新触发 itemsChanged，但容器已安装 → 守卫直接返回。
        provider.addItems([
            PanelBottomItem(id: "test.preview", title: "Preview 2", ownerPluginID: "test") {
                AnyView(Text("preview 2"))
            }
        ])
        #expect(provider.items.map(\.title) == ["Preview 2"])
        #expect(rootView.view(for: .contentFooter) != nil)

        // 撤回不存在的 owner 不产生事件，容器保持安装。
        provider.removeItems(ownerPluginID: "unknown")
        #expect(rootView.view(for: .contentFooter) != nil)

        provider.removeItems(ownerPluginID: "test")
        #expect(rootView.view(for: .contentFooter) == nil)

        try plugin.onShutdown(kernel: kernel)
    }

    @Test("PanelBottomPlugin 重复 boot 后 shutdown 仍残留旧观察者（syncFooterContainer 无 provider 分支）")
    func panelBottomPluginStaleObserverAfterDoubleBoot() throws {
        let kernel = KernelCoreContainer()
        let rootView = LumiRootViewProvider()
        try kernel.registerProvider((any RootViewProviding).self, rootView)

        let plugin = PanelBottomPlugin()
        try plugin.onBoot(kernel: kernel)
        try plugin.onBoot(kernel: kernel)
        try plugin.onShutdown(kernel: kernel)

        // 现状：第二次 onBoot 覆盖 observationHandle 而未取消旧句柄，
        // 旧观察者仍注册在 provider 上；shutdown 后 plugin.provider 已为 nil，
        // 入口变化触发 syncFooterContainer 的 `guard let provider` 早退分支。
        let provider = try #require(kernel.resolveProvider((any PanelBottomProviding).self))
        provider.addItems([
            PanelBottomItem(id: "test.preview", title: "Preview", ownerPluginID: "test") {
                AnyView(Text("preview"))
            }
        ])
        #expect(rootView.view(for: .contentFooter) == nil)

        provider.removeItems(ownerPluginID: "test")
    }

    @Test("PanelBottomPlugin 无 RootViewProviding 时仍可启动与关闭")
    func panelBottomPluginBootsWithoutRootView() throws {        let kernel = KernelCoreContainer()
        let plugin = PanelBottomPlugin()

        try plugin.onBoot(kernel: kernel)
        let provider = try #require(kernel.resolveProvider((any PanelBottomProviding).self))
        provider.addItems([
            PanelBottomItem(id: "test.preview", title: "Preview", ownerPluginID: "test") {
                AnyView(Text("preview"))
            }
        ])
        provider.removeItems(ownerPluginID: "test")

        try plugin.onShutdown(kernel: kernel)
    }

    // MARK: - LumiRootViewProvider 守卫与事件

    @Test("叠层增删在数量不变时不发布事件")
    func overlayMutationsWithoutCountChangeSkipEvents() {
        let provider = LumiRootViewProvider()
        var events: [String] = []
        let handle = provider.addRootViewObserver { event in
            if case .overlaysChanged = event { events.append("overlays") }
        }
        defer { handle.cancel() }

        // 空数组 → 无变化。
        provider.addOverlays([])
        #expect(events.isEmpty)

        provider.addOverlays([RootOverlayItem(id: "a", order: 1) { $0 }])
        #expect(events == ["overlays"])

        // 同 id 重复添加被去重 → 无变化。
        provider.addOverlays([RootOverlayItem(id: "a", order: 5) { $0 }])
        #expect(events == ["overlays"])
        #expect(provider.overlays.map(\.id) == ["a"])

        // 移除不存在的 id → 无变化。
        provider.removeOverlays(ids: ["missing"])
        #expect(events == ["overlays"])

        provider.removeOverlays(ids: ["a"])
        #expect(events == ["overlays", "overlays"])
        #expect(provider.overlays.isEmpty)
    }

    @Test("Rail 视图撤回与恢复时保留最近一次显隐")
    func railViewReplacementPreservesLastVisibility() {
        let provider = LumiRootViewProvider()

        provider.setRailViewVisible(false)
        provider.setRailView(AnyView(Text("rail")))
        // railView 之前为 nil → 用最近一次显隐恢复。
        #expect(provider.isRailViewVisible == false)

        provider.setRailViewVisible(true)
        #expect(provider.isRailViewVisible)

        // 撤回（宿主级临时替换）→ 立即隐藏，但记忆值保持 true。
        provider.setRailView(nil)
        #expect(provider.isRailViewVisible == false)

        // 重新注入 → 恢复为 true。
        provider.setRailView(AnyView(Text("rail")))
        #expect(provider.isRailViewVisible)

        // 相同显隐值重复设置不发布事件。
        var events = 0
        let handle = provider.addRootViewObserver { event in
            if case .railViewVisibilityChanged = event { events += 1 }
        }
        provider.setRailViewVisible(true)
        #expect(events == 0)
        handle.cancel()
    }

    @Test("Rail 区块注册后的 hasRailContent 现状（sections 变更不发类型化事件）")
    func railSectionsDoNotRefreshHasRailContent() {
        let provider = LumiRootViewProvider()
        let rail = DefaultRailViewProviding()
        provider.bindRailViewVisibility(to: rail)
        #expect(!provider.hasRailContent)

        rail.registerSections([
            RailSectionItem(id: "section", order: 0) { Text("section") }
        ])
        // 现状：registerSections 只走 Combine 发布，不发类型化事件，
        // 因此 LumiRootViewProvider 不会重新求值 hasRailContent（滞后）。
        #expect(rail.hasVisibleSections)
        #expect(!provider.hasRailContent)

        // tab 注册会发事件 → 重新求值（tabs + sections 任一存在即可）。
        rail.registerTabs([
            RailTabItem(id: "rail", category: .general, title: "Rail", systemImage: "sidebar") { Text("Rail") },
        ])
        #expect(provider.hasRailContent)

        rail.removeTabs(ids: ["rail"])
        // sections 仍在 → 仍判定为有内容。
        #expect(provider.hasRailContent)

        // 撤回 sections 同样不发类型化事件 → hasRailContent 保持陈旧值 true。
        rail.removeSections(ids: ["section"])
        #expect(!rail.hasVisibleSections)
        #expect(provider.hasRailContent)
    }

    @Test("Rail 宽度事件异步转发到根视图事件")
    func railWidthChangedEventIsForwarded() async {
        let provider = LumiRootViewProvider()
        let rail = DefaultRailViewProviding()
        var events: [RailViewWidth] = []
        let handle = provider.addRootViewObserver { event in
            if case let .railWidthChanged(width) = event { events.append(width) }
        }
        defer { handle.cancel() }

        var resized: CGFloat?
        provider.bindRailViewWidth(to: rail, onResize: { resized = $0 })
        #expect(provider.railWidth == .standard)

        let width = RailViewWidth(minWidth: 200, idealWidth: 300, maxWidth: 400)
        rail.activateWidthProfile(ownerID: "plugin.rail", recommended: width)
        await Task.yield()
        await Task.yield()
        #expect(provider.railWidth == width)
        #expect(events.contains(width))

        provider.saveRailViewWidth(333)
        #expect(resized == 333)

        // 非宽度事件被忽略。
        rail.setVisibleCategories([])
        await Task.yield()
    }

    @Test("Content Footer 高度 profile 的空 owner 与停用分支")
    func contentFooterHeightProfileGuards() {
        let provider = LumiRootViewProvider()
        var events: [String] = []
        let handle = provider.addRootViewObserver { event in
            if case .contentFooterHeightChanged = event { events.append("height") }
        }
        defer { handle.cancel() }

        // 空 ownerID → 直接返回。
        provider.activateContentFooterHeightProfile(
            ownerID: "",
            recommended: ContentFooterHeight(minHeight: 100, idealHeight: 200, maxHeight: 300),
            store: nil
        )
        #expect(events.isEmpty)

        // 无活跃 profile 时保存被忽略。
        provider.saveCurrentContentFooterHeight(150)
        #expect(events.isEmpty)

        let recommended = ContentFooterHeight(minHeight: 100, idealHeight: 200, maxHeight: 300)
        provider.activateContentFooterHeightProfile(
            ownerID: "plugin.a",
            recommended: recommended,
            store: nil
        )
        #expect(provider.contentFooterHeight == recommended)
        #expect(events.count == 1)

        // 相同值再次激活 → 不重复发布。
        provider.activateContentFooterHeightProfile(
            ownerID: "plugin.a",
            recommended: recommended,
            store: nil
        )
        #expect(events.count == 1)

        // 保存相同（未夹取）高度 → 不发布。
        provider.saveCurrentContentFooterHeight(200)
        #expect(events.count == 1)

        provider.saveCurrentContentFooterHeight(250)
        #expect(provider.contentFooterHeight.idealHeight == 250)
        #expect(events.count == 2)

        // owner 不匹配 → 停用被忽略。
        provider.deactivateContentFooterHeightProfile(ownerID: "plugin.other")
        #expect(provider.contentFooterHeight.idealHeight == 250)

        provider.deactivateContentFooterHeightProfile(ownerID: "plugin.a")
        #expect(provider.contentFooterHeight == .standard)
        #expect(events.count == 3)

        // 重复停用（profile 已清空）→ 直接返回。
        provider.deactivateContentFooterHeightProfile(ownerID: "plugin.a")
        #expect(events.count == 3)
    }

    @Test("内容区与 Header 显隐守卫")
    func contentAndHeaderVisibilityGuards() {
        let provider = LumiRootViewProvider()
        var events: [String] = []
        let handle = provider.addRootViewObserver { event in
            switch event {
            case .contentViewVisibilityChanged: events.append("content")
            case .contentHeaderVisibilityChanged: events.append("header")
            case .contentFooterVisibilityChanged: events.append("footer")
            default: break
            }
        }
        defer { handle.cancel() }

        provider.setContentViewHidden(true)
        provider.setContentViewHidden(true)
        provider.setContentViewHidden(false)

        provider.setContentHeaderViewHidden(true)
        provider.setContentHeaderViewHidden(true)
        provider.setContentHeaderViewHidden(false)

        provider.setContentFooterViewHidden(true)
        provider.setContentFooterViewHidden(true)
        provider.setContentFooterViewHidden(false)

        #expect(events == ["content", "content", "header", "header", "footer", "footer"])
        #expect(!provider.isContentViewHidden)
        #expect(!provider.isContentHeaderViewHidden)
        #expect(!provider.isContentFooterViewHidden)
    }

    @Test("视图注入守卫覆盖全部插槽")
    func injectionGuardsCoverAllSlots() {
        let provider = LumiRootViewProvider()
        var events: [String] = []
        let handle = provider.addRootViewObserver { event in
            switch event {
            case .toolbarViewChanged: events.append("toolbar")
            case .activityBarViewChanged: events.append("activity")
            case .railViewChanged: events.append("rail")
            case .contentHeaderViewChanged: events.append("header")
            case .contentViewChanged: events.append("content")
            case .contentFooterViewChanged: events.append("footer")
            default: break
            }
        }
        defer { handle.cancel() }

        // 首次注入 → 各一次事件；重复注入同状态被跳过。
        provider.setToolbarView(AnyView(Text("t")))
        provider.setToolbarView(AnyView(Text("t")))
        provider.setActivityBarView(AnyView(Text("a")))
        provider.setActivityBarView(AnyView(Text("a")))
        provider.setRailView(AnyView(Text("r")))
        provider.setRailView(AnyView(Text("r")))
        provider.setContentHeaderView(AnyView(Text("h")))
        provider.setContentHeaderView(AnyView(Text("h")))
        provider.setContentView(AnyView(Text("c")))
        provider.setContentView(AnyView(Text("c")))
        provider.setContentFooterView(AnyView(Text("f")))
        provider.setContentFooterView(AnyView(Text("f")))

        #expect(events == ["toolbar", "activity", "rail", "header", "content", "footer"])

        // 全部清空。
        provider.setToolbarView(nil)
        provider.setActivityBarView(nil)
        provider.setRailView(nil)
        provider.setContentHeaderView(nil)
        provider.setContentView(nil)
        provider.setContentFooterView(nil)
        #expect(events.count == 12)
        #expect(!provider.hasActiveContent)
    }

    @Test("Trailing pane 注入守卫与活跃内容判定")
    func trailingPaneGuardAndActiveContent() {
        let provider = LumiRootViewProvider()
        var events = 0
        let handle = provider.addRootViewObserver { event in
            if case .trailingPaneChanged = event { events += 1 }
        }
        defer { handle.cancel() }

        let pane = RootTrailingPane(id: "chat", content: AnyView(Text("chat")))
        provider.setTrailingPane(pane)
        #expect(events == 1)

        // 同一实例重复注入 → 跳过。
        provider.setTrailingPane(pane)
        #expect(events == 1)

        #expect(provider.hasActiveContent)

        provider.setTrailingPane(nil)
        #expect(events == 2)
        #expect(!provider.hasActiveContent)

        // 仅 header 注入也算活跃内容。
        provider.setContentHeaderView(AnyView(Text("header")))
        #expect(provider.hasActiveContent)
    }

    @Test("makeRootView 组合叠层并返回 AnyView")
    func makeRootViewWrapsOverlays() {
        let provider = LumiRootViewProvider()
        var wrapped = 0
        provider.addOverlays([
            RootOverlayItem(id: "wrap", order: 0) { root in
                wrapped += 1
                return root
            }
        ])

        let view = provider.makeRootView()
        #expect(type(of: view) == AnyView.self)
        // 叠层包装在 RootOverlayHostView 求值时才执行，这里只验证可构造。
        #expect(wrapped == 0)
    }
}
