import Foundation
import KitAgentTool
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `DocxExportPdfTool.swift` 的元数据与「没有文档」这条安全分支。
///
/// 有文档时 `execute` 会弹 NSSavePanel，测试里绝不触发。
@MainActor
final class DocxExportPdfToolCoverageTests: XCTestCase {

    func testMetadata() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxExportPdfTool")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true)
        )
        let tool = DocxExportPdfTool(access: access)

        XCTAssertEqual(tool.name, "export_word_pdf")
        XCTAssertTrue(tool.description(for: .chinese).contains("系统保存面板"))
        XCTAssertTrue(tool.description(for: .english).contains("system save panel"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["type"] as? String, "object")
            XCTAssertEqual((schema["properties"] as? [String: Any])?.isEmpty, true)
            XCTAssertEqual((schema["required"] as? [String])?.isEmpty, true)
        }
        XCTAssertEqual(tool.displayDescription(for: [:]), "导出当前 Word 文档为 PDF")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testExecuteThrowsWithoutDocument() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxExportPdfTool")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true)
        )

        do {
            _ = try await DocxExportPdfTool(access: access).execute(arguments: [:])
            XCTFail("没有文档时必须抛错，且不能弹出保存面板")
        } catch {
            guard case DocxDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }
}
