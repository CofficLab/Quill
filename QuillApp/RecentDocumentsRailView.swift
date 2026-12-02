import AppKit
import ProviderExternalFile
import SwiftUI

/// 左侧栏统一入口：所有格式共享的「最近打开」列表。
///
/// 每行点击后交给 `ExternalFileOpening` 重新分发，由对应格式插件自己
/// 打开文件并切换主内容区，因此这里不需要感知任何格式细节。
@MainActor
struct RecentDocumentsRailView: View {
    let catalog: any RecentDocumentsProviding
    let opener: (any ExternalFileOpening)?

    @State private var items: [RecentDocumentItem] = []
    @State private var observerHandle: (any RecentDocumentsObserverHandle)?
    @State private var failedFileName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if items.isEmpty {
                emptyHint
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(items) { item in
                            row(for: item)
                            Divider().padding(.leading, 10)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("quill.recents.sidebar")
        .onAppear {
            refresh()
            guard observerHandle == nil else { return }
            observerHandle = catalog.addObserver { refresh() }
        }
        .onDisappear {
            observerHandle?.cancel()
            observerHandle = nil
        }
        .alert(
            "无法打开文件",
            isPresented: Binding(
                get: { failedFileName != nil },
                set: { if !$0 { failedFileName = nil } }
            )
        ) {
            Button("好", role: .cancel) {}
        } message: {
            Text("「\(failedFileName ?? "")」可能已被移动或删除，或当前没有支持它的插件。")
        }
    }

    private var header: some View {
        HStack {
            Text("最近打开")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                chooseFile()
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(.borderless)
            .help("打开文件")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var emptyHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("还没有打开过文件")
                .font(.callout)
                .foregroundStyle(.secondary)
            Text("用左上角的 + 选择文件，或直接双击任意支持的文件。")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
    }

    private func row(for item: RecentDocumentItem) -> some View {
        Button {
            open(item.url)
        } label: {
            HStack(spacing: 8) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                    .resizable()
                    .frame(width: 18, height: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(abbreviatedPath(item.parentDirectoryPath))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(item.url.path)
    }

    private func abbreviatedPath(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }

    private func refresh() {
        items = catalog.items
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url)
    }

    private func open(_ url: URL) {
        guard opener?.open(url) == true else {
            failedFileName = url.lastPathComponent
            return
        }
    }
}
