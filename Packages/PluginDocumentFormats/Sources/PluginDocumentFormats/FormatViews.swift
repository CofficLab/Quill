import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Rail 侧栏：最近打开列表（所有轻量格式共用）。
public struct FormatSidebarView: View {
    @ObservedObject private var store: FormatDocumentStore

    public init(store: FormatDocumentStore) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if store.recentFiles.isEmpty {
                emptyHint
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(store.recentFiles, id: \.self) { url in
                            RecentRow(
                                url: url,
                                isOpen: store.documents.contains(where: { $0.url == url })
                            ) {
                                store.open(url)
                            } onRemove: {
                                store.removeRecent(url)
                            }
                            Divider().padding(.leading, 10)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("quill.format.sidebar.\(store.kind.rawValue)")
    }

    private var header: some View {
        HStack {
            Text("最近打开")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                FormatFilePicker.present(kind: store.kind) { url in
                    guard let url else { return }
                    store.open(url)
                }
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.borderless)
            .help("打开 \(store.kind.displayName) 文件")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var emptyHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("还没有打开过文档")
                .font(.callout)
                .foregroundStyle(.secondary)
            Text("用左上角的 + 选择文件，或直接双击 \(store.kind.displayName) 文件。")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
    }
}

/// 主内容区：标签条 + 只读文本预览。编辑统一通过右侧对话完成。
public struct FormatWorkspaceView: View {
    @ObservedObject private var store: FormatDocumentStore

    public init(store: FormatDocumentStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            FormatTabStrip(store: store)
            Divider()
            documentBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("quill.format.workspace.\(store.kind.rawValue)")
    }

    @ViewBuilder
    private var documentBody: some View {
        if let document = store.activeDocument {
            ScrollView {
                Text(document.text.isEmpty ? "（空文档）" : document.text)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: 760, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 28)
            }
            .background(Color(nsColor: .textBackgroundColor))
        } else {
            formatEmptyState
        }
    }

    private var formatEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: store.kind.entryIcon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text("打开一个 \(store.kind.displayName) 文件")
                .font(.title3.weight(.medium))
            Text(store.kind.emptyHint)
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("选择文件…") {
                FormatFilePicker.present(kind: store.kind) { url in
                    guard let url else { return }
                    store.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .accessibilityIdentifier("quill.format.empty.\(store.kind.rawValue)")
    }
}

/// 顶部标签条（文本预览与 PDF 共用）。
struct FormatTabStrip: View {
    @ObservedObject var store: FormatDocumentStore

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(store.documents) { document in
                        TabChip(
                            title: document.title,
                            isActive: document.url == store.activeDocumentID,
                            onSelect: { store.activate(document.url) },
                            onClose: { store.close(document.url) }
                        )
                    }
                }
                .padding(.horizontal, 12)
            }

            Button {
                FormatFilePicker.present(kind: store.kind) { url in
                    guard let url else { return }
                    store.open(url)
                }
            } label: {
                Image(systemName: "folder.badge.plus")
            }
            .buttonStyle(.borderless)
            .help("打开 \(store.kind.displayName) 文件")
            .padding(.trailing, 12)
        }
        .frame(height: 40)
        .background(.bar)
    }
}

private struct TabChip: View {
    let title: String
    let isActive: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Button(action: onSelect) {
                Text(title)
                    .font(.callout)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isActive ? Color.accentColor.opacity(0.16) : Color.clear)
        )
        .foregroundStyle(isActive ? Color.accentColor : .primary)
        .contentShape(Rectangle())
    }
}

private struct RecentRow: View {
    let url: URL
    let isOpen: Bool
    let onOpen: () -> Void
    let onRemove: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 2) {
                Text(url.deletingPathExtension().lastPathComponent)
                    .font(.callout)
                    .lineLimit(1)
                    .foregroundStyle(isOpen ? Color.accentColor : .primary)
                Text(url.deletingLastPathComponent().path)
                    .font(.caption2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .contextMenu {
            Button("在 Finder 中显示") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
            Button("从列表移除", role: .destructive, action: onRemove)
        }
    }
}

@MainActor
enum FormatFilePicker {
    static func present(kind: FormatKind, completion: (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = kind.supportedExtensions
            .compactMap { UTType(filenameExtension: $0) }
        let response = panel.runModal()
        completion(response == .OK ? panel.url : nil)
    }
}
