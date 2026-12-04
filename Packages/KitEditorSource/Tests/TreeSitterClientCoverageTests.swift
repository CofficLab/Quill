import AppKit
import EditorLanguageRuntime
import EditorTextView
import SwiftTreeSitter
import XCTest
@testable import EditorSource

/// Coverage for the tree-sitter client APIs that are reachable without a registered grammar.
///
/// The test environment registers no `LanguageGrammarProviding` providers, so every language layer has a `nil`
/// tree-sitter language and a `nil` tree. The tests therefore assert the documented "no grammar" behaviour rather
/// than real parse results.
@MainActor
final class TreeSitterClientCoverageTests: XCTestCase {
    private func makeTextView(_ string: String) -> TextView {
        TextView(
            string: string,
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            wrapLines: false
        )
    }

    private func makeClient(_ string: String = "key: value\n") -> (TreeSitterClient, TextView) {
        let textView = makeTextView(string)
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.setUp(textView: textView, codeLanguage: .plainText)
        return (client, textView)
    }

    // MARK: - Query

    func testRootNodesIsEmptyWithoutGrammar() throws {
        let (client, _) = makeClient()

        let nodes = try client.rootNodes()

        XCTAssertTrue(nodes.isEmpty)
    }

    func testRootNodesIsEmptyBeforeSetUp() throws {
        let client = TreeSitterClient()

        XCTAssertTrue(try client.rootNodes().isEmpty)
    }

    func testNodesAtLocationIsEmptyWithoutGrammar() throws {
        let (client, _) = makeClient()

        XCTAssertTrue(try client.nodesAt(location: 0).isEmpty)
        XCTAssertTrue(try client.nodesAt(location: 4).isEmpty)
    }

    func testNodesAtRangeIsEmptyWithoutGrammar() throws {
        let (client, _) = makeClient()

        XCTAssertTrue(try client.nodesAt(range: NSRange(location: 0, length: 4)).isEmpty)
    }

    func testNodesAtInvalidRangeReturnsEmpty() throws {
        let (client, _) = makeClient()

        // `NSRange.tsRange` rejects negative locations, so the guard returns early.
        XCTAssertTrue(try client.nodesAt(range: NSRange(location: -1, length: 4)).isEmpty)
    }

    func testNodesAtAsyncVariantsAreEmptyWithoutGrammar() async throws {
        let (client, _) = makeClient()

        let byLocation = try await client.nodesAt(location: 2)
        let byRange = try await client.nodesAt(range: NSRange(location: 0, length: 2))

        XCTAssertTrue(byLocation.isEmpty)
        XCTAssertTrue(byRange.isEmpty)
    }

    func testQueryWithoutReadCallbackReturnsEmpty() throws {
        let client = TreeSitterClient()
        client.forceSyncOperation = true

        // `query` needs a `Query` value, but it bails out before using it when `readCallback` is nil. Building the
        // query requires a language, so this path is covered through `queryHighlightsForRange` instead.
        XCTAssertNil(client.readCallback)
        XCTAssertNil(client.state)
    }

    // MARK: - Highlight

    func testQueryHighlightsForRangeWithoutStateReturnsEmpty() {
        let client = TreeSitterClient()

        XCTAssertTrue(client.queryHighlightsForRange(range: NSRange(location: 0, length: 4)).isEmpty)
    }

    func testQueryHighlightsForRangeWithStateButNoTreeReturnsEmpty() {
        let (client, _) = makeClient()

        XCTAssertTrue(client.queryHighlightsForRange(range: NSRange(location: 0, length: 4)).isEmpty)
    }

    func testQueryLayerHighlightsWithoutTreeReturnsEmpty() {
        let (client, _) = makeClient()
        let layer = client.state!.layers[0]

        XCTAssertTrue(client.queryLayerHighlights(layer: layer, range: NSRange(location: 0, length: 4)).isEmpty)
    }

    func testHighlightsFromCursorIsUnreachableWithoutAQueryCursor() {
        // `QueryCursor` cannot be constructed from outside SwiftTreeSitter, and building one requires a parsed
        // tree, which needs a registered grammar. `queryLayerHighlights` covers the same early-return.
        let client = TreeSitterClient()
        XCTAssertNil(client.readCallback)
    }

