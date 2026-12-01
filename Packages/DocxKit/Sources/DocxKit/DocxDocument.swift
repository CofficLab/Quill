import Foundation

/// 文档中的一个段落（含表格单元格内的段落），`index` 从 1 开始。
public struct DocxParagraph: Identifiable, Equatable, Sendable {
    public let index: Int
    public let text: String
    public let styleID: String?
    public let styleName: String?
    public let headingLevel: Int?
    public let numberingLevel: Int?
    public let isInTable: Bool

    public var id: Int { index }

    public var isHeading: Bool { headingLevel != nil }
    public var isListItem: Bool { numberingLevel != nil }
}

/// 大纲条目：标题段落按出现顺序排列。
public struct DocxOutlineItem: Equatable, Sendable {
    public let level: Int
    public let paragraphIndex: Int
    public let text: String
}

/// DOCX 文档模型：读取段落结构、按段落做最小触碰编辑。
///
/// 编辑只改动 `word/document.xml` 中目标段落相关节点，
/// 其余部件（样式、编号、媒体、关系图、页眉页脚）原样保留。
public struct DocxDocument {

    public static let documentPart = "word/document.xml"

    public let sourceURL: URL
    public private(set) var paragraphs: [DocxParagraph]
    public private(set) var trackChangesEnabled: Bool

    private var archive: OpcArchive
    private var xml: XMLDocument
    private var styles: [String: StyleDefinition] = [:]

    // MARK: - Loading

    public init(contentsOf url: URL) throws {
        let archive = try OpcArchive(contentsOf: url)
        guard archive.contains("[Content_Types].xml") else {
            throw DocxError.notADocx(url.lastPathComponent)
        }
        guard archive.contains(Self.documentPart) else {
            throw DocxError.missingPart(Self.documentPart)
        }
        let documentData = try archive.data(for: Self.documentPart)
        let xml: XMLDocument
        do {
            xml = try XMLDocument(data: documentData, options: .nodePreserveAll)
        } catch {
            throw DocxError.corruptArchive("document.xml 无法解析")
        }

        self.sourceURL = url
        self.archive = archive
        self.xml = xml
        self.styles = Self.parseStyles(from: archive)
        self.trackChangesEnabled = Self.detectTrackChanges(in: archive)
        self.paragraphs = Self.parseParagraphs(in: xml, styles: styles)
    }

    // MARK: - Queries

    public var outline: [DocxOutlineItem] {
        paragraphs.compactMap { paragraph in
            paragraph.headingLevel.map {
                DocxOutlineItem(level: $0, paragraphIndex: paragraph.index, text: paragraph.text)
            }
        }
    }

