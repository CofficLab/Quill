import Compression
import Foundation

/// OPC 包（DOCX 就是 ZIP）的最小读写实现。
///
/// 读取：解析中央目录，只解压被点名的部件。
/// 写入：未改动的条目按原始压缩字节原样搬运，只有被替换的条目重新压缩，
/// 这就是「最小触碰」——Word 写入的样式、媒体、关系图都不会被重新编码。
public struct OpcArchive {

    public struct Entry: Sendable {
        public let name: String
        public let method: UInt16
        public let crc: UInt32
        public let compressedSize: Int
        public let uncompressedSize: Int
        let localOffset: Int
        let rawPayload: Data
    }

    public let entries: [Entry]
    private let sourceData: Data

    // MARK: - Loading

    public init(contentsOf url: URL) throws {
        let data: Data
        do {
            data = try Data(contentsOf: url, options: .mappedIfSafe)
        } catch {
            throw DocxError.notADocx(url.lastPathComponent)
        }
        try self.init(data: data)
    }

    public init(data: Data) throws {
        let bytes = [UInt8](data)
        guard bytes.count >= 22, UInt32(le: bytes, at: 0) == 0x0403_4B50 else {
            throw DocxError.notADocx("不是 ZIP 容器")
        }
        guard let eocd = Self.endOfCentralDirectory(bytes) else {
            throw DocxError.corruptArchive("找不到中央目录结尾")
        }
        guard let count = UInt16(le: bytes, at: eocd + 10),
              let directoryOffset = UInt32(le: bytes, at: eocd + 16) else {
            throw DocxError.corruptArchive("中央目录字段不完整")
        }
        if count == 0xFFFF || directoryOffset == 0xFFFF_FFFF {
            throw DocxError.unsupportedZip64
        }

        var parsed: [Entry] = []
        var offset = Int(directoryOffset)
        for _ in 0..<Int(count) {
            guard UInt32(le: bytes, at: offset) == 0x0201_4B50,
                  let method = UInt16(le: bytes, at: offset + 10),
                  let crc = UInt32(le: bytes, at: offset + 16),
                  let compressedSize = UInt32(le: bytes, at: offset + 20),
                  let uncompressedSize = UInt32(le: bytes, at: offset + 24),
                  let nameLength = UInt16(le: bytes, at: offset + 28),
                  let extraLength = UInt16(le: bytes, at: offset + 30),
                  let commentLength = UInt16(le: bytes, at: offset + 32),
                  let localOffset = UInt32(le: bytes, at: offset + 42),
                  Int(localOffset) + 30 <= bytes.count else {
                throw DocxError.corruptArchive("中央目录条目损坏")
            }
            let nameStart = offset + 46
            guard nameStart + Int(nameLength) <= bytes.count else {
                throw DocxError.corruptArchive("条目名越界")
            }
            let name = String(decoding: bytes[nameStart..<(nameStart + Int(nameLength))], as: UTF8.self)

            let local = Int(localOffset)
            guard UInt32(le: bytes, at: local) == 0x0403_4B50,
                  let localNameLength = UInt16(le: bytes, at: local + 26),
                  let localExtraLength = UInt16(le: bytes, at: local + 28) else {
                throw DocxError.corruptArchive("本地文件头损坏：\(name)")
            }
            let dataStart = local + 30 + Int(localNameLength) + Int(localExtraLength)
            guard dataStart + Int(compressedSize) <= bytes.count else {
                throw DocxError.corruptArchive("条目数据越界：\(name)")
            }
            parsed.append(
                Entry(
                    name: name,
                    method: method,
                    crc: crc,
                    compressedSize: Int(compressedSize),
                    uncompressedSize: Int(uncompressedSize),
                    localOffset: local,
                    rawPayload: Data(bytes[dataStart..<(dataStart + Int(compressedSize))])
                )
            )
            offset = nameStart + Int(nameLength) + Int(extraLength) + Int(commentLength)
        }

        self.entries = parsed
        self.sourceData = data
    }

    // MARK: - Reading

    public func contains(_ name: String) -> Bool {
        entries.contains { $0.name == name }
    }

    public func entry(named name: String) -> Entry? {
        entries.first { $0.name == name }
    }

    public func data(for name: String) throws -> Data {
        guard let entry = entry(named: name) else {
            throw DocxError.missingPart(name)
        }
        let payload: Data
        switch entry.method {
        case 0:
            payload = entry.rawPayload
        case 8:
            payload = try Self.inflate(entry.rawPayload, expectedSize: entry.uncompressedSize)
        default:
            throw DocxError.unsupportedCompression(entry.method)
        }
        guard CRC32.checksum(payload) == entry.crc else {
            throw DocxError.corruptArchive("CRC 校验失败：\(name)")
        }
        return payload
    }

    // MARK: - Writing

    /// 生成新包：`name` 条目替换为 `data`，其余条目保留原始压缩字节。
    public func replacing(entry name: String, with data: Data) throws -> Data {
        guard contains(name) else {
            throw DocxError.missingPart(name)
        }
        return try Self.write(
            entries: entries.map { entry in
                entry.name == name ? (entry.name, data, true) : (entry.name, entry.rawPayload, false)
            },
            original: entries
        )
    }

    /// 从零构建一个 ZIP（测试夹具与新建文档用）。
    public static func build(entries: [(name: String, data: Data)]) throws -> Data {
        let items = entries.map { ($0.name, $0.data, true) }
        return try write(entries: items, original: [])
    }

