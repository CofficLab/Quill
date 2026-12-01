import AppKit
import DocxKit
import SwiftUI
import UniformTypeIdentifiers

/// 编辑区主内容：顶部标签条 + 段落列表。
///
/// 段落按阅读顺序渲染，标题、列表、表格单元格带不同排版；每段前面的编号
/// 就是 Agent 工具使用的 `index`，方便用户对照模型的操作。
public struct DocxWorkspaceView: View {
    @ObservedObject private var model: DocxEditorModel

    public init(model: DocxEditorModel) {
        self.model = model
    }

    public var body: some View {
        VStack(spacing: 0) {
            tabStrip
            Divider()
            documentBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("quill.docx.workspace")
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
                DocxFilePicker.presentOpenPanel { url in
                    guard let url else { return }
                    model.open(url)
                }
            } label: {
                Image(systemName: "folder.badge.plus")
            }
            .buttonStyle(.borderless)
            .help("打开 Word 文件（.docx / .docm / .doc）")
            .padding(.trailing, 12)
        }
        .frame(height: 40)
        .background(.bar)
    }

    // MARK: - Body

    @ViewBuilder
    private var documentBody: some View {
        if let document = model.activeDocument {
            VStack(spacing: 0) {
                if let error = model.lastErrorMessage {
                    ErrorBanner(message: error)
                }
                documentHeader(document)
                Divider()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(document.paragraphs) { paragraph in
                            ParagraphRow(paragraph: paragraph)
                        }
                    }
                    .padding(.horizontal, 40)
                    .padding(.vertical, 28)
                }
                .background(Color(nsColor: .textBackgroundColor))
            }
        } else {
            emptyState
        }
    }

    private func documentHeader(_ document: DocxEditorModel.Document) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(document.url.lastPathComponent)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                    if document.isConvertedCopy {
                        Badge(text: "转换副本", tint: .orange)
                    }
                    if document.trackChangesEnabled {
                        Badge(text: "修订模式", tint: .purple)
                    }
                }
                Text(document.displayPath)
                    .font(.caption2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(document.paragraphs.count) 段")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button {
                model.exportActiveDocumentAsPDF()
            } label: {
                Image(systemName: "square.and.arrow.down")
            }
            .buttonStyle(.borderless)
            .help("导出为 PDF")
            Button {
                model.reloadActiveDocument()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .help("从磁盘重新载入")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text("打开一个 Word 文档")
                .font(.title3.weight(.medium))
            Text("支持 .docx / .docm / .doc；把想改的地方直接告诉右侧的 LLM。")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("选择文件…") {
                DocxFilePicker.presentOpenPanel { url in
                    guard let url else { return }
                    model.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .accessibilityIdentifier("quill.docx.empty")
    }
}

// MARK: - Pieces

private struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color.orange.opacity(0.12))
    }
}

private struct Badge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}

private struct ParagraphRow: View {
    let paragraph: DocxParagraph

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(paragraph.index)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.tertiary)
                .frame(width: 34, alignment: .trailing)

            if paragraph.isInTable {
                Image(systemName: "tablecells")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text(displayText)
                .font(font)
                .foregroundStyle(paragraph.text.isEmpty ? Color.secondary.opacity(0.6) : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, CGFloat(paragraph.numberingLevel ?? 0) * 14)
        .padding(.vertical, paragraph.headingLevel == nil ? 3 : 8)
    }

    private var displayText: String {
        paragraph.text.isEmpty ? "（空段落）" : paragraph.text
    }

    private var font: Font {
        if let level = paragraph.headingLevel {
            return .system(size: max(15, 26 - CGFloat(level) * 2.5), weight: .bold)
        }
        return .system(size: 14)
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
enum DocxFilePicker {
    static func presentOpenPanel(completion: @escaping (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        let types = DocxEditorModel.supportedExtensions
            .compactMap { UTType(filenameExtension: $0) }
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
        panel.begin { response in
            completion(response == .OK ? panel.url : nil)
        }
    }
}
