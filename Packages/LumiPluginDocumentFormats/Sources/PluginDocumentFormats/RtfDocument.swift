import Foundation

public struct RtfParagraph: Identifiable, Equatable, Sendable {
    public let index: Int
    public let text: String
    public var id: Int { index }
}

public enum RtfError: Error, LocalizedError, Equatable {
    case unreadable(String)
    case invalidDocument
    case paragraphOutOfRange(Int)
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "无法读取 RTF 文件：\(reason)"
        case .invalidDocument:
            return "文件不是有效的 RTF 文档（应以 {\\rtf 开头）。"
        case .paragraphOutOfRange(let index):
            return "段落编号 \(index) 超出范围。"
        case .saveFailed(let reason):
            return "写入失败：\(reason)"
        }
    }
}

/// RTF 段落引擎：按 `\par` 切分段落，改写时只替换段落文字，
/// 段落前的格式控制字（对齐、缩进、样式）原样保留，段落内的行内格式会被新文字取代。
///
/// 这是「最小触碰」实现：不重建文档结构，只在原文的对应区间内换字。
/// 中文等非 ASCII 文本按 RTF 的 `\uN?` 形式写入。
public struct RtfDocument {
    public private(set) var paragraphs: [RtfParagraph]

    private var source: String
    private var spans: [Range<Int>]

    public init(contentsOf url: URL) throws {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw RtfError.unreadable(error.localizedDescription)
        }
        let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        try self.init(text: text)
    }

    public init(text: String) throws {
        guard text.hasPrefix("{\\rtf") else { throw RtfError.invalidDocument }
        var scanner = RtfScanner(source: text)
        let scanned = scanner.scan()
        self.source = text
        self.spans = scanned.map(\.range)
        self.paragraphs = scanned.enumerated().map {
            RtfParagraph(index: $0.offset + 1, text: $0.element.text)
        }
    }

    public mutating func replaceParagraphText(at index: Int, with text: String) throws {
        guard index >= 1, index <= spans.count else {
            throw RtfError.paragraphOutOfRange(index)
        }
        let range = spans[index - 1]
        let scalars = Array(source.unicodeScalars)
        var rebuilt = String.UnicodeScalarView()
        rebuilt.append(contentsOf: scalars[0..<range.lowerBound])
        rebuilt.append(contentsOf: Self.escape(text).unicodeScalars)
        rebuilt.append(contentsOf: scalars[range.upperBound...])
        self = try RtfDocument(text: String(rebuilt))
    }

    public func serialized() -> String { source }

    public func save(to url: URL) throws {
        do {
            try Data(source.utf8).write(to: url, options: .atomic)
        } catch {
            throw RtfError.saveFailed(error.localizedDescription)
        }
    }

    /// 把任意文本转成 RTF 正文片段（不含 `\par`）。
    static func escape(_ text: String) -> String {
        var output = ""
        for unit in text.utf16 {
            switch unit {
            case 0x5C: output += "\\\\"
            case 0x7B: output += "\\{"
            case 0x7D: output += "\\}"
            case 0x0A: output += "\\line "
            case 0x0D: break
            case 0x09: output += "\\tab "
            default:
                if unit < 0x20 { break }
                if unit < 0x7F {
                    output.unicodeScalars.append(UnicodeScalar(unit)!)
                } else {
                    output += "\\u\(Int16(bitPattern: unit))?"
                }
            }
        }
        return output
    }
}

// MARK: - Scanner

private struct RtfScanner {
    private let scalars: [UnicodeScalar]
    private let count: Int

    private var i = 0
    private var depth = 0
    private var skipDepth = -1
    private var groupJustOpened = false
    private var unicodeSkip = 1
    private var pendingSkip = 0

    private var current = ""
    private var firstOffset: Int?
    private var lastEnd = 0
    private var paragraphStart = 0
    private var results: [(text: String, range: Range<Int>)] = []

    private static let skipDestinations: Set<String> = [
        "fonttbl", "colortbl", "stylesheet", "info", "pict", "object", "objdata",
        "header", "headerl", "headerr", "headerf", "footer", "footerl", "footerr", "footerf",
        "footnote", "annotation", "atnid", "atnauthor", "listtable", "listoverridetable",
        "listtext", "rsidtbl", "generator", "xmlnstbl", "themedata", "colorschememapping",
        "latentstyles", "datastore", "filetbl", "revtbl", "fldinst", "fldtype",
        "shpinst", "nonshppict", "template", "mhtmltag", "bkmkstart", "bkmkend",
        "pgptbl", "pnseclvl", "mmathpr", "datastore",
    ]

    init(source: String) {
        self.scalars = Array(source.unicodeScalars)
        self.count = scalars.count
    }

    mutating func scan() -> [(text: String, range: Range<Int>)] {
        while i < count {
            if pendingSkip > 0 {
                consumeSkippedFallback()
                continue
            }
            if skipDepth >= 0 {
                consumeSkippedGroup()
                continue
            }
            let scalar = scalars[i]
            switch scalar {
            case "{":
                depth += 1
                i += 1
                groupJustOpened = true
            case "}":
                depth = max(0, depth - 1)
                i += 1
                groupJustOpened = false
            case "\\":
                consumeControl()
            case "\r", "\n":
                i += 1
            default:
                append(String(scalar), tokenStart: i, tokenEnd: i + 1)
                i += 1
            }
        }
        if firstOffset != nil || results.isEmpty {
            finalizeParagraph(at: count)
        }
        return results
    }

