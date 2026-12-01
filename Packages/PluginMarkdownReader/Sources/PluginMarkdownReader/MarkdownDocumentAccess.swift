import Foundation

/// 阅读器对外暴露的「当前文档」读写入口，供 Agent 工具调用。
///
/// 全部操作约束在 `MainActor`，因为文档状态由 `MarkdownReaderModel` 独占；
/// 工具层通过 `Task { @MainActor }` 跳进这里，不直接触碰文件系统。
@MainActor
final class MarkdownDocumentAccess {

    struct Snapshot {
        let url: URL
        let text: String
        let modifiedAt: Date?

        var lineCount: Int {
            text.isEmpty ? 0 : text.components(separatedBy: .newlines).count
        }
    }

    enum AccessError: LocalizedError {
        case noDocument
        case unchanged
        case tooLarge(limit: Int)
        case externalChange(modifiedAt: Date?)
        case writeFailed(String)

        var errorDescription: String? {
            switch self {
            case .noDocument:
                return "当前没有打开的 Markdown 文档。请先在 Quill 中打开一个 Markdown 文件。"
            case .unchanged:
                return "新内容与当前文档完全一致，未写入。"
            case .tooLarge(let limit):
                return "文档超过 \(limit / 1024) KB 的写入上限，拒绝整体替换。"
            case .externalChange:
                return "文件在阅读器之外被修改过，已拒绝写入以免覆盖外部改动。请提示用户重新加载后再试。"
            case .writeFailed(let reason):
                return "写入失败：\(reason)"
            }
        }
    }

    private let model: MarkdownReaderModel
    private let backupDirectory: URL

    /// 单篇文档的写入上限：阅读器场景下超过 2 MB 基本是误用。
    private static let maxDocumentBytes = 2 * 1024 * 1024
    /// 备份保留数量。
    private static let backupLimit = 15
    /// 判断「外部改动」的 mtime 容差（秒）。
    private static let modificationTolerance: TimeInterval = 1.0

    init(model: MarkdownReaderModel, backupDirectory: URL) {
        self.model = model
        self.backupDirectory = backupDirectory
    }

    func snapshot() -> Snapshot? {
        guard let document = model.activeDocument else { return nil }
        return Snapshot(
            url: document.url,
            text: document.text,
            modifiedAt: document.diskModifiedAt
        )
    }

    /// 用新内容整体替换当前文档，写入前备份并校验外部改动。
    @discardableResult
    func replaceDocument(with content: String) throws -> String {
        guard let document = model.activeDocument else { throw AccessError.noDocument }
        guard content != document.text else { throw AccessError.unchanged }
        guard content.utf8.count <= Self.maxDocumentBytes else {
            throw AccessError.tooLarge(limit: Self.maxDocumentBytes)
        }

        let currentModifiedAt = MarkdownReaderModel.modificationDate(of: document.url)
        if let expected = document.diskModifiedAt, let current = currentModifiedAt,
           abs(current.timeIntervalSince(expected)) > Self.modificationTolerance {
            throw AccessError.externalChange(modifiedAt: current)
        }

        let backupName = try backup(document.url)
        do {
            try Data(content.utf8).write(to: document.url, options: .atomic)
        } catch {
            throw AccessError.writeFailed(error.localizedDescription)
        }
        model.reloadActiveDocument()

        let lineCount = content.isEmpty ? 0 : content.components(separatedBy: .newlines).count
        return "已写入 \(document.url.lastPathComponent)：\(lineCount) 行 / \(content.count) 字符。"
            + "原文已备份为 \(backupName)。"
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
        } catch let error as AccessError {
            throw error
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
