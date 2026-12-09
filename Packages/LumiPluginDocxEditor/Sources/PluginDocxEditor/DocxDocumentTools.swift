import KitDocx
import Foundation
import KitAgentTool

/// 读取当前文档：文档信息 + 大纲 + 带编号的段落列表。
///
/// 段落编号就是后续编辑工具的 `index`，从 1 开始；修改前必须先读。
struct DocxReadDocumentTool: SuperAgentTool, @unchecked Sendable {
    let name = "read_word_document"

    private let access: DocxDocumentAccess

    init(access: DocxDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            读取用户在 Quill 里当前打开的 Word 文档（.docx/.docm/.doc），返回大纲与带编号的段落。

            修改文档之前必须先调用本工具，不要凭对话内容臆测原文。
            参数：
            - start_paragraph：起始段落编号，从 1 开始（可选，默认 1）
            - max_paragraphs：本次最多返回多少段（可选，默认 80，上限 400）

            返回内容包含文件路径、段落数、是否开启修订模式，以及 `编号│ 文本` 格式的段落列表；
            标题、列表、表格单元格都会带上标记。返回的编号就是其他编辑工具的 index。
            段落文本可能被截断（单段超过 500 字），截断处会标注「…」。
            """
        case .english:
            return """
            Read the Word document the user currently has open in Quill, returning the outline and numbered paragraphs.

            Always call this before editing; never assume the contents.
            Parameters:
            - start_paragraph: 1-based first paragraph (optional, default 1)
            - max_paragraphs: maximum paragraphs to return (optional, default 80, max 400)

            The returned numbers are the `index` values used by the editing tools.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "start_paragraph": [
                    "type": "integer",
                    "description": language == .chinese ? "起始段落编号，从 1 开始" : "1-based first paragraph",
                    "minimum": 1,
                ],
                "max_paragraphs": [
                    "type": "integer",
                    "description": language == .chinese
                        ? "最多返回的段落数（默认 80，上限 400）"
                        : "Maximum paragraphs to return (default 80, max 400)",
                    "minimum": 1,
                    "maximum": 400,
                ],
            ],
            "required": [],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let start = (arguments["start_paragraph"]?.value as? Int) ?? 1
        return start > 1 ? "读取当前文档（从第 \(start) 段起）" : "读取当前文档"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .safe
    }

    var executionCapability: ToolExecutionCapability { .parallelReadOnly }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let snapshot = try await MainActor.run { () -> DocxDocumentAccess.Snapshot in
            guard let snapshot = access.snapshot() else {
                throw DocxDocumentAccess.AccessError.noDocument
            }
            return snapshot
        }

        let start = max((arguments["start_paragraph"]?.value as? Int) ?? 1, 1)
        let maxParagraphs = min(max((arguments["max_paragraphs"]?.value as? Int) ?? 80, 1), 400)

        let total = snapshot.paragraphs.count
        let lower = min(start - 1, total)
        let upper = min(lower + maxParagraphs, total)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let modified = snapshot.modifiedAt.map { formatter.string(from: $0) } ?? "未知"

        var output = """
            ## \(snapshot.url.lastPathComponent)

            - Path: `\(snapshot.url.path)`
            - Paragraphs: \(total)
            - Modified: \(modified)
            - Track changes: \(snapshot.trackChangesEnabled ? "on" : "off")
            - Showing: \(total == 0 ? "0" : "\(lower + 1)–\(upper)")
            """
        if snapshot.isConvertedCopy {
            output += "\n- Note: 原始文件是 .doc，这里编辑的是系统转换出的 .docx 副本。"
        }

        if !snapshot.outline.isEmpty {
            output += "\n\n### Outline\n"
            output += snapshot.outline.prefix(80).map { item in
                "\(String(repeating: "  ", count: max(item.level - 1, 0)))- [H\(item.level)] \(item.text)（第 \(item.paragraphIndex) 段）"
            }.joined(separator: "\n")
        }

        output += "\n\n### Paragraphs\n"
        var budget = 60_000
        var rendered = 0
        for offset in lower..<upper {
            guard budget > 0 else { break }
            let paragraph = snapshot.paragraphs[offset]
            let line = Self.render(paragraph)
            output += line + "\n"
            budget -= line.count
            rendered += 1
        }
        let shownEnd = lower + rendered
        if shownEnd < total {
            output += "\n… 已截断，剩余 \(total - shownEnd) 段；可调大 max_paragraphs 或从 start_paragraph=\(shownEnd + 1) 继续读取。"
        }
        return output
    }

    private static func render(_ paragraph: DocxParagraph) -> String {
        var tag = ""
        if let level = paragraph.headingLevel {
            tag = "(H\(level)) "
        } else if let level = paragraph.numberingLevel {
            tag = "(列表 L\(level + 1)) "
        } else if paragraph.isInTable {
            tag = "(表格) "
        }

        var text = paragraph.text
        if text.count > 500 {
            text = String(text.prefix(500)) + " …（本段已截断，共 \(paragraph.text.count) 字）"
        }
        let display = text.isEmpty ? "（空段落）" : text.replacingOccurrences(of: "\n", with: " ↵ ")
        return "[\(paragraph.index)] \(tag)\(display)"
    }
}

