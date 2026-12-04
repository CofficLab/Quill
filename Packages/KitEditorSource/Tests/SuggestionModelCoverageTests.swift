import AppKit
import EditorLanguageRuntime
import EditorTextView
import SwiftUI
import XCTest
@testable import EditorSource

/// Coverage for the code-suggestion model layer.
///
/// `SuggestionViewModel.showCompletions` requires a real parent window, so only its early-return path is
/// exercised here. Everything else (`cursorsUpdated`, `didSelect`, `applySelectedItem`, `willClose`,
/// `syntaxHighlights`) is fully reachable without a window.
///
/// The tests that touch `SuggestionTriggerCharacterModel`'s success paths go through
/// `SuggestionController.shared`, which creates an offscreen `NSWindow` but never orders it front, because the
/// editor controller used here is never attached to a window.
@MainActor
final class SuggestionModelCoverageTests: XCTestCase {
    // MARK: - Fixtures

    private struct TestEntry: CodeSuggestionEntry {
        var label: String
        var detail: String?
        var documentation: String?
        var pathComponents: [String]?
        var targetPosition: CursorPosition?
        var sourcePreview: String?

        var image: Image { Image(systemName: "swift") }
        var imageColor: Color { .blue }
        var deprecated: Bool { false }
    }

    @MainActor
    private final class MockSuggestionDelegate: CodeSuggestionDelegate {
        var triggerCharacters: Set<String> = []
        var cursorMoveResult: [CodeSuggestionEntry]?
        var cursorMoveCallCount = 0
        var lastCursorMovePosition: CursorPosition?
        var didSelectItems: [CodeSuggestionEntry] = []
        var appliedItems: [CodeSuggestionEntry] = []
        var appliedCursorPositions: [CursorPosition?] = []
        var didCloseCallCount = 0

        func completionTriggerCharacters() -> Set<String> { triggerCharacters }

        func completionSuggestionsRequested(
            textView: TextViewController,
            cursorPosition: CursorPosition
        ) async -> (windowPosition: CursorPosition, items: [CodeSuggestionEntry])? {
            nil
        }

        func completionOnCursorMove(
            textView: TextViewController,
            cursorPosition: CursorPosition
        ) -> [CodeSuggestionEntry]? {
            cursorMoveCallCount += 1
            lastCursorMovePosition = cursorPosition
            return cursorMoveResult
        }

        func completionWindowDidClose() {
            didCloseCallCount += 1
        }

        func completionWindowApplyCompletion(
            item: CodeSuggestionEntry,
            textView: TextViewController,
            cursorPosition: CursorPosition?
        ) {
            appliedItems.append(item)
            appliedCursorPositions.append(cursorPosition)
        }

        func completionWindowDidSelect(item: CodeSuggestionEntry) {
            didSelectItems.append(item)
        }
    }

    private func makeTextView(_ string: String) -> TextView {
        TextView(
            string: string,
            font: EditorCoverageSupport.font,
            wrapLines: false
        )
    }

    private func makeController(
        text: String = "let a = 1\n",
        triggerCharacters: Set<String> = ["."]
    ) -> TextViewController {
        TextViewController(
            string: text,
            language: .plainText,
            configuration: SourceEditorConfiguration(
                appearance: .init(
                    theme: EditorCoverageSupport.makeTheme(),
                    themeIdentifier: "suggestion-coverage",
                    font: EditorCoverageSupport.font,
                    wrapLines: false,
                    bracketPairEmphasis: nil
                ),
                behavior: .init(indentOption: .spaces(count: 4)),
                peripherals: .init(codeSuggestionTriggerCharacters: triggerCharacters)
            ),
            cursorPositions: [],
            highlightProviders: [],
            foldProvider: nil
        )
    }

    private func makeEntry(
        label: String = "alpha",
        sourcePreview: String? = nil
    ) -> TestEntry {
        TestEntry(
            label: label,
            detail: "detail",
            documentation: "docs",
            pathComponents: nil,
            targetPosition: nil,
            sourcePreview: sourcePreview
        )
    }

