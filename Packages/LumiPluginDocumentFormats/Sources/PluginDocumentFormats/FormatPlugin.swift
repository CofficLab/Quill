import Combine
import KernelCore
import KitAgentTool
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

/// 轻量格式的统一插件：纯文本、ODT、HTML、RTF 各自一个实例，
/// 共享「入口 + 只读预览 + 对话编辑」的结构，只在工具与加载方式上不同。
@MainActor
public final class FormatPlugin: SuperPlugin {
    public let id: String
    public let order: Int
    public let metadata: PluginMetadata

    public let kind: FormatKind
    public static let supportedFileExtensionsForPlainText: Set<String> = FormatKind.plainText.supportedExtensions
    public static let supportedFileExtensionsForODT: Set<String> = FormatKind.odt.supportedExtensions
    public static let supportedFileExtensionsForHTML: Set<String> = FormatKind.html.supportedExtensions
    public static let supportedFileExtensionsForRTF: Set<String> = FormatKind.rtf.supportedExtensions

    public var activityBarItemID: String { "\(id).entry" }
    public var supportedFileExtensions: Set<String> { kind.supportedExtensions }

    private var store: FormatDocumentStore?
    private weak var activityBar: (any ActivityBarProviding)?
    private weak var recentDocuments: (any RecentDocumentsProviding)?
    private var recentsCancellable: AnyCancellable?

    public init(kind: FormatKind) {
        precondition(kind != .pdf, "PDF 使用 PdfReaderPlugin")
        self.kind = kind
        self.id = "com.coffic.quill.plugin.format.\(kind.rawValue)"
        self.order = Self.order(for: kind)
        self.metadata = PluginMetadata(
            id: id,
            name: kind.displayName,
            description: Self.metadataDescription(for: kind),
            version: "1.0.0",
            category: .project,
            stage: .stable,
            policy: .alwaysOn
        )
    }

    private static func order(for kind: FormatKind) -> Int {
        switch kind {
        case .plainText: return 120
        case .odt: return 130
        case .html: return 140
        case .rtf: return 150
        case .pdf: return 160
        }
    }

    private static func metadataDescription(for kind: FormatKind) -> String {
        switch kind {
        case .plainText: return "Read and rewrite plain text, source, and subtitle files."
        case .odt: return "Edit OpenDocument text documents through conversation."
        case .html: return "Edit HTML documents block by block."
        case .rtf: return "Edit RTF documents paragraph by paragraph."
        case .pdf: return "Read and summarize PDF documents (read-only)."
        }
    }

    // MARK: - Boot

