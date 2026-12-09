import XCTest
@testable import KitDocx

/// `OpcArchive` 的损坏包、存储条目与写入边界。
final class OpcArchiveCoverageTests: XCTestCase {

    // MARK: - Helpers

    private func withTemporaryDirectory<T>(_ body: (URL) throws -> T) throws -> T {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpcArchiveCoverage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        return try body(directory)
    }

    private func u16(_ bytes: [UInt8], _ offset: Int) -> Int {
        Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
    }

    private func u32(_ bytes: [UInt8], _ offset: Int) -> Int {
        Int(bytes[offset])
            | (Int(bytes[offset + 1]) << 8)
            | (Int(bytes[offset + 2]) << 16)
            | (Int(bytes[offset + 3]) << 24)
    }

    private func setU16(_ bytes: inout [UInt8], _ offset: Int, _ value: Int) {
        bytes[offset] = UInt8(truncatingIfNeeded: value)
        bytes[offset + 1] = UInt8(truncatingIfNeeded: value >> 8)
    }

    private func setU32(_ bytes: inout [UInt8], _ offset: Int, _ value: Int) {
        bytes[offset] = UInt8(truncatingIfNeeded: value)
        bytes[offset + 1] = UInt8(truncatingIfNeeded: value >> 8)
        bytes[offset + 2] = UInt8(truncatingIfNeeded: value >> 16)
        bytes[offset + 3] = UInt8(truncatingIfNeeded: value >> 24)
    }

    /// 手写一个只含「存储（method 0）」条目的 ZIP，CRC 由内部 `CRC32` 计算。
    private func makeStoredZip(
        entries: [(name: String, data: Data)],
        method: UInt16 = 0,
        declaredUncompressedSize: Int? = nil,
        declaredCompressedSize: Int? = nil,
        declaredCRC: UInt32? = nil
    ) -> Data {
        var local = Data()
        var central = Data()
        var offsets: [Int] = []

        for entry in entries {
            let nameBytes = Array(entry.name.utf8)
            let crc = declaredCRC ?? CRC32.checksum(entry.data)
            let uncompressed = declaredUncompressedSize ?? entry.data.count
            let compressed = declaredCompressedSize ?? entry.data.count
            offsets.append(local.count)
            local.append(le32: 0x0403_4B50)
            local.append(le16: 20)
            local.append(le16: 0x0800)
            local.append(le16: Int(method))
            local.append(le16: 0)
            local.append(le16: 0x0021)
            local.append(le32: crc)
            local.append(le32: compressed)
            local.append(le32: uncompressed)
            local.append(le16: nameBytes.count)
            local.append(le16: 0)
            local.append(contentsOf: nameBytes)
            local.append(entry.data)
        }

        for (index, entry) in entries.enumerated() {
            let nameBytes = Array(entry.name.utf8)
            let crc = declaredCRC ?? CRC32.checksum(entry.data)
            let uncompressed = declaredUncompressedSize ?? entry.data.count
            let compressed = declaredCompressedSize ?? entry.data.count
            central.append(le32: 0x0201_4B50)
            central.append(le16: 20)
            central.append(le16: 20)
            central.append(le16: 0x0800)
            central.append(le16: Int(method))
            central.append(le16: 0)
            central.append(le16: 0x0021)
            central.append(le32: crc)
            central.append(le32: compressed)
            central.append(le32: uncompressed)
            central.append(le16: nameBytes.count)
            central.append(le16: 0)
            central.append(le16: 0)
            central.append(le16: 0)
            central.append(le16: 0)
            central.append(le32: 0)
            central.append(le32: offsets[index])
            central.append(contentsOf: nameBytes)
        }

        let centralOffset = local.count
        local.append(central)
        local.append(le32: 0x0605_4B50)
        local.append(le16: 0)
        local.append(le16: 0)
        local.append(le16: entries.count)
        local.append(le16: entries.count)
        local.append(le32: central.count)
        local.append(le32: centralOffset)
        local.append(le16: 0)
        return local
    }

