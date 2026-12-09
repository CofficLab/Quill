#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import EditorTextView
import Foundation
import XCTest
@testable import EditorService

/// 覆盖 EditorState+SaveWorkflow：自动保存守卫、手动保存管线、
/// 外部文件冲突/重载流程与文件 watcher 生命周期。
@MainActor
final class EditorStateSaveWorkflowCoverageTests: XCTestCase {

    private var scratchDirectory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        scratchDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorStateSaveWorkflow-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratchDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let scratchDirectory {
            try? FileManager.default.removeItem(at: scratchDirectory)
        }
        scratchDirectory = nil
        try super.tearDownWithError()
    }

    // MARK: - Helpers

    private func makeState() -> EditorState {
        EditorState(editorExtensions: EditorExtensionRegistry())
    }

    private func fileURL(_ name: String) -> URL {
        scratchDirectory.appendingPathComponent(name)
    }

    @discardableResult
    private func writeFile(_ name: String, contents: String) throws -> URL {
        let url = fileURL(name)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func readFile(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    private func prime(state: EditorState, text: String) {
        _ = state.documentController.load(text: text)
        state.content = state.documentController.textStorage
        state.totalLines = text.filter { $0 == "\n" }.count + 1
    }

    /// 轮询等待主线程条件成立，避免依赖固定时长。
    private func waitUntil(
        timeout: TimeInterval = 5,
        _ condition: @MainActor () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        return condition()
    }

    private func settle() async {
        try? await Task.sleep(nanoseconds: 250_000_000)
    }

    // MARK: - isAutoSaveEligible

    func testIsAutoSaveEligibleDefaultsToTrue() {
        let state = makeState()
        XCTAssertTrue(state.isAutoSaveEligible)
    }

    func testIsAutoSaveEligibleRejectsBinaryTruncatedAndReadOnly() {
        let state = makeState()

        state.isBinaryFile = true
        XCTAssertFalse(state.isAutoSaveEligible)
        state.isBinaryFile = false

        state.isTruncated = true
        XCTAssertFalse(state.isAutoSaveEligible)
        state.isTruncated = false

        state.isEditable = false
        XCTAssertFalse(state.isAutoSaveEligible)
        state.isEditable = true

        XCTAssertTrue(state.isAutoSaveEligible)
    }

    // MARK: - triggerAutoSave guards

    func testTriggerAutoSaveSkipsWhenModeIsOff() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("off.txt"))
        state.hasUnsavedChanges = true
        state.autoSaveMode = .off

        state.triggerAutoSave(reason: "test")
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testTriggerAutoSaveSkipsWhenExternalConflictExists() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("conflict.txt"))
        state.hasUnsavedChanges = true
        state.autoSaveMode = .onFocusChange
        state.hasExternalFileConflict = true

        state.triggerAutoSave(reason: "test")
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testTriggerAutoSaveSkipsWithoutFileURL() async {
        let state = makeState()
        state.hasUnsavedChanges = true
        state.autoSaveMode = .onFocusChange

        state.triggerAutoSave(reason: "test")
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testTriggerAutoSaveSkipsIneligibleFiles() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("binary.bin"))
        state.hasUnsavedChanges = true
        state.autoSaveMode = .onFocusChange
        state.isBinaryFile = true

        state.triggerAutoSave(reason: "test")
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testTriggerAutoSaveSkipsProjectPbxproj() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("project.pbxproj"))
        state.hasUnsavedChanges = true
        state.autoSaveMode = .onFocusChange
        XCTAssertTrue(state.isEditingProjectPBXProj)

        state.triggerAutoSave(reason: "test")
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testTriggerAutoSaveRunsWhenDirtyAndEligible() async throws {
        let state = makeState()
        let url = try writeFile("autosave.txt", contents: "old")
        state.testing_setCurrentFileURL(url)
        prime(state: state, text: "old")
        state.hasUnsavedChanges = true
        state.autoSaveMode = .onFocusChange

        state.triggerAutoSave(reason: "test")

        let finished = await waitUntil { state.saveState != .idle }
        XCTAssertTrue(finished, "自动保存链路未产生任何保存状态变化")
        XCTAssertTrue(state.hasUnsavedChanges == false || state.saveState != .idle)
    }

    // MARK: - saveNow / saveNowIfNeeded

    func testSaveNowIsNoOpWhileAlreadySaving() async {
        let state = makeState()
        state.testing_setCurrentFileURL(nil)
        state.saveState = .saving

        state.saveNow()
        await settle()

        XCTAssertEqual(state.saveState, .saving)
    }

    func testSaveNowIfNeededSkipsCleanDocument() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("clean.txt"))
        state.hasUnsavedChanges = false

        state.saveNowIfNeeded(reason: "test")
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testSaveNowIfNeededRunsForDirtyDocumentWithoutFile() async throws {
        let state = makeState()
        prime(state: state, text: "body")
        state.hasUnsavedChanges = true
        state.testing_setCurrentFileURL(nil)

        state.saveNowIfNeeded(reason: "test")
        await settle()

        // 没有关联文件时 prepareAndSaveNow 直接返回，不应写入任何状态。
        XCTAssertEqual(state.saveState, .idle)
        XCTAssertEqual(state.documentController.currentText, "body")
    }

    // MARK: - performSave

    func testPerformSaveWithNilURLIsNoOp() async {
        let state = makeState()
        state.performSave(content: "payload", to: nil)
        await settle()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testPerformSaveReportsMissingFile() async {
        let state = makeState()
        state.performSave(content: "payload", to: fileURL("does-not-exist.txt"))

        let reported = await waitUntil {
            if case .error = state.saveState { return true }
            return false
        }
        XCTAssertTrue(reported, "缺失文件应进入 error 状态")
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL("does-not-exist.txt").path))
    }

    func testPerformSaveWritesFileAndClearsDirtyFlag() async throws {
        let state = makeState()
        let url = try writeFile("save.txt", contents: "old")
        state.testing_setCurrentFileURL(url)
        state.hasUnsavedChanges = true

        state.performSave(content: "new content", to: url)

        let saved = await waitUntil { state.saveState == .saved }
        XCTAssertTrue(saved, "保存应进入 saved 状态")
        XCTAssertEqual(try readFile(url), "new content")
        XCTAssertFalse(state.hasUnsavedChanges)
    }

    func testPerformSaveReportsEncodingFailure() async throws {
        let state = makeState()
        let url = try writeFile("encoding.txt", contents: "old")
        state.testing_setCurrentFileURL(url)
        state.originalFileEncoding = .ascii

        state.performSave(content: "中文内容", to: url)

        let failed = await waitUntil {
            if case .error = state.saveState { return true }
            return false
        }
        XCTAssertTrue(failed, "无法按原编码写回时应进入 error 状态")
        XCTAssertEqual(try readFile(url), "old")
    }

    // MARK: - prepareSaveFormatting / applyPreparedSaveText

    func testPrepareSaveFormattingReturnsNilWhenServerReturnsNoEdits() async {
        let state = makeState()
        let result = await state.prepareSaveFormatting("let a = 1", tabSize: 4, insertSpaces: true)
        XCTAssertNil(result)
    }

    func testApplyPreparedSaveTextReplacesWholeDocument() {
        let state = makeState()
        prime(state: state, text: "a\nb")

        state.applyPreparedSaveText("x\ny\nz")

        XCTAssertEqual(state.content?.string, "x\ny\nz")
        XCTAssertEqual(state.totalLines, 3)
        XCTAssertEqual(state.documentController.currentText, "x\ny\nz")
    }

    // MARK: - prepareAndSaveNow

    func testPrepareAndSaveNowWithoutFileURLIsNoOp() async {
        let state = makeState()
        prime(state: state, text: "hello")

        await state.prepareAndSaveNow()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testPrepareAndSaveNowWithoutContentIsNoOp() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("empty.txt"))

        await state.prepareAndSaveNow()

        XCTAssertEqual(state.saveState, .idle)
    }

    func testPrepareAndSaveNowSyncsFocusedTextViewIntoBuffer() async {
        let state = makeState()
        prime(state: state, text: "buffer text")
        state.focusedTextView = TextView(string: "view text")

        await state.prepareAndSaveNow()

        XCTAssertEqual(state.documentController.currentText, "view text")
        XCTAssertEqual(state.content?.string, "view text")
    }

    func testPrepareAndSaveNowAppliesParticipantsAndWritesFile() async throws {
        let state = makeState()
        let url = try writeFile("pipeline.txt", contents: "old")
        state.testing_setCurrentFileURL(url)
        prime(state: state, text: "hello   ")
        state.hasUnsavedChanges = true

        await state.prepareAndSaveNow()

        let saved = await waitUntil { state.saveState == .saved }
        XCTAssertTrue(saved, "管线保存应进入 saved 状态")

        let written = try readFile(url)
        XCTAssertFalse(written.contains("   "), "保存时应裁剪行尾空白")
        XCTAssertTrue(written.hasSuffix("\n"), "保存时应补齐末尾换行")
        XCTAssertFalse(state.hasUnsavedChanges)
    }

    // MARK: - scheduleSuccessClear

    func testScheduleSuccessClearDoesNotClearSynchronously() async {
        let state = makeState()
        state.saveState = .saved

        state.scheduleSuccessClear()
        await settle()

        XCTAssertEqual(state.saveState, .saved)
    }

    // MARK: - File watcher

    func testSetupAndCleanupFileWatcher() throws {
        let state = makeState()
        let url = try writeFile("watched.txt", contents: "body")
        state.hasExternalFileConflict = true

        state.setupFileWatcher(for: url)
        state.cleanupFileWatcher()

        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertNil(state.externalFileController.conflictState)
    }

    func testCleanupFileWatcherWithoutSetupIsSafe() {
        let state = makeState()
        state.hasExternalFileConflict = true

        state.cleanupFileWatcher()

        XCTAssertFalse(state.hasExternalFileConflict)
    }

    // MARK: - pollFileChange / reloadIfFileChangedExternally

    func testPollFileChangeWithoutContentIsNoOp() async {
        let state = makeState()
        state.pollFileChange(url: fileURL("whatever.txt"), currentModDate: Date(timeIntervalSince1970: 0))
        await settle()

        XCTAssertNil(state.content)
        XCTAssertFalse(state.hasExternalFileConflict)
    }

    func testPollFileChangeAppliesExternalContentWhenClean() async throws {
        let state = makeState()
        let url = try writeFile("external.txt", contents: "from disk")
        prime(state: state, text: "in editor")
        state.hasUnsavedChanges = false

        state.pollFileChange(url: url, currentModDate: Date(timeIntervalSince1970: 1_000))

        let applied = await waitUntil { state.content?.string == "from disk" }
        XCTAssertTrue(applied, "无未保存改动时应直接应用外部内容")
        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertFalse(state.hasUnsavedChanges)
    }

    func testPollFileChangeRegistersConflictWhenDirty() async throws {
        let state = makeState()
        let url = try writeFile("dirty.txt", contents: "from disk")
        prime(state: state, text: "in editor")
        state.hasUnsavedChanges = true

        state.pollFileChange(url: url, currentModDate: Date(timeIntervalSince1970: 2_000))

        let registered = await waitUntil { state.hasExternalFileConflict }
        XCTAssertTrue(registered, "存在未保存改动时应登记外部冲突")
        if case .conflict = state.saveState {
            // 预期
        } else {
            XCTFail("冲突时应进入 conflict 保存状态，实际为 \(state.saveState)")
        }
        XCTAssertEqual(state.content?.string, "in editor")
    }

    func testPollFileChangeIgnoresUnchangedContent() async throws {
        let state = makeState()
        let url = try writeFile("same.txt", contents: "identical")
        prime(state: state, text: "identical")
        state.hasUnsavedChanges = false

        state.pollFileChange(url: url, currentModDate: Date(timeIntervalSince1970: 3_000))
        await settle()

        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertEqual(state.content?.string, "identical")
    }

    func testPollFileChangeHandlesMissingFile() async {
        let state = makeState()
        prime(state: state, text: "in editor")
        state.hasUnsavedChanges = false

        state.pollFileChange(url: fileURL("gone.txt"), currentModDate: Date(timeIntervalSince1970: 4_000))
        await settle()

        XCTAssertEqual(state.content?.string, "in editor")
        XCTAssertFalse(state.hasExternalFileConflict)
    }

    // MARK: - Conflict lifecycle

    func testRegisterExternalFileConflictDeduplicates() {
        let state = makeState()
        let date = Date(timeIntervalSince1970: 5_000)

        state.registerExternalFileConflict("disk", modificationDate: date)
        XCTAssertTrue(state.hasExternalFileConflict)
        if case .conflict = state.saveState {} else { XCTFail("应进入 conflict 状态") }

        state.saveState = .idle
        state.registerExternalFileConflict("disk", modificationDate: date)
        XCTAssertEqual(state.saveState, .idle, "重复登记同一冲突不应再次改写保存状态")
    }

    func testClearExternalFileConflict() {
        let state = makeState()
        state.registerExternalFileConflict("disk", modificationDate: Date(timeIntervalSince1970: 6_000))
        XCTAssertTrue(state.hasExternalFileConflict)

        state.clearExternalFileConflict()

        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertNil(state.externalFileController.conflictState)
    }

    func testReloadExternalFileConflictAppliesContent() {
        let state = makeState()
        prime(state: state, text: "in editor")
        state.hasUnsavedChanges = true
        state.registerExternalFileConflict("disk version", modificationDate: Date(timeIntervalSince1970: 7_000))

        state.reloadExternalFileConflict()

        XCTAssertEqual(state.content?.string, "disk version")
        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertFalse(state.hasUnsavedChanges)
        XCTAssertEqual(state.saveState, .idle)
    }

    func testReloadExternalFileConflictWithoutConflictIsNoOp() {
        let state = makeState()
        prime(state: state, text: "in editor")

        state.reloadExternalFileConflict()

        XCTAssertEqual(state.content?.string, "in editor")
        XCTAssertEqual(state.saveState, .idle)
    }

    func testKeepEditorVersionForConflictWhenDirty() {
        let state = makeState()
        state.hasUnsavedChanges = true
        state.registerExternalFileConflict("disk", modificationDate: Date(timeIntervalSince1970: 8_000))

        state.keepEditorVersionForExternalConflict()

        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertEqual(state.saveState, .editing)
    }

    func testKeepEditorVersionForConflictWhenClean() {
        let state = makeState()
        state.hasUnsavedChanges = false
        state.registerExternalFileConflict("disk", modificationDate: Date(timeIntervalSince1970: 9_000))

        state.keepEditorVersionForExternalConflict()

        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertEqual(state.saveState, .idle)
    }

    func testKeepEditorVersionWithoutConflictIsNoOp() {
        let state = makeState()
        state.hasUnsavedChanges = true
        state.saveState = .editing

        state.keepEditorVersionForExternalConflict()

        XCTAssertEqual(state.saveState, .editing)
    }

    // MARK: - applyExternalContent

    func testApplyExternalContentReplacesDocumentAndResetsDirtyState() {
        let state = makeState()
        prime(state: state, text: "old\ntext")
        state.hasUnsavedChanges = true
        state.saveState = .editing

        state.applyExternalContent("new\ntext\nhere", modificationDate: Date(timeIntervalSince1970: 10_000))

        XCTAssertEqual(state.content?.string, "new\ntext\nhere")
        XCTAssertEqual(state.totalLines, 3)
        XCTAssertFalse(state.hasUnsavedChanges)
        XCTAssertEqual(state.saveState, .idle)
        XCTAssertFalse(state.hasExternalFileConflict)
        XCTAssertFalse(state.documentController.hasChangesComparedToPersistedSnapshot("new\ntext\nhere"))
    }
}

#endif
