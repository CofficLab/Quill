import Foundation
import PDFKit
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatKind.swift`：枚举元数据、`FormatDisplayLoader` 的五种格式分支、
/// 编码回退、体积上限与 `FormatLoadError` / `Optional.unwrap()`。
final class FormatKindCoverageTests: XCTestCase {

    // MARK: - 枚举元数据

    func testEveryKindExposesDistinctMetadata() {
        XCTAssertEqual(FormatKind.allCases.count, 5)
        XCTAssertEqual(
            FormatKind.allCases.map(\.displayName),
            ["Text", "ODT", "HTML", "RTF", "PDF"]
        )
        XCTAssertEqual(FormatKind.plainText.supportedExtensions, ["txt", "tex", "srt", "vtt"])
        XCTAssertEqual(FormatKind.odt.supportedExtensions, ["odt", "fodt"])
        XCTAssertEqual(FormatKind.html.supportedExtensions, ["html", "htm"])
        XCTAssertEqual(FormatKind.rtf.supportedExtensions, ["rtf"])
        XCTAssertEqual(FormatKind.pdf.supportedExtensions, ["pdf"])

        XCTAssertEqual(
            FormatKind.allCases.map(\.entryIcon),
            [
                "text.alignleft", "doc.richtext",
                "chevron.left.forwardslash.chevron.right", "doc.append", "doc.viewfinder",
            ]
        )
        XCTAssertEqual(FormatKind.plainText.emptyHint, "支持 .txt / .tex / .srt / .vtt")
        XCTAssertEqual(FormatKind.odt.emptyHint, "支持 .odt / .fodt")
        XCTAssertEqual(FormatKind.html.emptyHint, "支持 .html / .htm")
        XCTAssertEqual(FormatKind.rtf.emptyHint, "支持 .rtf")
        XCTAssertEqual(FormatKind.pdf.emptyHint, "支持 .pdf（只读）")

        XCTAssertEqual(FormatKind.html.blockNoun, "文本块")
        XCTAssertEqual(FormatKind.pdf.blockNoun, "页")
        for kind in [FormatKind.plainText, .odt, .rtf] {
            XCTAssertEqual(kind.blockNoun, "段落")
        }

        // rawValue 往返。
        for kind in FormatKind.allCases {
            XCTAssertEqual(FormatKind(rawValue: kind.rawValue), kind)
        }
        XCTAssertNil(FormatKind(rawValue: "docx"))
    }

    // MARK: - plainText

    func testPlainTextReadsUTF8() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("héllo\n世界", to: file)

        XCTAssertEqual(try FormatDisplayLoader.text(for: .plainText, at: file), "héllo\n世界")
        XCTAssertEqual(try FormatDisplayLoader.readText(at: file), "héllo\n世界")
    }

    func testPlainTextFallsBackToUTF16() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("b.txt")
        // UTF-16LE BOM + "A"：UTF-8 解码失败，UTF-16 解码成功。
        try FormatTestSupport.write(Data([0xFF, 0xFE, 0x41, 0x00]), to: file)

        XCTAssertEqual(try FormatDisplayLoader.readText(at: file), "A")
    }

    func testPlainTextRejectsUnknownEncoding() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("c.txt")
        try FormatTestSupport.write(Data([0xD8, 0x00, 0x00]), to: file)

        XCTAssertThrowsError(try FormatDisplayLoader.readText(at: file)) { error in
            guard case FormatLoadError.unreadable(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "文本编码无法识别（既不是 UTF-8，也不是 UTF-16）")
            XCTAssertEqual(
                (error as? LocalizedError)?.errorDescription,
                "无法读取文件：文本编码无法识别（既不是 UTF-8，也不是 UTF-16）"
            )
        }
    }

    func testPlainTextRejectsMissingFile() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("missing.txt")

        XCTAssertThrowsError(try FormatDisplayLoader.readText(at: file)) { error in
            guard case FormatLoadError.unreadable = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testPlainTextRejectsOversizedFile() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("big.txt")
        let limit = FormatDisplayLoader.maxDisplayBytes
        try FormatTestSupport.write(Data(repeating: 0x61, count: limit + 1), to: file)

        XCTAssertThrowsError(try FormatDisplayLoader.readText(at: file)) { error in
            guard case FormatLoadError.tooLarge(let reported) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reported, limit)
            XCTAssertEqual(
                (error as? LocalizedError)?.errorDescription,
                "文件超过 2 MB，Quill 暂不支持在界面中预览。"
            )
        }

        // 恰好等于上限的文件仍可读取。
        let exact = directory.appendingPathComponent("exact.txt")
        try FormatTestSupport.write(Data(repeating: 0x61, count: limit), to: exact)
        XCTAssertEqual(try FormatDisplayLoader.readText(at: exact).count, limit)
    }

    // MARK: - odt / html / rtf

    func testOdtDisplayLoaderPrefixesHeadings() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.fodt")
        try FormatTestSupport.write(FormatTestSupport.odtContentXML, to: file)

        let text = try FormatDisplayLoader.text(for: .odt, at: file)
        XCTAssertEqual(text, "# Title\n\nHello world  end\n\nItem one")
    }

    func testHtmlDisplayLoaderJoinsBlocks() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.html")
        try FormatTestSupport.write(FormatTestSupport.html, to: file)

        let text = try FormatDisplayLoader.text(for: .html, at: file)
        XCTAssertEqual(text, "Title\n\nHello world & all\n\nOne\n\nTwo")
    }

    func testRtfDisplayLoaderJoinsParagraphs() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.rtf")
        try FormatTestSupport.write(FormatTestSupport.rtf, to: file)

        let text = try FormatDisplayLoader.text(for: .rtf, at: file)
        XCTAssertEqual(text, "Hello bold world\n\nSecond 你")
    }

    // MARK: - pdf

    func testPdfDisplayLoaderReportsPageCount() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.pdf")
        try FormatTestSupport.write(FormatTestSupport.makePDFData(pages: ["One", "Two", "Three"]), to: file)

        let text = try FormatDisplayLoader.text(for: .pdf, at: file)
        XCTAssertTrue(text.contains("共 3 页"), text)
        XCTAssertTrue(text.contains("PDF 是只读格式"), text)
    }

    func testPdfDisplayLoaderRejectsNonPdf() throws {
        let directory = try FormatTestSupport.makeTemporaryDirectory("FormatKindTests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("fake.pdf")
        try FormatTestSupport.write("not a pdf", to: file)

        XCTAssertThrowsError(try FormatDisplayLoader.text(for: .pdf, at: file)) { error in
            guard case FormatLoadError.unreadable(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "文件内容无法解析")
        }
    }

    // MARK: - Optional.unwrap

    func testOptionalUnwrapThrowsOnNil() {
        let value: Int? = 7
        XCTAssertEqual(try value.unwrap(), 7)

        let missing: Int? = nil
        XCTAssertThrowsError(try missing.unwrap()) { error in
            guard case FormatLoadError.unreadable(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "文件内容无法解析")
        }
    }
}
