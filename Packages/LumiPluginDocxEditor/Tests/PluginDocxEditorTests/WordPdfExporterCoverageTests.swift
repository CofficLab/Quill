import AppKit
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `WordPdfExporter.swift` 的错误文案、读取与写入失败分支。
final class WordPdfExporterCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try DocxTestSupport.makeDirectory("WordPdfExporterCoverage")
    }

    func testExportErrorDescriptions() {
        XCTAssertEqual(
            WordPdfExporter.ExportError.unreadable.errorDescription,
            "无法读取 Word 文档的排版内容。"
        )
        XCTAssertEqual(
            WordPdfExporter.ExportError.emptyDocument.errorDescription,
            "文档没有可导出的内容。"
        )
        XCTAssertEqual(WordPdfExporter.ExportError.cancelled.errorDescription, "已取消导出。")
        XCTAssertEqual(
            WordPdfExporter.ExportError.writeFailed("磁盘满").errorDescription,
            "PDF 写入失败：磁盘满"
        )
    }

    func testAttributedDocumentReadsGenuineDocx() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = try DocxTestSupport.makeGenuineDocx(
            in: directory,
            text: "Exportable body text"
        )
        let attributed = try WordPdfExporter.attributedDocument(at: url)
        XCTAssertGreaterThan(attributed.length, 0)
        XCTAssertTrue(attributed.string.contains("Exportable body text"))
    }

    func testAttributedDocumentRejectsNonDocx() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = directory.appendingPathComponent("fake.docx")
        try Data("this is not an office open xml package".utf8).write(to: url)

        XCTAssertThrowsError(try WordPdfExporter.attributedDocument(at: url)) { error in
            guard case WordPdfExporter.ExportError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testAttributedDocumentRejectsMissingFile() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = directory.appendingPathComponent("ghost.docx")
        XCTAssertThrowsError(try WordPdfExporter.attributedDocument(at: url)) { error in
            guard case WordPdfExporter.ExportError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testWriteRejectsEmptyAttributedString() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertThrowsError(
            try WordPdfExporter.write(NSAttributedString(string: ""), to: directory.appendingPathComponent("x.pdf"))
        ) { error in
            guard case WordPdfExporter.ExportError.emptyDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testWriteReportsUncreatableDestination() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let attributed = NSAttributedString(
            string: "content",
            attributes: [.font: NSFont.systemFont(ofSize: 12)]
        )
        // 父目录不存在 → CGDataConsumer 创建失败。
        let url = directory.appendingPathComponent("missing/out.pdf")

        XCTAssertThrowsError(try WordPdfExporter.write(attributed, to: url)) { error in
            guard case WordPdfExporter.ExportError.writeFailed(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "无法创建 PDF 上下文")
        }
    }

    func testWritePaginatesLongContent() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let text = (1...120)
            .map { "Paragraph \($0). Lorem ipsum dolor sit amet, consectetur adipiscing elit." }
            .joined(separator: "\n\n")
        let attributed = NSAttributedString(
            string: text,
            attributes: [.font: NSFont.systemFont(ofSize: 12)]
        )
        let url = directory.appendingPathComponent("long.pdf")

        try WordPdfExporter.write(attributed, to: url)

        let pdf = try XCTUnwrap(CGPDFDocument(url as CFURL))
        XCTAssertGreaterThan(pdf.numberOfPages, 1, "长文本应分页")
    }
}