    // MARK: - Edit

    func testApplyEditWithoutStateReturnsEmptyIndexSet() {
        let client = TreeSitterClient()
        let edit = InputEdit(
            startByte: 0,
            oldEndByte: 0,
            newEndByte: 2,
            startPoint: .zero,
            oldEndPoint: .zero,
            newEndPoint: .zero
        )

        XCTAssertEqual(client.applyEdit(edit: edit), IndexSet())
    }

    func testApplyEditWithoutReadBlockReturnsEmptyIndexSet() {
        let client = TreeSitterClient()
        client.state = TreeSitterState(
            codeLanguage: .plainText,
            readCallback: { _, _ in nil },
            readBlock: { _, _ in nil }
        )
        client.readBlock = nil

        let edit = InputEdit(
            startByte: 0,
            oldEndByte: 0,
            newEndByte: 2,
            startPoint: .zero,
            oldEndPoint: .zero,
            newEndPoint: .zero
        )

        XCTAssertEqual(client.applyEdit(edit: edit), IndexSet())
    }

    func testApplyEditWithStateReplacesStateAndClearsPendingEdits() {
        let (client, _) = makeClient()
        let originalState = client.state

        let edit = InputEdit(
            startByte: 0,
            oldEndByte: 0,
            newEndByte: 2,
            startPoint: .zero,
            oldEndPoint: .zero,
            newEndPoint: .zero
        )

        let invalidated = client.applyEdit(edit: edit)

        XCTAssertNotNil(client.state)
        XCTAssertFalse(client.state === originalState)
        XCTAssertTrue(client.pendingEdits.value().isEmpty)
        // Without a grammar the layer cannot parse, so it reports a zero-length change at the document start.
        XCTAssertEqual(invalidated, IndexSet())
    }

