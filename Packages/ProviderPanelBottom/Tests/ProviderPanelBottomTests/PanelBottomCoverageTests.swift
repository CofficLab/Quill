import SwiftUI
import Testing
@testable import ProviderPanelBottom

/// 只实现协议必需成员的最小实现：观察者注册与 selectItem 走默认空操作扩展。
@MainActor
private final class MinimalPanelBottomProvider: PanelBottomProviding {
    var items: [PanelBottomItem] = []
    var activeItemID: String?

    func addItems(_ newItems: [PanelBottomItem]) {
        items.append(contentsOf: newItems)
    }

    func removeItems(ownerPluginID: String) {
        items.removeAll { $0.ownerPluginID == ownerPluginID }
    }
}

@Suite("ProviderPanelBottom 补充覆盖")
@MainActor
struct PanelBottomCoverageTests {

    private func item(
        id: String,
        order: Int = 0,
        owner: String = "owner.a",
        systemImage: String? = nil
    ) -> PanelBottomItem {
        PanelBottomItem(
            id: id,
            title: id,
            systemImage: systemImage,
            order: order,
            ownerPluginID: owner
        ) { AnyView(EmptyView()) }
    }

    @Test("makeView 每次调用都会执行视图工厂")
    func makeViewInvokesFactory() {
        var factoryCallCount = 0
        let item = PanelBottomItem(
            id: "terminal",
            title: "Terminal",
            systemImage: "terminal",
            order: 5,
            ownerPluginID: "owner.t"
        ) {
            factoryCallCount += 1
            return AnyView(EmptyView())
        }

        #expect(item.id == "terminal")
        #expect(item.title == "Terminal")
        #expect(item.systemImage == "terminal")
        #expect(item.order == 5)
        #expect(item.ownerPluginID == "owner.t")
        #expect(factoryCallCount == 0)

        _ = item.makeView()
        _ = item.makeView()
        #expect(factoryCallCount == 2)
    }

    @Test("未传 systemImage 时为 nil")
    func defaultSystemImageIsNil() {
        let item = PanelBottomItem(id: "a", title: "A", ownerPluginID: "owner.a") {
            AnyView(EmptyView())
        }
        #expect(item.systemImage == nil)
        #expect(item.order == 0)
        _ = item.makeView()
    }

    @Test("空数组与 nil 选择都是安全的空操作")
    func emptyAddAndNilSelectionAreNoops() {
        var events: [PanelBottomEvent] = []
        let provider = PanelBottomProvider()
        let handle = provider.addPanelBottomObserver { events.append($0) }

        // 空数组直接返回，不发事件。
        provider.addItems([])
        #expect(provider.items.isEmpty)
        #expect(events.isEmpty)

        provider.addItems([item(id: "a"), item(id: "b", order: 10)])
        #expect(events.count == 2)
        #expect(provider.activeItemID == "a")

        // nil 选择被忽略。
        provider.selectItem(id: nil)
        #expect(provider.activeItemID == "a")
        // 选中已激活项被忽略。
        provider.selectItem(id: "a")
        #expect(provider.activeItemID == "a")
        #expect(events.count == 2)

        handle.cancel()
    }

    @Test("协议扩展提供默认的空观察者句柄与空 selectItem")
    func defaultExtensionMembers() {
        let provider = MinimalPanelBottomProvider()
        #expect(provider.hasVisibleItems == false)

        let handle = provider.addPanelBottomObserver { _ in
            Issue.record("默认实现不应触发回调")
        }
        handle.cancel()
        handle.cancel()

        provider.addItems([item(id: "a")])
        #expect(provider.hasVisibleItems == true)
        #expect(provider.activeItemID == nil)

        // 默认 selectItem 是空操作：不改变 activeItemID。
        provider.selectItem(id: "a")
        provider.selectItem(id: nil)
        #expect(provider.activeItemID == nil)

        provider.removeItems(ownerPluginID: "owner.a")
        #expect(provider.hasVisibleItems == false)
    }

    @Test("同权重入口按 id 升序")
    func sortsEqualOrderByID() {
        let provider = PanelBottomProvider()
        provider.addItems([
            item(id: "c", order: 10),
            item(id: "a", order: 10),
            item(id: "b", order: 10),
        ])
        #expect(provider.items.map(\.id) == ["a", "b", "c"])
    }

    @Test("持久化的历史选择失效时回退到首个入口")
    func fallsBackToFirstItemWhenPersistedChoiceMissing() {
        let provider = PanelBottomProvider(loadActiveItemID: { "ghost" })
        provider.addItems([item(id: "b", order: 20), item(id: "a", order: 10)])
        #expect(provider.activeItemID == "a")

        // 已激活入口仍然存在时不再回退。
        provider.addItems([item(id: "c", order: 30)])
        #expect(provider.activeItemID == "a")
    }
}