    private func buildFixtureZip() throws -> [UInt8] {
        [UInt8](try OpcArchive.build(entries: [
            ("[Content_Types].xml", Data(Fixture.contentTypesXML.utf8)),
            ("_rels/.rels", Data(Fixture.relsXML.utf8)),
            ("word/document.xml", Data(Fixture.documentXML.utf8)),
        ]))
    }

    // MARK: - Loading

    func testInitFromMissingFileThrowsNotADocx() throws {
        try withTemporaryDirectory { directory in
            let url = directory.appendingPathComponent("absent.docx")
            XCTAssertThrowsError(try OpcArchive(contentsOf: url)) { error in
                XCTAssertEqual(error as? DocxError, .notADocx("absent.docx"))
            }
        }
    }

    func testRejectsContainerWithoutEndOfCentralDirectory() {
        var bytes = [UInt8](repeating: 0, count: 128)
        bytes[0] = 0x50
        bytes[1] = 0x4B
        bytes[2] = 0x03
        bytes[3] = 0x04
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("找不到中央目录结尾"))
        }
    }

    func testRejectsZip64EntryCount() throws {
        var bytes = try buildFixtureZip()
        let eocd = bytes.count - 22
        setU16(&bytes, eocd + 10, 0xFFFF)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .unsupportedZip64)
        }
    }

    func testRejectsZip64DirectoryOffset() throws {
        var bytes = try buildFixtureZip()
        let eocd = bytes.count - 22
        setU32(&bytes, eocd + 16, -1)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .unsupportedZip64)
        }
    }

    func testRejectsCorruptCentralDirectoryEntry() throws {
        var bytes = try buildFixtureZip()
        let directoryOffset = u32(bytes, bytes.count - 22 + 16)
        setU32(&bytes, directoryOffset, 0x0102_0304)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("中央目录条目损坏"))
        }
    }

    func testRejectsCentralDirectoryEntryWithBadLocalOffset() throws {
        var bytes = try buildFixtureZip()
        let directoryOffset = u32(bytes, bytes.count - 22 + 16)
        setU32(&bytes, directoryOffset + 42, 0x7FFF_FFF0)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("中央目录条目损坏"))
        }
    }

    func testRejectsEntryNameOutOfBounds() throws {
        var bytes = try buildFixtureZip()
        let directoryOffset = u32(bytes, bytes.count - 22 + 16)
        setU16(&bytes, directoryOffset + 28, 0xFFFF)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("条目名越界"))
        }
    }

    func testRejectsCorruptLocalHeader() throws {
        var bytes = try buildFixtureZip()
        let directoryOffset = u32(bytes, bytes.count - 22 + 16)
        // 第二个条目的本地文件头：第一个条目在偏移 0，不能破坏（会被当成非 ZIP）。
        let firstEntrySize = 46
            + u16(bytes, directoryOffset + 28)
            + u16(bytes, directoryOffset + 30)
            + u16(bytes, directoryOffset + 32)
        let secondEntry = directoryOffset + firstEntrySize
        let secondLocalOffset = u32(bytes, secondEntry + 42)
        setU32(&bytes, secondLocalOffset, 0x0102_0304)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("本地文件头损坏：_rels/.rels"))
        }
    }

    func testRejectsEntryDataOutOfBounds() throws {
        var bytes = try buildFixtureZip()
        let directoryOffset = u32(bytes, bytes.count - 22 + 16)
        setU32(&bytes, directoryOffset + 20, 0x00FF_FFFF)
        XCTAssertThrowsError(try OpcArchive(data: Data(bytes))) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("条目数据越界：[Content_Types].xml"))
        }
    }

    func testFindsEndOfCentralDirectoryBehindComment() throws {
        var bytes = try buildFixtureZip()
        let eocd = bytes.count - 22
        let comment = Array("quill-docx-comment".utf8)
        setU16(&bytes, eocd + 20, comment.count)
        bytes.append(contentsOf: comment)

        let archive = try OpcArchive(data: Data(bytes))
        XCTAssertEqual(archive.entries.map(\.name), [
            "[Content_Types].xml", "_rels/.rels", "word/document.xml",
        ])
        XCTAssertEqual(try archive.data(for: "word/document.xml"), Data(Fixture.documentXML.utf8))
    }

    // MARK: - Reading

    func testReadsStoredEntries() throws {
        let payload = Data("stored payload".utf8)
        let zip = makeStoredZip(entries: [("word/document.xml", payload)])
        let archive = try OpcArchive(data: zip)

        XCTAssertEqual(archive.entries.count, 1)
        XCTAssertEqual(archive.entries[0].method, 0)
        XCTAssertEqual(archive.entries[0].uncompressedSize, payload.count)
        XCTAssertEqual(try archive.data(for: "word/document.xml"), payload)
    }

    func testRejectsCrcMismatch() throws {
        let payload = Data("stored payload".utf8)
        let zip = makeStoredZip(entries: [("word/document.xml", payload)], declaredCRC: 0xDEAD_BEEF)
        let archive = try OpcArchive(data: zip)
        XCTAssertThrowsError(try archive.data(for: "word/document.xml")) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("CRC 校验失败：word/document.xml"))
        }
    }

    func testRejectsDeflateFailureOnEmptyPayload() throws {
        let zip = makeStoredZip(
            entries: [("word/document.xml", Data())],
            method: 8,
            declaredUncompressedSize: 64,
            declaredCompressedSize: 0
        )
        let archive = try OpcArchive(data: zip)
        XCTAssertThrowsError(try archive.data(for: "word/document.xml")) { error in
            XCTAssertEqual(error as? DocxError, .corruptArchive("deflate 解压失败"))
        }
    }

    func testReadsEmptyDeflatedEntry() throws {
        let archive = try OpcArchive(data: OpcArchive.build(entries: [
            ("word/empty.bin", Data()),
        ]))
        XCTAssertEqual(try archive.data(for: "word/empty.bin"), Data())
    }

    func testDataForUnknownPartThrowsMissingPart() throws {
        let archive = try OpcArchive(data: OpcArchive.build(entries: [
            ("word/document.xml", Data("<w:document/>".utf8)),
        ]))
        XCTAssertNil(archive.entry(named: "word/nope.xml"))
        XCTAssertThrowsError(try archive.data(for: "word/nope.xml")) { error in
            XCTAssertEqual(error as? DocxError, .missingPart("word/nope.xml"))
        }
    }

    // MARK: - Writing

    func testReplacingUnknownPartThrowsMissingPart() throws {
        let archive = try OpcArchive(data: OpcArchive.build(entries: [
            ("word/document.xml", Data("<w:document/>".utf8)),
        ]))
        XCTAssertThrowsError(try archive.replacing(entry: "word/other.xml", with: Data())) { error in
            XCTAssertEqual(error as? DocxError, .missingPart("word/other.xml"))
        }
    }

    func testBuildRoundTripsUnicodeEntryNames() throws {
        let name = "word/媒体/图片 1.png"
        let payload = Data(repeating: 0x5A, count: 1024)
        let archive = try OpcArchive(data: OpcArchive.build(entries: [(name, payload)]))
        XCTAssertTrue(archive.contains(name))
        XCTAssertEqual(try archive.data(for: name), payload)
    }

    func testBuildRejectsZip64EntryCount() {
        let entries = (0..<0xFFFF).map { index in
            (name: "e\(index)", data: Data("x".utf8))
        }
        XCTAssertThrowsError(try OpcArchive.build(entries: entries)) { error in
            XCTAssertEqual(error as? DocxError, .unsupportedZip64)
        }
    }
}

private extension Data {
    mutating func append(le16 value: Int) {
        append(UInt8(truncatingIfNeeded: value))
        append(UInt8(truncatingIfNeeded: value >> 8))
    }

    mutating func append(le32 value: Int) {
        append(UInt8(truncatingIfNeeded: value))
        append(UInt8(truncatingIfNeeded: value >> 8))
        append(UInt8(truncatingIfNeeded: value >> 16))
        append(UInt8(truncatingIfNeeded: value >> 24))
    }

    mutating func append(le32 value: UInt32) {
        append(le32: Int(value))
    }
}
