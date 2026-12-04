import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖保存控制器 / 保存工作流 / 外部文件冲突处理。
@Suite("Save pipeline and external file coverage")
@MainActor
struct SavePipelineAndExternalFileCoverageTests {

    private func makeTextEdit(line: Int, character: Int, length: Int, newText: String) -> TextEdit {
        TextEdit(
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: line, character: character + length)
            ),
            newText: newText
        )
    }

    private func makeWorkspaceEdit() -> WorkspaceEdit {
        WorkspaceEdit(
            changes: [
                "file:///tmp/deferred.swift": [makeTextEdit(line: 0, character: 0, length: 0, newText: "x")]
            ],
            documentChanges: nil
        )
    }

    private func makeOptions(
        trim: Bool = true,
        finalNewline: Bool = true,
        formatOnSave: Bool = false,
        organizeImports: Bool = false,
        fixAll: Bool = false
    ) -> EditorSavePipelineOptions {
        EditorSavePipelineOptions(
            textParticipants: EditorSaveParticipantOptions(
                trimTrailingWhitespace: trim,
                insertFinalNewline: finalNewline
            ),
            formatOnSave: formatOnSave,
            organizeImportsOnSave: organizeImports,
            fixAllOnSave: fixAll
        )
    }

    // MARK: - EditorSaveController

    @Test("save controller applies prepared text and deferred code actions")
    func saveControllerAppliesDeferredActions() async {
        let controller = EditorSaveController()
        let url = URL(fileURLWithPath: "/tmp/deferred.swift")
        let edit = makeWorkspaceEdit()

        var preparedText: String?
        var appliedEdits: [WorkspaceEdit] = []
        var savedContent: String?
        var requestedKinds: [[CodeActionKind]] = []

        let withEdit = CodeAction(title: "with edit", kind: .SourceFixAll, edit: edit)
        let withoutEdit = CodeAction(title: "without edit", kind: .SourceFixAll)
        let needsResolve = CodeAction(title: "resolve", kind: .SourceOrganizeImports)

        await controller.prepareAndSaveNow(
            currentContent: "let a = 1   ",
            fileURL: url,
            options: makeOptions(organizeImports: true, fixAll: true),
            tabSize: 4,
            insertSpaces: true,
            currentFileURL: { url },
            prepareFormatting: { _, _, _ in nil },
            applyPreparedSaveText: { preparedText = $0 },
            currentText: { "let a = 1\n" },
            diagnostics: { [] },
            requestCodeActions: { _, _, kinds in
                requestedKinds.append(kinds)
                return [withEdit, withoutEdit, needsResolve]
            },
            resolveCodeAction: { action in
                var resolved = action
                resolved.edit = edit
                return resolved
            },
            isCodeActionResolveSupported: true,
            applyWorkspaceEdit: { appliedEdits.append($0) },
            performSave: { content, _ in savedContent = content }
        )

        #expect(preparedText == "let a = 1\n")
        #expect(requestedKinds == [[.SourceOrganizeImports, .SourceFixAll]])
        #expect(appliedEdits.count == 3)
        #expect(savedContent == "let a = 1\n")
    }

    @Test("save controller stops when no code actions are returned")
    func saveControllerWithoutCodeActions() async {
        let controller = EditorSaveController()
        let url = URL(fileURLWithPath: "/tmp/deferred.swift")
        var savedContent: String?

        await controller.prepareAndSaveNow(
            currentContent: "abc",
            fileURL: url,
            options: makeOptions(trim: false, finalNewline: false, fixAll: true),
            tabSize: 4,
            insertSpaces: true,
            currentFileURL: { url },
            prepareFormatting: { _, _, _ in nil },
            applyPreparedSaveText: { _ in },
            currentText: { "abc" },
            diagnostics: { [] },
            requestCodeActions: { _, _, _ in [] },
            resolveCodeAction: { $0 },
            isCodeActionResolveSupported: false,
            applyWorkspaceEdit: { _ in },
            performSave: { content, _ in savedContent = content }
        )
        #expect(savedContent == "abc")
    }

    @Test("save controller skips deferred actions without current text")
    func saveControllerWithoutCurrentText() async {
        let controller = EditorSaveController()
        let url = URL(fileURLWithPath: "/tmp/deferred.swift")
        var savedContent: String?
        var requested = false

        await controller.prepareAndSaveNow(
            currentContent: "abc",
            fileURL: url,
            options: makeOptions(trim: false, finalNewline: false, organizeImports: true),
            tabSize: 4,
            insertSpaces: true,
            currentFileURL: { url },
            prepareFormatting: { _, _, _ in nil },
            applyPreparedSaveText: { _ in },
            currentText: { nil },
            diagnostics: { [] },
            requestCodeActions: { _, _, _ in
                requested = true
                return []
            },
            resolveCodeAction: { $0 },
            isCodeActionResolveSupported: false,
            applyWorkspaceEdit: { _ in },
            performSave: { content, _ in savedContent = content }
        )
        #expect(requested == false)
        #expect(savedContent == "abc")
    }

    @Test("save controller aborts when the active file changed")
    func saveControllerAbortsOnFileSwitch() async {
        let controller = EditorSaveController()
        let url = URL(fileURLWithPath: "/tmp/deferred.swift")
        var saved = false

        await controller.prepareAndSaveNow(
            currentContent: "abc",
            fileURL: url,
            options: makeOptions(trim: false, finalNewline: false),
            tabSize: 4,
            insertSpaces: true,
            currentFileURL: { URL(fileURLWithPath: "/tmp/other.swift") },
            prepareFormatting: { _, _, _ in nil },
            applyPreparedSaveText: { _ in },
            currentText: { "abc" },
            diagnostics: { [] },
            requestCodeActions: { _, _, _ in [] },
            resolveCodeAction: { $0 },
            isCodeActionResolveSupported: false,
            applyWorkspaceEdit: { _ in },
            performSave: { _, _ in saved = true }
        )
        #expect(saved == false)
    }

    // MARK: - EditorSaveWorkflowController

    @Test("save workflow forwards non-empty content to the save controller")
    func saveWorkflowForwardsContent() async {
        let workflow = EditorSaveWorkflowController()
        let saveController = EditorSaveController()
        let url = URL(fileURLWithPath: "/tmp/workflow.swift")
        var savedContent: String?

        await workflow.prepareAndSaveNow(
            currentContent: "abc",
            fileURL: url,
            saveController: saveController,
            options: makeOptions(trim: false, finalNewline: false),
            tabSize: 4,
            insertSpaces: true,
            currentFileURL: { url },
            prepareFormatting: { _, _, _ in nil },
            applyPreparedSaveText: { _ in },
            currentText: { "abc" },
            diagnostics: { [] },
            requestCodeActions: { _, _, _ in [] },
            resolveCodeAction: { $0 },
            isCodeActionResolveSupported: false,
            applyWorkspaceEdit: { _ in },
            performSave: { content, _ in savedContent = content }
        )
        #expect(savedContent == "abc")
    }

    // MARK: - EditorExternalFileController

    @Test("external file controller manages the conflict lifecycle")
    func externalFileConflictLifecycle() {
        let controller = EditorExternalFileController(pollInterval: 3600)
        let date = Date(timeIntervalSince1970: 1_000_000)

        #expect(controller.shouldReloadForChange(currentModDate: date, hasUnsavedChanges: true))
        controller.recordUnchangedModificationDate(date)
        #expect(controller.shouldReloadForChange(currentModDate: date, hasUnsavedChanges: false) == false)

        var reloadCount = 0
        controller.reloadConflict(
            applyExternalContent: { _, _ in reloadCount += 1 },
            clearConflict: {},
            syncSession: {}
        )
        #expect(reloadCount == 0)

        controller.keepEditorVersionForConflict(
            hasUnsavedChanges: true,
            clearConflict: {},
            setSaveState: { _ in },
            syncSession: {}
        )
        #expect(controller.conflictState == nil)

        #expect(controller.registerConflictIfNeeded(content: "a", modificationDate: date))
        #expect(controller.registerConflictIfNeeded(content: "a", modificationDate: date) == false)
        #expect(controller.conflictState?.content == "a")

        var appliedContent: String?
        var cleared = false
        var synced = false
        controller.reloadConflict(
            applyExternalContent: { content, _ in appliedContent = content },
            clearConflict: { cleared = true },
            syncSession: { synced = true }
        )
        #expect(appliedContent == "a")
        #expect(cleared)
        #expect(synced)
        #expect(controller.conflictState?.content == "a")

        var stateIsEditing: Bool?
        controller.keepEditorVersionForConflict(
            hasUnsavedChanges: true,
            clearConflict: { cleared = false },
            setSaveState: { stateIsEditing = $0 },
            syncSession: { synced = false }
        )
        #expect(stateIsEditing == true)
        // keepEditorVersionForConflict 只更新已知修改时间，冲突状态由调用方的 clearConflict 负责清理
        #expect(controller.conflictState?.content == "a")
        #expect(controller.shouldReloadForChange(currentModDate: date, hasUnsavedChanges: false) == false)

        #expect(controller.registerConflictIfNeeded(content: "b", modificationDate: date))
        controller.recordAppliedExternalContent(modificationDate: date)
        #expect(controller.conflictState == nil)

        #expect(controller.registerConflictIfNeeded(content: "c", modificationDate: date))
        controller.clearConflict()
        #expect(controller.conflictState == nil)
    }

    @Test("external file controller starts and tears down a watcher")
    func externalFileWatcherLifecycle() throws {
        let previousVerbose = EditorExternalFileController.verbose
        EditorExternalFileController.verbose = true
        defer { EditorExternalFileController.verbose = previousVerbose }

        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("watch-\(UUID().uuidString).txt")
        try "x".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let controller = EditorExternalFileController(pollInterval: 3600)
        controller.setupWatcher(for: url) { _, _ in }
        #expect(EditorExternalFileController.getModificationDate(of: url) != nil)

        var cleared = false
        controller.cleanupWatcher(clearConflict: { cleared = true })
        #expect(cleared)
        #expect(controller.conflictState == nil)
    }

    @Test("external file controller loads text and reports missing files")
    func externalFileLoadText() async throws {
        let controller = EditorExternalFileController(pollInterval: 3600)
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("load-\(UUID().uuidString).txt")
        try "hello".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let loaded = try await controller.loadExternalText(from: url)
        #expect(loaded == "hello")

        let missing = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("missing-\(UUID().uuidString).txt")
        await #expect(throws: (any Error).self) {
            _ = try await controller.loadExternalText(from: missing)
        }
    }
}
