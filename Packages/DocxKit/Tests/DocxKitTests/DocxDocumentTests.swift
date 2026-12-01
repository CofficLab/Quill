import XCTest
@testable import DocxKit

final class DocxDocumentTests: XCTestCase {

    func testReadsParagraphStructure() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        let document = try DocxDocument(contentsOf: url)

        XCTAssertEqual(document.paragraphs.count, 5)
        XCTAssertEqual(document.paragraphs.map(\.text), [
            "项目计划", "第一段 正文继续", "列表项", "单元格", "小节",
        ])

        XCTAssertEqual(document.paragraphs[0].styleID, "Heading1")
        XCTAssertEqual(document.paragraphs[0].styleName, "heading 1")
        XCTAssertEqual(document.paragraphs[0].headingLevel, 1)

        XCTAssertEqual(document.paragraphs[1].headingLevel, nil)
        XCTAssertNil(document.paragraphs[1].numberingLevel)

        XCTAssertEqual(document.paragraphs[2].numberingLevel, 1)
        XCTAssertEqual(document.paragraphs[2].isListItem, true)

        XCTAssertTrue(document.paragraphs[3].isInTable)
        XCTAssertFalse(document.paragraphs[0].isInTable)

        XCTAssertEqual(document.paragraphs[4].headingLevel, 2)
    }

    func testOutline() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        let document = try DocxDocument(contentsOf: url)

        XCTAssertEqual(document.outline, [
            DocxOutlineItem(level: 1, paragraphIndex: 1, text: "项目计划"),
            DocxOutlineItem(level: 2, paragraphIndex: 5, text: "小节"),
        ])
    }

    func testDetectsTrackedChangesSetting() throws {
        let settings = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:trackChanges/></w:settings>
        """
        let url = try Fixture.write(Fixture.makeDocx(settings: settings))
        XCTAssertTrue(try DocxDocument(contentsOf: url).trackChangesEnabled)

        let plainURL = try Fixture.write(Fixture.makeDocx())
        XCTAssertFalse(try DocxDocument(contentsOf: plainURL).trackChangesEnabled)
    }

    func testReplaceParagraphKeepsFormattingAndBookmarks() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)

        try document.replaceParagraphText(at: 2, with: "改写后的第二段")
        XCTAssertEqual(document.paragraphs[1].text, "改写后的第二段")
        XCTAssertEqual(document.paragraphs[0].text, "项目计划")
        XCTAssertEqual(document.paragraphs[2].text, "列表项")

        let outputURL = url.deletingLastPathComponent().appendingPathComponent("edited.docx")
        try document.save(to: outputURL)

        let reopened = try DocxDocument(contentsOf: outputURL)
        XCTAssertEqual(reopened.paragraphs[1].text, "改写后的第二段")
        XCTAssertEqual(reopened.paragraphs.count, 5)

        let xml = String(decoding: try OpcArchive(contentsOf: outputURL).data(for: "word/document.xml"), as: UTF8.self)
        XCTAssertTrue(xml.contains("bookmarkStart"), "书签锚点必须保留")
        XCTAssertTrue(xml.contains("<w:b/>") || xml.contains("<w:b></w:b>"), "原 run 的加粗格式必须保留")
        XCTAssertTrue(xml.contains("sectPr"), "节属性必须保留")
    }

    func testReplaceParagraphRejectsOutOfRange() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)
        XCTAssertThrowsError(try document.replaceParagraphText(at: 99, with: "x")) { error in
            XCTAssertEqual(error as? DocxError, .paragraphOutOfRange(index: 99, count: 5))
        }
    }

    func testInsertParagraphAfter() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)

        try document.insertParagraph(afterParagraph: 2, text: "新增段落", styleID: "Heading3")
        XCTAssertEqual(document.paragraphs.count, 6)
        XCTAssertEqual(document.paragraphs[2].text, "新增段落")
        XCTAssertEqual(document.paragraphs[2].styleID, "Heading3")
        XCTAssertEqual(document.paragraphs[3].text, "列表项")

        let outputURL = url.deletingLastPathComponent().appendingPathComponent("inserted.docx")
        try document.save(to: outputURL)
        XCTAssertEqual(try DocxDocument(contentsOf: outputURL).paragraphs[2].text, "新增段落")
    }

    func testInsertAtBeginning() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)

        try document.insertParagraph(afterParagraph: 0, text: "开头", styleID: nil)
        XCTAssertEqual(document.paragraphs.first?.text, "开头")
        XCTAssertEqual(document.paragraphs.count, 6)
    }

    func testDeleteParagraph() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)

        try document.deleteParagraph(at: 3)
        XCTAssertEqual(document.paragraphs.count, 4)
        XCTAssertFalse(document.paragraphs.contains { $0.text == "列表项" })

        let outputURL = url.deletingLastPathComponent().appendingPathComponent("deleted.docx")
        try document.save(to: outputURL)
        XCTAssertEqual(try DocxDocument(contentsOf: outputURL).paragraphs.count, 4)
    }

    func testDeleteRefusesLastParagraphInTableCell() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)

        // 第 4 段是表格单元格里唯一的段落。
        XCTAssertThrowsError(try document.deleteParagraph(at: 4)) { error in
            XCTAssertEqual(error as? DocxError, .cannotDeleteLastParagraph)
        }
    }

    func testRejectsNonZipData() throws {
        let url = try Fixture.write(Data("not a docx".utf8), name: "broken.docx")
        XCTAssertThrowsError(try DocxDocument(contentsOf: url))
    }

    func testRejectsZipWithoutDocumentPart() throws {
        let data = try OpcArchive.build(entries: [
            ("[Content_Types].xml", Data(Fixture.contentTypesXML.utf8)),
        ])
        let url = try Fixture.write(data, name: "incomplete.docx")
        XCTAssertThrowsError(try DocxDocument(contentsOf: url)) { error in
            XCTAssertEqual(error as? DocxError, .missingPart("word/document.xml"))
        }
    }

    func testMultiLineTextBecomesLineBreaks() throws {
        let url = try Fixture.write(Fixture.makeDocx())
        var document = try DocxDocument(contentsOf: url)

        try document.replaceParagraphText(at: 2, with: "第一行\n第二行")
        XCTAssertEqual(document.paragraphs[1].text, "第一行\n第二行")
    }
}
