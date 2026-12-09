import KitDocx
import Foundation

/// ODT 正文中的一个段落（`text:p` 或 `text:h`）。
///
/// `index` 从 1 开始，与 Word 引擎的段落编号保持一致，方便模型跨格式复用经验。
public struct OdtParagraph: Identifiable, Equatable, Sendable {
    public let index: Int
    public let text: String
    public let styleName: String?
    public let headingLevel: Int?

    public var id: Int { index }
    public var isHeading: Bool { headingLevel != nil }

    public init(index: Int, text: String, styleName: String?, headingLevel: Int?) {
        self.index = index
        self.text = text
        self.styleName = styleName
        self.headingLevel = headingLevel
    }
}

/// OpenDocument 文本引擎：`.odt`（OPC/ZIP）与 `.fodt`（扁平 XML）。
///
/// 与 KitDocx 同一思路：只重新序列化正文（`content.xml` 或整个扁平文件），
/// 样式、图片、页眉页脚等其它部件按原压缩字节拷贝；改写是段落级的，
/// 段落属性（样式名、大纲级别）保留，段落内的行内格式会被新文字替换。
public struct OdtDocument {
    public let sourceURL: URL?
    public let isFlat: Bool
    public private(set) var paragraphs: [OdtParagraph]

    private let xml: XMLDocument
    private let textRoot: XMLElement
    private let paragraphElements: [XMLElement]
    private let archive: OpcArchive?

    static let contentEntryName = "content.xml"
    private static let textNamespace = "urn:oasis:names:tc:opendocument:xmlns:text:1.0"

    public init(contentsOf url: URL) throws {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw OdtError.unreadable(error.localizedDescription)
        }
        try self.init(data: data, sourceURL: url)
    }

    public init(data: Data, sourceURL: URL? = nil) throws {
        let loaded = try Self.load(data)
        self.sourceURL = sourceURL
        self.isFlat = loaded.isFlat
        self.xml = loaded.xml
        self.textRoot = loaded.textRoot
        self.archive = loaded.archive
        let read = Self.readParagraphs(in: loaded.textRoot)
        self.paragraphs = read.paragraphs
        self.paragraphElements = read.elements
    }

    // MARK: - Editing

    /// 用新文字替换指定段落的全部内容；段落属性与样式保持不变。
    public mutating func replaceParagraphText(at index: Int, with text: String) throws {
        guard index >= 1, index <= paragraphElements.count else {
            throw OdtError.paragraphOutOfRange(index)
        }
        // 设置 stringValue 会把段落的子节点替换为单个文本节点，
        // 即保留段落本身（样式名仍在属性里）而丢弃行内格式。
        paragraphElements[index - 1].stringValue = text
        paragraphs = Self.readParagraphs(in: textRoot).paragraphs
    }

    public func serialized() -> Data {
        xml.xmlData(options: [.nodePreserveWhitespace])
    }

    public func save(to url: URL) throws {
        let serialized = serialized()
        do {
            if let archive {
                let data = try archive.replacing(entry: Self.contentEntryName, with: serialized)
                try data.write(to: url, options: .atomic)
            } else {
                try serialized.write(to: url, options: .atomic)
            }
        } catch {
            throw OdtError.saveFailed(error.localizedDescription)
        }
    }

    // MARK: - Loading

    private struct Loaded {
        let isFlat: Bool
        let xml: XMLDocument
        let textRoot: XMLElement
        let archive: OpcArchive?
    }

    private static func load(_ data: Data) throws -> Loaded {
        if data.starts(with: [0x50, 0x4B]) {
            let archive: OpcArchive
            do {
                archive = try OpcArchive(data: data)
            } catch {
                throw OdtError.unreadable(error.localizedDescription)
            }
            guard let content = try? archive.data(for: contentEntryName) else {
                throw OdtError.missingContent
            }
            let parsed = try parse(content)
            return Loaded(isFlat: false, xml: parsed.xml, textRoot: parsed.textRoot, archive: archive)
        }
        let parsed = try parse(data)
        return Loaded(isFlat: true, xml: parsed.xml, textRoot: parsed.textRoot, archive: nil)
    }

    private static func parse(_ data: Data) throws -> (xml: XMLDocument, textRoot: XMLElement) {
        let document: XMLDocument
        do {
            document = try XMLDocument(data: data, options: [.nodePreserveWhitespace])
        } catch {
            throw OdtError.malformedXML(error.localizedDescription)
        }
        guard let root = document.rootElement() else {
            throw OdtError.noTextBody
        }
        guard
            let body = firstDescendant(named: "body", in: root),
            let text = body.children?
                .compactMap({ $0 as? XMLElement })
                .first(where: { $0.localName == "text" })
        else {
            throw OdtError.noTextBody
        }
        return (document, text)
    }

    private static func firstDescendant(named name: String, in node: XMLNode) -> XMLElement? {
        if let element = node as? XMLElement, element.localName == name {
            return element
        }
        for child in node.children ?? [] {
            if let found = firstDescendant(named: name, in: child) {
                return found
            }
        }
        return nil
    }

    // MARK: - Paragraphs

    private static func readParagraphs(
        in textRoot: XMLElement
    ) -> (paragraphs: [OdtParagraph], elements: [XMLElement]) {
        var elements: [XMLElement] = []
        collectParagraphs(in: textRoot, into: &elements)
        let paragraphs = elements.enumerated().map { offset, element -> OdtParagraph in
            let level = element.localName == "h"
                ? attribute(element, "outline-level").flatMap(Int.init)
                : nil
            return OdtParagraph(
                index: offset + 1,
                text: plainText(of: element),
                styleName: attribute(element, "style-name"),
                headingLevel: level
            )
        }
        return (paragraphs, elements)
    }

    private static func collectParagraphs(in node: XMLElement, into output: inout [XMLElement]) {
        for child in node.children ?? [] {
            guard let element = child as? XMLElement else { continue }
            let name = element.localName
            let inTextNamespace = element.uri == textNamespace || element.prefix == "text"
            if inTextNamespace, name == "p" || name == "h" {
                output.append(element)
            } else {
                collectParagraphs(in: element, into: &output)
            }
        }
    }

    private static func attribute(_ element: XMLElement, _ localName: String) -> String? {
        element.attributes?.first { $0.localName == localName }?.stringValue
    }

    private static func plainText(of element: XMLElement) -> String {
        var output = ""
        collectText(element, into: &output)
        return output
    }

    private static func collectText(_ node: XMLNode, into output: inout String) {
        switch node.kind {
        case .text:
            output += node.stringValue ?? ""
        case .element:
            guard let element = node as? XMLElement else { return }
            if element.uri == textNamespace || element.prefix == "text" {
                switch element.localName {
                case "s":
                    let count = attribute(element, "c").flatMap(Int.init) ?? 1
                    output += String(repeating: " ", count: max(count, 1))
                    return
                case "tab":
                    output += "\t"
                    return
                case "line-break":
                    output += "\n"
                    return
                default:
                    break
                }
            }
            for child in element.children ?? [] {
                collectText(child, into: &output)
            }
        default:
            break
        }
    }
}
