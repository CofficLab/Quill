import AppKit
import DocxKit
import SwiftUI
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `DocxWorkspaceView.swift` 的全部渲染分支：空态、标签条、文档头、
/// 错误横幅、转换副本 / 修订模式徽标，以及标题 / 列表 / 表格 / 空段落的段落行。
///
/// 用 `NSHostingView` + `layoutSubtreeIfNeeded()` 无窗口渲染，只求触发 `body`，
/// 不创建窗口、不触发 `DocxFilePicker`（NSOpenPanel）。
@MainActor
final class DocxWorkspaceViewCoverageTests: XCTestCase {

    private func render<V: View>(_ view: V, size: CGSize = CGSize(width: 640, height: 480)) {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        // 触发一次绘制前的布局提交，确保 ForEach / LazyVStack 的行都被求值。
        hosting.displayIfNeeded()
    }

    private func makeModel(in directory: URL) -> DocxEditorModel {
        DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
    }

    func testEmptyStateRenders() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        XCTAssertFalse(model.hasDocuments)
        render(DocxWorkspaceView(model: model))
    }

    func testRendersPlainDocumentWithoutErrorBanner() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)
        XCTAssertTrue(model.open(try DocxTestSupport.writeDocx(in: directory)))

        render(DocxWorkspaceView(model: model))
    }

    func testRendersRichDocumentCoveringEveryParagraphRowVariant() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)
        let url = try DocxTestSupport.writeDocx(
            in: directory,
            document: DocxTestSupport.richDocumentXML
        )
        XCTAssertTrue(model.open(url))

        let paragraphs = try XCTUnwrap(model.activeDocument?.paragraphs)
        XCTAssertTrue(paragraphs.contains { $0.isHeading })
        XCTAssertTrue(paragraphs.contains { $0.isListItem })
        XCTAssertTrue(paragraphs.contains { $0.isInTable })
        XCTAssertTrue(paragraphs.contains { $0.text.isEmpty })

        render(DocxWorkspaceView(model: model))
    }

    func testRendersErrorBanner() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)
        let url = try DocxTestSupport.writeDocx(in: directory)
        XCTAssertTrue(model.open(url))

        // 磁盘内容损坏 → reload 失败 → lastErrorMessage 非空，文档仍在集合里。
        try Data("broken".utf8).write(to: url)
        XCTAssertFalse(model.reload(url: url))
        XCTAssertNotNil(model.lastErrorMessage)

        render(DocxWorkspaceView(model: model))
    }

    func testRendersConvertedCopyAndTrackChangesBadges() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let legacy = try DocxTestSupport.makeLegacyDoc(in: directory)
        XCTAssertTrue(model.open(legacy), model.lastErrorMessage ?? "")

        let document = try XCTUnwrap(model.activeDocument)
        XCTAssertTrue(document.isConvertedCopy)
        // 打开修订模式后再渲染，命中「修订模式」徽标分支。
        try DocxTestSupport.makeDocx(settings: DocxTestSupport.settingsWithTrackChangesXML)
            .write(to: document.url)
        XCTAssertTrue(model.reload(url: document.url))
        XCTAssertTrue(try XCTUnwrap(model.activeDocument).trackChangesEnabled)

        render(DocxWorkspaceView(model: model))
    }

    func testRendersMultipleTabs() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        XCTAssertTrue(model.open(try DocxTestSupport.writeDocx(in: directory, name: "a.docx")))
        XCTAssertTrue(model.open(try DocxTestSupport.writeDocx(in: directory, name: "b.docx")))
        XCTAssertTrue(model.open(try DocxTestSupport.writeDocx(in: directory, name: "c.docx")))
        XCTAssertEqual(model.documents.count, 3)

        render(DocxWorkspaceView(model: model))

        // 切到第一个标签再渲染，覆盖 isActive 的两种取值。
        model.activate(model.documents[0].url)
        render(DocxWorkspaceView(model: model))
    }

    func testRendersDocumentWithNoParagraphs() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxWorkspaceCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let empty = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
            <w:body><w:sectPr/></w:body></w:document>
            """
        XCTAssertTrue(model.open(try DocxTestSupport.writeDocx(in: directory, document: empty)))
        XCTAssertEqual(model.activeDocument?.paragraphs.count, 0)

        render(DocxWorkspaceView(model: model))
    }
}
