import XCTest
@testable import DocxKit

/// `DocxDocument` 的解析分支、编辑边界与错误路径。
final class DocxDocumentCoverageTests: XCTestCase {

    // MARK: - Helpers

    private func withDocx<T>(
        document: String,
        styles: String? = Fixture.stylesXML,
        settings: String? = nil,
        _ body: (URL) throws -> T
    ) throws -> T {
        let data = try Fixture.makeDocx(document: document, styles: styles, settings: settings)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DocxDocumentCoverage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("fixture.docx")
        try data.write(to: url)
        return try body(url)
    }

    private func documentXML(body: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><w:body>\(body)</w:body></w:document>
        """
    }

    private func stylesXML(_ inner: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\(inner)</w:styles>
        """
    }

    // MARK: - Model flags

    func testParagraphIdentityAndFlags() throws {
        try withDocx(document: Fixture.documentXML) { url in
            let document = try DocxDocument(contentsOf: url)
            XCTAssertEqual(document.paragraphs.map(\.id), [1, 2, 3, 4, 5])
            XCTAssertTrue(document.paragraphs[0].isHeading)
            XCTAssertFalse(document.paragraphs[1].isHeading)
            XCTAssertTrue(document.paragraphs[2].isListItem)
            XCTAssertFalse(document.paragraphs[0].isListItem)
        }
    }

    func testIsEmptyForBlankParagraphs() throws {
        let blank = documentXML(body: """
        <w:p><w:r><w:t>   </w:t></w:r></w:p><w:p><w:r><w:t>\t</w:t></w:r></w:p>
        """)
        try withDocx(document: blank) { url in
            XCTAssertTrue(try DocxDocument(contentsOf: url).isEmpty)
        }
        try withDocx(document: Fixture.documentXML) { url in
            XCTAssertFalse(try DocxDocument(contentsOf: url).isEmpty)
        }
    }

    // MARK: - Loading errors

    func testRejectsPackageWithoutContentTypes() throws {
        let data = try OpcArchive.build(entries: [
            ("word/document.xml", Data(Fixture.documentXML.utf8)),
        ])
        try withTemporaryDirectory { directory in
            let url = directory.appendingPathComponent("no-types.docx")
            try data.write(to: url)
            XCTAssertThrowsError(try DocxDocument(contentsOf: url)) { error in
                XCTAssertEqual(error as? DocxError, .notADocx("no-types.docx"))
            }
        }
    }

    func testRejectsUnparsableDocumentPart() throws {
        try withDocx(document: "<w:document><w:body>") { url in
            XCTAssertThrowsError(try DocxDocument(contentsOf: url)) { error in
                XCTAssertEqual(error as? DocxError, .corruptArchive("document.xml 无法解析"))
            }
        }
    }

    // MARK: - Style resolution

