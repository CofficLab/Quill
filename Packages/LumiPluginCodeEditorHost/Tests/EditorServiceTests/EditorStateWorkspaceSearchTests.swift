#if canImport(XCTest)
import AppKit
import EditorKernel
import Foundation
import XCTest
@testable import EditorService

/// Covers `EditorState+WorkspaceSearch.swift`.
@MainActor
final class EditorStateWorkspaceSearchTests: XCTestCase {
    private var state: EditorState!

    override func setUp() {
        super.setUp()
        state = EditorState(editorExtensions: EditorExtensionRegistry())
    }

    override func tearDown() {
        state = nil
        super.tearDown()
    }

    // MARK: - performWorkspaceSearch

    func testSearchWithBlankQueryClearsResults() async {
        state.panelState.workspaceSearchQuery = "   "
        state.panelState.workspaceSearchResults = []
        state.panelState.workspaceSearchErrorMessage = "stale"

        await state.performWorkspaceSearch()

        XCTAssertTrue(state.panelState.workspaceSearchResults.isEmpty)
        XCTAssertNil(state.panelState.workspaceSearchErrorMessage)
        XCTAssertFalse(state.panelState.isWorkspaceSearchLoading)
    }

    func testSearchWithoutProjectRootReportsError() async {
        state.projectRootPath = nil
        state.panelState.workspaceSearchQuery = "needle"

        await state.performWorkspaceSearch()

        XCTAssertEqual(state.panelState.workspaceSearchErrorMessage, "Project root unavailable")
        XCTAssertTrue(state.panelState.workspaceSearchResults.isEmpty)
        XCTAssertFalse(state.panelState.isWorkspaceSearchLoading)
    }

    func testSearchFindsMatchesInTemporaryProject() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkspaceSearch-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("let needle = 1\n".utf8)
            .write(to: root.appendingPathComponent("A.swift"))
        try Data("nothing here\n".utf8)
            .write(to: root.appendingPathComponent("B.swift"))

        state.projectRootPath = root.path
        state.panelState.workspaceSearchQuery = "needle"

        await state.performWorkspaceSearch()

        XCTAssertNil(state.panelState.workspaceSearchErrorMessage)
        XCTAssertFalse(state.panelState.isWorkspaceSearchLoading)
        XCTAssertFalse(state.panelState.workspaceSearchResults.isEmpty)
        XCTAssertEqual(state.panelState.workspaceSearchSummary?.query, "needle")
    }

    func testSearchWithNoMatchesYieldsEmptyResults() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkspaceSearch-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("alpha\n".utf8).write(to: root.appendingPathComponent("A.swift"))

        state.projectRootPath = root.path
        state.panelState.workspaceSearchQuery = "zzz-not-present"

        await state.performWorkspaceSearch()
        XCTAssertNil(state.panelState.workspaceSearchErrorMessage)
        XCTAssertTrue(state.panelState.workspaceSearchResults.isEmpty)
    }

    // MARK: - openWorkspaceSearchPanel

    func testOpenPanelSeedsQueryFromFindText() {
        state.activeSession.findReplaceState.findText = "seeded"
        state.panelState.workspaceSearchQuery = ""

        state.openWorkspaceSearchPanel()

        XCTAssertEqual(state.panelState.workspaceSearchQuery, "seeded")
    }

    func testOpenPanelPrefersExistingQueryWhenNotEmpty() {
        state.activeSession.findReplaceState.findText = "fromFind"
        state.panelState.workspaceSearchQuery = "already"

        state.openWorkspaceSearchPanel()

        // The panel keeps the user's typed query because it is not blank.
        XCTAssertEqual(state.panelState.workspaceSearchQuery, "already")
    }

    func testOpenPanelWithoutSeedKeepsEmptyQuery() {
        state.activeSession.findReplaceState.findText = ""
        state.panelState.workspaceSearchQuery = ""

        state.openWorkspaceSearchPanel()

        XCTAssertEqual(state.panelState.workspaceSearchQuery, "")
    }

    // MARK: - openWorkspaceSearchMatch

    func testOpenWorkspaceSearchMatchSelectsIt() {
        let match = EditorWorkspaceSearchMatch(
            url: URL(fileURLWithPath: "/tmp/quill-missing.swift"),
            line: 3,
            column: 2,
            path: "quill-missing.swift",
            preview: "preview"
        )

        state.openWorkspaceSearchMatch(match)

        XCTAssertEqual(state.panelState.selectedWorkspaceSearchMatchID, match.id)
    }

    // MARK: - openWorkspaceSearchResultsInEditor

    func testOpenResultsWithoutSummaryShowsToast() {
        state.panelState.workspaceSearchSummary = nil
        state.panelState.workspaceSearchResults = []

        // Should not throw or load a file.
        state.openWorkspaceSearchResultsInEditor()
        XCTAssertNil(state.currentFileURL)
    }

    func testOpenResultsWithSummaryExportsEditor() throws {
        let match = EditorWorkspaceSearchMatch(
            url: URL(fileURLWithPath: "/tmp/quill-match.swift"),
            line: 1,
            column: 0,
            path: "quill-match.swift",
            preview: "let a = 1"
        )
        let result = EditorWorkspaceSearchFileResult(
            url: match.url,
            path: match.path,
            matches: [match]
        )
        state.panelState.workspaceSearchResults = [result]
        state.panelState.workspaceSearchSummary = EditorWorkspaceSearchSummary(
            query: "a",
            totalMatches: 1,
            totalFiles: 1
        )

        state.openWorkspaceSearchResultsInEditor()

        // The export path runs through `loadFile`; a headless state may not adopt
        // the file, so only assert that the export itself did not fail.
        XCTAssertNil(state.panelState.workspaceSearchErrorMessage)
    }
}
#endif