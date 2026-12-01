import Foundation

/// 轻量格式的文档状态：打开中的文档、当前文档与最近打开列表。
///
/// 与 Markdown 阅读器的模型同构；`text` 只是界面预览用的提取文本，
/// 工具层每次从磁盘读取原文，避免预览与写入之间的陈旧副本。
@MainActor
public final class FormatDocumentStore: ObservableObject {

    public struct Document: Identifiable, Equatable {
        public let url: URL
        public var text: String
        public var diskModifiedAt: Date?

        public var id: URL { url }
        public var title: String { url.deletingPathExtension().lastPathComponent }
        public var parentDirectory: String { url.deletingLastPathComponent().path }
    }

    @Published public private(set) var documents: [Document] = []
    @Published public var activeDocumentID: URL?
    @Published public private(set) var recentFiles: [URL] = []
    @Published public private(set) var lastErrorMessage: String?

    public let kind: FormatKind
    private let recentsFileURL: URL?
    private let loader: (URL) throws -> String
    private static let recentsLimit = 12

    public init(
        kind: FormatKind,
        recentsFileURL: URL?,
        loader: @escaping (URL) throws -> String
    ) {
        self.kind = kind
        self.recentsFileURL = recentsFileURL
        self.loader = loader
        loadRecents()
    }

    public var supportedExtensions: Set<String> { kind.supportedExtensions }

    public var activeDocument: Document? {
        if let id = activeDocumentID, let document = documents.first(where: { $0.id == id }) {
            return document
        }
        return documents.first
    }

    // MARK: - Opening

    @discardableResult
    public func open(_ url: URL) -> Bool {
        let standardized = url.resolvingSymlinksInPath().standardizedFileURL
        guard kind.supportedExtensions.contains(standardized.pathExtension.lowercased()) else {
            return false
        }
        guard let loaded = Self.load(standardized, using: loader) else {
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
        let next = documents.indices.contains(index) ? documents[index].url : documents.last?.url
        activeDocumentID = next
    }

    public func reloadActiveDocument() {
        guard let id = activeDocumentID else { return }
        reload(id)
    }

    public func reload(_ url: URL) {
        guard let index = documents.firstIndex(where: { $0.url == url }),
              let loaded = Self.load(url, using: loader) else { return }
        documents[index].text = loaded.text
        documents[index].diskModifiedAt = loaded.modifiedAt
    }

    struct Loaded {
        let text: String
        let modifiedAt: Date?
    }

    private static func load(_ url: URL, using loader: (URL) throws -> String) -> Loaded? {
        let modifiedAt = modificationDate(of: url)
        guard let text = try? loader(url) else { return nil }
        return Loaded(text: text, modifiedAt: modifiedAt)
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
