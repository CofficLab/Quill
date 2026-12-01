import PluginDocxEditor
import PluginDocumentFormats
import PluginImageStudio
import PluginMarkdownReader
import ProviderToolManager
import XCTest
@testable import Quill

/// 清单层测试：确认宿主挂载 Word、Markdown 与图片三个文档入口，且数据库插件已彻底移除。
@MainActor
final class QuillHostManifestTests: XCTestCase {

    func testWordEditorPluginIsRegisteredAndAlwaysOn() {
        let plugins = QuillHostManifest.makePlugins()
        let editor = plugins.first { $0.id == "com.coffic.quill.plugin.docx-editor" }
        XCTAssertNotNil(editor, "Quill 必须挂载 Word 文档编辑插件")
        XCTAssertEqual(editor?.metadata.name, "Word")
        XCTAssertEqual(editor?.metadata.policy, .alwaysOn)
    }

    func testMarkdownReaderPluginIsRegisteredAndAlwaysOn() {
        let plugins = QuillHostManifest.makePlugins()
        let reader = plugins.first { $0.id == "com.coffic.quill.plugin.markdown-reader" }
        XCTAssertNotNil(reader, "Quill 必须挂载 Markdown 阅读插件")
        XCTAssertEqual(reader?.metadata.name, "Markdown")
        XCTAssertEqual(reader?.metadata.policy, .alwaysOn)
    }

    func testImageStudioPluginIsRegisteredAndAlwaysOn() {
        let plugins = QuillHostManifest.makePlugins()
        let studio = plugins.first { $0.id == "com.coffic.quill.plugin.image-studio" }
        XCTAssertNotNil(studio, "Quill 必须挂载图片工作区插件")
        XCTAssertEqual(studio?.metadata.name, "Image Studio")
        XCTAssertEqual(studio?.metadata.policy, .alwaysOn)
    }

    func testLightweightFormatPluginsAreRegisteredAndAlwaysOn() {
        let plugins = QuillHostManifest.makePlugins()
        let expected = [
            ("plainText", "Text"),
            ("odt", "ODT"),
            ("html", "HTML"),
            ("rtf", "RTF"),
        ]
        for (raw, name) in expected {
            let id = "com.coffic.quill.plugin.format.\(raw)"
            let plugin = plugins.first { $0.id == id }
            XCTAssertNotNil(plugin, "Quill 必须挂载 \(name) 格式插件")
            XCTAssertEqual(plugin?.metadata.name, name)
            XCTAssertEqual(plugin?.metadata.policy, .alwaysOn)
        }
    }

    func testPdfReaderPluginIsRegisteredAndAlwaysOn() {
        let plugins = QuillHostManifest.makePlugins()
        let pdf = plugins.first { $0.id == "com.coffic.quill.plugin.pdf-reader" }
        XCTAssertNotNil(pdf, "Quill 必须挂载 PDF 只读插件")
        XCTAssertEqual(pdf?.metadata.name, "PDF")
        XCTAssertEqual(pdf?.metadata.policy, .alwaysOn)
    }

    func testDatabasePluginIsGone() {
        let ids = QuillHostManifest.makePlugins().map(\.id)
        XCTAssertFalse(
            ids.contains { $0.contains("database") },
            "Quill 不再是数据库宿主，不应挂载任何数据库插件"
        )
    }

    func testEditorClaimsWordExtensions() {
        XCTAssertEqual(
            DocxEditorPlugin.supportedFileExtensions,
            Set(["docx", "docm", "doc"])
        )
    }

    func testReaderClaimsMarkdownExtensions() {
        XCTAssertEqual(
            MarkdownReaderPlugin.supportedFileExtensions,
            Set(["md", "markdown", "mdown", "mkd", "mdx"])
        )
    }

    func testImageStudioClaimsImageExtensions() {
        let extensions = Set(ImageStudioPlugin.supportedFileExtensions)
        XCTAssertTrue(extensions.isSuperset(of: ["png", "jpg", "jpeg", "heic", "tiff"]))
    }

