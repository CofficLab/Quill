import Foundation
import KitAgentTool

struct FormatToolConfig: Sendable {
    let formatName: String
    let extensionsText: String
    let readToolName: String
    let replaceToolName: String
    let blockNoun: String
}

/// 带行号的只读工具：纯文本 / 源码 / 字幕等按行编辑的格式。
struct LineDocumentReadTool: SuperAgentTool, @unchecked Sendable {
    let name: String
    private let config: FormatToolConfig
    private let access: FormatDocumentAccess

    init(name: String, config: FormatToolConfig, access: FormatDocumentAccess) {
        self.name = name
        self.config = config
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            读取用户在 Quill 里当前打开的 \(formatNameAndExtensions())。返回带行号的正文。

            修改之前必须先调用本工具，不要凭对话内容臆测原文。
            参数：
            - start_line：起始行号，从 1 开始（可选，默认 1）
            - max_lines：本次最多返回多少行（可选，默认 400，上限 2000）
            """
        case .english:
            return """
            Read the currently open \(name) document in Quill as line-numbered text.

            Always call this before editing. Parameters:
            - start_line: 1-based first line (optional, default 1)
            - max_lines: maximum lines to return (optional, default 400, max 2000)
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "start_line": [
                    "type": "integer",
                    "description": language == .chinese ? "起始行号，从 1 开始" : "1-based first line",
                    "minimum": 1,
                ],
                "max_lines": [
                    "type": "integer",
                    "description": language == .chinese ? "最多返回的行数（默认 400，上限 2000）" : "Max lines (default 400, max 2000)",
                    "minimum": 1,
                    "maximum": 2000,
                ],
            ],
            "required": [],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let start = (arguments["start_line"]?.value as? Int) ?? 1
        return start > 1 ? "读取当前文档（从第 \(start) 行起）" : "读取当前文档"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { .safe }
    var executionCapability: ToolExecutionCapability { .parallelReadOnly }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let snapshot = try await MainActor.run { () -> FormatDocumentAccess.Snapshot in
            guard let snapshot = access.snapshot() else { throw access.noDocumentError() }
            return snapshot
        }

        let lines = snapshot.text.components(separatedBy: .newlines)
        let start = max((arguments["start_line"]?.value as? Int) ?? 1, 1)
        let maxLines = min(max((arguments["max_lines"]?.value as? Int) ?? 400, 1), 2000)
        let lower = min(start - 1, lines.count)
        let upper = min(lower + maxLines, lines.count)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let modified = snapshot.modifiedAt.map { formatter.string(from: $0) } ?? "未知"

        var output = """
            ## \(snapshot.url.lastPathComponent)

            - Path: `\(snapshot.url.path)`
            - Lines: \(lines.count)
            - Modified: \(modified)
            - Showing: \(lower + 1)–\(upper)

            ```
            """
        output += "\n"
        output += (lower..<upper).map { "\($0 + 1)│ \(lines[$0])" }.joined(separator: "\n")
        if upper < lines.count {
            output += "\n… 已截断，剩余 \(lines.count - upper) 行；可调大 max_lines 或从 start_line=\(upper + 1) 继续读取。"
        }
        return output
    }

    private func formatNameAndExtensions() -> String {
        "\(config.formatName) 文档（\(config.extensionsText)）"
    }
}

/// 纯文本的整篇替换：与 Markdown 同一纪律——高风险、强制用户确认、写入前备份。
struct WholeTextReplaceTool: SuperAgentTool, @unchecked Sendable {
    let name: String
    private let config: FormatToolConfig
    private let access: FormatDocumentAccess

    init(name: String, config: FormatToolConfig, access: FormatDocumentAccess) {
        self.name = name
        self.config = config
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            用新正文整体替换用户在 Quill 里当前打开的 \(config.formatName) 文档。

            - 调用前必须先 \(config.readToolName) 拿到全文，逐处修改后再整体提交，禁止只凭对话片段重写。
            - 未被要求改动的内容必须原样保留。
            - 该操作会覆盖文件，宿主会要求用户显式确认；写入前自动备份上一版。
            - 参数：content —— 完整的、替换后的全文。
            """
        case .english:
            return """
            Replace the entire body of the open \(config.formatName) document.

            - Call \(config.readToolName) first and edit the full text; never rewrite from fragments.
            - Preserve everything the user did not ask to change.
            - The host requires explicit user approval and backs up the previous version.
            - Parameter: content — the complete replacement text.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "content": [
                    "type": "string",
                    "description": language == .chinese ? "替换后的完整全文" : "Complete replacement text",
                ],
            ],
            "required": ["content"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let length = (arguments["content"]?.value as? String)?.count ?? 0
        return "改写当前文档（提交 \(length) 字符）"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { .high }
    func requiresExplicitApproval(arguments: [String: ToolArgument]) -> Bool { true }
    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        guard let content = arguments["content"]?.value as? String else {
            throw FormatToolError.missingArgument("content")
        }
        return try await MainActor.run {
            try access.replaceWholeText(with: content)
        }
    }
}

/// 结构化文档的只读工具：按块（段落 / 文本块）编号返回正文。
struct BlockReadTool: SuperAgentTool, @unchecked Sendable {
    let name: String
    private let config: FormatToolConfig
    private let access: FormatDocumentAccess
    private let loader: @Sendable (URL) throws -> [DocumentBlock]

