import Foundation
import KernelCore
import PDFKit
import XCTest

@testable import PluginDocumentFormats

import ProviderActivityBar
import ProviderAgentRules
import ProviderExternalFile
import ProviderStorage
import ProviderToolManager

/// 覆盖 `FormatPlugin.swift` 与 `PdfReaderPlugin.swift` 的生命周期：
/// 装配 Provider → onBoot → 入口激活/失活 → 外部文件分发 → onShutdown。
///
/// 全部使用各 Provider 的默认实现，数据根目录指向临时目录，
/// 不触碰真实用户目录，也不创建窗口。
@MainActor
final class FormatPluginLifecycleTests: XCTestCase {

    private struct Harness {
        let kernel: KernelCoreContainer
        let root: URL
        let storage: DefaultStorageProvider
        let activityBar: DefaultActivityBarProviding
        let agentRules: DefaultAgentRuleProvider
        let toolManager: DefaultToolManagerProviding
        let recents: DefaultRecentDocumentsProviding
        let externalFiles: DefaultExternalFileOpening
    }

    private func makeHarness() throws -> Harness {
        let root = try FormatTestSupport.makeTemporaryDirectory("FormatPluginLifecycle")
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
            storage: storage,
            activityBar: activityBar,
            agentRules: agentRules,
            toolManager: toolManager,
            recents: recents,
            externalFiles: externalFiles
        )
    }

    // MARK: - FormatPlugin

    func testFormatPluginMetadataForEveryKind() {
        let orders: [FormatKind: Int] = [.plainText: 120, .odt: 130, .html: 140, .rtf: 150]
        for (kind, order) in orders {
            let plugin = FormatPlugin(kind: kind)
            XCTAssertEqual(plugin.kind, kind)
            XCTAssertEqual(plugin.id, "com.coffic.quill.plugin.format.\(kind.rawValue)")
            XCTAssertEqual(plugin.order, order)
            XCTAssertEqual(plugin.activityBarItemID, "\(plugin.id).entry")
            XCTAssertEqual(plugin.metadata.id, plugin.id)
            XCTAssertEqual(plugin.metadata.name, kind.displayName)
            XCTAssertEqual(plugin.metadata.version, "1.0.0")
            XCTAssertFalse(plugin.metadata.description.isEmpty)
            XCTAssertEqual(plugin.supportedFileExtensions, kind.supportedExtensions)
        }

        XCTAssertEqual(
            FormatPlugin.supportedFileExtensionsForPlainText,
            FormatKind.plainText.supportedExtensions
        )
        XCTAssertEqual(FormatPlugin.supportedFileExtensionsForODT, ["odt", "fodt"])
        XCTAssertEqual(FormatPlugin.supportedFileExtensionsForHTML, ["html", "htm"])
        XCTAssertEqual(FormatPlugin.supportedFileExtensionsForRTF, ["rtf"])
    }

    func testFormatPluginBootRegistersToolsRulesAndEntry() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = FormatPlugin(kind: .html)
        try plugin.onBoot(kernel: harness.kernel)
        try plugin.onReady(kernel: harness.kernel)

        XCTAssertEqual(plugin.registeredToolNames, ["read_html_document", "replace_html_block"])
        XCTAssertEqual(harness.toolManager.allTools().map(\.name), plugin.registeredToolNames)
        XCTAssertTrue(harness.agentRules.isProviderRegistered(providerID: plugin.id))
        XCTAssertEqual(harness.agentRules.allRules().count, 1)
        XCTAssertTrue(harness.activityBar.items.contains { $0.id == plugin.activityBarItemID })

        // onBoot 期间 addItems 已触发首次激活回调。
        XCTAssertEqual(harness.activityBar.activeItemID, plugin.activityBarItemID)

        try plugin.onShutdown(kernel: harness.kernel)
        XCTAssertTrue(harness.toolManager.allTools().isEmpty)
        XCTAssertFalse(harness.agentRules.isProviderRegistered(providerID: plugin.id))
        XCTAssertTrue(harness.activityBar.items.isEmpty)
    }

    func testFormatPluginBootForEveryKindRegistersBothTools() throws {
        for kind in [FormatKind.plainText, .odt, .html, .rtf] {
            let harness = try makeHarness()
            defer { try? FileManager.default.removeItem(at: harness.root) }

            let plugin = FormatPlugin(kind: kind)
            try plugin.onBoot(kernel: harness.kernel)
            XCTAssertEqual(harness.toolManager.allTools().count, 2, "\(kind)")
            XCTAssertEqual(harness.toolManager.allTools().map(\.name), plugin.registeredToolNames)
            XCTAssertEqual(plugin.registeredToolNames.count, 2)
            try plugin.onShutdown(kernel: harness.kernel)
        }
    }

    func testFormatPluginActivationAndDeactivationCycle() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = FormatPlugin(kind: .rtf)
        try plugin.onBoot(kernel: harness.kernel)

        // 切走再切回：驱动 activate / deactivate 两条私有路径。
        harness.activityBar.activateItem(id: nil)
        XCTAssertNil(harness.activityBar.activeItemID)
        harness.activityBar.activateItem(id: plugin.activityBarItemID)
        XCTAssertEqual(harness.activityBar.activeItemID, plugin.activityBarItemID)

        try plugin.onShutdown(kernel: harness.kernel)
    }

    func testFormatPluginOpensExternalFileAndReportsRecents() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let file = harness.root.appendingPathComponent("note.txt")
        try FormatTestSupport.write("hello", to: file)

        let plugin = FormatPlugin(kind: .plainText)
        try plugin.onBoot(kernel: harness.kernel)

        XCTAssertTrue(harness.externalFiles.open(file))
        XCTAssertEqual(harness.recents.items.count, 1)
        XCTAssertEqual(harness.recents.items.first?.url.lastPathComponent, "note.txt")

        // 不支持的扩展名 → 处理器返回 false。
        let unsupported = harness.root.appendingPathComponent("note.docx")
        try FormatTestSupport.write("nope", to: unsupported)
        XCTAssertFalse(harness.externalFiles.open(unsupported))

        try plugin.onShutdown(kernel: harness.kernel)
        XCTAssertTrue(harness.recents.items.isEmpty)
    }

    func testFormatPluginBootWithoutProvidersStillSucceeds() throws {
        let root = try FormatTestSupport.makeTemporaryDirectory("FormatPluginBare")
        defer { try? FileManager.default.removeItem(at: root) }
        let kernel = KernelCoreContainer()

        let plugin = FormatPlugin(kind: .odt)
        try plugin.onBoot(kernel: kernel)
        try plugin.onReady(kernel: kernel)
        try plugin.onShutdown(kernel: kernel)
        XCTAssertEqual(plugin.registeredToolNames, ["read_odt_document", "replace_odt_paragraph"])
    }

    // MARK: - PdfReaderPlugin

    func testPdfReaderPluginMetadata() {
        let plugin = PdfReaderPlugin()
        XCTAssertEqual(plugin.id, "com.coffic.quill.plugin.pdf-reader")
        XCTAssertEqual(plugin.order, 160)
        XCTAssertEqual(plugin.metadata.name, "PDF")
        XCTAssertEqual(plugin.activityBarItemID, "com.coffic.quill.plugin.pdf-reader.entry")
        XCTAssertEqual(PdfReaderPlugin.supportedFileExtensions, ["pdf"])
        XCTAssertEqual(PdfReaderPlugin.toolName, "read_pdf_document")
    }

    func testPdfReaderPluginBootRegistersReadOnlyTool() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = PdfReaderPlugin()
        try plugin.onBoot(kernel: harness.kernel)
        try plugin.onReady(kernel: harness.kernel)

        XCTAssertEqual(harness.toolManager.allTools().map(\.name), ["read_pdf_document"])
        XCTAssertTrue(harness.agentRules.isProviderRegistered(providerID: plugin.id))
        XCTAssertTrue(harness.activityBar.items.contains { $0.id == plugin.activityBarItemID })

        harness.activityBar.activateItem(id: nil)
        harness.activityBar.activateItem(id: plugin.activityBarItemID)

        try plugin.onShutdown(kernel: harness.kernel)
        XCTAssertTrue(harness.toolManager.allTools().isEmpty)
        XCTAssertTrue(harness.activityBar.items.isEmpty)
    }

    func testPdfReaderPluginOpensPdfAndRejectsOthers() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let pdf = harness.root.appendingPathComponent("doc.pdf")
        try FormatTestSupport.write(FormatTestSupport.makePDFData(pages: ["Page one"]), to: pdf)
        let other = harness.root.appendingPathComponent("doc.txt")
        try FormatTestSupport.write("text", to: other)

        let plugin = PdfReaderPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        XCTAssertTrue(harness.externalFiles.open(pdf))
        XCTAssertFalse(harness.externalFiles.open(other))
        XCTAssertEqual(harness.recents.items.count, 1)

        try plugin.onShutdown(kernel: harness.kernel)
    }

    func testPdfReaderPluginBootWithoutProvidersStillSucceeds() throws {
        let root = try FormatTestSupport.makeTemporaryDirectory("PdfPluginBare")
        defer { try? FileManager.default.removeItem(at: root) }
        let kernel = KernelCoreContainer()

        let plugin = PdfReaderPlugin()
        try plugin.onBoot(kernel: kernel)
        try plugin.onReady(kernel: kernel)
        try plugin.onShutdown(kernel: kernel)
    }
}
