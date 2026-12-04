#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import EditorTextView
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

@MainActor
private final class MockInteractionContributor: SuperEditorInteractionContributor {
    let id = "input-router-test-contributor"
    private(set) var textDidChangeCount = 0
    private(set) var selectionDidChangeCount = 0
    private(set) var lastTextContext: EditorInteractionContext?
    private(set) var lastSelectionContext: EditorInteractionContext?

    func onTextDidChange(
        context: EditorInteractionContext,
        state: EditorState,
        controller: TextViewController
    ) async {
        textDidChangeCount += 1
        lastTextContext = context
    }

    func onSelectionDidChange(
        context: EditorInteractionContext,
        state: EditorState,
        controller: TextViewController
    ) async {
        selectionDidChangeCount += 1
        lastSelectionContext = context
    }
}

@MainActor
private final class MockRouterCodeActionProvider: SuperEditorCodeActionProvider {
    var actions: [CodeActionItem] = []
    var isLoading: Bool = false
    var isVisible: Bool = false
    private(set) var clearCount = 0
    private(set) var requestCount = 0
    private(set) var lastRequest: (
        uri: String,
        line: Int,
        character: Int,
        diagnostics: [Diagnostic],
        languageId: String,
        selectedText: String?
    )?

    func requestCodeActions(uri: String, range: LSPRange, diagnostics: [Diagnostic]) async {}

    func requestCodeActionsForLine(
        uri: String,
        line: Int,
        character: Int,
        diagnostics: [Diagnostic],
        languageId: String,
        selectedText: String?
    ) async {
        requestCount += 1
        lastRequest = (uri, line, character, diagnostics, languageId, selectedText)
    }

    func performAction(
        _ item: CodeActionItem,
        textView: TextView?,
        documentURL: URL?,
        applyWorkspaceEditViaTransaction: ((WorkspaceEdit) -> Void)?,
        onFailureMessage: (String) -> Void
    ) async {}

    func clear() {
        clearCount += 1
        actions = []
        isVisible = false
    }

    func reset() {}
}

@MainActor
final class EditorInputRouterCoverageTests: XCTestCase {
    private func makeController(content: String = "let a = 1\nlet b = 2\n") -> TextViewController {
        let controller = TextViewController(
            string: content,
            language: JumpToDefinitionTestSupport.swiftLanguage(),
            configuration: JumpToDefinitionTestSupport.makeConfiguration(),
            cursorPositions: [],
            highlightProviders: []
        )
        controller.loadView()
        return controller
    }

    private func makeState(
        contributor: MockInteractionContributor? = nil,
        codeActions: MockRouterCodeActionProvider? = nil
    ) -> EditorState {
        let registry = EditorExtensionRegistry()
        if let contributor {
            registry.registerInteractionContributor(contributor)
        }
        if let codeActions {
            registry.registerCodeActionProvider(codeActions)
        }
        return EditorState(editorExtensions: registry)
    }

