import Foundation
import KitAgentTool
import PDFKit
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `PdfReaderPlugin.swift` 里的 `PdfReadDocumentTool` 与 `PdfToolError`：
/// 元数据、分页钳制、截断、空文字页、无文档与无法解析。
@MainActor
final class PdfReaderToolCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("PdfReaderToolTests")
    }

    private func makeStore(loader: @escaping (URL) throws -> String = { _ in "preview" }) -> FormatDocumentStore {
        FormatDocumentStore(kind: .pdf, recentsFileURL: nil, loader: loader)
    }

    private func arguments(_ pairs: [String: Any]) -> [String: ToolArgument] {
        pairs.mapValues { ToolArgument($0) }
    }

    // MARK: - 元数据

    func testToolMetadata() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = PdfReadDocumentTool(store: makeStore())

        XCTAssertEqual(tool.name, "read_pdf_document")
        XCTAssertTrue(tool.description(for: .chinese).contains("只读"))
        XCTAssertTrue(tool.description(for: .english).contains("read-only"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            XCTAssertNotNil(properties["start_page"])
            let maxPages = try XCTUnwrap(properties["max_pages"] as? [String: Any])
            XCTAssertEqual(maxPages["maximum"] as? Int, 50)
        }
        XCTAssertEqual(tool.displayDescription(for: [:]), "读取当前 PDF")
        XCTAssertEqual(tool.displayDescription(for: arguments(["start_page": 4])), "读取 PDF（从第 4 页起）")
        XCTAssertEqual(tool.displayDescription(for: arguments(["start_page": 1])), "读取当前 PDF")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(tool.executionCapability, .parallelReadOnly)
    }

    // MARK: - execute

    func testExecuteReadsPagesAndClampsArguments() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("doc.pdf")
        try FormatTestSupport.write(
            FormatTestSupport.makePDFData(pages: ["Alpha", "Beta", "Gamma"]),
            to: file
        )

        let store = makeStore()
        XCTAssertTrue(store.open(file))
        let tool = PdfReadDocumentTool(store: store)

        let full = try await tool.execute(arguments: [:])
        XCTAssertTrue(full.contains("- Pages: 3"), full)
        XCTAssertTrue(full.contains("--- Page 1 ---"), full)
        XCTAssertTrue(full.contains("Alpha"), full)
        XCTAssertTrue(full.contains("Gamma"), full)
        XCTAssertFalse(full.contains("已截断"), full)

        // 分页 + 截断提示。
        let page = try await tool.execute(arguments: arguments(["start_page": 2, "max_pages": 1]))
        XCTAssertTrue(page.contains("--- Page 2 ---"), page)
        XCTAssertFalse(page.contains("--- Page 3 ---"), page)
        XCTAssertTrue(page.contains("已截断"), page)
        XCTAssertTrue(page.contains("start_page=3"), page)

        // 越界起始页。
        let beyond = try await tool.execute(arguments: arguments(["start_page": 99]))
        XCTAssertTrue(beyond.contains("- Showing: 4–3"), beyond)

        // 参数钳制：start_page → 1，max_pages → 1。
        let clamped = try await tool.execute(arguments: arguments(["start_page": -3, "max_pages": 0]))
        XCTAssertTrue(clamped.contains("--- Page 1 ---"), clamped)
        XCTAssertFalse(clamped.contains("--- Page 2 ---"), clamped)

        // max_pages 上限 50。
        let huge = try await tool.execute(arguments: arguments(["max_pages": 9_999]))
        XCTAssertTrue(huge.contains("--- Page 3 ---"), huge)
    }

    func testExecuteReportsPagesWithoutText() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("scan.pdf")
        try FormatTestSupport.write(FormatTestSupport.makePDFData(pages: ["", "Text"]), to: file)

        let store = makeStore()
        XCTAssertTrue(store.open(file))
        let tool = PdfReadDocumentTool(store: store)

        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("（本页没有可提取的文字，可能是扫描图片）"), output)
        XCTAssertTrue(output.contains("Text"), output)
    }

    func testExecuteThrowsWithoutDocument() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = PdfReadDocumentTool(store: makeStore())

        do {
            _ = try await tool.execute(arguments: [:])
            XCTFail("没有文档时必须抛错")
        } catch {
            guard case PdfToolError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(
                (error as? LocalizedError)?.errorDescription,
                "当前没有打开的 PDF 文档。请先在 Quill 中打开一个 PDF 文件。"
            )
        }
    }

    func testExecuteThrowsWhenFileIsNotAPdf() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("fake.pdf")
        try FormatTestSupport.write("definitely not a pdf", to: file)

        let store = makeStore()
        XCTAssertTrue(store.open(file))
        let tool = PdfReadDocumentTool(store: store)

        do {
            _ = try await tool.execute(arguments: [:])
            XCTFail("非 PDF 内容必须抛错")
        } catch {
            guard case PdfToolError.unreadable(let name) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(name, "fake.pdf")
            XCTAssertEqual((error as? LocalizedError)?.errorDescription, "无法解析 PDF：fake.pdf")
        }
    }
}