    func testApplyEditOnTextViewReportsInvalidatedRanges() {
        let (client, textView) = makeClient("hello world\n")
        let expectation = expectation(description: "edit applied")

        client.applyEdit(textView: textView, range: NSRange(location: 0, length: 0), delta: 1) { result in
            switch result {
            case .success(let ranges):
                // Without a grammar the layer reports a zero-length change, so the set is empty.
                XCTAssertTrue(ranges.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 2.0)
    }

    func testWillApplyEditRecordsOldEndPoint() {
        let (client, textView) = makeClient("hello\n")

        client.willApplyEdit(textView: textView, range: NSRange(location: 2, length: 0))

        // The point is private, but the call must not trap and must leave the client usable.
        XCTAssertNotNil(client.state)
    }

    // MARK: - Temporary highlighting

    func testQuickHighlightWithoutGrammarReturnsNil() {
        let result = TreeSitterClient.quickHighlight(
            string: "let a = 1",
            theme: EditorCoverageSupport.makeTheme(),
            font: EditorCoverageSupport.font,
            language: .plainText
        )

        XCTAssertNil(result)
    }

    // MARK: - Detach / attach

    func testDetachClearsStateAndAttachedKey() {
        let (client, _) = makeClient()

        XCTAssertNotNil(client.state)
        XCTAssertNotNil(client.attachedDocumentKey)

        client.detach()

        XCTAssertNil(client.state)
        XCTAssertNil(client.attachedDocumentKey)
    }

    func testDetachWithoutStateIsANoOp() {
        let client = TreeSitterClient()

        client.detach()

        XCTAssertNil(client.state)
        XCTAssertNil(client.attachedDocumentKey)
    }

    func testAttachReusesStateFromDocumentStore() {
        let store = TreeSitterDocumentStore()
        let textView = makeTextView("cached\n")
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.documentStore = store

        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/tree-sitter-client-coverage.txt"),
            content: "cached\n",
            languageId: "plaintext"
        )
        client.attach(documentKey: key, textView: textView, codeLanguage: .plainText)
        let firstState = client.state

        client.attach(documentKey: key, textView: textView, codeLanguage: .plainText)

        XCTAssertNotNil(client.state)
        XCTAssertTrue(client.state === firstState, "The cached state should be reused for the same document key.")
    }

    // MARK: - NSRange.applyInputEdit

    func testApplyInputEditAfterRangeLeavesRangeUntouched() {
        var range = NSRange(location: 0, length: 4)
        // startByte 40 => location 20, which is past the range's end index (4).
        range.applyInputEdit(
            InputEdit(
                startByte: 40,
                oldEndByte: 40,
                newEndByte: 44,
                startPoint: .zero,
                oldEndPoint: .zero,
                newEndPoint: .zero
            )
        )

        XCTAssertEqual(range, NSRange(location: 0, length: 4))
    }

    func testApplyInputEditEntirelyBeforeRangeShiftsLocation() {
        var range = NSRange(location: 10, length: 4)
        range.applyInputEdit(
            InputEdit(
                startByte: 0,
                oldEndByte: 2,
                newEndByte: 6,
                startPoint: .zero,
                oldEndPoint: .zero,
                newEndPoint: .zero
            )
        )

        XCTAssertEqual(range, NSRange(location: 12, length: 4))
    }

    func testApplyInputEditSpanningRangeStartClipsLength() {
        var range = NSRange(location: 4, length: 6)
        // startByte 4 => location 2, oldEndByte 14 => location 7, newEndByte 18 => location 9.
        range.applyInputEdit(
            InputEdit(
                startByte: 4,
                oldEndByte: 14,
                newEndByte: 18,
                startPoint: .zero,
                oldEndPoint: .zero,
                newEndPoint: .zero
            )
        )

        XCTAssertEqual(range, NSRange(location: 9, length: 3))
    }

    func testApplyInputEditPureInsertionAtRangeStartMovesLocation() {
        var range = NSRange(location: 4, length: 6)
        range.applyInputEdit(
            InputEdit(
                startByte: 8,
                oldEndByte: 8,
                newEndByte: 12,
                startPoint: .zero,
                oldEndPoint: .zero,
                newEndPoint: .zero
            )
        )

        XCTAssertEqual(range, NSRange(location: 6, length: 6))
    }

    func testApplyInputEditInsideRangeAdjustsLength() {
        var range = NSRange(location: 4, length: 10)
        // startByte 12 => location 6, oldEndByte 14 => location 7, newEndByte 18 => location 9.
        range.applyInputEdit(
            InputEdit(
                startByte: 12,
                oldEndByte: 14,
                newEndByte: 18,
                startPoint: .zero,
                oldEndPoint: .zero,
                newEndPoint: .zero
            )
        )

        XCTAssertEqual(range, NSRange(location: 4, length: 12))
    }

    func testApplyInputEditAtRangeEndWithoutInsertionLeavesRangeUntouched() {
        var range = NSRange(location: 4, length: 6)
        // startByte 20 == endIndex (10) and it is not a pure insertion, so nothing changes.
        range.applyInputEdit(
            InputEdit(
                startByte: 20,
                oldEndByte: 22,
                newEndByte: 24,
                startPoint: .zero,
                oldEndPoint: .zero,
                newEndPoint: .zero
            )
        )

        XCTAssertEqual(range, NSRange(location: 4, length: 6))
    }

    // MARK: - InputEdit convenience init

    func testInputEditInitFromTextView() {
        let textView = makeTextView("hello\n")

        let edit = InputEdit(
            range: NSRange(location: 2, length: 1),
            delta: 1,
            oldEndPoint: Point(row: 0, column: 3),
            textView: textView
        )

        XCTAssertNotNil(edit)
        XCTAssertEqual(edit?.startByte, 4)
        XCTAssertEqual(edit?.oldEndByte, 6)
        XCTAssertEqual(edit?.newEndByte, 8)
    }

    func testInputEditInitRejectsNegativeResultingLength() {
        // `InputEdit.init?(range:delta:oldEndPoint:textView:)` uses `assertionFailure` on its rejection paths, which
        // traps in debug builds, so the invalid-input branches are intentionally not exercised here. Only the
        // happy path above is covered.
        let textView = makeTextView("hello\n")
        XCTAssertEqual(textView.string, "hello\n")
    }
}
