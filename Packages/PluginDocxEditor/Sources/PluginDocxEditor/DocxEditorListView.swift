import AppKit
import SwiftUI

/// Rail 侧栏内容：最近打开列表。
public struct DocxEditorListView: View {
    @ObservedObject private var model: DocxEditorModel

    public init(model: DocxEditorModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if model.recentFiles.isEmpty {
                emptyHint
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(model.recentFiles, id: \.self) { url in
                            RecentRow(
                                url: url,
                                isOpen: model.documents.contains { $0.originalURL == url || $0.url == url }
                            ) {
                                model.open(url)
                            } onRemove: {
                                model.removeRecent(url)
                            }
                            Divider().padding(.leading, 10)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("quill.docx.sidebar")
    }

    private var header: some View {
        HStack {
            Text("最近打开")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                DocxFilePicker.presentOpenPanel { url in
                    guard let url else { return }
                    model.open(url)
                }
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.borderless)
            .help("打开 Word 文件")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var emptyHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("还没有打开过文档")
                .font(.callout)
                .foregroundStyle(.secondary)
            Text("用左上角的 + 选择 .docx / .docm / .doc 文件，或直接双击文件。")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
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
