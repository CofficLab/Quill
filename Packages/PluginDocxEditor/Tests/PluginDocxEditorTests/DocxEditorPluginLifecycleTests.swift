import Foundation
import KernelCore
import XCTest

@testable import PluginDocxEditor

import ProviderActivityBar
import ProviderAgentRules
import ProviderExternalFile
import ProviderStorage
import ProviderToolManager

/// 覆盖 `DocxEditorPlugin.swift` 的生命周期：装配 Provider → onBoot → 入口激活/失活
/// → 外部文件分发 → onShutdown。
///
/// 全部使用各 Provider 的默认实现，数据根目录指向临时目录；
/// 不注册 ContentView / ChatSection / RootView / RailView，激活路径全部走可选链，
/// 不会创建任何窗口或面板。
@MainActor
final class DocxEditorPluginLifecycleTests: XCTestCase {

    private struct Harness {
        let kernel: KernelCoreContainer
        let root: URL
        let activityBar: DefaultActivityBarProviding
        let agentRules: DefaultAgentRuleProvider
        let toolManager: DefaultToolManagerProviding
        let recents: DefaultRecentDocumentsProviding
        let externalFiles: DefaultExternalFileOpening
    }

    private func makeHarness() throws -> Harness {
        let root = try DocxTestSupport.makeDirectory("DocxPluginLifecycle")
        let kernel = KernelCoreContainer()
        let storage = DefaultStorageProvider(dataRootDirectory: root)
        let activityBar = DefaultActivityBarProviding()
        let agentRules = DefaultAgentRuleProvider()
        let toolManager = DefaultToolManagerProviding()
        let recents = DefaultRecentDocumentsProviding()
        let externalFiles = DefaultExternalFileOpening()

        try kernel.registerProvider((any StorageProviding).self, storage)
        try kernel.registerProvider((any ActivityBarProviding).self, activityBar)
        try kernel.registerProvider((any AgentRuleProviding).self, agentRules)
        try kernel.registerProvider((any ToolManagerProviding).self, toolManager)
        try kernel.registerProvider((any RecentDocumentsProviding).self, recents)
        try kernel.registerProvider((any ExternalFileOpening).self, externalFiles)

        return Harness(
            kernel: kernel,
            root: root,
            activityBar: activityBar,
            agentRules: agentRules,
            toolManager: toolManager,
            recents: recents,
            externalFiles: externalFiles
        )
    }

    // MARK: - Metadata

    func testPluginMetadata() {
        let plugin = DocxEditorPlugin()
        XCTAssertEqual(plugin.id, "com.coffic.quill.plugin.docx-editor")
        XCTAssertEqual(plugin.order, 100)
        XCTAssertEqual(plugin.metadata.id, plugin.id)
        XCTAssertEqual(plugin.metadata.name, "Word")
        XCTAssertEqual(plugin.metadata.version, "1.0.0")
        XCTAssertFalse(plugin.metadata.description.isEmpty)
        XCTAssertEqual(
            DocxEditorPlugin.activityBarItemID,
            "com.coffic.quill.plugin.docx-editor.entry"
        )
        XCTAssertEqual(
            DocxEditorPlugin.supportedFileExtensions,
            DocxEditorModel.supportedExtensions
        )
        XCTAssertEqual(DocxEditorPlugin.toolNames.count, 5)
        XCTAssertTrue(DocxEditorPlugin.toolNames.contains("export_word_pdf"))
    }

    // MARK: - Lifecycle

    func testBootRegistersToolsRulesAndEntry() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = DocxEditorPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        XCTAssertEqual(
            harness.toolManager.allTools().map(\.name).sorted(),
            DocxEditorPlugin.toolNames.sorted()
        )
        XCTAssertTrue(harness.agentRules.isProviderRegistered(providerID: plugin.id))
        XCTAssertEqual(harness.agentRules.allRules().count, 1)
        XCTAssertTrue(harness.activityBar.items.contains { $0.id == DocxEditorPlugin.activityBarItemID })

        try plugin.onReady(kernel: harness.kernel)
        XCTAssertEqual(harness.activityBar.activeItemID, DocxEditorPlugin.activityBarItemID)

        try plugin.onShutdown(kernel: harness.kernel)
        XCTAssertTrue(harness.toolManager.allTools().isEmpty)
        XCTAssertFalse(harness.agentRules.isProviderRegistered(providerID: plugin.id))
        XCTAssertTrue(harness.activityBar.items.isEmpty)
        XCTAssertTrue(harness.recents.items.isEmpty)
    }

    func testActivationAndDeactivationCycle() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = DocxEditorPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        // 切走再切回：驱动 activate / deactivate 两条私有路径。
        harness.activityBar.activateItem(id: nil)
        XCTAssertNil(harness.activityBar.activeItemID)
        harness.activityBar.activateItem(id: DocxEditorPlugin.activityBarItemID)
        XCTAssertEqual(harness.activityBar.activeItemID, DocxEditorPlugin.activityBarItemID)

        try plugin.onShutdown(kernel: harness.kernel)
    }

    func testExternalFileOpeningAndRecents() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let docx = try DocxTestSupport.writeDocx(in: harness.root, name: "note.docx")
        let unsupported = harness.root.appendingPathComponent("note.txt")
        try Data("nope".utf8).write(to: unsupported)

        let plugin = DocxEditorPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        XCTAssertTrue(harness.externalFiles.open(docx))
        XCTAssertEqual(harness.recents.items.count, 1)
        XCTAssertEqual(harness.recents.items.first?.url.lastPathComponent, "note.docx")
        XCTAssertEqual(harness.activityBar.activeItemID, DocxEditorPlugin.activityBarItemID)

        XCTAssertFalse(harness.externalFiles.open(unsupported))

        try plugin.onShutdown(kernel: harness.kernel)
        XCTAssertTrue(harness.recents.items.isEmpty)
        // onShutdown 之后处理器已注销。
        XCTAssertFalse(harness.externalFiles.open(docx))
    }

    func testBootWithoutProvidersStillSucceeds() throws {
        let root = try DocxTestSupport.makeDirectory("DocxPluginBare")
        defer { try? FileManager.default.removeItem(at: root) }
        let kernel = KernelCoreContainer()

        let plugin = DocxEditorPlugin()
        try plugin.onBoot(kernel: kernel)
        try plugin.onReady(kernel: kernel)
        try plugin.onShutdown(kernel: kernel)
    }
}
