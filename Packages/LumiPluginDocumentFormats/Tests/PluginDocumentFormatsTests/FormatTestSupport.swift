import AppKit
import CoreGraphics
import Foundation

/// 新增测试共用的夹具构造器：全部在 `FileManager.default.temporaryDirectory` 下建
/// UUID 子目录，不依赖网络、用户目录或真实窗口。
enum FormatTestSupport {

    // MARK: - Directories

    static func makeTemporaryDirectory(_ label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func write(_ contents: String, to url: URL) throws {
        try Data(contents.utf8).write(to: url, options: .atomic)
    }

    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }

    // MARK: - ODT

    /// 扁平 `.fodt` 正文：与 KitOdt 既有测试用同一份 content.xml 结构。
    static let odtContentXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <office:document-content \
        xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" \
        xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" \
        office:version="1.3">
          <office:body>
            <office:text>
              <text:h text:outline-level="1" text:style-name="Heading_20_1">Title</text:h>
              <text:p text:style-name="Standard">Hello <text:span>world</text:span><text:s text:c="2"/>end</text:p>
              <text:list><text:list-item><text:p>Item one</text:p></text:list-item></text:list>
            </office:text>
          </office:body>
        </office:document-content>
        """

    // MARK: - HTML

    static let html = """
        <!DOCTYPE html>
        <html><head><title>T</title><style>p{color:red}</style></head>
        <body>
          <h1>Title</h1>
          <p class="lead" id="p1">Hello <strong>world</strong> &amp; all</p>
          <ul><li>One</li><li>Two</li></ul>
          <script>alert(1)</script>
        </body></html>
        """

    /// 覆盖全部 blockTags / skipTags 以及嵌套结构的 HTML。
    static let richHTML = """
        <!DOCTYPE html>
        <html><head><title>Rich</title></head>
        <body>
          <div class="wrap"><p class="x" id="y">  spaced   text  </p></div>
          <table><tr><th>Head</th><td>Cell</td></tr></table>
          <dl><dt>Term</dt><dd>Def</dd></dl>
          <blockquote>Quote</blockquote>
          <figure><figcaption>Caption</figcaption></figure>
          <pre>  line1
        line2  </pre>
          <h2>Two</h2>
          <h6>Six</h6>
          <noscript>NS</noscript>
          <template>TP</template>
          <svg><text>SV</text></svg>
        </body></html>
        """

    // MARK: - RTF

    static let rtf = """
        {\\rtf1\\ansi\\ansicpg1252\\deff0\
        {\\fonttbl{\\f0 Helvetica;}}\
        \\pard\\qc Hello \\b bold\\b0{} world\\par \
        Second \\u20320?\\par}
        """

    // MARK: - PDF

    /// 生成一份只含矢量文字的 PDF（不依赖任何 GUI 窗口）。
    /// - Parameter pages: 每页要绘制的文字；空字符串表示该页没有可提取文字。
    static func makePDFData(pages: [String]) -> Data {
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return Data() }
        var mediaBox = CGRect(x: 0, y: 0, width: 320, height: 320)
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return Data() }
        for page in pages {
            context.beginPDFPage(nil)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            if page.isEmpty {
                context.setFillColor(CGColor(gray: 0.9, alpha: 1))
                context.fill(CGRect(x: 10, y: 10, width: 50, height: 50))
            } else {
                (page as NSString).draw(
                    at: NSPoint(x: 20, y: 160),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 14)]
                )
            }
            NSGraphicsContext.restoreGraphicsState()
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }
}
