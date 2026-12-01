import Foundation

/// 轻量格式的「当前文档」读写入口，供 Agent 工具调用。
///
/// 写操作统一走：校验外部改动 → 备份 → 基于磁盘最新内容修改 → 原子写回 → 刷新预览。
@MainActor
final class FormatDocumentAccess {

    struct Snapshot {
        let url: URL
        let text: String
        let modifiedAt: Date?
    }

    enum AccessError: LocalizedError {
        case noDocument(format: String)
        case unchanged
        case tooLarge(limit: Int)
        case externalChange
        case writeFailed(String)

        var errorDescription: String? {
            switch self {
            case .noDocument(let format):
                return "当前没有打开的 \(format) 文档。请先在 Quill 中打开相应文件。"
            case .unchanged:
                return "新内容与当前文档完全一致，未写入。"
            case .tooLarge(let limit):
                return "文档超过 \(limit / 1024 / 1024) MB 的写入上限，拒绝整体替换。"
            case .externalChange:
                return "文件在编辑器之外被修改过，已拒绝写入以免覆盖外部改动。请提示用户重新载入后再试。"
            case .writeFailed(let reason):
                return "写入失败：\(reason)"
            }
        }
    }

    let store: FormatDocumentStore
    private let backupDirectory: URL
    private let formatName: String

    private static let maxDocumentBytes = 2 * 1024 * 1024
    private static let backupLimit = 15
    private static let modificationTolerance: TimeInterval = 1.0

    init(store: FormatDocumentStore, backupDirectory: URL, formatName: String) {
        self.store = store
        self.backupDirectory = backupDirectory
        self.formatName = formatName
    }

    func snapshot() -> Snapshot? {
        guard let document = store.activeDocument else { return nil }
        return Snapshot(url: document.url, text: document.text, modifiedAt: document.diskModifiedAt)
    }

    func currentURL() throws -> URL {
        guard let url = store.activeDocument?.url else {
            throw AccessError.noDocument(format: formatName)
        }
        return url
    }

    func noDocumentError() -> AccessError {
        .noDocument(format: formatName)
    }

    /// 纯文本格式的整篇替换。
    @discardableResult
    func replaceWholeText(with content: String) throws -> String {
        guard let document = store.activeDocument else {
            throw AccessError.noDocument(format: formatName)
        }
        guard content != document.text else { throw AccessError.unchanged }
        guard content.utf8.count <= Self.maxDocumentBytes else {
            throw AccessError.tooLarge(limit: Self.maxDocumentBytes)
        }
        try verifyUnchanged(onDisk: document.url, expected: document.diskModifiedAt)
        let backupName = try backup(document.url)
        do {
            try Data(content.utf8).write(to: document.url, options: .atomic)
        } catch {
            throw AccessError.writeFailed(error.localizedDescription)
        }
        store.reloadActiveDocument()
        let lines = content.isEmpty ? 0 : content.components(separatedBy: .newlines).count
        return "已写入 \(document.url.lastPathComponent)：\(lines) 行 / \(content.count) 字符。"
            + "原文已备份为 \(backupName)。"
    }

    /// 结构化格式（ODT / HTML / RTF）的原地修改。
    func mutate(_ operation: (URL) throws -> String) throws -> String {
        guard let document = store.activeDocument else {
            throw AccessError.noDocument(format: formatName)
        }
        try verifyUnchanged(onDisk: document.url, expected: document.diskModifiedAt)
        let backupName = try backup(document.url)
        let message = try operation(document.url)
        store.reload(document.url)
        return message + "（原文已备份为 \(backupName)）"
    }

    private func verifyUnchanged(onDisk url: URL, expected: Date?) throws {
        guard let expected else { return }
        guard let current = FormatDocumentStore.modificationDate(of: url) else { return }
        if abs(current.timeIntervalSince(expected)) > Self.modificationTolerance {
            throw AccessError.externalChange
        }
    }

    // MARK: - Backups

    private func backup(_ url: URL) throws -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        let name = "\(stamp)-\(url.lastPathComponent).bak"
        let destination = backupDirectory.appendingPathComponent(name)

        do {
            try FileManager.default.createDirectory(
                at: backupDirectory,
                withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
        } catch {
            throw AccessError.writeFailed("备份失败（\(error.localizedDescription)）")
        }
        pruneBackups()
        return name
    }

    private func pruneBackups() {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: backupDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }
        let sorted = entries.sorted { lhs, rhs in
            let left = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            let right = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            return left > right
        }
        for stale in sorted.dropFirst(Self.backupLimit) {
            try? FileManager.default.removeItem(at: stale)
        }
    }
}
