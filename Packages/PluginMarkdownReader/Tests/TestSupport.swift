import Foundation

/// 测试专用的临时工作区：每个用例独占一个 UUID 子目录，结束时整体清理。
///
/// 所有用例都只触碰 `FileManager.default.temporaryDirectory` 下的内容，
/// 不依赖真实用户目录、网络或当前时间（除被测代码自身读取 mtime 外）。
struct TemporaryWorkspace {

    let root: URL

    init() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("PluginMarkdownReaderTests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        root = base.resolvingSymlinksInPath().standardizedFileURL
    }

    /// 工作区内的绝对路径（已解析符号链接）。
    func url(_ name: String) -> URL {
        root.appendingPathComponent(name)
    }

    /// 写入一个 UTF-8 文本文件，必要时创建中间目录。
    @discardableResult
    func write(_ text: String, to name: String) throws -> URL {
        let target = url(name)
        try FileManager.default.createDirectory(
            at: target.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: target)
        return target
    }

    /// 写入任意字节（用于非 UTF-8 编码分支）。
    @discardableResult
    func write(_ data: Data, to name: String) throws -> URL {
        let target = url(name)
        try FileManager.default.createDirectory(
            at: target.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: target)
        return target
    }

    func destroy() {
        try? FileManager.default.removeItem(at: root)
    }
}

/// 与被测代码一致的路径规范化方式。
func standardizedURL(_ url: URL) -> URL {
    url.resolvingSymlinksInPath().standardizedFileURL
}
