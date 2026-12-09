import Foundation

public enum OdtError: Error, LocalizedError, Equatable {
    case unreadable(String)
    case missingContent
    case malformedXML(String)
    case noTextBody
    case paragraphOutOfRange(Int)
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "无法读取 ODT 文档：\(reason)"
        case .missingContent:
            return "ODT 压缩包中缺少 content.xml，不是有效的 OpenDocument 文本。"
        case .malformedXML(let reason):
            return "ODT 的 XML 结构无法解析：\(reason)"
        case .noTextBody:
            return "ODT 文档中没有找到正文（office:text）。"
        case .paragraphOutOfRange(let index):
            return "段落编号 \(index) 超出范围。"
        case .saveFailed(let reason):
            return "写入失败：\(reason)"
        }
    }
}
