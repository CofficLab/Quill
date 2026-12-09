import KitDocx
import Foundation
import XCTest

@testable import KitOdt

/// 覆盖 `OdtError` 的全部文案，以及 `OdtDocument` 现有测试没碰到的加载 / 解析 /
/// 段落收集 / 文本收集 / 保存失败分支。
final class OdtDocumentCoverageTests: XCTestCase {

    private let officeNS = "urn:oasis:names:tc:opendocument:xmlns:office:1.0"
    private let textNS = "urn:oasis:names:tc:opendocument:xmlns:text:1.0"

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OdtKitCoverage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func wrap(_ inner: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <office:document-content xmlns:office="\(officeNS)" xmlns:text="\(textNS)" \
        xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" office:version="1.3">
          <office:body>
            <office:text>
        \(inner)
            </office:text>
          </office:body>
        </office:document-content>
        """
    }

    private func makeZip(content: String? = nil, extra: [(String, Data)] = []) throws -> Data {
        var entries: [(name: String, data: Data)] = [
            (name: "mimetype", data: Data("application/vnd.oasis.opendocument.text".utf8)),
        ]
        if let content {
            entries.append((name: OdtDocument.contentEntryName, data: Data(content.utf8)))
        }
        entries.append(contentsOf: extra.map { (name: $0.0, data: $0.1) })
        return try OpcArchive.build(entries: entries)
    }

    // MARK: - OdtError

    func testEveryErrorDescription() {
        XCTAssertEqual(
            OdtError.unreadable("磁盘错误").errorDescription,
            "无法读取 ODT 文档：磁盘错误"
        )
        XCTAssertEqual(
            OdtError.missingContent.errorDescription,
            "ODT 压缩包中缺少 content.xml，不是有效的 OpenDocument 文本。"
        )
        XCTAssertEqual(
            OdtError.malformedXML("标签不匹配").errorDescription,
            "ODT 的 XML 结构无法解析：标签不匹配"
        )
        XCTAssertEqual(
            OdtError.noTextBody.errorDescription,
            "ODT 文档中没有找到正文（office:text）。"
        )
        XCTAssertEqual(
            OdtError.paragraphOutOfRange(7).errorDescription,
            "段落编号 7 超出范围。"
        )
        XCTAssertEqual(
            OdtError.saveFailed("只读卷").errorDescription,
            "写入失败：只读卷"
        )
    }

    // MARK: - OdtParagraph

    func testParagraphPublicInitAndDerivedProperties() {
        let heading = OdtParagraph(index: 3, text: "Title", styleName: "Heading_20_1", headingLevel: 2)
        XCTAssertEqual(heading.id, 3)
        XCTAssertTrue(heading.isHeading)

        let body = OdtParagraph(index: 4, text: "Body", styleName: nil, headingLevel: nil)
        XCTAssertEqual(body.id, 4)
        XCTAssertFalse(body.isHeading)
        XCTAssertNil(body.styleName)
    }

    // MARK: - Loading failures

    func testInitFromMissingFileThrowsUnreadable() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = directory.appendingPathComponent("ghost.odt")
        XCTAssertThrowsError(try OdtDocument(contentsOf: url)) { error in
            guard case OdtError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testZipPrefixWithoutValidArchiveThrowsUnreadable() {
        // 以 PK 开头但不是合法 ZIP → OpcArchive 抛错 → OdtError.unreadable。
        let data = Data([0x50, 0x4B] + [UInt8](repeating: 0, count: 40))
        XCTAssertThrowsError(try OdtDocument(data: data)) { error in
            guard case OdtError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testArchiveWithoutContentEntryThrowsMissingContent() throws {
        let data = try makeZip(content: nil, extra: [("styles.xml", Data("<styles/>".utf8))])
        XCTAssertThrowsError(try OdtDocument(data: data)) { error in
            XCTAssertEqual(error as? OdtError, .missingContent)
        }
    }

    func testMalformedXMLThrows() {
        XCTAssertThrowsError(try OdtDocument(data: Data("<a><b></a>".utf8))) { error in
            guard case OdtError.malformedXML = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testEmptyDataThrowsMalformedXML() {
        XCTAssertThrowsError(try OdtDocument(data: Data())) { error in
            guard case OdtError.malformedXML = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testMissingBodyThrowsNoTextBody() {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <office:document-content xmlns:office="\(officeNS)" office:version="1.3"/>
        """
        XCTAssertThrowsError(try OdtDocument(data: Data(xml.utf8))) { error in
            XCTAssertEqual(error as? OdtError, .noTextBody)
        }
    }