    // MARK: Group skipping

    private mutating func consumeSkippedGroup() {
        let scalar = scalars[i]
        if scalar == "{" {
            depth += 1
            i += 1
            return
        }
        if scalar == "}" {
            depth -= 1
            i += 1
            if depth < skipDepth { skipDepth = -1 }
            return
        }
        if scalar == "\\" {
            i += 1
            if i < count, isLetter(scalars[i]) {
                _ = readControlWord()
            } else {
                i += 1
            }
            return
        }
        i += 1
    }

    private mutating func consumeSkippedFallback() {
        let scalar = scalars[i]
        if scalar == "\\" {
            i += 1
            if i < count, scalars[i] == "'" {
                i += 1
                var digits = 0
                while i < count, digits < 2, hexValue(scalars[i]) != nil {
                    i += 1
                    digits += 1
                }
            } else if i < count, isLetter(scalars[i]) {
                _ = readControlWord()
            } else if i < count {
                i += 1
            }
        } else {
            i += 1
        }
        if firstOffset != nil {
            lastEnd = max(lastEnd, i)
        }
        pendingSkip -= 1
    }

    // MARK: Control words

    private mutating func consumeControl() {
        let tokenStart = i
        i += 1
        guard i < count else {
            groupJustOpened = false
            return
        }
        let scalar = scalars[i]

        if scalar == "*" {
            i += 1
            if groupJustOpened { skipDepth = depth }
            groupJustOpened = false
            return
        }

        if scalar == "'" {
            i += 1
            var value = 0
            var digits = 0
            while i < count, digits < 2, let digit = hexValue(scalars[i]) {
                value = value * 16 + digit
                i += 1
                digits += 1
            }
            if digits > 0, let decoded = String(bytes: [UInt8(value)], encoding: .windowsCP1252) {
                append(decoded, tokenStart: tokenStart, tokenEnd: i)
            }
            groupJustOpened = false
            return
        }

        if !isLetter(scalar) {
            i += 1
            switch scalar {
            case "\\", "{", "}":
                append(String(scalar), tokenStart: tokenStart, tokenEnd: i)
            case "~":
                append(" ", tokenStart: tokenStart, tokenEnd: i)
            case "_":
                append("-", tokenStart: tokenStart, tokenEnd: i)
            default:
                break
            }
            groupJustOpened = false
            return
        }

        let wasGroupStart = groupJustOpened
        let word = readControlWord()
        if wasGroupStart, Self.skipDestinations.contains(word.name) {
            skipDepth = depth
            groupJustOpened = false
            return
        }
        groupJustOpened = false

        switch word.name {
        case "par":
            finalizeParagraph(at: i)
        case "line":
            append("\n", tokenStart: tokenStart, tokenEnd: i)
        case "tab":
            append("\t", tokenStart: tokenStart, tokenEnd: i)
        case "u":
            if let value = word.parameter {
                let unsigned = value < 0 ? value + 65536 : value
                if unsigned >= 0, unsigned <= 0x10FFFF,
                   let decoded = UnicodeScalar(UInt32(unsigned)) {
                    append(String(decoded), tokenStart: tokenStart, tokenEnd: i)
                }
                pendingSkip = unicodeSkip
            }
        case "uc":
            if let value = word.parameter, value >= 0 {
                unicodeSkip = value
            }
        default:
            break
        }
    }

    private mutating func readControlWord() -> (name: String, parameter: Int?) {
        var name = ""
        while i < count, isLetter(scalars[i]) {
            name.unicodeScalars.append(scalars[i])
            i += 1
        }
        var parameter: Int?
        if i < count, scalars[i] == "-" || scalars[i].value >= 0x30 && scalars[i].value <= 0x39 {
            var negative = false
            if scalars[i] == "-" {
                negative = true
                i += 1
            }
            var value = 0
            var digits = 0
            while i < count, scalars[i].value >= 0x30, scalars[i].value <= 0x39 {
                value = value * 10 + Int(scalars[i].value - 0x30)
                i += 1
                digits += 1
            }
            if digits > 0 { parameter = negative ? -value : value }
        }
        if i < count, scalars[i] == " " { i += 1 }
        return (name, parameter)
    }

    // MARK: Text accumulation

    private mutating func append(_ text: String, tokenStart: Int, tokenEnd: Int) {
        current += text
        if firstOffset == nil { firstOffset = tokenStart }
        lastEnd = max(lastEnd, tokenEnd)
    }

    private mutating func finalizeParagraph(at offset: Int) {
        let start = firstOffset ?? paragraphStart
        let end = firstOffset == nil ? paragraphStart : lastEnd
        results.append((current, start..<max(start, end)))
        current = ""
        firstOffset = nil
        lastEnd = offset
        paragraphStart = offset
    }

    // MARK: Character helpers

    private func isLetter(_ scalar: UnicodeScalar) -> Bool {
        (scalar.value >= 0x41 && scalar.value <= 0x5A) || (scalar.value >= 0x61 && scalar.value <= 0x7A)
    }

    private func hexValue(_ scalar: UnicodeScalar) -> Int? {
        switch scalar.value {
        case 0x30...0x39: return Int(scalar.value - 0x30)
        case 0x41...0x46: return Int(scalar.value - 0x41 + 10)
        case 0x61...0x66: return Int(scalar.value - 0x61 + 10)
        default: return nil
        }
    }
}
