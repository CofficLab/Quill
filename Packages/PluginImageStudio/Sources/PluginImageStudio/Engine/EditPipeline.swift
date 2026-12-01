import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO

/// 把编辑栈依次套在输入图像上，不写回原图。
public enum EditPipeline {
    public static func apply(_ edits: [ImageEdit], to input: CIImage) -> CIImage {
        edits.reduce(input) { image, edit in
            apply(edit, to: image)
        }
    }

    static func apply(_ edit: ImageEdit, to image: CIImage) -> CIImage {
        switch edit {
        case .brightness(let amount):
            let filter = CIFilter.colorControls()
            filter.inputImage = image
            filter.brightness = Float(amount)
            return filter.outputImage ?? image

        case .contrast(let amount):
            let filter = CIFilter.colorControls()
            filter.inputImage = image
            filter.contrast = Float(1 + amount)
            return filter.outputImage ?? image

        case .saturation(let amount):
            let filter = CIFilter.colorControls()
            filter.inputImage = image
            filter.saturation = Float(max(0, 1 + amount))
            return filter.outputImage ?? image

        case .vibrance(let amount):
            let filter = CIFilter.vibrance()
            filter.inputImage = image
            filter.amount = Float(amount)
            return filter.outputImage ?? image

        case .exposure(let value):
            let filter = CIFilter.exposureAdjust()
            filter.inputImage = image
            filter.ev = Float(value)
            return filter.outputImage ?? image

        case .temperature(let amount):
            let filter = CIFilter.temperatureAndTint()
            filter.inputImage = image
            filter.neutral = CIVector(x: 6500, y: 0)
            filter.targetNeutral = CIVector(x: 6500 - amount * 3000, y: 0)
            return filter.outputImage ?? image

        case .rotateClockwise:
            return normalize(image.oriented(.right))

        case .squareCrop:
            let extent = image.extent
            let side = min(extent.width, extent.height)
            let rect = CGRect(
                x: extent.midX - side / 2,
                y: extent.midY - side / 2,
                width: side,
                height: side
            )
            return normalize(image.cropped(to: rect))

        case .monochrome:
            let filter = CIFilter.colorMonochrome()
            filter.inputImage = image
            filter.color = CIColor(red: 0.62, green: 0.62, blue: 0.62)
            filter.intensity = 1
            return filter.outputImage ?? image

        case .sepia(let amount):
            let filter = CIFilter.sepiaTone()
            filter.inputImage = image
            filter.intensity = Float(max(0, min(1, amount)))
            return filter.outputImage ?? image

        case .invert:
            let filter = CIFilter.colorInvert()
            filter.inputImage = image
            return filter.outputImage ?? image
        }
    }

    private static func normalize(_ image: CIImage) -> CIImage {
        let extent = image.extent
        guard extent.isInfinite == false, extent.origin != .zero else { return image }
        return image.transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
    }
}
