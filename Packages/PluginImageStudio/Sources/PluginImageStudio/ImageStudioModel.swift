import AppKit
import Combine
import CoreImage
import Foundation

public enum ImageStudioError: LocalizedError {
    case noImage
    case unreadableImage(URL)
    case exportFailed

    public var errorDescription: String? {
        switch self {
        case .noImage: return "当前没有打开任何图片。"
        case .unreadableImage(let url): return "无法读取图片：\(url.lastPathComponent)"
        case .exportFailed: return "导出失败。"
        }
    }
}

public struct ImageStudioRecent: Identifiable, Codable, Equatable, Sendable {
    public var id: String { url.path }
    public let url: URL
    public let name: String
    public let openedAt: Date
}

/// 图像工作区的非破坏性编辑状态：编辑栈 + 快照历史 + 最近文件。
/// Agent 工具与 SwiftUI 视图共享同一实例，所有改动都会刷新预览。
@MainActor
public final class ImageStudioModel: ObservableObject {
    @Published public private(set) var preview: NSImage?
    @Published public private(set) var documentName = "示例照片"
    @Published public private(set) var editCount = 0
    @Published public private(set) var pixelSize = CGSize.zero
    @Published public private(set) var recents: [ImageStudioRecent] = []
    @Published public private(set) var statusMessage = ""
    @Published public private(set) var hasDocument = false

    private var original: CIImage?
    private var base: CIImage?
    private var edits: [ImageEdit] = []
    private var history: [Snapshot] = []
    private let recentsFileURL: URL?
    private let exportDirectory: URL
    private let maxHistory = 50

    private struct Snapshot {
        let base: CIImage
        let edits: [ImageEdit]
    }

    public init(recentsFileURL: URL?, exportDirectory: URL) {
        self.recentsFileURL = recentsFileURL
        self.exportDirectory = exportDirectory
        loadRecents()
    }

    /// 首次进入图片工作区时加载示例图。启动阶段（onBoot）刻意不渲染：
    /// 示例图要跑一遍 Core Image 管线，放在装配期会拖慢首窗。
    public func showSampleIfNeeded() {
        guard !hasDocument else { return }
        loadSample()
    }

    // MARK: - Document

    @discardableResult
    public func open(url: URL) -> Bool {
        guard let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]) else {
            statusMessage = "无法读取图片：\(url.lastPathComponent)"
            return false
        }
        original = image
        base = image
        edits = []
        history = []
        documentName = url.lastPathComponent
        hasDocument = true
        statusMessage = "已打开 \(url.lastPathComponent)"
        recordRecent(url)
        render()
        return true
    }

    private func loadSample() {
        let sample = SampleImage.makeCIImage()
        original = sample
        base = sample
        edits = []
        history = []
        documentName = "示例照片"
        hasDocument = true
        statusMessage = "示例照片已就绪，可以让右侧助手直接修图。"
        render()
    }

    // MARK: - Edits

    @discardableResult
    public func apply(_ newEdits: [ImageEdit]) throws -> String {
        guard base != nil else { throw ImageStudioError.noImage }
        guard !newEdits.isEmpty else { return "没有需要应用的调整。" }

        for edit in newEdits {
            pushHistory()
            edits.append(edit)
        }
        render()

        let summary = newEdits.map(\.summary).joined(separator: "、")
        statusMessage = "已应用：\(summary)"
        return "已应用 \(newEdits.count) 项调整：\(summary)。当前共 \(edits.count) 步编辑。"
    }

    @discardableResult
    public func undo() -> Bool {
        guard let snapshot = history.popLast() else {
            statusMessage = "没有可撤销的操作。"
            return false
        }
        base = snapshot.base
        edits = snapshot.edits
        render()
        statusMessage = "已撤销上一步。"
        return true
    }

    @discardableResult
    public func reset() -> Bool {
        guard let original else {
            statusMessage = "没有可还原的图片。"
            return false
        }
        pushHistory()
        base = original
        edits = []
        render()
        statusMessage = "已还原到原图。"
        return true
    }

    @discardableResult
    public func removeBackground() -> Bool {
        guard let current = base else {
            statusMessage = "没有打开图片。"
            return false
        }
        guard let masked = BackgroundRemover.removeBackground(from: current) else {
            statusMessage = "没有识别到可以抠出的主体。"
            return false
        }
        pushHistory()
        base = masked
        render()
        statusMessage = "已去除背景。"
        return true
    }

    // MARK: - Export

    public func flattenedImage() -> CIImage? {
        guard let base else { return nil }
        return EditPipeline.apply(edits, to: base)
    }

    @discardableResult
    public func export(to url: URL) -> Bool {
        guard let output = flattenedImage() else {
            statusMessage = "没有可导出的图片。"
            return false
        }
        let success = ImageRendering.writePNG(output, to: url)
        statusMessage = success ? "已导出 \(url.lastPathComponent)" : "导出失败。"
        return success
    }

    public func makeExportURL() throws -> URL {
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return exportDirectory.appendingPathComponent("Quill-\(formatter.string(from: Date())).png")
    }

    // MARK: - Agent-facing state

    public func stateSummary() -> String {
        guard let base else { return "当前没有打开任何图片。" }
        let width = Int(base.extent.width)
        let height = Int(base.extent.height)

        var lines: [String] = [
            "## 当前图片",
            "- 名称：\(documentName)",
            "- 尺寸：\(width)×\(height)",
            "- 已应用编辑：\(edits.count) 步",
        ]
        if edits.isEmpty {
            lines.append("- 编辑栈：空（显示的是原图）")
        } else {
            for (index, edit) in edits.enumerated() {
                lines.append("  \(index + 1). \(edit.summary)")
            }
        }
        lines.append("- 可撤销：\(history.isEmpty ? "否" : "是")")
        if let color = ImageStatistics.averageColor(of: base) {
            lines.append(String(
                format: "- 平均颜色：R %.0f%%, G %.0f%%, B %.0f%%",
                color.red * 100,
                color.green * 100,
                color.blue * 100
            ))
        }
        lines.append("- 说明：亮度/对比度等参数以 ±100% 表示；色温正值偏暖、负值偏冷。")
        return lines.joined(separator: "\n")
    }

    // MARK: - Private

    private func render() {
        guard let base else {
            preview = nil
            editCount = 0
            pixelSize = .zero
            return
        }
        let output = EditPipeline.apply(edits, to: base)
        preview = ImageRendering.preview(from: output, maxDimension: 1600)
        pixelSize = output.extent.size
        editCount = edits.count
    }

    private func pushHistory() {
        guard let base else { return }
        history.append(Snapshot(base: base, edits: edits))
        if history.count > maxHistory {
            history.removeFirst(history.count - maxHistory)
        }
    }

    private func recordRecent(_ url: URL) {
        let item = ImageStudioRecent(url: url, name: url.lastPathComponent, openedAt: Date())
        recents.removeAll { $0.url == url }
        recents.insert(item, at: 0)
        if recents.count > 20 {
            recents = Array(recents.prefix(20))
        }
        persistRecents()
    }

    private func loadRecents() {
        guard let recentsFileURL,
              let data = try? Data(contentsOf: recentsFileURL) else { return }
        recents = (try? JSONDecoder().decode([ImageStudioRecent].self, from: data)) ?? []
    }

    private func persistRecents() {
        guard let recentsFileURL else { return }
        try? FileManager.default.createDirectory(
            at: recentsFileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let data = try? JSONEncoder().encode(recents) {
            try? data.write(to: recentsFileURL)
        }
    }
}