    public var isEmpty: Bool {
        paragraphs.allSatisfy { $0.text.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    // MARK: - Editing

    /// 替换一个段落的全部文字，保留该段落原有的第一段 run 格式与段落属性。
    public mutating func replaceParagraphText(at index: Int, with text: String) throws {
        let elements = paragraphElements()
        guard index >= 1, index <= elements.count else {
            throw DocxError.paragraphOutOfRange(index: index, count: elements.count)
        }
        let paragraph = elements[index - 1]
        let runProperties = firstRunProperties(of: paragraph)

        for child in paragraph.children ?? [] {
            guard let element = child as? XMLElement,
                  let name = element.localName,
                  Self.contentChildren.contains(name) else { continue }
            element.detach()
        }
        if !text.isEmpty {
            paragraph.addChild(Self.makeRun(text: text, runProperties: runProperties))
        }
        refreshParagraphs()
    }

    /// 在指定段落之后插入新段落；`index` 为 0 表示插入到正文开头。
    public mutating func insertParagraph(afterParagraph index: Int, text: String, styleID: String?) throws {
        let elements = paragraphElements()
        if index < 0 || index > elements.count {
            throw DocxError.paragraphOutOfRange(index: index, count: elements.count)
        }

        if index == 0 {
            guard let body = bodyElement() else {
                throw DocxError.corruptArchive("找不到文档正文")
            }
            let paragraph = Self.makeParagraph(
                text: text,
                styleID: styleID,
                baseParagraph: elements.first
            )
            body.insertChild(paragraph, at: 0)
        } else {
            let target = elements[index - 1]
            guard let parent = target.parent as? XMLElement else {
                throw DocxError.corruptArchive("段落缺少父节点")
            }
            let paragraph = Self.makeParagraph(
                text: text,
                styleID: styleID,
                baseParagraph: target
            )
            parent.insertChild(paragraph, at: target.index + 1)
        }
        refreshParagraphs()
    }

    /// 删除指定段落。表格单元格的最后一个段落、带节属性的段落拒绝删除。
    public mutating func deleteParagraph(at index: Int) throws {
        let elements = paragraphElements()
        guard index >= 1, index <= elements.count else {
            throw DocxError.paragraphOutOfRange(index: index, count: elements.count)
        }
        guard elements.count > 1 else {
            throw DocxError.cannotDeleteLastParagraph
        }
        let target = elements[index - 1]
        if Self.child(target, named: "sectPr") != nil {
            throw DocxError.cannotDeleteSectionParagraph
        }
        if let parent = target.parent as? XMLElement, parent.localName == "tc" {
            let paragraphsInCell = (parent.children ?? []).compactMap { $0 as? XMLElement }
                .filter { $0.localName == "p" }
            if paragraphsInCell.count <= 1 {
                throw DocxError.cannotDeleteLastParagraph
            }
        }
        target.detach()
        refreshParagraphs()
    }

    // MARK: - Saving

    /// 生成替换了正文部件的新 OPC 包数据。
    public func serialized() throws -> Data {
        let documentData = xml.xmlData(options: .nodePreserveAll)
        guard !documentData.isEmpty else {
            throw DocxError.serializationFailed
        }
        return try archive.replacing(entry: Self.documentPart, with: documentData)
    }

    public func save(to url: URL) throws {
        let data = try serialized()
        try data.write(to: url, options: .atomic)
    }

    // MARK: - XML constants

    enum W {
        static let namespace = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
        static let xmlNamespace = "http://www.w3.org/XML/1998/namespace"
    }

    /// 替换段落文字时要清理的内容型子节点；pPr、书签、批注锚点等保持不动。
    private static let contentChildren: Set<String> = [
        "r", "hyperlink", "ins", "del", "sdt", "fldSimple", "smartTag", "customXml",
    ]

    private static let skippedSubtrees: Set<String> = [
        "pPr", "rPr", "del", "delText", "instrText", "sectPr",
        "tblPr", "tblGrid", "trPr", "tcPr", "numPr", "sectPrChange", "pPrChange", "rPrChange",
    ]

    // MARK: - Styles

    struct StyleDefinition: Sendable {
        let name: String?
        let basedOn: String?
        let outlineLevel: Int?
    }

    private static func parseStyles(from archive: OpcArchive) -> [String: StyleDefinition] {
        guard let data = try? archive.data(for: "word/styles.xml"),
              let document = try? XMLDocument(data: data, options: .nodePreserveAll),
              let nodes = try? document.nodes(forXPath: "//*[local-name()='style']") else {
            return [:]
        }
        var result: [String: StyleDefinition] = [:]
        for node in nodes {
            guard let element = node as? XMLElement,
                  let styleID = element.attribute(forLocalName: "styleId", uri: W.namespace)?.stringValue else {
                continue
            }
            let type = element.attribute(forLocalName: "type", uri: W.namespace)?.stringValue
            guard type == nil || type == "paragraph" else { continue }
            let name = child(element, named: "name")?
                .attribute(forLocalName: "val", uri: W.namespace)?.stringValue
            let basedOn = child(element, named: "basedOn")?
                .attribute(forLocalName: "val", uri: W.namespace)?.stringValue
            let outlineLevel = child(element, named: "pPr")
                .flatMap { child($0, named: "outlineLvl") }?
                .attribute(forLocalName: "val", uri: W.namespace)?.stringValue
                .flatMap(Int.init)
            result[styleID] = StyleDefinition(name: name, basedOn: basedOn, outlineLevel: outlineLevel)
        }
        return result
    }

    private static func detectTrackChanges(in archive: OpcArchive) -> Bool {
        guard let data = try? archive.data(for: "word/settings.xml"),
              let text = String(data: data, encoding: .utf8) else {
            return false
        }
        return text.contains("trackChanges")
    }

    // MARK: - Paragraph parsing

    private static func parseParagraphs(in xml: XMLDocument, styles: [String: StyleDefinition]) -> [DocxParagraph] {
        guard let nodes = try? xml.nodes(forXPath: "//*[local-name()='p']") else {
            return []
        }
        var result: [DocxParagraph] = []
        result.reserveCapacity(nodes.count)
        for node in nodes {
            guard let element = node as? XMLElement else { continue }
            let properties = child(element, named: "pPr")
            let styleID = properties
                .flatMap { child($0, named: "pStyle") }?
                .attribute(forLocalName: "val", uri: W.namespace)?.stringValue
            let numberingLevel: Int? = properties
                .flatMap { child($0, named: "numPr") }
                .flatMap { numberingLevel(from: $0) }
            let inlineOutline = properties
                .flatMap { child($0, named: "outlineLvl") }?
                .attribute(forLocalName: "val", uri: W.namespace)?.stringValue
                .flatMap(Int.init)

            result.append(
                DocxParagraph(
                    index: result.count + 1,
                    text: plainText(of: element),
                    styleID: styleID,
                    styleName: resolvedStyleName(styleID, styles: styles),
                    headingLevel: headingLevel(styleID: styleID, inlineOutline: inlineOutline, styles: styles),
                    numberingLevel: numberingLevel,
                    isInTable: isInsideTable(element)
                )
            )
        }
        return result
    }

    private static func numberingLevel(from numPr: XMLElement) -> Int? {
        let level = child(numPr, named: "ilvl")?
            .attribute(forLocalName: "val", uri: W.namespace)?.stringValue
            .flatMap(Int.init)
        let hasNumbering = child(numPr, named: "numId") != nil
        guard hasNumbering || level != nil else { return nil }
        return level ?? 0
    }

    private static func headingLevel(
        styleID: String?,
        inlineOutline: Int?,
        styles: [String: StyleDefinition]
    ) -> Int? {
        if let inlineOutline, (0...8).contains(inlineOutline) {
            return inlineOutline + 1
        }
        guard let styleID else { return nil }
        if let outline = resolveOutline(styleID, styles: styles, depth: 0) {
            return outline + 1
        }
        return parseHeadingNumber(styleID)
    }

    private static func resolveOutline(
        _ styleID: String,
        styles: [String: StyleDefinition],
        depth: Int
    ) -> Int? {
        guard depth < 10, let style = styles[styleID] else { return nil }
        if let level = style.outlineLevel { return level }
        if let name = style.name, let parsed = parseHeadingNumber(name) {
            return parsed - 1
        }
        if let basedOn = style.basedOn {
            return resolveOutline(basedOn, styles: styles, depth: depth + 1)
        }
        return nil
    }

    private static func resolvedStyleName(_ styleID: String?, styles: [String: StyleDefinition]) -> String? {
        guard let styleID else { return nil }
        var cursor: String? = styleID
        var depth = 0
        while let id = cursor, depth < 10 {
            depth += 1
            guard let style = styles[id] else { return nil }
            if let name = style.name { return name }
            cursor = style.basedOn
        }
        return nil
    }

    /// 识别 "Heading 1" / "heading1" / "标题 1" 这类标题样式名。
    private static func parseHeadingNumber(_ value: String) -> Int? {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        let lower = trimmed.lowercased()
        if lower.hasPrefix("heading") {
            let digits = lower.dropFirst("heading".count).trimmingCharacters(in: .whitespaces)
            if let number = Int(digits), (1...9).contains(number) { return number }
        }
        for prefix in ["标题", "標題"] where trimmed.hasPrefix(prefix) {
            let digits = trimmed.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
            if let number = Int(digits), (1...9).contains(number) { return number }
        }
        return nil
    }

    private static func plainText(of element: XMLElement) -> String {
        var output = ""
        collectText(element, into: &output)
        return output
    }

    private static func collectText(_ node: XMLNode, into output: inout String) {
        guard let element = node as? XMLElement else { return }
        let name = element.localName ?? element.name ?? ""
        if skippedSubtrees.contains(name) { return }
        switch name {
        case "t":
            output += element.stringValue ?? ""
        case "tab":
            output += "\t"
        case "br", "cr":
            output += "\n"
        case "noBreakHyphen":
            output += "-"
        case "softHyphen":
            break
        default:
            for child in element.children ?? [] {
                collectText(child, into: &output)
            }
        }
    }

    private static func isInsideTable(_ element: XMLElement) -> Bool {
        var cursor = element.parent
        while let node = cursor {
            if let parent = node as? XMLElement, parent.localName == "tbl" {
                return true
            }
            cursor = node.parent
        }
        return false
    }

    // MARK: - Mutation helpers

    private mutating func refreshParagraphs() {
        paragraphs = Self.parseParagraphs(in: xml, styles: styles)
    }

    private func paragraphElements() -> [XMLElement] {
        guard let nodes = try? xml.nodes(forXPath: "//*[local-name()='p']") else { return [] }
        return nodes.compactMap { $0 as? XMLElement }
    }

    private func bodyElement() -> XMLElement? {
        guard let root = xml.rootElement() else { return nil }
        return Self.child(root, named: "body")
    }

    private func firstRunProperties(of paragraph: XMLElement) -> XMLElement? {
        for child in paragraph.children ?? [] {
            guard let element = child as? XMLElement, element.localName == "r" else { continue }
            if let properties = Self.child(element, named: "rPr") {
                return properties
            }
            return nil
        }
        return nil
    }

    private static func makeRun(text: String, runProperties: XMLElement?) -> XMLElement {
        let run = newElement("r")
        if let runProperties, let copy = runProperties.copy() as? XMLElement {
            run.addChild(copy)
        }
        let lines = text.components(separatedBy: "\n")
        for (offset, line) in lines.enumerated() {
            if offset > 0 {
                run.addChild(newElement("br"))
            }
            let textElement = newElement("t")
            textElement.stringValue = line
            if line != line.trimmingCharacters(in: .whitespaces) {
                textElement.addAttribute(
                    newAttribute("space", "preserve", namespace: W.xmlNamespace)
                )
            }
            run.addChild(textElement)
        }
        return run
    }

    private static func makeParagraph(
        text: String,
        styleID: String?,
        baseParagraph: XMLElement?
    ) -> XMLElement {
        let paragraph = newElement("p")

        var properties: XMLElement?
        if let baseParagraph,
           let source = child(baseParagraph, named: "pPr"),
           let copy = source.copy() as? XMLElement {
            properties = copy
        } else if styleID != nil {
            properties = newElement("pPr")
        }

        if let styleID, let properties {
            if let existing = child(properties, named: "pStyle") {
                existing.detach()
            }
            let style = newElement("pStyle")
            style.addAttribute(newAttribute("val", styleID))
            properties.insertChild(style, at: 0)
        }

        if let properties {
            paragraph.addChild(properties)
        }
        if !text.isEmpty {
            paragraph.addChild(makeRun(text: text, runProperties: nil))
        }
        return paragraph
    }

    private static func newElement(_ name: String) -> XMLElement {
        // Foundation 把 +elementWithName:URI: 导入为返回 Any，这里统一收敛。
        XMLNode.element(withName: name, uri: W.namespace) as! XMLElement
    }

    private static func newAttribute(
        _ name: String,
        _ value: String,
        namespace: String = W.namespace
    ) -> XMLNode {
        XMLNode.attribute(withName: name, uri: namespace, stringValue: value) as! XMLNode
    }

    private static func child(_ element: XMLElement, named name: String) -> XMLElement? {
        for node in element.children ?? [] {
            guard let candidate = node as? XMLElement, candidate.localName == name else { continue }
            return candidate
        }
        return nil
    }
}
