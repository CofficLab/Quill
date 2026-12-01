import AppKit
import SwiftUI

/// 主内容区：画布 + 底部状态 + 工具栏按钮。
struct ImageStudioWorkspaceView: View {
    @ObservedObject var model: ImageStudioModel

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            canvas
            Divider()
            footer
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            Button {
                openPanel()
            } label: {
                Label("打开图片", systemImage: "photo")
            }

            Button {
                model.undo()
            } label: {
                Label("撤销", systemImage: "arrow.uturn.backward")
            }
            .disabled(model.editCount == 0)

            Button {
                model.reset()
            } label: {
                Label("还原", systemImage: "arrow.counterclockwise")
            }
            .disabled(model.editCount == 0)

            Button {
                model.removeBackground()
            } label: {
                Label("抠图", systemImage: "person.crop.rectangle")
            }

            Spacer()

            if model.hasDocument {
                Text("\(Int(model.pixelSize.width)) × \(Int(model.pixelSize.height))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Button {
                savePanel()
            } label: {
                Label("导出", systemImage: "square.and.arrow.up")
            }
            .disabled(!model.hasDocument)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var canvas: some View {
        GeometryReader { proxy in
            ZStack {
                CheckerboardBackground()
                if let preview = model.preview {
                    Image(nsImage: preview)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .padding(24)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
                } else {
                    ContentUnavailableView(
                        "没有打开的图片",
                        systemImage: "photo.on.rectangle.angled",
                        description: Text("点击「打开图片」，或在左侧最近文件里选择。")
                    )
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: "wand.and.stars")
                .foregroundStyle(.tint)
            Text(model.statusMessage)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
            Text(model.documentName)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.open(url: url)
    }

    private func savePanel() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Quill-export.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.export(to: url)
    }
}

struct CheckerboardBackground: View {
    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 12
            let light = Color(nsColor: .windowBackgroundColor)
            let dark = Color(nsColor: .underPageBackgroundColor)

            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(light))

            var row = 0
            var y: CGFloat = 0
            while y < size.height {
                var column = 0
                var x: CGFloat = 0
                while x < size.width {
                    if (row + column).isMultiple(of: 2) {
                        context.fill(
                            Path(CGRect(x: x, y: y, width: cell, height: cell)),
                            with: .color(dark)
                        )
                    }
                    column += 1
                    x += cell
                }
                row += 1
                y += cell
            }
        }
        .opacity(0.6)
    }
}
