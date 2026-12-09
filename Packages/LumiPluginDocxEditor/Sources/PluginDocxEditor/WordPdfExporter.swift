import AppKit
import CoreText
import Foundation

/// 把 Word 文档导出为 PDF：读取 docx 的富文本排版，用 CoreText 分页绘制。
///
/// 这是系统级的近似排版：字体、段落样式、表格与图片按 AppKit 的读取结果绘制，
/// 与 Word 的逐像素版式可能有差异，但足以留档、分享与在 Quill 里继续阅读。
enum WordPdfExporter {

    enum ExportError: LocalizedError {
        case unreadable
        case emptyDocument
        case cancelled
        case writeFailed(String)

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "无法读取 Word 文档的排版内容。"
            case .emptyDocument:
                return "文档没有可导出的内容。"
            case .cancelled:
                return "已取消导出。"
            case .writeFailed(let reason):
                return "PDF 写入失败：\(reason)"
            }
        }
    }

    private static let pageSize = CGSize(width: 612, height: 792)
    private static let margin: CGFloat = 72

    static func attributedDocument(at url: URL) throws -> NSAttributedString {
        do {
            return try NSAttributedString(
                url: url,
                options: [.documentType: NSAttributedString.DocumentType.officeOpenXML],
                documentAttributes: nil
            )
        } catch {
            throw ExportError.unreadable
        }
    }

    static func write(_ attributed: NSAttributedString, to url: URL) throws {
        guard attributed.length > 0 else { throw ExportError.emptyDocument }

        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard
            let consumer = CGDataConsumer(url: url as CFURL),
            let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
        else {
            throw ExportError.writeFailed("无法创建 PDF 上下文")
        }

        let framesetter = CTFramesetterCreateWithAttributedString(attributed as CFAttributedString)
        let contentSize = CGSize(width: pageSize.width - margin * 2, height: pageSize.height - margin * 2)
        let totalLength = (attributed.string as NSString).length
        var location = 0

        repeat {
            context.beginPDFPage(nil)
            context.saveGState()
            context.translateBy(x: 0, y: pageSize.height)
            context.scaleBy(x: 1, y: -1)

            let path = CGPath(
                rect: CGRect(x: margin, y: margin, width: contentSize.width, height: contentSize.height),
                transform: nil
            )
            let frame = CTFramesetterCreateFrame(
                framesetter,
                CFRange(location: location, length: 0),
                path,
                nil
            )
            CTFrameDraw(frame, context)

            context.restoreGState()
            context.endPDFPage()

            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.length > 0 else { break }
            location = visible.location + visible.length
        } while location < totalLength

        context.closePDF()
    }
}
