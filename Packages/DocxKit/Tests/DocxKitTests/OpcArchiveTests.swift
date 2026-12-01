import XCTest
@testable import DocxKit

final class OpcArchiveTests: XCTestCase {

    func testRoundTrip() throws {
        let entries: [(name: String, data: Data)] = [
            ("[Content_Types].xml", Data(Fixture.contentTypesXML.utf8)),
            ("word/document.xml", Data(Fixture.documentXML.utf8)),
            ("word/media/image1.png", Data(repeating: 0xAB, count: 4096)),
        ]
        let archive = try OpcArchive(data: OpcArchive.build(entries: entries))

        XCTAssertEqual(archive.entries.count, 3)
        for entry in entries {
            XCTAssertTrue(archive.contains(entry.name))
            XCTAssertEqual(try archive.data(for: entry.name), entry.data)
        }
    }

    func testReplacingEntryKeepsOthersByteIdentical() throws {
        let original = try OpcArchive(data: Fixture.makeDocx())
        let replacement = Data("<w:document/>".utf8)
        let rebuilt = try original.replacing(entry: "word/document.xml", with: replacement)
        let archive = try OpcArchive(data: rebuilt)

        XCTAssertEqual(try archive.data(for: "word/document.xml"), replacement)

        for name in ["[Content_Types].xml", "_rels/.rels", "word/styles.xml"] {
            let before = try XCTUnwrap(original.entry(named: name))
            let after = try XCTUnwrap(archive.entry(named: name))
            XCTAssertEqual(after.rawPayload, before.rawPayload, "\(name) 的压缩字节必须原样保留")
            XCTAssertEqual(after.crc, before.crc)
            XCTAssertEqual(try archive.data(for: name), try original.data(for: name))
        }
    }

    func testPreservesEntryOrder() throws {
        let original = try OpcArchive(data: Fixture.makeDocx())
        let rebuilt = try OpcArchive(
            data: original.replacing(entry: "word/document.xml", with: Data("<w:document/>".utf8))
        )
        XCTAssertEqual(rebuilt.entries.map(\.name), original.entries.map(\.name))
    }

    func testRejectsUnknownCompressionMethod() throws {
        var bytes = [UInt8](try OpcArchive.build(entries: [
            ("word/document.xml", Data(Fixture.documentXML.utf8)),
        ]))

        func patch(method: UInt16, after signature: [UInt8], methodOffset: Int) throws {
            guard let range = bytes.firstRange(of: signature) else {
                throw DocxError.corruptArchive("测试夹具缺少签名")
            }
            let offset = range.lowerBound + methodOffset
            bytes[offset] = UInt8(truncatingIfNeeded: method)
            bytes[offset + 1] = UInt8(truncatingIfNeeded: method >> 8)
        }

        try patch(method: 12, after: [0x50, 0x4B, 0x03, 0x04], methodOffset: 8)
        try patch(method: 12, after: [0x50, 0x4B, 0x01, 0x02], methodOffset: 10)

        let archive = try OpcArchive(data: Data(bytes))
        XCTAssertThrowsError(try archive.data(for: "word/document.xml")) { error in
            XCTAssertEqual(error as? DocxError, .unsupportedCompression(12))
        }
    }
}

private extension Array where Element == UInt8 {
    func firstRange(of pattern: [UInt8]) -> Range<Int>? {
        guard !pattern.isEmpty, count >= pattern.count else { return nil }
        for start in 0...(count - pattern.count) where Array(self[start..<(start + pattern.count)]) == pattern {
            return start..<(start + pattern.count)
        }
        return nil
    }
}
