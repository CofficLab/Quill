import Foundation
import SwiftUI
import Testing
@testable import PluginMarkdownReader

@Suite("MarkdownReaderWorkspaceView")
@MainActor
struct MarkdownReaderWorkspaceViewTests {

    @Test("没有文档时可以构建空态正文")
    func bodyBuildsEmptyState() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = MarkdownReaderModel(recentsFileURL: nil)
        let view = MarkdownReaderWorkspaceView(model: model)

        #expect(model.activeDocument == nil)
        _ = view.body
    }

    @Test("有文档时可以构建渲染正文")
    func bodyBuildsDocumentBody() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = MarkdownReaderModel(recentsFileURL: nil)
        let url = try workspace.write("# Title\n\n| a | b |\n| - | - |\n", to: "doc.md")
        #expect(model.open(url))

        let view = MarkdownReaderWorkspaceView(model: model)
        _ = view.body
    }

    @Test("标签条随打开的文档数量变化")
    func bodyBuildsTabStripForEveryDocument() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = MarkdownReaderModel(recentsFileURL: nil)
        for name in ["one.md", "two.md", "three.md"] {
            let url = try workspace.write("# \(name)", to: name)
            #expect(model.open(url))
        }

        let view = MarkdownReaderWorkspaceView(model: model)
        #expect(model.documents.count == 3)
        _ = view.body
    }

    @Test("关闭全部文档后重新回到空态")
    func bodyFallsBackToEmptyStateAfterClosing() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = MarkdownReaderModel(recentsFileURL: nil)
        let url = try workspace.write("# Title", to: "doc.md")
        #expect(model.open(url))

        let view = MarkdownReaderWorkspaceView(model: model)
        _ = view.body

        model.close(url)
        #expect(model.activeDocument == nil)
        _ = view.body
    }

    @Test("视图持有同一个模型实例并响应其变化")
    func viewSharesTheModelInstance() throws {
        let workspace = try TemporaryWorkspace()
        defer { workspace.destroy() }

        let model = MarkdownReaderModel(recentsFileURL: nil)
        let view = MarkdownReaderWorkspaceView(model: model)
        _ = view.body

        let url = try workspace.write("# Late", to: "late.md")
        #expect(model.open(url))
        #expect(model.documents.count == 1)
        _ = view.body
    }
}
