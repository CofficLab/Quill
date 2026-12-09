import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖 viewport 调度器 / 请求缓存 / 文件操作 URI 解析的剩余分支。
@Suite("Scheduler, cache and file URI coverage")
struct SchedulerCacheAndFileURICoverageTests {

    private actor ExecutionRecorder {
        private var recorded: [String] = []

        func record(_ value: String) {
            recorded.append(value)
        }

        func count() -> Int {
            recorded.count
        }

        func values() -> [String] {
            recorded
        }
    }

    private func waitForCount(
        _ recorder: ExecutionRecorder,
        atLeast expected: Int,
        timeoutMs: Int = 2000
    ) async {
        let deadline = CFAbsoluteTimeGetCurrent() + Double(timeoutMs) / 1000.0
        while CFAbsoluteTimeGetCurrent() < deadline {
            if await recorder.count() >= expected { return }
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    // MARK: - LSPViewportScheduler

    @Test("三种请求类型完成后清空任务槽位")
    @MainActor
    func viewportSchedulerCompletesAllKinds() async {
        let scheduler = LSPViewportScheduler()
        let recorder = ExecutionRecorder()

        scheduler.scheduleInlayHints(debounceMs: 1) { await recorder.record("inlayHints") }
        await waitForCount(recorder, atLeast: 1)

        scheduler.scheduleDiagnostics(debounceMs: 1) { await recorder.record("diagnostics") }
        await waitForCount(recorder, atLeast: 2)

        scheduler.scheduleCodeActions(debounceMs: 1) { await recorder.record("codeActions") }
        await waitForCount(recorder, atLeast: 3)

        #expect(await recorder.values() == ["inlayHints", "diagnostics", "codeActions"])
    }

    @Test("取消指定类型后任务不再执行")
    @MainActor
    func viewportSchedulerCancelsCodeActions() async {
        let scheduler = LSPViewportScheduler()
        let recorder = ExecutionRecorder()

        scheduler.scheduleCodeActions(debounceMs: 50_000) { await recorder.record("codeActions") }
        scheduler.cancel(.codeActions)
        try? await Task.sleep(for: .milliseconds(30))

        #expect(await recorder.count() == 0)

        scheduler.cancelAll()
    }

    @Test("默认优先级与 debounce 常量")
    @MainActor
    func viewportSchedulerDefaults() {
        #expect(LSPViewportScheduler.Kind.inlayHints.defaultPriority == .low)
        #expect(LSPViewportScheduler.Kind.diagnostics.defaultPriority == .medium)
        #expect(LSPViewportScheduler.Kind.codeActions.defaultPriority == .high)
        #expect(LSPViewportScheduler.Kind.inlayHints.defaultDebounceMs == 500)
        #expect(LSPViewportScheduler.Kind.diagnostics.defaultDebounceMs == 300)
        #expect(LSPViewportScheduler.Kind.codeActions.defaultDebounceMs == 400)
    }

    // MARK: - LSPRequestCache

    @Test("缓存写满后淘汰最久未使用的条目")
    @MainActor
    func requestCacheEvictsLeastRecentlyUsed() {
        let cache = LSPRequestCache()

        for index in 0..<LSPRequestCache.maxCacheEntries {
            cache.set(kind: .inlayHints, uri: "file:///a.swift", line: index, character: 0, value: index)
        }

        cache.set(
            kind: .inlayHints,
            uri: "file:///a.swift",
            line: LSPRequestCache.maxCacheEntries,
            character: 0,
            value: -1
        )

        let evicted: Int? = cache.get(kind: .inlayHints, uri: "file:///a.swift", line: 0, character: 0)
        #expect(evicted == nil)

        let kept: Int? = cache.get(kind: .inlayHints, uri: "file:///a.swift", line: 1, character: 0)
        #expect(kept == 1)

        let newest: Int? = cache.get(
            kind: .inlayHints,
            uri: "file:///a.swift",
            line: LSPRequestCache.maxCacheEntries,
            character: 0
        )
        #expect(newest == -1)
    }

    // MARK: - WorkspaceEditFileOperations.fileURL

    @Test("fileURL 覆盖无法解析为 URL 的 file:// 回退分支")
    func fileURLFallbackBranches() {
        // URL(string:) 返回 nil，且百分号编码非法 → 使用原始路径
        let invalid = WorkspaceEditFileOperations.fileURL(from: "file://%zz/x")
        #expect(invalid?.lastPathComponent == "x")

        // localhost 前缀被剥离
        let localhost = WorkspaceEditFileOperations.fileURL(from: "file://localhost%zz/dir/a.txt")
        #expect(localhost?.lastPathComponent == "a.txt")

        // 百分号编码可解码
        let decoded = WorkspaceEditFileOperations.fileURL(from: "file:// /tmp/a%20b.txt")
        #expect(decoded?.lastPathComponent == "a b.txt")
    }

    @Test("覆盖目标文件存在但无法删除时重命名失败")
    func renameFileFailsWhenTargetCannotBeRemoved() async throws {
        guard getuid() != 0 else { return }

        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("quill-rename-\(UUID().uuidString)", isDirectory: true)
        let protected = root.appendingPathComponent("protected", isDirectory: true)
        let oldURL = root.appendingPathComponent("old.txt")
        let newURL = protected.appendingPathComponent("new.txt")

        try fileManager.createDirectory(at: protected, withIntermediateDirectories: true)
        try "old".write(to: oldURL, atomically: true, encoding: .utf8)
        try "new".write(to: newURL, atomically: true, encoding: .utf8)
        try fileManager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: protected.path)

        defer {
            try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: protected.path)
            try? fileManager.removeItem(at: root)
        }

        let executor = WorkspaceEditFileOperationsExecutor()
        let succeeded = await executor.applyRenameFile(
            oldURI: oldURL.path,
            newURI: newURL.path,
            overwrite: true,
            ignoreIfExists: false
        )
        #expect(succeeded == false)
    }
}
