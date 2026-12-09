import CoreImage
import CoreVideo
import Vision

public enum BackgroundRemover {
    /// 用 Vision 的前景实例掩码抠出主体，其余变透明。识别不到主体时返回 nil。
    public static func removeBackground(from image: CIImage) -> CIImage? {
        guard let cgImage = ImageRendering.cgImage(from: image) else { return nil }

        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let observation = request.results?.first,
              !observation.allInstances.isEmpty,
              let maskBuffer = try? observation.generateScaledMaskForImage(
                forInstances: observation.allInstances,
                from: handler
              ) else {
            return nil
        }

        let source = CIImage(cgImage: cgImage)
        let mask = CIImage(cvPixelBuffer: maskBuffer)
        let clear = CIImage(color: CIColor.clear).cropped(to: source.extent)

        let filter = CIFilter(name: "CIBlendWithMask", parameters: [
            kCIInputImageKey: source,
            kCIInputBackgroundImageKey: clear,
            kCIInputMaskImageKey: mask
        ])
        return filter?.outputImage?.cropped(to: source.extent)
    }
}
