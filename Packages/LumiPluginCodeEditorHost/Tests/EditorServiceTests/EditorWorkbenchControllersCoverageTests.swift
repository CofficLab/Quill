#if canImport(XCTest)
import AppKit
import EditorSource
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// 覆盖 Workbench 目录下的纯控制器：视图状态 / 桥接状态 / 交互更新 / 会话快照与恢复 /
/// 导航解析 / 打开条目命令。
@MainActor
final class EditorWorkbenchControllersCoverageTests: XCTestCase {

    // MARK: - Helpers

    private func position(_ line: Int, _ column: Int, end: (Int, Int)? = nil) -> CursorPosition {
        CursorPosition(
            start: .init(line: line, column: column),
            end: end.map { .init(line: $0.0, column: $0.1) }
        )
    }

    private func makeDiagnostic(line: Int, character: Int, endLine: Int, endCharacter: Int) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: endLine, character: endCharacter)
            ),
            severity: .error,
            message: "boom"
        )
    }

    private func makeReference() -> ReferenceResult {
        ReferenceResult(
            url: URL(fileURLWithPath: "/tmp/Workbench/Ref.swift"),
            line: 3,
            column: 4,
            path: "Ref.swift",
            preview: "preview"
        )
    }

    private func makeWorkspaceSymbol(uri: String) -> WorkspaceSymbolItem {
        WorkspaceSymbolItem(
            name: "symbol",
            kind: .function,
            location: SymbolLocation(
                uri: uri,
                range: LSPRange(
                    start: Position(line: 1, character: 2),
                    end: Position(line: 1, character: 8)
                )
            ),
            containerName: nil,
            tags: nil,
            detail: nil,
            data: nil
        )
    }

    private func makeCallHierarchyItem(uri: String) -> EditorCallHierarchyItem {
        EditorCallHierarchyItem(
            name: "run",
            kind: .function,
            uri: uri,
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 3, character: 1)),
            selectionRange: LSPRange(start: Position(line: 2, character: 4), end: Position(line: 2, character: 7)),
            data: nil
        )
    }

    private func makeDocumentSymbolItem() -> EditorDocumentSymbolItem {
        EditorDocumentSymbolItem(
            id: "root",
            name: "root",
            detail: nil,
            kind: .function,
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 5, character: 1)),
            selectionRange: LSPRange(start: Position(line: 0, character: 5), end: Position(line: 0, character: 9)),
            children: []
        )
    }

    // MARK: - EditorViewStateController

    func testViewStatePrimaryWithoutPreservingSelection() {
        let state = EditorViewStateController.state(
            line: 0,
            column: -3,
            existingPositions: [position(9, 9)],
            preserveCursorSelection: false
        )

        XCTAssertEqual(state.primaryCursorLine, 1)
        XCTAssertEqual(state.primaryCursorColumn, 1)
        XCTAssertTrue(state.cursorPositions.isEmpty)
    }

    func testViewStatePrimaryWithEmptyExistingPositions() {
        let state = EditorViewStateController.state(
            line: 4,
            column: 7,
            existingPositions: [],
            preserveCursorSelection: true
        )

        XCTAssertEqual(state.primaryCursorLine, 4)
        XCTAssertEqual(state.primaryCursorColumn, 7)
        XCTAssertEqual(state.cursorPositions, [position(4, 7)])
    }

    func testViewStatePrimaryKeepsExistingEndSelection() {
        let state = EditorViewStateController.state(
            line: 4,
            column: 7,
            existingPositions: [position(1, 1, end: (4, 20)), position(8, 2)],
            preserveCursorSelection: true
        )

        XCTAssertEqual(state.primaryCursorLine, 4)
        XCTAssertEqual(state.cursorPositions.count, 2)
        XCTAssertEqual(state.cursorPositions[0].start.line, 4)
        XCTAssertEqual(state.cursorPositions[0].start.column, 7)
        XCTAssertEqual(state.cursorPositions[0].end?.column, 20)
        XCTAssertEqual(state.cursorPositions[1], position(8, 2))
    }

    func testViewStateFromPositionsUsesFirstPosition() {
        let state = EditorViewStateController.state(
            from: [position(0, 0), position(5, 5)],
            fallbackLine: 9,
            fallbackColumn: 9
        )

        // 首位置被归一化到 1-based
        XCTAssertEqual(state.primaryCursorLine, 1)
        XCTAssertEqual(state.primaryCursorColumn, 1)
        XCTAssertEqual(state.cursorPositions.count, 2)
    }

    func testViewStateFromEmptyPositionsUsesFallback() {
        let state = EditorViewStateController.state(from: [], fallbackLine: 12, fallbackColumn: 3)

        XCTAssertEqual(state.primaryCursorLine, 12)
        XCTAssertEqual(state.primaryCursorColumn, 3)
        XCTAssertTrue(state.cursorPositions.isEmpty)
    }

    func testPositionsFromSelectionsReturnsFallbackForEmptyText() {
        let state = EditorViewStateController.positions(
            from: [MultiCursorSelection(location: 0, length: 2)],
            text: "",
            fallbackLine: 6,
            fallbackColumn: 2,
            positionResolver: { _, _ in Position(line: 0, character: 0) }
        )

        XCTAssertEqual(state.primaryCursorLine, 6)
        XCTAssertEqual(state.primaryCursorColumn, 2)
        XCTAssertTrue(state.cursorPositions.isEmpty)
    }

    func testPositionsFromSelectionsResolvesCaretAndRange() {
        let text = "abc\ndef"
        let state = EditorViewStateController.positions(
            from: [
                MultiCursorSelection(location: 0, length: 0),
                MultiCursorSelection(location: 4, length: 3),
            ],
            text: text,
            fallbackLine: 1,
            fallbackColumn: 1,
            positionResolver: { offset, _ in
                offset == 0 ? Position(line: 0, character: 0) : Position(line: 1, character: 0)
            }
        )

        XCTAssertEqual(state.cursorPositions.count, 2)
        XCTAssertEqual(state.cursorPositions[0].start.line, 1)
        XCTAssertEqual(state.cursorPositions[0].start.column, 1)
        XCTAssertNil(state.cursorPositions[0].end)
        XCTAssertEqual(state.cursorPositions[1].start.line, 2)
        XCTAssertEqual(state.cursorPositions[1].end?.line, 2)
        XCTAssertEqual(state.primaryCursorLine, 1)
    }

    func testPositionsFromSelectionsDropsUnresolvableEntries() {
        let state = EditorViewStateController.positions(
            from: [MultiCursorSelection(location: 0, length: 0), MultiCursorSelection(location: 5, length: 1)],
            text: "abcdef",
            fallbackLine: 3,
            fallbackColumn: 4,
            positionResolver: { offset, _ in
                offset == 0 ? Position(line: 0, character: 0) : nil
            }
        )

        XCTAssertEqual(state.cursorPositions.count, 1)
        XCTAssertEqual(state.primaryCursorLine, 1)
        XCTAssertEqual(state.primaryCursorColumn, 1)
    }

    func testPositionsFromSelectionsFallsBackWhenAllUnresolvable() {
        let state = EditorViewStateController.positions(
            from: [MultiCursorSelection(location: 2, length: 5)],
            text: "abcdef",
            fallbackLine: 3,
            fallbackColumn: 4,
            positionResolver: { _, _ in nil }
        )

        XCTAssertEqual(state.primaryCursorLine, 3)
        XCTAssertEqual(state.primaryCursorColumn, 4)
        XCTAssertEqual(state.cursorPositions.count, 1)
        XCTAssertEqual(state.cursorPositions[0].start.line, 3)
        XCTAssertEqual(state.cursorPositions[0].start.column, 4)
        XCTAssertEqual(state.cursorPositions[0].end?.line, 3)
        XCTAssertEqual(state.cursorPositions[0].end?.column, 9)
    }

    func testPositionsFromSelectionsFallsBackForEmptySelectionList() {
        let state = EditorViewStateController.positions(
            from: [],
            text: "abcdef",
            fallbackLine: 2,
            fallbackColumn: 2,
            positionResolver: { _, _ in Position(line: 0, character: 0) }
        )

        XCTAssertEqual(state.primaryCursorLine, 2)
        XCTAssertEqual(state.primaryCursorColumn, 2)
        XCTAssertTrue(state.cursorPositions.isEmpty)
    }

    func testPositionsFallbackEndPositionIsNilForCaretSelection() {
        let state = EditorViewStateController.positions(
            from: [MultiCursorSelection(location: 2, length: 0)],
            text: "abcdef",
            fallbackLine: 3,
            fallbackColumn: 4,
            positionResolver: { _, _ in nil }
        )

        XCTAssertNil(state.cursorPositions.first?.end)
    }

    // MARK: - EditorBridgeStateController

    func testBridgeStateForObservedAndExplicitPositions() {
        let observed = EditorBridgeStateController.state(
            for: .observedPositions([position(2, 3)], fallbackLine: 5, fallbackColumn: 6)
        )
        XCTAssertEqual(observed.viewState.primaryCursorLine, 2)
        XCTAssertNil(observed.findReplaceState)

        let explicit = EditorBridgeStateController.state(
            for: .explicitPositions([], fallbackLine: 5, fallbackColumn: 6)
        )
        XCTAssertEqual(explicit.viewState.primaryCursorLine, 5)
        XCTAssertEqual(explicit.viewState.primaryCursorColumn, 6)
        XCTAssertTrue(explicit.viewState.cursorPositions.isEmpty)
    }

    func testBridgeStateForPrimaryUpdate() {
        let state = EditorBridgeStateController.state(
            for: .primary(line: 7, column: 8, existingPositions: [], preserveCursorSelection: true)
        )

        XCTAssertEqual(state.viewState.primaryCursorLine, 7)
        XCTAssertEqual(state.viewState.primaryCursorColumn, 8)
        XCTAssertNil(state.findReplaceState)
    }

    func testBridgeStateForViewStateCarriesFindReplaceState() {
        let findState = EditorFindReplaceState(findText: "a", replaceText: "b", isFindPanelVisible: true)
        let state = EditorBridgeStateController.state(
            viewState: EditorViewState(primaryCursorLine: 2, primaryCursorColumn: 2, cursorPositions: []),
            findReplaceState: findState
        )

        XCTAssertEqual(state.findReplaceState, findState)
        XCTAssertEqual(state.viewState.primaryCursorLine, 2)
    }

    func testBridgeStateFromRestoreResultSynthesizesCursorPosition() {
        let result = EditorSessionRestoreResult(
            cursorLine: 4,
            cursorColumn: 5,
            findReplaceState: EditorFindReplaceState(findText: "x"),
            scrollState: EditorScrollState(viewportOrigin: CGPoint(x: 1, y: 2)),
            cursorPositions: []
        )

        let state = EditorBridgeStateController.state(from: result)
        XCTAssertEqual(state.viewState.cursorPositions, [position(4, 5)])
        XCTAssertEqual(state.findReplaceState?.findText, "x")
    }

    func testBridgeStateFromRestoreResultKeepsProvidedPositions() {
        let result = EditorSessionRestoreResult(
            cursorLine: 4,
            cursorColumn: 5,
            findReplaceState: EditorFindReplaceState(),
            scrollState: EditorScrollState(),
            cursorPositions: [position(9, 9)]
        )

        let state = EditorBridgeStateController.state(from: result)
        XCTAssertEqual(state.viewState.cursorPositions, [position(9, 9)])
        XCTAssertEqual(state.viewState.primaryCursorLine, 9)
    }

    func testBridgeStateFromSourceEditorStatePreservesExistingOptions() {
        let existing = EditorFindReplaceState(
            findText: "old",
            replaceText: "old-replace",
            isFindPanelVisible: false,
            options: EditorFindReplaceOptions(),
            resultCount: 7,
            selectedMatchIndex: 2
        )
        let sourceState = SourceEditorState(
            cursorPositions: [position(3, 4)],
            scrollPosition: nil,
            findText: "new",
            replaceText: "new-replace",
            findPanelVisible: true
        )

        let state = EditorBridgeStateController.state(
            from: sourceState,
            cursorLine: 0,
            cursorColumn: 0,
            currentFindReplaceState: existing
        )

        XCTAssertEqual(state.viewState.primaryCursorLine, 3)
        XCTAssertEqual(state.findReplaceState?.findText, "new")
        XCTAssertEqual(state.findReplaceState?.replaceText, "new-replace")
        XCTAssertTrue(state.findReplaceState?.isFindPanelVisible ?? false)
        XCTAssertEqual(state.findReplaceState?.resultCount, 7)
        XCTAssertEqual(state.findReplaceState?.selectedMatchIndex, 2)
    }

    func testBridgeStateFromSourceEditorStateUsesFallbackWhenPositionsMissing() {
        let state = EditorBridgeStateController.state(
            from: SourceEditorState(),
            cursorLine: 0,
            cursorColumn: -4
        )

        XCTAssertEqual(state.viewState.primaryCursorLine, 1)
        XCTAssertEqual(state.viewState.primaryCursorColumn, 1)
        XCTAssertEqual(state.findReplaceState?.findText, "")
        XCTAssertFalse(state.findReplaceState?.isFindPanelVisible ?? true)
    }

    func testBridgeStateFromCursorPositionsAndPrimaryLine() {
        let fromPositions = EditorBridgeStateController.state(
            cursorPositions: [position(6, 6)],
            findReplaceState: EditorFindReplaceState(findText: "q"),
            fallbackLine: 1,
            fallbackColumn: 1
        )
        XCTAssertEqual(fromPositions.viewState.primaryCursorLine, 6)
        XCTAssertEqual(fromPositions.findReplaceState?.findText, "q")

        let fromPrimary = EditorBridgeStateController.state(
            line: 2,
            column: 3,
            existingPositions: [],
            preserveCursorSelection: false
        )
        XCTAssertEqual(fromPrimary.viewState.primaryCursorLine, 2)
        XCTAssertTrue(fromPrimary.viewState.cursorPositions.isEmpty)
        XCTAssertNil(fromPrimary.findReplaceState)
    }

    // MARK: - EditorInteractionUpdateController

    func testInteractionUpdateForSourceEditorBindingWithExplicitViewState() {
        let viewState = EditorViewState(primaryCursorLine: 5, primaryCursorColumn: 5, cursorPositions: [])
        let update = EditorSourceEditorBindingUpdate(
            viewState: viewState,
            findReplaceState: EditorFindReplaceState(findText: "bound")
        )

        let resolved = EditorInteractionUpdateController.resolve(
            .sourceEditorBinding(update),
            currentViewState: EditorViewState()
        )

        XCTAssertEqual(resolved.bridgeState?.viewState, viewState)
        XCTAssertEqual(resolved.bridgeState?.findReplaceState?.findText, "bound")
        XCTAssertNil(resolved.scrollState)
    }

    func testInteractionUpdateForSourceEditorBindingFallsBackToCurrentViewState() {
        let current = EditorViewState(primaryCursorLine: 8, primaryCursorColumn: 2, cursorPositions: [])
        let update = EditorSourceEditorBindingUpdate(
            viewState: nil,
            findReplaceState: EditorFindReplaceState(findText: "bound")
        )

        let resolved = EditorInteractionUpdateController.resolve(
            .sourceEditorBinding(update),
            currentViewState: current
        )

        XCTAssertEqual(resolved.bridgeState?.viewState, current)
    }

    func testInteractionUpdateForFindReplaceAndScroll() {
        let current = EditorViewState(primaryCursorLine: 3, primaryCursorColumn: 3, cursorPositions: [])

        let findResolved = EditorInteractionUpdateController.resolve(
            .findReplace(EditorFindReplaceState(findText: "needle", isFindPanelVisible: true)),
            currentViewState: current
        )
        XCTAssertEqual(findResolved.bridgeState?.viewState, current)
        XCTAssertEqual(findResolved.bridgeState?.findReplaceState?.findText, "needle")
        XCTAssertNil(findResolved.scrollState)

        let scroll = EditorScrollState(viewportOrigin: CGPoint(x: 10, y: 20))
        let scrollResolved = EditorInteractionUpdateController.resolve(
            .scroll(scroll),
            currentViewState: current
        )
        XCTAssertNil(scrollResolved.bridgeState)
        XCTAssertEqual(scrollResolved.scrollState, scroll)
    }

    func testInteractionUpdateForCursorAndExplicitCursor() {
        let current = EditorViewState()

        let cursorResolved = EditorInteractionUpdateController.resolve(
            .cursor(.primary(line: 2, column: 2, existingPositions: [], preserveCursorSelection: true)),
            currentViewState: current
        )
        XCTAssertEqual(cursorResolved.bridgeState?.viewState.primaryCursorLine, 2)
        XCTAssertNil(cursorResolved.scrollState)

        let explicitResolved = EditorInteractionUpdateController.resolve(
            .explicitCursor([position(4, 4)], fallbackLine: 1, fallbackColumn: 1),
            currentViewState: current
        )
        XCTAssertEqual(explicitResolved.bridgeState?.viewState.primaryCursorLine, 4)
        XCTAssertNil(explicitResolved.bridgeState?.findReplaceState)
    }

    func testInteractionUpdateForSessionRestore() {
        let scroll = EditorScrollState(viewportOrigin: CGPoint(x: 3, y: 4))
        let result = EditorSessionRestoreResult(
            cursorLine: 6,
            cursorColumn: 7,
            findReplaceState: EditorFindReplaceState(findText: "restored"),
            scrollState: scroll,
            cursorPositions: []
        )

        let resolved = EditorInteractionUpdateController.resolve(
            .sessionRestore(result),
            currentViewState: EditorViewState()
        )

        XCTAssertEqual(resolved.bridgeState?.viewState.cursorPositions, [position(6, 7)])
        XCTAssertEqual(resolved.bridgeState?.findReplaceState?.findText, "restored")
        XCTAssertEqual(resolved.scrollState, scroll)
    }

    // MARK: - EditorSourceEditorBindingController

    func testSourceEditorBindingSuppressesViewStateForMultiCursor() {
        let update = EditorSourceEditorBindingController.update(
            from: SourceEditorState(cursorPositions: [position(1, 1)]),
            multiCursorSelectionCount: 2,
            currentFindReplaceState: EditorFindReplaceState()
        )

        XCTAssertNil(update.viewState)
        XCTAssertEqual(update.findReplaceState.findText, "")
    }

    func testSourceEditorBindingProducesViewStateForSingleCursor() {
        let update = EditorSourceEditorBindingController.update(
            from: SourceEditorState(
                cursorPositions: [position(2, 3)],
                findText: "abc",
                replaceText: "xyz",
                findPanelVisible: true
            ),
            multiCursorSelectionCount: 1,
            currentFindReplaceState: EditorFindReplaceState(resultCount: 4)
        )

        XCTAssertEqual(update.viewState?.primaryCursorLine, 2)
        XCTAssertEqual(update.viewState?.primaryCursorColumn, 3)
        XCTAssertEqual(update.findReplaceState.findText, "abc")
        XCTAssertEqual(update.findReplaceState.replaceText, "xyz")
        XCTAssertTrue(update.findReplaceState.isFindPanelVisible)
        XCTAssertEqual(update.findReplaceState.resultCount, 4)
    }

    // MARK: - EditorFindReplaceStateController.apply

    func testFindReplaceStateAppliesOntoSourceEditorState() {
        var sourceState = SourceEditorState()
        EditorFindReplaceStateController.apply(
            EditorFindReplaceState(findText: "a", replaceText: "b", isFindPanelVisible: true),
            to: &sourceState
        )

        XCTAssertEqual(sourceState.findText, "a")
        XCTAssertEqual(sourceState.replaceText, "b")
        XCTAssertEqual(sourceState.findPanelVisible, true)
    }

    // MARK: - EditorSessionRestoreController

    func testSessionRestoreUsesFallbackPositionsWhenSessionHasNone() {
        let session = EditorSession(
            viewState: EditorViewState(primaryCursorLine: 0, primaryCursorColumn: 0, cursorPositions: [])
        )

        let result = EditorSessionRestoreController.restoreResult(
            from: session,
            fallbackCursorPositions: [position(5, 6)]
        )

        XCTAssertEqual(result.cursorPositions, [position(5, 6)])
        XCTAssertEqual(result.cursorLine, 5)
        XCTAssertEqual(result.cursorColumn, 6)
    }

    func testSessionRestoreUsesSessionPositionsWhenPresent() {
        let session = EditorSession(
            scrollState: EditorScrollState(viewportOrigin: CGPoint(x: 2, y: 3)),
            viewState: EditorViewState(
                primaryCursorLine: 3,
                primaryCursorColumn: 4,
                cursorPositions: [position(3, 4)]
            )
        )

        let result = EditorSessionRestoreController.restoreResult(from: session, fallbackCursorPositions: [])

        XCTAssertEqual(result.cursorPositions, [position(3, 4)])
        XCTAssertEqual(result.scrollState.viewportOrigin, CGPoint(x: 2, y: 3))
    }

    func testSessionRestoreFallsBackToSessionViewStateWhenNoPositionsAtAll() {
        let session = EditorSession(
            viewState: EditorViewState(primaryCursorLine: 0, primaryCursorColumn: -2, cursorPositions: [])
        )

        let result = EditorSessionRestoreController.restoreResult(from: session, fallbackCursorPositions: [])

        XCTAssertTrue(result.cursorPositions.isEmpty)
        // 归一化到 1-based
        XCTAssertEqual(result.cursorLine, 1)
        XCTAssertEqual(result.cursorColumn, 1)
    }

    // MARK: - EditorSessionSnapshotBuilder

    func testSessionSnapshotFromViewState() {
        let id = UUID()
        let url = URL(fileURLWithPath: "/tmp/Workbench/Snapshot.swift")
        let session = EditorSessionSnapshotBuilder.snapshot(
            preserving: id,
            fileURL: url,
            multiCursorState: MultiCursorState(primary: MultiCursorSelection(location: 3, length: 2)),
            panelState: EditorPanelSessionState(),
            isDirty: true,
            findReplaceState: EditorFindReplaceState(findText: "snap"),
            scrollState: EditorScrollState(viewportOrigin: CGPoint(x: 1, y: 1)),
            viewState: EditorViewState(primaryCursorLine: 2, primaryCursorColumn: 2, cursorPositions: [position(2, 2)]),
            foldingState: EditorFoldingState()
        )

        XCTAssertEqual(session.id, id)
        XCTAssertEqual(session.fileURL, url)
        XCTAssertTrue(session.isDirty)
        XCTAssertEqual(session.findReplaceState.findText, "snap")
        XCTAssertEqual(session.multiCursorState.primary.location, 3)
    }

    func testSessionSnapshotFromBridgeStateUsesDefaultFindReplaceState() {
        let bridgeState = EditorBridgeState(
            viewState: EditorViewState(primaryCursorLine: 4, primaryCursorColumn: 4, cursorPositions: []),
            findReplaceState: nil
        )

        let session = EditorSessionSnapshotBuilder.snapshot(
            preserving: UUID(),
            fileURL: nil,
            multiCursorState: MultiCursorState(),
            panelState: EditorPanelSessionState(),
            isDirty: false,
            bridgeState: bridgeState,
            scrollState: EditorScrollState(),
            foldingState: EditorFoldingState()
        )

        XCTAssertEqual(session.findReplaceState, EditorFindReplaceState())
        XCTAssertEqual(session.viewState.primaryCursorLine, 4)
        XCTAssertNil(session.fileURL)
    }

    func testSessionSnapshotFromBridgeStateKeepsFindReplaceState() {
        let bridgeState = EditorBridgeState(
            viewState: EditorViewState(),
            findReplaceState: EditorFindReplaceState(findText: "kept", isFindPanelVisible: true)
        )

        let session = EditorSessionSnapshotBuilder.snapshot(
            preserving: UUID(),
            fileURL: nil,
            multiCursorState: MultiCursorState(),
            panelState: EditorPanelSessionState(),
            isDirty: false,
            bridgeState: bridgeState,
            scrollState: EditorScrollState(),
            foldingState: EditorFoldingState()
        )

        XCTAssertEqual(session.findReplaceState.findText, "kept")
        XCTAssertTrue(session.findReplaceState.isFindPanelVisible)
    }

    // MARK: - EditorSession

    func testSessionSnapshotConvenienceInitAndApplySnapshot() {
        let original = EditorSession(
            fileURL: URL(fileURLWithPath: "/tmp/Workbench/Original.swift"),
            multiCursorState: MultiCursorState(primary: MultiCursorSelection(location: 1, length: 1)),
            panelState: EditorPanelSessionState(),
            isDirty: true,
            findReplaceState: EditorFindReplaceState(findText: "orig"),
            scrollState: EditorScrollState(viewportOrigin: CGPoint(x: 5, y: 6)),
            viewState: EditorViewState(primaryCursorLine: 7, primaryCursorColumn: 8, cursorPositions: [position(7, 8)]),
            foldingState: EditorFoldingState()
        )

        let copy = EditorSession(snapshot: original)
        XCTAssertEqual(copy.id, original.id)
        XCTAssertEqual(copy.fileURL, original.fileURL)
        XCTAssertTrue(copy.isDirty)

        let fresh = EditorSession(snapshot: original, preservingID: false)
        XCTAssertNotEqual(fresh.id, original.id)

        let target = EditorSession()
        target.applySnapshot(from: original)
        XCTAssertEqual(target.fileURL, original.fileURL)
        XCTAssertEqual(target.findReplaceState.findText, "orig")
        XCTAssertEqual(target.viewState.primaryCursorLine, 7)
        XCTAssertEqual(target.scrollState.viewportOrigin, CGPoint(x: 5, y: 6))
    }

    func testSessionResetClearsEverything() {
        let session = EditorSession(
            fileURL: URL(fileURLWithPath: "/tmp/Workbench/Reset.swift"),
            multiCursorState: MultiCursorState(primary: MultiCursorSelection(location: 2, length: 2)),
            panelState: EditorPanelSessionState(),
            isDirty: true,
            findReplaceState: EditorFindReplaceState(findText: "x"),
            scrollState: EditorScrollState(viewportOrigin: CGPoint(x: 1, y: 1)),
            viewState: EditorViewState(primaryCursorLine: 3, primaryCursorColumn: 3, cursorPositions: [position(3, 3)]),
            foldingState: EditorFoldingState()
        )

        session.reset()

        XCTAssertNil(session.fileURL)
        XCTAssertFalse(session.isDirty)
        XCTAssertEqual(session.findReplaceState, EditorFindReplaceState())
        XCTAssertEqual(session.scrollState, EditorScrollState())
        XCTAssertEqual(session.viewState, .initial)
        XCTAssertTrue(session.foldingState.isEmpty)
    }

    func testSessionPanelStateAccessorsMirrorStoredPanelState() {
        let panel = EditorPanelSessionState()
        let session = EditorSession(panelState: panel)

        XCTAssertNil(session.mouseHoverContent)
        XCTAssertEqual(session.mouseHoverSymbolRect, .zero)
        XCTAssertTrue(session.referenceResults.isEmpty)
        XCTAssertFalse(session.isReferencePanelPresented)
        XCTAssertFalse(session.isWorkspaceSymbolSearchPresented)
        XCTAssertFalse(session.isCallHierarchyPresented)
        XCTAssertTrue(session.problemDiagnostics.isEmpty)
        XCTAssertNil(session.selectedProblemDiagnostic)
        XCTAssertFalse(session.isProblemsPanelPresented)
        XCTAssertFalse(session.panelSnapshot.isProblemsPanelPresented)

        // 通过 panelState setter 覆盖后，访问器同步反映新值
        session.panelState = EditorPanelSessionState()
        XCTAssertTrue(session.referenceResults.isEmpty)
    }

    func testPanelSessionStateInitFromSession() {
        let session = EditorSession(panelState: EditorPanelSessionState())
        let panel = EditorPanelSessionState(session: session)

        XCTAssertEqual(panel.referenceResults.count, session.panelState.referenceResults.count)
        XCTAssertEqual(panel.isProblemsPanelPresented, session.panelState.isProblemsPanelPresented)
    }

    // MARK: - EditorNavigationRequest / Controller

    func testNavigationRequestKernelValueRoundTrip() {
        let url = URL(fileURLWithPath: "/tmp/Workbench/Nav.swift")
        let target = position(3, 4, end: (3, 9))

        XCTAssertNotNil(EditorNavigationRequest.workspaceSymbol(url, target).kernelValue)
        XCTAssertNotNil(EditorNavigationRequest.callHierarchyItem(url, target).kernelValue)
        XCTAssertNotNil(EditorNavigationRequest.definition(url, target, highlightLine: true).kernelValue)
        XCTAssertNotNil(EditorNavigationRequest.reference(makeReference()).kernelValue)

        // kernelValue 保留 target 的 end 位置
        let definitionKernel = EditorNavigationRequest
            .definition(url, target, highlightLine: false)
            .kernelValue
        guard case let .definition(kernelURL, kernelTarget, highlight) = definitionKernel else {
            return XCTFail("Expected a definition kernel request")
        }
        XCTAssertEqual(kernelURL, url)
        XCTAssertEqual(kernelTarget.start.line, 3)
        XCTAssertEqual(kernelTarget.end?.column, 9)
        XCTAssertFalse(highlight)
    }

    func testCursorPositionKernelValueRoundTrip() {
        let original = position(2, 5, end: (2, 8))
        let roundTripped = CursorPosition(kernelValue: original.kernelValue)

        XCTAssertEqual(roundTripped.start.line, 2)
        XCTAssertEqual(roundTripped.start.column, 5)
        XCTAssertEqual(roundTripped.end?.column, 8)
        XCTAssertNil(position(1, 1).kernelValue.end)
    }

    func testNavigationControllerResolvesEveryRequestKind() {
        let url = URL(fileURLWithPath: "/tmp/Workbench/Nav.swift")

        let reference = EditorNavigationController.resolve(
            EditorNavigationRequest.reference(makeReference())
        )
        XCTAssertEqual(reference.url.path, "/tmp/Workbench/Ref.swift")
        XCTAssertEqual(reference.target.start.line, 3)
        XCTAssertEqual(reference.target.start.column, 4)
        XCTAssertFalse(reference.highlightLine)

        let symbol = EditorNavigationController.resolve(
            EditorNavigationRequest.workspaceSymbol(url, position(2, 2))
        )
        XCTAssertEqual(symbol.url, url)
        XCTAssertFalse(symbol.highlightLine)

        let hierarchy = EditorNavigationController.resolve(
            EditorNavigationRequest.callHierarchyItem(url, position(3, 3))
        )
        XCTAssertEqual(hierarchy.url, url)
        XCTAssertEqual(hierarchy.target.start.line, 3)

        let definition = EditorNavigationController.resolve(
            EditorNavigationRequest.definition(url, position(4, 4), highlightLine: true)
        )
        XCTAssertTrue(definition.highlightLine)
        XCTAssertEqual(definition.target.start.line, 4)
    }

    func testNavigationControllerCursorPositionsForDiagnostic() {
        let collapsed = EditorNavigationController.cursorPositions(
            for: makeDiagnostic(line: 1, character: 2, endLine: 1, endCharacter: 2)
        )
        XCTAssertEqual(collapsed.count, 1)
        XCTAssertEqual(collapsed[0].start.line, 2)
        XCTAssertEqual(collapsed[0].start.column, 3)
        XCTAssertNil(collapsed[0].end)

        let ranged = EditorNavigationController.cursorPositions(
            for: makeDiagnostic(line: 1, character: 2, endLine: 1, endCharacter: 6)
        )
        XCTAssertEqual(ranged[0].end?.column, 7)
    }

    func testResolvedDefinitionTargetWithoutHighlight() {
        let target = position(3, 7, end: (3, 9))
        let resolved = EditorNavigationController.resolvedDefinitionTarget(
            from: target,
            highlightLine: false,
            content: "line1\nline2"
        )

        XCTAssertEqual(resolved.start.line, 3)
        XCTAssertEqual(resolved.start.column, 7)
        XCTAssertEqual(resolved.end?.column, 9)
    }

    func testResolvedDefinitionTargetWithoutContent() {
        let resolved = EditorNavigationController.resolvedDefinitionTarget(
            from: position(0, 0),
            highlightLine: true,
            content: nil
        )

        XCTAssertEqual(resolved.start.line, 1)
        XCTAssertEqual(resolved.start.column, 1)
        XCTAssertEqual(resolved.end?.line, 1)
        XCTAssertEqual(resolved.end?.column, 1)
    }

    func testResolvedDefinitionTargetExpandsWholeLine() {
        let resolved = EditorNavigationController.resolvedDefinitionTarget(
            from: position(2, 3),
            highlightLine: true,
            content: "first\nsecond\nthird"
        )

        XCTAssertEqual(resolved.start.line, 2)
        XCTAssertEqual(resolved.start.column, 1)
        XCTAssertEqual(resolved.end?.line, 2)
        // "second".count + 1
        XCTAssertEqual(resolved.end?.column, 7)
    }

    func testResolvedDefinitionTargetClampsOutOfRangeLine() {
        let resolved = EditorNavigationController.resolvedDefinitionTarget(
            from: position(99, 1),
            highlightLine: true,
            content: "only"
        )

        XCTAssertEqual(resolved.start.line, 99)
        XCTAssertEqual(resolved.end?.column, 5)
    }

    // MARK: - EditorOpenItemCommand

    func testOpenItemCommandKernelValues() {
        let diagnostic = makeDiagnostic(line: 0, character: 0, endLine: 0, endCharacter: 1)
        XCTAssertNotNil(EditorOpenItemCommand.problem(diagnostic).kernelValue)

        let reference = makeReference()
        XCTAssertNotNil(EditorOpenItemCommand.reference(reference).kernelValue)

        guard case let .workspaceSymbol(target)? = EditorOpenItemCommand
            .workspaceSymbol(makeWorkspaceSymbol(uri: "file:///tmp/a.swift")).kernelValue else {
            return XCTFail("Expected workspace symbol kernel command")
        }
        XCTAssertEqual(target.uri, "file:///tmp/a.swift")
        XCTAssertEqual(target.line, 1)
        XCTAssertEqual(target.character, 2)

        let symbolItem = makeDocumentSymbolItem()
        XCTAssertNotNil(EditorOpenItemCommand.documentSymbol(symbolItem).kernelValue)
    }

    func testOpenItemCommandReturnsNilForUnparseableCallHierarchyURI() {
        let command = EditorOpenItemCommand.callHierarchyItem(makeCallHierarchyItem(uri: "not a url"))
        XCTAssertNil(command.kernelValue)
    }

    func testOpenItemCommandControllerResolvesProblem() {
        let diagnostic = makeDiagnostic(line: 4, character: 2, endLine: 4, endCharacter: 6)
        guard let resolved = EditorOpenItemCommandController.resolve(EditorOpenItemCommand.problem(diagnostic)) else {
            return XCTFail("Expected a resolved problem command")
        }

        XCTAssertNil(resolved.navigationRequest)
        XCTAssertEqual(resolved.selectedProblemDiagnostic, diagnostic)
        XCTAssertNil(resolved.selectedReferenceResult)
        XCTAssertEqual(resolved.presentBottomPanel, .problems)
        XCTAssertFalse(resolved.closeWorkspaceSymbolSearch)
        XCTAssertEqual(resolved.cursorPositions.count, 1)
    }

    func testOpenItemCommandControllerResolvesReference() {
        let reference = makeReference()
        guard let resolved = EditorOpenItemCommandController.resolve(EditorOpenItemCommand.reference(reference)) else {
            return XCTFail("Expected a resolved reference command")
        }

        guard case let .reference(navigationReference)? = resolved.navigationRequest else {
            return XCTFail("Expected a reference navigation request")
        }
        XCTAssertEqual(navigationReference, reference)
        XCTAssertEqual(resolved.selectedReferenceResult, reference)
        XCTAssertEqual(resolved.presentBottomPanel, .references)
        XCTAssertTrue(resolved.cursorPositions.isEmpty)
    }

    func testOpenItemCommandControllerResolvesWorkspaceSymbol() {
        let command = EditorOpenItemCommand.workspaceSymbol(
            makeWorkspaceSymbol(uri: "file:///tmp/project/Sym.swift")
        )
        guard let resolved = EditorOpenItemCommandController.resolve(command) else {
            return XCTFail("Expected a resolved workspace symbol command")
        }

        guard case let .workspaceSymbol(url, target)? = resolved.navigationRequest else {
            return XCTFail("Expected a workspace symbol navigation request")
        }
        XCTAssertEqual(url.path, "/tmp/project/Sym.swift")
        XCTAssertEqual(target.start.line, 2)
        XCTAssertEqual(target.start.column, 3)
        XCTAssertTrue(resolved.closeWorkspaceSymbolSearch)
        XCTAssertNil(resolved.presentBottomPanel)
    }

    func testOpenItemCommandControllerReturnsNilForInvalidWorkspaceSymbolURI() {
        let command = EditorOpenItemCommand.workspaceSymbol(makeWorkspaceSymbol(uri: ":::"))
        XCTAssertNil(EditorOpenItemCommandController.resolve(command))
    }

    func testOpenItemCommandControllerResolvesCallHierarchyItem() {
        let command = EditorOpenItemCommand.callHierarchyItem(
            makeCallHierarchyItem(uri: "file:///tmp/project/Call.swift")
        )
        guard let resolved = EditorOpenItemCommandController.resolve(command) else {
            return XCTFail("Expected a resolved call hierarchy command")
        }

        guard case let .callHierarchyItem(url, target)? = resolved.navigationRequest else {
            return XCTFail("Expected a call hierarchy navigation request")
        }
        XCTAssertEqual(url.path, "/tmp/project/Call.swift")
        XCTAssertEqual(target.start.line, 3)
        XCTAssertEqual(target.start.column, 5)
        XCTAssertFalse(resolved.closeWorkspaceSymbolSearch)
    }

    func testOpenItemCommandControllerResolvesDocumentSymbol() {
        guard let resolved = EditorOpenItemCommandController.resolve(EditorOpenItemCommand.documentSymbol(makeDocumentSymbolItem())) else {
            return XCTFail("Expected a resolved document symbol command")
        }

        XCTAssertNil(resolved.navigationRequest)
        XCTAssertEqual(resolved.cursorPositions.count, 1)
        XCTAssertEqual(resolved.cursorPositions[0].start.line, 1)
        XCTAssertEqual(resolved.cursorPositions[0].start.column, 6)
        XCTAssertNil(resolved.presentBottomPanel)
    }

    // MARK: - EditorBreadcrumbContextBridge

    func testBreadcrumbContextBridgeUpdate() {
        let bridge = EditorBreadcrumbContextBridge.shared
        let previousURL = bridge.currentFileURL
        let previousTrail = bridge.activeSymbolTrail
        let previousOpenSymbol = bridge.openSymbol
        defer { bridge.update(currentFileURL: previousURL, activeSymbolTrail: previousTrail, openSymbol: previousOpenSymbol) }

        let url = URL(fileURLWithPath: "/tmp/Workbench/Breadcrumb.swift")
        let symbol = makeDocumentSymbolItem()
        var openedID: String?
        bridge.update(currentFileURL: url, activeSymbolTrail: [symbol]) { item in
            openedID = item.id
        }

        XCTAssertEqual(bridge.currentFileURL, url)
        XCTAssertEqual(bridge.activeSymbolTrail.map(\.id), ["root"])
        bridge.openSymbol?(symbol)
        XCTAssertEqual(openedID, "root")

        bridge.update(currentFileURL: nil, activeSymbolTrail: [])
        XCTAssertNil(bridge.currentFileURL)
        XCTAssertTrue(bridge.activeSymbolTrail.isEmpty)
        XCTAssertNil(bridge.openSymbol)
    }
}
#endif
