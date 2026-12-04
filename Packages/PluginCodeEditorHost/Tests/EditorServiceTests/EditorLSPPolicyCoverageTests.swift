#if canImport(XCTest)
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// 覆盖 LSP 下的纯策略类：LSPDebouncer / LSPConfig / LSPProgressProvider / LSPDiagnosticBuildContextPolicy。
final class EditorLSPPolicyCoverageTests: XCTestCase {

    // MARK: - LSPDebouncer

    func testDebouncerConstants() {
        XCTAssertEqual(LSPDebouncer.defaultDebounceDelay, 150_000_000)
        XCTAssertEqual(LSPDebouncer.defaultThrottleInterval, 250_000_000)
    }

    func testDebounceReturnsOperationResult() async {
        let debouncer = LSPDebouncer()
        let result = await debouncer.debounce(key: "k", delay: 1_000_000) { 42 }
        XCTAssertEqual(result, 42)
    }

    func testDebounceReturnsNilWhenOperationReturnsNil() async {
        let debouncer = LSPDebouncer()
        let result: Int? = await debouncer.debounce(key: "k", delay: 1_000_000) { nil }
        XCTAssertNil(result)
    }

    func testDebounceCancelsPreviousRequestForSameKey() async {
        let debouncer = LSPDebouncer()
        let first = Task { await debouncer.debounce(key: "same", delay: 400_000_000) { 1 } }
        try? await Task.sleep(nanoseconds: 100_000_000)
        let second = await debouncer.debounce(key: "same", delay: 1_000_000) { 2 }

        XCTAssertEqual(second, 2)
        let firstValue = await first.value
        XCTAssertNil(firstValue)
    }

    func testDebounceKeepsDifferentKeysIndependent() async {
        let debouncer = LSPDebouncer()
        let first = Task { await debouncer.debounce(key: "a", delay: 50_000_000) { 1 } }
        let second = Task { await debouncer.debounce(key: "b", delay: 50_000_000) { 2 } }

        let firstValue = await first.value
        let secondValue = await second.value
        XCTAssertEqual(firstValue, 1)
        XCTAssertEqual(secondValue, 2)
    }

    func testDebounceCancelKeyCancelsPendingTask() async {
        let debouncer = LSPDebouncer()
        let pending = Task { await debouncer.debounce(key: "cancel", delay: 400_000_000) { 1 } }
        try? await Task.sleep(nanoseconds: 100_000_000)
        await debouncer.cancel(key: "cancel")

        let pendingValue = await pending.value
        XCTAssertNil(pendingValue)
    }

    func testDebounceCancelAllCancelsPendingTasksAndResetsThrottle() async {
        let debouncer = LSPDebouncer()
        let pending = Task { await debouncer.debounce(key: "cancel-all", delay: 400_000_000) { 1 } }
        try? await Task.sleep(nanoseconds: 100_000_000)
        await debouncer.cancelAll()
        let pendingValue = await pending.value
        XCTAssertNil(pendingValue)

        // cancelAll 会清空节流窗口，下一次节流调用应立即执行
        let throttled = await debouncer.throttle(key: "cancel-all", interval: 10_000_000_000) { 7 }
        XCTAssertEqual(throttled, 7)
    }

    func testThrottleReturnsFirstResultThenSuppressesWithinInterval() async {
        let debouncer = LSPDebouncer()
        let first = await debouncer.throttle(key: "t", interval: 10_000_000_000) { 1 }
        let second = await debouncer.throttle(key: "t", interval: 10_000_000_000) { 2 }

        XCTAssertEqual(first, 1)
        XCTAssertNil(second)
    }

