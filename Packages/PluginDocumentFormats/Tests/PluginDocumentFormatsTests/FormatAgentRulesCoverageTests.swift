import Foundation
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatAgentRules.swift`：五种格式各自的规则内容分支。
final class FormatAgentRulesCoverageTests: XCTestCase {

    private let expectations: [FormatKind: [String]] = [
        .plainText: ["read_text_document", "replace_text_document", ".txt / .tex / .srt / .vtt"],
        .odt: ["read_odt_document", "replace_odt_paragraph", ".odt / .fodt"],
        .html: ["read_html_document", "replace_html_block", ".html / .htm"],
        .rtf: ["read_rtf_document", "replace_rtf_paragraph", ".rtf"],
        .pdf: ["read_pdf_document", "export_word_pdf", "只读"],
    ]

    func testEveryKindContributesExactlyOneRule() {
        for kind in FormatKind.allCases {
            let rules = FormatAgentRules(providerID: "com.example.plugin", kind: kind)
            XCTAssertEqual(rules.allRules.count, 1, "\(kind) 应只贡献一条规则")

            let rule = rules.allRules[0]
            XCTAssertEqual(rule.id, "com.example.plugin.document-editing")
            XCTAssertEqual(rule.title, "Quill 当前 \(kind.displayName) 文档")
            XCTAssertTrue(rule.description.contains(kind.displayName), rule.description)
            XCTAssertEqual(rule.version, "1.0.0")
            XCTAssertFalse(rule.content.isEmpty)
        }
    }

    func testRuleContentMentionsFormatSpecificDiscipline() {
        for (kind, keywords) in expectations {
            let rule = FormatAgentRules(providerID: "p", kind: kind).allRules[0]
            for keyword in keywords {
                XCTAssertTrue(rule.content.contains(keyword), "\(kind) 的规则缺少「\(keyword)」")
            }
        }
    }

    func testProviderIDIsExposed() {
        XCTAssertEqual(FormatAgentRules(providerID: "abc", kind: .html).providerID, "abc")
    }
}
