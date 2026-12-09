import AppKit
import CoreImage
import Foundation
import XCTest

@testable import PluginImageStudio

/// 覆盖 `Engine/` 下现有测试没碰到的分支：剩余的 `ImageEdit` 滤镜、`normalize` 的两条路径、
/// `ImageRendering` 的失败与缩放分支、`ImageStatistics` 与 `BackgroundRemover`。
final class ImageStudioEngineCoverageTests: XCTestCase {

    private func solid(
        _ red: CGFloat = 0.5,
        _ green: CGFloat = 0.5,
        _ blue: CGFloat = 0.5,
        width: CGFloat = 10,
        height: CGFloat = 10
    ) -> CIImage {
        ImageStudioTestSupport.solidImage(
            red: red, green: green, blue: blue, width: width, height: height
        )
    }

    // MARK: - EditPipeline 剩余滤镜

    func testContrastChangesPixels() {
        let base = solid(0.6, 0.6, 0.6)
        let original = ImageStudioTestSupport.render(base)
        let output = ImageStudioTestSupport.render(EditPipeline.apply([.contrast(0.5)], to: base))
        XCTAssertEqual(output.count, original.count)
        XCTAssertNotEqual(output[0], original[0], "对比度必须改变像素")
    }

    func testSaturationDesaturatesTowardsGrey() {
        let base = solid(0.9, 0.1, 0.1)
        let saturated = ImageStudioTestSupport.render(EditPipeline.apply([.saturation(1)], to: base))
        let desaturated = ImageStudioTestSupport.render(EditPipeline.apply([.saturation(-1)], to: base))
        let saturatedSpread = Int(saturated[0]) - Int(saturated[2])
        let desaturatedSpread = abs(Int(desaturated[0]) - Int(desaturated[2]))
        XCTAssertGreaterThan(saturatedSpread, desaturatedSpread)
    }

    func testVibranceAndExposureChangePixels() {
        let base = solid(0.8, 0.3, 0.3)
        let vibrance = ImageStudioTestSupport.render(EditPipeline.apply([.vibrance(1)], to: base))
        let exposure = ImageStudioTestSupport.render(EditPipeline.apply([.exposure(2)], to: base))
        XCTAssertEqual(vibrance.count, 400)
        XCTAssertGreaterThan(exposure[0], 200)
    }

    func testSepiaAndInvertChangePixels() {
        let base = solid(0.5, 0.5, 0.5)
        let original = ImageStudioTestSupport.render(base)
        let sepia = ImageStudioTestSupport.render(EditPipeline.apply([.sepia(1)], to: base))
        let invert = ImageStudioTestSupport.render(EditPipeline.apply([.invert], to: base))
        XCTAssertGreaterThan(Int(sepia[0]), Int(sepia[2]), "复古色调应偏暖")
        XCTAssertNotEqual(invert[0], original[0], "反色必须改变像素")
        XCTAssertEqual(invert.count, original.count)
    }

    func testSepiaClampsOutOfRangeIntensity() {
        let base = solid(0.5, 0.5, 0.5)
        let low = ImageStudioTestSupport.render(EditPipeline.apply([.sepia(-3)], to: base))
        let none = ImageStudioTestSupport.render(EditPipeline.apply([.sepia(0)], to: base))
        XCTAssertEqual(low, none)
    }

    func testNormalizeKeepsOriginZeroCroppedImage() {
        let base = solid(width: 20, height: 10)
        let output = EditPipeline.apply([.squareCrop], to: base)
        XCTAssertEqual(output.extent.origin, .zero, "原点已在 0,0 时不应再平移")
    }

    func testNormalizeTranslatesOffsetImage() {
        let base = solid(width: 20, height: 10)
        let shifted = base.transformed(by: CGAffineTransform(translationX: 30, y: 40))
        let output = EditPipeline.apply([.squareCrop], to: shifted)
        XCTAssertEqual(output.extent.origin, .zero)
        XCTAssertEqual(output.extent.width, 10)
        XCTAssertEqual(output.extent.height, 10)
    }

    func testEditSummaryCoversEveryCase() {
        XCTAssertEqual(ImageEdit.brightness(0.15).summary, "亮度 +15%")
        XCTAssertEqual(ImageEdit.contrast(-0.2).summary, "对比度 -20%")
        XCTAssertEqual(ImageEdit.saturation(0.2).summary, "饱和度 +20%")
        XCTAssertEqual(ImageEdit.vibrance(0.15).summary, "自然饱和度 +15%")
        XCTAssertEqual(ImageEdit.exposure(-1.25).summary, "曝光 -1.25 EV")
        XCTAssertEqual(ImageEdit.temperature(0.3).summary, "色温 +30%")
        XCTAssertEqual(ImageEdit.rotateClockwise.summary, "旋转 90°")
        XCTAssertEqual(ImageEdit.squareCrop.summary, "方形裁剪")
        XCTAssertEqual(ImageEdit.monochrome.summary, "黑白")
        XCTAssertEqual(ImageEdit.sepia(0.8).summary, "复古色调")
        XCTAssertEqual(ImageEdit.invert.summary, "反色")
    }

    // MARK: - ImageRendering

    func testPreviewRejectsInfiniteExtent() {
        let infinite = CIImage(color: CIColor(red: 1, green: 0, blue: 0))
        XCTAssertNil(ImageRendering.preview(from: infinite))
    }

    func testPreviewScalesDownLargeImages() throws {
        let base = solid(width: 400, height: 200)
        let preview = try XCTUnwrap(ImageRendering.preview(from: base, maxDimension: 100))
        XCTAssertEqual(preview.size.width, 100)
        XCTAssertEqual(preview.size.height, 50)
    }

    func testPreviewKeepsSmallImagesUnscaled() throws {
        let base = solid(width: 40, height: 20)
        let preview = try XCTUnwrap(ImageRendering.preview(from: base, maxDimension: 100))
        XCTAssertEqual(preview.size.width, 40)
        XCTAssertEqual(preview.size.height, 20)
    }

    func testWritePNGFailsForUncreatableDestination() throws {
        let directory = try ImageStudioTestSupport.makeDirectory("StudioEngineCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }

        let bad = directory.appendingPathComponent("missing/out.png")
        XCTAssertFalse(ImageRendering.writePNG(solid(), to: bad))
    }

    func testCGImageRendersFiniteImage() throws {
        let cgImage = try XCTUnwrap(ImageRendering.cgImage(from: solid(width: 12, height: 8)))
        XCTAssertEqual(cgImage.width, 12)
        XCTAssertEqual(cgImage.height, 8)
    }

    // MARK: - ImageStatistics

    func testAverageColorOfSolidImage() throws {
        let base = solid(1, 0, 0, width: 8, height: 8)
        let color = try XCTUnwrap(ImageStatistics.averageColor(of: base))
        XCTAssertEqual(color.red, 1, accuracy: 0.02)
        XCTAssertEqual(color.green, 0, accuracy: 0.02)
        XCTAssertEqual(color.blue, 0, accuracy: 0.02)
    }

    // MARK: - BackgroundRemover

    func testRemoveBackgroundReturnsNilForFlatImage() {
        let base = solid(0.2, 0.4, 0.6, width: 32, height: 32)
        XCTAssertNil(BackgroundRemover.removeBackground(from: base))
    }

    func testRemoveBackgroundReturnsNilForSampleImage() {
        let sample = SampleImage.makeCIImage()
        XCTAssertNil(BackgroundRemover.removeBackground(from: sample))
    }
}