    func testBodyWithoutTextThrowsNoTextBody() {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <office:document-content xmlns:office="\(officeNS)" office:version="1.3">
          <office:body><office:spreadsheet/></office:body>
        </office:document-content>
        """
        XCTAssertThrowsError(try OdtDocument(data: Data(xml.utf8))) { error in
            XCTAssertEqual(error as? OdtError, .noTextBody)
        }
    }

    func testDocumentWithoutRootElementThrowsNoTextBody() {
        // 只有注释、没有根元素：XMLDocument 能解析，但 rootElement() 为 nil。
        XCTAssertThrowsError(try OdtDocument(data: Data("<!-- nothing here -->".utf8))) { error in
            guard case OdtError.malformedXML = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - Paragraph collection

    func testCollectsNestedParagraphsAndSkipsForeignElements() throws {
        let xml = wrap("""
              <text:p>Direct</text:p>
              <draw:frame><draw:text-box><text:p>In frame</text:p></draw:text-box></draw:frame>
              <text:span><text:p>In span</text:p></text:span>
              <office:note><text:p>In note</text:p></office:note>
              <p xmlns="urn:other">Foreign</p>
        """)
        let document = try OdtDocument(data: Data(xml.utf8))
        XCTAssertEqual(
            document.paragraphs.map(\.text),
            ["Direct", "In frame", "In span", "In note"]
        )
        XCTAssertEqual(document.paragraphs.map(\.index), [1, 2, 3, 4])
        XCTAssertTrue(document.paragraphs.allSatisfy { $0.headingLevel == nil })
        XCTAssertTrue(document.paragraphs.allSatisfy { $0.styleName == nil })
    }

    func testHeadingLevelParsingEdgeCases() throws {
        let xml = wrap("""
              <text:h text:outline-level="2">Two</text:h>
              <text:h text:outline-level="oops">Bad</text:h>
              <text:h>No level</text:h>
              <text:p text:style-name="Standard">Body</text:p>
        """)
        let document = try OdtDocument(data: Data(xml.utf8))
        XCTAssertEqual(document.paragraphs.map(\.headingLevel), [2, nil, nil, nil])
        XCTAssertEqual(document.paragraphs.map(\.styleName), [nil, nil, nil, "Standard"])
        XCTAssertEqual(
            document.paragraphs.map(\.isHeading),
            [true, false, false, false]
        )
    }

    // MARK: - Text collection

    func testTextCollectionHandlesSpacesTabsBreaksAndComments() throws {
        let xml = wrap("""
              <text:p>a<text:s text:c="3"/>b<text:s/>c<text:s text:c="0"/>d\
        <text:tab/>e<text:line-break/>f<!--note-->g</text:p>
        """)
        let document = try OdtDocument(data: Data(xml.utf8))
        XCTAssertEqual(document.paragraphs.count, 1)
        XCTAssertEqual(document.paragraphs[0].text, "a   b c d\te\nfg")
    }

    func testTextCollectionSkipsNonTextNamespaceSpacing() throws {
        // 非 text 命名空间的 <s>/<tab> 不应被当作空格/制表符处理。
        let xml = wrap("""
              <text:p>x<s xmlns="urn:other">ignored</s>y</text:p>
        """)
        let document = try OdtDocument(data: Data(xml.utf8))
        XCTAssertEqual(document.paragraphs[0].text, "xignoredy")
    }

    // MARK: - Editing / saving

    func testReplaceRejectsZeroAndNegativeIndex() throws {
        var document = try OdtDocument(data: Data(wrap("<text:p>Only</text:p>").utf8))
        for index in [0, -1, 2] {
            XCTAssertThrowsError(try document.replaceParagraphText(at: index, with: "x")) { error in
                XCTAssertEqual(error as? OdtError, .paragraphOutOfRange(index))
            }
        }
    }

    func testSerializedKeepsFlatXMLAndReportsSourceURL() throws {
        let data = Data(wrap("<text:p>Only</text:p>").utf8)
        let url = URL(fileURLWithPath: "/tmp/sample.fodt")
        var document = try OdtDocument(data: data, sourceURL: url)
        XCTAssertTrue(document.isFlat)
        XCTAssertEqual(document.sourceURL, url)

        try document.replaceParagraphText(at: 1, with: "Changed")
        let serialized = document.serialized()
        XCTAssertFalse(serialized.starts(with: Data("PK".utf8)))
        XCTAssertTrue(String(decoding: serialized, as: UTF8.self).contains("Changed"))
    }

    func testSaveToUnwritableDestinationThrowsSaveFailed() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let flat = try OdtDocument(data: Data(wrap("<text:p>Only</text:p>").utf8))
        let flatTarget = directory.appendingPathComponent("missing/out.fodt")
        XCTAssertThrowsError(try flat.save(to: flatTarget)) { error in
            guard case OdtError.saveFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }

        let zipped = try OdtDocument(data: try makeZip(content: wrap("<text:p>Only</text:p>")))
        XCTAssertFalse(zipped.isFlat)
        let zipTarget = directory.appendingPathComponent("missing/out.odt")
        XCTAssertThrowsError(try zipped.save(to: zipTarget)) { error in
            guard case OdtError.saveFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testSaveZipKeepsSourceURLAndRewritesContent() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let source = directory.appendingPathComponent("sample.odt")
        try makeZip(
            content: wrap("<text:p>First</text:p><text:p>Second</text:p>"),
            extra: [("styles.xml", Data("<styles/>".utf8))]
        ).write(to: source)

        var document = try OdtDocument(contentsOf: source)
        XCTAssertEqual(document.sourceURL, source)
        XCTAssertFalse(document.isFlat)
        try document.replaceParagraphText(at: 2, with: "Rewritten")

        let destination = directory.appendingPathComponent("out.odt")
        try document.save(to: destination)

        let reopened = try OdtDocument(contentsOf: destination)
        XCTAssertEqual(reopened.paragraphs.map(\.text), ["First", "Rewritten"])
        XCTAssertTrue(try OpcArchive(contentsOf: destination).contains("styles.xml"))
    }
}
