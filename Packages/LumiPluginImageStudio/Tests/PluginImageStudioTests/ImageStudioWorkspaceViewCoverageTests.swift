import AppKit
import CoreImage
import SwiftUI
import XCTest

@testable import PluginImageStudio

/// 覆盖 `ImageStudioWorkspaceView.swift` 的渲染分支：空态、已载入预览、
/// 工具栏按钮的禁用态与 `CheckerboardBackground`。
///
/// 用 `NSHostingView` + `layoutSubtreeIfNeeded()` 无窗口渲染，只求触发 `body`；
/// 不触发 `openPanel()` / `savePanel()`（NSOpenPanel / NSSavePanel）。
@MainActor
final class ImageStudioWorkspaceViewCoverageTests: XCTestCase {

    private func render<V: View>(_ view: V, size: CGSize = CGSize(width: 720, height: 480)) {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        hosting.displayIfNeeded()
    }

    func testRendersEmptyState() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioViewCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)

        XCTAssertFalse(model.hasDocument)
        XCTAssertNil(model.preview)
        render(ImageStudioWorkspaceView(model: model))
    }

    func testRendersWithPreview() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioViewCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory)
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("photo.png")))
        XCTAssertNotNil(model.preview)

        render(ImageStudioWorkspaceView(model: model))
    }

    func testRendersWithSampleImageAndEdits() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioViewCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        model.showSampleIfNeeded()
        try model.apply([.brightness(0.2), .rotateClockwise])

        XCTAssertEqual(model.editCount, 2)
        render(ImageStudioWorkspaceView(model: model))
    }

    func testRendersStatusMessageAndDocumentName() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioViewCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = ImageStudioTestSupport.makeModel(in: directory)
        try ImageStudioTestSupport.writePNG(in: directory, name: "holiday.png")
        XCTAssertTrue(model.open(url: directory.appendingPathComponent("holiday.png")))

        XCTAssertEqual(model.documentName, "holiday.png")
        render(ImageStudioWorkspaceView(model: model))
    }

    func testCheckerboardBackgroundRenders() {
        render(CheckerboardBackground(), size: CGSize(width: 120, height: 120))
        render(CheckerboardBackground(), size: CGSize(width: 0, height: 0))
    }
}
