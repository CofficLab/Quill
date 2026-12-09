import AppKit
import XCTest
@testable import PluginDocxEditor

final class WordPdfExporterTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WordPdfExporterTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func testWritesPaginatedPDF() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("out.pdf")

        let text = (1...80)
            .map { "Paragraph \($0). Lorem ipsum dolor sit amet, consectetur adipiscing elit." }
            .joined(separator: "\n\n")
        let attributed = NSAttributedString(
            string: text,
            attributes: [.font: NSFont.systemFont(ofSize: 12)]
        )

        try WordPdfExporter.write(attributed, to: url)

        let data = try Data(contentsOf: url)
        XCTAssertTrue(data.starts(with: Data("%PDF".utf8)))

        let pdf = try XCTUnwrap(CGPDFDocument(url as CFURL))
        XCTAssertGreaterThanOrEqual(pdf.numberOfPages, 1)
    }

    func testEmptyDocumentIsRejected() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("empty.pdf")

        XCTAssertThrowsError(try WordPdfExporter.write(NSAttributedString(string: ""), to: url)) { error in
            guard case WordPdfExporter.ExportError.emptyDocument = error else {
                return XCTFail("应拒绝空文档，实际错误：\(error)")
            }
        }
    }
}
