import Foundation
import KitAgentTool
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatTools.swift` 的四个工具定义：元数据（描述 / schema / 风险 / 能力）
/// 与 `execute(arguments:)` 的正常路径、参数钳制、截断与错误分支。
@MainActor
final class FormatToolsCoverageTests: XCTestCase {

    private let plainConfig = FormatToolConfig(
        formatName: "纯文本",
        extensionsText: ".txt / .tex / .srt / .vtt",
        readToolName: "read_text_document",
        replaceToolName: "replace_text_document",
        blockNoun: "行"
    )

    private let blockConfig = FormatToolConfig(
        formatName: "HTML",
        extensionsText: ".html / .htm",
        readToolName: "read_html_document",
        replaceToolName: "replace_html_block",
        blockNoun: "文本块"
    )

    // MARK: - Helpers

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("FormatToolsTests")
    }

    private func makeAccess(
        in directory: URL,
        kind: FormatKind = .plainText,
        loader: @escaping (URL) throws -> String = { url in
            try String(contentsOf: url, encoding: .utf8)
        }
    ) -> (FormatDocumentStore, FormatDocumentAccess) {
        let store = FormatDocumentStore(kind: kind, recentsFileURL: nil, loader: loader)
        let access = FormatDocumentAccess(
            store: store,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true),
            formatName: kind.displayName
        )
        return (store, access)
    }

    private func arguments(_ pairs: [String: Any]) -> [String: ToolArgument] {
        pairs.mapValues { ToolArgument($0) }
    }

    // MARK: - LineDocumentReadTool

    func testLineReadToolMetadata() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = LineDocumentReadTool(name: "read_text_document", config: plainConfig, access: access)

        XCTAssertEqual(tool.name, "read_text_document")
        XCTAssertTrue(tool.description(for: .chinese).contains("纯文本"))
        XCTAssertTrue(tool.description(for: .chinese).contains(".txt / .tex / .srt / .vtt"))
        XCTAssertTrue(tool.description(for: .english).contains("read_text_document"))

        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["type"] as? String, "object")
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            XCTAssertNotNil(properties["start_line"])
            XCTAssertNotNil(properties["max_lines"])
            XCTAssertEqual((schema["required"] as? [String])?.isEmpty, true)
        }

        XCTAssertEqual(tool.displayDescription(for: [:]), "读取当前文档")
        XCTAssertEqual(
            tool.displayDescription(for: arguments(["start_line": 5])),
            "读取当前文档（从第 5 行起）"
        )
        XCTAssertEqual(
            tool.displayDescription(for: arguments(["start_line": 1])),
            "读取当前文档"
        )
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(tool.executionCapability, .parallelReadOnly)
    }

    func testLineReadToolExecuteDefaultsAndClamping() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("note.txt")
        try FormatTestSupport.write((1...10).map { "line\($0)" }.joined(separator: "\n"), to: file)

        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))
        let tool = LineDocumentReadTool(name: "read_text_document", config: plainConfig, access: access)

        let full = try await tool.execute(arguments: [:])
        XCTAssertTrue(full.contains("1│ line1"), full)
        XCTAssertTrue(full.contains("10│ line10"), full)
        XCTAssertTrue(full.contains("- Lines: 10"), full)
        XCTAssertFalse(full.contains("已截断"), full)

        // start_line / max_lines 正常分页 + 截断提示。
        let page = try await tool.execute(arguments: arguments(["start_line": 3, "max_lines": 2]))
        XCTAssertTrue(page.contains("3│ line3"), page)
        XCTAssertTrue(page.contains("4│ line4"), page)
        XCTAssertFalse(page.contains("5│ line5"), page)
        XCTAssertTrue(page.contains("已截断"), page)
        XCTAssertTrue(page.contains("start_line=5"), page)

        // start_line 越界 → 空区间但仍输出头部。
        let beyond = try await tool.execute(arguments: arguments(["start_line": 99]))
        XCTAssertTrue(beyond.contains("- Showing: 11–10"), beyond)

        // 非法参数被钳制到合法区间：start_line → 1，max_lines → 1。
        let clamped = try await tool.execute(arguments: arguments(["start_line": -5, "max_lines": 0]))
        XCTAssertTrue(clamped.contains("1│ line1"), clamped)
        XCTAssertFalse(clamped.contains("2│ line2"), clamped)
        XCTAssertTrue(clamped.contains("已截断"), clamped)

        // max_lines 上限 2000：只请求 1 行验证不越界。
        let huge = try await tool.execute(arguments: arguments(["max_lines": 99_999]))
        XCTAssertTrue(huge.contains("10│ line10"), huge)
        XCTAssertFalse(huge.contains("已截断"), huge)
    }

    func testLineReadToolShowsUnknownModifiedDateWhenFileMissing() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // loader 不读磁盘 → 文档打开成功但 diskModifiedAt 为 nil。
        let (store, access) = makeAccess(in: directory, loader: { _ in "alpha\nbeta" })
        XCTAssertTrue(store.open(directory.appendingPathComponent("ghost.txt")))
        XCTAssertNil(store.activeDocument?.diskModifiedAt)

        let tool = LineDocumentReadTool(name: "read_text_document", config: plainConfig, access: access)
        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("- Modified: 未知"), output)
        XCTAssertTrue(output.contains("2│ beta"), output)
    }

    func testLineReadToolThrowsWithoutDocument() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = LineDocumentReadTool(name: "read_text_document", config: plainConfig, access: access)

        do {
            _ = try await tool.execute(arguments: [:])
            XCTFail("没有打开文档时必须抛错")
        } catch {
            guard case FormatDocumentAccess.AccessError.noDocument(let format) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(format, "Text")
            XCTAssertEqual(
                (error as? LocalizedError)?.errorDescription,
                "当前没有打开的 Text 文档。请先在 Quill 中打开相应文件。"
            )
        }
    }

    // MARK: - WholeTextReplaceTool

    func testWholeTextReplaceToolMetadata() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = WholeTextReplaceTool(name: "replace_text_document", config: plainConfig, access: access)

        XCTAssertTrue(tool.description(for: .chinese).contains("read_text_document"))
        XCTAssertTrue(tool.description(for: .english).contains("read_text_document"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["required"] as? [String], ["content"])
            XCTAssertNotNil((schema["properties"] as? [String: Any])?["content"])
        }
        XCTAssertEqual(tool.displayDescription(for: arguments(["content": "abc"])), "改写当前文档（提交 3 字符）")
        XCTAssertEqual(tool.displayDescription(for: [:]), "改写当前文档（提交 0 字符）")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .high)
        XCTAssertTrue(tool.requiresExplicitApproval(arguments: [:]))
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testWholeTextReplaceToolWritesFile() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("note.txt")
        try FormatTestSupport.write("old", to: file)

        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))
        let tool = WholeTextReplaceTool(name: "replace_text_document", config: plainConfig, access: access)

        let message = try await tool.execute(arguments: arguments(["content": "a\nb\nc"]))
        XCTAssertTrue(message.contains("3 行 / 5 字符"), message)
        XCTAssertTrue(message.contains("原文已备份为"), message)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "a\nb\nc")
        XCTAssertEqual(store.activeDocument?.text, "a\nb\nc")
    }

    func testWholeTextReplaceToolWritesEmptyContentAsZeroLines() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("note.txt")
        try FormatTestSupport.write("old", to: file)

        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))
        let tool = WholeTextReplaceTool(name: "replace_text_document", config: plainConfig, access: access)

        let message = try await tool.execute(arguments: arguments(["content": ""]))
        XCTAssertTrue(message.contains("0 行 / 0 字符"), message)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "")
    }

    func testWholeTextReplaceToolRejectsMissingOrMistypedContent() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = WholeTextReplaceTool(name: "replace_text_document", config: plainConfig, access: access)

        for bad in [[String: Any](), ["content": 42]] {
            do {
                _ = try await tool.execute(arguments: arguments(bad))
                XCTFail("缺少字符串 content 时必须抛错")
            } catch {
                guard case FormatToolError.missingArgument(let name) = error else {
                    return XCTFail("实际错误：\(error)")
                }
                XCTAssertEqual(name, "content")
                XCTAssertEqual((error as? LocalizedError)?.errorDescription, "缺少参数：content")
            }
        }
    }

    // MARK: - BlockReadTool

    private func makeBlocks(count: Int, textLength: Int) -> [DocumentBlock] {
        (1...count).map { index in
            DocumentBlock(
                index: index,
                text: String(repeating: "x", count: textLength),
                level: index == 1 ? 1 : nil,
                tag: index == 2 ? nil : "p"
            )
        }
    }

    func testBlockReadToolMetadata() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = BlockReadTool(
            name: "read_html_document",
            config: blockConfig,
            access: access,
            loader: { _ in [] }
        )

        XCTAssertTrue(tool.description(for: .chinese).contains("文本块"))
        XCTAssertTrue(tool.description(for: .english).contains("文本块"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            XCTAssertNotNil(properties["start_paragraph"])
            let maxParagraphs = try XCTUnwrap(properties["max_paragraphs"] as? [String: Any])
            XCTAssertEqual(maxParagraphs["maximum"] as? Int, 400)
        }
        XCTAssertEqual(tool.displayDescription(for: [:]), "读取当前 HTML 文档")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(tool.executionCapability, .parallelReadOnly)
    }

    func testBlockReadToolExecuteLabelsTruncatesAndPages() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("page.html")
        try FormatTestSupport.write("<p>x</p>", to: file)

        let (store, access) = makeAccess(in: directory, kind: .html)
        XCTAssertTrue(store.open(file))

        let blocks = [
            DocumentBlock(index: 1, text: "First", level: 1, tag: "h1"),
            DocumentBlock(index: 2, text: "NoTag", level: nil, tag: nil),
            DocumentBlock(index: 3, text: String(repeating: "y", count: 600), level: nil, tag: "p"),
        ]
        let tool = BlockReadTool(
            name: "read_html_document",
            config: blockConfig,
            access: access,
            loader: { _ in blocks }
        )

        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("[1] (h1) First"), output)
        XCTAssertTrue(output.contains("[2] NoTag"), output)
        XCTAssertTrue(output.contains("[3] (p) " + String(repeating: "y", count: 500) + "…"), output)
        XCTAssertTrue(output.contains("- 文本块: 3"), output)

        // 分页 + 截断提示。
        let paged = try await tool.execute(arguments: arguments(["start_paragraph": 2, "max_paragraphs": 1]))
        XCTAssertTrue(paged.contains("[2] NoTag"), paged)
        XCTAssertFalse(paged.contains("[3]"), paged)
        XCTAssertTrue(paged.contains("已截断"), paged)
        XCTAssertTrue(paged.contains("start_paragraph=3"), paged)

        // 越界起始编号 → 空区间。
        let beyond = try await tool.execute(arguments: arguments(["start_paragraph": 99]))
        XCTAssertTrue(beyond.contains("- Showing: 4–3"), beyond)

        // 参数钳制。
        let clamped = try await tool.execute(arguments: arguments(["start_paragraph": 0, "max_paragraphs": 0]))
        XCTAssertTrue(clamped.contains("[1] (h1) First"), clamped)
    }

    func testBlockReadToolStopsWhenBudgetExhausted() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("page.html")
        try FormatTestSupport.write("<p>x</p>", to: file)

        let (store, access) = makeAccess(in: directory, kind: .html)
        XCTAssertTrue(store.open(file))

        // 200 个 600 字符的块远超 60_000 字符预算，必然中途 break。
        let blocks = makeBlocks(count: 200, textLength: 600)
        let tool = BlockReadTool(
            name: "read_html_document",
            config: blockConfig,
            access: access,
            loader: { _ in blocks }
        )

        let output = try await tool.execute(arguments: arguments(["max_paragraphs": 400]))
        let renderedLines = output.components(separatedBy: "\n").filter { $0.hasPrefix("[") }
        XCTAssertLessThan(renderedLines.count, 200)
        XCTAssertGreaterThan(renderedLines.count, 10)
        // 预算耗尽时静默 break：upper 已等于 blocks.count，不再追加截断提示。
        XCTAssertFalse(output.contains("已截断"), output)
        XCTAssertTrue(output.contains("- 文本块: 200"), output)
    }

    func testBlockReadToolPropagatesLoaderErrorAndNoDocument() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("page.html")
        try FormatTestSupport.write("<p>x</p>", to: file)

        let (store, access) = makeAccess(in: directory, kind: .html)
        let tool = BlockReadTool(
            name: "read_html_document",
            config: blockConfig,
            access: access,
            loader: { _ in throw HtmlError.malformedHTML("boom") }
        )

        do {
            _ = try await tool.execute(arguments: [:])
            XCTFail("没有文档时必须抛错")
        } catch {
            guard case FormatDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }

        XCTAssertTrue(store.open(file))
        do {
            _ = try await tool.execute(arguments: [:])
            XCTFail("loader 抛错必须向上传播")
        } catch {
            XCTAssertEqual(error as? HtmlError, .malformedHTML("boom"))
        }
    }

    // MARK: - BlockReplaceTool

    func testBlockReplaceToolMetadata() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = BlockReplaceTool(
            name: "replace_html_block",
            config: blockConfig,
            access: access,
            replacer: { _, _, _ in "" }
        )

        XCTAssertTrue(tool.description(for: .chinese).contains("read_html_document"))
        XCTAssertTrue(tool.description(for: .english).contains("read_html_document"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["required"] as? [String], ["index", "text"])
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            XCTAssertNotNil(properties["index"])
            XCTAssertNotNil(properties["text"])
        }
        XCTAssertEqual(tool.displayDescription(for: arguments(["index": 4])), "改写第 4 个文本块")
        XCTAssertEqual(tool.displayDescription(for: [:]), "改写第 0 个文本块")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testBlockReplaceToolExecuteMutatesThroughAccess() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("page.html")
        try FormatTestSupport.write("<p>old</p>", to: file)

        let (store, access) = makeAccess(in: directory, kind: .html)
        XCTAssertTrue(store.open(file))

        let tool = BlockReplaceTool(
            name: "replace_html_block",
            config: blockConfig,
            access: access,
            replacer: { url, index, text in
                try FormatTestSupport.write("<p>\(text)</p>", to: url)
                return "已改写第 \(index) 个文本块。"
            }
        )

        let message = try await tool.execute(arguments: arguments(["index": 2, "text": "new"]))
        XCTAssertTrue(message.contains("已改写第 2 个文本块。"), message)
        XCTAssertTrue(message.contains("原文已备份为"), message)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "<p>new</p>")
    }

    func testBlockReplaceToolRejectsInvalidArguments() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = BlockReplaceTool(
            name: "replace_html_block",
            config: blockConfig,
            access: access,
            replacer: { _, _, _ in "unused" }
        )

        for bad in [[String: Any](), ["index": 0, "text": "x"], ["index": -3, "text": "x"], ["index": "1", "text": "x"]] {
            do {
                _ = try await tool.execute(arguments: arguments(bad))
                XCTFail("非法 index 必须抛错：\(bad)")
            } catch {
                guard case FormatToolError.invalidIndex = error else {
                    return XCTFail("实际错误：\(error)")
                }
                XCTAssertEqual(
                    (error as? LocalizedError)?.errorDescription,
                    "参数无效：index 必须是大于等于 1 的整数。"
                )
            }
        }

        for bad in [["index": 1], ["index": 1, "text": 7]] {
            do {
                _ = try await tool.execute(arguments: arguments(bad))
                XCTFail("缺少字符串 text 必须抛错：\(bad)")
            } catch {
                guard case FormatToolError.missingArgument(let name) = error else {
                    return XCTFail("实际错误：\(error)")
                }
                XCTAssertEqual(name, "text")
            }
        }
    }

    func testBlockReplaceToolThrowsWithoutDocument() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)
        let tool = BlockReplaceTool(
            name: "replace_html_block",
            config: blockConfig,
            access: access,
            replacer: { _, _, _ in "unused" }
        )

        do {
            _ = try await tool.execute(arguments: arguments(["index": 1, "text": "x"]))
            XCTFail("没有文档时必须抛错")
        } catch {
            guard case FormatDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - FormatToolError

    func testFormatToolErrorDescriptions() {
        XCTAssertEqual(FormatToolError.missingArgument("text").errorDescription, "缺少参数：text")
        XCTAssertEqual(
            FormatToolError.invalidIndex.errorDescription,
            "参数无效：index 必须是大于等于 1 的整数。"
        )
    }
}
