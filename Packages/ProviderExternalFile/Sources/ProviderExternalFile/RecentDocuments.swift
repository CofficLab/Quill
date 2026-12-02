import Foundation

/// 跨格式的「最近打开」条目。
public struct RecentDocumentItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let openedAt: Date
    /// 贡献这条记录的插件 id（如 Word / Markdown / 图片）。
    public let sourceID: String

    public var id: URL { url }
    public var name: String { url.lastPathComponent }
    public var parentDirectoryPath: String { url.deletingLastPathComponent().path }

    public init(url: URL, openedAt: Date, sourceID: String) {
        self.url = url
        self.openedAt = openedAt
        self.sourceID = sourceID
    }
}

@MainActor
public protocol RecentDocumentsObserverHandle: AnyObject {
    func cancel()
}

/// 统一的最近打开目录：各格式插件把自己的最近列表整体上报，宿主侧栏只读合并结果。
@MainActor
public protocol RecentDocumentsProviding: AnyObject {
    var items: [RecentDocumentItem] { get }
    /// 用某插件的最新最近列表替换它的旧记录（列表按最近在前排序）。
    func replace(sourceID: String, urls: [URL])
    /// 插件退出时移除它的全部记录。
    func remove(sourceID: String)
    func addObserver(_ handler: @escaping () -> Void) -> any RecentDocumentsObserverHandle
}

@MainActor
public final class DefaultRecentDocumentsProviding: RecentDocumentsProviding {
    public private(set) var items: [RecentDocumentItem] = []

    private struct Entry {
        let sourceID: String
        let openedAt: Date
    }

    private var entries: [URL: Entry] = [:]
    private var observers: [WeakObserver] = []
    private static let limit = 40

    public init() {}

    public func replace(sourceID: String, urls: [URL]) {
        let standardized = urls.map { $0.resolvingSymlinksInPath().standardizedFileURL }
        let keep = Set(standardized)

        for (url, entry) in entries
        where entry.sourceID == sourceID && !keep.contains(url) {
            entries[url] = nil
        }

        // 列表按最近在前排序，因此越靠前给越新的时间；已有更新的时间则保留。
        let now = Date()
        for (index, url) in standardized.enumerated() {
            let candidate = now.addingTimeInterval(-Double(index))
            if let existing = entries[url], existing.openedAt >= candidate {
                entries[url] = Entry(sourceID: sourceID, openedAt: existing.openedAt)
            } else {
                entries[url] = Entry(sourceID: sourceID, openedAt: candidate)
            }
        }
        rebuild()
    }

    public func remove(sourceID: String) {
        let before = entries.count
        entries = entries.filter { $0.value.sourceID != sourceID }
        if entries.count != before {
            rebuild()
        }
    }

    public func addObserver(_ handler: @escaping () -> Void) -> any RecentDocumentsObserverHandle {
        let observer = Observer(owner: self, callback: handler)
        observers.append(WeakObserver(observer))
        return observer
    }

    private func rebuild() {
        let sorted = entries
            .map { RecentDocumentItem(url: $0.key, openedAt: $0.value.openedAt, sourceID: $0.value.sourceID) }
            .sorted { $0.openedAt > $1.openedAt }
        if sorted.count > Self.limit {
            for item in sorted.dropFirst(Self.limit) {
                entries[item.url] = nil
            }
        }
        items = Array(sorted.prefix(Self.limit))
        notify()
    }

    private func notify() {
        observers.removeAll { $0.observer == nil }
        let active = observers
        for wrapper in active {
            wrapper.observer?.invoke()
        }
    }

    private func remove(_ observer: Observer) {
        observers.removeAll { $0.observer === observer }
    }

    private final class Observer: RecentDocumentsObserverHandle {
        private weak var owner: DefaultRecentDocumentsProviding?
        private let callback: () -> Void
        private var cancelled = false

        init(owner: DefaultRecentDocumentsProviding, callback: @escaping () -> Void) {
            self.owner = owner
            self.callback = callback
        }

        func cancel() {
            guard !cancelled else { return }
            cancelled = true
            owner?.remove(self)
        }

        func invoke() {
            guard !cancelled else { return }
            callback()
        }
    }

    private final class WeakObserver {
        weak var observer: Observer?

        init(_ observer: Observer) {
            self.observer = observer
        }
    }
}
