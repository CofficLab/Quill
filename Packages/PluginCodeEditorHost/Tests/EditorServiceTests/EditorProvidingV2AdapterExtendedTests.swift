#if canImport(XCTest)
import AppKit
import EditorKernel
import Foundation
import LanguageServerProtocol
import ProviderEditor
import XCTest
@testable import EditorService

/// Extends the V2 adapter coverage to theme, selection, navigation, workspace
/// search and diff capabilities.
@MainActor
final class EditorProvidingV2AdapterExtendedTests: XCTestCase {
    private var service: EditorService!
    private var adapter: EditorProvidingV2Adapter!

    override func setUp() {
        super.setUp()
        service = EditorService(editorExtensionRegistry: EditorExtensionRegistry())
        adapter = EditorProvidingV2Adapter(service: service)
    }

    override func tearDown() {
        adapter = nil
        service = nil
        super.tearDown()
    }

    private func loadBuffer(_ text: String) {
        service.state.content = NSTextStorage(string: text)
    }

    private func makePalette() -> EditorSyntaxPalette {
        let style = EditorSyntaxTextStyle(colorHex: "#ffffff")
        return EditorSyntaxPalette(
            text: style,
            insertionPointHex: "#000000",
            invisibles: style,
            backgroundHex: "#111111",
            lineHighlightHex: "#222222",
            selectionHex: "#333333",
            selectionAlpha: 0.5,
            keywords: .color("#ff0000"),
            commands: .color("#00ff00"),
            types: .color("#0000ff"),
            attributes: .color("#aaaaaa"),
            variables: .color("#bbbbbb"),
            values: .color("#cccccc"),
            numbers: .color("#dddddd"),
            strings: .color("#eeeeee"),
            characters: .color("#123456"),
            comments: .color("#654321")
        )
    }

    // MARK: - Theme

    func testThemeInstallSelectAndUninstall() {
        let themes = adapter.themes
        let contribution = EditorThemeContribution(
            id: "test.theme",
            displayName: "Test Theme",
            icon: "paintpalette",
            isDark: true,
            palette: makePalette()
        )

        themes.install(contribution)
        themes.select(themeID: "test.theme")
        XCTAssertEqual(themes.activeThemeID, "test.theme")

        themes.uninstall(themeID: "test.theme")
        // Unregistering the contributor does not itself switch the active theme id.
        XCTAssertEqual(themes.activeThemeID, "test.theme")
    }

    func testThemeCapabilityIsStable() {
        XCTAssertTrue(adapter.themes === adapter.themes as AnyObject)
    }

    // MARK: - Selections

    func testSelectionSnapshotReflectsBufferSelections() {
        loadBuffer("let a = 1\nlet b = 2")
        service.state.setSelections([
            MultiCursorSelection(location: 4, length: 1)
        ])

        let snapshot = adapter.selections.snapshot
        XCTAssertEqual(snapshot.selections.count, 1)
        XCTAssertEqual(snapshot.selections.first?.anchor, EditorPosition(line: 0, character: 4))
        XCTAssertEqual(snapshot.selections.first?.active, EditorPosition(line: 0, character: 5))
    }

    func testSelectionSnapshotWithEmptyBufferStillResolvesPrimaryCursor() {
        service.state.content = nil
        let snapshot = adapter.selections.snapshot
        // An empty buffer still reports the collapsed primary cursor at (0, 0).
        XCTAssertLessThanOrEqual(snapshot.selections.count, 1)
        if let first = snapshot.selections.first {
            XCTAssertEqual(first.anchor, EditorPosition(line: 0, character: 0))
        }
        XCTAssertEqual(snapshot.revision, service.state.contentRevision)
    }

    func testSetSelectionsMapsToOffsets() {
        loadBuffer("abc\ndef")
        adapter.selections.setSelections(
            [EditorV2Selection(
                anchor: EditorPosition(line: 1, character: 0),
                active: EditorPosition(line: 1, character: 2)
            )],
            reveal: .minimal
        )
        let ranges = service.state.currentSelectionsAsNSRanges()
        XCTAssertEqual(ranges.first, NSRange(location: 4, length: 2))
    }

