import DocxKit
import Foundation
import KitAgentTool
import XCTest
@testable import PluginDocxEditor

/// 工具层测试：段落编号语义（1 起）与写回链路。
///
/// 编号偏移一次就会改错段落，这里用真实 docx 夹具把语义钉死。
@MainActor
final class DocxDocumentToolTests: XCTestCase {

    private var workDirectory: URL!

    override func setUpWithError() throws {
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuillDocxToolTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let workDirectory {
            try? FileManager.default.removeItem(at: workDirectory)
        }
    }

    // MARK: - Cases

    func testReplaceHitsRequestedParagraphAndKeepsFormatting() async throws {
        let (url, model, access) = try makeFixture()
        let tool = DocxReplaceParagraphTool(access: access)

        _ = try await tool.execute(arguments: [
            "index": ToolArgument(2),
            "text": ToolArgument("第二段改"),
        ])

        let document = try DocxDocument(contentsOf: url)
        XCTAssertEqual(document.paragraphs.map(\.text), ["第一段", "第二段改", "第三段"])
        XCTAssertEqual(model.activeDocument?.paragraphs.map(\.text), ["第一段", "第二段改", "第三段"])

        let xml = String(decoding: try XCTUnwrap(
            OpcArchive(data: Data(contentsOf: url)).data(for: "word/document.xml")
        ), as: UTF8.self)
        XCTAssertTrue(xml.contains("<w:b/>") || xml.contains("<w:b />"), "原有加粗必须保留")
    }

    func testDeleteUsesOneBasedIndex() async throws {
        let (url, _, access) = try makeFixture()
        let tool = DocxDeleteParagraphTool(access: access)

        _ = try await tool.execute(arguments: ["index": ToolArgument(1)])

        let document = try DocxDocument(contentsOf: url)
        XCTAssertEqual(document.paragraphs.map(\.text), ["第二段", "第三段"])
    }

    func testInsertAfterZeroInsertsAtBeginning() async throws {
        let (url, _, access) = try makeFixture()
        let tool = DocxInsertParagraphTool(access: access)

        _ = try await tool.execute(arguments: [
            "index": ToolArgument(0),
            "text": ToolArgument("开头"),
        ])

        let document = try DocxDocument(contentsOf: url)
        XCTAssertEqual(document.paragraphs.map(\.text), ["开头", "第一段", "第二段", "第三段"])
    }

    func testReplaceOutOfRangeThrows() async throws {
        let (_, _, access) = try makeFixture()
        let tool = DocxReplaceParagraphTool(access: access)

        do {
            _ = try await tool.execute(arguments: [
                "index": ToolArgument(99),
                "text": ToolArgument("x"),
            ])
            XCTFail("越界编号必须抛错")
        } catch {
            // 预期：DocxError.paragraphOutOfRange
        }
    }

    func testEveryEditLeavesBackup() async throws {
        let (_, _, access) = try makeFixture()
        let tool = DocxReplaceParagraphTool(access: access)
        _ = try await tool.execute(arguments: [
            "index": ToolArgument(1),
            "text": ToolArgument("改"),
        ])

        let backups = try FileManager.default.contentsOfDirectory(
            at: workDirectory.appendingPathComponent("backups", isDirectory: true),
            includingPropertiesForKeys: nil
        )
        XCTAssertEqual(backups.count, 1, "每次写入前都应备份原文")
    }

    func testReadDocumentListsNumberedParagraphs() async throws {
        let (_, _, access) = try makeFixture()
        let tool = DocxReadDocumentTool(access: access)

        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("[1] 第一段"))
        XCTAssertTrue(output.contains("[2] 第二段"))
    }

    // MARK: - Fixture

    private func makeFixture() throws -> (URL, DocxEditorModel, DocxDocumentAccess) {
        let url = workDirectory.appendingPathComponent("fixture.docx")
        let data = try OpcArchive.build(entries: [
            (name: "[Content_Types].xml", data: Data(Self.contentTypes.utf8)),
            (name: "word/document.xml", data: Data(Self.documentXML.utf8)),
        ])
        try data.write(to: url)

        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: workDirectory.appendingPathComponent("converted", isDirectory: true)
        )
        XCTAssertTrue(model.open(url), "夹具必须能被打开")

        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: workDirectory.appendingPathComponent("backups", isDirectory: true)
        )
        return (url, model, access)
    }

    private static let contentTypes = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
      <Default Extension="xml" ContentType="application/xml"/>
    </Types>
    """

    private static let documentXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body>
        <w:p><w:r><w:t>第一段</w:t></w:r></w:p>
        <w:p><w:r><w:rPr><w:b/></w:rPr><w:t>第二段</w:t></w:r></w:p>
        <w:p><w:r><w:t>第三段</w:t></w:r></w:p>
      </w:body>
    </w:document>
    """
}
