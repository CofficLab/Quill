import Foundation

/// 把 Word 97-2003 的 `.doc` 转换为 `.docx` 副本。
///
/// 老二进制格式不自研解析，也不原地写回；转换出的副本才进入编辑链路。
/// 系统自带 `/usr/bin/textutil` 即可完成该转换。
enum DocxLegacyConverter {

    enum ConversionError: LocalizedError {
        case failed(status: Int32, detail: String)

        var errorDescription: String? {
            switch self {
            case .failed(_, let detail):
                return "老格式 .doc 转换失败：\(detail)"
            }
        }
    }

    static func convertedURL(for source: URL, in directory: URL) -> URL {
        let base = source.deletingPathExtension().lastPathComponent
        return directory.appendingPathComponent("\(base)-\(stableHash(of: source.path)).docx")
    }

    static func convert(_ source: URL, into directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = convertedURL(for: source, in: directory)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
        process.arguments = ["-convert", "docx", "-output", target.path, source.path]

        let stderr = Pipe()
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()

        let detail = String(
            data: stderr.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8
        ) ?? ""

        guard process.terminationStatus == 0,
              FileManager.default.fileExists(atPath: target.path) else {
            throw ConversionError.failed(status: process.terminationStatus, detail: detail)
        }
        return target
    }

    /// FNV-1a：为源路径生成稳定的短哈希，重复打开时命中同一份副本。
    private static func stableHash(of text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return String(hash, radix: 16, uppercase: false).suffix(8).description
    }
}
