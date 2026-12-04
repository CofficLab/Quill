import Foundation
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatDocumentStore.swift`：打开/激活/关闭/重载、最近列表的读写与上限、
/// 以及 `Document` 的派生属性。
@MainActor
final class FormatDocumentStoreCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("FormatStoreTests")
    }

    private func makeStore(
        recents: URL? = nil,
        loader: @escaping (URL) throws -> String = { url in
            try String(contentsOf: url, encoding: .utf8)
        }
    ) -> FormatDocumentStore {
        FormatDocumentStore(kind: .plainText, recentsFileURL: recents, loader: loader)
    }

    private func makeFile(_ directory: URL, _ name: String, _ contents: String = "body") throws -> URL {
        let url = directory.appendingPathComponent(name)
        try FormatTestSupport.write(contents, to: url)
        return url
    }

    // MARK: - Document

    func testDocumentDerivedProperties() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "report.txt")
        let store = makeStore()
        XCTAssertTrue(store.open(file))

        let document = try XCTUnwrap(store.documents.first)
        XCTAssertEqual(document.id, file.resolvingSymlinksInPath().standardizedFileURL)
        XCTAssertEqual(document.title, "report")
        XCTAssertEqual(document.parentDirectory, file.deletingLastPathComponent().path)
        XCTAssertEqual(document.text, "body")
        XCTAssertNotNil(document.diskModifiedAt)
    }

    func testSupportedExtensionsComesFromKind() {
        XCTAssertEqual(makeStore().supportedExtensions, ["txt", "tex", "srt", "vtt"])
        XCTAssertEqual(makeStore().kind, .plainText)
    }

    // MARK: - 打开

    func testOpenRejectsUnsupportedExtension() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.docx")
        let store = makeStore()

        XCTAssertFalse(store.open(file))
        XCTAssertTrue(store.documents.isEmpty)
        XCTAssertNil(store.activeDocumentID)
        XCTAssertNil(store.lastErrorMessage)
    }

    func testOpenAcceptsUppercaseExtension() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "A.TXT")
        let store = makeStore()

        XCTAssertTrue(store.open(file))
        XCTAssertEqual(store.documents.count, 1)
    }

    func testOpenReportsLoaderFailure() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.txt")
        let store = makeStore(loader: { _ in throw FormatLoadError.unreadable("nope") })

        XCTAssertFalse(store.open(file))
        XCTAssertEqual(store.lastErrorMessage, "无法读取 a.txt")
        XCTAssertTrue(store.documents.isEmpty)

        // 之后成功打开会清空错误信息。
        let good = makeStore()
        XCTAssertTrue(good.open(file))
        XCTAssertNil(good.lastErrorMessage)
    }

    func testReopeningUpdatesExistingDocumentInsteadOfAppending() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.txt", "v1")
        let store = makeStore()

        XCTAssertTrue(store.open(file))
        try FormatTestSupport.write("v2", to: file)
        XCTAssertTrue(store.open(file))

        XCTAssertEqual(store.documents.count, 1)
        XCTAssertEqual(store.documents[0].text, "v2")
    }

    // MARK: - 激活 / 关闭

    func testActivateOpensUnknownURLAndSwitchesKnownURL() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = try makeFile(directory, "a.txt", "A")
        let second = try makeFile(directory, "b.txt", "B")
        let store = makeStore()

        XCTAssertTrue(store.open(first))
        store.activate(second)   // 未打开 → 走 open
        XCTAssertEqual(store.documents.count, 2)
        XCTAssertEqual(store.activeDocument?.text, "B")

        store.activate(first)    // 已打开 → 只切换
        XCTAssertEqual(store.activeDocument?.text, "A")
        XCTAssertEqual(store.documents.count, 2)
    }

    func testActiveDocumentFallsBackToFirstWhenIDIsStale() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.txt")
        let store = makeStore()
        XCTAssertTrue(store.open(file))

        store.activeDocumentID = directory.appendingPathComponent("ghost.txt")
        XCTAssertEqual(store.activeDocument?.url, file.resolvingSymlinksInPath().standardizedFileURL)
    }

    func testActiveDocumentIsNilWhenNoDocuments() {
        XCTAssertNil(makeStore().activeDocument)
    }

    func testCloseSelectsNeighbourOrLast() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = try makeFile(directory, "a.txt", "A")
        let b = try makeFile(directory, "b.txt", "B")
        let c = try makeFile(directory, "c.txt", "C")
        let store = makeStore()
        for file in [a, b, c] { XCTAssertTrue(store.open(file)) }

        // 关闭未打开的 URL：什么都不发生。
        store.close(directory.appendingPathComponent("ghost.txt"))
        XCTAssertEqual(store.documents.count, 3)

        // 关闭非当前文档：activeDocumentID 不变。
        store.activate(a)
        store.close(c)
        XCTAssertEqual(store.documents.count, 2)
        XCTAssertEqual(store.activeDocumentID, a.resolvingSymlinksInPath().standardizedFileURL)

        // 关闭当前文档：选中后继。
        store.activate(b)
        store.close(b)
        XCTAssertEqual(store.activeDocumentID, a.resolvingSymlinksInPath().standardizedFileURL)

        // 关闭最后剩下的文档：activeDocumentID 变 nil。
        store.close(a)
        XCTAssertTrue(store.documents.isEmpty)
        XCTAssertNil(store.activeDocumentID)
    }

    func testCloseLastDocumentOfManyFallsBackToPrevious() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = try makeFile(directory, "a.txt", "A")
        let b = try makeFile(directory, "b.txt", "B")
        let store = makeStore()
        XCTAssertTrue(store.open(a))
        XCTAssertTrue(store.open(b))

        // b 是最后一项：关闭后 indices 不含 index → 回退到 documents.last。
        store.close(b)
        XCTAssertEqual(store.activeDocumentID, a.resolvingSymlinksInPath().standardizedFileURL)
    }

    // MARK: - 重载

    func testReloadRefreshesTextAndModificationDate() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.txt", "v1")
        let store = makeStore()
        XCTAssertTrue(store.open(file))
        let before = store.documents[0].diskModifiedAt

        try FormatTestSupport.write("v2-longer", to: file)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1_000_000)],
            ofItemAtPath: file.path
        )

        store.reload(file)
        XCTAssertEqual(store.documents[0].text, "v2-longer")
        XCTAssertNotEqual(store.documents[0].diskModifiedAt, before)

        store.reloadActiveDocument()
        XCTAssertEqual(store.documents[0].text, "v2-longer")
    }

    func testReloadIgnoresUnknownURLAndFailingLoader() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.txt", "v1")
        let store = makeStore()
        XCTAssertTrue(store.open(file))

        // 未知 URL：直接返回。
        store.reload(directory.appendingPathComponent("ghost.txt"))
        XCTAssertEqual(store.documents.count, 1)

        // loader 抛错：文档内容保持不变。
        let failing = makeStore(loader: { _ in throw FormatLoadError.unreadable("nope") })
        XCTAssertFalse(failing.open(file))
        XCTAssertTrue(failing.documents.isEmpty)

        // 没有 activeDocumentID 时 reloadActiveDocument 直接返回。
        let empty = makeStore()
        empty.reloadActiveDocument()
        XCTAssertTrue(empty.documents.isEmpty)
    }

    func testModificationDateOfMissingFileIsNil() {
        XCTAssertNil(FormatDocumentStore.modificationDate(
            of: URL(fileURLWithPath: "/tmp/definitely-missing-\(UUID().uuidString).txt")
        ))
    }

    // MARK: - 最近列表

    func testRecentsArePersistedAndFilteredOnLoad() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = try makeFile(directory, "a.txt")
        let b = try makeFile(directory, "b.txt")
        let recents = directory
            .appendingPathComponent("state", isDirectory: true)
            .appendingPathComponent("recent-files.json")

        let store = makeStore(recents: recents)
        XCTAssertTrue(store.recentFiles.isEmpty)
        XCTAssertTrue(store.open(a))
        XCTAssertTrue(store.open(b))
        XCTAssertEqual(store.recentFiles.map(\.lastPathComponent), ["b.txt", "a.txt"])

        // 重新构造 store：能从磁盘读回。
        let reloaded = makeStore(recents: recents)
        XCTAssertEqual(reloaded.recentFiles.map(\.lastPathComponent), ["b.txt", "a.txt"])

        // 已删除的文件在加载时被过滤。
        try FileManager.default.removeItem(at: a)
        let filtered = makeStore(recents: recents)
        XCTAssertEqual(filtered.recentFiles.map(\.lastPathComponent), ["b.txt"])
    }

    func testCorruptRecentsFileIsIgnored() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let recents = directory.appendingPathComponent("recent-files.json")
        try FormatTestSupport.write("not json", to: recents)

        XCTAssertTrue(makeStore(recents: recents).recentFiles.isEmpty)
    }

    func testRecentsAreCappedAtTwelve() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let recents = directory.appendingPathComponent("recent-files.json")
        let store = makeStore(recents: recents)

        for index in 1...15 {
            let file = try makeFile(directory, "f\(index).txt")
            XCTAssertTrue(store.open(file))
        }
        XCTAssertEqual(store.recentFiles.count, 12)
        XCTAssertEqual(store.recentFiles.first?.lastPathComponent, "f15.txt")
        XCTAssertEqual(store.recentFiles.last?.lastPathComponent, "f4.txt")
    }

    func testTouchRecentMovesEntryToFrontWithoutDuplicates() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = try makeFile(directory, "a.txt")
        let b = try makeFile(directory, "b.txt")
        let store = makeStore(recents: directory.appendingPathComponent("recent-files.json"))

        XCTAssertTrue(store.open(a))
        XCTAssertTrue(store.open(b))
        store.activate(a)
        XCTAssertEqual(store.recentFiles.map(\.lastPathComponent), ["a.txt", "b.txt"])
        XCTAssertEqual(store.recentFiles.count, 2)
    }

    func testRemoveRecentPersists() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = try makeFile(directory, "a.txt")
        let b = try makeFile(directory, "b.txt")
        let recents = directory.appendingPathComponent("recent-files.json")
        let store = makeStore(recents: recents)

        XCTAssertTrue(store.open(a))
        XCTAssertTrue(store.open(b))
        store.removeRecent(b)
        XCTAssertEqual(store.recentFiles.map(\.lastPathComponent), ["a.txt"])
        XCTAssertEqual(makeStore(recents: recents).recentFiles.map(\.lastPathComponent), ["a.txt"])
    }

    func testStoreWithoutRecentsURLNeverWritesFiles() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = try makeFile(directory, "a.txt")
        let store = makeStore(recents: nil)

        XCTAssertTrue(store.open(file))
        XCTAssertEqual(store.recentFiles.count, 1)
        store.removeRecent(file)
        XCTAssertTrue(store.recentFiles.isEmpty)
    }
}
