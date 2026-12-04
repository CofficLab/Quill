import AppKit
import CoreImage
import Foundation
import KitAgentTool
import XCTest

@testable import PluginImageStudio

/// 新增测试共用的夹具：临时目录、真实 PNG 文件、纯色 CIImage 与像素读取。
enum ImageStudioTestSupport {

    static func makeDirectory(_ label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func solidImage(
        red: CGFloat,
        green: CGFloat,
        blue: CGFloat,
        width: CGFloat = 10,
        height: CGFloat = 10
    ) -> CIImage {
        CIImage(color: CIColor(red: red, green: green, blue: blue))
            .cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
    }

    /// 把 CIImage 渲染成 RGBA8 像素数组（长度 = 宽 × 高 × 4）。
    static func render(_ image: CIImage) -> [UInt8] {
        let extent = image.extent.integral
        let width = Int(extent.width)
        let height = Int(extent.height)
        guard width > 0, height > 0 else { return [] }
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

    /// 写一份真实可读的 PNG（走产品自己的 `ImageRendering.writePNG`）。
    @discardableResult
    static func writePNG(
        in directory: URL,
        name: String = "photo.png",
        width: Int = 64,
        height: Int = 48
    ) throws -> URL {
        let url = directory.appendingPathComponent(name)
        let image = CIImage(cgImage: SampleImage.makeCGImage(width: width, height: height))
        guard ImageRendering.writePNG(image, to: url) else {
            throw NSError(domain: "ImageStudioTestSupport", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "无法写出夹具 PNG",
            ])
        }
        return url
    }

    @MainActor
    static func makeModel(
        in directory: URL,
        recentsFileURL: URL? = nil
    ) -> ImageStudioModel {
        ImageStudioModel(
            recentsFileURL: recentsFileURL,
            exportDirectory: directory.appendingPathComponent("exports", isDirectory: true)
        )
    }

    static func arguments(_ pairs: [String: Any]) -> [String: ToolArgument] {
        pairs.mapValues { ToolArgument($0) }
    }
}
