import Foundation

public enum DocxError: Error, LocalizedError, Equatable {
    case notADocx(String)
    case corruptArchive(String)
    case missingPart(String)
    case unsupportedZip64
    case unsupportedCompression(UInt16)
    case paragraphOutOfRange(index: Int, count: Int)
    case cannotDeleteLastParagraph
    case cannotDeleteSectionParagraph
    case serializationFailed

    public var errorDescription: String? {
        switch self {
        case .notADocx(let path):
            return "不是有效的 DOCX 文档：\(path)"
        case .corruptArchive(let detail):
            return "文档包已损坏：\(detail)"
        case .missingPart(let part):
            return "文档缺少必需部件：\(part)"
        case .unsupportedZip64:
            return "暂不支持 ZIP64 格式的文档包"
        case .unsupportedCompression(let method):
            return "不支持的 ZIP 压缩方法：\(method)"
        case .paragraphOutOfRange(let index, let count):
            return "段落序号 \(index) 超出范围（当前文档共 \(count) 段）"
        case .cannotDeleteLastParagraph:
            return "不能删除文档中的最后一个段落"
        case .cannotDeleteSectionParagraph:
            return "该段落带有节属性（分节/页面设置），不能直接删除"
        case .serializationFailed:
            return "文档内容序列化失败"
        }
    }
}