    private static func write(
        entries: [(name: String, payload: Data, isUncompressedPayload: Bool)],
        original: [Entry]
    ) throws -> Data {
        guard entries.count < 0xFFFF else {
            throw DocxError.unsupportedZip64
        }

        struct Written {
            let name: String
            let method: UInt16
            let crc: UInt32
            let compressedSize: Int
            let uncompressedSize: Int
            let payload: Data
            let localOffset: Int
        }

        var local = Data()
        var written: [Written] = []

        for (index, item) in entries.enumerated() {
            let nameBytes = Array(item.name.utf8)
            let method: UInt16
            let crc: UInt32
            let compressed: Data
            let uncompressedSize: Int

            if item.isUncompressedPayload {
                uncompressedSize = item.payload.count
                crc = CRC32.checksum(item.payload)
                if let deflated = Self.deflate(item.payload) {
                    method = 8
                    compressed = deflated
                } else {
                    method = 0
                    compressed = item.payload
                }
            } else {
                let source = original[index]
                method = source.method
                crc = source.crc
                compressed = item.payload
                uncompressedSize = source.uncompressedSize
            }

            guard compressed.count <= 0xFFFF_FFFF, uncompressedSize <= 0xFFFF_FFFF else {
                throw DocxError.unsupportedZip64
            }

            let localOffset = local.count
            local.append(le32: 0x0403_4B50)
            local.append(le16: 20)
            local.append(le16: 0x0800) // UTF-8 文件名标志
            local.append(le16: Int(method))
            local.append(le16: 0)      // mod time
            local.append(le16: 0x0021) // mod date: 1980-01-01
            local.append(le32: crc)
            local.append(le32: compressed.count)
            local.append(le32: uncompressedSize)
            local.append(le16: nameBytes.count)
            local.append(le16: 0)
            local.append(contentsOf: nameBytes)
            local.append(compressed)

            written.append(
                Written(
                    name: item.name,
                    method: method,
                    crc: crc,
                    compressedSize: compressed.count,
                    uncompressedSize: uncompressedSize,
                    payload: compressed,
                    localOffset: localOffset
                )
            )
        }

        let centralOffset = local.count
        for item in written {
            let nameBytes = Array(item.name.utf8)
            local.append(le32: 0x0201_4B50)
            local.append(le16: 20)
            local.append(le16: 20)
            local.append(le16: 0x0800)
            local.append(le16: Int(item.method))
            local.append(le16: 0)
            local.append(le16: 0x0021)
            local.append(le32: item.crc)
            local.append(le32: item.compressedSize)
            local.append(le32: item.uncompressedSize)
            local.append(le16: nameBytes.count)
            local.append(le16: 0)
            local.append(le16: 0)
            local.append(le16: 0)
            local.append(le16: 0)
            local.append(le32: 0)
            local.append(le32: item.localOffset)
            local.append(contentsOf: nameBytes)
        }
        let centralSize = local.count - centralOffset

        local.append(le32: 0x0605_4B50)
        local.append(le16: 0)
        local.append(le16: 0)
        local.append(le16: written.count)
        local.append(le16: written.count)
        local.append(le32: centralSize)
        local.append(le32: centralOffset)
        local.append(le16: 0)
        return local
    }

    // MARK: - Compression

    private static func inflate(_ source: Data, expectedSize: Int) throws -> Data {
        guard expectedSize > 0 else { return Data() }
        var output = Data(count: expectedSize)
        let produced: Int = output.withUnsafeMutableBytes { destination in
            source.withUnsafeBytes { input in
                guard let dst = destination.bindMemory(to: UInt8.self).baseAddress,
                      let src = input.bindMemory(to: UInt8.self).baseAddress, source.count > 0 else {
                    return 0
                }
                return compression_decode_buffer(
                    dst, expectedSize, src, source.count, nil, COMPRESSION_ZLIB
                )
            }
        }
        guard produced == expectedSize else {
            throw DocxError.corruptArchive("deflate 解压失败")
        }
        return output
    }

    private static func deflate(_ source: Data) -> Data? {
        guard !source.isEmpty else { return Data() }
        let capacity = source.count + source.count / 2 + 64
        var output = Data(count: capacity)
        let produced: Int = output.withUnsafeMutableBytes { destination in
            source.withUnsafeBytes { input in
                guard let dst = destination.bindMemory(to: UInt8.self).baseAddress,
                      let src = input.bindMemory(to: UInt8.self).baseAddress else {
                    return 0
                }
                return compression_encode_buffer(
                    dst, capacity, src, source.count, nil, COMPRESSION_ZLIB
                )
            }
        }
        guard produced > 0 else { return nil }
        return Data(output.prefix(produced))
    }

    // MARK: - EOCD

    private static func endOfCentralDirectory(_ bytes: [UInt8]) -> Int? {
        let minimum = 22
        guard bytes.count >= minimum else { return nil }
        let lowest = max(0, bytes.count - minimum - 65_535)
        var offset = bytes.count - minimum
        while offset >= lowest {
            if UInt32(le: bytes, at: offset) == 0x0605_4B50 {
                return offset
            }
            offset -= 1
        }
        return nil
    }
}

// MARK: - Little-endian helpers

private extension UInt16 {
    init?(le bytes: [UInt8], at offset: Int) {
        guard offset >= 0, offset + 1 < bytes.count else { return nil }
        self = UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }
}

private extension UInt32 {
    init?(le bytes: [UInt8], at offset: Int) {
        guard offset >= 0, offset + 3 < bytes.count else { return nil }
        self = UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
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
