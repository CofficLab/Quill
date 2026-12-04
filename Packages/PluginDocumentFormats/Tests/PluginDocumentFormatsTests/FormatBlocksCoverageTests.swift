import Foundation
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatBlocks.swift`：ODT / HTML / RTF 的块读取与原地改写。
final class FormatBlocksCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("FormatBlocksTests")
    }

    // MARK: - ODT

    func testOdtBlocksCarryHeadingTagAndLevel() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.fodt")
        try FormatTestSupport.write(FormatTestSupport.odtContentXML, to: file)

        let blocks = try FormatBlocks.odt(file)
        XCTAssertEqual(blocks.map(\.index), [1, 2, 3])
        XCTAssertEqual(blocks.map(\.text), ["Title", "Hello world  end", "Item one"])
        XCTAssertEqual(blocks.map(\.tag), ["heading", "paragraph", "paragraph"])
        XCTAssertEqual(blocks.map(\.level), [1, nil, nil])
    }

    func testReplaceOdtWritesFileAndReportsMessage() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.fodt")
        try FormatTestSupport.write(FormatTestSupport.odtContentXML, to: file)

        let message = try FormatBlocks.replaceOdt(file, index: 2, text: "Hi <QA & test>")
        XCTAssertEqual(message, "已改写第 2 段（14 字符），段落样式保持不变。")

        let reread = try FormatBlocks.odt(file)
        XCTAssertEqual(reread[1].text, "Hi <QA & test>")
        XCTAssertEqual(reread[1].tag, "paragraph")
        XCTAssertEqual(reread[0].text, "Title")
    }

    func testOdtBlocksPropagateOutOfRange() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.fodt")
        try FormatTestSupport.write(FormatTestSupport.odtContentXML, to: file)

        XCTAssertThrowsError(try FormatBlocks.replaceOdt(file, index: 99, text: "x"))
        XCTAssertThrowsError(try FormatBlocks.odt(directory.appendingPathComponent("missing.fodt")))
    }

    // MARK: - HTML

    func testHtmlBlocksCarryTagAndHeadingLevel() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.html")
        try FormatTestSupport.write(FormatTestSupport.html, to: file)

        let blocks = try FormatBlocks.html(file)
        XCTAssertEqual(blocks.map(\.index), [1, 2, 3, 4])
        XCTAssertEqual(blocks.map(\.text), ["Title", "Hello world & all", "One", "Two"])
        XCTAssertEqual(blocks.map(\.tag), ["h1", "p", "li", "li"])
        XCTAssertEqual(blocks.map(\.level), [1, nil, nil, nil])
    }

    func testReplaceHtmlReportsTagAndKeepsAttributes() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.html")
        try FormatTestSupport.write(FormatTestSupport.html, to: file)

        let message = try FormatBlocks.replaceHtml(file, index: 2, text: "Replaced")
        XCTAssertEqual(message, "已改写第 2 个文本块（<p>，8 字符），元素属性保持不变。")

        let serialized = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(serialized.contains("Replaced"), serialized)
        XCTAssertTrue(serialized.contains("class=\"lead\""), serialized)
        XCTAssertTrue(serialized.contains("Title"), serialized)
    }

    func testReplaceHtmlUsesFallbackTagForUnknownIndex() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.html")
        try FormatTestSupport.write(FormatTestSupport.html, to: file)

        // index 不在已解析块中 → 标签回退为 "block"，随后 replaceBlockText 抛错。
        XCTAssertThrowsError(try FormatBlocks.replaceHtml(file, index: 99, text: "x")) { error in
            XCTAssertEqual(error as? HtmlError, .blockOutOfRange(99))
        }
    }

    // MARK: - RTF

    func testRtfBlocksAreAlwaysParagraphs() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.rtf")
        try FormatTestSupport.write(FormatTestSupport.rtf, to: file)

        let blocks = try FormatBlocks.rtf(file)
        XCTAssertEqual(blocks.map(\.index), [1, 2])
        XCTAssertEqual(blocks.map(\.text), ["Hello bold world", "Second 你"])
        XCTAssertEqual(blocks.map(\.tag), ["paragraph", "paragraph"])
        XCTAssertEqual(blocks.map(\.level), [nil, nil])
    }

    func testReplaceRtfKeepsControlWordsAndReportsMessage() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.rtf")
        try FormatTestSupport.write(FormatTestSupport.rtf, to: file)

        let message = try FormatBlocks.replaceRtf(file, index: 1, text: "New 你")
        XCTAssertEqual(message, "已改写第 1 段（5 字符），段落格式控制字保持不变。")

        let serialized = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(serialized.contains("\\pard\\qc "), serialized)
        XCTAssertTrue(serialized.contains("\\fonttbl"), serialized)
        XCTAssertTrue(serialized.contains("\\u20320?"), serialized)
    }

    func testRtfBlocksPropagateErrors() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let bad = directory.appendingPathComponent("bad.rtf")
        try FormatTestSupport.write("not rtf at all", to: bad)

        XCTAssertThrowsError(try FormatBlocks.rtf(bad)) { error in
            XCTAssertEqual(error as? RtfError, .invalidDocument)
        }
        XCTAssertThrowsError(try FormatBlocks.rtf(directory.appendingPathComponent("missing.rtf")))
    }
}