    func testMissingStylesPartFallsBackToStyleID() throws {
        let document = documentXML(body: """
        <w:p><w:pPr><w:pStyle w:val="Heading2"/></w:pPr><w:r><w:t>标题</w:t></w:r></w:p>
        """)
        try withDocx(document: document, styles: nil) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].styleID, "Heading2")
            XCTAssertNil(parsed.paragraphs[0].styleName)
            XCTAssertEqual(parsed.paragraphs[0].headingLevel, 2)
        }
    }

    func testIgnoresStylesWithoutIDOrWithNonParagraphType() throws {
        let styles = stylesXML("""
        <w:style w:type="paragraph"><w:name w:val="没有 styleId"/></w:style>\
        <w:style w:type="character" w:styleId="Char1"><w:name w:val="字符样式"/></w:style>\
        <w:style w:type="paragraph" w:styleId="Normal"><w:name w:val="Normal"/></w:style>
        """)
        let document = documentXML(body: """
        <w:p><w:pPr><w:pStyle w:val="Char1"/></w:pPr><w:r><w:t>字符</w:t></w:r></w:p>\
        <w:p><w:pPr><w:pStyle w:val="Normal"/></w:pPr><w:r><w:t>正文</w:t></w:r></w:p>
        """)
        try withDocx(document: document, styles: styles) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertNil(parsed.paragraphs[0].styleName)
            XCTAssertNil(parsed.paragraphs[0].headingLevel)
            XCTAssertEqual(parsed.paragraphs[1].styleName, "Normal")
        }
    }

    func testResolvesOutlineLevelThroughBasedOnChain() throws {
        let styles = stylesXML("""
        <w:style w:type="paragraph" w:styleId="Custom"><w:basedOn w:val="Base"/></w:style>\
        <w:style w:type="paragraph" w:styleId="Base"><w:name w:val="Base Name"/><w:pPr><w:outlineLvl w:val="1"/></w:pPr></w:style>
        """)
        let document = documentXML(body: """
        <w:p><w:pPr><w:pStyle w:val="Custom"/></w:pPr><w:r><w:t>自定义</w:t></w:r></w:p>
        """)
        try withDocx(document: document, styles: styles) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].styleName, "Base Name")
            XCTAssertEqual(parsed.paragraphs[0].headingLevel, 2)
        }
    }

    func testResolvesStyleNameThroughDeepChainWithoutNames() throws {
        let chain = (0...10).map { index -> String in
            let basedOn = index < 10 ? "<w:basedOn w:val=\"S\(index + 1)\"/>" : ""
            return "<w:style w:type=\"paragraph\" w:styleId=\"S\(index)\">\(basedOn)</w:style>"
        }.joined()
        let document = documentXML(body: """
        <w:p><w:pPr><w:pStyle w:val="S0"/></w:pPr><w:r><w:t>深层</w:t></w:r></w:p>
        """)
        try withDocx(document: document, styles: stylesXML(chain)) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].styleID, "S0")
            XCTAssertNil(parsed.paragraphs[0].styleName)
            XCTAssertNil(parsed.paragraphs[0].headingLevel)
        }
    }

    func testRecognisesChineseHeadingStyleNames() throws {
        let styles = stylesXML("""
        <w:style w:type="paragraph" w:styleId="CN1"><w:name w:val="标题 1"/></w:style>\
        <w:style w:type="paragraph" w:styleId="CN2"><w:name w:val="標題2"/></w:style>\
        <w:style w:type="paragraph" w:styleId="CNX"><w:name w:val="标题 十二"/></w:style>
        """)
        let document = documentXML(body: """
        <w:p><w:pPr><w:pStyle w:val="CN1"/></w:pPr><w:r><w:t>一</w:t></w:r></w:p>\
        <w:p><w:pPr><w:pStyle w:val="CN2"/></w:pPr><w:r><w:t>二</w:t></w:r></w:p>\
        <w:p><w:pPr><w:pStyle w:val="CNX"/></w:pPr><w:r><w:t>十二</w:t></w:r></w:p>
        """)
        try withDocx(document: document, styles: styles) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].headingLevel, 1)
            XCTAssertEqual(parsed.paragraphs[1].headingLevel, 2)
            XCTAssertNil(parsed.paragraphs[2].headingLevel)
        }
    }

    func testInlineOutlineLevelWins() throws {
        let document = documentXML(body: """
        <w:p><w:pPr><w:outlineLvl w:val="2"/></w:pPr><w:r><w:t>内联三级</w:t></w:r></w:p>\
        <w:p><w:pPr><w:outlineLvl w:val="9"/></w:pPr><w:r><w:t>越界</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].headingLevel, 3)
            XCTAssertNil(parsed.paragraphs[1].headingLevel)
        }
    }

    func testNumberingLevelVariants() throws {
        let document = documentXML(body: """
        <w:p><w:pPr><w:numPr><w:numId w:val="1"/></w:numPr></w:pPr><w:r><w:t>仅 numId</w:t></w:r></w:p>\
        <w:p><w:pPr><w:numPr><w:ilvl w:val="2"/></w:numPr></w:pPr><w:r><w:t>仅 ilvl</w:t></w:r></w:p>\
        <w:p><w:pPr><w:numPr/></w:pPr><w:r><w:t>空 numPr</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].numberingLevel, 0)
            XCTAssertEqual(parsed.paragraphs[1].numberingLevel, 2)
            XCTAssertNil(parsed.paragraphs[2].numberingLevel)
            XCTAssertTrue(parsed.paragraphs[0].isListItem)
            XCTAssertFalse(parsed.paragraphs[2].isListItem)
        }
    }

    func testCollectsSpecialTextNodes() throws {
        let document = documentXML(body: """
        <w:p><w:r><w:t>A</w:t><w:tab/><w:br/><w:cr/><w:noBreakHyphen/><w:softHyphen/><w:t>B</w:t></w:r></w:p>\
        <w:p><w:r><w:del><w:delText>删除</w:delText></w:del><w:instrText>域代码</w:instrText><w:t>保留</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            let parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].text, "A\t\n\n-B")
            XCTAssertEqual(parsed.paragraphs[1].text, "保留")
        }
    }

    // MARK: - Editing

    func testInsertParagraphRejectsOutOfRange() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var document = try DocxDocument(contentsOf: url)
            XCTAssertThrowsError(try document.insertParagraph(afterParagraph: 99, text: "x", styleID: nil)) { error in
                XCTAssertEqual(error as? DocxError, .paragraphOutOfRange(index: 99, count: 5))
            }
            XCTAssertThrowsError(try document.insertParagraph(afterParagraph: -1, text: "x", styleID: nil)) { error in
                XCTAssertEqual(error as? DocxError, .paragraphOutOfRange(index: -1, count: 5))
            }
        }
    }

    func testInsertParagraphWithoutBodyThrows() throws {
        let document = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"></w:document>
        """
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            XCTAssertTrue(parsed.paragraphs.isEmpty)
            XCTAssertThrowsError(try parsed.insertParagraph(afterParagraph: 0, text: "x", styleID: nil)) { error in
                XCTAssertEqual(error as? DocxError, .corruptArchive("找不到文档正文"))
            }
        }
    }

    func testInsertParagraphAtBeginningCopiesFirstParagraphProperties() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var document = try DocxDocument(contentsOf: url)
            try document.insertParagraph(afterParagraph: 0, text: "置顶", styleID: nil)
            XCTAssertEqual(document.paragraphs.first?.text, "置顶")
            // 基段落是 Heading1，pPr 被复制，但未指定 styleID 时保留原 pStyle。
            XCTAssertEqual(document.paragraphs.first?.styleID, "Heading1")
        }
    }

    func testInsertParagraphReplacesInheritedStyle() throws {
        let document = documentXML(body: """
        <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>标题</w:t></w:r></w:p>\
        <w:p><w:r><w:t>正文</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.insertParagraph(afterParagraph: 1, text: "插入", styleID: "Heading2")
            XCTAssertEqual(parsed.paragraphs[1].text, "插入")
            XCTAssertEqual(parsed.paragraphs[1].styleID, "Heading2")
            XCTAssertEqual(parsed.paragraphs[1].headingLevel, 2)
        }
    }

    func testInsertEmptyParagraphAddsNoRun() throws {
        let document = documentXML(body: """
        <w:p><w:r><w:t>正文</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.insertParagraph(afterParagraph: 1, text: "", styleID: "Normal")
            XCTAssertEqual(parsed.paragraphs.count, 2)
            XCTAssertEqual(parsed.paragraphs[1].text, "")
            XCTAssertEqual(parsed.paragraphs[1].styleID, "Normal")
        }
    }

    func testDeleteParagraphRejectsOutOfRange() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var document = try DocxDocument(contentsOf: url)
            XCTAssertThrowsError(try document.deleteParagraph(at: 0)) { error in
                XCTAssertEqual(error as? DocxError, .paragraphOutOfRange(index: 0, count: 5))
            }
            XCTAssertThrowsError(try document.deleteParagraph(at: 6)) { error in
                XCTAssertEqual(error as? DocxError, .paragraphOutOfRange(index: 6, count: 5))
            }
        }
    }

    func testDeleteRefusesOnlyParagraph() throws {
        let document = documentXML(body: "<w:p><w:r><w:t>唯一</w:t></w:r></w:p>")
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            XCTAssertThrowsError(try parsed.deleteParagraph(at: 1)) { error in
                XCTAssertEqual(error as? DocxError, .cannotDeleteLastParagraph)
            }
        }
    }

    func testDeleteRefusesSectionParagraph() throws {
        let document = documentXML(body: """
        <w:p><w:sectPr><w:pgSz w:w="11906" w:h="16838"/></w:sectPr><w:r><w:t>节段落</w:t></w:r></w:p>\
        <w:p><w:r><w:t>普通</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            XCTAssertThrowsError(try parsed.deleteParagraph(at: 1)) { error in
                XCTAssertEqual(error as? DocxError, .cannotDeleteSectionParagraph)
            }
            try parsed.deleteParagraph(at: 2)
            XCTAssertEqual(parsed.paragraphs.map(\.text), ["节段落"])
        }
    }

    func testDeleteKeepsOtherParagraphInTableCell() throws {
        let document = documentXML(body: """
        <w:tbl><w:tr><w:tc><w:p><w:r><w:t>甲</w:t></w:r></w:p><w:p><w:r><w:t>乙</w:t></w:r></w:p></w:tc></w:tr></w:tbl>\
        <w:p><w:r><w:t>正文</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.deleteParagraph(at: 1)
            XCTAssertEqual(parsed.paragraphs.map(\.text), ["乙", "正文"])
            XCTAssertThrowsError(try parsed.deleteParagraph(at: 1)) { error in
                XCTAssertEqual(error as? DocxError, .cannotDeleteLastParagraph)
            }
        }
    }

    func testReplaceParagraphWithoutRunProperties() throws {
        let document = documentXML(body: """
        <w:p><w:r><w:t>无格式</w:t></w:r></w:p>\
        <w:p><w:r><w:rPr><w:b/></w:rPr><w:t>加粗</w:t></w:r></w:p>\
        <w:p><w:pPr><w:pStyle w:val="Normal"/></w:pPr></w:p>
        """)
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.replaceParagraphText(at: 1, with: "新的无格式")
            try parsed.replaceParagraphText(at: 3, with: "补上文字")
            XCTAssertEqual(parsed.paragraphs.map(\.text), ["新的无格式", "加粗", "补上文字"])

            let xml = try documentPartXML(of: parsed)
            XCTAssertEqual(xml.components(separatedBy: "<w:b/>").count - 1, 1, "只有原加粗段落保留 rPr")
            XCTAssertTrue(xml.contains("pStyle"))
        }
    }

    func testReplaceParagraphWithEmptyTextRemovesRuns() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.replaceParagraphText(at: 2, with: "")
            XCTAssertEqual(parsed.paragraphs[1].text, "")
            XCTAssertEqual(parsed.paragraphs.count, 5)

            let xml = try documentPartXML(of: parsed)
            XCTAssertTrue(xml.contains("bookmarkStart"), "书签锚点必须保留")
        }
    }

    func testReplaceParagraphAddsPreserveSpaceForPadding() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.replaceParagraphText(at: 2, with: "  缩进文本")
            XCTAssertEqual(parsed.paragraphs[1].text, "  缩进文本")

            let xml = try documentPartXML(of: parsed)
            // 注意：见 testNewlyCreatedNodesLoseWordprocessingPrefix 记录的疑似缺陷，
            // 新建属性以无前缀 + 单引号形式写出，这里断言当前真实行为。
            XCTAssertTrue(xml.contains("space='preserve'"), "XML=\(xml)")
        }
    }

    func testReplaceKeepsHyperlinkAndFieldAnchorsRemoved() throws {
        let document = documentXML(body: """
        <w:p><w:hyperlink r:id="rId1"><w:r><w:t>链接</w:t></w:r></w:hyperlink><w:fldSimple w:instr="PAGE"><w:r><w:t>1</w:t></w:r></w:fldSimple><w:r><w:t>尾</w:t></w:r></w:p>
        """)
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            XCTAssertEqual(parsed.paragraphs[0].text, "链接1尾")
            try parsed.replaceParagraphText(at: 1, with: "替换")
            XCTAssertEqual(parsed.paragraphs[0].text, "替换")
            let xml = try documentPartXML(of: parsed)
            XCTAssertFalse(xml.contains("hyperlink"))
            XCTAssertFalse(xml.contains("fldSimple"))
        }
    }

    /// 记录当前真实行为（疑似缺陷）：`newElement` 用 `XMLNode.element(withName:uri:)`
    /// 创建的节点在序列化时既没有 `w:` 前缀，也没有默认命名空间声明，
    /// Word 打开时会把 `<r>` / `<t>` / `<p>` 当成未知元素。
    func testNewlyCreatedNodesLoseWordprocessingPrefix() throws {
        let document = documentXML(body: "<w:p><w:r><w:t>原文</w:t></w:r></w:p>")
        try withDocx(document: document) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.replaceParagraphText(at: 1, with: "新文本")
            try parsed.insertParagraph(afterParagraph: 1, text: "新段落", styleID: "Normal")

            let xml = try documentPartXML(of: parsed)
            XCTAssertTrue(xml.contains("<r>"), "新建 run 当前不带 w: 前缀")
            XCTAssertTrue(xml.contains("<t>"), "新建文本节点当前不带 w: 前缀")
            XCTAssertTrue(xml.contains("<p>"), "新建段落当前不带 w: 前缀")
            XCTAssertFalse(xml.contains("<w:r>"), "不存在带前缀的新建 run")

            // 但 DocxKit 自己的 XPath 用 local-name()，所以回读仍然正常。
            XCTAssertEqual(parsed.paragraphs.map(\.text), ["新文本", "新段落"])
        }
    }

    func testReplaceParagraphAtLastIndex() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.replaceParagraphText(at: 5, with: "末段改写")
            XCTAssertEqual(parsed.paragraphs.last?.text, "末段改写")
            try parsed.replaceParagraphText(at: 1, with: "首段改写")
            XCTAssertEqual(parsed.paragraphs.first?.text, "首段改写")
        }
    }

    func testSaveAndReloadRoundTrip() throws {
        try withDocx(document: Fixture.documentXML) { url in
            var parsed = try DocxDocument(contentsOf: url)
            try parsed.replaceParagraphText(at: 3, with: "改过的列表项")
            let output = url.deletingLastPathComponent().appendingPathComponent("saved.docx")
            try parsed.save(to: output)

            let reopened = try DocxDocument(contentsOf: output)
            XCTAssertEqual(reopened.paragraphs.map(\.text), parsed.paragraphs.map(\.text))
            XCTAssertEqual(reopened.sourceURL, output)
        }
    }
}

private extension DocxDocumentCoverageTests {
    /// 取出序列化后包里的 `word/document.xml` 文本。
    func documentPartXML(of document: DocxDocument) throws -> String {
        let archive = try OpcArchive(data: try document.serialized())
        return String(decoding: try archive.data(for: DocxDocument.documentPart), as: UTF8.self)
    }

    func withTemporaryDirectory<T>(_ body: (URL) throws -> T) throws -> T {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DocxDocumentCoverage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        return try body(directory)
    }
}
