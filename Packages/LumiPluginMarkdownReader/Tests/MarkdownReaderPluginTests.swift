import Foundation
import KernelCore
import ProviderActivityBar
import ProviderAgentRules
import ProviderChatSection
import ProviderContentView
import ProviderExternalFile
import ProviderRailView
import ProviderRootView
import ProviderStorage
import ProviderToolManager
import SwiftUI
import Testing
@testable import PluginMarkdownReader

/// 只记录主内容区被赋予的视图，避免依赖 `DefaultContentViewProviding` 的内部渲染状态。
@MainActor
private final class RecordingContentViewProviding: ContentViewProviding {
    private(set) var assignedViews: [AnyView?] = []

    /// 最近一次赋予的视图；从未赋值时为 nil。
    var lastAssignedView: AnyView? { assignedViews.last ?? nil }

    func setContentView(_ view: AnyView?) {
        assignedViews.append(view)
    }

    func makeContentView() -> AnyView {
        AnyView(EmptyView())
    }
}

@Suite("MarkdownReaderPlugin")
@MainActor
struct MarkdownReaderPluginTests {

    // MARK: - Helpers

    private struct Context {
        let workspace: TemporaryWorkspace
        let kernel: KernelCoreContainer
        let storage: DefaultStorageProvider
        let activityBar: DefaultActivityBarProviding
        let chat: DefaultChatSectionProviding
        let contentView: RecordingContentViewProviding
        let railView: DefaultRailViewProviding
        let rootView: DefaultRootViewProviding
        let externalFiles: DefaultExternalFileOpening
        let recentDocuments: DefaultRecentDocumentsProviding
        let toolManager: DefaultToolManagerProviding
        let agentRules: DefaultAgentRuleProvider
        let plugin: MarkdownReaderPlugin
    }

    private func makeContext(registerProviders: Bool = true) throws -> Context {
        let workspace = try TemporaryWorkspace()
        let kernel = KernelCoreContainer()
        let storage = DefaultStorageProvider(dataRootDirectory: workspace.url("data"))
        let activityBar = DefaultActivityBarProviding()
        let chat = DefaultChatSectionProviding()
        let contentView = RecordingContentViewProviding()
        let railView = DefaultRailViewProviding()
        let rootView = DefaultRootViewProviding()
        let externalFiles = DefaultExternalFileOpening()
        let recentDocuments = DefaultRecentDocumentsProviding()
        let toolManager = DefaultToolManagerProviding()
        let agentRules = DefaultAgentRuleProvider()

        if registerProviders {
            try kernel.registerProvider((any StorageProviding).self, storage)
            try kernel.registerProvider((any ActivityBarProviding).self, activityBar)
            try kernel.registerProvider((any ChatSectionProviding).self, chat)
            try kernel.registerProvider((any ContentViewProviding).self, contentView)
            try kernel.registerProvider((any RailViewProviding).self, railView)
            try kernel.registerProvider((any RootViewProviding).self, rootView)
            try kernel.registerProvider((any ExternalFileOpening).self, externalFiles)
            try kernel.registerProvider((any RecentDocumentsProviding).self, recentDocuments)
            try kernel.registerProvider((any ToolManagerProviding).self, toolManager)
            try kernel.registerProvider((any AgentRuleProviding).self, agentRules)
        }

        return Context(
            workspace: workspace,
            kernel: kernel,
            storage: storage,
            activityBar: activityBar,
            chat: chat,
            contentView: contentView,
            railView: railView,
            rootView: rootView,
            externalFiles: externalFiles,
            recentDocuments: recentDocuments,
            toolManager: toolManager,
            agentRules: agentRules,
            plugin: MarkdownReaderPlugin()
        )
    }

