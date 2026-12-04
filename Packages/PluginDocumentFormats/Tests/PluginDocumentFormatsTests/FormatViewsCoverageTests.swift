import AppKit
import Foundation
import SwiftUI
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatViews.swift` 与 `PdfReaderPlugin.swift` 中的 SwiftUI 视图体。
///
/// 视图只通过 `NSHostingView` 做一次离屏布局（不加入窗口、不依赖屏幕），
/// 因此可以确定性地执行 `body`；`FormatFilePicker.present` 会弹模态面板，刻意跳过。
@MainActor
final class FormatViewsCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("FormatViewsTests")
    }

    private func render<V: View>(_ view: V, size: CGSize = CGSize(width: 480, height: 320)) -> NSHostingView<V> {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        return hosting
    }

    private func makeStore(
        kind: FormatKind,
        loader: @escaping (URL) throws -> String = { url in
            try String(contentsOf: url, encoding: .utf8)
        }
    ) -> FormatDocumentStore {
        FormatDocumentStore(kind: kind, recentsFileURL: nil, loader: loader)
    }

    // MARK: - FormatWorkspaceView

    func testWorkspaceEmptyStateForEveryKind() throws {
        for kind in [FormatKind.plainText, .odt, .html, .rtf] {
            let store = makeStore(kind: kind)
            let hosting = render(FormatWorkspaceView(store: store))
            XCTAssertNotNil(hosting)
            XCTAssertNil(store.activeDocument)
        }
    }

    func testWorkspaceRendersActiveDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("Hello view", to: file)

        let store = makeStore(kind: .plainText)
        XCTAssertTrue(store.open(file))
        XCTAssertNotNil(render(FormatWorkspaceView(store: store)))
    }

    func testWorkspaceRendersEmptyDocumentPlaceholder() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("empty.txt")
        try FormatTestSupport.write("", to: file)

        let store = makeStore(kind: .plainText)
        XCTAssertTrue(store.open(file))
        XCTAssertEqual(store.activeDocument?.text, "")
        XCTAssertNotNil(render(FormatWorkspaceView(store: store)))
    }

    // MARK: - FormatTabStrip

    func testTabStripRendersMultipleTabs() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = directory.appendingPathComponent("a.txt")
        let second = directory.appendingPathComponent("b.txt")
        try FormatTestSupport.write("A", to: first)
        try FormatTestSupport.write("B", to: second)

        let store = makeStore(kind: .plainText)
        XCTAssertTrue(store.open(first))
        XCTAssertTrue(store.open(second))
        store.activate(first)

        XCTAssertNotNil(render(FormatTabStrip(store: store)))
        XCTAssertEqual(store.documents.count, 2)
    }

    func testTabStripRendersWithoutDocuments() {
        XCTAssertNotNil(render(FormatTabStrip(store: makeStore(kind: .html))))
    }

    // MARK: - PdfWorkspaceView

    func testPdfWorkspaceEmptyState() {
        let store = makeStore(kind: .pdf)
        XCTAssertNotNil(render(PdfWorkspaceView(store: store)))
    }

    func testPdfWorkspaceRendersDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.pdf")
        try FormatTestSupport.write(FormatTestSupport.makePDFData(pages: ["View"]), to: file)

        let store = makeStore(kind: .pdf, loader: { _ in "preview" })
        XCTAssertTrue(store.open(file))
        XCTAssertNotNil(render(PdfWorkspaceView(store: store)))
    }

    func testPdfWorkspaceReusesViewForSameDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = directory.appendingPathComponent("a.pdf")
        let second = directory.appendingPathComponent("b.pdf")
        try FormatTestSupport.write(FormatTestSupport.makePDFData(pages: ["One"]), to: first)
        try FormatTestSupport.write(FormatTestSupport.makePDFData(pages: ["Two"]), to: second)

        let store = makeStore(kind: .pdf, loader: { _ in "preview" })
        XCTAssertTrue(store.open(first))
        XCTAssertTrue(store.open(second))

        // 复用同一个 hosting view 触发 PdfKitView.updateNSView。
        let hosting = render(PdfWorkspaceView(store: store))
        store.activate(first)
        hosting.layoutSubtreeIfNeeded()
        XCTAssertEqual(store.activeDocument?.url.lastPathComponent, "a.pdf")
    }
}