/// 替换单个段落的文字。段落格式（样式、缩进、编号）保持不变。
struct DocxReplaceParagraphTool: SuperAgentTool, @unchecked Sendable {
    let name = "replace_paragraph_text"

    private let access: DocxDocumentAccess

    init(access: DocxDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            替换当前 Word 文档中某一段落的文字，段落自身的样式、缩进、编号保持不变。

            - index 是 read_word_document 返回的段落编号（从 1 开始）。
            - text 是该段落的新全文；传空字符串会清空文字但保留段落。
            - 需要换行时在 text 里使用 \\n。
            - 只改文字，不要指望它调整样式；改结构请用 insert_paragraph_after / delete_paragraph。
            - 修改前先 read_word_document；写入前宿主会自动备份。
            """
        case .english:
            return """
            Replace the text of one paragraph in the open Word document; paragraph formatting is preserved.

            - index: 1-based paragraph number returned by read_word_document.
            - text: the new full text of the paragraph (empty string clears the text, keeps the paragraph).
            - Use \\n inside text for line breaks.
            - Read the document first; the host backs up the file before writing.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "index": [
                    "type": "integer",
                    "description": language == .chinese
                        ? "段落编号，从 1 开始（read_word_document 返回值）"
                        : "1-based paragraph number from read_word_document",
                    "minimum": 1,
                ],
                "text": [
                    "type": "string",
                    "description": language == .chinese
                        ? "该段落的新全文"
                        : "New full text of the paragraph",
                ],
            ],
            "required": ["index", "text"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let index = (arguments["index"]?.value as? Int) ?? 0
        let length = (arguments["text"]?.value as? String)?.count ?? 0
        return "改写第 \(index) 段（\(length) 字符）"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .medium
    }

    // 段落级改动范围明确且可回退（自动备份），不需要每次打断用户确认。
    func requiresExplicitApproval(arguments: [String: ToolArgument]) -> Bool {
        false
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        guard let index = arguments["index"]?.value as? Int else {
            throw DocxDocumentAccess.AccessError.invalidArgument("缺少 index")
        }
        guard let text = arguments["text"]?.value as? String else {
            throw DocxDocumentAccess.AccessError.invalidArgument("缺少 text")
        }
        return try await MainActor.run {
            try access.mutate { document in
                guard index >= 1, index <= document.paragraphs.count else {
                    throw DocxError.paragraphOutOfRange(index: index, count: document.paragraphs.count)
                }
                try document.replaceParagraphText(at: index, with: text)
                return "已改写第 \(index) 段（现 \(text.count) 字符）。"
            }
        }
    }
}

/// 在某一段落之后插入新段落；index 传 0 表示插到文档最前面。
struct DocxInsertParagraphTool: SuperAgentTool, @unchecked Sendable {
    let name = "insert_paragraph_after"

    private let access: DocxDocumentAccess

