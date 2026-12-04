import Foundation
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `DocxEditorAgentRules.swift` 与 `DocxLegacyConverter.swift`。
final class DocxEditorAgentRulesCoverageTests: XCTestCase {

    func testProviderIDAndRuleIdentity() {
        let rules = DocxEditorAgentRules(providerID: "com.example.plugin")
        XCTAssertEqual(rules.providerID, "com.example.plugin")
        XCTAssertEqual(rules.allRules.count, 1)

        let rule = rules.allRules[0]
        XCTAssertEqual(rule.id, "com.example.plugin.document-editing")
        XCTAssertEqual(rule.title, "Quill 当前 Word 文档")
        XCTAssertEqual(rule.description, "用户正在 Quill 中编辑 Word 文档时的读取与改写约定。")
        XCTAssertEqual(rule.version, "1.0.0")
    }

    func testRuleContentMentionsEveryToolAndDiscipline() {
        let content = DocxEditorAgentRules(providerID: "p").allRules[0].content
        for keyword in [
            "read_word_document",
            "replace_paragraph_text",
            "insert_paragraph_after",
            "delete_paragraph",
            "export_word_pdf",
            "read_markdown_document",
            "修订模式",
            "文件在编辑器之外被修改过",
        ] {
            XCTAssertTrue(content.contains(keyword), "规则正文缺少：\(keyword)")
        }
    }
}

final class DocxLegacyConverterCoverageTests: XCTestCase {

    func testConversionErrorDescription() {
        let error = DocxLegacyConverter.ConversionError.failed(status: 1, detail: "boom")
        XCTAssertEqual(error.errorDescription, "老格式 .doc 转换失败：boom")
    }

    func testConvertedURLIsStableAndPathSpecific() {
        let directory = URL(fileURLWithPath: "/tmp/converted", isDirectory: true)
        let source = URL(fileURLWithPath: "/tmp/docs/legacy.doc")

        let first = DocxLegacyConverter.convertedURL(for: source, in: directory)
        let second = DocxLegacyConverter.convertedURL(for: source, in: directory)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.deletingLastPathComponent().standardizedFileURL.path, "/tmp/converted")
        XCTAssertEqual(first.pathExtension, "docx")
        XCTAssertTrue(first.lastPathComponent.hasPrefix("legacy-"))

        let other = DocxLegacyConverter.convertedURL(
            for: URL(fileURLWithPath: "/tmp/docs/other.doc"),
            in: directory
        )
        XCTAssertNotEqual(first, other)
    }

    func testConvertCreatesDirectoryAndProducesDocx() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxLegacyConverter")
        defer { try? FileManager.default.removeItem(at: directory) }

        let legacy = try DocxTestSupport.makeLegacyDoc(in: directory)
        let output = directory.appendingPathComponent("nested/converted", isDirectory: true)

        let converted = try DocxLegacyConverter.convert(legacy, into: output)
        XCTAssertEqual(converted, DocxLegacyConverter.convertedURL(for: legacy, in: output))
        XCTAssertTrue(FileManager.default.fileExists(atPath: converted.path))
        XCTAssertEqual(converted.pathExtension, "docx")
    }

    func testConvertFailsForMissingSource() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxLegacyConverter")
        defer { try? FileManager.default.removeItem(at: directory) }

        let missing = directory.appendingPathComponent("ghost.doc")
        let output = directory.appendingPathComponent("converted", isDirectory: true)

        XCTAssertThrowsError(try DocxLegacyConverter.convert(missing, into: output)) { error in
            guard case DocxLegacyConverter.ConversionError.failed(_, let detail) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertFalse(detail.isEmpty, "应带上 textutil 的 stderr")
        }
    }
}