    /// Resets the process-wide suggestion controller so no state leaks between tests.
    private func resetSharedSuggestionController() {
        let model = SuggestionController.shared.model
        model.itemsRequestTask?.cancel()
        model.itemsRequestTask = nil
        model.items = []
        model.activeTextView = nil
        model.delegate = nil
    }

    override func tearDown() {
        resetSharedSuggestionController()
        super.tearDown()
    }

    // MARK: - SuggestionViewModel.showCompletions

    func testShowCompletionsWithoutAWindowReturnsEarly() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        let model = SuggestionViewModel()
        var shownOnParent = false

        model.showCompletions(
            textView: controller,
            delegate: delegate,
            cursorPosition: CursorPosition(range: .zero)
        ) { _, _ in
            shownOnParent = true
        }

        XCTAssertFalse(shownOnParent)
        XCTAssertNil(model.activeTextView)
        XCTAssertNil(model.delegate)
        XCTAssertNil(model.itemsRequestTask)
    }

    func testShowCompletionsCancelsAPendingRequestTask() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        let model = SuggestionViewModel()
        let pending = Task { _ = try? await Task.sleep(nanoseconds: 500_000_000) }
        model.itemsRequestTask = pending

        model.showCompletions(
            textView: controller,
            delegate: delegate,
            cursorPosition: CursorPosition(range: .zero)
        ) { _, _ in
            XCTFail("The window should never be shown without a parent window.")
        }

        XCTAssertTrue(pending.isCancelled)
        // The early return leaves the (already cancelled) task assigned.
        XCTAssertNotNil(model.itemsRequestTask)
    }

    // MARK: - SuggestionViewModel.cursorsUpdated

    func testCursorsUpdatedWithADifferentTextViewCloses() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = [makeEntry()]
        let model = SuggestionViewModel()
        var closed = false

        model.cursorsUpdated(
            textView: controller,
            delegate: delegate,
            position: CursorPosition(range: .zero)
        ) {
            closed = true
        }

        XCTAssertTrue(closed)
        XCTAssertEqual(delegate.cursorMoveCallCount, 0)
        XCTAssertTrue(model.items.isEmpty)
    }

    func testCursorsUpdatedWithNilItemsCloses() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = nil
        let model = SuggestionViewModel()
        model.activeTextView = controller
        var closed = false

        model.cursorsUpdated(
            textView: controller,
            delegate: delegate,
            position: CursorPosition(range: NSRange(location: 3, length: 0))
        ) {
            closed = true
        }

        XCTAssertTrue(closed)
        XCTAssertEqual(delegate.cursorMoveCallCount, 1)
        XCTAssertEqual(delegate.lastCursorMovePosition?.range, NSRange(location: 3, length: 0))
        XCTAssertTrue(model.items.isEmpty)
    }

    func testCursorsUpdatedWithEmptyItemsCloses() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = []
        let model = SuggestionViewModel()
        model.activeTextView = controller
        var closed = false

        model.cursorsUpdated(
            textView: controller,
            delegate: delegate,
            position: CursorPosition(range: .zero)
        ) {
            closed = true
        }

        XCTAssertTrue(closed)
        XCTAssertTrue(model.items.isEmpty)
    }

    func testCursorsUpdatedReplacesTheItems() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        let entry = makeEntry(label: "beta")
        delegate.cursorMoveResult = [entry]
        let model = SuggestionViewModel()
        model.activeTextView = controller
        model.items = [makeEntry(label: "stale")]
        var closed = false

        model.cursorsUpdated(
            textView: controller,
            delegate: delegate,
            position: CursorPosition(range: .zero)
        ) {
            closed = true
        }

        XCTAssertFalse(closed)
        XCTAssertEqual(model.items.count, 1)
        XCTAssertEqual(model.items.first?.label, "beta")
    }

    func testCursorsUpdatedIsIgnoredWhileARequestIsInFlight() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = [makeEntry()]
        let model = SuggestionViewModel()
        model.activeTextView = controller
        let pending = Task { _ = try? await Task.sleep(nanoseconds: 500_000_000) }
        model.itemsRequestTask = pending
        var closed = false

        model.cursorsUpdated(
            textView: controller,
            delegate: delegate,
            position: CursorPosition(range: .zero)
        ) {
            closed = true
        }

        XCTAssertFalse(closed)
        XCTAssertEqual(delegate.cursorMoveCallCount, 0)
        XCTAssertTrue(model.items.isEmpty)

        pending.cancel()
    }

    // MARK: - SuggestionViewModel selection / application

    func testDidSelectForwardsToTheDelegate() {
        let delegate = MockSuggestionDelegate()
        let model = SuggestionViewModel()
        model.delegate = delegate
        let entry = makeEntry()

        model.didSelect(item: entry)

        XCTAssertEqual(delegate.didSelectItems.count, 1)
        XCTAssertEqual(delegate.didSelectItems.first?.label, "alpha")
    }

    func testDidSelectWithoutADelegateIsANoOp() {
        let model = SuggestionViewModel()

        model.didSelect(item: makeEntry())

        XCTAssertNil(model.delegate)
    }

    func testApplySelectedItemWithoutAnActiveTextViewIsANoOp() {
        let delegate = MockSuggestionDelegate()
        let model = SuggestionViewModel()
        model.delegate = delegate

        model.applySelectedItem(item: makeEntry(), window: nil)

        XCTAssertTrue(delegate.appliedItems.isEmpty)
    }

    func testApplySelectedItemForwardsToTheDelegateAndClosesTheWindow() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        let model = SuggestionViewModel()
        model.delegate = delegate
        model.activeTextView = controller

        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false

        model.applySelectedItem(item: makeEntry(), window: window)

        XCTAssertEqual(delegate.appliedItems.count, 1)
        XCTAssertEqual(delegate.appliedCursorPositions.count, 1)
        XCTAssertFalse(window.isVisible)
    }

    func testApplySelectedItemWithoutAWindowStillApplies() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        let model = SuggestionViewModel()
        model.delegate = delegate
        model.activeTextView = controller

        model.applySelectedItem(item: makeEntry(), window: nil)

        XCTAssertEqual(delegate.appliedItems.count, 1)
    }

    // MARK: - SuggestionViewModel.willClose / syntaxHighlights

    func testWillCloseClearsItemsAndTheActiveTextView() {
        let controller = makeController()
        let model = SuggestionViewModel()
        model.activeTextView = controller
        model.items = [makeEntry(), makeEntry(label: "gamma")]

        model.willClose()

        XCTAssertTrue(model.items.isEmpty)
        XCTAssertNil(model.activeTextView)
    }

    func testSyntaxHighlightsReturnsNilWithoutASourcePreview() {
        let controller = makeController()
        let model = SuggestionViewModel()
        model.activeTextView = controller
        model.items = [makeEntry(sourcePreview: nil)]

        XCTAssertNil(model.syntaxHighlights(forIndex: 0))
    }

    func testSyntaxHighlightsReturnsNilWithoutAnActiveTextView() {
        let model = SuggestionViewModel()
        model.items = [makeEntry(sourcePreview: "let a = 1")]

        XCTAssertNil(model.syntaxHighlights(forIndex: 0))
    }

    func testSyntaxHighlightsReturnsNilWithoutARegisteredGrammar() {
        let controller = makeController()
        let model = SuggestionViewModel()
        model.activeTextView = controller
        model.items = [makeEntry(sourcePreview: "let a = 1")]

        XCTAssertNil(model.syntaxHighlights(forIndex: 0))
    }

    // MARK: - SuggestionTriggerCharacterModel

    func testTriggerCharactersIsNilWithoutAController() {
        let model = SuggestionTriggerCharacterModel()

        XCTAssertNil(model.triggerCharacters)
    }

    func testTriggerCharactersReflectsTheConfiguration() {
        let controller = makeController(triggerCharacters: [".", "@"])
        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        XCTAssertEqual(model.triggerCharacters, [".", "@"])
    }

    func testTextViewReplacementWithoutAControllerDoesNothing() {
        let model = SuggestionTriggerCharacterModel()

        model.textView(
            makeTextView("abc"),
            didReplaceContentsIn: NSRange(location: 3, length: 0),
            with: "."
        )
    }

    func testTextViewReplacementWithoutACompletionDelegateDoesNothing() {
        let controller = makeController()
        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        model.textView(
            makeTextView("abc"),
            didReplaceContentsIn: NSRange(location: 3, length: 0),
            with: "."
        )
    }

    func testTextViewReplacementWithANegativeDeltaDoesNothing() {
        let controller = makeController()
        controller.completionDelegate = MockSuggestionDelegate()
        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        model.textView(
            makeTextView("abcdef"),
            didReplaceContentsIn: NSRange(location: 0, length: 2),
            with: ""
        )
    }

    func testTextViewReplacementWithANonTriggerCharacterDoesNothing() {
        let controller = makeController(triggerCharacters: ["."])
        controller.completionDelegate = MockSuggestionDelegate()
        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        model.textView(
            makeTextView("abc"),
            didReplaceContentsIn: NSRange(location: 3, length: 0),
            with: " "
        )
    }

    func testSelectionUpdatedWithoutAControllerDoesNothing() {
        let model = SuggestionTriggerCharacterModel()

        model.selectionUpdated(CursorPosition(range: .zero))
    }

    func testSelectionUpdatedWithoutACompletionDelegateDoesNothing() {
        let controller = makeController()
        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        model.selectionUpdated(CursorPosition(range: .zero))
    }

    func testTextViewReplacementWithATriggerCharacterUpdatesTheSuggestionItems() {
        let controller = makeController(triggerCharacters: ["."])
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = [makeEntry(label: "triggered")]
        controller.completionDelegate = delegate

        let shared = SuggestionController.shared
        shared.model.activeTextView = controller
        shared.model.items = []

        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        model.textView(
            makeTextView("abc"),
            didReplaceContentsIn: NSRange(location: 3, length: 0),
            with: "."
        )

        XCTAssertEqual(delegate.cursorMoveCallCount, 1)
        XCTAssertEqual(delegate.lastCursorMovePosition?.range, NSRange(location: 4, length: 0))
        XCTAssertEqual(shared.model.items.count, 1)
        XCTAssertEqual(shared.model.items.first?.label, "triggered")
    }

    func testSelectionUpdatedForwardsANewPositionToTheSuggestionController() {
        let controller = makeController()
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = [makeEntry(label: "cursor-move")]
        controller.completionDelegate = delegate

        let shared = SuggestionController.shared
        shared.model.activeTextView = controller
        shared.model.items = []

        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        model.selectionUpdated(CursorPosition(range: NSRange(location: 2, length: 0)))

        XCTAssertEqual(delegate.cursorMoveCallCount, 1)
        XCTAssertEqual(shared.model.items.first?.label, "cursor-move")
    }

    func testSelectionUpdatedIgnoresTheLastReplacedPosition() {
        let controller = makeController(triggerCharacters: ["."])
        let delegate = MockSuggestionDelegate()
        delegate.cursorMoveResult = [makeEntry(label: "ignored")]
        controller.completionDelegate = delegate

        let shared = SuggestionController.shared
        shared.model.activeTextView = controller
        shared.model.items = []

        let model = SuggestionTriggerCharacterModel()
        model.controller = controller

        // Typing "." at offset 3 records `NSRange(location: 4, length: 0)` as the last position.
        model.textView(
            makeTextView("abc"),
            didReplaceContentsIn: NSRange(location: 3, length: 0),
            with: "."
        )
        let callCountAfterReplacement = delegate.cursorMoveCallCount

        model.selectionUpdated(CursorPosition(range: NSRange(location: 4, length: 0)))

        XCTAssertEqual(delegate.cursorMoveCallCount, callCountAfterReplacement)
    }
}