    func testThrottleKeepsDifferentKeysIndependent() async {
        let debouncer = LSPDebouncer()
        let first = await debouncer.throttle(key: "a", interval: 10_000_000_000) { 1 }
        let second = await debouncer.throttle(key: "b", interval: 10_000_000_000) { 2 }

        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 2)
    }

    func testThrottleReturnsNilWhenOperationReturnsNil() async {
        let debouncer = LSPDebouncer()
        let result: Int? = await debouncer.throttle(key: "nil", interval: 1_000_000) { nil }
        XCTAssertNil(result)
    }

    // MARK: - LSPConfig

    func testServerConfigRegistrationAndLookup() {
        LSPConfig.resetAll()
        defer { LSPConfig.resetAll() }

        XCTAssertTrue(LSPConfig.registeredLanguageIds.isEmpty)
        XCTAssertFalse(LSPConfig.isRegistered(for: "swift"))
        XCTAssertNil(LSPConfig.serverConfig(for: "swift"))

        let config = LSPConfig.ServerConfig(
            languageId: "swift",
            execPath: "/usr/bin/swift-lsp",
            arguments: ["--stdio"],
            env: ["KEY": "VALUE"]
        )
        LSPConfig.registerServerConfig(for: "swift", config: config)

        XCTAssertTrue(LSPConfig.isRegistered(for: "swift"))
        XCTAssertEqual(LSPConfig.registeredLanguageIds, ["swift"])
        XCTAssertEqual(LSPConfig.serverConfig(for: "swift"), config)

        LSPConfig.registerServerProvider(for: "go") { nil }
        XCTAssertTrue(LSPConfig.isRegistered(for: "go"))
        XCTAssertNil(LSPConfig.serverConfig(for: "go"))
        XCTAssertEqual(LSPConfig.registeredLanguageIds, ["go", "swift"])

        LSPConfig.resetCache()
        XCTAssertEqual(LSPConfig.serverConfig(for: "swift"), config)

        LSPConfig.resetAll()
        XCTAssertTrue(LSPConfig.registeredLanguageIds.isEmpty)
    }

    func testWarmUpCacheReportsAvailability() async {
        LSPConfig.resetAll()
        defer { LSPConfig.resetAll() }

        let empty = await LSPConfig.warmUpCacheInBackground()
        XCTAssertFalse(empty)

        LSPConfig.registerServerProvider(for: "empty-exec") {
            LSPConfig.ServerConfig(languageId: "empty-exec", execPath: "")
        }
        let emptyExec = await LSPConfig.warmUpCacheInBackground()
        XCTAssertFalse(emptyExec)

        LSPConfig.registerServerConfig(
            for: "available",
            config: LSPConfig.ServerConfig(languageId: "available", execPath: "/usr/bin/true")
        )
        let available = await LSPConfig.warmUpCacheInBackground()
        XCTAssertTrue(available)
    }

    // MARK: - LSPDiagnosticBuildContextPolicy

    func testNoSuchModuleNameParsing() {
        XCTAssertTrue(LSPDiagnosticBuildContextPolicy.isNoSuchModuleDiagnostic("No such module 'Foo'"))
        XCTAssertFalse(LSPDiagnosticBuildContextPolicy.isNoSuchModuleDiagnostic("Cannot find type 'Foo'"))

        XCTAssertEqual(LSPDiagnosticBuildContextPolicy.noSuchModuleName(from: "No such module 'Foo'"), "Foo")
        XCTAssertEqual(LSPDiagnosticBuildContextPolicy.noSuchModuleName(from: "no such module '  Bar  '"), "Bar")
        XCTAssertNil(LSPDiagnosticBuildContextPolicy.noSuchModuleName(from: "No such module Foo"))
        XCTAssertNil(LSPDiagnosticBuildContextPolicy.noSuchModuleName(from: "No such module 'Unterminated"))
        XCTAssertNil(LSPDiagnosticBuildContextPolicy.noSuchModuleName(from: "No such module ''"))
        XCTAssertNil(LSPDiagnosticBuildContextPolicy.noSuchModuleName(from: "other message"))
    }

    func testFilteredDiagnosticsKeepsOnlyPublishableEntries() {
        let diagnostics = [
            makeDiagnostic(message: "No such module 'Missing'"),
            makeDiagnostic(message: "Cannot find type 'Foo' in scope"),
        ]

        XCTAssertEqual(
            LSPDiagnosticBuildContextPolicy.filteredDiagnostics(diagnostics, buildServerPathAvailable: false).count,
            1
        )
        XCTAssertEqual(
            LSPDiagnosticBuildContextPolicy.filteredDiagnostics(diagnostics, buildServerPathAvailable: true).count,
            2
        )
        XCTAssertEqual(
            LSPDiagnosticBuildContextPolicy.filteredDiagnostics(
                diagnostics,
                buildServerPathAvailable: true,
                knownModuleNames: ["Missing"]
            ).count,
            1
        )
    }

    func testKnownModuleNamesReadsCompileDatabaseAndCaches() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LSPDiagnosticPolicy-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let buildServerPath = directory.appendingPathComponent("buildServer.json").path
        XCTAssertTrue(LSPDiagnosticBuildContextPolicy.knownModuleNames(inCompileDatabaseForBuildServerPath: buildServerPath).isEmpty)

        let compileURL = directory.appendingPathComponent(".compile")
        let entries: [[String: Any]] = [
            ["module_name": "Alpha"],
            ["module_name": "  Beta  "],
            ["module_name": ""],
            ["other": "value"],
        ]
        try JSONSerialization.data(withJSONObject: entries).write(to: compileURL)

        let modules = LSPDiagnosticBuildContextPolicy.knownModuleNames(inCompileDatabaseForBuildServerPath: buildServerPath)
        XCTAssertEqual(modules, ["Alpha", "Beta"])

        // 第二次命中缓存
        let cached = LSPDiagnosticBuildContextPolicy.knownModuleNames(inCompileDatabaseForBuildServerPath: buildServerPath)
        XCTAssertEqual(cached, ["Alpha", "Beta"])
    }

    func testKnownModuleNamesReturnsEmptyForInvalidJSON() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LSPDiagnosticPolicyInvalid-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        try Data("not json".utf8).write(to: directory.appendingPathComponent(".compile"))

        let buildServerPath = directory.appendingPathComponent("buildServer.json").path
        XCTAssertTrue(
            LSPDiagnosticBuildContextPolicy.knownModuleNames(inCompileDatabaseForBuildServerPath: buildServerPath).isEmpty
        )
    }

    private func makeDiagnostic(message: String) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 1)
            ),
            severity: .error,
            message: message
        )
    }
}

