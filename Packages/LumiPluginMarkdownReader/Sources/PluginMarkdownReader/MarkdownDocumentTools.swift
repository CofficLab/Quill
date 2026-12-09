import Foundation
import KitAgentTool

/// 读出当前打开文档的正文，带行号，便于模型按行定位后再改。
///
/// 只读工具：显式声明 `parallelReadOnly`，可以和同一回合里的其他只读调用并发。
struct ReadDocumentTool: SuperAgentTool, @unchecked Sendable {
    let name = "read_markdown_document"

    private let access: MarkdownDocumentAccess

    init(access: MarkdownDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            读取用户在 Quill 里当前打开的 Markdown 文档，返回带行号的正文。

            修改文档之前必须先调用本工具，不要凭对话内容臆测原文。
            参数：
            - start_line：起始行号，从 1 开始（可选，默认 1）
            - max_lines：本次最多返回多少行（可选，默认 400，上限 2000）

            返回内容包含文件路径、总行数、修改时间，以及 `行号│ 内容` 格式的正文。
            """
        case .english:
            return """
            Read the Markdown document the user currently has open in Quill, with line numbers.

            Always call this before editing the document; never assume the file contents.
            Parameters:
            - start_line: 1-based first line to return (optional, default 1)
            - max_lines: maximum lines to return (optional, default 400, max 2000)
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        switch language {
        case .chinese:
            return [
                "type": "object",
                "properties": [
                    "start_line": [
                        "type": "integer",
                        "description": "起始行号，从 1 开始",
                        "minimum": 1,
                    ],
                    "max_lines": [
                        "type": "integer",
                        "description": "最多返回的行数（默认 400，上限 2000）",
                        "minimum": 1,
                        "maximum": 2000,
                    ],
                ],
                "required": [],
            ]
        case .english:
            return [
                "type": "object",
                "properties": [
                    "start_line": [
                        "type": "integer",
                        "description": "1-based first line to return",
                        "minimum": 1,
                    ],
                    "max_lines": [
                        "type": "integer",
                        "description": "Maximum lines to return (default 400, max 2000)",
                        "minimum": 1,
                        "maximum": 2000,
                    ],
                ],
                "required": [],
            ]
        }
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let start = (arguments["start_line"]?.value as? Int) ?? 1
        return start > 1 ? "读取当前文档（从第 \(start) 行起）" : "读取当前文档"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .safe
    }

    var executionCapability: ToolExecutionCapability { .parallelReadOnly }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let snapshot = try await MainActor.run { () -> MarkdownDocumentAccess.Snapshot in
            guard let snapshot = access.snapshot() else {
                throw MarkdownDocumentAccess.AccessError.noDocument
            }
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
            - Characters: \(snapshot.text.count)

            ```
            """
        output += "\n"
        output += (lower..<upper).map { "\($0 + 1)│ \(lines[$0])" }.joined(separator: "\n")
        if upper < lines.count {
            output += "\n… 已截断，剩余 \(lines.count - upper) 行；可调大 max_lines 或从 start_line=\(upper + 1) 继续读取。"
        }
        return output
    }
}

/// 整体替换当前打开文档的正文。
///
/// 高风险 + 强制显式批准：无论对话处于什么自动化等级，都必须由用户确认。
/// 写入前做三件事：备份原文、校验文件在阅读器之外没有被改动、原子写入。
struct ReplaceDocumentTool: SuperAgentTool, @unchecked Sendable {
    let name = "replace_markdown_document"

    private let access: MarkdownDocumentAccess

    init(access: MarkdownDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            用新正文整体替换用户在 Quill 里当前打开的 Markdown 文档。

            - 调用前必须先 read_markdown_document 拿到全文，逐处修改后再整体提交，禁止只凭对话片段重写。
            - 未被要求改动的内容必须原样保留（含 front matter、链接、代码块、表格）。
            - 该操作会覆盖文件，宿主会要求用户显式确认；写入前自动备份上一版。
            - 参数：content —— 完整的、替换后的 Markdown 全文。
            """
        case .english:
            return """
            Replace the entire body of the Markdown document the user has open in Quill.

            - Call read_markdown_document first and edit the full text; never rewrite from fragments.
            - Preserve everything the user did not ask to change (front matter, links, code blocks, tables).
            - This overwrites the file: the host requires explicit user approval and backs up the previous version first.
            - Parameter: content — the complete replacement Markdown text.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "content": [
                    "type": "string",
                    "description": language == .chinese
                        ? "替换后的完整 Markdown 全文"
                        : "Complete replacement Markdown text",
                ],
            ],
            "required": ["content"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let length = (arguments["content"]?.value as? String)?.count ?? 0
        return "改写当前文档（提交 \(length) 字符）"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .high
    }

    func requiresExplicitApproval(arguments: [String: ToolArgument]) -> Bool {
        true
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        guard let content = arguments["content"]?.value as? String else {
            throw MarkdownDocumentAccess.AccessError.writeFailed("缺少 content 参数")
        }
        return try await MainActor.run {
            try access.replaceDocument(with: content)
        }
    }
}
