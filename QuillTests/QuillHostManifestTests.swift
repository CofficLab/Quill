import PluginDocxEditor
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
            ["delete_paragraph", "insert_paragraph_after", "read_word_document", "replace_paragraph_text"]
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