    func testFormatPluginsClaimExpectedExtensions() {
        XCTAssertEqual(
            FormatPlugin.supportedFileExtensionsForPlainText,
            Set(["txt", "tex", "srt", "vtt"])
        )
        XCTAssertEqual(
            FormatPlugin.supportedFileExtensionsForODT,
            Set(["odt", "fodt"])
        )
        XCTAssertEqual(
            FormatPlugin.supportedFileExtensionsForHTML,
            Set(["html", "htm"])
        )
        XCTAssertEqual(
            FormatPlugin.supportedFileExtensionsForRTF,
            Set(["rtf"])
        )
        XCTAssertEqual(PdfReaderPlugin.supportedFileExtensions, Set(["pdf"]))
    }

    func testEditorHostRemainsAlwaysOn() {
        // 编辑器宿主是 Workbench 的硬依赖：禁用后主内容区无法挂载任何视图。
        let plugins = QuillHostManifest.makePlugins()
        XCTAssertTrue(
            plugins.contains { $0.id == "com.coffic.lumi.plugin.editor-host" },
            "编辑器宿主插件必须保留"
        )
    }
}

/// 工具层测试：确认两个文档插件把各自的工具注册进了 ToolManager，且风险等级正确。
@MainActor
final class DocxAgentToolTests: QuillKernelTestCase {

    func testWordToolsAreRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(
            kernel.resolveProvider((any ToolManagerProviding).self),
            "宿主必须注册 ToolManager"
        )

        let read = try XCTUnwrap(toolManager.tool(named: "read_word_document"))
        XCTAssertEqual(read.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(read.executionCapability, .parallelReadOnly)

        let replace = try XCTUnwrap(toolManager.tool(named: "replace_paragraph_text"))
        XCTAssertEqual(replace.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertFalse(
            replace.requiresExplicitApproval(arguments: [:]),
            "段落级改写范围明确，且写入前自动备份，不打断对话"
        )
        XCTAssertEqual(replace.executionCapability, .serialSideEffect)
    }

    func testWordPdfExportToolIsRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let export = try XCTUnwrap(toolManager.tool(named: "export_word_pdf"))
        XCTAssertEqual(export.permissionRiskLevel(arguments: [:]), .medium)
        XCTAssertFalse(export.requiresExplicitApproval(arguments: [:]), "保存位置由系统面板选择")
        XCTAssertEqual(export.executionCapability, .serialSideEffect)
    }

