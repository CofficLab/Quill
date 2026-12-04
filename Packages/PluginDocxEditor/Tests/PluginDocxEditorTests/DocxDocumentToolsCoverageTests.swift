import DocxKit
import Foundation
import KitAgentTool
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `DocxDocumentTools.swift` 四个工具的元数据与 `execute(arguments:)` 全部分支：
/// 分页钳制、截断、标签渲染、参数校验、越界与无文档。
@MainActor
final class DocxDocumentToolsCoverageTests: XCTestCase {

    private func makeFixture(
        in directory: URL,
        document: String = DocxTestSupport.plainDocumentXML,
        settings: String? = nil,
        name: String = "fixture.docx"
    ) throws -> (URL, DocxEditorModel, DocxDocumentAccess) {
        let url = try DocxTestSupport.writeDocx(
            in: directory,
            name: name,
            document: document,
            settings: settings
        )
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        XCTAssertTrue(model.open(url), "夹具必须能被打开")
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true)
        )
        return (url, model, access)
    }

    private func arguments(_ pairs: [String: Any]) -> [String: ToolArgument] {
        pairs.mapValues { ToolArgument($0) }
    }

    // MARK: - DocxReadDocumentTool

    func testReadToolMetadata() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxReadDocumentTool(access: access)

        XCTAssertEqual(tool.name, "read_word_document")
        XCTAssertTrue(tool.description(for: .chinese).contains("start_paragraph"))
        XCTAssertTrue(tool.description(for: .english).contains("start_paragraph"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            XCTAssertNotNil(properties["start_paragraph"])
            let maxParagraphs = try XCTUnwrap(properties["max_paragraphs"] as? [String: Any])
            XCTAssertEqual(maxParagraphs["maximum"] as? Int, 400)
            XCTAssertEqual((schema["required"] as? [String])?.isEmpty, true)
        }
        XCTAssertEqual(tool.displayDescription(for: [:]), "读取当前文档")
        XCTAssertEqual(tool.displayDescription(for: arguments(["start_paragraph": 3])), "读取当前文档（从第 3 段起）")
        XCTAssertEqual(tool.displayDescription(for: arguments(["start_paragraph": 1])), "读取当前文档")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(tool.executionCapability, .parallelReadOnly)
    }

    func testReadToolRendersEveryParagraphTag() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory, document: DocxTestSupport.richDocumentXML)
        let tool = DocxReadDocumentTool(access: access)

        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("(H1) 项目计划"), output)
        XCTAssertTrue(output.contains("(H2) 小节"), output)
        XCTAssertTrue(output.contains("(列表 L2) 列表项"), output)
        XCTAssertTrue(output.contains("(表格) 单元格"), output)
        XCTAssertTrue(output.contains("（空段落）"), output)
        XCTAssertTrue(output.contains("换行前 ↵ 换行后"), output)
        XCTAssertTrue(output.contains("本段已截断，共 600 字"), output)
        XCTAssertTrue(output.contains("### Outline"), output)
        XCTAssertTrue(output.contains("- [H1] 项目计划（第 1 段）"), output)
        XCTAssertTrue(output.contains("  - [H2] 小节（第 5 段）"), output)
        XCTAssertTrue(output.contains("- Track changes: off"), output)
    }

    func testReadToolPaginatesAndTruncates() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxReadDocumentTool(access: access)

        let paged = try await tool.execute(arguments: arguments(["start_paragraph": 2, "max_paragraphs": 1]))
        XCTAssertTrue(paged.contains("[2] 第二段"), paged)
        XCTAssertFalse(paged.contains("[3] 第三段"), paged)
        XCTAssertTrue(paged.contains("已截断"), paged)
        XCTAssertTrue(paged.contains("start_paragraph=3"), paged)

        let beyond = try await tool.execute(arguments: arguments(["start_paragraph": 99]))
        XCTAssertTrue(beyond.contains("- Showing: 4–3"), beyond)

        let clamped = try await tool.execute(arguments: arguments(["start_paragraph": -2, "max_paragraphs": 0]))
        XCTAssertTrue(clamped.contains("[1] 第一段"), clamped)
        XCTAssertFalse(clamped.contains("[2] 第二段"), clamped)

        let huge = try await tool.execute(arguments: arguments(["max_paragraphs": 9_999]))
        XCTAssertTrue(huge.contains("[3] 第三段"), huge)
        XCTAssertFalse(huge.contains("已截断"), huge)
    }

    func testReadToolStopsWhenBudgetExhausted() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let longParagraph = String(repeating: "字", count: 600)
        let paragraphs = Array(
            repeating: "<w:p><w:r><w:t>\(longParagraph)</w:t></w:r></w:p>",
            count: 200
        ).joined()
        let document = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
            <w:body>\(paragraphs)</w:body></w:document>
            """
        let (_, _, access) = try makeFixture(in: directory, document: document)
        let tool = DocxReadDocumentTool(access: access)

        let output = try await tool.execute(arguments: arguments(["max_paragraphs": 400]))
        let rendered = output.components(separatedBy: "\n").filter { $0.hasPrefix("[") }
        XCTAssertLessThan(rendered.count, 200)
        XCTAssertGreaterThan(rendered.count, 10)
        XCTAssertTrue(output.contains("已截断"), output)
    }

    func testReadToolReportsTrackChangesAndConvertedCopy() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(
            in: directory,
            settings: DocxTestSupport.settingsWithTrackChangesXML
        )
        let tool = DocxReadDocumentTool(access: access)

        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("- Track changes: on"), output)
        XCTAssertFalse(output.contains("Note: 原始文件是 .doc"), output)
    }

    func testReadToolShowsZeroWhenDocumentHasNoParagraphs() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let empty = """
            <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
            <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
            <w:body><w:sectPr/></w:body></w:document>
            """
        let (_, _, access) = try makeFixture(in: directory, document: empty)
        let tool = DocxReadDocumentTool(access: access)

        let output = try await tool.execute(arguments: [:])
        XCTAssertTrue(output.contains("- Paragraphs: 0"), output)
        XCTAssertTrue(output.contains("- Showing: 0"), output)
        XCTAssertFalse(output.contains("### Outline"), output)
    }

    func testReadToolFormatsDiskModifiedDate() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)

        let output = try await DocxReadDocumentTool(access: access).execute(arguments: [:])
        let modifiedLine = try XCTUnwrap(
            output.components(separatedBy: "\n").first { $0.hasPrefix("- Modified: ") }
        )
        let stamp = String(modifiedLine.dropFirst("- Modified: ".count))
        // 磁盘时间戳，格式固定，不依赖「当前时间」。
        XCTAssertNotNil(
            stamp.range(of: #"^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$"#, options: .regularExpression),
            stamp
        )
    }

    func testReadToolThrowsWithoutDocument() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true)
        )

        do {
            _ = try await DocxReadDocumentTool(access: access).execute(arguments: [:])
            XCTFail("没有文档时必须抛错")
        } catch {
            guard case DocxDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - DocxReplaceParagraphTool

    func testReplaceToolMetadata() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxReplaceParagraphTool(access: access)

        XCTAssertEqual(tool.name, "replace_paragraph_text")
        XCTAssertTrue(tool.description(for: .chinese).contains("insert_paragraph_after"))
        XCTAssertTrue(tool.description(for: .english).contains("Replace the text of one paragraph"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["required"] as? [String], ["index", "text"])
        }
        XCTAssertEqual(
            tool.displayDescription(for: arguments(["index": 2, "text": "abc"])),
            "改写第 2 段（3 字符）"
        )
        XCTAssertEqual(tool.displayDescription(for: [:]), "改写第 0 段（0 字符）")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertFalse(tool.requiresExplicitApproval(arguments: [:]))
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testReplaceToolClearsParagraphWithEmptyString() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access) = try makeFixture(in: directory)

        let message = try await DocxReplaceParagraphTool(access: access)
            .execute(arguments: arguments(["index": 1, "text": ""]))
        XCTAssertTrue(message.contains("已改写第 1 段（现 0 字符）。"), message)
        XCTAssertTrue(message.contains("原文已备份为"), message)
        XCTAssertEqual(try DocxDocument(contentsOf: url).paragraphs.map(\.text), ["", "第二段", "第三段"])
    }

    func testReplaceToolRejectsInvalidArgumentsAndRange() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxReplaceParagraphTool(access: access)

        for bad in [[String: Any](), ["index": "1", "text": "x"]] {
            do {
                _ = try await tool.execute(arguments: arguments(bad))
                XCTFail("缺少 index 必须抛错：\(bad)")
            } catch {
                guard case DocxDocumentAccess.AccessError.invalidArgument(let reason) = error else {
                    return XCTFail("实际错误：\(error)")
                }
                XCTAssertEqual(reason, "缺少 index")
            }
        }
        for bad in [["index": 1], ["index": 1, "text": 9]] {
            do {
                _ = try await tool.execute(arguments: arguments(bad))
                XCTFail("缺少 text 必须抛错：\(bad)")
            } catch {
                guard case DocxDocumentAccess.AccessError.invalidArgument(let reason) = error else {
                    return XCTFail("实际错误：\(error)")
                }
                XCTAssertEqual(reason, "缺少 text")
            }
        }
        for index in [0, -1, 4, 99] {
            do {
                _ = try await tool.execute(arguments: arguments(["index": index, "text": "x"]))
                XCTFail("越界编号必须抛错：\(index)")
            } catch {
                guard case DocxError.paragraphOutOfRange = error else {
                    return XCTFail("实际错误：\(error)")
                }
            }
        }
    }

    // MARK: - DocxInsertParagraphTool

    func testInsertToolMetadata() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxInsertParagraphTool(access: access)

        XCTAssertEqual(tool.name, "insert_paragraph_after")
        XCTAssertTrue(tool.description(for: .chinese).contains("style_id"))
        XCTAssertTrue(tool.description(for: .english).contains("style_id"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["required"] as? [String], ["index", "text"])
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            XCTAssertNotNil(properties["style_id"])
            let index = try XCTUnwrap(properties["index"] as? [String: Any])
            XCTAssertEqual(index["minimum"] as? Int, 0)
        }
        XCTAssertEqual(tool.displayDescription(for: arguments(["index": 0])), "在文档开头插入段落")
        XCTAssertEqual(tool.displayDescription(for: arguments(["index": 3])), "在第 3 段后插入段落")
        XCTAssertEqual(tool.displayDescription(for: [:]), "在文档开头插入段落")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertFalse(tool.requiresExplicitApproval(arguments: [:]))
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testInsertToolInsertsAfterParagraphAndAppliesStyle() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access) = try makeFixture(in: directory)

        let message = try await DocxInsertParagraphTool(access: access)
            .execute(arguments: arguments(["index": 2, "text": "新增", "style_id": "Heading1"]))
        XCTAssertTrue(message.contains("已在第 2 段之后插入新段落（2 字符）。"), message)

        let document = try DocxDocument(contentsOf: url)
        XCTAssertEqual(document.paragraphs.map(\.text), ["第一段", "第二段", "新增", "第三段"])
        // 已知问题（DocxKit）：新建节点序列化时不带 `w:` 前缀，落盘再读回后 styleID 丢失。
        // 这里只钉住当前真实行为，不改生产代码。
        XCTAssertNil(document.paragraphs[2].styleID)
        let xml = String(
            decoding: try XCTUnwrap(
                OpcArchive(data: Data(contentsOf: url)).data(for: "word/document.xml")
            ),
            as: UTF8.self
        )
        XCTAssertTrue(xml.contains("pStyle val='Heading1'"), xml)
    }

    func testInsertToolIgnoresBlankStyleID() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access) = try makeFixture(in: directory)

        _ = try await DocxInsertParagraphTool(access: access)
            .execute(arguments: arguments(["index": 0, "text": "开头", "style_id": "   "]))
        let document = try DocxDocument(contentsOf: url)
        XCTAssertEqual(document.paragraphs.map(\.text), ["开头", "第一段", "第二段", "第三段"])
        XCTAssertNil(document.paragraphs[0].styleID)
    }

    func testInsertToolRejectsInvalidArgumentsAndRange() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxInsertParagraphTool(access: access)

        do {
            _ = try await tool.execute(arguments: arguments(["text": "x"]))
            XCTFail("缺少 index 必须抛错")
        } catch {
            guard case DocxDocumentAccess.AccessError.invalidArgument(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "缺少 index")
        }
        do {
            _ = try await tool.execute(arguments: arguments(["index": 1]))
            XCTFail("缺少 text 必须抛错")
        } catch {
            guard case DocxDocumentAccess.AccessError.invalidArgument(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "缺少 text")
        }
        for index in [-1, 4, 99] {
            do {
                _ = try await tool.execute(arguments: arguments(["index": index, "text": "x"]))
                XCTFail("越界编号必须抛错：\(index)")
            } catch {
                guard case DocxError.paragraphOutOfRange = error else {
                    return XCTFail("实际错误：\(error)")
                }
            }
        }
    }

    // MARK: - DocxDeleteParagraphTool

    func testDeleteToolMetadata() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxDeleteParagraphTool(access: access)

        XCTAssertEqual(tool.name, "delete_paragraph")
        XCTAssertTrue(tool.description(for: .chinese).contains("replace_paragraph_text"))
        XCTAssertTrue(
            tool.description(for: .english)
                .contains("The last paragraph of the document cannot be deleted")
        )
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["required"] as? [String], ["index"])
        }
        XCTAssertEqual(tool.displayDescription(for: arguments(["index": 2])), "删除第 2 段")
        XCTAssertEqual(tool.displayDescription(for: [:]), "删除第 0 段")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertFalse(tool.requiresExplicitApproval(arguments: [:]))
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testDeleteToolRejectsInvalidArgumentsAndRange() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access) = try makeFixture(in: directory)
        let tool = DocxDeleteParagraphTool(access: access)

        do {
            _ = try await tool.execute(arguments: arguments([:]))
            XCTFail("缺少 index 必须抛错")
        } catch {
            guard case DocxDocumentAccess.AccessError.invalidArgument(let reason) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(reason, "缺少 index")
        }
        for index in [0, -1, 4, 99] {
            do {
                _ = try await tool.execute(arguments: arguments(["index": index]))
                XCTFail("越界编号必须抛错：\(index)")
            } catch {
                guard case DocxError.paragraphOutOfRange = error else {
                    return XCTFail("实际错误：\(error)")
                }
            }
        }
    }

    func testDeleteToolMessageAndBackup() async throws {
        let directory = try DocxTestSupport.makeDirectory("DocxToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access) = try makeFixture(in: directory)

        let message = try await DocxDeleteParagraphTool(access: access)
            .execute(arguments: arguments(["index": 2]))
        XCTAssertTrue(message.contains("已删除第 2 段。"), message)
        XCTAssertTrue(message.contains("原文已备份为"), message)
        XCTAssertEqual(try DocxDocument(contentsOf: url).paragraphs.map(\.text), ["第一段", "第三段"])
    }
}