    init(access: DocxDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            在当前 Word 文档中插入一个新段落。

            - index：插到这个段落之后，从 1 开始；传 0 表示插到文档开头。
            - text：新段落的文字，可用 \\n 换行。
            - style_id（可选）：新段落使用的 Word 样式 ID，例如 Heading1、Heading2、ListBullet；
              省略或传空字符串表示正文。样式需已在文档中定义。
            - 插入后后续段落编号会整体后移，再次编辑前先 read_word_document。
            """
        case .english:
            return """
            Insert a new paragraph into the open Word document.

            - index: insert after this 1-based paragraph; 0 inserts at the very beginning.
            - text: paragraph text (\\n for line breaks).
            - style_id (optional): Word style id such as Heading1, Heading2, ListBullet; omit for body text.
            - Later paragraph numbers shift after insertion — read again before further edits.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "index": [
                    "type": "integer",
                    "description": language == .chinese
                        ? "插到该段落之后（1 起）；0 表示文档开头"
                        : "Insert after this paragraph (1-based); 0 for the beginning",
                    "minimum": 0,
                ],
                "text": [
                    "type": "string",
                    "description": language == .chinese ? "新段落文字" : "New paragraph text",
                ],
                "style_id": [
                    "type": "string",
                    "description": language == .chinese
                        ? "Word 样式 ID（如 Heading1、ListBullet），省略为正文"
                        : "Word style id (e.g. Heading1, ListBullet); omit for body text",
                ],
            ],
            "required": ["index", "text"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let index = (arguments["index"]?.value as? Int) ?? 0
        return index == 0 ? "在文档开头插入段落" : "在第 \(index) 段后插入段落"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .medium
    }

    // 段落级改动范围明确且可回退（自动备份），不需要每次打断用户确认。
    func requiresExplicitApproval(arguments: [String: ToolArgument]) -> Bool {
        false
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        guard let index = arguments["index"]?.value as? Int else {
            throw DocxDocumentAccess.AccessError.invalidArgument("缺少 index")
        }
        guard let text = arguments["text"]?.value as? String else {
            throw DocxDocumentAccess.AccessError.invalidArgument("缺少 text")
        }
        let styleID = (arguments["style_id"]?.value as? String).flatMap {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
        }
        return try await MainActor.run {
            try access.mutate { document in
                guard index >= 0, index <= document.paragraphs.count else {
                    throw DocxError.paragraphOutOfRange(index: index, count: document.paragraphs.count)
                }
                try document.insertParagraph(afterParagraph: index, text: text, styleID: styleID)
                let position = index == 0 ? "文档开头" : "第 \(index) 段之后"
                return "已在\(position)插入新段落（\(text.count) 字符）。"
            }
        }
    }
}

/// 删除一个段落。最后一个段落、单元格内最后一段、节属性段落不可删除。
struct DocxDeleteParagraphTool: SuperAgentTool, @unchecked Sendable {
    let name = "delete_paragraph"

    private let access: DocxDocumentAccess

    init(access: DocxDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            删除当前 Word 文档中的某一个段落（连同段落自身的样式与内容）。

            - index 是 read_word_document 返回的段落编号（从 1 开始）。
            - 不能删除文档的最后一段；表格单元格需要至少保留一段。
            - 删除后后续段落编号会整体前移，再次编辑前先 read_word_document。
            - 只是清空文字请用 replace_paragraph_text（text 传空字符串），不要删除段落。
            """
        case .english:
            return """
            Delete one paragraph (with its own content and formatting) from the open Word document.

            - index: 1-based paragraph number from read_word_document.
            - The last paragraph of the document cannot be deleted; table cells keep at least one paragraph.
            - Later paragraph numbers shift after deletion — read again before further edits.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "index": [
                    "type": "integer",
                    "description": language == .chinese
                        ? "要删除的段落编号，从 1 开始"
                        : "1-based paragraph number to delete",
                    "minimum": 1,
                ],
            ],
            "required": ["index"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let index = (arguments["index"]?.value as? Int) ?? 0
        return "删除第 \(index) 段"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .medium
    }

    // 段落级改动范围明确且可回退（自动备份），不需要每次打断用户确认。
    func requiresExplicitApproval(arguments: [String: ToolArgument]) -> Bool {
        false
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        guard let index = arguments["index"]?.value as? Int else {
            throw DocxDocumentAccess.AccessError.invalidArgument("缺少 index")
        }
        return try await MainActor.run {
            try access.mutate { document in
                guard index >= 1, index <= document.paragraphs.count else {
                    throw DocxError.paragraphOutOfRange(index: index, count: document.paragraphs.count)
                }
                try document.deleteParagraph(at: index)
                return "已删除第 \(index) 段。"
            }
        }
    }
}
