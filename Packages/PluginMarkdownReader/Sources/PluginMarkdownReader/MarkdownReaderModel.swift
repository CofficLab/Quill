import Foundation

/// 阅读器的文档模型：打开中的文档、当前文档与最近打开列表。
///
/// 只负责文件读取与状态，不涉及任何视图；所有读写都在主线程完成，
/// 因为阅读场景下的文档体量（几百 KB 级）不值得引入后台加载复杂度。
@MainActor
public final class MarkdownReaderModel: ObservableObject {

    // MARK: - Document

    public struct Document: Identifiable, Equatable {
        public let url: URL
        public var text: String
        /// 读取时磁盘上的修改时间，用于写入前检测外部改动。
        public var diskModifiedAt: Date?

        public var id: URL { url }

        public var title: String {
            url.deletingPathExtension().lastPathComponent
        }

        public var parentDirectory: String {
            url.deletingLastPathComponent().path
        }

        public init(url: URL, text: String, diskModifiedAt: Date? = nil) {
            self.url = url
            self.text = text
            self.diskModifiedAt = diskModifiedAt
        }
    }

    // MARK: - State

    @Published public private(set) var documents: [Document] = []
    @Published public var activeDocumentID: URL?
    @Published public private(set) var recentFiles: [URL] = []
    @Published public private(set) var lastErrorMessage: String?

    /// 最近打开记录的落盘位置；为 nil 时只保留在内存中。
    private let recentsFileURL: URL?
    private static let recentsLimit = 12

    public static let supportedExtensions: Set<String> = [
        "md", "markdown", "mdown", "mkd", "mdx",
    ]

    public init(recentsFileURL: URL?) {
        self.recentsFileURL = recentsFileURL
        loadRecents()
    }

    public var activeDocument: Document? {
        if let id = activeDocumentID, let document = documents.first(where: { $0.id == id }) {
            return document
        }
        return documents.first
    }

    public var hasDocuments: Bool { !documents.isEmpty }

    // MARK: - Opening

    /// 打开一个 Markdown 文件；扩展名不受支持或读取失败时返回 false。
    @discardableResult
    public func open(_ url: URL) -> Bool {
        let standardized = url.resolvingSymlinksInPath().standardizedFileURL
        guard Self.supportedExtensions.contains(standardized.pathExtension.lowercased()) else {
            return false
        }
        guard let loaded = Self.readText(at: standardized) else {
            lastErrorMessage = "无法读取 \(standardized.lastPathComponent)"
            return false
        }
        lastErrorMessage = nil

        if let index = documents.firstIndex(where: { $0.url == standardized }) {
            documents[index].text = loaded.text
            documents[index].diskModifiedAt = loaded.modifiedAt
        } else {
            documents.append(
                Document(url: standardized, text: loaded.text, diskModifiedAt: loaded.modifiedAt)
            )
        }
        activeDocumentID = standardized
        touchRecent(standardized)
        return true
    }

    public func activate(_ url: URL) {
        guard documents.contains(where: { $0.url == url }) else {
            open(url)
            return
        }
        activeDocumentID = url
        touchRecent(url)
    }

    public func close(_ url: URL) {
        guard let index = documents.firstIndex(where: { $0.url == url }) else { return }
        documents.remove(at: index)
        guard activeDocumentID == url else { return }
        let next = documents.indices.contains(index) ? documents[index].url
            : documents.last?.url
        activeDocumentID = next
    }

    /// 从磁盘重新读取当前文档（外部编辑器改动后的手动刷新）。
    public func reloadActiveDocument() {
        guard let id = activeDocumentID,
              let index = documents.firstIndex(where: { $0.url == id }),
              let loaded = Self.readText(at: id) else { return }
        documents[index].text = loaded.text
        documents[index].diskModifiedAt = loaded.modifiedAt
    }

    struct Loaded {
        let text: String
        let modifiedAt: Date?
    }

    private static func readText(at url: URL) -> Loaded? {
        let modifiedAt = Self.modificationDate(of: url)
        if let utf8 = try? String(contentsOf: url, encoding: .utf8) {
            return Loaded(text: utf8, modifiedAt: modifiedAt)
        }
        // 兼容 GB18030 等非 UTF-8 文本，避免直接判为读取失败。
        var encoding: UInt = 0
        if let text = try? NSString(contentsOf: url, usedEncoding: &encoding) {
            return Loaded(text: text as String, modifiedAt: modifiedAt)
        }
        return nil
    }

    static func modificationDate(of url: URL) -> Date? {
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
