import AppKit
import SwiftUI

/// Rail 侧栏：最近打开过的图片。
struct ImageStudioListView: View {
    @ObservedObject var model: ImageStudioModel

    var body: some View {
        List {
            if model.recents.isEmpty {
                Section {
                    Text("还没有打开过图片。使用主区域的「打开图片」开始。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
            } else {
                Section("最近打开") {
                    ForEach(model.recents) { recent in
                        Button {
                            model.open(url: recent.url)
                        } label: {
                            recentRow(recent)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func recentRow(_ recent: ImageStudioRecent) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "photo")
                .foregroundStyle(.tint)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(recent.name)
                    .font(.callout)
                    .lineLimit(1)
                Text(recent.url.deletingLastPathComponent().path)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }
}