    public func onBoot(kernel: KernelCoreContainer) throws {
        let storage = kernel.resolveProvider((any StorageProviding).self)
        let pluginData = storage?.pluginDataDirectory(for: id)
            ?? FileManager.default.temporaryDirectory
                .appendingPathComponent("Quill", isDirectory: true)
                .appendingPathComponent(id, isDirectory: true)

        let formatKind = kind
        let store = FormatDocumentStore(
            kind: formatKind,
            recentsFileURL: pluginData.appendingPathComponent("recent-files.json", isDirectory: false)
        ) { url in
            try FormatDisplayLoader.text(for: formatKind, at: url)
        }
        self.store = store

        // 把最近列表上报到宿主统一的「最近打开」目录（首次订阅即同步当前值）。
        let recentDocuments = kernel.resolveProvider((any RecentDocumentsProviding).self)
        self.recentDocuments = recentDocuments
        recentsCancellable = store.$recentFiles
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
                id: activityBarItemID,
                title: kind.displayName,
                systemImage: kind.entryIcon,
                order: order,
                ownerPluginID: id
            ) { [weak self] state in
                guard let self, let store = self.store else { return }
                switch state {
                case .activated:
                    self.activate(store: store, kernel: kernel)
                case .deactivated:
                    self.deactivate(kernel: kernel)
                }
            },
        ])

        kernel.resolveProvider((any ExternalFileOpening).self)?
            .registerHandler(pluginID: id) { [weak self] url in
                guard let self, let store = self.store else { return false }
                guard store.open(url) else { return false }
                self.activityBar?.activateItem(id: self.activityBarItemID)
                return true
            }

        registerAgentCapabilities(kernel: kernel, store: store, pluginData: pluginData)
    }

    public var registeredToolNames: [String] {
        let config = toolConfig
        switch kind {
        case .plainText, .odt, .html, .rtf:
            return [config.readToolName, config.replaceToolName]
        case .pdf:
            return []
        }
    }

    private var toolConfig: FormatToolConfig {
        switch kind {
        case .plainText:
            return FormatToolConfig(
                formatName: "纯文本",
                extensionsText: ".txt / .tex / .srt / .vtt",
                readToolName: "read_text_document",
                replaceToolName: "replace_text_document",
                blockNoun: "行"
            )
        case .odt:
            return FormatToolConfig(
                formatName: "ODT",
                extensionsText: ".odt / .fodt",
                readToolName: "read_odt_document",
                replaceToolName: "replace_odt_paragraph",
                blockNoun: "段落"
            )
        case .html:
            return FormatToolConfig(
                formatName: "HTML",
                extensionsText: ".html / .htm",
                readToolName: "read_html_document",
                replaceToolName: "replace_html_block",
                blockNoun: "文本块"
            )
        case .rtf:
            return FormatToolConfig(
                formatName: "RTF",
                extensionsText: ".rtf",
                readToolName: "read_rtf_document",
                replaceToolName: "replace_rtf_paragraph",
                blockNoun: "段落"
            )
        case .pdf:
            return FormatToolConfig(
                formatName: "PDF",
                extensionsText: ".pdf",
                readToolName: "read_pdf_document",
                replaceToolName: "",
                blockNoun: "页"
            )
        }
    }

    private func registerAgentCapabilities(
        kernel: KernelCoreContainer,
        store: FormatDocumentStore,
        pluginData: URL
    ) {
        let access = FormatDocumentAccess(
            store: store,
            backupDirectory: pluginData.appendingPathComponent("document-backups", isDirectory: true),
            formatName: kind.displayName
        )

        if let toolManager = kernel.resolveProvider((any ToolManagerProviding).self) {
            for tool in makeTools(access: access) {
                toolManager.add(tool, pluginID: id)
            }
        }

        kernel.resolveProvider((any AgentRuleProviding).self)?
            .addProvider(FormatAgentRules(providerID: id, kind: kind))
    }

    private func makeTools(access: FormatDocumentAccess) -> [any SuperAgentTool] {
        let config = toolConfig
        switch kind {
        case .plainText:
            return [
                LineDocumentReadTool(name: config.readToolName, config: config, access: access),
                WholeTextReplaceTool(name: config.replaceToolName, config: config, access: access),
            ]
        case .odt:
            return blockTools(access: access, config: config, loader: FormatBlocks.odt, replacer: FormatBlocks.replaceOdt)
        case .html:
            return blockTools(access: access, config: config, loader: FormatBlocks.html, replacer: FormatBlocks.replaceHtml)
        case .rtf:
            return blockTools(access: access, config: config, loader: FormatBlocks.rtf, replacer: FormatBlocks.replaceRtf)
        case .pdf:
            return []
        }
    }

    private func blockTools(
        access: FormatDocumentAccess,
        config: FormatToolConfig,
        loader: @escaping @Sendable (URL) throws -> [DocumentBlock],
        replacer: @escaping @Sendable (URL, Int, String) throws -> String
    ) -> [any SuperAgentTool] {
        [
            BlockReadTool(name: config.readToolName, config: config, access: access, loader: loader),
            BlockReplaceTool(name: config.replaceToolName, config: config, access: access, replacer: replacer),
        ]
    }

    public func onReady(kernel: KernelCoreContainer) throws {
        // 各格式入口不抢占启动界面：Word 是 Quill 的默认入口。
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        kernel.resolveProvider((any ExternalFileOpening).self)?
            .unregisterHandlers(pluginID: id)
        kernel.resolveProvider((any ActivityBarProviding).self)?
            .removeItems(ids: [activityBarItemID])
        recentsCancellable = nil
        recentDocuments?.remove(sourceID: id)
        recentDocuments = nil
        if let toolManager = kernel.resolveProvider((any ToolManagerProviding).self) {
            for name in registeredToolNames {
                toolManager.remove(id: name)
            }
        }
        kernel.resolveProvider((any AgentRuleProviding).self)?
            .removeProvider(providerID: id)
        kernel.resolveProvider((any ContentViewProviding).self)?.setContentView(nil)
        kernel.resolveProvider((any ChatSectionProviding).self)?.setVisible(true)
        kernel.resolveProvider((any RootViewProviding).self)?.setContentHeaderViewHidden(false)
        store = nil
    }

    // MARK: - Activation

    private func activate(store: FormatDocumentStore, kernel: KernelCoreContainer) {
        let contentView = kernel.resolveProvider((any ContentViewProviding).self)
        let chat = kernel.resolveProvider((any ChatSectionProviding).self)
        let rootView = kernel.resolveProvider((any RootViewProviding).self)
        let railView = kernel.resolveProvider((any RailViewProviding).self)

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
        contentView?.setContentView(AnyView(FormatWorkspaceView(store: store)))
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
