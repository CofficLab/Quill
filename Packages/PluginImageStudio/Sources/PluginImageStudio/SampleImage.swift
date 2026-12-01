import AppKit
import CoreImage

enum SampleImage {
    static func makeCIImage() -> CIImage {
        CIImage(cgImage: makeCGImage())
    }

    static func makeCGImage(width: Int = 1600, height: Int = 1000) -> CGImage {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!

        let w = CGFloat(width)
        let h = CGFloat(height)

        let skyColors = [
            NSColor(srgbRed: 0.30, green: 0.53, blue: 0.86, alpha: 1).cgColor,
            NSColor(srgbRed: 0.80, green: 0.90, blue: 0.98, alpha: 1).cgColor
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: skyColors, locations: [0, 1]) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: h),
                end: CGPoint(x: 0, y: h * 0.45),
                options: []
            )
        }

        context.setFillColor(NSColor(srgbRed: 1.0, green: 0.86, blue: 0.45, alpha: 0.95).cgColor)
        context.fillEllipse(in: CGRect(x: w * 0.70, y: h * 0.68, width: 140, height: 140))

        let farMountain = CGMutablePath()
        farMountain.move(to: CGPoint(x: 0, y: h * 0.42))
        farMountain.addLine(to: CGPoint(x: w * 0.22, y: h * 0.62))
        farMountain.addLine(to: CGPoint(x: w * 0.46, y: h * 0.44))
        farMountain.addLine(to: CGPoint(x: w * 0.70, y: h * 0.60))
        farMountain.addLine(to: CGPoint(x: w, y: h * 0.40))
        farMountain.addLine(to: CGPoint(x: w, y: 0))
        farMountain.addLine(to: CGPoint(x: 0, y: 0))
        farMountain.closeSubpath()
        context.addPath(farMountain)
        context.setFillColor(NSColor(srgbRed: 0.42, green: 0.55, blue: 0.62, alpha: 1).cgColor)
        context.fillPath()

        let nearMountain = CGMutablePath()
        nearMountain.move(to: CGPoint(x: 0, y: h * 0.28))
        nearMountain.addLine(to: CGPoint(x: w * 0.30, y: h * 0.46))
        nearMountain.addLine(to: CGPoint(x: w * 0.58, y: h * 0.30))
        nearMountain.addLine(to: CGPoint(x: w, y: h * 0.44))
        nearMountain.addLine(to: CGPoint(x: w, y: 0))
        nearMountain.addLine(to: CGPoint(x: 0, y: 0))
        nearMountain.closeSubpath()
        context.addPath(nearMountain)
        context.setFillColor(NSColor(srgbRed: 0.22, green: 0.36, blue: 0.32, alpha: 1).cgColor)
        context.fillPath()

        context.setFillColor(NSColor(srgbRed: 0.36, green: 0.55, blue: 0.28, alpha: 1).cgColor)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h * 0.18))

        let balloonRect = CGRect(x: w * 0.16, y: h * 0.30, width: w * 0.16, height: w * 0.19)
        context.setFillColor(NSColor(srgbRed: 0.86, green: 0.15, blue: 0.18, alpha: 1).cgColor)
        context.fillEllipse(in: balloonRect)
        context.setFillColor(NSColor(srgbRed: 1, green: 0.85, blue: 0.85, alpha: 0.55).cgColor)
        context.fillEllipse(in: CGRect(
            x: balloonRect.minX + balloonRect.width * 0.22,
            y: balloonRect.minY + balloonRect.height * 0.52,
            width: balloonRect.width * 0.22,
            height: balloonRect.height * 0.30
        ))

        context.setStrokeColor(NSColor(srgbRed: 0.25, green: 0.25, blue: 0.25, alpha: 0.8).cgColor)
        context.setLineWidth(3)
        context.move(to: CGPoint(x: balloonRect.midX, y: balloonRect.minY))
        context.addCurve(
            to: CGPoint(x: balloonRect.midX - 20, y: balloonRect.minY - h * 0.14),
            control1: CGPoint(x: balloonRect.midX + 30, y: balloonRect.minY - h * 0.06),
            control2: CGPoint(x: balloonRect.midX - 40, y: balloonRect.minY - h * 0.09)
        )
        context.strokePath()

        return context.makeImage()!
    }
}
