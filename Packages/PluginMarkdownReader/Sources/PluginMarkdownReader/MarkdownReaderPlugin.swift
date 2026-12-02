import Combine
import KernelCore
import ProviderActivityBar
import ProviderChatSection
import ProviderContentView
import ProviderExternalFile
import ProviderRailView
import ProviderRootView
import ProviderAgentRules
import ProviderStorage
import ProviderToolManager
import SwiftUI

/// Markdown 阅读插件：与 Word 编辑器并列的另一个文档类型。
///
/// 一个 ActivityBar 入口（图标栏隐藏，仅用于激活派发）+ 一个主内容区，激活时接管
/// Workbench 的主内容，退出时把内容与可见性交还给宿主。
@MainActor
public final class MarkdownReaderPlugin: SuperPlugin {
    public let id = "com.coffic.quill.plugin.markdown-reader"
    public let order = 110

    public let metadata = PluginMetadata(
        id: "com.coffic.quill.plugin.markdown-reader",
        name: "Markdown",
        description: "Read Markdown documents with GitHub-flavored rendering.",
        version: "1.0.0",
        category: .project,
        stage: .stable,
        policy: .alwaysOn
    )

    public static let activityBarItemID = "com.coffic.quill.plugin.markdown-reader.entry"

    private var model: MarkdownReaderModel?
    private weak var activityBar: (any ActivityBarProviding)?
    private weak var recentDocuments: (any RecentDocumentsProviding)?
    private var recentsCancellable: AnyCancellable?

    public init() {}

    public static let supportedFileExtensions = MarkdownReaderModel.supportedExtensions

    public func onBoot(kernel: KernelCoreContainer) throws {
        let storage = kernel.resolveProvider((any StorageProviding).self)
        let recentsFile = storage?
            .pluginDataDirectory(for: id)
            .appendingPathComponent("recent-files.json", isDirectory: false)
        let model = MarkdownReaderModel(recentsFileURL: recentsFile)
        self.model = model

        // 把最近列表上报到宿主统一的「最近打开」目录（首次订阅即同步当前值）。
        let recentDocuments = kernel.resolveProvider((any RecentDocumentsProviding).self)
        self.recentDocuments = recentDocuments
        recentsCancellable = model.$recentFiles
            .sink { [weak self] urls in
                MainActor.assumeIsolated {
                    guard let self, let catalog = self.recentDocuments else { return }
                    catalog.replace(sourceID: self.id, urls: urls)
                }
            }

        let activityBar = kernel.resolveProvider((any ActivityBarProviding).self)
        self.activityBar = activityBar
        activityBar?.addItems([
            ActivityBarItem(
                id: Self.activityBarItemID,
                title: "Markdown",
                systemImage: "doc.plaintext",
                order: order,
                ownerPluginID: id
            ) { [weak self] state in
                guard let self, let model = self.model else { return }
                switch state {
                case .activated:
                    self.activate(model: model, kernel: kernel)
                case .deactivated:
                    self.deactivate(kernel: kernel)
                }
            },
        ])

        kernel.resolveProvider((any ExternalFileOpening).self)?
            .registerHandler(pluginID: id) { [weak self] url in
                guard let self, let model = self.model else { return false }
                guard model.open(url) else { return false }
                // 从 Finder 双击时 App 可能还没被激活过，这里主动切到阅读器入口。
                self.activityBar?.activateItem(id: Self.activityBarItemID)
                return true
            }

        registerAgentCapabilities(kernel: kernel, model: model, storage: storage)
    }

    /// 把「当前文档」的读写能力交给 Agent：只读工具 + 高风险改写工具 + 编辑规则。
    private func registerAgentCapabilities(
        kernel: KernelCoreContainer,
        model: MarkdownReaderModel,
        storage: (any StorageProviding)?
    ) {
        let backupDirectory = (storage?.pluginDataDirectory(for: id)
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("Quill", isDirectory: true))
            .appendingPathComponent("document-backups", isDirectory: true)
        let access = MarkdownDocumentAccess(model: model, backupDirectory: backupDirectory)

        if let toolManager = kernel.resolveProvider((any ToolManagerProviding).self) {
            toolManager.add(ReadDocumentTool(access: access), pluginID: id)
            toolManager.add(ReplaceDocumentTool(access: access), pluginID: id)
        }

        kernel.resolveProvider((any AgentRuleProviding).self)?
            .addProvider(MarkdownReaderAgentRules(providerID: id))
    }

    public func onReady(kernel: KernelCoreContainer) throws {
        // Quill 的默认入口是 Word 编辑器；Markdown 只在用户点击入口、
        // 或从 Finder 打开 md 文件（外部文件处理器里主动激活）时接管内容区。
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        kernel.resolveProvider((any ExternalFileOpening).self)?
            .unregisterHandlers(pluginID: id)
        kernel.resolveProvider((any ActivityBarProviding).self)?
            .removeItems(ids: [Self.activityBarItemID])
        recentsCancellable = nil
        recentDocuments?.remove(sourceID: id)
        recentDocuments = nil
        kernel.resolveProvider((any ToolManagerProviding).self)?
            .remove(id: "read_markdown_document")
        kernel.resolveProvider((any ToolManagerProviding).self)?
            .remove(id: "replace_markdown_document")
        kernel.resolveProvider((any AgentRuleProviding).self)?
            .removeProvider(providerID: id)
        kernel.resolveProvider((any ContentViewProviding).self)?.setContentView(nil)
        kernel.resolveProvider((any ChatSectionProviding).self)?.setVisible(true)
        kernel.resolveProvider((any RootViewProviding).self)?.setContentHeaderViewHidden(false)
        model = nil
    }

    // MARK: - Activation

    private func activate(model: MarkdownReaderModel, kernel: KernelCoreContainer) {
        let contentView = kernel.resolveProvider((any ContentViewProviding).self)
        let chat = kernel.resolveProvider((any ChatSectionProviding).self)
        let rootView = kernel.resolveProvider((any RootViewProviding).self)
        let railView = kernel.resolveProvider((any RailViewProviding).self)

        // 阅读器占据主内容区，对话尾栏保留在右侧：LLM 通过文档工具改当前文档。
        chat?.setVisible(true)
        chat?.setContextActive(true)
        chat?.setActiveContext(.defaultChat)
        chat?.activateWidthProfile(
            ownerID: id,
            recommended: ChatSectionWidth(minWidth: 300, idealWidth: 380, maxWidth: .infinity),
            store: nil
        )
        rootView?.setContentHeaderViewHidden(true)
        railView?.setVisibleCategories([.project])
        rootView?.setRailViewVisible(railView?.hasVisibleTabs ?? false)
        contentView?.setContentView(AnyView(MarkdownReaderWorkspaceView(model: model)))
    }

    private func deactivate(kernel: KernelCoreContainer) {
        let contentView = kernel.resolveProvider((any ContentViewProviding).self)
        let chat = kernel.resolveProvider((any ChatSectionProviding).self)
        let rootView = kernel.resolveProvider((any RootViewProviding).self)
        let railView = kernel.resolveProvider((any RailViewProviding).self)

        contentView?.setContentView(nil)
        chat?.deactivateWidthProfile(ownerID: id)
        chat?.setVisible(true)
        rootView?.setContentHeaderViewHidden(false)
        railView?.setVisibleCategories(Set(RailViewCategory.allCases))
        rootView?.setRailViewVisible(railView?.hasVisibleTabs ?? false)
    }
}
