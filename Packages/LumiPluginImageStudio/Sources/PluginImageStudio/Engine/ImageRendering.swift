import AppKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers

public enum ImageRendering {
    public static func preview(from image: CIImage, maxDimension: CGFloat = 2400) -> NSImage? {
        let extent = image.extent
        guard extent.isInfinite == false, extent.width > 0, extent.height > 0 else { return nil }

        let longest = max(extent.width, extent.height)
        let scale = longest > maxDimension ? maxDimension / longest : 1
        let target = scale < 1
            ? image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            : image

        guard let cgImage = cgImage(from: target) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    public static func cgImage(from image: CIImage) -> CGImage? {
        let context = CIContext()
        return context.createCGImage(image, from: image.extent)
    }

    public static func writePNG(_ image: CIImage, to url: URL) -> Bool {
        guard let cgImage = cgImage(from: image),
              let destination = CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
              ) else {
            return false
        }
        CGImageDestinationAddImage(destination, cgImage, nil)
        return CGImageDestinationFinalize(destination)
    }
}
