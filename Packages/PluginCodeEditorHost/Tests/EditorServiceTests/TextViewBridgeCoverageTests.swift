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
final class TextViewBridgeCoverageTests: XCTestCase {
    private func makeController(content: String) -> TextViewController {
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

    private func makeState() -> EditorState {
        EditorState(editorExtensions: EditorExtensionRegistry())
    }

    private func makeUndoState(text: String = "before") -> EditorUndoState {
        EditorUndoState(text: text, selections: [])
    }

    // MARK: - lspPosition

    func testLSPPositionForPlainText() {
        let bridge = TextViewBridge()

        XCTAssertEqual(bridge.lspPosition(utf16Offset: 0, in: "abc"), Position(line: 0, character: 0))
        XCTAssertEqual(bridge.lspPosition(utf16Offset: 2, in: "abc"), Position(line: 0, character: 2))
        XCTAssertEqual(bridge.lspPosition(utf16Offset: 3, in: "abc"), Position(line: 0, character: 3))
    }

    func testLSPPositionCountsNewlines() {
        let bridge = TextViewBridge()
        let text = "ab\ncd\n"

        XCTAssertEqual(bridge.lspPosition(utf16Offset: 2, in: text), Position(line: 0, character: 2))
        XCTAssertEqual(bridge.lspPosition(utf16Offset: 3, in: text), Position(line: 1, character: 0))
        XCTAssertEqual(bridge.lspPosition(utf16Offset: 5, in: text), Position(line: 1, character: 2))
        XCTAssertEqual(bridge.lspPosition(utf16Offset: 6, in: text), Position(line: 2, character: 0))
    }

    func testLSPPositionRejectsOutOfBoundsOffsets() {
        let bridge = TextViewBridge()

        XCTAssertNil(bridge.lspPosition(utf16Offset: -1, in: "abc"))
        XCTAssertNil(bridge.lspPosition(utf16Offset: 4, in: "abc"))
        XCTAssertEqual(bridge.lspPosition(utf16Offset: 0, in: ""), Position(line: 0, character: 0))
    }

    // MARK: - lspRange

    func testLSPRangeForValidRange() {
        let bridge = TextViewBridge()
        let text = "ab\ncd\n"

        XCTAssertEqual(
            bridge.lspRange(from: NSRange(location: 0, length: 2), in: text),
            LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 2)
            )
        )
        XCTAssertEqual(
            bridge.lspRange(from: NSRange(location: 3, length: 2), in: text),
            LSPRange(
                start: Position(line: 1, character: 0),
                end: Position(line: 1, character: 2)
            )
        )
    }

    func testLSPRangeRejectsOutOfBoundsRanges() {
        let bridge = TextViewBridge()
        let text = "abc"

        XCTAssertNil(bridge.lspRange(from: NSRange(location: -1, length: 1), in: text))
        XCTAssertNil(bridge.lspRange(from: NSRange(location: 1, length: 10), in: text))
        XCTAssertNil(bridge.lspRange(from: NSRange(location: 4, length: 0), in: text))
    }

    func testLSPRangeRejectsOverflowingLength() {
        let bridge = TextViewBridge()

        XCTAssertNil(
            bridge.lspRange(
                from: NSRange(location: Int.max, length: Int.max),
                in: "abc"
            )
        )
    }

    func testLSPRangeAcceptsEmptyRangeAtEnd() {
        let bridge = TextViewBridge()

        XCTAssertEqual(
            bridge.lspRange(from: NSRange(location: 3, length: 0), in: "abc"),
            LSPRange(
                start: Position(line: 0, character: 3),
                end: Position(line: 0, character: 3)
            )
        )
    }

    // MARK: - lastCharacter

    func testLastCharacterBeforeLocation() {
        XCTAssertEqual(TextViewBridge.lastCharacter(before: 1, in: "abc"), "a")
        XCTAssertEqual(TextViewBridge.lastCharacter(before: 3, in: "abc"), "c")
        XCTAssertEqual(TextViewBridge.lastCharacter(before: 2, in: "a\nb"), "\n")
    }

    func testLastCharacterHandlesComposedCharacterSequences() {
        // Family emoji is a single composed character sequence spanning two UTF-16 units.
        let text = "a👨‍👩‍👧b"

        XCTAssertEqual(TextViewBridge.lastCharacter(before: 1, in: text), "a")
        let composed = TextViewBridge.lastCharacter(before: 8, in: text)
        XCTAssertNotNil(composed)
        XCTAssertEqual(composed?.unicodeScalars.count, 5)
    }

    func testLastCharacterRejectsInvalidLocations() {
        XCTAssertNil(TextViewBridge.lastCharacter(before: 0, in: "abc"))
        XCTAssertNil(TextViewBridge.lastCharacter(before: -1, in: "abc"))
        XCTAssertNil(TextViewBridge.lastCharacter(before: 4, in: "abc"))
        XCTAssertNil(TextViewBridge.lastCharacter(before: NSNotFound, in: "abc"))
    }

    // MARK: - native replacement

    func testBeginAndConsumeNativeReplacement() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "hello world")
        let undoState = makeUndoState()

        XCTAssertTrue(
            bridge.beginNativeReplacement(
                range: NSRange(location: 0, length: 5),
                text: "HELLO",
                in: controller.textView,
                captureUndoState: { undoState }
            )
        )

        // Nothing is consumed until the matching didReplace callback arrives.
        XCTAssertFalse(bridge.consumeSuppressNextTextDidChangeReconciliation())

        guard let pending = bridge.consumeNativeReplacement(text: "HELLO") else {
            return XCTFail("Expected a pending native replacement")
        }
        XCTAssertEqual(pending.nsRange, NSRange(location: 0, length: 5))
        XCTAssertEqual(pending.text, "HELLO")
        XCTAssertEqual(pending.lspRange.start, Position(line: 0, character: 0))
        XCTAssertEqual(pending.lspRange.end, Position(line: 0, character: 5))
        XCTAssertEqual(pending.undoState, undoState)

        // Consuming sets the one-shot suppression flag.
        XCTAssertTrue(bridge.consumeSuppressNextTextDidChangeReconciliation())
        XCTAssertFalse(bridge.consumeSuppressNextTextDidChangeReconciliation())

        // The pending edit is cleared after a single consume.
        XCTAssertNil(bridge.consumeNativeReplacement(text: "HELLO"))
    }

    func testBeginNativeReplacementRejectsInvalidRange() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "hello")

        XCTAssertFalse(
            bridge.beginNativeReplacement(
                range: NSRange(location: 0, length: 500),
                text: "x",
                in: controller.textView,
                captureUndoState: { nil }
            )
        )
        XCTAssertNil(bridge.consumeNativeReplacement(text: "x"))
        XCTAssertFalse(bridge.consumeSuppressNextTextDidChangeReconciliation())
    }

    func testConsumeNativeReplacementWithoutPendingEdit() {
        let bridge = TextViewBridge()

        XCTAssertNil(bridge.consumeNativeReplacement(text: "x"))
        XCTAssertFalse(bridge.consumeSuppressNextTextDidChangeReconciliation())
    }

    // MARK: - attach / detach / teardown

    func testAttachFocusesTextViewAndRegistersObserver() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")
        let state = makeState()
        let jumpDelegate = EditorJumpToDefinitionDelegate()

        let observer = bridge.attach(
            controller: controller,
            state: state,
            jumpDelegate: jumpDelegate,
            existingObserver: nil
        )

        XCTAssertTrue(state.focusedTextView === controller.textView)
        XCTAssertTrue(jumpDelegate.textViewController === controller)

        bridge.detach(state: state, observer: observer)
        XCTAssertNil(state.focusedTextView)
    }

    func testAttachReplacesExistingObserver() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")
        let state = makeState()

        let first = bridge.attach(
            controller: controller,
            state: state,
            jumpDelegate: nil,
            existingObserver: nil
        )
        let second = bridge.attach(
            controller: controller,
            state: state,
            jumpDelegate: nil,
            existingObserver: first
        )

        XCTAssertFalse(first === second)
        bridge.detach(state: state, observer: second)
    }

    func testAttachToleratesNilState() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")

        let observer = bridge.attach(
            controller: controller,
            state: nil,
            jumpDelegate: nil,
            existingObserver: nil
        )
        bridge.detach(state: nil, observer: observer)
        bridge.detach(state: nil, observer: nil)
    }

    func testDetachClearsPendingNativeEditAndSuppression() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")
        let state = makeState()

        _ = bridge.beginNativeReplacement(
            range: NSRange(location: 0, length: 1),
            text: "z",
            in: controller.textView,
            captureUndoState: { nil }
        )
        _ = bridge.consumeNativeReplacement(text: "z")
        XCTAssertTrue(bridge.consumeSuppressNextTextDidChangeReconciliation())

        // Re-arm both flags, then detach.
        _ = bridge.beginNativeReplacement(
            range: NSRange(location: 0, length: 1),
            text: "z",
            in: controller.textView,
            captureUndoState: { nil }
        )
        _ = bridge.consumeNativeReplacement(text: "z")
        bridge.detach(state: state, observer: nil)

        XCTAssertNil(bridge.consumeNativeReplacement(text: "z"))
        XCTAssertFalse(bridge.consumeSuppressNextTextDidChangeReconciliation())
    }

    func testTeardownNilsOutReferences() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")
        var state: EditorState? = makeState()
        var textViewController: TextViewController? = controller
        let observer = bridge.attach(
            controller: controller,
            state: state,
            jumpDelegate: nil,
            existingObserver: nil
        )
        var observerToken: NSObjectProtocol? = observer

        bridge.teardown(
            state: &state,
            textViewController: &textViewController,
            observer: &observerToken
        )

        XCTAssertNil(state)
        XCTAssertNil(textViewController)
        XCTAssertNil(observerToken)
    }

    func testEndEditingNotificationDoesNotAutoSaveWhenModeIsOff() async {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")
        let state = makeState()
        let observer = bridge.attach(
            controller: controller,
            state: state,
            jumpDelegate: nil,
            existingObserver: nil
        )
        defer { bridge.detach(state: state, observer: observer) }

        NotificationCenter.default.post(
            name: NSText.didEndEditingNotification,
            object: controller.textView
        )
        try? await Task.sleep(nanoseconds: 50_000_000)

        // autoSaveMode defaults to .off, so no save is triggered and nothing crashes.
        XCTAssertEqual(state.autoSaveMode, .off)
    }

    // MARK: - selections

    func testSyncSelectionsAppliesViewSelectionToState() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "hello world")
        let state = makeState()

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 6, length: 5)
        ])

        bridge.syncSelections(from: controller, to: state)

        XCTAssertEqual(state.canonicalSelectionSet.count, 1)
        let selection = state.canonicalSelectionSet.primary
        XCTAssertEqual(selection?.range.location, 6)
        XCTAssertEqual(selection?.range.length, 5)
    }

    func testSyncSelectionsWithMultipleViewSelections() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "hello world")
        let state = makeState()

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 0, length: 5),
            NSRange(location: 6, length: 5),
        ])

        bridge.syncSelections(from: controller, to: state)

        XCTAssertEqual(state.canonicalSelectionSet.count, 2)
    }

    // MARK: - interaction context

    func testInteractionContextUsesViewSelection() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "ab\ncd")
        let state = makeState()

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 4, length: 0)
        ])

        let context = bridge.interactionContext(
            controller: controller,
            state: state,
            typedCharacter: "d"
        )

        XCTAssertEqual(context.line, 1)
        XCTAssertEqual(context.character, 1)
        XCTAssertEqual(context.typedCharacter, "d")
        XCTAssertFalse(context.languageId.isEmpty)
    }

    func testInteractionContextWithoutTypedCharacter() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")
        let state = makeState()

        let context = bridge.interactionContext(
            controller: controller,
            state: state,
            typedCharacter: nil
        )

        XCTAssertNil(context.typedCharacter)
        XCTAssertEqual(context.line, 0)
    }

    // MARK: - lastTypedCharacter

    func testLastTypedCharacterReadsCharacterBeforeCaret() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 2, length: 0)
        ])

        XCTAssertEqual(bridge.lastTypedCharacter(in: controller), "b")
    }

    func testLastTypedCharacterAtDocumentStart() {
        let bridge = TextViewBridge()
        let controller = makeController(content: "abc")

        controller.textView.selectionManager.setSelectedRanges([
            NSRange(location: 0, length: 0)
        ])

        XCTAssertNil(bridge.lastTypedCharacter(in: controller))
    }
}
#endif
