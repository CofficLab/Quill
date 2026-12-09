import KitDocx
import Foundation

/// 编辑器对外暴露的「当前文档」读写入口，供 Agent 工具调用。
///
/// 所有写操作都走同一条路径：校验外部改动 → 备份 → 基于磁盘最新内容做段落级修改
/// → 原子写回 → 模型重载。这样工具之间的先后顺序不会产生陈旧的内存副本。
@MainActor
final class DocxDocumentAccess {

    struct Snapshot {
        let url: URL
        let paragraphs: [DocxParagraph]
        let outline: [DocxOutlineItem]
        let modifiedAt: Date?
        let trackChangesEnabled: Bool
        let isConvertedCopy: Bool
    }

    enum AccessError: LocalizedError {
        case noDocument
        case externalChange
        case invalidArgument(String)
        case writeFailed(String)

        var errorDescription: String? {
            switch self {
            case .noDocument:
                return "当前没有打开的 Word 文档。请先在 Quill 中打开一个 Word 文档（.docx / .docm / .doc）。"
            case .externalChange:
                return "文件在编辑器之外被修改过，已拒绝写入以免覆盖外部改动。请提示用户重新载入后再试。"
            case .invalidArgument(let reason):
                return "参数无效：\(reason)"
            case .writeFailed(let reason):
                return "写入失败：\(reason)"
            }
        }
    }

    private let model: DocxEditorModel
    private let backupDirectory: URL

    private static let backupLimit = 15
    private static let modificationTolerance: TimeInterval = 1.0

    init(model: DocxEditorModel, backupDirectory: URL) {
        self.model = model
        self.backupDirectory = backupDirectory
    }

    func snapshot() -> Snapshot? {
        guard let document = model.activeDocument else { return nil }
        return Snapshot(
            url: document.url,
            paragraphs: document.paragraphs,
            outline: document.outline,
            modifiedAt: document.diskModifiedAt,
            trackChangesEnabled: document.trackChangesEnabled,
            isConvertedCopy: document.isConvertedCopy
        )
    }

    /// 打开磁盘上的最新文档，执行段落级修改并写回。
    @discardableResult
    func mutate(_ operation: (inout DocxDocument) throws -> String) throws -> String {
        guard let document = model.activeDocument else { throw AccessError.noDocument }

        let currentModifiedAt = DocxEditorModel.modificationDate(of: document.url)
        if let expected = document.diskModifiedAt, let current = currentModifiedAt,
           abs(current.timeIntervalSince(expected)) > Self.modificationTolerance {
            throw AccessError.externalChange
        }

        let backupName = try backup(document.url)

        var fresh: DocxDocument
        do {
            fresh = try DocxDocument(contentsOf: document.url)
        } catch {
            throw AccessError.writeFailed(error.localizedDescription)
        }

        let message = try operation(&fresh)

        do {
            try fresh.save(to: document.url)
        } catch {
            throw AccessError.writeFailed(error.localizedDescription)
        }
        model.reload(url: document.url)

        return message + "（原文已备份为 \(backupName)）"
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
