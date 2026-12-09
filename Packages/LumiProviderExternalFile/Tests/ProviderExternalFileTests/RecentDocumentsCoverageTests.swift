import Foundation
import ProviderExternalFile
import Testing

@MainActor
struct RecentDocumentsCoverageTests {

    private func url(_ name: String) -> URL {
        URL(fileURLWithPath: "/tmp/recent/\(name)")
    }

    @Test("条目派生属性：id / name / 父目录路径")
    func itemDerivedProperties() {
        let openedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let item = RecentDocumentItem(
            url: url("a.docx"),
            openedAt: openedAt,
            sourceID: "word"
        )

        #expect(item.id == url("a.docx"))
        #expect(item.name == "a.docx")
        #expect(item.parentDirectoryPath == "/tmp/recent")
        #expect(item.sourceID == "word")
        #expect(item.openedAt == openedAt)

        // Hashable / Equatable 合成实现。
        let same = RecentDocumentItem(url: url("a.docx"), openedAt: openedAt, sourceID: "word")
        #expect(item == same)
        #expect(Set([item, same]).count == 1)
        #expect(item != RecentDocumentItem(url: url("b.docx"), openedAt: openedAt, sourceID: "word"))
    }

    @Test("同一条目在后续上报中靠后时保留已有的更新时间")
    func keepsNewerExistingTimestamp() {
        let catalog = DefaultRecentDocumentsProviding()
        let target = url("kept.docx")

        // 第一次上报：target 位于列表首位（最新）。
        catalog.replace(sourceID: "word", urls: [target])
        let firstOpenedAt = catalog.items.first { $0.name == "kept.docx" }?.openedAt
        #expect(firstOpenedAt != nil)

        // 第二次上报：target 被挤到很靠后的位置，候选时间明显更旧；
        // 已有时间更新，因此必须保留，而不是被回拨。
        let fillers = (0..<38).map { url("filler-\($0).docx") }
        catalog.replace(sourceID: "word", urls: fillers + [target])

        let kept = catalog.items.first { $0.name == "kept.docx" }
        #expect(kept?.openedAt == firstOpenedAt)
        #expect(catalog.items.count == 39)
    }

    @Test("超出上限时裁剪最旧的条目")
    func trimsBeyondLimit() {
        let catalog = DefaultRecentDocumentsProviding()
        let urls = (0..<45).map { url("doc-\($0).docx") }

        catalog.replace(sourceID: "word", urls: urls)

        #expect(catalog.items.count == 40)
        // 保留的是列表前 40 个（最新），最旧的被丢弃。
        #expect(catalog.items.map(\.name).contains("doc-0.docx"))
        #expect(!catalog.items.map(\.name).contains("doc-44.docx"))
        #expect(catalog.items.map(\.openedAt) == catalog.items.map(\.openedAt).sorted(by: >))

        // 再上报一个来源：仍然被裁剪到上限，且被裁剪的条目不会复活。
        catalog.replace(sourceID: "image", urls: [url("only.png")])
        #expect(catalog.items.count == 40)
        #expect(catalog.items.first?.name == "only.png")
        #expect(!catalog.items.map(\.name).contains("doc-44.docx"))
    }

    @Test("移除不存在的来源不触发通知，重复取消句柄安全")
    func removingUnknownSourceDoesNotNotify() {
        let catalog = DefaultRecentDocumentsProviding()
        var notifications = 0
        let handle = catalog.addObserver { notifications += 1 }

        catalog.replace(sourceID: "word", urls: [url("a.docx")])
        #expect(notifications == 1)

        catalog.remove(sourceID: "ghost")
        #expect(notifications == 1)
        #expect(catalog.items.map(\.name) == ["a.docx"])

        handle.cancel()
        handle.cancel()
        catalog.replace(sourceID: "word", urls: [url("b.docx")])
        #expect(notifications == 1)
        #expect(catalog.items.map(\.name) == ["b.docx"])
    }

    @Test("观察者句柄释放后被弱引用包装自动清理")
    func releasedObserverIsDropped() {
        let catalog = DefaultRecentDocumentsProviding()
        var notifications = 0

        var handle: (any RecentDocumentsObserverHandle)? = catalog.addObserver { notifications += 1 }
        catalog.replace(sourceID: "word", urls: [url("a.docx")])
        #expect(notifications == 1)

        // 释放句柄：WeakObserver 里的弱引用变为 nil，下次 notify 时被清理。
        handle = nil
        catalog.replace(sourceID: "word", urls: [url("b.docx")])
        #expect(notifications == 1)
        _ = handle
    }
}
