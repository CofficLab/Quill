import KitDocx
import Foundation

/// 新增测试共用的 docx 夹具构造器（复用 KitDocx 既有 Fixture 的 OPC 结构）。
enum DocxTestSupport {

    static let contentTypesXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\
    <Default Extension="xml" ContentType="application/xml"/>\
    <Override PartName="/word/document.xml" \
    ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>\
    </Types>
    """

    static let stylesXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
    <w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/>\
    <w:pPr><w:outlineLvl w:val="0"/></w:pPr></w:style>\
    <w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/>\
    <w:pPr><w:outlineLvl w:val="1"/></w:pPr></w:style>\
    <w:style w:type="paragraph" w:styleId="ListBullet"><w:name w:val="List Bullet"/></w:style>\
    </w:styles>
    """

    static let settingsWithTrackChangesXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
    <w:trackChanges/></w:settings>
    """

    /// 三段纯文本 + 一段加粗，与既有 `DocxDocumentToolTests` 的夹具一致。
    static let plainDocumentXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body>
        <w:p><w:r><w:t>第一段</w:t></w:r></w:p>
        <w:p><w:r><w:rPr><w:b/></w:rPr><w:t>第二段</w:t></w:r></w:p>
        <w:p><w:r><w:t>第三段</w:t></w:r></w:p>
      </w:body>
    </w:document>
    """

    /// 标题 / 正文 / 列表 / 表格 / 空段落 / 换行 / 超长段落全覆盖。
    static let richDocumentXML = """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
    <w:body>\
    <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>项目计划</w:t></w:r></w:p>\
    <w:p><w:r><w:rPr><w:b/></w:rPr><w:t>第一段</w:t></w:r><w:r><w:t xml:space="preserve"> 正文继续</w:t></w:r></w:p>\
    <w:p><w:pPr><w:pStyle w:val="ListBullet"/><w:numPr><w:ilvl w:val="1"/><w:numId w:val="3"/></w:numPr></w:pPr>\
    <w:r><w:t>列表项</w:t></w:r></w:p>\
    <w:tbl><w:tblPr/><w:tblGrid><w:gridCol w:w="2000"/></w:tblGrid>\
    <w:tr><w:tc><w:tcPr/><w:p><w:r><w:t>单元格</w:t></w:r></w:p></w:tc></w:tr></w:tbl>\
    <w:p><w:pPr><w:pStyle w:val="Heading2"/></w:pPr><w:r><w:t>小节</w:t></w:r></w:p>\
    <w:p/>\
    <w:p><w:r><w:t>换行前</w:t><w:br/><w:t>换行后</w:t></w:r></w:p>\
    <w:p><w:r><w:t>\(String(repeating: "长", count: 600))</w:t></w:r></w:p>\
    <w:sectPr><w:pgSz w:w="11906" w:h="16838"/></w:sectPr>\
    </w:body></w:document>
    """

    static func makeDocx(
        document: String = plainDocumentXML,
        styles: String? = stylesXML,
        settings: String? = nil
    ) throws -> Data {
        var entries: [(name: String, data: Data)] = [
            (name: "[Content_Types].xml", data: Data(contentTypesXML.utf8)),
            (name: "word/document.xml", data: Data(document.utf8)),
        ]
        if let styles {
            entries.append((name: "word/styles.xml", data: Data(styles.utf8)))
        }
        if let settings {
            entries.append((name: "word/settings.xml", data: Data(settings.utf8)))
        }
        return try OpcArchive.build(entries: entries)
    }

    static func makeDirectory(_ label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// `DocxEditorModel.open` 会对入参做 `resolvingSymlinksInPath().standardizedFileURL()`，
    /// 夹具统一返回同样规范化后的 URL，断言才能直接比较。
    static func canonical(_ url: URL) -> URL {
        url.resolvingSymlinksInPath().standardizedFileURL
    }

    /// 用系统自带 `textutil` 造一份真正的 Word 97-2003 `.doc`（纯命令行，无 GUI）。
    static func makeLegacyDoc(
        in directory: URL,
        name: String = "legacy.doc",
        text: String = "Legacy document body"
    ) throws -> URL {
        let source = directory.appendingPathComponent("legacy-source-\(UUID().uuidString).txt")
        try Data(text.utf8).write(to: source)
        let target = directory.appendingPathComponent(name)
        try runTextUtil(arguments: ["-convert", "doc", "-output", target.path, source.path])
        try? FileManager.default.removeItem(at: source)
        guard FileManager.default.fileExists(atPath: target.path) else {
            throw NSError(domain: "DocxTestSupport", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "textutil 未能生成 \(name)",
            ])
        }
        return canonical(target)
    }

    /// 用系统自带 `textutil` 造一份 AppKit 能读出富文本排版的真 docx。
    static func makeGenuineDocx(
        in directory: URL,
        name: String = "genuine.docx",
        text: String = "Genuine Word document body"
    ) throws -> URL {
        let source = directory.appendingPathComponent("genuine-source-\(UUID().uuidString).txt")
        try Data(text.utf8).write(to: source)
        let target = directory.appendingPathComponent(name)
        try runTextUtil(arguments: ["-convert", "docx", "-output", target.path, source.path])
        try? FileManager.default.removeItem(at: source)
        guard FileManager.default.fileExists(atPath: target.path) else {
            throw NSError(domain: "DocxTestSupport", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "textutil 未能生成 \(name)",
            ])
        }
        return canonical(target)
    }

    private static func runTextUtil(arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
    }

    /// 写一份 docx 到临时目录并返回规范化后的 URL。
    static func writeDocx(
        in directory: URL,
        name: String = "fixture.docx",
        document: String = plainDocumentXML,
        styles: String? = stylesXML,
        settings: String? = nil
    ) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try makeDocx(document: document, styles: styles, settings: settings).write(to: url)
        return canonical(url)
    }
}
