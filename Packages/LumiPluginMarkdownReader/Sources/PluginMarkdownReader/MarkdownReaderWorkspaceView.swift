import AppKit
import KitMarkdown
import SwiftUI
import UniformTypeIdentifiers

/// 阅读器主内容区：顶部标签条 + 正文渲染。
///
/// 正文直接交给 `KitMarkdown` 的 `MarkdownBlockRenderer`，渲染结果与 Lumi 对话里
/// 看到的 Markdown 完全一致（表格、任务列表、Mermaid、代码高亮都在里面）。
public struct MarkdownReaderWorkspaceView: View {
    @ObservedObject private var model: MarkdownReaderModel

    public init(model: MarkdownReaderModel) {
        self.model = model
    }

    public var body: some View {
        VStack(spacing: 0) {
            tabStrip
            Divider()
            documentBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("quill.reader.workspace")
    }

    // MARK: - Tab strip

    private var tabStrip: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(model.documents) { document in
                        TabChip(
                            title: document.title,
                            isActive: document.url == model.activeDocumentID,
                            onSelect: { model.activate(document.url) },
                            onClose: { model.close(document.url) }
                        )
                    }
                }
                .padding(.horizontal, 12)
            }

            Button {
                MarkdownFilePicker.presentOpenPanel { url in
                    guard let url else { return }
                    model.open(url)
                }
            } label: {
                Image(systemName: "folder.badge.plus")
            }
            .buttonStyle(.borderless)
            .help("打开 Markdown 文件")
            .padding(.trailing, 12)
        }
        .frame(height: 40)
        .background(.bar)
    }

    // MARK: - Body

    @ViewBuilder
    private var documentBody: some View {
        if let document = model.activeDocument {
            ScrollView {
                MarkdownBlockRenderer(markdown: document.text)
                    .frame(maxWidth: 760, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 32)
            }
            .background(Color(nsColor: .textBackgroundColor))
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text("打开一个 Markdown 文件")
                .font(.title3.weight(.medium))
            Text("支持 .md / .markdown / .mdown / .mkd / .mdx")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("选择文件…") {
                MarkdownFilePicker.presentOpenPanel { url in
                    guard let url else { return }
                    model.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .accessibilityIdentifier("quill.reader.empty")
    }
}

/// 单篇文档的标签。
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
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isActive ? Color.accentColor.opacity(0.18) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isActive ? Color.accentColor.opacity(0.5) : Color.secondary.opacity(0.25))
        )
    }
}

/// 统一的系统打开面板入口。
@MainActor
enum MarkdownFilePicker {
    static func presentOpenPanel(completion: @escaping (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = MarkdownReaderModel.supportedExtensions
            .compactMap { UTType(filenameExtension: $0) }
        panel.begin { response in
            completion(response == .OK ? panel.url : nil)
        }
    }
}