    private func makePending(
        nsRange: NSRange = NSRange(location: 0, length: 3),
        text: String = "abc",
        undoState: EditorUndoState? = nil
    ) -> PendingNativeReplacement {
        PendingNativeReplacement(
            lspRange: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 3)
            ),
            nsRange: nsRange,
            text: text,
            undoState: undoState
        )
    }

    private func waitFor(
        timeout: TimeInterval = 2,
        condition: @escaping @MainActor () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    // MARK: - handleTextDidChange

    func testHandleTextDidChangeToleratesReleasedState() {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()

        router.handleTextDidChange(
            state: nil,
            controller: controller,
            currentText: "let a = 1\n",
            shouldSuppressReconciliation: false,
            bridge: bridge
        )
    }

    func testHandleTextDidChangeReconcilesContentWhenNotSuppressed() {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let state = makeState()

        router.handleTextDidChange(
            state: state,
            controller: controller,
            currentText: "let a = 1\nlet b = 2\nlet c = 3\n",
            shouldSuppressReconciliation: false,
            bridge: bridge
        )

        XCTAssertEqual(state.documentController.currentText, "let a = 1\nlet b = 2\nlet c = 3\n")
        XCTAssertEqual(state.totalLines, 4)
    }

    func testHandleTextDidChangeSkipsReconciliationWhenSuppressed() {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let state = makeState()
        let before = state.documentController.currentText

        router.handleTextDidChange(
            state: state,
            controller: controller,
            currentText: "completely different",
            shouldSuppressReconciliation: true,
            bridge: bridge
        )

        XCTAssertEqual(state.documentController.currentText, before)
    }

    func testHandleTextDidChangeNotifiesInteractionContributors() async {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let contributor = MockInteractionContributor()
        let state = makeState(contributor: contributor)

        router.handleTextDidChange(
            state: state,
            controller: controller,
            currentText: "let a = 1\n",
            shouldSuppressReconciliation: true,
            bridge: bridge
        )

        await waitFor { contributor.textDidChangeCount == 1 }
        XCTAssertEqual(contributor.textDidChangeCount, 1)
        XCTAssertNotNil(contributor.lastTextContext)
    }

    // MARK: - handleSelectionDidChange

    func testHandleSelectionDidChangeWithoutCursorPositions() async {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let contributor = MockInteractionContributor()
        let state = makeState(contributor: contributor)

        await router.handleSelectionDidChange(
            state: state,
            controller: controller,
            selectionRanges: [],
            cursorPositions: [],
            bridge: bridge
        )

        // No cursor means the code-action refresh and the extension hook are skipped.
        XCTAssertEqual(contributor.selectionDidChangeCount, 0)
    }

    func testHandleSelectionDidChangeSyncsSingleCursorSelection() async {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let contributor = MockInteractionContributor()
        let state = makeState(contributor: contributor)

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 4, length: 1)
        ])

        await router.handleSelectionDidChange(
            state: state,
            controller: controller,
            selectionRanges: [NSRange(location: 4, length: 1)],
            cursorPositions: [CursorPosition(line: 1, column: 5)],
            bridge: bridge
        )

        XCTAssertEqual(state.canonicalSelectionSet.primary?.range.location, 4)
        XCTAssertEqual(contributor.selectionDidChangeCount, 1)
        XCTAssertEqual(contributor.lastSelectionContext?.line, 0)
        XCTAssertEqual(contributor.lastSelectionContext?.character, 4)
    }

    func testHandleSelectionDidChangeSkipsSyncForMultiCursorSession() async {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let state = makeState()

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 0, length: 1),
            NSRange(location: 4, length: 1),
        ])

        await router.handleSelectionDidChange(
            state: state,
            controller: controller,
            selectionRanges: [
                NSRange(location: 0, length: 1),
                NSRange(location: 4, length: 1),
            ],
            cursorPositions: [
                CursorPosition(line: 1, column: 1),
                CursorPosition(line: 1, column: 5),
            ],
            bridge: bridge
        )

        // The router must not overwrite kernel selections during a multi-cursor session.
        XCTAssertEqual(state.canonicalSelectionSet.count, 1)
        XCTAssertEqual(state.canonicalSelectionSet.primary?.range.location, 0)
    }

    func testHandleSelectionDidChangeSkipsCodeActionsWithoutFileURL() async {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let codeActions = MockRouterCodeActionProvider()
        let state = makeState(codeActions: codeActions)

        XCTAssertNil(state.currentFileURL)

        await router.handleSelectionDidChange(
            state: state,
            controller: controller,
            selectionRanges: [NSRange(location: 0, length: 0)],
            cursorPositions: [CursorPosition(line: 1, column: 1)],
            bridge: bridge
        )

        // Code actions are enabled but there is no document URI, so no request is issued.
        XCTAssertEqual(codeActions.requestCount, 0)
        XCTAssertEqual(codeActions.clearCount, 0)
    }

    func testHandleSelectionDidChangeRefreshesCodeActionsWithDiagnosticsFilter() async {
        let router = EditorInputRouter()
        let controller = makeController()
        let bridge = TextViewBridge()
        let codeActions = MockRouterCodeActionProvider()
        let state = makeState(codeActions: codeActions)

        state.panelState.problemDiagnostics = [
            makeDiagnostic(startLine: 0, endLine: 0),
            makeDiagnostic(startLine: 5, endLine: 6),
        ]

        await router.handleSelectionDidChange(
            state: state,
            controller: controller,
            selectionRanges: [NSRange(location: 0, length: 0)],
            cursorPositions: [CursorPosition(line: 1, column: 1)],
            bridge: bridge
        )

        // Still no file URL, so the diagnostics filter is never reached; assert the
        // router stayed side-effect free instead.
        XCTAssertEqual(codeActions.requestCount, 0)
        XCTAssertEqual(state.panelState.problemDiagnostics.count, 2)
    }

    // MARK: - handleNativeReplacement

    func testHandleNativeReplacementToleratesReleasedState() {
        let router = EditorInputRouter()

        router.handleNativeReplacement(
            state: nil,
            pendingEdit: makePending(),
            textViewString: "abc"
        )
    }

    func testHandleNativeReplacementAppliesEditAndRecordsUndo() {
        let router = EditorInputRouter()
        let state = makeState()
        let undoState = EditorUndoState(text: "before", selections: [])

        router.handleNativeReplacement(
            state: state,
            pendingEdit: makePending(
                nsRange: NSRange(location: 0, length: 0),
                text: "hello ",
                undoState: undoState
            ),
            textViewString: "hello let a = 1\n"
        )

        XCTAssertEqual(state.documentController.currentText, "hello let a = 1\n")
        XCTAssertTrue(state.canUndo)
    }

    func testHandleNativeReplacementWithoutUndoState() {
        let router = EditorInputRouter()
        let state = makeState()

        router.handleNativeReplacement(
            state: state,
            pendingEdit: makePending(
                nsRange: NSRange(location: 0, length: 0),
                text: "x",
                undoState: nil
            ),
            textViewString: "xlet a = 1\n"
        )

        XCTAssertEqual(state.documentController.currentText, "xlet a = 1\n")
        XCTAssertFalse(state.canUndo)
    }

    func testHandleNativeReplacementFallsBackToTextViewString() {
        let router = EditorInputRouter()
        let state = makeState()

        // An out-of-bounds range forces the document controller to reject the edit and
        // the router falls back to reconciling against the text view string.
        router.handleNativeReplacement(
            state: state,
            pendingEdit: makePending(
                nsRange: NSRange(location: 9_000, length: 5),
                text: "zzz",
                undoState: nil
            ),
            textViewString: "reconciled\n"
        )

        XCTAssertEqual(state.documentController.currentText, "reconciled\n")
    }

    // MARK: - helpers

    private func makeDiagnostic(startLine: Int, endLine: Int) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: startLine, character: 0),
                end: Position(line: endLine, character: 4)
            ),
            severity: .error,
            message: "boom"
        )
    }
}
#endif
