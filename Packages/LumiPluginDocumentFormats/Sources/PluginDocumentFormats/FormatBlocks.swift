import Foundation
import KitOdt

/// 结构化文档（ODT / HTML / RTF）在工具层的统一「块」表示。
public struct DocumentBlock: Sendable, Equatable {
    public let index: Int
    public let text: String
    public let level: Int?
    public let tag: String?
}

enum FormatBlocks {

    // MARK: - ODT

    static func odt(_ url: URL) throws -> [DocumentBlock] {
        let document = try OdtDocument(contentsOf: url)
        return document.paragraphs.map {
            DocumentBlock(
                index: $0.index,
                text: $0.text,
                level: $0.headingLevel,
                tag: $0.isHeading ? "heading" : "paragraph"
            )
        }
    }

    static func replaceOdt(_ url: URL, index: Int, text: String) throws -> String {
        var document = try OdtDocument(contentsOf: url)
        try document.replaceParagraphText(at: index, with: text)
        try document.save(to: url)
        return "已改写第 \(index) 段（\(text.count) 字符），段落样式保持不变。"
    }

    // MARK: - HTML

    static func html(_ url: URL) throws -> [DocumentBlock] {
        let document = try HtmlDocument(contentsOf: url)
        return document.blocks.map {
            DocumentBlock(index: $0.index, text: $0.text, level: $0.headingLevel, tag: $0.tag)
        }
    }

    static func replaceHtml(_ url: URL, index: Int, text: String) throws -> String {
        var document = try HtmlDocument(contentsOf: url)
        let tag = document.blocks.first { $0.index == index }?.tag ?? "block"
        try document.replaceBlockText(at: index, with: text)
        try document.save(to: url)
        return "已改写第 \(index) 个文本块（<\(tag)>，\(text.count) 字符），元素属性保持不变。"
    }

    // MARK: - RTF

    static func rtf(_ url: URL) throws -> [DocumentBlock] {
        let document = try RtfDocument(contentsOf: url)
        return document.paragraphs.map {
            DocumentBlock(index: $0.index, text: $0.text, level: nil, tag: "paragraph")
        }
    }

    static func replaceRtf(_ url: URL, index: Int, text: String) throws -> String {
        var document = try RtfDocument(contentsOf: url)
        try document.replaceParagraphText(at: index, with: text)
        try document.save(to: url)
        return "已改写第 \(index) 段（\(text.count) 字符），段落格式控制字保持不变。"
    }
}
