#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// 覆盖 EditorState+LanguageActions：peek / inline rename 生命周期、
/// preflight 判定、LSP 位置换算、文本编辑落地与项目上下文重新同步。
@MainActor
final class EditorStateLanguageActionsCoverageTests: XCTestCase {

    private var scratchDirectory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        scratchDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorStateLanguageActions-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratchDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let scratchDirectory {
            try? FileManager.default.removeItem(at: scratchDirectory)
        }
        scratchDirectory = nil
        try super.tearDownWithError()
    }

    private func makeState() -> EditorState {
        EditorState(editorExtensions: EditorExtensionRegistry())
    }

    private func fileURL(_ name: String) -> URL {
        scratchDirectory.appendingPathComponent(name)
    }

    private func textEdit(
        startLine: Int,
        startCharacter: Int,
        endLine: Int,
        endCharacter: Int,
        newText: String
    ) -> TextEdit {
        TextEdit(
            range: LSPRange(
                start: Position(line: startLine, character: startCharacter),
                end: Position(line: endLine, character: endCharacter)
            ),
            newText: newText
        )
    }

    // MARK: - Peek / inline rename lifecycle

    func testDismissPeekAndInlineRename() {
        let state = makeState()

        state.currentPeekPresentation = EditorPeekPresentation(
            mode: .definition,
            summary: "summary",
            items: []
        )
        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: "foo",
            isLoadingPreview: false,
            errorMessage: nil,
            previewSummary: nil,
            previewEdit: nil
        )

        state.dismissPeek()
        XCTAssertNil(state.currentPeekPresentation)

        state.dismissInlineRename()
        XCTAssertNil(state.currentInlineRenameState)
    }

    func testUpdateInlineRenameDraftInvalidatesPreview() {
        let state = makeState()

        // 没有进行中的重命名 → 直接返回
        state.updateInlineRenameDraft("ignored")
        XCTAssertNil(state.currentInlineRenameState)

        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: "foo",
            isLoadingPreview: true,
            errorMessage: "old error",
            previewSummary: nil,
            previewEdit: WorkspaceEdit(changes: nil, documentChanges: nil)
        )

        state.updateInlineRenameDraft("  bar  ")

        let renameState = state.currentInlineRenameState
        XCTAssertEqual(renameState?.draftName, "  bar  ")
        XCTAssertEqual(renameState?.trimmedDraftName, "bar")
        XCTAssertNil(renameState?.errorMessage)
        XCTAssertNil(renameState?.previewEdit)
    }

    func testStartInlineRenameRequiresPreviewAndEditable() {
        let state = makeState()
        state.content = NSTextStorage(string: "let foo = 1")
        state.setPrimarySelection(MultiCursorSelection(location: 4, length: 3))

        state.canPreview = false
        state.startInlineRename()
        XCTAssertNil(state.currentInlineRenameState)

        state.canPreview = true
        state.isEditable = false
        state.startInlineRename()
        XCTAssertNil(state.currentInlineRenameState)
    }

    func testStartInlineRenameWithoutSymbolShowsToast() {
        let state = makeState()
        state.canPreview = true
        state.isEditable = true
        state.content = NSTextStorage(string: "   ")
        state.setPrimarySelection(MultiCursorSelection(location: 0, length: 0))

        state.startInlineRename()
        XCTAssertNil(state.currentInlineRenameState)
    }

    func testStartInlineRenameSeedsStateFromSelection() {
        let state = makeState()
        state.canPreview = true
        state.isEditable = true
        state.content = NSTextStorage(string: "let foo = 1")
        state.setPrimarySelection(MultiCursorSelection(location: 4, length: 3))

        state.startInlineRename()

        XCTAssertEqual(state.currentInlineRenameState?.originalName, "foo")
        XCTAssertEqual(state.currentInlineRenameState?.draftName, "foo")
        XCTAssertFalse(state.currentInlineRenameState?.isLoadingPreview ?? true)
    }

    func testPromptRenameSymbolDelegatesToStartInlineRename() {
        let state = makeState()
        state.canPreview = true
        state.isEditable = true
        state.content = NSTextStorage(string: "let foo = 1")
        state.setPrimarySelection(MultiCursorSelection(location: 4, length: 3))

        state.promptRenameSymbol()
        XCTAssertEqual(state.currentInlineRenameState?.originalName, "foo")
    }

    // MARK: - previewInlineRename

    func testPreviewInlineRenameWithoutStateIsNoOp() async {
        let state = makeState()
        await state.previewInlineRename()
        XCTAssertNil(state.currentInlineRenameState)
    }

    func testPreviewInlineRenameRejectsBlankDraft() async {
        let state = makeState()
        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: "   ",
            isLoadingPreview: false,
            errorMessage: nil,
            previewSummary: nil,
            previewEdit: nil
        )

        await state.previewInlineRename()
        XCTAssertNotNil(state.currentInlineRenameState?.errorMessage)
        XCTAssertFalse(state.currentInlineRenameState?.isLoadingPreview ?? true)
    }

    func testPreviewInlineRenameRejectsUnchangedDraft() async {
        let state = makeState()
        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: " foo ",
            isLoadingPreview: false,
            errorMessage: nil,
            previewSummary: nil,
            previewEdit: nil
        )

        await state.previewInlineRename()
        XCTAssertNotNil(state.currentInlineRenameState?.errorMessage)
    }

    func testPreviewInlineRenameReportsFailureWhenLSPReturnsNoEdit() async {
        let state = makeState()
        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: "bar",
            isLoadingPreview: false,
            errorMessage: nil,
            previewSummary: nil,
            previewEdit: nil
        )

        // NullLSPClient.requestRename 返回 nil
        await state.previewInlineRename()

        XCTAssertFalse(state.currentInlineRenameState?.isLoadingPreview ?? true)
        XCTAssertNotNil(state.currentInlineRenameState?.errorMessage)
        XCTAssertNil(state.currentInlineRenameState?.previewEdit)
    }

    // MARK: - applyInlineRename

    func testApplyInlineRenameWithoutPreviewEditIsNoOp() {
        let state = makeState()
        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: "bar",
            isLoadingPreview: false,
            errorMessage: nil,
            previewSummary: nil,
            previewEdit: nil
        )

        state.applyInlineRename()
        // 没有可应用的编辑 → 状态保持
        XCTAssertNotNil(state.currentInlineRenameState)
    }

    func testApplyInlineRenameWithEmptyWorkspaceEdit() {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("rename.swift"))
        state.currentInlineRenameState = EditorInlineRenameState(
            originalName: "foo",
            draftName: "bar",
            isLoadingPreview: false,
            errorMessage: nil,
            previewSummary: nil,
            previewEdit: WorkspaceEdit(changes: nil, documentChanges: nil)
        )

        state.applyInlineRename()
        XCTAssertNil(state.currentInlineRenameState)
    }

    // MARK: - openPeekItem

    func testOpenPeekItemNavigatesAndDismisses() {
        let state = makeState()
        let target = fileURL("target.swift")
        try? Data("let a = 1\n".utf8).write(to: target)

        state.currentPeekPresentation = EditorPeekPresentation(
            mode: .definition,
            summary: "summary",
            items: []
        )

        state.openPeekItem(
            EditorPeekItem(
                id: "item",
                title: "target",
                subtitle: "target.swift",
                preview: "let a = 1",
                badgeText: "Definition",
                target: EditorPeekTarget(url: target, line: 1, column: 1, highlightLine: true)
            )
        )

        XCTAssertNil(state.currentPeekPresentation)
    }

    // MARK: - Peek definition / references (NullLSPClient)

    func testShowPeekDefinitionWithoutDefinition() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("peek.swift"))
        state.content = NSTextStorage(string: "let a = 1")

        await state.showPeekDefinitionFromCurrentCursor()
        XCTAssertNil(state.currentPeekPresentation)
    }

    func testShowPeekReferencesWithoutReferences() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("peek.swift"))
        state.content = NSTextStorage(string: "let a = 1")

        await state.showPeekReferencesFromCurrentCursor()
        XCTAssertNil(state.currentPeekPresentation)
    }

    // MARK: - Quick fixes

    func testShowQuickFixesGuards() async {
        let state = makeState()

        // canPreview / isEditable 未就绪
        state.canPreview = false
        await state.showQuickFixesFromCurrentCursor()

        // 没有文件
        state.canPreview = true
        state.isEditable = true
        await state.showQuickFixesFromCurrentCursor()

        // 有文件但 provider 无 code action
        state.testing_setCurrentFileURL(fileURL("quickfix.swift"))
        state.content = NSTextStorage(string: "let a = 1")
        await state.showQuickFixesFromCurrentCursor()
    }

    // MARK: - References / call hierarchy (NullLSPClient)

    func testShowReferencesWithoutFileIsNoOp() async {
        let state = makeState()
        await state.showReferencesFromCurrentCursor()
    }

    func testShowReferencesWithFileButNoResults() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("refs.swift"))
        state.content = NSTextStorage(string: "let a = 1")

        await state.showReferencesFromCurrentCursor()
    }

    func testOpenCallHierarchyWithoutRootItem() async {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("hierarchy.swift"))
        state.content = NSTextStorage(string: "let a = 1")

        await state.openCallHierarchy()
    }

    // MARK: - Jump helpers

    func testJumpHelpersIgnoreNotFoundSelection() async {
        let state = makeState()
        let notFound = NSRange(location: NSNotFound, length: 0)

        await state.goToDefinition(for: notFound)
        await state.goToDeclaration(for: notFound)
        await state.goToTypeDefinition(for: notFound)
        await state.goToImplementation(for: notFound)
    }

    func testJumpHelpersWithoutDelegate() async {
        let state = makeState()
        let selection = NSRange(location: 0, length: 3)

        await state.goToDefinition(for: selection)
        await state.goToDeclaration(for: selection)
        await state.goToTypeDefinition(for: selection)
        await state.goToImplementation(for: selection)
    }

    // MARK: - LSP position

    func testCurrentLSPPositionClampsToZero() {
        let state = makeState()

        state.cursorLine = 1
        state.cursorColumn = 1
        XCTAssertEqual(state.currentLSPPosition().line, 0)
        XCTAssertEqual(state.currentLSPPosition().character, 0)

        state.cursorLine = 0
        state.cursorColumn = -5
        XCTAssertEqual(state.currentLSPPosition().line, 0)
        XCTAssertEqual(state.currentLSPPosition().character, 0)

        state.cursorLine = 12
        state.cursorColumn = 7
        XCTAssertEqual(state.currentLSPPosition().line, 11)
        XCTAssertEqual(state.currentLSPPosition().character, 6)
    }

    // MARK: - Preflight

    func testPreflightWithoutSemanticCapability() {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("preflight.swift"))

        XCTAssertNil(state.projectLanguagePreflightMessage(operation: "重命名符号"))
        XCTAssertNil(state.projectLanguagePreflightError(operation: "重命名符号"))
    }

    // MARK: - applyTextEditsToCurrentDocument

    func testApplyTextEditsToCurrentDocumentWithoutDocument() {
        let state = makeState()
        state.applyTextEditsToCurrentDocument(
            [textEdit(startLine: 0, startCharacter: 0, endLine: 0, endCharacter: 1, newText: "X")],
            reason: "test"
        )
        XCTAssertNil(state.documentController.currentText)
    }

    func testApplyTextEditsToCurrentDocumentWithInvalidEdit() {
        let state = makeState()
        state.documentController.load(text: "abc")

        state.applyTextEditsToCurrentDocument(
            [textEdit(startLine: 9, startCharacter: 0, endLine: 9, endCharacter: 1, newText: "X")],
            reason: "test"
        )
        XCTAssertEqual(state.documentController.currentText, "abc")
    }

    func testApplyTextEditsToCurrentDocumentAppliesEdit() {
        let state = makeState()
        state.documentController.load(text: "abc")

        state.applyTextEditsToCurrentDocument(
            [textEdit(startLine: 0, startCharacter: 0, endLine: 0, endCharacter: 1, newText: "XYZ")],
            reason: "test"
        )
        XCTAssertEqual(state.documentController.currentText, "XYZbc")
    }

    // MARK: - applyTextEditsToFile

    func testApplyTextEditsToFile() throws {
        let state = makeState()
        let url = fileURL("external.swift")
        try Data("abc".utf8).write(to: url)

        let applied = state.applyTextEditsToFile(
            [textEdit(startLine: 0, startCharacter: 0, endLine: 0, endCharacter: 1, newText: "Z")],
            url: url
        )
        XCTAssertTrue(applied)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "Zbc")

        // 无变化 → false
        let unchanged = state.applyTextEditsToFile(
            [textEdit(startLine: 0, startCharacter: 0, endLine: 0, endCharacter: 1, newText: "Z")],
            url: url
        )
        XCTAssertFalse(unchanged)

        // 文件不存在 → false
        let missing = state.applyTextEditsToFile(
            [textEdit(startLine: 0, startCharacter: 0, endLine: 0, endCharacter: 1, newText: "Z")],
            url: fileURL("missing.swift")
        )
        XCTAssertFalse(missing)
    }

    // MARK: - applyCodeActionWorkspaceEdit

    func testApplyCodeActionWorkspaceEditWithoutChanges() {
        let state = makeState()
        state.testing_setCurrentFileURL(fileURL("codeaction.swift"))
        state.applyCodeActionWorkspaceEdit(WorkspaceEdit(changes: nil, documentChanges: nil))
    }

    func testApplyCodeActionWorkspaceEditAppliesCurrentDocumentEdits() {
        let state = makeState()
        let url = fileURL("codeaction.swift")
        state.testing_setCurrentFileURL(url)
        state.documentController.load(text: "abc")

        let edit = WorkspaceEdit(
            changes: [url.absoluteString: [
                textEdit(startLine: 0, startCharacter: 0, endLine: 0, endCharacter: 1, newText: "Z")
            ]],
            documentChanges: nil
        )
        state.applyCodeActionWorkspaceEdit(edit)

        XCTAssertEqual(state.documentController.currentText, "Zbc")
    }

    // MARK: - showStatusToast

    func testShowStatusToastDoesNotCrash() {
        let state = makeState()
        state.showStatusToast("info", level: .info)
        state.showStatusToast("success", level: .success, duration: 0.1)
        state.showStatusToast("warning", level: .warning, duration: 0.1)
        state.showStatusToast("error", level: .error, duration: 0.1)
    }

    // MARK: - resyncProjectContext

    func testResyncProjectContextWithoutCapability() async {
        let state = makeState()
        state.resyncProjectContext()

        // 让 Task 有机会跑完
        for _ in 0..<20 where state.isResyncingProjectContext {
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(state.isResyncingProjectContext)
    }
}
#endif
