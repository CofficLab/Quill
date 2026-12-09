import Foundation
import KitAgentTool
import XCTest

@testable import PluginImageStudio

/// 覆盖 `Tools/ImageStudioTools.swift` 六个工具的元数据、`EditImageTool.parse` 的全部分支，
/// 以及各工具 `execute` 的成功与失败路径。
@MainActor
final class ImageStudioToolsCoverageTests: XCTestCase {

    private func makeLoadedModel(in directory: URL) throws -> ImageStudioModel {
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))
        return model
    }

    // MARK: - StudioToolError

    func testStudioToolErrorDescription() {
        XCTAssertEqual(StudioToolError("boom").errorDescription, "boom")
    }

    // MARK: - get_image_state

    func testGetImageStateMetadata() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = GetImageStateTool(model: ImageStudioTestSupport.makeModel(in: directory))

        XCTAssertEqual(tool.name, "get_image_state")
        XCTAssertTrue(tool.description(for: .chinese).contains("平均颜色"))
        XCTAssertTrue(tool.description(for: .english).contains("average color"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["type"] as? String, "object")
            XCTAssertEqual((schema["properties"] as? [String: Any])?.isEmpty, true)
            XCTAssertEqual((schema["required"] as? [String])?.isEmpty, true)
        }
        XCTAssertEqual(tool.displayDescription(for: [:]), "查看当前图片状态")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(tool.executionCapability, .parallelReadOnly)
    }

    func testGetImageStateReportsEmptyAndLoadedState() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }

        let empty = ImageStudioTestSupport.makeModel(in: directory)
        let emptyOutput = try await GetImageStateTool(model: empty).execute(arguments: [:])
        XCTAssertEqual(emptyOutput, "当前没有打开任何图片。")

        let loaded = try makeLoadedModel(in: directory)
        let output = try await GetImageStateTool(model: loaded).execute(arguments: [:])
        XCTAssertTrue(output.contains("## 当前图片"), output)
        XCTAssertTrue(output.contains("- 名称：photo.png"), output)
        XCTAssertTrue(output.contains("- 尺寸：64×48"), output)
        XCTAssertTrue(output.contains("- 编辑栈：空（显示的是原图）"), output)
        XCTAssertTrue(output.contains("- 可撤销：否"), output)
        XCTAssertTrue(output.contains("- 平均颜色：R "), output)
    }

    // MARK: - edit_image

    func testEditImageMetadata() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = EditImageTool(model: ImageStudioTestSupport.makeModel(in: directory))

        XCTAssertEqual(tool.name, "edit_image")
        XCTAssertTrue(tool.description(for: .chinese).contains("rotate_clockwise"))
        XCTAssertTrue(tool.description(for: .english).contains("square_crop"))
        for language in LanguagePreference.allCases {
            let schema = tool.inputSchema(for: language)
            XCTAssertEqual(schema["required"] as? [String], ["operations"])
            let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
            let operations = try XCTUnwrap(properties["operations"] as? [String: Any])
            XCTAssertEqual(operations["type"] as? String, "array")
            let items = try XCTUnwrap(operations["items"] as? [String: Any])
            XCTAssertEqual(items["required"] as? [String], ["operation"])
            let itemProperties = try XCTUnwrap(items["properties"] as? [String: Any])
            let operation = try XCTUnwrap(itemProperties["operation"] as? [String: Any])
            XCTAssertEqual((operation["enum"] as? [String])?.count, 11)
        }
        XCTAssertEqual(tool.displayDescription(for: [:]), "调整图片")
        XCTAssertEqual(
            tool.displayDescription(for: ImageStudioTestSupport.arguments([
                "operations": [["operation": "brightness"], ["operation": "invert"]],
            ])),
            "调整图片（2 项操作）"
        )
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .low)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testEditImageParseRejectsBadPayloads() {
        func assertThrows(_ raw: Any?, _ message: String, line: UInt = #line) {
            XCTAssertThrowsError(try EditImageTool.parse(raw), line: line) { error in
                XCTAssertEqual((error as? StudioToolError)?.message, message, line: line)
            }
        }
        assertThrows(nil, "缺少 operations 参数。")
        assertThrows("brightness", "operations 必须是对象数组。")
        assertThrows(["brightness"], "operations 必须是对象数组。")
        assertThrows([[String: Any]](), "operations 不能为空。")
        assertThrows([["amount": 0.2]], "每一项都需要 operation 字段。")
        assertThrows([["operation": 3]], "每一项都需要 operation 字段。")
        assertThrows([["operation": "sharpen"]], "不支持的 operation：sharpen")
    }

    func testEditImageParseCoversEveryOperationAndDefault() throws {
        let edits = try EditImageTool.parse([
            ["operation": "brightness"],
            ["operation": "contrast"],
            ["operation": "saturation"],
            ["operation": "vibrance"],
            ["operation": "exposure"],
            ["operation": "temperature"],
            ["operation": "sepia"],
            ["operation": "rotate_clockwise"],
            ["operation": "square_crop"],
            ["operation": "monochrome"],
            ["operation": "invert"],
        ])
        XCTAssertEqual(edits, [
            .brightness(0.15),
            .contrast(0.15),
            .saturation(0.2),
            .vibrance(0.15),
            .exposure(0.25),
            .temperature(0.3),
            .sepia(0.8),
            .rotateClockwise,
            .squareCrop,
            .monochrome,
            .invert,
        ])
    }

    func testEditImageParseAcceptsEveryNumberFlavourAndClamps() throws {
        let edits = try EditImageTool.parse([
            ["operation": "brightness", "amount": 5.0],
            ["operation": "contrast", "amount": -5.0],
            ["operation": "saturation", "amount": 1],
            ["operation": "vibrance", "amount": NSNumber(value: 0.5)],
            ["operation": "exposure", "amount": "1.5"],
            ["operation": "temperature", "amount": "not-a-number"],
            ["operation": "sepia", "amount": 5.0],
            ["operation": "brightness", "amount": NSNumber(value: -0.25)],
        ])
        XCTAssertEqual(edits, [
            .brightness(1),
            .contrast(-1),
            .saturation(1),
            .vibrance(0.5),
            .exposure(1.5),
            .temperature(0.3),
            .sepia(1),
            .brightness(-0.25),
        ])

        let clampedExposure = try EditImageTool.parse([["operation": "exposure", "amount": 99]])
        XCTAssertEqual(clampedExposure, [.exposure(3)])
        let clampedNegativeExposure = try EditImageTool.parse([["operation": "exposure", "amount": -99]])
        XCTAssertEqual(clampedNegativeExposure, [.exposure(-3)])
        let clampedSepia = try EditImageTool.parse([["operation": "sepia", "amount": -1]])
        XCTAssertEqual(clampedSepia, [.sepia(0)])
    }

    func testEditImageExecuteAppliesAndReports() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = try makeLoadedModel(in: directory)
        let tool = EditImageTool(model: model)

        let message = try await tool.execute(arguments: ImageStudioTestSupport.arguments([
            "operations": [["operation": "brightness", "amount": 0.2], ["operation": "invert"]],
        ]))
        XCTAssertTrue(message.contains("已应用 2 项调整：亮度 +20%、反色。"), message)
        XCTAssertTrue(message.contains("当前共 2 步编辑。"), message)
        XCTAssertEqual(model.editCount, 2)
    }

    func testEditImageExecuteThrowsWithoutImage() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        do {
            _ = try await EditImageTool(model: model).execute(arguments: ImageStudioTestSupport.arguments([
                "operations": [["operation": "invert"]],
            ]))
            XCTFail("没有图片时必须抛错")
        } catch {
            guard case ImageStudioError.noImage = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - remove_background

    func testRemoveBackgroundMetadata() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let tool = RemoveBackgroundTool(model: ImageStudioTestSupport.makeModel(in: directory))

        XCTAssertEqual(tool.name, "remove_background")
        XCTAssertTrue(tool.description(for: .chinese).contains("透明底"))
        XCTAssertTrue(tool.description(for: .english).contains("transparent PNG"))
        XCTAssertEqual(tool.displayDescription(for: [:]), "去除图片背景")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .low)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)
    }

    func testRemoveBackgroundThrowsWithoutImage() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        do {
            _ = try await RemoveBackgroundTool(model: model).execute(arguments: [:])
            XCTFail("没有图片时必须抛错")
        } catch {
            XCTAssertEqual((error as? StudioToolError)?.message, "没有打开图片。")
        }
    }

    func testRemoveBackgroundFailsOnFlatImage() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        model.showSampleIfNeeded()

        do {
            _ = try await RemoveBackgroundTool(model: model).execute(arguments: [:])
            XCTFail("示例图里没有可抠出的前景主体，必须抛错")
        } catch {
            // 平面插画里 Vision 找不到前景实例掩码 → 工具把 statusMessage 抛出来。
            XCTAssertEqual((error as? StudioToolError)?.message, "没有识别到可以抠出的主体。")
        }
    }

    // MARK: - undo_edit

    func testUndoEditMetadataAndExecute() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = try makeLoadedModel(in: directory)
        let tool = UndoEditTool(model: model)

        XCTAssertEqual(tool.name, "undo_edit")
        XCTAssertTrue(tool.description(for: .chinese).contains("撤销"))
        XCTAssertTrue(tool.description(for: .english).contains("Undo"))
        XCTAssertEqual(tool.displayDescription(for: [:]), "撤销上一步")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .low)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)

        do {
            _ = try await tool.execute(arguments: [:])
            XCTFail("没有历史时必须抛错")
        } catch {
            XCTAssertEqual((error as? StudioToolError)?.message, "没有可撤销的操作。")
        }

        try model.apply([.brightness(0.2), .contrast(0.2)])
        let message = try await tool.execute(arguments: [:])
        XCTAssertEqual(message, "已撤销上一步，当前剩 1 步编辑。")
        XCTAssertEqual(model.editCount, 1)
    }

    // MARK: - reset_image

    func testResetImageMetadataAndExecute() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = try makeLoadedModel(in: directory)
        let tool = ResetImageTool(model: model)

        XCTAssertEqual(tool.name, "reset_image")
        XCTAssertTrue(tool.description(for: .chinese).contains("还原到原图"))
        XCTAssertTrue(tool.description(for: .english).contains("Restore the original image"))
        XCTAssertEqual(tool.displayDescription(for: [:]), "还原到原图")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .low)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)

        try model.apply([.monochrome])
        let message = try await tool.execute(arguments: [:])
        XCTAssertEqual(message, "已还原到原图，编辑栈已清空。")
        XCTAssertEqual(model.editCount, 0)
    }

    func testResetImageThrowsWithoutImage() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        do {
            _ = try await ResetImageTool(model: model).execute(arguments: [:])
            XCTFail("没有图片时必须抛错")
        } catch {
            XCTAssertEqual((error as? StudioToolError)?.message, "没有可还原的图片。")
        }
    }

    // MARK: - export_image

    func testExportImageMetadataAndExecute() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = try makeLoadedModel(in: directory)
        let tool = ExportImageTool(model: model)

        XCTAssertEqual(tool.name, "export_image")
        XCTAssertTrue(tool.description(for: .chinese).contains("PNG"))
        XCTAssertTrue(tool.description(for: .english).contains("PNG"))
        XCTAssertEqual(tool.displayDescription(for: [:]), "导出当前图片")
        XCTAssertEqual(tool.permissionRiskLevel(arguments: [:]), .low)
        XCTAssertEqual(tool.executionCapability, .serialSideEffect)

        let message = try await tool.execute(arguments: [:])
        XCTAssertTrue(message.hasPrefix("已导出 PNG："), message)
        let path = String(message.dropFirst("已导出 PNG：".count))
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
        XCTAssertTrue(path.hasSuffix(".png"))
    }

    func testExportImageThrowsWithoutImage() async throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioToolsCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        do {
            _ = try await ExportImageTool(model: model).execute(arguments: [:])
            XCTFail("没有图片时必须抛错")
        } catch {
            XCTAssertEqual((error as? StudioToolError)?.message, "没有可导出的图片。")
        }
    }
}