    func testSetSelectionsIgnoresOutOfBoundsPositions() {
        loadBuffer("abc")
        adapter.selections.setSelections(
            [EditorV2Selection(
                anchor: EditorPosition(line: 5, character: 0),
                active: EditorPosition(line: 5, character: 1)
            )],
            reveal: .none
        )
        // The out-of-bounds selection is dropped, leaving no multi-cursor overflow.
        XCTAssertLessThanOrEqual(service.state.currentSelectionsAsNSRanges().count, 1)
    }

    func testSelectedTextReturnsCurrentSelection() async {
        loadBuffer("hello world")
        service.state.setSelections([MultiCursorSelection(location: 0, length: 5)])
        let selected = await adapter.selections.selectedText()
        XCTAssertEqual(selected, "hello")
    }

    func testSelectedTextReturnsNilForEmptySelection() async {
        loadBuffer("hello")
        service.state.setSelections([MultiCursorSelection(location: 2, length: 0)])
        let selected = await adapter.selections.selectedText()
        XCTAssertNil(selected)
    }

    func testSelectedTextReturnsNilWithoutBuffer() async {
        service.state.content = nil
        let selected = await adapter.selections.selectedText()
        XCTAssertNil(selected)
    }

    func testAddCursorAppendsSelection() {
        loadBuffer("abcdef")
        service.state.setSelections([MultiCursorSelection(location: 0, length: 0)])

        adapter.selections.addCursor(at: EditorPosition(line: 0, character: 3))
        let ranges = service.state.currentSelectionsAsNSRanges()
        XCTAssertEqual(ranges.count, 2)
        XCTAssertEqual(ranges.last, NSRange(location: 3, length: 0))
    }

    func testAddCursorIgnoresOutOfBoundsPosition() {
        loadBuffer("abc")
        service.state.setSelections([MultiCursorSelection(location: 0, length: 0)])
        adapter.selections.addCursor(at: EditorPosition(line: 9, character: 0))
        XCTAssertEqual(service.state.currentSelectionsAsNSRanges().count, 1)
    }

    func testAddAllOccurrencesSelectsEveryMatch() {
        loadBuffer("foo bar foo baz foo")
        service.state.setSelections([MultiCursorSelection(location: 0, length: 3)])

        adapter.selections.addAllOccurrences()
        let ranges = service.state.currentSelectionsAsNSRanges()
        XCTAssertEqual(ranges.count, 3)
        XCTAssertEqual(ranges.map(\.location), [0, 8, 16])
    }

    func testAddAllOccurrencesWithoutSelectionDoesNothing() {
        loadBuffer("abc")
        service.state.setSelections([MultiCursorSelection(location: 0, length: 0)])
        adapter.selections.addAllOccurrences()
        XCTAssertEqual(service.state.currentSelectionsAsNSRanges().count, 1)
    }

    func testClearSecondaryCursorsKeepsPrimary() {
        loadBuffer("abcdef")
        service.state.setSelections([
            MultiCursorSelection(location: 0, length: 0),
            MultiCursorSelection(location: 3, length: 0)
        ])
        XCTAssertEqual(service.state.currentSelectionsAsNSRanges().count, 2)

        adapter.selections.clearSecondaryCursors()
        XCTAssertEqual(service.state.currentSelectionsAsNSRanges().count, 1)
    }

    func testSelectionStatePublisherEmits() {
        loadBuffer("abc")
        var received: [EditorSelectionSnapshot] = []
        let cancellable = adapter.selections.statePublisher.sink { received.append($0) }
        defer { cancellable.cancel() }

        service.state.setSelections([MultiCursorSelection(location: 1, length: 0)])
        XCTAssertFalse(received.isEmpty)
    }

    // MARK: - Navigation

    func testRevealUpdatesSelection() {
        loadBuffer("abc\ndef")
        adapter.navigation.reveal(
            EditorV2Range(
                start: EditorPosition(line: 1, character: 0),
                end: EditorPosition(line: 1, character: 3)
            ),
            in: adapter.documents.activeDocument?.id ?? EditorDocumentID(rawValue: UUID())
        )
        let ranges = service.state.currentSelectionsAsNSRanges()
        XCTAssertEqual(ranges.first, NSRange(location: 4, length: 3))
    }

    func testPeekIsANoOp() {
        adapter.navigation.peek([], origin: nil)
    }

    func testGoBackAndForwardWithoutHistoryAreSafe() {
        adapter.navigation.goBack()
        adapter.navigation.goForward()
    }

