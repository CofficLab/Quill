import AppKit
import DocxKit
import Foundation
import UniformTypeIdentifiers

/// 编辑器的文档模型：打开中的文档、当前文档与最近打开列表。
///
/// 段落结构来自 `DocxKit`，模型只负责文件生命周期与状态发布；
/// 真正写回磁盘由 `DocxDocumentAccess` 完成，写后统一回到 `reload`.
@MainActor
public final class DocxEditorModel: ObservableObject {

    public struct Document: Identifiable {
        /// 实际编辑的文件；`.doc` 打开时是转换后的 `.docx` 副本。
        public let url: URL
        /// 用户最初打开的老格式文件，仅用于界面提示。
        public let originalURL: URL?
        public var paragraphs: [DocxParagraph]
        public var outline: [DocxOutlineItem]
        public var diskModifiedAt: Date?
        public var trackChangesEnabled: Bool

        public var id: URL { url }
        public var isConvertedCopy: Bool { originalURL != nil }

        public var title: String {
            (originalURL ?? url).deletingPathExtension().lastPathComponent
        }

        public var displayPath: String {
            url.deletingLastPathComponent().path
        }
    }

    @Published public private(set) var documents: [Document] = []
    @Published public var activeDocumentID: URL?
    @Published public private(set) var recentFiles: [URL] = []
    @Published public private(set) var lastErrorMessage: String?

    private let recentsFileURL: URL?
    private let conversionDirectory: URL
    private static let recentsLimit = 12

    public static let supportedExtensions: Set<String> = ["docx", "docm", "doc"]

    public init(recentsFileURL: URL?, conversionDirectory: URL) {
        self.recentsFileURL = recentsFileURL
        self.conversionDirectory = conversionDirectory
        loadRecents()
    }

    // MARK: - State

    public var activeDocument: Document? {
        if let id = activeDocumentID, let document = documents.first(where: { $0.id == id }) {
            return document
        }
        return documents.first
    }

    public var hasDocuments: Bool { !documents.isEmpty }

    // MARK: - Opening

    @discardableResult
    public func open(_ url: URL) -> Bool {
        let standardized = url.resolvingSymlinksInPath().standardizedFileURL
        let ext = standardized.pathExtension.lowercased()
        guard Self.supportedExtensions.contains(ext) else { return false }

        let editURL: URL
        let originalURL: URL?
        do {
            if ext == "doc" {
                editURL = try DocxLegacyConverter.convert(standardized, into: conversionDirectory)
                originalURL = standardized
            } else {
                editURL = standardized
                originalURL = nil
            }
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }

        guard let loaded = Self.load(editURL) else {
            lastErrorMessage = "无法读取 \(standardized.lastPathComponent)"
            return false
        }
        lastErrorMessage = nil

        let document = Document(
            url: editURL,
            originalURL: originalURL,
            paragraphs: loaded.paragraphs,
            outline: loaded.outline,
            diskModifiedAt: loaded.modifiedAt,
            trackChangesEnabled: loaded.trackChanges
        )
        if let index = documents.firstIndex(where: { $0.url == editURL }) {
            documents[index] = document
        } else {
            documents.append(document)
        }
        activeDocumentID = editURL
        touchRecent(originalURL ?? standardized)
        return true
    }

    public func activate(_ url: URL) {
        guard documents.contains(where: { $0.url == url }) else {
            open(url)
            return
        }
        activeDocumentID = url
    }

    public func close(_ url: URL) {
        guard let index = documents.firstIndex(where: { $0.url == url }) else { return }
        documents.remove(at: index)
        guard activeDocumentID == url else { return }
        let next = documents.indices.contains(index) ? documents[index].url : documents.last?.url
        activeDocumentID = next
    }

    /// 从磁盘重新读取指定文档（工具写入后或用户手动刷新）。
    @discardableResult
    public func reload(url: URL) -> Bool {
        guard let index = documents.firstIndex(where: { $0.url == url }) else { return false }
        guard let loaded = Self.load(url) else {
            lastErrorMessage = "重新读取失败：\(url.lastPathComponent)"
            return false
        }
        documents[index].paragraphs = loaded.paragraphs
        documents[index].outline = loaded.outline
        documents[index].diskModifiedAt = loaded.modifiedAt
        documents[index].trackChangesEnabled = loaded.trackChanges
        lastErrorMessage = nil
        return true
    }

    @discardableResult
    public func reloadActiveDocument() -> Bool {
        guard let id = activeDocumentID else { return false }
        return reload(url: id)
    }

    /// 把当前文档另存为 PDF（系统保存面板选位置，取消即中止）。
    public func exportActiveDocumentAsPDF() {
        guard let document = activeDocument else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = document.title + ".pdf"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let attributed = try WordPdfExporter.attributedDocument(at: document.url)
            try WordPdfExporter.write(attributed, to: url)
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "导出 PDF 失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Loading

    private struct Loaded {
        let paragraphs: [DocxParagraph]
        let outline: [DocxOutlineItem]
        let modifiedAt: Date?
        let trackChanges: Bool
    }

    private static func load(_ url: URL) -> Loaded? {
        guard let document = try? DocxDocument(contentsOf: url) else { return nil }
        return Loaded(
            paragraphs: document.paragraphs,
            outline: document.outline,
            modifiedAt: modificationDate(of: url),
            trackChanges: document.trackChangesEnabled
        )
    }

    nonisolated static func modificationDate(of url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))
            .flatMap { $0[.modificationDate] as? Date }
    }

    // MARK: - Recents

    private func touchRecent(_ url: URL) {
        recentFiles.removeAll { $0 == url }
        recentFiles.insert(url, at: 0)
        if recentFiles.count > Self.recentsLimit {
            recentFiles.removeLast(recentFiles.count - Self.recentsLimit)
        }
        saveRecents()
    }

    public func removeRecent(_ url: URL) {
        recentFiles.removeAll { $0 == url }
        saveRecents()
    }

    private func loadRecents() {
        guard let recentsFileURL,
              let data = try? Data(contentsOf: recentsFileURL),
              let paths = try? JSONDecoder().decode([String].self, from: data) else { return }
        recentFiles = paths.map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func saveRecents() {
        guard let recentsFileURL else { return }
        let paths = recentFiles.map(\.path)
        guard let data = try? JSONEncoder().encode(paths) else { return }
        try? FileManager.default.createDirectory(
            at: recentsFileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: recentsFileURL, options: .atomic)
    }
}