    private func entryItem(_ context: Context) throws -> ActivityBarItem {
        try #require(
            context.activityBar.items.first { $0.id == MarkdownReaderPlugin.activityBarItemID }
        )
    }

    // MARK: - 元数据

    @Test("插件标识、顺序与元数据固定")
    func pluginMetadataIsStable() {
        let plugin = MarkdownReaderPlugin()

        #expect(plugin.id == "com.coffic.quill.plugin.markdown-reader")
        #expect(plugin.order == 110)
        #expect(plugin.metadata.id == plugin.id)
        #expect(plugin.metadata.name == "Markdown")
        #expect(plugin.metadata.description == "Read Markdown documents with GitHub-flavored rendering.")
        #expect(plugin.metadata.version == "1.0.0")
        #expect(plugin.metadata.category == .project)
        #expect(plugin.metadata.stage == .stable)
        #expect(plugin.metadata.policy == .alwaysOn)
        #expect(
            MarkdownReaderPlugin.activityBarItemID
                == "com.coffic.quill.plugin.markdown-reader.entry"
        )
        #expect(MarkdownReaderPlugin.supportedFileExtensions == MarkdownReaderModel.supportedExtensions)
    }

    // MARK: - onBoot

    @Test("启动后注册 ActivityBar 入口")
    func bootRegistersActivityBarEntry() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        let item = try entryItem(context)
        #expect(item.title == "Markdown")
        #expect(item.systemImage == "doc.plaintext")
        #expect(item.order == 110)
        #expect(item.ownerPluginID == context.plugin.id)
        #expect(context.activityBar.items.count == 1)
    }

    @Test("启动后注册只读与改写两个 Agent 工具")
    func bootRegistersAgentTools() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        let names = context.toolManager.allTools().map(\.name)
        #expect(names == ["read_markdown_document", "replace_markdown_document"])
        #expect(context.toolManager.tool(named: "read_markdown_document") != nil)
        #expect(context.toolManager.tool(named: "replace_markdown_document") != nil)

        let grouped = context.toolManager.toolsGroupedByPlugin()
        #expect(grouped.count == 1)
        #expect(grouped[0].pluginID == context.plugin.id)
    }

    @Test("启动后注册文档编辑规则")
    func bootRegistersAgentRules() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        #expect(context.agentRules.isProviderRegistered(providerID: context.plugin.id))
        #expect(context.agentRules.allRules().map(\.id) == ["\(context.plugin.id).document-editing"])
    }

    @Test("启动后把最近列表上报到宿主目录")
    func bootPublishesRecentsToHostCatalog() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        #expect(context.recentDocuments.items.isEmpty)

        let url = try context.workspace.write("# hi", to: "notes.md")
        #expect(context.externalFiles.open(url))

        #expect(context.recentDocuments.items.map(\.name) == ["notes.md"])
    }

    @Test("最近列表落盘到插件数据目录")
    func bootStoresRecentsInPluginDataDirectory() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        let url = try context.workspace.write("# hi", to: "notes.md")
        #expect(context.externalFiles.open(url))

        let recents = context.storage
            .pluginDataDirectory(for: context.plugin.id)
            .appendingPathComponent("recent-files.json")
        #expect(FileManager.default.fileExists(atPath: recents.path))
        let paths = try JSONDecoder().decode([String].self, from: Data(contentsOf: recents))
        #expect(paths == [standardizedURL(url).path])
    }

    @Test("没有任何 Provider 时启动也不会崩溃")
    func bootWithoutProvidersIsSafe() throws {
        let context = try makeContext(registerProviders: false)
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        #expect(context.activityBar.items.isEmpty)
        #expect(context.toolManager.allTools().isEmpty)
        #expect(context.agentRules.contributors.isEmpty)
        #expect(context.recentDocuments.items.isEmpty)
        #expect(context.contentView.assignedViews.isEmpty)
    }

    @Test("onReady 不改变任何已注册贡献")
    func onReadyKeepsContributions() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        let toolsBefore = context.toolManager.allTools().map(\.name)

        try context.plugin.onReady(kernel: context.kernel)

        #expect(context.toolManager.allTools().map(\.name) == toolsBefore)
        #expect(context.activityBar.items.count == 1)
        #expect(context.agentRules.isProviderRegistered(providerID: context.plugin.id))
    }

    // MARK: - 外部文件

    @Test("外部打开 Markdown 文件会被接管并激活入口")
    func externalFileHandlerOpensMarkdown() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        context.activityBar.activateItem(id: nil)
        #expect(context.activityBar.activeItemID == nil)

        let url = try context.workspace.write("# hi", to: "finder.md")
        #expect(context.externalFiles.open(url) == true)
        #expect(context.activityBar.activeItemID == MarkdownReaderPlugin.activityBarItemID)
        #expect(context.recentDocuments.items.map(\.name) == ["finder.md"])
    }

    @Test("外部打开非 Markdown 文件被拒绝")
    func externalFileHandlerDeclinesUnsupportedFile() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        let url = try context.workspace.write("plain", to: "finder.txt")
        #expect(context.externalFiles.open(url) == false)
        #expect(context.recentDocuments.items.isEmpty)
    }

    @Test("外部打开不存在的 Markdown 文件被拒绝")
    func externalFileHandlerDeclinesMissingFile() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)

        #expect(context.externalFiles.open(context.workspace.url("ghost.md")) == false)
        #expect(context.recentDocuments.items.isEmpty)
    }

    // MARK: - 激活与退出

    @Test("入口激活时接管主内容区并隐藏内容头部")
    func activationTakesOverContentView() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        let item = try entryItem(context)
        item.onActivationChanged(.activated)

        #expect(context.contentView.assignedViews.isEmpty == false)
        #expect(context.contentView.lastAssignedView != nil)
        #expect(context.chat.isVisible)
        #expect(context.chat.isContextActive)
        #expect(context.rootView.isContentHeaderViewHidden)
        #expect(context.railView.visibleCategories == [.project])
    }

    @Test("入口退出时把内容区与可见性交还给宿主")
    func deactivationRestoresHostChrome() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        let item = try entryItem(context)
        item.onActivationChanged(.activated)
        item.onActivationChanged(.deactivated)

        #expect(context.contentView.lastAssignedView == nil)
        #expect(context.chat.isVisible)
        #expect(context.rootView.isContentHeaderViewHidden == false)
        #expect(context.railView.visibleCategories == Set(RailViewCategory.allCases))
    }

    @Test("通过 ActivityBar 切换入口同样触发激活与退出")
    func activityBarSwitchTriggersActivation() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        // onBoot 时入口已是激活态，这里显式走一遍状态机。
        context.activityBar.activateItem(id: nil)
        #expect(context.activityBar.activeItemID == nil)
        #expect(context.rootView.isContentHeaderViewHidden == false)

        context.activityBar.activateItem(id: MarkdownReaderPlugin.activityBarItemID)
        #expect(context.activityBar.activeItemID == MarkdownReaderPlugin.activityBarItemID)
        #expect(context.rootView.isContentHeaderViewHidden)
    }

    // MARK: - onShutdown

    @Test("卸载时撤回入口、工具、规则、文件处理器与最近记录")
    func shutdownWithdrawsEveryContribution() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        let url = try context.workspace.write("# hi", to: "notes.md")
        #expect(context.externalFiles.open(url))
        #expect(context.recentDocuments.items.isEmpty == false)

        try context.plugin.onShutdown(kernel: context.kernel)

        #expect(context.activityBar.items.isEmpty)
        #expect(context.toolManager.allTools().isEmpty)
        #expect(context.agentRules.isProviderRegistered(providerID: context.plugin.id) == false)
        #expect(context.recentDocuments.items.isEmpty)
        #expect(context.externalFiles.open(url) == false)
        #expect(context.contentView.lastAssignedView == nil)
        #expect(context.chat.isVisible)
        #expect(context.rootView.isContentHeaderViewHidden == false)
    }

    @Test("卸载后再次启动可以重新注册全部贡献")
    func rebootAfterShutdownRestoresContributions() throws {
        let context = try makeContext()
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        try context.plugin.onShutdown(kernel: context.kernel)
        try context.plugin.onBoot(kernel: context.kernel)

        #expect(context.activityBar.items.count == 1)
        #expect(context.toolManager.allTools().count == 2)
        #expect(context.agentRules.isProviderRegistered(providerID: context.plugin.id))
    }

    @Test("没有任何 Provider 时卸载也不会崩溃")
    func shutdownWithoutProvidersIsSafe() throws {
        let context = try makeContext(registerProviders: false)
        defer { context.workspace.destroy() }

        try context.plugin.onBoot(kernel: context.kernel)
        try context.plugin.onShutdown(kernel: context.kernel)

        #expect(context.activityBar.items.isEmpty)
        #expect(context.recentDocuments.items.isEmpty)
    }
}