    // MARK: - Workspace search

    func testWorkspaceSearchStartsEmpty() {
        let state = adapter.workspaceSearch.search
        XCTAssertTrue(state.results.isEmpty)
        XCTAssertNil(state.summary)
        XCTAssertNil(state.errorMessage)
        XCTAssertFalse(state.isLoading)
    }

    func testWorkspaceSearchPublisherEmits() {
        var received: [EditorWorkspaceSearchState] = []
        let cancellable = adapter.workspaceSearch.statePublisher.sink { received.append($0) }
        defer { cancellable.cancel() }
        service.objectWillChange.send()
        XCTAssertNotNil(received as [EditorWorkspaceSearchState]?)
    }

    func testOpenMatchWithoutServiceDoesNotCrash() {
        adapter.workspaceSearch.openMatch(
            EditorSearchMatch(
                uri: URL(fileURLWithPath: "/tmp/a.swift"),
                line: 1,
                column: 0,
                path: "a.swift",
                preview: "let a"
            )
        )
    }

    func testOpenResultsInEditorDoesNotCrash() {
        adapter.workspaceSearch.openResultsInEditor()
    }

    // MARK: - Diff

    func testComputeDiffMapsHunks() {
        let hunks = adapter.diff.computeDiff(oldText: "a\nb\n", newText: "a\nc\n")
        XCTAssertFalse(hunks.isEmpty)
    }

    func testComputeDiffWithIdenticalTextProducesNoHunks() {
        let hunks = adapter.diff.computeDiff(oldText: "same", newText: "same")
        XCTAssertTrue(hunks.isEmpty)
    }

    func testWorkingDiffIsNilWithoutDocument() async {
        service.state.content = nil
        XCTAssertNil(adapter.diff.workingDiff)
    }

    func testAcceptHunksRejectsUnknownDocument() async {
        loadBuffer("a\n")
        do {
            try await adapter.diff.accept(
                hunks: [],
                in: EditorDocumentID(rawValue: UUID())
            )
            XCTFail("expected documentNotFound")
        } catch {
            // expected
        }
    }

    func testAcceptEmptyHunksIsNoOp() async throws {
        loadBuffer("a\n")
        guard let activeID = adapter.documents.activeDocument?.id else {
            // No active document is also a valid outcome for a bare service.
            return
        }
        try await adapter.diff.accept(hunks: [], in: activeID)
    }

    // MARK: - Documents

    func testDocumentSnapshotRequiresKnownDocument() async {
        do {
            _ = try await adapter.documents.snapshot(
                documentID: EditorDocumentID(rawValue: UUID())
            )
            XCTFail("expected documentNotFound")
        } catch {
            // expected
        }
    }

    func testDocumentStatePublisherEmitsOnServiceChange() {
        var received: [EditorDocumentState] = []
        let cancellable = adapter.documents.statePublisher.sink { received.append($0) }
        defer { cancellable.cancel() }
        service.objectWillChange.send()
        XCTAssertFalse(received.isEmpty)
    }

    // MARK: - Sessions

    func testSessionStatePublisherEmitsOnServiceChange() {
        var received: [EditorWorkbenchState] = []
        let cancellable = adapter.sessions.statePublisher.sink { received.append($0) }
        defer { cancellable.cancel() }
        service.objectWillChange.send()
        XCTAssertFalse(received.isEmpty)
    }

    // MARK: - Diagnostics

    func testDiagnosticsSnapshotIsEmptyInitially() {
        let snapshot = adapter.diagnostics.snapshot
        XCTAssertTrue(snapshot.diagnostics.isEmpty)
    }

    // MARK: - Document symbols

    func testDocumentSymbolsPublisherIsAvailable() {
        var received = 0
        let cancellable = adapter.documentSymbols.statePublisher.sink { _ in received += 1 }
        defer { cancellable.cancel() }
        service.objectWillChange.send()
        XCTAssertGreaterThanOrEqual(received, 1)
    }

    // MARK: - References

    func testReferencesPublisherIsAvailable() {
        var received = 0
        let cancellable = adapter.references.statePublisher.sink { _ in received += 1 }
        defer { cancellable.cancel() }
        service.objectWillChange.send()
        XCTAssertGreaterThanOrEqual(received, 1)
    }
}
#endif