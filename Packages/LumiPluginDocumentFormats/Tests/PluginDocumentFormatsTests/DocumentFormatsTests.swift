import XCTest
@testable import PluginDocumentFormats

final class HtmlDocumentTests: XCTestCase {

    private let html = """
        <!DOCTYPE html>
        <html><head><title>T</title><style>p{color:red}</style></head>
        <body>
          <h1>Title</h1>
          <p>Hello <strong>world</strong> &amp; all</p>
          <ul><li>One</li><li>Two</li></ul>
          <script>alert(1)</script>
        </body></html>
        """

    func testParsesBlocksAndSkipsScript() throws {
        let document = try HtmlDocument(data: Data(html.utf8))
        XCTAssertEqual(document.blocks.map(\.text), ["Title", "Hello world & all", "One", "Two"])
        XCTAssertEqual(document.blocks[0].tag, "h1")
        XCTAssertEqual(document.blocks[0].headingLevel, 1)
        XCTAssertEqual(document.blocks[1].tag, "p")
    }

    func testReplaceKeepsAttributesAndOtherBlocks() throws {
        var document = try HtmlDocument(data: Data(html.utf8))
        try document.replaceBlockText(at: 2, with: "Hi <QA> & test")
        XCTAssertEqual(document.blocks[1].text, "Hi <QA> & test")

        let serialized = String(decoding: document.serialized(), as: UTF8.self)
        XCTAssertTrue(serialized.contains("Hi &lt;QA&gt; &amp; test"))
        XCTAssertTrue(serialized.contains("Title"), "其它块必须原样保留")
    }

    func testReplaceRejectsOutOfRange() throws {
        var document = try HtmlDocument(data: Data(html.utf8))
        XCTAssertThrowsError(try document.replaceBlockText(at: 99, with: "x")) { error in
            XCTAssertEqual(error as? HtmlError, .blockOutOfRange(99))
        }
    }
}

final class RtfDocumentTests: XCTestCase {

    private let rtf = """
        {\\rtf1\\ansi\\ansicpg1252\\deff0\
        {\\fonttbl{\\f0 Helvetica;}}\
        \\pard\\qc Hello \\b bold\\b0{} world\\par \
        Second \\u20320?\\par}
        """

    func testParsesParagraphsAndSkipsFontTable() throws {
        let document = try RtfDocument(text: rtf)
        XCTAssertEqual(document.paragraphs.map(\.text), ["Hello bold world", "Second 你"])
    }

    func testReplaceKeepsParagraphPrefixAndOtherParagraphs() throws {
        var document = try RtfDocument(text: rtf)
        try document.replaceParagraphText(at: 1, with: "New 你")
        XCTAssertEqual(document.paragraphs.map(\.text), ["New 你", "Second 你"])

        let serialized = document.serialized()
        XCTAssertTrue(serialized.contains("\\pard\\qc "), "段落格式控制字必须保留")
        XCTAssertTrue(serialized.contains("\\fonttbl"), "字体表必须原样保留")
        XCTAssertTrue(serialized.contains("\\u20320?"), "非 ASCII 文字必须以 \\uN 写入")
    }

    func testReplaceSecondParagraph() throws {
        var document = try RtfDocument(text: rtf)
        try document.replaceParagraphText(at: 2, with: "尾段")
        XCTAssertEqual(document.paragraphs.last?.text, "尾段")
        XCTAssertEqual(document.paragraphs.first?.text, "Hello bold world")
    }

    func testInvalidDocumentIsRejected() {
        XCTAssertThrowsError(try RtfDocument(text: "hello")) { error in
            XCTAssertEqual(error as? RtfError, .invalidDocument)
        }
    }

    func testEscapeHandlesSpecialCharacters() {
        XCTAssertEqual(RtfDocument.escape("a\\b{c}\nd"), "a\\\\b\\{c\\}\\line d")
        XCTAssertEqual(RtfDocument.escape("中"), "\\u20013?")
    }
}

@MainActor
final class FormatDocumentAccessTests: XCTestCase {

    private func makeStore() -> FormatDocumentStore {
        FormatDocumentStore(kind: .plainText, recentsFileURL: nil) { url in
            try String(contentsOf: url, encoding: .utf8)
        }
    }

    private func makeAccess(store: FormatDocumentStore) -> FormatDocumentAccess {
        let backups = FileManager.default.temporaryDirectory
            .appendingPathComponent("FormatAccessTests-\(UUID().uuidString)", isDirectory: true)
        return FormatDocumentAccess(store: store, backupDirectory: backups, formatName: "纯文本")
    }

    func testReplaceWholeTextWritesBackupAndReloads() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("FormatAccessTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("note.txt")
        try "old".write(to: file, atomically: true, encoding: .utf8)

        let store = makeStore()
        store.open(file)
        let access = makeAccess(store: store)
        let message = try access.replaceWholeText(with: "new content")

        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "new content")
        XCTAssertEqual(store.activeDocument?.text, "new content")
        XCTAssertTrue(message.contains("已备份"), message)
    }

    func testReplaceWholeTextRejectsUnchangedContent() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("FormatAccessTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let file = directory.appendingPathComponent("note.txt")
        try "same".write(to: file, atomically: true, encoding: .utf8)

        let store = makeStore()
        store.open(file)
        let access = makeAccess(store: store)
        XCTAssertThrowsError(try access.replaceWholeText(with: "same")) { error in
            guard case FormatDocumentAccess.AccessError.unchanged = error else {
                return XCTFail("应拒绝未改动的内容，实际错误：\(error)")
            }
        }
    }
}
