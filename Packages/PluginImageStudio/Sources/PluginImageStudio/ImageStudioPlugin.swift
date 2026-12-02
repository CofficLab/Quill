import AppKit
import Combine
import KernelCore
import ProviderActivityBar
import ProviderChatSection
import ProviderContentView
import ProviderExternalFile
import ProviderRailView
import ProviderRootView
import ProviderStorage
import ProviderToolManager
import SwiftUI
import UniformTypeIdentifiers

/// 图像工作区插件：与 Word、Markdown 并列的另一个文档类型。
///
/// 一个 ActivityBar 入口（图标栏隐藏，仅用于激活派发）+ 主内容区，
/// 右侧保留 LumiChat 对话，Agent 通过工具直接编辑当前图片。
@MainActor
public final class ImageStudioPlugin: SuperPlugin {
    public let id = "com.coffic.quill.plugin.image-studio"
    public let order = 120

    public let metadata = PluginMetadata(
        id: "com.coffic.quill.plugin.image-studio",
        name: "Image Studio",
        description: "View and edit images with the assistant on the right.",
        version: "1.0.0",
        category: .project,
        stage: .stable,
        policy: .alwaysOn
    )

    public static let activityBarItemID = "com.coffic.quill.plugin.image-studio.entry"

    private var model: ImageStudioModel?
    private weak var activityBar: (any ActivityBarProviding)?
    private weak var recentDocuments: (any RecentDocumentsProviding)?
    private var recentsCancellable: AnyCancellable?

    public init() {}

    public static let supportedFileExtensions: [String] = {
        let preferredExtensions = ["png", "jpg", "jpeg", "heic", "tiff", "gif", "bmp", "webp"]
        let known = Set(UTType.image.tags[.filenameExtension] ?? [])
        let matching = preferredExtensions.filter { known.contains($0) }
        return matching.isEmpty ? preferredExtensions : matching
    }()

    public func onBoot(kernel: KernelCoreContainer) throws {
        let storage = kernel.resolveProvider((any StorageProviding).self)
        let dataDirectory = storage?.pluginDataDirectory(for: id)
            ?? FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Quill/PluginData", isDirectory: true)
        let model = ImageStudioModel(
            recentsFileURL: dataDirectory.appendingPathComponent("recent-images.json", isDirectory: false),
            exportDirectory: dataDirectory.appendingPathComponent("exports", isDirectory: true)
        )
        self.model = model

        // 把最近列表上报到宿主统一的「最近打开」目录（首次订阅即同步当前值）。
        let recentDocuments = kernel.resolveProvider((any RecentDocumentsProviding).self)
        self.recentDocuments = recentDocuments
        recentsCancellable = model.$recents
            .sink { [weak self] recents in
                MainActor.assumeIsolated {
                    guard let self, let catalog = self.recentDocuments else { return }
                    catalog.replace(sourceID: self.id, urls: recents.map(\.url))
                }
            }

        let activityBar = kernel.resolveProvider((any ActivityBarProviding).self)
        self.activityBar = activityBar
        activityBar?.addItems([
            ActivityBarItem(
                id: Self.activityBarItemID,
                title: "图片",
                systemImage: "photo",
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
                guard Self.isImageURL(url), model.open(url: url) else { return false }
                // 从 Finder 双击图片时 App 可能还没激活过，这里主动切到图片工作区。
                self.activityBar?.activateItem(id: Self.activityBarItemID)
                return true
            }

        if let toolManager = kernel.resolveProvider((any ToolManagerProviding).self) {
            toolManager.add(GetImageStateTool(model: model), pluginID: id)
            toolManager.add(EditImageTool(model: model), pluginID: id)
            toolManager.add(RemoveBackgroundTool(model: model), pluginID: id)
            toolManager.add(UndoEditTool(model: model), pluginID: id)
            toolManager.add(ResetImageTool(model: model), pluginID: id)
            toolManager.add(ExportImageTool(model: model), pluginID: id)
        }
    }

    public func onReady(kernel: KernelCoreContainer) throws {
        // Quill 的默认入口是 Word 编辑器；图片工作区只在用户点击入口、
        // 或从 Finder 打开图片（外部文件处理器里主动激活）时接管内容区。
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        kernel.resolveProvider((any ExternalFileOpening).self)?
            .unregisterHandlers(pluginID: id)
        kernel.resolveProvider((any ActivityBarProviding).self)?
            .removeItems(ids: [Self.activityBarItemID])
        recentsCancellable = nil
        recentDocuments?.remove(sourceID: id)
        recentDocuments = nil
        let toolManager = kernel.resolveProvider((any ToolManagerProviding).self)
        for toolID in ["get_image_state", "edit_image", "remove_background", "undo_edit", "reset_image", "export_image"] {
            toolManager?.remove(id: toolID)
        }
        kernel.resolveProvider((any ContentViewProviding).self)?.setContentView(nil)
        kernel.resolveProvider((any ChatSectionProviding).self)?.setVisible(true)
        kernel.resolveProvider((any RootViewProviding).self)?.setContentHeaderViewHidden(false)
        model = nil
    }

    // MARK: - Activation

    private func activate(model: ImageStudioModel, kernel: KernelCoreContainer) {
        model.showSampleIfNeeded()
        let contentView = kernel.resolveProvider((any ContentViewProviding).self)
        let chat = kernel.resolveProvider((any ChatSectionProviding).self)
        let rootView = kernel.resolveProvider((any RootViewProviding).self)
        let railView = kernel.resolveProvider((any RailViewProviding).self)

        // 图像工作区占据主内容区，对话尾栏保留在右侧：LLM 通过工具编辑当前图片。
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
        contentView?.setContentView(AnyView(ImageStudioWorkspaceView(model: model)))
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

    private static func isImageURL(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .image)
    }
}