    func testMarkdownToolsAreRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))

        let read = try XCTUnwrap(toolManager.tool(named: "read_markdown_document"))
        XCTAssertEqual(read.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(read.executionCapability, .parallelReadOnly)

        let replace = try XCTUnwrap(toolManager.tool(named: "replace_markdown_document"))
        XCTAssertEqual(replace.permissionRiskLevel(arguments: [:]), .high)
        XCTAssertTrue(
            replace.requiresExplicitApproval(arguments: [:]),
            "整体替换整篇 Markdown 必须让用户确认"
        )
        XCTAssertEqual(replace.executionCapability, .serialSideEffect)
    }

    func testWordToolsBelongToEditorPlugin() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let groups = toolManager.toolsGroupedByPlugin()
        let editorGroup = groups.first { $0.pluginID == "com.coffic.quill.plugin.docx-editor" }
        let toolNames = editorGroup?.tools.map(\.name).sorted() ?? []
        XCTAssertEqual(
            toolNames,
            [
                "delete_paragraph",
                "export_word_pdf",
                "insert_paragraph_after",
                "read_word_document",
                "replace_paragraph_text",
            ]
        )
    }

    func testMarkdownToolsBelongToReaderPlugin() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let groups = toolManager.toolsGroupedByPlugin()
        let readerGroup = groups.first { $0.pluginID == "com.coffic.quill.plugin.markdown-reader" }
        let toolNames = readerGroup?.tools.map(\.name).sorted() ?? []
        XCTAssertEqual(
            toolNames,
            ["read_markdown_document", "replace_markdown_document"]
        )
    }

    func testImageToolsAreRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))

        let state = try XCTUnwrap(toolManager.tool(named: "get_image_state"))
        XCTAssertEqual(state.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(state.executionCapability, .parallelReadOnly)

        let edit = try XCTUnwrap(toolManager.tool(named: "edit_image"))
        XCTAssertEqual(edit.permissionRiskLevel(arguments: [:]), .low)
        XCTAssertEqual(edit.executionCapability, .serialSideEffect)
    }

    func testPlainTextToolsAreRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))

        let read = try XCTUnwrap(toolManager.tool(named: "read_text_document"))
        XCTAssertEqual(read.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(read.executionCapability, .parallelReadOnly)

        let replace = try XCTUnwrap(toolManager.tool(named: "replace_text_document"))
        XCTAssertEqual(replace.permissionRiskLevel(arguments: [:]), .high)
        XCTAssertTrue(replace.requiresExplicitApproval(arguments: [:]))
        XCTAssertEqual(replace.executionCapability, .serialSideEffect)
    }

    func testBlockFormatToolsAreRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))

        let pairs = [
            ("read_odt_document", "replace_odt_paragraph"),
            ("read_html_document", "replace_html_block"),
            ("read_rtf_document", "replace_rtf_paragraph"),
        ]
        for (readName, replaceName) in pairs {
            let read = try XCTUnwrap(toolManager.tool(named: readName), readName)
            XCTAssertEqual(read.permissionRiskLevel(arguments: [:]), .safe)
            XCTAssertEqual(read.executionCapability, .parallelReadOnly)

            let replace = try XCTUnwrap(toolManager.tool(named: replaceName), replaceName)
            XCTAssertEqual(replace.permissionRiskLevel(arguments: [:]), .medium, replaceName)
            XCTAssertFalse(replace.requiresExplicitApproval(arguments: [:]), replaceName)
            XCTAssertEqual(replace.executionCapability, .serialSideEffect)
        }
    }

    func testPdfReadToolIsRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let read = try XCTUnwrap(toolManager.tool(named: "read_pdf_document"))
        XCTAssertEqual(read.permissionRiskLevel(arguments: [:]), .safe)
        XCTAssertEqual(read.executionCapability, .parallelReadOnly)
    }

    func testFormatToolsBelongToTheirPlugins() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let groups = toolManager.toolsGroupedByPlugin()
        func names(_ pluginID: String) -> [String] {
            groups.first { $0.pluginID == pluginID }?.tools.map(\.name).sorted() ?? []
        }
        XCTAssertEqual(
            names("com.coffic.quill.plugin.format.plainText"),
            ["read_text_document", "replace_text_document"]
        )
        XCTAssertEqual(
            names("com.coffic.quill.plugin.format.odt"),
            ["read_odt_document", "replace_odt_paragraph"]
        )
        XCTAssertEqual(
            names("com.coffic.quill.plugin.format.html"),
            ["read_html_document", "replace_html_block"]
        )
        XCTAssertEqual(
            names("com.coffic.quill.plugin.format.rtf"),
            ["read_rtf_document", "replace_rtf_paragraph"]
        )
        XCTAssertEqual(
            names("com.coffic.quill.plugin.pdf-reader"),
            ["read_pdf_document"]
        )
    }

    func testImageToolsBelongToStudioPlugin() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let groups = toolManager.toolsGroupedByPlugin()
        let studioGroup = groups.first { $0.pluginID == "com.coffic.quill.plugin.image-studio" }
        let toolNames = studioGroup?.tools.map(\.name).sorted() ?? []
        XCTAssertEqual(
            toolNames,
            ["edit_image", "export_image", "get_image_state", "remove_background", "reset_image", "undo_edit"]
        )
    }
}
