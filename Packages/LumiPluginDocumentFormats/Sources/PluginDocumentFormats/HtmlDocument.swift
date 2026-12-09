import Foundation

public struct HtmlBlock: Equatable, Sendable {
    public let index: Int
    public let tag: String
    public let text: String
    public let headingLevel: Int?
}

public enum HtmlError: Error, LocalizedError, Equatable {
    case unreadable(String)
    case malformedHTML(String)
    case blockOutOfRange(Int)
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "无法读取 HTML 文件：\(reason)"
        case .malformedHTML(let reason):
            return "HTML 结构无法解析：\(reason)"
        case .blockOutOfRange(let index):
            return "文本块编号 \(index) 超出范围。"
        case .saveFailed(let reason):
            return "写入失败：\(reason)"
        }
    }
}

/// HTML 的文本块级编辑：按 `p` / `h1`–`h6` / `li` / `td` 等块元素编号，
/// 改写时只替换该块的文字，元素属性（class、id、样式）原样保留，块内行内标签被新文字取代。
///
/// 解析使用系统的 libxml HTML 解析器，写回为 XML 语法（等价 XHTML），
/// 浏览器与邮件客户端都能直接打开。
public struct HtmlDocument {
    public private(set) var blocks: [HtmlBlock]

    private let xml: XMLDocument
    private let elements: [XMLElement]

    private static let blockTags: Set<String> = [
        "p", "h1", "h2", "h3", "h4", "h5", "h6",
        "li", "blockquote", "td", "th", "dt", "dd", "pre", "figcaption",
    ]
    private static let skipTags: Set<String> = [
        "script", "style", "head", "title", "noscript", "template", "svg",
    ]

    public init(contentsOf url: URL) throws {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw HtmlError.unreadable(error.localizedDescription)
        }
        try self.init(data: data)
    }

    public init(data: Data) throws {
        let document: XMLDocument
        do {
            document = try XMLDocument(data: data, options: [.documentTidyHTML])
        } catch {
            throw HtmlError.malformedHTML(error.localizedDescription)
        }
        self.xml = document
        let root = document.rootElement() ?? Self.fallbackRoot()
        let start = Self.firstElement(named: "body", in: root) ?? root
        var elements: [XMLElement] = []
        Self.collectBlocks(in: start, into: &elements)
        self.elements = elements
        self.blocks = elements.enumerated().map { offset, element in
            let tag = element.localName?.lowercased() ?? ""
            let level = tag.count == 2 && tag.hasPrefix("h") ? Int(tag.suffix(1)) : nil
            return HtmlBlock(
                index: offset + 1,
                tag: tag,
                text: Self.normalizedText(of: element, tag: tag),
                headingLevel: level
            )
        }
    }

    public mutating func replaceBlockText(at index: Int, with text: String) throws {
        guard index >= 1, index <= elements.count else {
            throw HtmlError.blockOutOfRange(index)
        }
        elements[index - 1].stringValue = text
        blocks = elements.enumerated().map { offset, element in
            let tag = element.localName?.lowercased() ?? ""
            let level = tag.count == 2 && tag.hasPrefix("h") ? Int(tag.suffix(1)) : nil
            return HtmlBlock(
                index: offset + 1,
                tag: tag,
                text: Self.normalizedText(of: element, tag: tag),
                headingLevel: level
            )
        }
    }

    public func serialized() -> Data {
        xml.xmlData(options: [.nodePreserveWhitespace])
    }

    public func save(to url: URL) throws {
        do {
            try serialized().write(to: url, options: .atomic)
        } catch {
            throw HtmlError.saveFailed(error.localizedDescription)
        }
    }

    // MARK: - Parsing helpers

    private static func fallbackRoot() -> XMLElement {
        XMLElement(name: "html")
    }

    private static func firstElement(named name: String, in node: XMLNode) -> XMLElement? {
        if let element = node as? XMLElement, element.localName?.lowercased() == name {
            return element
        }
        for child in node.children ?? [] {
            if let found = firstElement(named: name, in: child) {
                return found
            }
        }
        return nil
    }

    private static func collectBlocks(in element: XMLElement, into output: inout [XMLElement]) {
        for child in element.children ?? [] {
            guard let child = child as? XMLElement else { continue }
            let tag = child.localName?.lowercased() ?? ""
            if skipTags.contains(tag) { continue }
            if blockTags.contains(tag) {
                output.append(child)
            } else {
                collectBlocks(in: child, into: &output)
            }
        }
    }

    private static func normalizedText(of element: XMLElement, tag: String) -> String {
        let raw = element.stringValue ?? ""
        if tag == "pre" {
            return raw.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return raw
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
