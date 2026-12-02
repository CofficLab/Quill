import Combine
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

/// Word 文档编辑插件：Quill 的默认业务入口。
///
/// 一个 ActivityBar 入口（图标栏隐藏，仅用于激活派发）+ 一个主内容区；激活时接管
/// Workbench 主内容，右侧保留 LLM 对话，让用户用自然语言指挥文档修改。
@MainActor
public final class DocxEditorPlugin: SuperPlugin {
    public let id = "com.coffic.quill.plugin.docx-editor"
    public let order = 100

    public let metadata = PluginMetadata(
        id: "com.coffic.quill.plugin.docx-editor",
        name: "Word",
        description: "Edit Word documents through conversation with an LLM.",
        version: "1.0.0",
        category: .project,
        stage: .stable,
        policy: .alwaysOn
    )

    public static let activityBarItemID = "com.coffic.quill.plugin.docx-editor.entry"
    public static let supportedFileExtensions = DocxEditorModel.supportedExtensions

    static let toolNames = [
        "read_word_document",
        "replace_paragraph_text",
        "insert_paragraph_after",
        "delete_paragraph",
        "export_word_pdf",
    ]

    private var model: DocxEditorModel?
    private weak var activityBar: (any ActivityBarProviding)?
    private weak var recentDocuments: (any RecentDocumentsProviding)?
    private var recentsCancellable: AnyCancellable?

    public init() {}

    public func onBoot(kernel: KernelCoreContainer) throws {
        let storage = kernel.resolveProvider((any StorageProviding).self)
        let pluginData = storage?.pluginDataDirectory(for: id)
            ?? FileManager.default.temporaryDirectory
                .appendingPathComponent("Quill", isDirectory: true)
                .appendingPathComponent(id, isDirectory: true)

        let model = DocxEditorModel(
            recentsFileURL: pluginData.appendingPathComponent("recent-files.json", isDirectory: false),
            conversionDirectory: pluginData.appendingPathComponent("converted", isDirectory: true)
        )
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
                title: "Word",
                systemImage: "doc.richtext",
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
                // 从 Finder 双击时 App 可能还没被激活过，这里主动切到文档入口。
                self.activityBar?.activateItem(id: Self.activityBarItemID)
                return true
            }

        registerAgentCapabilities(kernel: kernel, model: model, pluginData: pluginData)
    }

    /// 把「当前文档」的段落级读写能力交给 Agent，并注入编辑规则。
    private func registerAgentCapabilities(
        kernel: KernelCoreContainer,
        model: DocxEditorModel,
        pluginData: URL
    ) {
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: pluginData.appendingPathComponent("document-backups", isDirectory: true)
        )

        if let toolManager = kernel.resolveProvider((any ToolManagerProviding).self) {
            toolManager.add(DocxReadDocumentTool(access: access), pluginID: id)
            toolManager.add(DocxReplaceParagraphTool(access: access), pluginID: id)
            toolManager.add(DocxInsertParagraphTool(access: access), pluginID: id)
            toolManager.add(DocxDeleteParagraphTool(access: access), pluginID: id)
            toolManager.add(DocxExportPdfTool(access: access), pluginID: id)
        }

        kernel.resolveProvider((any AgentRuleProviding).self)?
            .addProvider(DocxEditorAgentRules(providerID: id))
    }

    public func onReady(kernel: KernelCoreContainer) throws {
        // Quill 是单入口编辑器：启动后直接进入文档工作区，不让用户面对空白主内容。
        activityBar?.activateItem(id: Self.activityBarItemID)
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        kernel.resolveProvider((any ExternalFileOpening).self)?
            .unregisterHandlers(pluginID: id)
        kernel.resolveProvider((any ActivityBarProviding).self)?
            .removeItems(ids: [Self.activityBarItemID])
        recentsCancellable = nil
        recentDocuments?.remove(sourceID: id)
        recentDocuments = nil
        if let toolManager = kernel.resolveProvider((any ToolManagerProviding).self) {
            for name in Self.toolNames {
                toolManager.remove(id: name)
            }
        }
        kernel.resolveProvider((any AgentRuleProviding).self)?
            .removeProvider(providerID: id)
        kernel.resolveProvider((any ContentViewProviding).self)?.setContentView(nil)
        kernel.resolveProvider((any ChatSectionProviding).self)?.setVisible(true)
        kernel.resolveProvider((any RootViewProviding).self)?.setContentHeaderViewHidden(false)
        model = nil
    }

    // MARK: - Activation

    private func activate(model: DocxEditorModel, kernel: KernelCoreContainer) {
        let contentView = kernel.resolveProvider((any ContentViewProviding).self)
        let chat = kernel.resolveProvider((any ChatSectionProviding).self)
        let rootView = kernel.resolveProvider((any RootViewProviding).self)
        let railView = kernel.resolveProvider((any RailViewProviding).self)

        // 文档占据主内容区，对话尾栏保留在右侧：LLM 通过段落工具改当前文档。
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
        contentView?.setContentView(AnyView(DocxWorkspaceView(model: model)))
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
