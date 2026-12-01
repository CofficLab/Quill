import Foundation
import OdtKit
import PDFKit

/// Quill 支持的「轻量格式」类型。Word 与 Markdown 走各自的专用插件。
public enum FormatKind: String, CaseIterable, Sendable {
    case plainText
    case odt
    case html
    case rtf
    case pdf

    public var displayName: String {
        switch self {
        case .plainText: return "Text"
        case .odt: return "ODT"
        case .html: return "HTML"
        case .rtf: return "RTF"
        case .pdf: return "PDF"
        }
    }

    public var supportedExtensions: Set<String> {
        switch self {
        case .plainText: return ["txt", "tex", "srt", "vtt"]
        case .odt: return ["odt", "fodt"]
        case .html: return ["html", "htm"]
        case .rtf: return ["rtf"]
        case .pdf: return ["pdf"]
        }
    }

    public var entryIcon: String {
        switch self {
        case .plainText: return "text.alignleft"
        case .odt: return "doc.richtext"
        case .html: return "chevron.left.forwardslash.chevron.right"
        case .rtf: return "doc.append"
        case .pdf: return "doc.viewfinder"
        }
    }

    public var emptyHint: String {
        switch self {
        case .plainText: return "支持 .txt / .tex / .srt / .vtt"
        case .odt: return "支持 .odt / .fodt"
        case .html: return "支持 .html / .htm"
        case .rtf: return "支持 .rtf"
        case .pdf: return "支持 .pdf（只读）"
        }
    }

    public var blockNoun: String {
        switch self {
        case .html: return "文本块"
        case .pdf: return "页"
        default: return "段落"
        }
    }
}

/// 侧栏与工作区展示用的文本提取；工具层不依赖这里，读取的是磁盘最新内容。
enum FormatDisplayLoader {
    static let maxDisplayBytes = 2 * 1024 * 1024

    static func text(for kind: FormatKind, at url: URL) throws -> String {
        switch kind {
        case .plainText:
            return try readText(at: url)
        case .odt:
            let document = try OdtDocument(contentsOf: url)
            return document.paragraphs
                .map { paragraph in
                    guard let level = paragraph.headingLevel else { return paragraph.text }
                    return String(repeating: "#", count: max(level, 1)) + " " + paragraph.text
                }
                .joined(separator: "\n\n")
        case .html:
            let document = try HtmlDocument(contentsOf: url)
            return document.blocks.map(\.text).joined(separator: "\n\n")
        case .rtf:
            let document = try RtfDocument(contentsOf: url)
            return document.paragraphs.map(\.text).joined(separator: "\n\n")
        case .pdf:
            let document = try PDFDocument(url: url).unwrap()
            return "共 \(document.pageCount) 页。PDF 是只读格式：可以阅读、总结、提取文字，但不能直接改写原文。"
        }
    }

    static func readText(at url: URL) throws -> String {
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
        if let size, size > maxDisplayBytes {
            throw FormatLoadError.tooLarge(limit: maxDisplayBytes)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw FormatLoadError.unreadable(error.localizedDescription)
        }
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        // 兼容 GB18030 等非 UTF-8 文本。
        if let text = String(data: data, encoding: .utf16) {
            return text
        }
        throw FormatLoadError.unreadable("文本编码无法识别（既不是 UTF-8，也不是 UTF-16）")
    }
}

enum FormatLoadError: Error, LocalizedError {
    case unreadable(String)
    case tooLarge(limit: Int)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "无法读取文件：\(reason)"
        case .tooLarge(let limit):
            return "文件超过 \(limit / 1024 / 1024) MB，Quill 暂不支持在界面中预览。"
        }
    }
}

extension Optional {
    func unwrap() throws -> Wrapped {
        guard let self else { throw FormatLoadError.unreadable("文件内容无法解析") }
        return self
    }
}
