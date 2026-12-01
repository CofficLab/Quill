import PluginDocxEditor
import ProviderToolManager
import XCTest
@testable import Quill

/// 清单层测试：确认宿主只挂载文档编辑相关的插件，且数据库插件已彻底移除。
@MainActor
final class QuillHostManifestTests: XCTestCase {

    func testEditorPluginIsRegisteredAndAlwaysOn() {
        let plugins = QuillHostManifest.makePlugins()
        let editor = plugins.first { $0.id == "com.coffic.quill.plugin.docx-editor" }
        XCTAssertNotNil(editor, "Quill 必须挂载 Word 文档编辑插件")
        XCTAssertEqual(editor?.metadata.name, "Docx")
        XCTAssertEqual(editor?.metadata.policy, .alwaysOn)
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

    func testEditorHostRemainsAlwaysOn() {
        // 编辑器宿主是 Workbench 的硬依赖：禁用后主内容区无法挂载任何视图。
        let plugins = QuillHostManifest.makePlugins()
        XCTAssertTrue(
            plugins.contains { $0.id == "com.coffic.lumi.plugin.editor-host" },
            "编辑器宿主插件必须保留"
        )
    }
}

/// 工具层测试：确认编辑器把段落级读写能力真正注册进了 ToolManager，且风险等级正确。
@MainActor
final class DocxAgentToolTests: QuillKernelTestCase {

    func testDocumentToolsAreRegistered() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(
            kernel.resolveProvider((any ToolManagerProviding).self),
            "宿主必须注册 ToolManager"
        )

        let read = try XCTUnwrap(toolManager.tool(named: "read_document"))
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

    func testDocumentToolsBelongToEditorPlugin() async throws {
        let kernel = try await makeKernel()
        let toolManager = try XCTUnwrap(kernel.resolveProvider((any ToolManagerProviding).self))
        let groups = toolManager.toolsGroupedByPlugin()
        let editorGroup = groups.first { $0.pluginID == "com.coffic.quill.plugin.docx-editor" }
        let toolNames = editorGroup?.tools.map(\.name).sorted() ?? []
        XCTAssertEqual(
            toolNames,
            ["delete_paragraph", "insert_paragraph_after", "read_document", "replace_paragraph_text"]
        )
    }
}
