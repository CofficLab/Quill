import Foundation
import Testing
@testable import PluginMarkdownReader

@Suite("MarkdownReaderModel")
@MainActor
struct MarkdownReaderModelTests {

    // MARK: - Helpers

    private func makeModel(
        _ workspace: TemporaryWorkspace,
        recents: String? = "recent-files.json"
    ) -> MarkdownReaderModel {
        MarkdownReaderModel(recentsFileURL: recents.map { workspace.url($0) })
    }

    // MARK: - 常量与初始状态

    @Test("支持的扩展名集合固定为五种 Markdown 变体")
    func supportedExtensionsAreFixed() {
        #expect(MarkdownReaderModel.supportedExtensions == ["md", "markdown", "mdown", "mkd", "mdx"])
    }

    @Test("新建模型没有任何文档、最近记录与错误")
    func freshModelIsEmpty() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace)
        #expect(model.documents.isEmpty)
        #expect(model.recentFiles.isEmpty)
        #expect(model.lastErrorMessage == nil)
        #expect(model.activeDocumentID == nil)
        #expect(model.activeDocument == nil)
        #expect(model.hasDocuments == false)
    }

    // MARK: - 打开

    @Test("不受支持的扩展名直接拒绝且不产生错误文案")
    func openRejectsUnsupportedExtension() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("plain", to: "notes.txt")
        let model = makeModel(workspace)

        #expect(model.open(url) == false)
        #expect(model.documents.isEmpty)
        #expect(model.lastErrorMessage == nil)
        #expect(model.recentFiles.isEmpty)
    }

    @Test("扩展名匹配忽略大小写")
    func openAcceptsUppercaseExtension() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("# Title", to: "NOTE.MD")
        let model = makeModel(workspace)

        #expect(model.open(url) == true)
        #expect(model.documents.count == 1)
        #expect(model.activeDocument?.text == "# Title")
    }

    @Test("读取失败时记录错误文案并返回 false")
    func openReportsUnreadableFile() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace)
        let missing = workspace.url("missing.md")

        #expect(model.open(missing) == false)
        #expect(model.lastErrorMessage == "无法读取 missing.md")
        #expect(model.documents.isEmpty)
    }

    @Test("打开成功后载入正文、标题、父目录与修改时间")
    func openLoadsTextAndMetadata() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("line1\nline2", to: "docs/guide.md")
        let model = makeModel(workspace)

        #expect(model.open(url) == true)
        #expect(model.lastErrorMessage == nil)
        #expect(model.hasDocuments)

        let document = try #require(model.activeDocument)
        #expect(document.url == standardizedURL(url))
        #expect(document.text == "line1\nline2")
        #expect(document.title == "guide")
        #expect(document.parentDirectory == standardizedURL(url).deletingLastPathComponent().path)
        #expect(document.diskModifiedAt != nil)
        #expect(document.id == document.url)
        #expect(model.activeDocumentID == standardizedURL(url))
        #expect(model.recentFiles == [standardizedURL(url)])
    }

    @Test("重复打开同一文件只刷新内容，不产生重复条目")
    func openTwiceRefreshesWithoutDuplicating() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("first", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(url))

        try workspace.write("second", to: "a.md")
        #expect(model.open(url))

        #expect(model.documents.count == 1)
        #expect(model.activeDocument?.text == "second")
        #expect(model.recentFiles.count == 1)
    }

    @Test("成功打开会清除上一次的错误文案")
    func openClearsPreviousError() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace)
        #expect(model.open(workspace.url("missing.md")) == false)
        #expect(model.lastErrorMessage != nil)

        let url = try workspace.write("ok", to: "ok.md")
        #expect(model.open(url))
        #expect(model.lastErrorMessage == nil)
    }

    @Test("非 UTF-8 文本回退到系统编码识别而不是判为读取失败")
    func openFallsBackToNonUTF8Encoding() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        // UTF-16 带 BOM：UTF-8 读取必然失败，但 NSString 的编码识别可以还原。
        let data = try #require("中文测试内容".data(using: .utf16))
        let url = try workspace.write(data, to: "utf16.md")
        let model = makeModel(workspace)

        #expect(model.open(url) == true)
        #expect(model.activeDocument?.text == "中文测试内容")
    }

    @Test("无 BOM 的 GB18030 文本仍然读取失败（当前行为）")
    func openFailsForGB18030WithoutBOM() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let gb18030 = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
            )
        )
        let data = try #require("中文测试内容".data(using: gb18030))
        let url = try workspace.write(data, to: "gb18030.md")
        let model = makeModel(workspace)

        // 注释声称兼容 GB18030，但 NSString 的编码识别同样认不出无 BOM 的 GB18030。
        #expect(model.open(url) == false)
        #expect(model.lastErrorMessage == "无法读取 gb18030.md")
        #expect(model.documents.isEmpty)
    }

    @Test("不存在的路径没有修改时间")
    func modificationDateIsNilForMissingFile() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("PluginMarkdownReaderTests-\(UUID().uuidString)")
        #expect(MarkdownReaderModel.modificationDate(of: missing) == nil)
    }

    // MARK: - 当前文档

    @Test("未选中或选中未知文档时回退到第一个文档")
    func activeDocumentFallsBackToFirstDocument() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let first = try workspace.write("a", to: "a.md")
        let second = try workspace.write("b", to: "b.md")
        let model = makeModel(workspace)
        #expect(model.open(first))
        #expect(model.open(second))
        #expect(model.activeDocumentID == standardizedURL(second))

        model.activeDocumentID = nil
        #expect(model.activeDocument?.url == standardizedURL(first))

        model.activeDocumentID = workspace.url("unknown.md")
        #expect(model.activeDocument?.url == standardizedURL(first))
    }

    @Test("激活已打开文档会切换选中项并刷新最近列表")
    func activateSelectsOpenDocument() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let first = try workspace.write("a", to: "a.md")
        let second = try workspace.write("b", to: "b.md")
        let model = makeModel(workspace)
        #expect(model.open(first))
        #expect(model.open(second))
        #expect(model.recentFiles == [standardizedURL(second), standardizedURL(first)])

        model.activate(first)
        #expect(model.activeDocumentID == standardizedURL(first))
        #expect(model.recentFiles == [standardizedURL(first), standardizedURL(second)])
        #expect(model.documents.count == 2)
    }

    @Test("激活未打开的 URL 会走打开流程")
    func activateUnknownURLOpensIt() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace)
        let url = try workspace.write("hello", to: "later.md")

        model.activate(url)
        #expect(model.documents.count == 1)
        #expect(model.activeDocument?.text == "hello")

        model.activate(workspace.url("nope.md"))
        #expect(model.documents.count == 1)
        #expect(model.lastErrorMessage == "无法读取 nope.md")
    }

    // MARK: - 关闭

    @Test("关闭当前文档后选中项落到后一个文档")
    func closeActiveDocumentSelectsNext() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let b = try workspace.write("b", to: "b.md")
        let c = try workspace.write("c", to: "c.md")
        let model = makeModel(workspace)
        #expect(model.open(a))
        #expect(model.open(b))
        #expect(model.open(c))
        model.activate(b)

        model.close(b)
        #expect(model.documents.map(\.url) == [standardizedURL(a), standardizedURL(c)])
        #expect(model.activeDocumentID == standardizedURL(c))
    }

    @Test("关闭末尾的当前文档回退到最后一个文档")
    func closeTrailingActiveDocumentFallsBackToLast() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let b = try workspace.write("b", to: "b.md")
        let model = makeModel(workspace)
        #expect(model.open(a))
        #expect(model.open(b))

        model.close(b)
        #expect(model.documents.count == 1)
        #expect(model.activeDocumentID == standardizedURL(a))
    }

    @Test("关闭最后一个文档后选中项清空")
    func closeLastDocumentClearsSelection() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(a))

        model.close(a)
        #expect(model.documents.isEmpty)
        #expect(model.activeDocumentID == nil)
        #expect(model.hasDocuments == false)
    }

    @Test("关闭非当前文档不影响选中项")
    func closeNonActiveDocumentKeepsSelection() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let b = try workspace.write("b", to: "b.md")
        let model = makeModel(workspace)
        #expect(model.open(a))
        #expect(model.open(b))

        model.close(a)
        #expect(model.documents.map(\.url) == [standardizedURL(b)])
        #expect(model.activeDocumentID == standardizedURL(b))
    }

    @Test("关闭未打开的 URL 是空操作")
    func closeUnknownURLIsNoOp() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(a))

        model.close(workspace.url("never-opened.md"))
        #expect(model.documents.count == 1)
        #expect(model.activeDocumentID == standardizedURL(a))
    }

    // MARK: - 重新载入

    @Test("重新载入当前文档会读取磁盘上的最新内容")
    func reloadActiveDocumentPicksUpDiskChanges() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("old", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(url))
        #expect(model.activeDocument?.text == "old")

        try workspace.write("new", to: "a.md")
        model.reloadActiveDocument()
        #expect(model.activeDocument?.text == "new")
    }

    @Test("没有选中项时重新载入是空操作")
    func reloadWithoutSelectionIsNoOp() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("old", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(url))

        model.activeDocumentID = nil
        model.reloadActiveDocument()
        #expect(model.documents.count == 1)
        #expect(model.documents[0].text == "old")
    }

    @Test("选中项指向未知文档时重新载入是空操作")
    func reloadWithUnknownSelectionIsNoOp() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let url = try workspace.write("old", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(url))

        model.activeDocumentID = workspace.url("ghost.md")
        model.reloadActiveDocument()
        #expect(model.documents[0].text == "old")
    }

    // MARK: - 最近打开

    @Test("最近列表落盘后可以被新模型读回")
    func recentsPersistAcrossModels() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let b = try workspace.write("b", to: "b.md")
        let model = makeModel(workspace)
        #expect(model.open(a))
        #expect(model.open(b))

        let reloaded = makeModel(workspace)
        #expect(reloaded.recentFiles == [standardizedURL(b), standardizedURL(a)])
        #expect(reloaded.documents.isEmpty)
    }

    @Test("最近列表最多保留 12 条，最新的排在最前")
    func recentsAreLimitedToTwelve() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace)
        var urls: [URL] = []
        for index in 0..<13 {
            let url = try workspace.write("doc \(index)", to: "doc\(index).md")
            urls.append(url)
            #expect(model.open(url))
        }

        #expect(model.recentFiles.count == 12)
        #expect(model.recentFiles.first == standardizedURL(urls[12]))
        #expect(model.recentFiles.last == standardizedURL(urls[1]))
        #expect(model.recentFiles.contains(standardizedURL(urls[0])) == false)
    }

    @Test("移除单条最近记录会同时更新落盘内容")
    func removeRecentDropsEntryAndPersists() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let b = try workspace.write("b", to: "b.md")
        let model = makeModel(workspace)
        #expect(model.open(a))
        #expect(model.open(b))

        model.removeRecent(a)
        #expect(model.recentFiles == [standardizedURL(b)])
        #expect(model.documents.count == 2)

        let reloaded = makeModel(workspace)
        #expect(reloaded.recentFiles == [standardizedURL(b)])
    }

    @Test("移除不存在的最近记录是空操作")
    func removeUnknownRecentIsNoOp() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let a = try workspace.write("a", to: "a.md")
        let model = makeModel(workspace)
        #expect(model.open(a))

        model.removeRecent(workspace.url("other.md"))
        #expect(model.recentFiles == [standardizedURL(a)])
    }

    @Test("读取最近列表时丢弃磁盘上已不存在的路径")
    func loadRecentsDropsMissingFiles() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let existing = try workspace.write("a", to: "a.md")
        let gone = workspace.url("gone.md")
        let payload = try JSONEncoder().encode([existing.path, gone.path])
        try payload.write(to: workspace.url("recent-files.json"))

        let model = makeModel(workspace)
        #expect(model.recentFiles == [URL(fileURLWithPath: existing.path)])
    }

    @Test("最近列表文件损坏时保持空列表")
    func loadRecentsIgnoresCorruptFile() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        try Data("not json".utf8).write(to: workspace.url("recent-files.json"))
        let model = makeModel(workspace)
        #expect(model.recentFiles.isEmpty)
    }

    @Test("最近列表文件不存在时保持空列表")
    func loadRecentsIgnoresMissingFile() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace)
        #expect(model.recentFiles.isEmpty)
    }

    @Test("没有落盘位置时最近列表只保留在内存")
    func recentsStayInMemoryWithoutFileURL() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = makeModel(workspace, recents: nil)
        let a = try workspace.write("a", to: "a.md")
        #expect(model.open(a))

        #expect(model.recentFiles == [standardizedURL(a)])
        #expect(FileManager.default.fileExists(atPath: workspace.url("recent-files.json").path) == false)
    }

    @Test("落盘时会按需创建中间目录")
    func saveRecentsCreatesIntermediateDirectories() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let recents = workspace.url("nested/deeper/recent-files.json")
        let model = MarkdownReaderModel(recentsFileURL: recents)
        let a = try workspace.write("a", to: "a.md")
        #expect(model.open(a))

        #expect(FileManager.default.fileExists(atPath: recents.path))
        let paths = try JSONDecoder().decode([String].self, from: Data(contentsOf: recents))
        #expect(paths == [standardizedURL(a).path])
    }
}
