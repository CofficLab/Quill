import KitDocx
import XCTest
@testable import KitOdt

final class OdtDocumentTests: XCTestCase {

    private let contentXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <office:document-content \
        xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" \
        xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" \
        office:version="1.3">
          <office:body>
            <office:text>
              <text:h text:outline-level="1" text:style-name="Heading_20_1">Title</text:h>
              <text:p text:style-name="Standard">Hello <text:span>world</text:span><text:s text:c="2"/>end</text:p>
              <text:list><text:list-item><text:p>Item one</text:p></text:list-item></text:list>
            </office:text>
          </office:body>
        </office:document-content>
        """

    private func makeZip() throws -> Data {
        try OpcArchive.build(entries: [
            ("mimetype", Data("application/vnd.oasis.opendocument.text".utf8)),
            ("content.xml", Data(contentXML.utf8)),
            ("styles.xml", Data("<styles/>".utf8)),
        ])
    }

    func testParsesZipParagraphsInDocumentOrder() throws {
        let document = try OdtDocument(data: try makeZip())
        XCTAssertFalse(document.isFlat)
        XCTAssertEqual(document.paragraphs.count, 3)
        XCTAssertEqual(document.paragraphs[0].text, "Title")
        XCTAssertEqual(document.paragraphs[0].headingLevel, 1)
        XCTAssertEqual(document.paragraphs[1].text, "Hello world  end")
        XCTAssertEqual(document.paragraphs[1].styleName, "Standard")
        XCTAssertEqual(document.paragraphs[2].text, "Item one")
    }

    func testParsesFlatXml() throws {
        let document = try OdtDocument(data: Data(contentXML.utf8))
        XCTAssertTrue(document.isFlat)
        XCTAssertEqual(document.paragraphs.map(\.text), ["Title", "Hello world  end", "Item one"])
    }

    func testReplaceKeepsStyleAndUpdatesText() throws {
        var document = try OdtDocument(data: try makeZip())
        try document.replaceParagraphText(at: 2, with: "Hi <QA & test>")
        XCTAssertEqual(document.paragraphs[1].text, "Hi <QA & test>")
        XCTAssertEqual(document.paragraphs[1].styleName, "Standard")
    }

    func testReplaceRejectsOutOfRangeIndex() throws {
        var document = try OdtDocument(data: try makeZip())
        XCTAssertThrowsError(try document.replaceParagraphText(at: 4, with: "x")) { error in
            XCTAssertEqual(error as? OdtError, .paragraphOutOfRange(4))
        }
    }

    func testSaveRewritesContentAndKeepsOtherEntries() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OdtKitTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = directory.appendingPathComponent("sample.odt")
        try makeZip().write(to: url)

        var document = try OdtDocument(contentsOf: url)
        try document.replaceParagraphText(at: 1, with: "New title")
        try document.save(to: url)

        let reopened = try OdtDocument(contentsOf: url)
        XCTAssertEqual(reopened.paragraphs.first?.text, "New title")

        let archive = try OpcArchive(contentsOf: url)
        XCTAssertTrue(archive.contains("styles.xml"), "未改动的部件必须按原样保留")
        XCTAssertTrue(archive.contains("mimetype"))
    }

    func testSaveFlatFileRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OdtKitTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = directory.appendingPathComponent("sample.fodt")
        try Data(contentXML.utf8).write(to: url)

        var document = try OdtDocument(contentsOf: url)
        try document.replaceParagraphText(at: 3, with: "Item two")
        try document.save(to: url)

        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(text.contains("Item two"))
        XCTAssertFalse(text.starts(with: "PK"))
    }
}
