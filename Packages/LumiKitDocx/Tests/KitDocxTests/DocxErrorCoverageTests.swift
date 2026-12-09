import XCTest
@testable import KitDocx

/// `DocxError` 的本地化描述与相等性。
final class DocxErrorCoverageTests: XCTestCase {

    func testErrorDescriptions() {
        XCTAssertEqual(
            DocxError.notADocx("a.docx").errorDescription,
            "不是有效的 DOCX 文档：a.docx"
        )
        XCTAssertEqual(
            DocxError.corruptArchive("细节").errorDescription,
            "文档包已损坏：细节"
        )
        XCTAssertEqual(
            DocxError.missingPart("word/document.xml").errorDescription,
            "文档缺少必需部件：word/document.xml"
        )
        XCTAssertEqual(
            DocxError.unsupportedZip64.errorDescription,
            "暂不支持 ZIP64 格式的文档包"
        )
        XCTAssertEqual(
            DocxError.unsupportedCompression(12).errorDescription,
            "不支持的 ZIP 压缩方法：12"
        )
        XCTAssertEqual(
            DocxError.paragraphOutOfRange(index: 9, count: 3).errorDescription,
            "段落序号 9 超出范围（当前文档共 3 段）"
        )
        XCTAssertEqual(
            DocxError.cannotDeleteLastParagraph.errorDescription,
            "不能删除文档中的最后一个段落"
        )
        XCTAssertEqual(
            DocxError.cannotDeleteSectionParagraph.errorDescription,
            "该段落带有节属性（分节/页面设置），不能直接删除"
        )
        XCTAssertEqual(
            DocxError.serializationFailed.errorDescription,
            "文档内容序列化失败"
        )
    }

    func testAllCasesProduceNonEmptyLocalizedDescription() {
        let all: [DocxError] = [
            .notADocx("x"),
            .corruptArchive("x"),
            .missingPart("x"),
            .unsupportedZip64,
            .unsupportedCompression(1),
            .paragraphOutOfRange(index: 1, count: 1),
            .cannotDeleteLastParagraph,
            .cannotDeleteSectionParagraph,
            .serializationFailed,
        ]
        for error in all {
            let description = try? XCTUnwrap(error.errorDescription)
            XCTAssertFalse(description?.isEmpty ?? true, "\(error) 缺少描述")
            // LocalizedError 桥接：localizedDescription 走 errorDescription。
            XCTAssertEqual(error.localizedDescription, error.errorDescription)
        }
    }

    func testEquatableConformance() {
        XCTAssertEqual(DocxError.notADocx("a"), DocxError.notADocx("a"))
        XCTAssertNotEqual(DocxError.notADocx("a"), DocxError.notADocx("b"))
        XCTAssertNotEqual(DocxError.unsupportedCompression(8), DocxError.unsupportedCompression(9))
        XCTAssertEqual(
            DocxError.paragraphOutOfRange(index: 1, count: 2),
            DocxError.paragraphOutOfRange(index: 1, count: 2)
        )
        XCTAssertNotEqual(DocxError.cannotDeleteLastParagraph, DocxError.cannotDeleteSectionParagraph)
        XCTAssertNotEqual(DocxError.missingPart("a"), DocxError.corruptArchive("a"))
    }
}
