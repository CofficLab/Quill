import Foundation

/// 一次参数化的像素编辑，是整个非破坏性编辑栈的最小单元。
public enum ImageEdit: Equatable, Sendable {
    case brightness(Double)
    case contrast(Double)
    case saturation(Double)
    case vibrance(Double)
    case exposure(Double)
    case temperature(Double)
    case rotateClockwise
    case squareCrop
    case monochrome
    case sepia(Double)
    case invert

    public var summary: String {
        switch self {
        case .brightness(let value): return "亮度 \(Self.percent(value))"
        case .contrast(let value): return "对比度 \(Self.percent(value))"
        case .saturation(let value): return "饱和度 \(Self.percent(value))"
        case .vibrance(let value): return "自然饱和度 \(Self.percent(value))"
        case .exposure(let value): return "曝光 \(String(format: "%+.2f", value)) EV"
        case .temperature(let value): return "色温 \(Self.percent(value))"
        case .rotateClockwise: return "旋转 90°"
        case .squareCrop: return "方形裁剪"
        case .monochrome: return "黑白"
        case .sepia: return "复古色调"
        case .invert: return "反色"
        }
    }

    private static func percent(_ value: Double) -> String {
        String(format: "%+.0f%%", value * 100)
    }
}
