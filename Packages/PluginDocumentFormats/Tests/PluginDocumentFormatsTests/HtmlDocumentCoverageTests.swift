import Foundation
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `HtmlDocument.swift`：块标签 / 跳过标签、嵌套结构、`pre` 空白处理、
/// 改写边界与文件读写、错误分支。
final class HtmlDocumentCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("HtmlDocumentTests")
    }

    // MARK: - 错误

    func testErrorDescriptions() {
        XCTAssertEqual(HtmlError.unreadable("boom").errorDescription, "无法读取 HTML 文件：boom")
        XCTAssertEqual(HtmlError.malformedHTML("bad").errorDescription, "HTML 结构无法解析：bad")
        XCTAssertEqual(HtmlError.blockOutOfRange(3).errorDescription, "文本块编号 3 超出范围。")
        XCTAssertEqual(HtmlError.saveFailed("nope").errorDescription, "写入失败：nope")
    }

    func testInitFromFileRejectsMissingFile() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertThrowsError(try HtmlDocument(contentsOf: directory.appendingPathComponent("missing.html"))) { error in
            guard case HtmlError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testInitRejectsEmptyData() {
        XCTAssertThrowsError(try HtmlDocument(data: Data())) { error in
            guard case HtmlError.malformedHTML = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - 解析

    func testRichDocumentCoversBlockAndSkipTags() throws {
        let document = try HtmlDocument(data: Data(FormatTestSupport.richHTML.utf8))
        // libxml 的 tidy 会把 <figure>/<figcaption> 拍平成裸文本，因此它们不出现在编号里。
        XCTAssertEqual(
            document.blocks.map(\.tag),
            ["p", "th", "td", "dt", "dd", "blockquote", "pre", "h2", "h6"]
        )
        XCTAssertEqual(document.blocks.map(\.index), Array(1...9))

        let joined = document.blocks.map(\.text).joined(separator: "|")
        for hidden in ["NS", "TP", "SV", "Rich"] {
            XCTAssertFalse(joined.contains(hidden), "跳过标签内容泄漏：\(hidden)")
        }

        XCTAssertEqual(document.blocks[0].text, "spaced text")
        XCTAssertNil(document.blocks[0].headingLevel)
        XCTAssertEqual(document.blocks[6].headingLevel, nil)
        XCTAssertEqual(document.blocks[7].headingLevel, 2)
        XCTAssertEqual(document.blocks[8].headingLevel, 6)
    }

    func testPreTrimsSurroundingWhitespaceOnly() throws {
        let document = try HtmlDocument(data: Data(FormatTestSupport.richHTML.utf8))
        let pre = try XCTUnwrap(document.blocks.first { $0.tag == "pre" })
        // `pre` 只做首尾 trim，内部的换行原样保留（与其它块标签的空白折叠不同）。
        XCTAssertEqual(pre.text, "line1\nline2")
    }

    func testSkipTagsInsideBodyAreNeverNumbered() throws {
        let source = """
            <html><body><div>\
            <script>var x = 1;</script>\
            <noscript>NS</noscript>\
            <style>p{}</style>\
            <p>Kept</p>\
            </div></body></html>
            """
        let document = try HtmlDocument(data: Data(source.utf8))
        XCTAssertEqual(document.blocks.map(\.tag), ["p"])
        XCTAssertEqual(document.blocks.map(\.text), ["Kept"])
    }

    func testRootLevelBlockElementIsNotCollected() throws {
        // 文档根节点本身就是块元素时，collectBlocks 只看子节点 → 没有任何编号。
        // 这是当前真实行为（见「发现的疑似 bug」）。
        let document = try HtmlDocument(data: Data("<p>Only</p>".utf8))
        XCTAssertTrue(document.blocks.isEmpty)
    }

    func testEmptyBodyYieldsNoBlocks() throws {
        let document = try HtmlDocument(data: Data("<html><body></body></html>".utf8))
        XCTAssertTrue(document.blocks.isEmpty)
    }

    func testNestedContainersAreTraversed() throws {
        let source = "<html><body><section><article><div><p>Deep</p></div></article></section></body></html>"
        let document = try HtmlDocument(data: Data(source.utf8))
        XCTAssertEqual(document.blocks.map(\.text), ["Deep"])
    }

    // MARK: - 改写

    func testReplaceRejectsOutOfRangeIndexes() throws {
        var document = try HtmlDocument(data: Data(FormatTestSupport.html.utf8))
        for index in [0, -1, 5, 99] {
            XCTAssertThrowsError(try document.replaceBlockText(at: index, with: "x")) { error in
                XCTAssertEqual(error as? HtmlError, .blockOutOfRange(index))
            }
        }
    }

    func testReplaceUpdatesBlocksAndKeepsAttributes() throws {
        var document = try HtmlDocument(data: Data(FormatTestSupport.html.utf8))
        try document.replaceBlockText(at: 2, with: "  Replaced   text ")
        XCTAssertEqual(document.blocks[1].text, "Replaced text")
        XCTAssertEqual(document.blocks[1].tag, "p")
        XCTAssertEqual(document.blocks[0].text, "Title")

        let serialized = String(decoding: document.serialized(), as: UTF8.self)
        XCTAssertTrue(serialized.contains("Replaced"), serialized)
        XCTAssertTrue(serialized.contains("class=\"lead\""), serialized)
        XCTAssertTrue(serialized.contains("id=\"p1\""), serialized)
    }

    func testReplaceUpdatesHeadingLevel() throws {
        var document = try HtmlDocument(data: Data(FormatTestSupport.html.utf8))
        try document.replaceBlockText(at: 1, with: "New title")
        XCTAssertEqual(document.blocks[0].headingLevel, 1)
        XCTAssertEqual(document.blocks[0].text, "New title")
    }

    func testReplaceWithEmptyStringClearsBlock() throws {
        var document = try HtmlDocument(data: Data(FormatTestSupport.html.utf8))
        try document.replaceBlockText(at: 3, with: "")
        XCTAssertEqual(document.blocks[2].text, "")
        XCTAssertEqual(document.blocks.count, 4)
    }

    // MARK: - 写回

    func testSaveRoundTripsAndReportsFailure() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.html")
        try FormatTestSupport.write(FormatTestSupport.html, to: file)

        var document = try HtmlDocument(contentsOf: file)
        try document.replaceBlockText(at: 3, with: "Uno")
        try document.save(to: file)

        let reread = try HtmlDocument(contentsOf: file)
        XCTAssertEqual(reread.blocks.map(\.text), ["Title", "Hello world & all", "Uno", "Two"])

        let unwritable = directory
            .appendingPathComponent("no-such-dir", isDirectory: true)
            .appendingPathComponent("b.html")
        XCTAssertThrowsError(try document.save(to: unwritable)) { error in
            guard case HtmlError.saveFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }
}
