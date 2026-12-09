import Foundation
import KitAgentTool
import XCTest

@testable import PluginImageStudio

/// 补齐 `Tools/ImageStudioTools.swift` 里 `remove_background` / `undo_edit` /
/// `reset_image` / `export_image` 四个工具的 `inputSchema(for:)`。
///
/// 这四个工具都不接受参数，schema 固定是「object + 空 properties + 空 required」，
/// 中英文两种 `LanguagePreference` 各走一遍。
@MainActor
final class ImageStudioToolsInputSchemaTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try ImageStudioTestSupport.makeDirectory("StudioToolSchema")
    }

    private func assertEmptyObjectSchema(
        _ schema: [String: Any],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(schema["type"] as? String, "object", file: file, line: line)
        XCTAssertEqual(schema.count, 3, "schema 只应有 type / properties / required", file: file, line: line)
        XCTAssertEqual(
            (schema["properties"] as? [String: Any])?.isEmpty, true,
            file: file, line: line
        )
        XCTAssertEqual(
            (schema["required"] as? [String])?.isEmpty, true,
            file: file, line: line
        )
    }

    func testRemoveBackgroundInputSchemaForEveryLanguage() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = RemoveBackgroundTool(model: ImageStudioTestSupport.makeModel(in: directory))

        XCTAssertEqual(LanguagePreference.allCases.count, 2, "中英文两个分支都要跑到")
        for language in LanguagePreference.allCases {
            assertEmptyObjectSchema(tool.inputSchema(for: language))
        }
    }

    func testUndoEditInputSchemaForEveryLanguage() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = UndoEditTool(model: ImageStudioTestSupport.makeModel(in: directory))

        for language in LanguagePreference.allCases {
            assertEmptyObjectSchema(tool.inputSchema(for: language))
        }
    }

    func testResetImageInputSchemaForEveryLanguage() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = ResetImageTool(model: ImageStudioTestSupport.makeModel(in: directory))

        for language in LanguagePreference.allCases {
            assertEmptyObjectSchema(tool.inputSchema(for: language))
        }
    }

    func testExportImageInputSchemaForEveryLanguage() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = ExportImageTool(model: ImageStudioTestSupport.makeModel(in: directory))

        for language in LanguagePreference.allCases {
            assertEmptyObjectSchema(tool.inputSchema(for: language))
        }
    }

    /// 四个无参工具的 schema 彼此完全一致，顺带确认没有哪一家漏了字段。
    func testParameterlessToolSchemasAreIdentical() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        let schemas: [[String: Any]] = [
            RemoveBackgroundTool(model: model).inputSchema(for: .chinese),
            UndoEditTool(model: model).inputSchema(for: .chinese),
            ResetImageTool(model: model).inputSchema(for: .chinese),
            ExportImageTool(model: model).inputSchema(for: .chinese),
        ]
        for schema in schemas {
            assertEmptyObjectSchema(schema)
        }
    }
}
