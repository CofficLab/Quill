import Foundation
import KitAgentTool
import Testing
@testable import PluginMarkdownReader

@Suite("MarkdownDocumentTools")
@MainActor
struct MarkdownDocumentToolsTests {

    // MARK: - Helpers

    private struct Fixture {
        let workspace: TemporaryWorkspace
        let model: MarkdownReaderModel
        let access: MarkdownDocumentAccess
        let read: ReadDocumentTool
        let replace: ReplaceDocumentTool
    }

    private func makeFixture() throws -> Fixture {
        let workspace = try TemporaryWorkspace()
        let model = MarkdownReaderModel(recentsFileURL: nil)
        let access = MarkdownDocumentAccess(
            model: model,
            backupDirectory: workspace.url("backups")
        )
        return Fixture(
            workspace: workspace,
            model: model,
            access: access,
            read: ReadDocumentTool(access: access),
            replace: ReplaceDocumentTool(access: access)
        )
    }

    @discardableResult
    private func open(_ fixture: Fixture, text: String, name: String = "doc.md") throws -> URL {
        let url = try fixture.workspace.write(text, to: name)
        #expect(fixture.model.open(url))
        return url
    }

    private func expectToolError(
        _ expectedDescription: String,
        _ operation: () async throws -> String
    ) async {
        do {
            _ = try await operation()
            Issue.record("期望抛出 AccessError(\(expectedDescription))，但没有抛出错误")
        } catch let error as MarkdownDocumentAccess.AccessError {
            #expect(error.errorDescription == expectedDescription)
        } catch {
            Issue.record("期望 AccessError，实际为 \(error)")
        }
    }

    private func requiredKeys(_ schema: [String: Any]) -> [String] {
        (schema["required"] as? [Any])?.compactMap { $0 as? String } ?? []
    }

    // MARK: - ReadDocumentTool 元数据

