import Combine
import KernelCore
import KitAgentTool
import PDFKit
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

/// PDF 阅读插件：只读。模型可以按页读取文字做总结/问答，但不能改写 PDF 本身。
@MainActor
public final class PdfReaderPlugin: SuperPlugin {
    public let id = "com.coffic.quill.plugin.pdf-reader"
    public let order = 160

    public let metadata = PluginMetadata(
        id: "com.coffic.quill.plugin.pdf-reader",
        name: "PDF",
        description: "Read and summarize PDF documents (read-only).",
        version: "1.0.0",
        category: .project,
        stage: .stable,
        policy: .alwaysOn
    )

    public static let supportedFileExtensions: Set<String> = FormatKind.pdf.supportedExtensions
    public static let toolName = "read_pdf_document"

    public let activityBarItemID = "com.coffic.quill.plugin.pdf-reader.entry"

    private var store: FormatDocumentStore?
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

        let store = FormatDocumentStore(
            kind: .pdf,
            recentsFileURL: pluginData.appendingPathComponent("recent-files.json", isDirectory: false)
        ) { url in
            try FormatDisplayLoader.text(for: .pdf, at: url)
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
                title: "PDF",
                systemImage: "doc.viewfinder",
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

        kernel.resolveProvider((any ToolManagerProviding).self)?
            .add(PdfReadDocumentTool(store: store), pluginID: id)
        kernel.resolveProvider((any AgentRuleProviding).self)?
            .addProvider(FormatAgentRules(providerID: id, kind: .pdf))
    }

    public func onReady(kernel: KernelCoreContainer) throws {
        // PDF 不抢占启动界面。
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        kernel.resolveProvider((any ExternalFileOpening).self)?
            .unregisterHandlers(pluginID: id)
        kernel.resolveProvider((any ActivityBarProviding).self)?
            .removeItems(ids: [activityBarItemID])
        recentsCancellable = nil
        recentDocuments?.remove(sourceID: id)
        recentDocuments = nil
        kernel.resolveProvider((any ToolManagerProviding).self)?
            .remove(id: Self.toolName)
        kernel.resolveProvider((any AgentRuleProviding).self)?
            .removeProvider(providerID: id)
        kernel.resolveProvider((any ContentViewProviding).self)?.setContentView(nil)
        kernel.resolveProvider((any ChatSectionProviding).self)?.setVisible(true)
        kernel.resolveProvider((any RootViewProviding).self)?.setContentHeaderViewHidden(false)
        store = nil
    }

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
        contentView?.setContentView(AnyView(PdfWorkspaceView(store: store)))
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

// MARK: - Read tool

struct PdfReadDocumentTool: SuperAgentTool, @unchecked Sendable {
    let name = "read_pdf_document"
    private let store: FormatDocumentStore

    init(store: FormatDocumentStore) {
        self.store = store
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            按页读取用户在 Quill 里当前打开的 PDF 的文字（PDF 只读，不能改写）。

            用于总结、问答、提取要点。参数：
            - start_page：起始页码，从 1 开始（可选，默认 1）
            - max_pages：本次最多返回多少页（可选，默认 10，上限 50）

            扫描件可能没有可提取的文字，此时应如实告知用户。
            """
        case .english:
            return """
            Read the text of the PDF the user has open in Quill, page by page (PDF is read-only).

            Parameters: start_page (1-based, default 1), max_pages (default 10, max 50).
            Scanned PDFs may contain no extractable text.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "start_page": [
                    "type": "integer",
                    "description": language == .chinese ? "起始页码，从 1 开始" : "1-based first page",
                    "minimum": 1,
                ],
                "max_pages": [
                    "type": "integer",
                    "description": language == .chinese ? "最多返回的页数（默认 10，上限 50）" : "Max pages (default 10, max 50)",
                    "minimum": 1,
                    "maximum": 50,
                ],
            ],
            "required": [],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let start = (arguments["start_page"]?.value as? Int) ?? 1
        return start > 1 ? "读取 PDF（从第 \(start) 页起）" : "读取当前 PDF"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { .safe }
    var executionCapability: ToolExecutionCapability { .parallelReadOnly }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let start = max((arguments["start_page"]?.value as? Int) ?? 1, 1)
        let maxPages = min(max((arguments["max_pages"]?.value as? Int) ?? 10, 1), 50)
        return try await MainActor.run {
            guard let document = store.activeDocument else { throw PdfToolError.noDocument }
            guard let pdf = PDFDocument(url: document.url) else {
                throw PdfToolError.unreadable(document.url.lastPathComponent)
            }
            let pageCount = pdf.pageCount
            let lower = min(start - 1, pageCount)
            let upper = min(lower + maxPages, pageCount)

            var output = """
                ## \(document.url.lastPathComponent)

                - Path: `\(document.url.path)`
                - Pages: \(pageCount)
                - Showing: \(lower + 1)–\(upper)

                """
            for index in lower..<upper {
                guard let page = pdf.page(at: index) else { continue }
                let text = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let body = text.isEmpty ? "（本页没有可提取的文字，可能是扫描图片）" : String(text.prefix(4000))
                output += "\n--- Page \(index + 1) ---\n\(body)\n"
            }
            if upper < pageCount {
                output += "\n… 已截断，剩余 \(pageCount - upper) 页；调大 max_pages 或从 start_page=\(upper + 1) 继续。"
            }
            return output
        }
    }
}

enum PdfToolError: Error, LocalizedError {
    case noDocument
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .noDocument:
            return "当前没有打开的 PDF 文档。请先在 Quill 中打开一个 PDF 文件。"
        case .unreadable(let name):
            return "无法解析 PDF：\(name)"
        }
    }
}

// MARK: - Workspace

public struct PdfWorkspaceView: View {
    @ObservedObject private var store: FormatDocumentStore

    public init(store: FormatDocumentStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            FormatTabStrip(store: store)
            Divider()
            if let document = store.activeDocument {
                PdfKitView(url: document.url)
                    .id(document.url)
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("quill.pdf.workspace")
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.viewfinder")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text("打开一个 PDF 文件")
                .font(.title3.weight(.medium))
            Text(FormatKind.pdf.emptyHint)
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("选择文件…") {
                FormatFilePicker.present(kind: .pdf) { url in
                    guard let url else { return }
                    store.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .accessibilityIdentifier("quill.pdf.empty")
    }
}

private struct PdfKitView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = true
        view.document = PDFDocument(url: url)
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        if view.document?.documentURL != url {
            view.document = PDFDocument(url: url)
        }
    }
}
