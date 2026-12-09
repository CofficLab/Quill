import AppKit
import CoreImage
import Foundation
import XCTest

@testable import PluginImageStudio

/// 覆盖 `ImageStudioModel.swift` 现有测试没碰到的分支：错误文案、空编辑栈、
/// 无图状态下的各个失败路径、导出失败、历史上限与最近列表持久化。
@MainActor
final class ImageStudioModelCoverageTests: XCTestCase {

    func testErrorDescriptionsAndRecentIdentity() {
        XCTAssertEqual(ImageStudioError.noImage.errorDescription, "当前没有打开任何图片。")
        XCTAssertEqual(
            ImageStudioError.unreadableImage(URL(fileURLWithPath: "/tmp/a.png")).errorDescription,
            "无法读取图片：a.png"
        )
        XCTAssertEqual(ImageStudioError.exportFailed.errorDescription, "导出失败。")

        let recent = ImageStudioRecent(
            url: URL(fileURLWithPath: "/tmp/a.png"),
            name: "a.png",
            openedAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertEqual(recent.id, "/tmp/a.png")
    }

    func testApplyRejectsEmptyStackAndMissingImage() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }

        let empty = ImageStudioTestSupport.makeModel(in: directory)
        XCTAssertThrowsError(try empty.apply([.invert])) { error in
            guard case ImageStudioError.noImage = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
        XCTAssertNil(empty.flattenedImage())

        let loaded = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(loaded.open(url: directory.appendingPathComponent("photo.png")))
        XCTAssertEqual(try loaded.apply([]), "没有需要应用的调整。")
        XCTAssertEqual(loaded.editCount, 0)
    }

    func testUndoAndResetAndRemoveBackgroundWithoutImage() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        XCTAssertFalse(model.undo())
        XCTAssertEqual(model.statusMessage, "没有可撤销的操作。")
        XCTAssertFalse(model.reset())
        XCTAssertEqual(model.statusMessage, "没有可还原的图片。")
        XCTAssertFalse(model.removeBackground())
        XCTAssertEqual(model.statusMessage, "没有打开图片。")
        XCTAssertFalse(model.export(to: directory.appendingPathComponent("x.png")))
        XCTAssertEqual(model.statusMessage, "没有可导出的图片。")
        XCTAssertEqual(model.stateSummary(), "当前没有打开任何图片。")
    }

    func testShowSampleIsNoOpWhenDocumentIsOpen() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))

        model.showSampleIfNeeded()
        XCTAssertEqual(model.documentName, "photo.png", "已有文档时不应被示例图覆盖")
    }

    func testOpenRecordsRecentAndUpdatesStatus() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        let url = try ImageStudioTestSupport.writePNG(in: directory, name: "holiday.png")

        XCTAssertTrue(model.open(url: url))
        XCTAssertEqual(model.documentName, "holiday.png")
        XCTAssertTrue(model.hasDocument)
        XCTAssertEqual(model.statusMessage, "已打开 holiday.png")
        XCTAssertEqual(model.recents.count, 1)
        XCTAssertEqual(model.recents.first?.name, "holiday.png")
        XCTAssertEqual(model.recents.first?.url, url)
    }

    func testOpenUnreadableFileKeepsPreviousDocument() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))

        let broken = directory.appendingPathComponent("broken.png")
        try Data("not an image".utf8).write(to: broken)
        XCTAssertFalse(model.open(url: broken))
        XCTAssertEqual(model.statusMessage, "无法读取图片：broken.png")
        XCTAssertEqual(model.documentName, "photo.png")
        XCTAssertEqual(model.recents.count, 1)
    }

    func testExportFailureIsReported() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))

        // 父目录不存在 → CGImageDestination 创建失败。
        let bad = directory.appendingPathComponent("missing/out.png")
        XCTAssertFalse(model.export(to: bad))
        XCTAssertEqual(model.statusMessage, "导出失败。")
    }

    func testMakeExportURLCreatesDirectoryAndUsesTimestamp() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let exports = directory.appendingPathComponent("nested/exports", isDirectory: true)
        let model = ImageStudioModel(recentsFileURL: nil, exportDirectory: exports)

        let url = try model.makeExportURL()
        XCTAssertTrue(FileManager.default.fileExists(atPath: exports.path))
        XCTAssertEqual(url.pathExtension, "png")
        XCTAssertTrue(url.lastPathComponent.hasPrefix("Quill-"))
        XCTAssertNotNil(
            url.deletingPathExtension().lastPathComponent.range(
                of: #"^Quill-\d{8}-\d{6}$"#, options: .regularExpression
            ),
            url.lastPathComponent
        )
    }

    func testStateSummaryListsEditStackAfterApply() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))

        try model.apply([.brightness(0.5), .exposure(-1.25), .sepia(0.5)])
        let summary = model.stateSummary()
        XCTAssertTrue(summary.contains("- 已应用编辑：3 步"), summary)
        XCTAssertTrue(summary.contains("  1. 亮度 +50%"), summary)
        XCTAssertTrue(summary.contains("  2. 曝光 -1.25 EV"), summary)
        XCTAssertTrue(summary.contains("  3. 复古色调"), summary)
        XCTAssertTrue(summary.contains("- 可撤销：是"), summary)
    }

    func testHistoryIsCappedAtFifty() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))

        for _ in 0..<60 {
            try model.apply([.brightness(0.01)])
        }
        XCTAssertEqual(model.editCount, 60)

        var undone = 0
        while model.undo() {
            undone += 1
            if undone > 100 { break }
        }
        XCTAssertEqual(undone, 50, "历史栈应被裁剪到 50 条")
        XCTAssertEqual(model.editCount, 10)
    }

    // MARK: - Recents

    func testRecentsPersistDedupeAndCapAtTwenty() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let recentsFile = directory.appendingPathComponent("state/recent-images.json")

        let model = ImageStudioTestSupport.makeModel(in: directory, recentsFileURL: recentsFile)
        var urls: [URL] = []
        for index in 1...25 {
            let url = try ImageStudioTestSupport.writePNG(in: directory, name: "img-\(index).png")
            urls.append(url)
            XCTAssertTrue(model.open(url: url))
        }
        XCTAssertEqual(model.recents.count, 20)
        XCTAssertEqual(model.recents.first?.url, urls.last)

        // 重复打开同一个文件只保留一条，并顶到最前。
        XCTAssertTrue(model.open(url: urls[5]))
        XCTAssertEqual(model.recents.count, 20)
        XCTAssertEqual(model.recents.first?.url, urls[5])

        let reloaded = ImageStudioTestSupport.makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertEqual(reloaded.recents.count, 20)
        XCTAssertEqual(reloaded.recents.first?.url, urls[5])
    }

    func testRecentsIgnoreCorruptJSON() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let recentsFile = directory.appendingPathComponent("recent-images.json")
        try Data("{ not json".utf8).write(to: recentsFile)

        let model = ImageStudioTestSupport.makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertTrue(model.recents.isEmpty)
    }

    func testRecentsStayInMemoryWithoutFileURL() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory, recentsFileURL: nil)

        let url = try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: url))
        XCTAssertEqual(model.recents.count, 1)
    }
}