    @Test("读取工具的名称、风险等级与并发能力固定")
    func readToolMetadata() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        #expect(fixture.read.name == "read_markdown_document")
        #expect(fixture.read.permissionRiskLevel(arguments: [:]) == .safe)
        #expect(fixture.read.executionCapability == .parallelReadOnly)
        #expect(fixture.read.requiresExplicitApproval(arguments: [:]) == false)
        #expect(fixture.read.contextOmittedArgumentKeys.isEmpty)
    }

    @Test("读取工具的中英文描述都说明行号参数")
    func readToolDescriptionsPerLanguage() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let chinese = fixture.read.description(for: .chinese)
        #expect(chinese.contains("读取用户在 Quill 里当前打开的 Markdown 文档"))
        #expect(chinese.contains("start_line"))
        #expect(chinese.contains("max_lines"))

        let english = fixture.read.description(for: .english)
        #expect(english.contains("Read the Markdown document the user currently has open in Quill"))
        #expect(english.contains("start_line"))
        #expect(english.contains("max_lines"))
        #expect(chinese != english)
    }

    @Test("读取工具的输入 schema 在两种语言下结构一致")
    func readToolInputSchemaPerLanguage() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        for language in LanguagePreference.allCases {
            let schema = fixture.read.inputSchema(for: language)
            #expect(schema["type"] as? String == "object")
            #expect(requiredKeys(schema).isEmpty)

            let properties = try #require(schema["properties"] as? [String: Any])
            let startLine = try #require(properties["start_line"] as? [String: Any])
            #expect(startLine["type"] as? String == "integer")
            #expect(startLine["minimum"] as? Int == 1)

            let maxLines = try #require(properties["max_lines"] as? [String: Any])
            #expect(maxLines["type"] as? String == "integer")
            #expect(maxLines["minimum"] as? Int == 1)
            #expect(maxLines["maximum"] as? Int == 2000)
        }
    }

    @Test("读取工具的操作描述随起始行变化")
    func readToolDisplayDescription() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        #expect(fixture.read.displayDescription(for: [:]) == "读取当前文档")
        #expect(fixture.read.displayDescription(for: ["start_line": ToolArgument(1)]) == "读取当前文档")
        #expect(
            fixture.read.displayDescription(for: ["start_line": ToolArgument(3)])
                == "读取当前文档（从第 3 行起）"
        )
        #expect(
            fixture.read.displayDescription(for: ["start_line": ToolArgument("7")])
                == "读取当前文档"
        )
    }

    // MARK: - ReadDocumentTool 执行

    @Test("没有打开文档时读取工具抛错")
    func readToolThrowsWithoutDocument() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        await expectToolError("当前没有打开的 Markdown 文档。请先在 Quill 中打开一个 Markdown 文件。") {
            try await fixture.read.execute(arguments: [:])
        }
    }

    @Test("读取工具返回带行号的完整正文与头部信息")
    func readToolReturnsNumberedBody() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try open(fixture, text: "alpha\nbeta")
        let output = try await fixture.read.execute(arguments: [:])

        #expect(output.contains("## doc.md"))
        #expect(output.contains("- Path: `\(standardizedURL(url).path)`"))
        #expect(output.contains("- Lines: 2"))
        #expect(output.contains("- Showing: 1–2"))
        #expect(output.contains("- Characters: 10"))
        #expect(output.contains("- Modified: "))
        #expect(output.contains("未知") == false)
        #expect(output.hasSuffix("```\n1│ alpha\n2│ beta"))
    }

    @Test("读取工具按 start_line 与 max_lines 切片")
    func readToolSlicesByStartLineAndMaxLines() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "a\nb\nc\nd\ne")
        let output = try await fixture.read.execute(arguments: [
            "start_line": ToolArgument(2),
            "max_lines": ToolArgument(2),
        ])

        #expect(output.contains("- Lines: 5"))
        #expect(output.contains("- Showing: 2–3"))
        #expect(output.contains("```\n2│ b\n3│ c"))
        #expect(output.contains("剩余 2 行"))
        #expect(output.contains("start_line=4"))
    }

    @Test("读取工具在截断时给出剩余行数与续读位置")
    func readToolReportsTruncation() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "a\nb\nc\nd\ne")
        let output = try await fixture.read.execute(arguments: ["max_lines": ToolArgument(2)])

        #expect(output.contains("- Showing: 1–2"))
        #expect(
            output.hasSuffix(
                "```\n1│ a\n2│ b\n… 已截断，剩余 3 行；可调大 max_lines 或从 start_line=3 继续读取。"
            )
        )
    }

    @Test("max_lines 超过 2000 时被夹到上限")
    func readToolClampsMaxLinesToUpperBound() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let text = Array(repeating: "line", count: 2100).joined(separator: "\n")
        _ = try open(fixture, text: text)
        let output = try await fixture.read.execute(arguments: ["max_lines": ToolArgument(5000)])

        #expect(output.contains("- Lines: 2100"))
        #expect(output.contains("- Showing: 1–2000"))
        #expect(output.contains("剩余 100 行"))
        #expect(output.contains("start_line=2001"))
    }

    @Test("start_line 小于 1 时被夹到 1")
    func readToolClampsStartLineToLowerBound() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "a\nb")
        let output = try await fixture.read.execute(arguments: [
            "start_line": ToolArgument(0),
            "max_lines": ToolArgument(1),
        ])

        #expect(output.contains("- Showing: 1–1"))
        #expect(output.contains("```\n1│ a"))
        #expect(output.contains("剩余 1 行"))
    }

    @Test("max_lines 小于 1 时被夹到 1")
    func readToolClampsMaxLinesToLowerBound() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "a\nb")
        let output = try await fixture.read.execute(arguments: ["max_lines": ToolArgument(0)])

        #expect(output.contains("- Showing: 1–1"))
        #expect(output.contains("剩余 1 行"))
    }

    @Test("start_line 超出末尾时返回空正文（当前行为）")
    func readToolHandlesStartLineBeyondEnd() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "a\nb")
        let output = try await fixture.read.execute(arguments: ["start_line": ToolArgument(99)])

        #expect(output.contains("- Lines: 2"))
        #expect(output.contains("- Showing: 3–2"))
        #expect(output.hasSuffix("```\n"))
        #expect(output.contains("已截断") == false)
    }

    @Test("非整数参数回退到默认值")
    func readToolIgnoresNonIntegerArguments() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "a\nb")
        let output = try await fixture.read.execute(arguments: [
            "start_line": ToolArgument("2"),
            "max_lines": ToolArgument(1.5),
        ])

        #expect(output.contains("- Showing: 1–2"))
        #expect(output.hasSuffix("```\n1│ a\n2│ b"))
    }

    @Test("读取工具作用于当前选中的文档")
    func readToolFollowsActiveDocument() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "first", name: "one.md")
        _ = try open(fixture, text: "second", name: "two.md")
        fixture.model.activate(fixture.workspace.url("one.md"))

        let output = try await fixture.read.execute(arguments: [:])
        #expect(output.contains("## one.md"))
        #expect(output.hasSuffix("```\n1│ first"))
    }

    // MARK: - ReplaceDocumentTool 元数据

    @Test("改写工具的名称、风险等级与串行能力固定")
    func replaceToolMetadata() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        #expect(fixture.replace.name == "replace_markdown_document")
        #expect(fixture.replace.permissionRiskLevel(arguments: [:]) == .high)
        #expect(fixture.replace.requiresExplicitApproval(arguments: [:]) == true)
        #expect(fixture.replace.executionCapability == .serialSideEffect)
    }

    @Test("改写工具的中英文描述都强调先读后写")
    func replaceToolDescriptionsPerLanguage() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let chinese = fixture.replace.description(for: .chinese)
        #expect(chinese.contains("用新正文整体替换"))
        #expect(chinese.contains("read_markdown_document"))
        #expect(chinese.contains("覆盖文件"))

        let english = fixture.replace.description(for: .english)
        #expect(english.contains("Replace the entire body of the Markdown document"))
        #expect(english.contains("read_markdown_document"))
        #expect(english.contains("explicit user approval"))
    }

    @Test("改写工具的输入 schema 强制要求 content")
    func replaceToolInputSchemaRequiresContent() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let chinese = fixture.replace.inputSchema(for: .chinese)
        #expect(chinese["type"] as? String == "object")
        #expect(requiredKeys(chinese) == ["content"])
        let chineseProperties = try #require(chinese["properties"] as? [String: Any])
        let chineseContent = try #require(chineseProperties["content"] as? [String: Any])
        #expect(chineseContent["type"] as? String == "string")
        #expect(chineseContent["description"] as? String == "替换后的完整 Markdown 全文")

        let english = fixture.replace.inputSchema(for: .english)
        #expect(requiredKeys(english) == ["content"])
        let englishProperties = try #require(english["properties"] as? [String: Any])
        let englishContent = try #require(englishProperties["content"] as? [String: Any])
        #expect(englishContent["description"] as? String == "Complete replacement Markdown text")
    }

    @Test("改写工具的操作描述统计提交字符数")
    func replaceToolDisplayDescriptionCountsCharacters() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        #expect(
            fixture.replace.displayDescription(for: ["content": ToolArgument("abc")])
                == "改写当前文档（提交 3 字符）"
        )
        #expect(
            fixture.replace.displayDescription(for: ["content": ToolArgument("")])
                == "改写当前文档（提交 0 字符）"
        )
        #expect(fixture.replace.displayDescription(for: [:]) == "改写当前文档（提交 0 字符）")
        #expect(
            fixture.replace.displayDescription(for: ["content": ToolArgument(42)])
                == "改写当前文档（提交 0 字符）"
        )
    }

    // MARK: - ReplaceDocumentTool 执行

    @Test("缺少 content 参数时抛错")
    func replaceToolRequiresContentArgument() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "alpha")
        await expectToolError("写入失败：缺少 content 参数") {
            try await fixture.replace.execute(arguments: [:])
        }
        await expectToolError("写入失败：缺少 content 参数") {
            try await fixture.replace.execute(arguments: ["content": ToolArgument(42)])
        }
    }

    @Test("没有打开文档时改写工具抛错")
    func replaceToolThrowsWithoutDocument() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        await expectToolError("当前没有打开的 Markdown 文档。请先在 Quill 中打开一个 Markdown 文件。") {
            try await fixture.replace.execute(arguments: ["content": ToolArgument("beta")])
        }
    }

    @Test("改写工具通过访问层落盘并备份")
    func replaceToolWritesThroughAccess() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try open(fixture, text: "alpha")
        let message = try await fixture.replace.execute(arguments: [
            "content": ToolArgument("beta\ngamma"),
        ])

        #expect(message.hasPrefix("已写入 doc.md：2 行 / 10 字符。原文已备份为 "))
        let onDisk = try String(contentsOf: url, encoding: .utf8)
        #expect(onDisk == "beta\ngamma")
        #expect(fixture.model.activeDocument?.text == "beta\ngamma")
    }

    @Test("改写工具在内容未变化时抛错")
    func replaceToolRejectsIdenticalContent() async throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try open(fixture, text: "alpha")
        await expectToolError("新内容与当前文档完全一致，未写入。") {
            try await fixture.replace.execute(arguments: ["content": ToolArgument("alpha")])
        }
    }
}