    init(
        name: String,
        config: FormatToolConfig,
        access: FormatDocumentAccess,
        loader: @escaping @Sendable (URL) throws -> [DocumentBlock]
    ) {
        self.name = name
        self.config = config
        self.access = access
        self.loader = loader
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            读取用户在 Quill 里当前打开的 \(config.formatName) 文档（\(config.extensionsText)），按\(config.blockNoun)编号返回正文。

            修改之前必须先调用本工具；返回的 `[n]` 编号就是后续改写工具的 index（从 1 开始）。
            参数：
            - start_paragraph：起始编号，从 1 开始（可选，默认 1）
            - max_paragraphs：本次最多返回多少\(config.blockNoun)（可选，默认 100，上限 400）
            """
        case .english:
            return """
            Read the open \(config.formatName) document as numbered \(config.blockNoun)s.

            Always call this before editing; the `[n]` numbers are the indexes (1-based).
            Parameters: start_paragraph (default 1), max_paragraphs (default 100, max 400).
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "start_paragraph": [
                    "type": "integer",
                    "description": language == .chinese ? "起始编号，从 1 开始" : "1-based first block",
                    "minimum": 1,
                ],
                "max_paragraphs": [
                    "type": "integer",
                    "description": language == .chinese ? "最多返回的块数（默认 100，上限 400）" : "Max blocks (default 100, max 400)",
                    "minimum": 1,
                    "maximum": 400,
                ],
            ],
            "required": [],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "读取当前 \(config.formatName) 文档"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { .safe }
    var executionCapability: ToolExecutionCapability { .parallelReadOnly }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let url = try await MainActor.run { try access.currentURL() }
        let blocks = try loader(url)

        let start = max((arguments["start_paragraph"]?.value as? Int) ?? 1, 1)
        let maxBlocks = min(max((arguments["max_paragraphs"]?.value as? Int) ?? 100, 1), 400)
        let lower = min(start - 1, blocks.count)
        let upper = min(lower + maxBlocks, blocks.count)

        var output = """
            ## \(url.lastPathComponent)

            - Path: `\(url.path)`
            - \(config.blockNoun): \(blocks.count)
            - Showing: \(lower + 1)–\(upper)

            """
        var budget = 60_000
        var lines: [String] = []
        for block in blocks[lower..<upper] {
            guard budget > 0 else { break }
            let text = block.text.count > 500 ? String(block.text.prefix(500)) + "…" : block.text
            let label = block.tag.map { "[\(block.index)] (\($0)) " } ?? "[\(block.index)] "
            let line = label + text
            budget -= line.count
            lines.append(line)
        }
        output += lines.joined(separator: "\n")
        if upper < blocks.count {
            output += "\n… 已截断，剩余 \(blocks.count - upper) 个\(config.blockNoun)；调大 max_paragraphs 或从 start_paragraph=\(upper + 1) 继续。"
        }
        return output
    }
}

/// 结构化文档的块级改写：范围明确 + 写入前备份，与 Word 的段落工具同级风险。
struct BlockReplaceTool: SuperAgentTool, @unchecked Sendable {
    let name: String
    private let config: FormatToolConfig
    private let access: FormatDocumentAccess
    private let replacer: @Sendable (URL, Int, String) throws -> String

    init(
        name: String,
        config: FormatToolConfig,
        access: FormatDocumentAccess,
        replacer: @escaping @Sendable (URL, Int, String) throws -> String
    ) {
        self.name = name
        self.config = config
        self.access = access
        self.replacer = replacer
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            改写用户当前 \(config.formatName) 文档中的一个\(config.blockNoun)（\(config.extensionsText)），保留该块的样式与属性。

            - index 来自 \(config.readToolName) 的 `[n]` 编号（从 1 开始）。
            - 只做用户要求的最小改动；未涉及的\(config.blockNoun)不要一起重写。
            - \(config.blockNoun)内部的行内格式会被新文字替换（段落/元素级格式保留）。
            - 写入前自动备份上一版；文件在编辑器之外被改动时工具会拒绝写入。
            - 参数：index（编号）、text（新的完整文字，传空字符串表示清空内容）。
            """
        case .english:
            return """
            Rewrite one \(config.blockNoun) in the open \(config.formatName) document, keeping the block's style and attributes.

            - index comes from \(config.readToolName) (1-based).
            - Make the smallest change the user asked for; do not rewrite other blocks.
            - Inline formatting inside the block is replaced by the new text (block-level formatting is kept).
            - The previous version is backed up; writes are refused if the file changed outside Quill.
            - Parameters: index, text (use an empty string to clear the block).
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "index": [
                    "type": "integer",
                    "description": language == .chinese ? "要改写的块编号，从 1 开始" : "1-based block index",
                    "minimum": 1,
                ],
                "text": [
                    "type": "string",
                    "description": language == .chinese ? "新的完整文字；空字符串表示清空" : "New full text; empty string clears it",
                ],
            ],
            "required": ["index", "text"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let index = (arguments["index"]?.value as? Int) ?? 0
        return "改写第 \(index) 个\(config.blockNoun)"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { .medium }
    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        guard let index = arguments["index"]?.value as? Int, index >= 1 else {
            throw FormatToolError.invalidIndex
        }
        guard let text = arguments["text"]?.value as? String else {
            throw FormatToolError.missingArgument("text")
        }
        return try await MainActor.run {
            try access.mutate { url in
                try replacer(url, index, text)
            }
        }
    }
}

enum FormatToolError: Error, LocalizedError {
    case missingArgument(String)
    case invalidIndex

    var errorDescription: String? {
        switch self {
        case .missingArgument(let name):
            return "缺少参数：\(name)"
        case .invalidIndex:
            return "参数无效：index 必须是大于等于 1 的整数。"
        }
    }
}
