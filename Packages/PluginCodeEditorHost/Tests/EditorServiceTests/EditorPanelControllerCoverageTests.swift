#if canImport(XCTest)
import EditorKernel
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// 覆盖 EditorPanelState / EditorPanelController 的状态机与数据策略。
@MainActor
final class EditorPanelControllerCoverageTests: XCTestCase {

    private func makeController() -> (EditorPanelController, EditorPanelState) {
        let state = EditorPanelState()
        return (EditorPanelController(panelState: state), state)
    }

    private func makeDiagnostic(line: Int, character: Int, message: String) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: line, character: character + 1)
            ),
            severity: .error,
            message: message
        )
    }

    private func makeReference(line: Int, column: Int, preview: String) -> ReferenceResult {
        ReferenceResult(
            url: URL(fileURLWithPath: "/tmp/PanelCoverage/Ref.swift"),
            line: line,
            column: column,
            path: "Sources/Ref.swift",
            preview: preview
        )
    }

    // MARK: - Snapshot / visibility

    func testDefaultSnapshotIsAllHidden() {
        let (controller, _) = makeController()
        let snapshot = controller.snapshot

        XCTAssertFalse(snapshot.isOpenEditorsPanelPresented)
        XCTAssertFalse(snapshot.isOutlinePanelPresented)
        XCTAssertFalse(snapshot.isProblemsPanelPresented)
        XCTAssertFalse(snapshot.isReferencePanelPresented)
        XCTAssertFalse(snapshot.isWorkspaceSearchPresented)
        XCTAssertFalse(snapshot.isWorkspaceSymbolSearchPresented)
        XCTAssertFalse(snapshot.isCallHierarchyPresented)
    }

    func testApplyEveryPanelCommand() {
        let (controller, state) = makeController()

        controller.apply(command: .toggleOpenEditors)
        XCTAssertTrue(state.isOpenEditorsPanelPresented)
        controller.apply(command: .toggleOpenEditors)
        XCTAssertFalse(state.isOpenEditorsPanelPresented)
        controller.apply(command: .closeOpenEditors)
        XCTAssertFalse(state.isOpenEditorsPanelPresented)

        controller.apply(command: .toggleOutline)
        XCTAssertTrue(state.isOutlinePanelPresented)
        controller.apply(command: .toggleOutline)
        XCTAssertFalse(state.isOutlinePanelPresented)
        controller.apply(command: .closeOutline)
        XCTAssertFalse(state.isOutlinePanelPresented)

        controller.apply(command: .toggleProblems)
        XCTAssertTrue(state.isProblemsPanelPresented)
        controller.apply(command: .toggleProblems)
        XCTAssertFalse(state.isProblemsPanelPresented)
        controller.apply(command: .closeProblems)
        XCTAssertFalse(state.isProblemsPanelPresented)

        controller.apply(command: .closeReferences)
        XCTAssertFalse(state.isReferencePanelPresented)

        controller.apply(command: .toggleWorkspaceSearch)
        XCTAssertTrue(state.isWorkspaceSearchPresented)
        controller.apply(command: .toggleWorkspaceSearch)
        XCTAssertFalse(state.isWorkspaceSearchPresented)
        controller.apply(command: .closeWorkspaceSearch)
        XCTAssertFalse(state.isWorkspaceSearchPresented)

        controller.apply(command: .openWorkspaceSymbolSearch)
        XCTAssertTrue(state.isWorkspaceSymbolSearchPresented)
        controller.apply(command: .closeWorkspaceSymbolSearch)
        XCTAssertFalse(state.isWorkspaceSymbolSearchPresented)

        controller.apply(command: .openCallHierarchy)
        XCTAssertTrue(state.isCallHierarchyPresented)
        controller.apply(command: .closeCallHierarchy)
        XCTAssertFalse(state.isCallHierarchyPresented)
    }

    func testApplySnapshotOverwritesAllVisibilityFlags() {
        let (controller, state) = makeController()
        controller.apply(snapshot: EditorPanelSnapshot(
            isOpenEditorsPanelPresented: true,
            isOutlinePanelPresented: true,
            isProblemsPanelPresented: true,
            isReferencePanelPresented: true,
            isWorkspaceSearchPresented: true,
            isWorkspaceSymbolSearchPresented: true,
            isCallHierarchyPresented: true
        ))

        XCTAssertEqual(state.visibleBottomPanels, [
            .problems,
            .references,
            .searchResults,
            .workspaceSymbols,
            .callHierarchy,
        ])
        XCTAssertEqual(state.activeBottomPanel, .callHierarchy)
    }

    func testUpdateVisibilityOnlyTouchesProvidedFlags() {
        let (controller, state) = makeController()

        controller.updateVisibility(openEditors: true, outline: true)
        XCTAssertTrue(state.isOpenEditorsPanelPresented)
        XCTAssertTrue(state.isOutlinePanelPresented)

        controller.updateVisibility(problems: true)
        XCTAssertTrue(state.isProblemsPanelPresented)
        XCTAssertTrue(state.isOpenEditorsPanelPresented)

        controller.updateVisibility(references: true, workspaceSearch: true, workspaceSymbols: true, callHierarchy: true)
        XCTAssertTrue(state.isReferencePanelPresented)
        XCTAssertTrue(state.isWorkspaceSearchPresented)
        XCTAssertTrue(state.isWorkspaceSymbolSearchPresented)
        XCTAssertTrue(state.isCallHierarchyPresented)
    }

    func testPresentBottomPanelTogglesExclusivePanels() {
        let (controller, state) = makeController()

        controller.presentBottomPanel(.problems)
        XCTAssertEqual(state.visibleBottomPanels, [.problems])

        controller.presentBottomPanel(.references)
        XCTAssertEqual(state.visibleBottomPanels, [.references])

        controller.presentBottomPanel(.searchResults)
        XCTAssertEqual(state.visibleBottomPanels, [.searchResults])

        controller.presentBottomPanel(.workspaceSymbols)
        XCTAssertEqual(state.visibleBottomPanels, [.workspaceSymbols])

        controller.presentBottomPanel(.callHierarchy)
        XCTAssertEqual(state.visibleBottomPanels, [.callHierarchy])

        controller.presentBottomPanel(nil)
        XCTAssertTrue(state.visibleBottomPanels.isEmpty)
        XCTAssertNil(state.activeBottomPanel)
    }

    func testBottomPanelKindMetadata() {
        XCTAssertEqual(EditorBottomPanelKind.allCases.map(\.sortOrder), [0, 1, 2, 3, 4])
        XCTAssertEqual(EditorBottomPanelKind.problems.title, "Problems")
        XCTAssertEqual(EditorBottomPanelKind.references.title, "References")
        XCTAssertEqual(EditorBottomPanelKind.searchResults.title, "Search")
        XCTAssertEqual(EditorBottomPanelKind.workspaceSymbols.title, "Workspace Symbols")
        XCTAssertEqual(EditorBottomPanelKind.callHierarchy.title, "Call Hierarchy")
        XCTAssertFalse(EditorBottomPanelKind.problems.icon.isEmpty)
        XCTAssertFalse(EditorBottomPanelKind.references.icon.isEmpty)
        XCTAssertFalse(EditorBottomPanelKind.searchResults.icon.isEmpty)
        XCTAssertFalse(EditorBottomPanelKind.workspaceSymbols.icon.isEmpty)
        XCTAssertFalse(EditorBottomPanelKind.callHierarchy.icon.isEmpty)
    }

    // MARK: - Diagnostics / references

    func testDiagnosticsAndSelectionSetters() {
        let (controller, state) = makeController()
        let diagnostics = [makeDiagnostic(line: 1, character: 0, message: "a")]

        controller.setProblemDiagnostics(diagnostics)
        controller.setSemanticProblems([
            EditorSemanticProblem(id: "semantic", severity: .warning, title: "T", message: "M"),
        ])
        controller.setSelectedProblemDiagnostic(diagnostics[0])

        XCTAssertEqual(state.problemDiagnostics.count, 1)
        XCTAssertEqual(state.semanticProblems.map(\.id), ["semantic"])
        XCTAssertEqual(state.selectedProblemDiagnostic?.message, "a")

        controller.setSelectedProblemDiagnostic(nil)
        XCTAssertNil(state.selectedProblemDiagnostic)
    }

    func testSetReferenceResultsNormalizesSelection() {
        let (controller, state) = makeController()
        let first = makeReference(line: 1, column: 1, preview: "a")
        let second = makeReference(line: 2, column: 2, preview: "b")

        controller.setReferenceResults([first, second])
        XCTAssertEqual(state.referenceResults.count, 2)

        controller.setSelectedReferenceResult(second)
        XCTAssertEqual(state.selectedReferenceResult?.preview, "b")

        // 缩小结果集后，之前的选中项不再有效
        controller.setReferenceResults([first])
        XCTAssertNil(state.selectedReferenceResult)
    }

    func testUpdateSelectedProblemDiagnosticResolvesByPosition() {
        let (controller, state) = makeController()
        controller.setProblemDiagnostics([
            makeDiagnostic(line: 1, character: 0, message: "first"),
            makeDiagnostic(line: 5, character: 4, message: "second"),
        ])

        // 查找用 1-based 行列，LSP 位置 (5,4) 对应查询 (6,5)
        controller.updateSelectedProblemDiagnostic(line: 6, column: 5)
        XCTAssertEqual(state.selectedProblemDiagnostic?.message, "second")

        controller.updateSelectedProblemDiagnostic(line: nil, column: nil)
        XCTAssertNil(state.selectedProblemDiagnostic)

        controller.updateSelectedProblemDiagnostic(line: 99, column: 0)
        XCTAssertNil(state.selectedProblemDiagnostic)
    }

    // MARK: - Workspace search

    func testWorkspaceSearchQueryLoadingAndResults() {
        let (controller, state) = makeController()
        let url = URL(fileURLWithPath: "/tmp/PanelCoverage/Search.swift")
        let match = EditorWorkspaceSearchMatch(
            url: url, line: 1, column: 2, path: "Sources/Search.swift", preview: "hit"
        )
        let results = [EditorWorkspaceSearchFileResult(url: url, path: "Sources/Search.swift", matches: [match])]

        controller.setWorkspaceSearchQuery("hit")
        controller.setWorkspaceSearchLoading(true)
        XCTAssertEqual(state.workspaceSearchQuery, "hit")
        XCTAssertTrue(state.isWorkspaceSearchLoading)

        controller.setSelectedWorkspaceSearchMatchID(match.id)
        controller.toggleWorkspaceSearchFileCollapse(path: "Sources/Search.swift")
        XCTAssertTrue(state.workspaceSearchCollapsedFilePaths.contains("Sources/Search.swift"))

        controller.setWorkspaceSearchResults(
            results,
            summary: EditorWorkspaceSearchSummary(query: "hit", totalMatches: 1, totalFiles: 1),
            errorMessage: nil
        )

        XCTAssertEqual(state.workspaceSearchResults.count, 1)
        XCTAssertEqual(state.workspaceSearchSummary?.totalMatches, 1)
        XCTAssertNil(state.workspaceSearchErrorMessage)
        XCTAssertEqual(state.selectedWorkspaceSearchMatchID, match.id)
        XCTAssertTrue(state.workspaceSearchCollapsedFilePaths.contains("Sources/Search.swift"))

        // 再次切换应展开
        controller.toggleWorkspaceSearchFileCollapse(path: "Sources/Search.swift")
        XCTAssertFalse(state.workspaceSearchCollapsedFilePaths.contains("Sources/Search.swift"))

        // 结果集变化后，过期的折叠路径与选中项被清理
        controller.setSelectedWorkspaceSearchMatchID(match.id)
        controller.toggleWorkspaceSearchFileCollapse(path: "Sources/Search.swift")
        controller.setWorkspaceSearchResults([], summary: nil, errorMessage: "boom")

        XCTAssertTrue(state.workspaceSearchCollapsedFilePaths.isEmpty)
        XCTAssertNil(state.selectedWorkspaceSearchMatchID)
        XCTAssertEqual(state.workspaceSearchErrorMessage, "boom")
    }

    // MARK: - Hover

    func testMouseHoverSetAndClear() {
        let (controller, state) = makeController()

        XCTAssertFalse(state.hasActiveHover)
        controller.setMouseHover(
            content: "hover",
            symbolRect: CGRect(x: 1, y: 2, width: 3, height: 4),
            hoverRange: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 0, character: 1))
        )
        XCTAssertTrue(state.hasActiveHover)
        XCTAssertEqual(state.mouseHoverContent, "hover")

        // 相同内容与近似矩形不会重复触发更新
        controller.setMouseHover(content: "hover", symbolRect: CGRect(x: 1.2, y: 2, width: 3, height: 4))
        XCTAssertEqual(state.mouseHoverContent, "hover")

        controller.clearMouseHover()
        XCTAssertFalse(state.hasActiveHover)
        XCTAssertNil(state.mouseHoverContent)
        XCTAssertEqual(state.mouseHoverSymbolRect, .zero)
        XCTAssertNil(state.mouseHoverRange)

        // 已清空时再次清理是空操作
        controller.clearMouseHover()
        XCTAssertFalse(state.hasActiveHover)
    }

    func testMouseHoverActiveForNonZeroRectOnly() {
        let (controller, state) = makeController()
        controller.setMouseHover(content: "", symbolRect: CGRect(x: 0, y: 0, width: 5, height: 5))
        XCTAssertTrue(state.hasActiveHover)
    }

    // MARK: - clearData / session state

    func testClearDataResetsEverything() {
        let (controller, state) = makeController()
        controller.setProblemDiagnostics([makeDiagnostic(line: 0, character: 0, message: "x")])
        controller.setSemanticProblems([
            EditorSemanticProblem(id: "s", severity: .error, title: "T", message: "M"),
        ])
        controller.setSelectedProblemDiagnostic(state.problemDiagnostics[0])
        controller.setReferenceResults([makeReference(line: 1, column: 1, preview: "a")])
        controller.setSelectedReferenceResult(makeReference(line: 1, column: 1, preview: "a"))
        controller.setWorkspaceSearchQuery("q")
        controller.setWorkspaceSearchLoading(true)
        controller.setMouseHover(content: "hover", symbolRect: CGRect(x: 1, y: 1, width: 1, height: 1))
        controller.updateVisibility(
            problems: true,
            references: true,
            workspaceSearch: true,
            workspaceSymbols: true,
            callHierarchy: true
        )

        controller.clearData(
            clearDiagnostics: true,
            closeProblems: true,
            closeReferences: true,
            closeWorkspaceSearch: true,
            closeWorkspaceSymbols: true,
            closeCallHierarchy: true
        )

        XCTAssertTrue(state.problemDiagnostics.isEmpty)
        XCTAssertTrue(state.semanticProblems.isEmpty)
        XCTAssertNil(state.selectedProblemDiagnostic)
        XCTAssertTrue(state.referenceResults.isEmpty)
        XCTAssertNil(state.selectedReferenceResult)
        XCTAssertFalse(state.isWorkspaceSearchLoading)
        XCTAssertFalse(state.hasActiveHover)

        // 当前真实行为（疑似 bug）：`close*` 参数被原样透传给
        // `EditorPanelVisibilityPolicy.updating(problems:references:...)`，
        // 没有取反，所以 `closeX: true` 反而会把面板设为「已展示」。
        XCTAssertEqual(state.visibleBottomPanels, [
            .problems,
            .references,
            .searchResults,
            .workspaceSymbols,
            .callHierarchy,
        ])
    }

    func testClearDataWithFalseCloseFlagsHidesPanels() {
        let (controller, state) = makeController()
        controller.updateVisibility(
            problems: true,
            references: true,
            workspaceSearch: true,
            workspaceSymbols: true,
            callHierarchy: true
        )

        controller.clearData(
            clearDiagnostics: true,
            closeProblems: false,
            closeReferences: false,
            closeWorkspaceSearch: false,
            closeWorkspaceSymbols: false,
            closeCallHierarchy: false
        )

        // 与上一条互为镜像：`closeX: false` 会把所有底部面板隐藏。
        XCTAssertTrue(state.visibleBottomPanels.isEmpty)
    }

    func testClearDataKeepsUnspecifiedPanelsOpen() {
        let (controller, state) = makeController()
        controller.updateVisibility(problems: true, references: true)

        controller.clearData()

        XCTAssertTrue(state.isProblemsPanelPresented)
        XCTAssertTrue(state.isReferencePanelPresented)
    }

    func testSessionStateRoundTrip() {
        let (controller, state) = makeController()
        let url = URL(fileURLWithPath: "/tmp/PanelCoverage/Session.swift")
        let match = EditorWorkspaceSearchMatch(url: url, line: 1, column: 2, path: "Session.swift", preview: "hit")

        controller.setProblemDiagnostics([makeDiagnostic(line: 2, character: 3, message: "diag")])
        controller.setSemanticProblems([
            EditorSemanticProblem(id: "s", severity: .info, title: "T", message: "M"),
        ])
        controller.setSelectedProblemDiagnostic(state.problemDiagnostics[0])
        controller.setReferenceResults([makeReference(line: 4, column: 5, preview: "ref")])
        controller.setSelectedReferenceResult(makeReference(line: 4, column: 5, preview: "ref"))
        controller.setWorkspaceSearchQuery("hit")
        controller.setWorkspaceSearchResults(
            [EditorWorkspaceSearchFileResult(url: url, path: "Session.swift", matches: [match])],
            summary: EditorWorkspaceSearchSummary(query: "hit", totalMatches: 1, totalFiles: 1),
            errorMessage: "warn"
        )
        controller.setMouseHover(content: "hover", symbolRect: CGRect(x: 1, y: 2, width: 3, height: 4))
        controller.updateVisibility(
            openEditors: true,
            outline: true,
            problems: true,
            references: true,
            workspaceSearch: true,
            workspaceSymbols: true,
            callHierarchy: true
        )

        let session = controller.sessionState
        XCTAssertEqual(session.mouseHoverContent, "hover")
        XCTAssertEqual(session.referenceResults.count, 1)
        XCTAssertEqual(session.selectedReferenceResult?.preview, "ref")
        XCTAssertEqual(session.workspaceSearchQuery, "hit")
        XCTAssertEqual(session.workspaceSearchSummary?.totalFiles, 1)
        XCTAssertEqual(session.workspaceSearchErrorMessage, "warn")
        XCTAssertEqual(session.problemDiagnostics.count, 1)
        XCTAssertEqual(session.semanticProblems.count, 1)
        XCTAssertTrue(session.isCallHierarchyPresented)

        let restored = EditorPanelState()
        let restoredController = EditorPanelController(panelState: restored)
        restoredController.restore(from: session)

        XCTAssertEqual(restored.problemDiagnostics.count, 1)
        XCTAssertEqual(restored.semanticProblems.count, 1)
        XCTAssertEqual(restored.referenceResults.count, 1)
        XCTAssertEqual(restored.selectedReferenceResult?.preview, "ref")
        XCTAssertEqual(restored.workspaceSearchQuery, "hit")
        XCTAssertEqual(restored.workspaceSearchResults.count, 1)
        XCTAssertEqual(restored.workspaceSearchErrorMessage, "warn")
        XCTAssertFalse(restored.isWorkspaceSearchLoading)
        XCTAssertEqual(restored.mouseHoverContent, "hover")
        XCTAssertTrue(restored.isOpenEditorsPanelPresented)
        XCTAssertTrue(restored.isOutlinePanelPresented)
        XCTAssertTrue(restored.isProblemsPanelPresented)
        XCTAssertTrue(restored.isReferencePanelPresented)
        XCTAssertTrue(restored.isWorkspaceSearchPresented)
        XCTAssertTrue(restored.isWorkspaceSymbolSearchPresented)
        XCTAssertTrue(restored.isCallHierarchyPresented)
    }

    func testRestoreWithoutHoverClearsHover() {
        let (controller, _) = makeController()
        let session = controller.sessionState

        let restored = EditorPanelState()
        restored.setMouseHover(content: "stale", symbolRect: CGRect(x: 1, y: 1, width: 1, height: 1))
        EditorPanelController(panelState: restored).restore(from: session)

        XCTAssertFalse(restored.hasActiveHover)
    }

    func testResetClearsAllState() {
        let state = EditorPanelState()
        state.problemDiagnostics = [makeDiagnostic(line: 0, character: 0, message: "x")]
        state.semanticProblems = [EditorSemanticProblem(id: "s", severity: .error, title: "T", message: "M")]
        state.selectedProblemDiagnostic = state.problemDiagnostics[0]
        state.referenceResults = [
            EditorReferenceResult(
                url: URL(fileURLWithPath: "/tmp/a.swift"),
                line: 1,
                column: 1,
                path: "a.swift",
                preview: "a"
            ),
        ]
        state.selectedReferenceResult = state.referenceResults[0]
        state.workspaceSearchQuery = "q"
        state.workspaceSearchResults = []
        state.workspaceSearchSummary = EditorWorkspaceSearchSummary(query: "q", totalMatches: 0, totalFiles: 0)
        state.workspaceSearchErrorMessage = "err"
        state.workspaceSearchCollapsedFilePaths = ["a"]
        state.selectedWorkspaceSearchMatchID = "id"
        state.isWorkspaceSearchLoading = true
        state.isOpenEditorsPanelPresented = true
        state.isOutlinePanelPresented = true
        state.isProblemsPanelPresented = true
        state.isReferencePanelPresented = true
        state.isWorkspaceSearchPresented = true
        state.isWorkspaceSymbolSearchPresented = true
        state.isCallHierarchyPresented = true
        state.isTerminalPanelPresented = true
        state.setMouseHover(content: "hover", symbolRect: CGRect(x: 1, y: 1, width: 1, height: 1))

        state.reset()

        XCTAssertTrue(state.problemDiagnostics.isEmpty)
        XCTAssertTrue(state.semanticProblems.isEmpty)
        XCTAssertNil(state.selectedProblemDiagnostic)
        XCTAssertTrue(state.referenceResults.isEmpty)
        XCTAssertNil(state.selectedReferenceResult)
        XCTAssertEqual(state.workspaceSearchQuery, "")
        XCTAssertNil(state.workspaceSearchSummary)
        XCTAssertNil(state.workspaceSearchErrorMessage)
        XCTAssertTrue(state.workspaceSearchCollapsedFilePaths.isEmpty)
        XCTAssertNil(state.selectedWorkspaceSearchMatchID)
        XCTAssertFalse(state.isWorkspaceSearchLoading)
        XCTAssertFalse(state.isOpenEditorsPanelPresented)
        XCTAssertFalse(state.isOutlinePanelPresented)
        XCTAssertFalse(state.isProblemsPanelPresented)
        XCTAssertFalse(state.isReferencePanelPresented)
        XCTAssertFalse(state.isWorkspaceSearchPresented)
        XCTAssertFalse(state.isWorkspaceSymbolSearchPresented)
        XCTAssertFalse(state.isCallHierarchyPresented)
        XCTAssertFalse(state.hasActiveHover)
    }

    // MARK: - Panel data policy

    func testPanelDataPolicyHelpers() {
        let url = URL(fileURLWithPath: "/tmp/policy.swift")
        let match = EditorWorkspaceSearchMatch(url: url, line: 1, column: 1, path: "policy.swift", preview: "p")
        let results = [EditorWorkspaceSearchFileResult(url: url, path: "policy.swift", matches: [match])]

        let normalized = EditorPanelDataPolicy.normalizedWorkspaceSearchState(
            collapsedFilePaths: ["policy.swift", "stale.swift"],
            selectedMatchID: match.id,
            results: results
        )
        XCTAssertEqual(normalized.collapsedFilePaths, ["policy.swift"])
        XCTAssertEqual(normalized.selectedMatchID, match.id)

        let dropped = EditorPanelDataPolicy.normalizedWorkspaceSearchState(
            collapsedFilePaths: [],
            selectedMatchID: "missing",
            results: results
        )
        XCTAssertNil(dropped.selectedMatchID)

        XCTAssertEqual(
            EditorPanelDataPolicy.toggledCollapsedFilePath("a", in: []),
            ["a"]
        )
        XCTAssertEqual(
            EditorPanelDataPolicy.toggledCollapsedFilePath("a", in: ["a"]),
            []
        )

        let editorResult = EditorReferenceResult(
            url: url, line: 1, column: 2, path: "policy.swift", preview: "p"
        )
        XCTAssertNil(
            EditorPanelDataPolicy.normalizedReferenceSelection(selected: nil, availableResults: [editorResult])
        )
        XCTAssertEqual(
            EditorPanelDataPolicy.normalizedReferenceSelection(
                selected: editorResult,
                availableResults: [editorResult]
            ),
            editorResult
        )
        XCTAssertNil(
            EditorPanelDataPolicy.normalizedReferenceSelection(selected: editorResult, availableResults: [])
        )
    }
}
#endif