/// 覆盖 LSPProgressProvider 的进度任务状态机。
@MainActor
final class LSPProgressProviderCoverageTests: XCTestCase {

    func testProviderIgnoresInvalidPayloads() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "t", value: nil)
        provider.updateProgress(token: "t", value: .string("begin"))
        provider.updateProgress(token: "t", value: .hash(["kind": .number(1)]))
        provider.updateProgress(token: "t", value: .hash([:]))
        provider.updateProgress(token: "t", value: .hash(["kind": .string("unknown")]))

        XCTAssertTrue(provider.activeTasks.isEmpty)
        XCTAssertFalse(provider.hasActiveWork)
        XCTAssertNil(provider.primaryActiveTask)
    }

    func testBeginReportAndEndTransitions() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "a", value: .hash([
            "kind": .string("begin"),
            "title": .string("Indexing"),
            "message": .string("starting"),
            "percentage": .number(10),
            "cancellable": .bool(true),
        ]))

        XCTAssertEqual(provider.activeTasks["a"]?.title, "Indexing")
        XCTAssertEqual(provider.activeTasks["a"]?.message, "starting")
        XCTAssertEqual(provider.activeTasks["a"]?.percentage, 10)
        XCTAssertEqual(provider.activeTasks["a"]?.cancellable, true)
        XCTAssertEqual(provider.activeTasks["a"]?.state, .inProgress)
        XCTAssertTrue(provider.hasActiveWork)
        XCTAssertEqual(provider.primaryActiveTask?.token, "a")

        provider.updateProgress(token: "a", value: .hash([
            "kind": .string("report"),
            "message": .string("halfway"),
            "percentage": .number(50),
        ]))
        XCTAssertEqual(provider.activeTasks["a"]?.message, "halfway")
        XCTAssertEqual(provider.activeTasks["a"]?.percentage, 50)

        provider.updateProgress(token: "a", value: .hash(["kind": .string("end")]))
        XCTAssertEqual(provider.activeTasks["a"]?.state, .completed)
        XCTAssertFalse(provider.hasActiveWork)
        XCTAssertNil(provider.primaryActiveTask)
    }

    func testBeginUsesDefaultsForMissingFields() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "b", value: .hash([
            "kind": .string("begin"),
            "title": .number(3),
            "message": .number(4),
            "percentage": .string("nope"),
            "cancellable": .string("nope"),
        ]))

        let task = provider.activeTasks["b"]
        XCTAssertEqual(task?.title, "")
        XCTAssertNil(task?.message)
        XCTAssertNil(task?.percentage)
        XCTAssertEqual(task?.cancellable, false)
    }

    func testReportAndEndIgnoreUnknownTokens() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "unknown", value: .hash(["kind": .string("report")]))
        provider.updateProgress(token: "unknown", value: .hash(["kind": .string("end")]))

        XCTAssertTrue(provider.activeTasks.isEmpty)
    }

    func testReportPreservesPreviousValuesWhenFieldsMissing() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "c", value: .hash([
            "kind": .string("begin"),
            "title": .string("Build"),
            "message": .string("initial"),
            "percentage": .number(20),
        ]))
        provider.updateProgress(token: "c", value: .hash(["kind": .string("report")]))

        XCTAssertEqual(provider.activeTasks["c"]?.message, "initial")
        XCTAssertEqual(provider.activeTasks["c"]?.percentage, 20)
    }

    func testPrimaryActiveTaskPrefersHighestPercentageThenToken() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "low", value: .hash([
            "kind": .string("begin"),
            "title": .string("Low"),
            "percentage": .number(10),
        ]))
        provider.updateProgress(token: "high", value: .hash([
            "kind": .string("begin"),
            "title": .string("High"),
            "percentage": .number(90),
        ]))
        provider.updateProgress(token: "none", value: .hash([
            "kind": .string("begin"),
            "title": .string("None"),
        ]))

        XCTAssertEqual(provider.primaryActiveTask?.token, "high")

        // 相同百分比时按 token 升序
        provider.clear()
        provider.updateProgress(token: "b", value: .hash([
            "kind": .string("begin"),
            "title": .string("B"),
            "percentage": .number(50),
        ]))
        provider.updateProgress(token: "a", value: .hash([
            "kind": .string("begin"),
            "title": .string("A"),
            "percentage": .number(50),
        ]))
        XCTAssertEqual(provider.primaryActiveTask?.token, "a")
    }

    func testTaskLimitPrunesCompletedTasksFirst() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 2, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "done", value: .hash([
            "kind": .string("begin"),
            "title": .string("Done"),
        ]))
        provider.updateProgress(token: "done", value: .hash(["kind": .string("end")]))
        provider.updateProgress(token: "one", value: .hash([
            "kind": .string("begin"),
            "title": .string("One"),
        ]))
        provider.updateProgress(token: "two", value: .hash([
            "kind": .string("begin"),
            "title": .string("Two"),
        ]))

        XCTAssertEqual(provider.activeTasks.count, 2)
        XCTAssertNil(provider.activeTasks["done"])
    }

    func testStaleTasksArePrunedOnNextUpdate() {
        let provider = LSPProgressProvider(staleTaskTimeout: -1, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        defer { provider.clear() }

        provider.updateProgress(token: "stale", value: .hash([
            "kind": .string("begin"),
            "title": .string("Stale"),
        ]))
        XCTAssertEqual(provider.activeTasks.count, 1)

        provider.updateProgress(token: "fresh", value: .hash([
            "kind": .string("begin"),
            "title": .string("Fresh"),
        ]))
        XCTAssertNil(provider.activeTasks["stale"])
        XCTAssertNotNil(provider.activeTasks["fresh"])
    }

    func testClearRemovesAllTasks() {
        let provider = LSPProgressProvider(staleTaskTimeout: 600, maxActiveTaskCount: 8, pruningInterval: .seconds(3600))
        provider.updateProgress(token: "x", value: .hash([
            "kind": .string("begin"),
            "title": .string("X"),
        ]))
        XCTAssertFalse(provider.activeTasks.isEmpty)

        provider.clear()
        XCTAssertTrue(provider.activeTasks.isEmpty)
        XCTAssertFalse(provider.hasActiveWork)
    }

    func testProgressTaskIdentityAndStatePrunePriority() {
        let task = ProgressTask(
            token: "token",
            title: "Title",
            message: nil,
            percentage: nil,
            cancellable: false,
            state: .inProgress,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        XCTAssertEqual(task.id, "token")

        XCTAssertEqual(ProgressTask.TaskState.completed.prunePriority, 0)
        XCTAssertEqual(ProgressTask.TaskState.cancelled.prunePriority, 0)
        XCTAssertEqual(ProgressTask.TaskState.inProgress.prunePriority, 1)
    }
}
#endif
