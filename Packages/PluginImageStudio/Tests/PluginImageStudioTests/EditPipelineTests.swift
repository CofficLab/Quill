import CoreGraphics
import CoreImage
import XCTest

@testable import PluginImageStudio

final class EditPipelineTests: XCTestCase {
    private func solidImage(
        red: CGFloat,
        green: CGFloat,
        blue: CGFloat,
        width: CGFloat = 10,
        height: CGFloat = 10
    ) -> CIImage {
        CIImage(color: CIColor(red: red, green: green, blue: blue))
            .cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
    }

    private func render(_ image: CIImage) -> [UInt8] {
        let extent = image.extent.integral
        let width = Int(extent.width)
        let height = Int(extent.height)
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let context = CIContext()
        data.withUnsafeMutableBytes { buffer in
            context.render(
                image,
                toBitmap: buffer.baseAddress!,
                rowBytes: width * 4,
                bounds: extent,
                format: .RGBA8,
                colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!
            )
        }
        return data
    }

    func testBrightnessIncreasesLuminance() {
        let base = solidImage(red: 0.5, green: 0.5, blue: 0.5)
        let output = EditPipeline.apply([.brightness(0.2)], to: base)
        let pixel = render(output)
        XCTAssertGreaterThan(pixel[0], 140)
    }

    func testMonochromeEqualizesChannels() {
        let base = solidImage(red: 0.9, green: 0.1, blue: 0.1)
        let output = EditPipeline.apply([.monochrome], to: base)
        let pixel = render(output)
        XCTAssertEqual(Double(pixel[0]), Double(pixel[1]), accuracy: 2)
        XCTAssertEqual(Double(pixel[1]), Double(pixel[2]), accuracy: 2)
    }

    func testRotateSwapsDimensions() {
        let base = solidImage(red: 0.5, green: 0.5, blue: 0.5, width: 10, height: 20)
        let output = EditPipeline.apply([.rotateClockwise], to: base)
        XCTAssertEqual(output.extent.width, 20)
        XCTAssertEqual(output.extent.height, 10)
    }

    func testSquareCropProducesSquareAtOrigin() {
        let base = solidImage(red: 0.5, green: 0.5, blue: 0.5, width: 20, height: 10)
        let output = EditPipeline.apply([.squareCrop], to: base)
        XCTAssertEqual(output.extent.width, 10)
        XCTAssertEqual(output.extent.height, 10)
        XCTAssertEqual(output.extent.origin, .zero)
    }

    func testEditStackAccumulates() {
        let base = solidImage(red: 0.4, green: 0.4, blue: 0.4)
        let once = EditPipeline.apply([.brightness(0.1)], to: base)
        let twice = EditPipeline.apply([.brightness(0.1), .brightness(0.1)], to: base)
        XCTAssertGreaterThan(render(twice)[0], render(once)[0])
    }

    func testTemperatureShiftsWarmth() {
        let base = solidImage(red: 0.5, green: 0.5, blue: 0.5)
        let warm = render(EditPipeline.apply([.temperature(0.5)], to: base))
        let cool = render(EditPipeline.apply([.temperature(-0.5)], to: base))
        let warmRatio = Double(warm[0]) - Double(warm[2])
        let coolRatio = Double(cool[0]) - Double(cool[2])
        XCTAssertGreaterThan(warmRatio, coolRatio)
    }

    func testEmptyEditStackKeepsExtent() {
        let base = solidImage(red: 0.5, green: 0.5, blue: 0.5, width: 12, height: 8)
        let output = EditPipeline.apply([], to: base)
        XCTAssertEqual(output.extent, base.extent)
    }
}
