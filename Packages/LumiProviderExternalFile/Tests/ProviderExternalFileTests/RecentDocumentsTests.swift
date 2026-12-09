import Foundation
import ProviderExternalFile
import Testing

@MainActor
struct RecentDocumentsTests {
    @Test("merges sources by publish recency")
    func mergesByRecency() {
        let catalog = DefaultRecentDocumentsProviding()
        catalog.replace(sourceID: "word", urls: [URL(fileURLWithPath: "/tmp/a.docx")])
        catalog.replace(sourceID: "markdown", urls: [URL(fileURLWithPath: "/tmp/b.md")])

        #expect(catalog.items.map(\.name) == ["b.md", "a.docx"])
    }

    @Test("keeps the per-source ordering")
    func keepsPerSourceOrder() {
        let catalog = DefaultRecentDocumentsProviding()
        catalog.replace(
            sourceID: "word",
            urls: [URL(fileURLWithPath: "/tmp/new.docx"), URL(fileURLWithPath: "/tmp/old.docx")]
        )

        #expect(catalog.items.map(\.name) == ["new.docx", "old.docx"])
    }

    @Test("replace drops stale entries of the same source only")
    func replaceDropsStaleOfSameSource() {
        let catalog = DefaultRecentDocumentsProviding()
        catalog.replace(sourceID: "word", urls: [URL(fileURLWithPath: "/tmp/a.docx")])
        catalog.replace(sourceID: "image", urls: [URL(fileURLWithPath: "/tmp/c.png")])
        catalog.replace(sourceID: "word", urls: [URL(fileURLWithPath: "/tmp/d.docx")])

        #expect(Set(catalog.items.map(\.name)) == ["c.png", "d.docx"])
    }

    @Test("remove clears a single source")
    func removeClearsSource() {
        let catalog = DefaultRecentDocumentsProviding()
        catalog.replace(sourceID: "word", urls: [URL(fileURLWithPath: "/tmp/a.docx")])
        catalog.replace(sourceID: "image", urls: [URL(fileURLWithPath: "/tmp/c.png")])

        catalog.remove(sourceID: "image")

        #expect(catalog.items.map(\.name) == ["a.docx"])
    }

    @Test("observer fires on replace and remove")
    func observerFires() {
        let catalog = DefaultRecentDocumentsProviding()
        var notifications = 0
        let handle = catalog.addObserver { notifications += 1 }

        catalog.replace(sourceID: "word", urls: [URL(fileURLWithPath: "/tmp/a.docx")])
        catalog.remove(sourceID: "word")

        #expect(notifications == 2)

        handle.cancel()
        catalog.replace(sourceID: "word", urls: [URL(fileURLWithPath: "/tmp/b.docx")])
        #expect(notifications == 2)
    }

    @Test("duplicate urls across sources collapse into one item")
    func duplicateUrlsCollapse() {
        let catalog = DefaultRecentDocumentsProviding()
        let url = URL(fileURLWithPath: "/tmp/shared.md")
        catalog.replace(sourceID: "first", urls: [url])
        catalog.replace(sourceID: "second", urls: [url])

        #expect(catalog.items.count == 1)
        #expect(catalog.items.first?.sourceID == "second")
    }
}
