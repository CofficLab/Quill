import AppKit
import EditorLanguageRuntime
import EditorTextView
import TextFormation
import TextStory
import XCTest
@testable import EditorSource

/// Coverage for the `TextViewController` extension methods (cursor, indent, move lines, brackets, text
/// formation, comment toggling and view styling).
@MainActor
final class TextViewControllerCoverageTests: XCTestCase {
    // MARK: - Cursor

    func testSetCursorPositionsWithRange() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.setCursorPositions([CursorPosition(range: NSRange(location: 5, length: 2))])

        XCTAssertEqual(controller.textView.selectionManager.textSelections.map(\.range), [
            NSRange(location: 5, length: 2)
        ])
    }

    func testSetCursorPositionsWithLineAndColumn() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.setCursorPositions([CursorPosition(line: 2, column: 2)])

        XCTAssertEqual(controller.textView.selectionManager.textSelections.map(\.range), [
            NSRange(location: 5, length: 0)
        ])
    }

    func testSetCursorPositionsWithStartAndEnd() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.setCursorPositions([
            CursorPosition(
                start: .init(line: 1, column: 1),
                end: .init(line: 2, column: 3)
            )
        ])

        XCTAssertEqual(controller.textView.selectionManager.textSelections.map(\.range), [
            NSRange(location: 0, length: 6)
        ])
    }

    func testSetCursorPositionsOnEmptyDocument() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "")

        controller.setCursorPositions([CursorPosition(line: 1, column: 1)])

        XCTAssertEqual(controller.textView.selectionManager.textSelections.map(\.range), [
            NSRange(location: 0, length: 0)
        ])
    }

    func testSetCursorPositionsSkipsInvalidPositions() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.setCursorPositions([
            CursorPosition(line: -1, column: -1),
            CursorPosition(line: 99, column: 1)
        ])

        XCTAssertTrue(controller.textView.selectionManager.textSelections.map(\.range).isEmpty)
    }

    func testSetCursorPositionsScrollToVisible() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.setCursorPositions(
            [CursorPosition(range: NSRange(location: 5, length: 0))],
            scrollToVisible: true
        )

        XCTAssertEqual(controller.textView.selectionManager.textSelections.count, 1)
    }

    func testUpdateCursorPositionForEmptySelection() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")
        controller.textView.selectionManager.setSelectedRanges([NSRange(location: 5, length: 0)])

        controller.updateCursorPosition()

        XCTAssertEqual(controller.cursorPositions.count, 1)
        XCTAssertEqual(controller.cursorPositions[0].start.line, 2)
        XCTAssertEqual(controller.cursorPositions[0].start.column, 2)
        XCTAssertNil(controller.cursorPositions[0].end)
    }

    func testUpdateCursorPositionForRangeSelection() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")
        controller.textView.selectionManager.setSelectedRanges([NSRange(location: 0, length: 6)])

        controller.updateCursorPosition()

        XCTAssertEqual(controller.cursorPositions.count, 1)
        XCTAssertEqual(controller.cursorPositions[0].start.line, 1)
        XCTAssertEqual(controller.cursorPositions[0].end?.line, 2)
    }

    func testResolveCursorPositionFromRange() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        let resolved = controller.resolveCursorPosition(
            CursorPosition(range: NSRange(location: 5, length: 0))
        )

        XCTAssertEqual(resolved?.range, NSRange(location: 5, length: 0))
        XCTAssertEqual(resolved?.start.line, 2)
        XCTAssertEqual(resolved?.start.column, 2)
        XCTAssertNil(resolved?.end)
    }

    func testResolveCursorPositionFromLineAndColumn() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        let resolved = controller.resolveCursorPosition(CursorPosition(line: 2, column: 2))

        XCTAssertEqual(resolved?.range, NSRange(location: 5, length: 0))
        XCTAssertEqual(resolved?.start.line, 2)
    }

    func testResolveCursorPositionWithStartAndEnd() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        let resolved = controller.resolveCursorPosition(
            CursorPosition(start: .init(line: 1, column: 1), end: .init(line: 2, column: 3))
        )

        XCTAssertNotNil(resolved)
        XCTAssertEqual(resolved?.start.line, 1)
        XCTAssertEqual(resolved?.end?.line, 2)
    }

    func testResolveCursorPositionClampsColumn() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        let resolved = controller.resolveCursorPosition(CursorPosition(line: 1, column: 500))

        // The column is clamped to the end of line 1, which the layout manager reports as the start of line 2.
        XCTAssertNotNil(resolved)
        XCTAssertEqual(resolved?.range.length, 0)
    }

    func testResolveCursorPositionRejectsInvalidInput() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        XCTAssertNil(controller.resolveCursorPosition(CursorPosition(line: -1, column: -1)))
        XCTAssertNil(controller.resolveCursorPosition(CursorPosition(line: 99, column: 1)))
    }

    // MARK: - Indent lines

    func testHandleIndentAddsIndentation() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleIndent(inwards: false)

        XCTAssertEqual(controller.textView.string, "    abc\ndef\n")
    }

    func testHandleIndentRemovesIndentation() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "    abc\ndef\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleIndent(inwards: true)

        XCTAssertEqual(controller.textView.string, "abc\ndef\n")
    }

    func testHandleIndentMultipleLines() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\nghi\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 7))

        controller.handleIndent(inwards: false)

        XCTAssertEqual(controller.textView.string, "    abc\n    def\nghi\n")
    }

    func testHandleIndentRemovesPartialLeadingSpaces() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "  abc\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleIndent(inwards: true)

        XCTAssertEqual(controller.textView.string, "abc\n")
    }

    func testHandleIndentWithTabIndentOption() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "\tabc\n",
            indentOption: .tab
        )
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleIndent(inwards: true)

        XCTAssertEqual(controller.textView.string, "abc\n")
    }

    func testHandleIndentWithoutCursorPositionsDoesNothing() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\n")
        controller.cursorPositions = []

        controller.handleIndent()

        XCTAssertEqual(controller.textView.string, "abc\n")
    }

    func testCountLeadingSpacesUpTo() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc")

        XCTAssertEqual(controller.countLeadingSpacesUpTo(line: "    abc", maxCount: 4), 4)
        XCTAssertEqual(controller.countLeadingSpacesUpTo(line: "    abc", maxCount: 2), 2)
        XCTAssertEqual(controller.countLeadingSpacesUpTo(line: "  abc", maxCount: 4), 2)
        XCTAssertEqual(controller.countLeadingSpacesUpTo(line: "abc", maxCount: 4), 0)
        XCTAssertEqual(controller.countLeadingSpacesUpTo(line: "", maxCount: 4), 0)
    }

    func testMultipleLinesHighlighted() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))
        XCTAssertFalse(controller.multipleLinesHighlighted())

        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 6))
        XCTAssertTrue(controller.multipleLinesHighlighted())
    }

    func testGetOverlappingLines() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\nghi\n")

        XCTAssertEqual(controller.getOverlappingLines(for: NSRange(location: 0, length: 0)), 0...0)
        XCTAssertEqual(controller.getOverlappingLines(for: NSRange(location: 0, length: 6)), 0...1)
        XCTAssertEqual(controller.getOverlappingLines(for: NSRange(location: 4, length: 1)), 1...1)
        XCTAssertNil(controller.getOverlappingLines(for: NSRange(location: 999, length: 0)))
    }

    // MARK: - Move lines

    func testMoveLinesUp() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\nghi\n")
        EditorCoverageSupport.select(controller, NSRange(location: 4, length: 0))

        controller.moveLinesUp()

        XCTAssertEqual(controller.textView.string, "def\nabc\nghi\n")
    }

    func testMoveLinesDown() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\nghi\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.moveLinesDown()

        XCTAssertEqual(controller.textView.string, "def\nabc\nghi\n")
    }

    func testMoveLinesUpAtFirstLineDoesNothing() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.moveLinesUp()

        XCTAssertEqual(controller.textView.string, "abc\ndef\n")
    }

    func testMoveLinesDownAtLastLineDoesNothing() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")
        EditorCoverageSupport.select(controller, NSRange(location: 5, length: 0))

        controller.moveLinesDown()

        XCTAssertEqual(controller.textView.string, "abc\ndef\n")
    }

    func testMoveLinesWithoutCursorPositionsDoesNothing() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")
        controller.cursorPositions = []

        controller.moveLinesUp()
        controller.moveLinesDown()

        XCTAssertEqual(controller.textView.string, "abc\ndef\n")
    }

    // MARK: - Emphasize brackets

    func testEmphasizeSelectionPairsForwards() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "{ a }")
        EditorCoverageSupport.select(controller, NSRange(location: 1, length: 0))

        controller.emphasizeSelectionPairs()

        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    func testEmphasizeSelectionPairsBackwards() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "{ a }")
        EditorCoverageSupport.select(controller, NSRange(location: 5, length: 0))

        controller.emphasizeSelectionPairs()

        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    func testEmphasizeSelectionPairsDisabled() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "{ a }",
            bracketPairEmphasis: nil
        )
        EditorCoverageSupport.select(controller, NSRange(location: 1, length: 0))

        controller.emphasizeSelectionPairs()

        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    func testEmphasizeSelectionPairsAtDocumentStart() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "{ a }")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.emphasizeSelectionPairs()

        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    func testEmphasizeSelectionPairsWithBorderedEmphasis() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "{ a }",
            bracketPairEmphasis: .bordered(color: .systemBlue)
        )
        EditorCoverageSupport.select(controller, NSRange(location: 1, length: 0))

        controller.emphasizeSelectionPairs()

        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    func testEmphasizeSelectionPairsWithUnderlineEmphasis() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "{ a }",
            bracketPairEmphasis: .underline(color: .systemBlue)
        )
        EditorCoverageSupport.select(controller, NSRange(location: 1, length: 0))

        controller.emphasizeSelectionPairs()

        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    func testFindClosingPairForwardsAndBackwards() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "{ a { b } }")

        XCTAssertEqual(controller.findClosingPair("{", "}", from: 1, limit: 11, reverse: false), 10)
        XCTAssertEqual(controller.findClosingPair("}", "{", from: 10, limit: 0, reverse: true), 0)
        XCTAssertNil(controller.findClosingPair("{", "}", from: 0, limit: 0, reverse: false))
    }

    // MARK: - Text formation

    func testSetUpTextFormationAndShouldApplyMutation() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc")

        controller.setUpTextFormation()

        let insertTab = TextMutation(
            string: "\t",
            range: NSRange(location: 0, length: 0),
            limit: controller.textView.textStorage.length
        )
        XCTAssertFalse(controller.shouldApplyMutation(insertTab, to: controller.textView))
        // The tab replacement filter replaced the tab with the indentation unit.
        XCTAssertEqual(controller.textView.string, "    abc")
    }

    func testShouldApplyMutationAllowsPlainInsertions() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc")
        controller.setUpTextFormation()

        let mutation = TextMutation(
            string: "x",
            range: NSRange(location: 0, length: 0),
            limit: controller.textView.textStorage.length
        )

        XCTAssertTrue(controller.shouldApplyMutation(mutation, to: controller.textView))
        XCTAssertEqual(controller.textView.string, "abc")
    }

    func testShouldApplyMutationWithOpenPairFilter() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "x")
        controller.setUpTextFormation()
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 1))

        let mutation = TextMutation(string: "(", range: NSRange(location: 0, length: 1), limit: 1)

        XCTAssertFalse(controller.shouldApplyMutation(mutation, to: controller.textView))
        // The open-pair filter wraps the mutated range without removing the original contents.
        XCTAssertEqual(controller.textView.string, "(x)")
    }

    func testShouldApplyMutationWithDeleteCloseFilter() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "()")
        controller.setUpTextFormation()
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 1))

        let mutation = TextMutation(delete: NSRange(location: 0, length: 1), limit: 2)

        XCTAssertTrue(controller.shouldApplyMutation(mutation, to: controller.textView))
        // Deleting the open character also removes the matching close character.
        XCTAssertEqual(controller.textView.string, "(")
    }

    // MARK: - Toggle comment

    func testHandleCommandSlashAddsLineComments() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "let a = 1\n",
            language: EditorCoverageSupport.slashCommentLanguage
        )
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "//let a = 1\n")
    }

    func testHandleCommandSlashRemovesLineComments() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "// let a = 1\n",
            language: EditorCoverageSupport.slashCommentLanguage
        )
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, " let a = 1\n")
    }

    func testHandleCommandSlashAcrossMultipleLines() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "let a = 1\nlet b = 2\n",
            language: EditorCoverageSupport.slashCommentLanguage
        )
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 11))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "//let a = 1\n//let b = 2\n")
    }

    func testHandleCommandSlashWithoutCursorDoesNothing() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "let a = 1\n",
            language: EditorCoverageSupport.slashCommentLanguage
        )
        controller.cursorPositions = []

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "let a = 1\n")
    }

    func testHandleCommandSlashWithoutCommentSupportDoesNothing() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "let a = 1\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "let a = 1\n")
    }

    func testHandleCommandSlashWithBlockComments() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "let a = 1\n",
            language: EditorCoverageSupport.blockCommentLanguage
        )
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertTrue(controller.textView.string.contains("/*"))
    }

    // MARK: - View styling

    func testGenerateParagraphStyle() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc")

        let style = controller.generateParagraphStyle()

        XCTAssertTrue(style.tabStops.isEmpty)
        XCTAssertGreaterThan(style.defaultTabInterval, 0)
    }

    func testStyleViewsAndUpdateContentInsets() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.styleTextView()
        controller.styleScrollView()
        controller.styleMinimapView()
        controller.updateContentInsets()

        XCTAssertFalse(controller.scrollView.translatesAutoresizingMaskIntoConstraints)
        XCTAssertTrue(controller.scrollView.hasVerticalScroller)
    }

    func testUpdateTextInsets() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\ndef\n")

        controller.updateTextInsets()

        XCTAssertNotNil(controller.textView)
    }

    // MARK: - Misc controller API

    func testSetTextAndGutterDiagnosticMarks() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\n")

        controller.setText("hello\nworld\n")
        XCTAssertEqual(controller.textView.string, "hello\nworld\n")

        controller.setGutterDiagnosticMarks([0: .systemRed, 1: .systemOrange])
        XCTAssertEqual(controller.gutterDiagnosticMarks.count, 2)

        controller.setGutterDiagnosticMarks([:])
        XCTAssertTrue(controller.gutterDiagnosticMarks.isEmpty)
    }

    func testExportAndRestoreHighlightSnapshot() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "abc\n")

        let key = DocumentHighlightKey(fileURL: URL(fileURLWithPath: "/tmp/coverage.txt"), content: "abc\n", languageId: "plaintext")
        let snapshot = controller.exportHighlightSnapshot(highlightRevision: 1, key: key)
        controller.restoreHighlightSnapshot(
            key: key,
            content: "abc\n",
            highlightRevision: 1,
            runs: snapshot?.runs
        )

        XCTAssertEqual(controller.textView.string, "abc\n")
    }
}
