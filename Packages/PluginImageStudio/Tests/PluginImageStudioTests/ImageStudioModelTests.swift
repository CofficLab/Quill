import XCTest
@testable import PluginImageStudio

@MainActor
final class ImageStudioModelTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUp() async throws {
        try await super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuillModelTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDirectory)
        tempDirectory = nil
        try await super.tearDown()
    }

    private func makeModel() -> ImageStudioModel {
        ImageStudioModel(
            recentsFileURL: tempDirectory.appendingPathComponent("recents.json", isDirectory: false),
            exportDirectory: tempDirectory.appendingPathComponent("exports", isDirectory: true)
        )
    }

    func testSampleImageLoadsOnlyWhenRequested() {
        let model = makeModel()
        XCTAssertFalse(model.hasDocument, "启动阶段不应渲染示例图，避免拖慢内核装配")
        XCTAssertNil(model.preview)

        model.showSampleIfNeeded()
        XCTAssertTrue(model.hasDocument)
        XCTAssertEqual(model.editCount, 0)
        XCTAssertNotNil(model.preview)
        XCTAssertGreaterThan(model.pixelSize.width, 0)
        XCTAssertGreaterThan(model.pixelSize.height, 0)
    }

    func testApplyAccumulatesAndUndoRestores() throws {
        let model = makeModel()
        model.showSampleIfNeeded()

        try model.apply([.brightness(0.2)])
        XCTAssertEqual(model.editCount, 1)

        try model.apply([.contrast(0.2), .saturation(0.2)])
        XCTAssertEqual(model.editCount, 3)

        XCTAssertTrue(model.undo())
        XCTAssertEqual(model.editCount, 2)

        XCTAssertTrue(model.undo())
        XCTAssertTrue(model.undo())
        XCTAssertEqual(model.editCount, 0)
        XCTAssertFalse(model.undo())
    }

    func testResetClearsEditStack() throws {
        let model = makeModel()
        model.showSampleIfNeeded()
        try model.apply([.monochrome])
        XCTAssertTrue(model.reset())
        XCTAssertEqual(model.editCount, 0)
        XCTAssertTrue(model.stateSummary().contains("编辑栈：空"))
    }

    func testStateSummaryListsAppliedEdits() throws {
        let model = makeModel()
        model.showSampleIfNeeded()
        try model.apply([.temperature(0.3), .rotateClockwise])

        let summary = model.stateSummary()
        XCTAssertTrue(summary.contains("已应用编辑：2 步"))
        XCTAssertTrue(summary.contains("色温"))
        XCTAssertTrue(summary.contains("旋转"))
    }

    func testExportWritesPNGFile() throws {
        let model = makeModel()
        model.showSampleIfNeeded()
        try model.apply([.brightness(0.1)])

        let url = try model.makeExportURL()
        XCTAssertTrue(model.export(to: url))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(url.pathExtension, "png")
    }

    func testOpenUnreadableFileFailsGracefully() {
        let model = makeModel()
        model.showSampleIfNeeded()
        let bogus = tempDirectory.appendingPathComponent("missing.png")
        XCTAssertFalse(model.open(url: bogus))
        XCTAssertTrue(model.hasDocument)
    }
}
