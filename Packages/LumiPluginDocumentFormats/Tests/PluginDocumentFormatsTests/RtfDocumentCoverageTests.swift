import Foundation
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `RtfDocument.swift` 的扫描器分支：控制字、十六进制转义、跳过目的地、
/// `\uN` 与 `\uc` 回退、段落定界、文件读写与错误分支。
final class RtfDocumentCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("RtfDocumentTests")
    }

    // MARK: - 错误与文件 IO

    func testErrorDescriptions() {
        XCTAssertEqual(
            RtfError.unreadable("boom").errorDescription,
            "无法读取 RTF 文件：boom"
        )
        XCTAssertEqual(
            RtfError.invalidDocument.errorDescription,
            "文件不是有效的 RTF 文档（应以 {\\rtf 开头）。"
        )
        XCTAssertEqual(RtfError.paragraphOutOfRange(7).errorDescription, "段落编号 7 超出范围。")
        XCTAssertEqual(RtfError.saveFailed("nope").errorDescription, "写入失败：nope")
    }

    func testInitFromFileRejectsMissingFile() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertThrowsError(try RtfDocument(contentsOf: directory.appendingPathComponent("missing.rtf"))) { error in
            guard case RtfError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testInitFromFileFallsBackForNonUTF8Bytes() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("latin.rtf")
        // 0xFF 不是合法 UTF-8 起始字节 → 走 String(decoding:as:UTF8.self) 回退。
        var bytes = Data("{\\rtf1\\ansi ".utf8)
        bytes.append(0xFF)
        bytes.append(contentsOf: Data(" tail\\par}".utf8))
        try FormatTestSupport.write(bytes, to: file)

        let document = try RtfDocument(contentsOf: file)
        XCTAssertEqual(document.paragraphs.count, 1)
        XCTAssertTrue(document.paragraphs[0].text.contains("tail"), document.paragraphs[0].text)
    }

    func testSaveRoundTripsAndReportsFailure() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.rtf")
        try FormatTestSupport.write(FormatTestSupport.rtf, to: file)

        var document = try RtfDocument(contentsOf: file)
        try document.replaceParagraphText(at: 1, with: "Changed")
        XCTAssertTrue(document.serialized().contains("Changed"))
        try document.save(to: file)
        XCTAssertEqual(try RtfDocument(contentsOf: file).paragraphs.first?.text, "Changed")

        // 目标目录不存在 → saveFailed。
        let unwritable = directory
            .appendingPathComponent("no-such-dir", isDirectory: true)
            .appendingPathComponent("b.rtf")
        XCTAssertThrowsError(try document.save(to: unwritable)) { error in
            guard case RtfError.saveFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - escape

    func testEscapeCoversEveryCharacterClass() {
        XCTAssertEqual(RtfDocument.escape("plain"), "plain")
        XCTAssertEqual(RtfDocument.escape("a\\b{c}d"), "a\\\\b\\{c\\}d")
        XCTAssertEqual(RtfDocument.escape("a\nb"), "a\\line b")
        XCTAssertEqual(RtfDocument.escape("a\rb"), "ab")
        XCTAssertEqual(RtfDocument.escape("a\tb"), "a\\tab b")
        // 控制字符直接丢弃。
        XCTAssertEqual(RtfDocument.escape("a\u{01}b\u{1F}c"), "abc")
        // 0x7F 属于非 ASCII 区间 → \uN?。
        XCTAssertEqual(RtfDocument.escape("\u{7F}"), "\\u127?")
        XCTAssertEqual(RtfDocument.escape("中"), "\\u20013?")
        // 代理对按 UTF-16 码元逐个写出。
        XCTAssertEqual(RtfDocument.escape("😀"), "\\u-10179?\\u-8704?")
    }

    // MARK: - 扫描器

    func testRejectsNonRtfText() {
        for bad in ["hello", "", " {\\rtf1}", "{\\RTF1}"] {
            XCTAssertThrowsError(try RtfDocument(text: bad), "应拒绝：\(bad)") { error in
                XCTAssertEqual(error as? RtfError, .invalidDocument)
            }
        }
    }

    func testEmptyDocumentStillYieldsOneParagraph() throws {
        let document = try RtfDocument(text: "{\\rtf1}")
        XCTAssertEqual(document.paragraphs.map(\.text), [""])
        XCTAssertEqual(document.paragraphs.map(\.index), [1])
    }

    func testTextWithoutParIsOneParagraph() throws {
        let document = try RtfDocument(text: "{\\rtf1\\ansi Only one}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["Only one"])
    }

    func testHexAndSymbolEscapes() throws {
        let document = try RtfDocument(text: "{\\rtf1\\'e9\\'zz\\~a\\_b\\\\c\\{d\\}e\\*f\\par}")
        // \'e9 → é；\'zz 无有效十六进制位 → 剩余字面量保留。
        XCTAssertEqual(document.paragraphs.count, 1)
        XCTAssertEqual(document.paragraphs[0].text, "ézz a-b\\c{d}ef")
    }

    func testControlWordsLineTabAndUnicode() throws {
        let document = try RtfDocument(text: "{\\rtf1 A\\line B\\tab C\\u-28416?D\\par}")
        // \u-28416 → 65536-28416 = 37120 = U+9100（𤄀）。
        XCTAssertEqual(document.paragraphs.count, 1)
        XCTAssertEqual(document.paragraphs[0].text, "A\nB\tC\u{9100}D")
    }

    func testUnicodeSkipCountConsumesFallbackCharacters() throws {
        // \uc2 声明 \uN 之后要跳过 2 个回退单元（这里是一个字面量与一个 \'hh 转义）。
        let document = try RtfDocument(text: "{\\rtf1\\uc2\\u20013?\\'d6X\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["中X"])
    }

    func testUnicodeSkipDefaultConsumesOneFallback() throws {
        let document = try RtfDocument(text: "{\\rtf1\\u20013?X\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["中X"])
    }

    func testUnicodeRejectsOutOfRangeCodePoint() throws {
        // 0x110000 超出 UnicodeScalar 范围 → 不追加字符。
        let document = try RtfDocument(text: "{\\rtf1[\\u1114112?]\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["[]"])
    }

    func testUnicodeWithoutParameterIsIgnored() throws {
        let document = try RtfDocument(text: "{\\rtf1\\u X\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["X"])
    }

    func testNegativeControlWordParameterAndTrailingSpace() throws {
        // \li-360 带负参数；控制字后的单个空格被吞掉。
        let document = try RtfDocument(text: "{\\rtf1\\li-360 Text\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["Text"])
    }

    func testSkipsKnownDestinationGroups() throws {
        let source = """
            {\\rtf1\\ansi\
            {\\fonttbl{\\f0 Helvetica;}}\
            {\\colortbl;\\red0\\green0\\blue0;}\
            {\\stylesheet{\\fs20 Normal;}}\
            {\\info{\\title Hidden}}\
            {\\pict\\wmetafile8 0102}\
            {\\header HeaderText}\
            {\\footer FooterText}\
            {\\listtable{\\list\\listtemplateid1}}\
            {\\generator Gen}\
            {\\rsidtbl\\rsid1}\
            {\\*\\xmlnstbl {\\xmlnstblname a}}\
            \\pard Visible\\par}
            """
        let document = try RtfDocument(text: source)
        XCTAssertEqual(document.paragraphs.map(\.text), ["Visible"])
    }

    func testSkippedGroupHandlesNestedBracesAndEscapes() throws {
        let source = "{\\rtf1{\\fonttbl{\\f0{\\fcharset0 Helvetica;}}{\\f1 Courier;}}\\plain Kept\\par}"
        let document = try RtfDocument(text: source)
        XCTAssertEqual(document.paragraphs.map(\.text), ["Kept"])
    }

    func testTrailingBackslashAtEndOfSource() throws {
        // 源码以孤立反斜杠结尾 → consumeControl 的 guard 分支。
        let document = try RtfDocument(text: "{\\rtf1 Tail\\")
        XCTAssertEqual(document.paragraphs.map(\.text), ["Tail"])
    }

    func testCarriageReturnsAndNewlinesAreIgnored() throws {
        let document = try RtfDocument(text: "{\\rtf1\r\nA\rB\nC\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["ABC"])
    }

    func testEmptyParagraphsArePreserved() throws {
        let document = try RtfDocument(text: "{\\rtf1\\par\\par X\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["", "", "X"])
    }

    func testGroupBracesInsideParagraphAreIgnored() throws {
        let document = try RtfDocument(text: "{\\rtf1 A{B}C{}D\\par}")
        XCTAssertEqual(document.paragraphs.map(\.text), ["ABCD"])
    }

    // MARK: - 改写

    func testReplaceRejectsOutOfRangeIndexes() throws {
        var document = try RtfDocument(text: FormatTestSupport.rtf)
        for index in [0, -1, 3, 99] {
            XCTAssertThrowsError(try document.replaceParagraphText(at: index, with: "x")) { error in
                XCTAssertEqual(error as? RtfError, .paragraphOutOfRange(index))
            }
        }
    }

    func testReplaceKeepsSurroundingSourceIntact() throws {
        var document = try RtfDocument(text: FormatTestSupport.rtf)
        try document.replaceParagraphText(at: 2, with: "尾段")
        XCTAssertEqual(document.paragraphs.map(\.text), ["Hello bold world", "尾段"])
        XCTAssertTrue(document.serialized().hasPrefix("{\\rtf1"))
        XCTAssertTrue(document.serialized().contains("\\fonttbl"))
    }
}
