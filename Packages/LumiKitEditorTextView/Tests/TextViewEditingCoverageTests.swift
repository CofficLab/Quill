import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for the editing/selection command surface of `TextView`:
/// `TextView+Move`, `TextView+Select`, `TextView+ColumnSelection`, `TextView+Insert`,
/// `TextView+Delete`, `TextView+NSTextInput` and `TextView+KeyDown`.
@MainActor
final class TextViewEditingCoverageTests: XCTestCase {
    private var textView: TextView!
    private let sampleText = "Hello World\nSecond Line\nThird"

    override func setUp() {
        super.setUp()
        textView = TextView(string: sampleText, wrapLines: false)
        textView.frame = NSRect(x: 0, y: 0, width: 500, height: 500)
        textView.layoutSubtreeIfNeeded()
        textView.layoutManager.layoutLines()
    }

    override func tearDown() {
        textView?.selectionManager.removeCursors()
        textView?.selectionManager.cursorTimer.stopTimer()
        textView?.disableMouseAutoscrollTimer()
        textView = nil
        super.tearDown()
    }

    private var ranges: [NSRange] {
        textView.selectionManager.textSelections.map(\.range)
    }

    private func setCursor(_ location: Int) {
        textView.selectionManager.setSelectedRange(NSRange(location: location, length: 0))
    }

    // MARK: - TextView+Move

    func testMoveLeftAndRight() {
        setCursor(5)
        textView.moveLeft(nil)
        XCTAssertEqual(ranges, [NSRange(location: 4, length: 0)])

        textView.moveRight(nil)
        XCTAssertEqual(ranges, [NSRange(location: 5, length: 0)])
    }

    func testMoveLeftAndModifySelection() {
        setCursor(5)
        textView.moveLeftAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 4, length: 1)])
    }

    func testMoveRightAndModifySelection() {
        setCursor(5)
        textView.moveRightAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 5, length: 1)])
    }

    func testMoveUpAndDown() {
        setCursor(13) // "Second Line", second column
        textView.moveUp(nil)
        XCTAssertEqual(ranges.first?.location, 1)

        textView.moveDown(nil)
        XCTAssertEqual(ranges.first?.location, 13)
    }

    func testMoveUpAndModifySelection() {
        setCursor(13)
        textView.moveUpAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 1, length: 12)])
    }

    func testMoveDownAndModifySelection() {
        setCursor(0)
        textView.moveDownAndModifySelection(nil)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testMoveWordLeftAndRight() {
        setCursor(10)
        textView.moveWordLeft(nil)
        XCTAssertLessThan(ranges.first?.location ?? 0, 10)

        textView.moveWordRight(nil)
        XCTAssertEqual(ranges.first?.location, 11)
    }

    func testMoveWordLeftAndModifySelection() {
        setCursor(10)
        textView.moveWordLeftAndModifySelection(nil)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testMoveWordRightAndModifySelection() {
        setCursor(0)
        textView.moveWordRightAndModifySelection(nil)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testMoveToLeftEndOfLine() {
        setCursor(8)
        textView.moveToLeftEndOfLine(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMoveToLeftEndOfLineAndModifySelection() {
        setCursor(8)
        textView.moveToLeftEndOfLineAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 8)])
    }

    func testMoveToRightEndOfLine() {
        setCursor(3)
        textView.moveToRightEndOfLine(nil)
        XCTAssertEqual(ranges, [NSRange(location: 11, length: 0)])
    }

    func testMoveToRightEndOfLineAndModifySelection() {
        setCursor(3)
        textView.moveToRightEndOfLineAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 3, length: 8)])
    }

    func testMoveToBeginningOfParagraph() {
        setCursor(15)
        textView.moveToBeginningOfParagraph(nil)
        XCTAssertEqual(ranges, [NSRange(location: 12, length: 0)])
    }

    func testMoveToBeginningOfParagraphAndModifySelection() {
        setCursor(15)
        textView.moveToBeginningOfParagraphAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 12, length: 3)])
    }

    func testMoveToEndOfParagraph() {
        setCursor(13)
        textView.moveToEndOfParagraph(nil)
        XCTAssertEqual(ranges, [NSRange(location: 23, length: 0)])
    }

    func testMoveToEndOfParagraphAndModifySelection() {
        setCursor(13)
        textView.moveToEndOfParagraphAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 13, length: 10)])
    }

    func testMoveToBeginningOfDocument() {
        setCursor(20)
        textView.moveToBeginningOfDocument(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMoveToBeginningOfDocumentAndModifySelection() {
        setCursor(20)
        textView.moveToBeginningOfDocumentAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 20)])
    }

    func testMoveToEndOfDocument() {
        setCursor(0)
        textView.moveToEndOfDocument(nil)
        XCTAssertEqual(ranges, [NSRange(location: sampleText.count, length: 0)])
    }

    func testMoveToEndOfDocumentAndModifySelection() {
        setCursor(0)
        textView.moveToEndOfDocumentAndModifySelection(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: sampleText.count)])
    }

    func testPageUpAndDownWithoutScrollView() {
        setCursor(13)
        textView.pageUp(nil)
        textView.pageDown(nil)
        // No enclosing scroll view, so both are no-ops.
        XCTAssertEqual(ranges, [NSRange(location: 13, length: 0)])
    }

    func testPageUpAndModifySelection() {
        setCursor(13)
        textView.pageUpAndModifySelection(nil)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testPageDownAndModifySelection() {
        setCursor(0)
        textView.pageDownAndModifySelection(nil)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    // MARK: - TextView+Select

    func testSelectAll() {
        setCursor(0)
        textView.selectAll(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: sampleText.count)])
    }

    func testSelectLine() {
        setCursor(13)
        textView.selectLine(nil)
        XCTAssertEqual(ranges, [NSRange(location: 12, length: 12)])
    }

    func testSelectWord() {
        setCursor(2)
        textView.selectWord(nil)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 5)])
    }

    func testSelectWordIgnoresNonEmptySelections() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 5))
        textView.selectWord(nil)
        XCTAssertEqual(ranges, [])
    }

    func testFindWordBoundaryForIdentifier() {
        XCTAssertEqual(textView.findWordBoundary(at: 1), NSRange(location: 0, length: 5))
    }

    func testFindWordBoundaryForWhitespace() {
        XCTAssertEqual(textView.findWordBoundary(at: 5), NSRange(location: 5, length: 1))
    }

    func testFindWordBoundaryForNewline() {
        XCTAssertEqual(textView.findWordBoundary(at: 11), NSRange(location: 11, length: 1))
    }

    func testFindWordBoundaryForPunctuation() {
        textView.string = "a.b"
        textView.layoutManager.layoutLines()
        XCTAssertEqual(textView.findWordBoundary(at: 1), NSRange(location: 1, length: 1))
    }

    func testFindWordBoundaryForUnknownCharacter() {
        textView.string = "a\u{1F600}b"
        textView.layoutManager.layoutLines()
        // The emoji is not in any of the tested character sets.
        XCTAssertEqual(textView.findWordBoundary(at: 1), NSRange(location: 1, length: 0))
    }

    func testFindWordBoundaryOutOfBounds() {
        XCTAssertEqual(textView.findWordBoundary(at: -1), NSRange(location: -1, length: 0))
        XCTAssertEqual(textView.findWordBoundary(at: 10_000), NSRange(location: 10_000, length: 0))
    }

    func testFindLineBoundary() {
        XCTAssertEqual(textView.findLineBoundary(at: 13), NSRange(location: 12, length: 12))
    }

    func testFindLineBoundaryOutOfBounds() {
        XCTAssertEqual(textView.findLineBoundary(at: 10_000), NSRange(location: 10_000, length: 0))
    }

    // MARK: - TextView+ColumnSelection

    func testSelectColumnsProducesRangesOnEachLine() {
        textView.selectColumns(betweenPointA: CGPoint(x: 0, y: 0), pointB: CGPoint(x: 30, y: 60))
        XCTAssertFalse(textView.selectionManager.textSelections.isEmpty)
    }

    func testSelectColumnsWithReversedPointsMatchesForwardPoints() {
        textView.selectColumns(betweenPointA: CGPoint(x: 0, y: 0), pointB: CGPoint(x: 30, y: 60))
        let forward = ranges

        textView.selectColumns(betweenPointA: CGPoint(x: 30, y: 60), pointB: CGPoint(x: 0, y: 0))
        XCTAssertEqual(ranges, forward)
    }

    func testSelectColumnsWithZeroWidthProducesCursors() {
        textView.selectColumns(betweenPointA: CGPoint(x: 10, y: 0), pointB: CGPoint(x: 10, y: 60))
        XCTAssertFalse(textView.selectionManager.textSelections.isEmpty)
        XCTAssertTrue(textView.selectionManager.textSelections.allSatisfy { $0.range.isEmpty })
    }

    // MARK: - TextView+Insert

    func testInsertNewline() {
        setCursor(5)
        textView.insertNewline(nil)
        XCTAssertEqual(textView.string, "Hello\n World\nSecond Line\nThird")
    }

    func testInsertNewlineWithAttachmentSelectionTriggersAction() {
        let attachment = CoverageMockAttachment(width: 20, action: .discard)
        let range = NSRange(location: 2, length: 1)
        textView.layoutManager.attachments.add(attachment, for: range)
        textView.layoutManager.layoutLines(in: textView.frame)

        textView.selectionManager.setSelectedRange(range)
        // Selecting the attachment invalidates its layout, so lay out again before reading content runs.
        textView.layoutManager.layoutLines(in: textView.frame)
        textView.insertNewline(nil)

        // `.discard` only removes the attachment from the manager, the text itself is untouched.
        XCTAssertEqual(textView.string, sampleText)
        XCTAssertTrue(textView.layoutManager.attachments.getAttachmentsStartingIn(range).isEmpty)
        XCTAssertEqual(ranges, [NSRange(location: range.location, length: 0)])
    }

    func testInsertTab() {
        setCursor(0)
        textView.insertTab(nil)
        XCTAssertEqual(textView.string, "\t" + sampleText)
    }

    func testYankInsertsKillRingContents() {
        KillRing.shared.kill(strings: ["ABC"])
        setCursor(0)
        textView.yank(nil)
        XCTAssertEqual(textView.string, "ABC" + sampleText)
    }

    func testYankAndSelectInsertsKillRingContents() {
        KillRing.shared.kill(strings: ["XYZ"])
        setCursor(0)
        textView.yankAndSelect(nil)
        XCTAssertEqual(textView.string, "XYZ" + sampleText)
    }

    func testYankWithMultipleCursorsJoinsRemainingStrings() {
        KillRing.shared.kill(strings: ["one", "two", "three"])
        textView.selectionManager.setSelectedRanges([
            NSRange(location: 0, length: 0),
            NSRange(location: 5, length: 0)
        ])
        textView.yank(nil)
        XCTAssertTrue(textView.string.contains("two\nthree"))
    }

    func testYankWithNoSelectionsDoesNothing() {
        KillRing.shared.kill(strings: ["ABC"])
        textView.selectionManager.setSelectedRanges([])
        textView.yank(nil)
        XCTAssertEqual(textView.string, sampleText)
    }

    // MARK: - TextView+Delete

    func testDeleteBackward() {
        setCursor(5)
        textView.deleteBackward(nil)
        XCTAssertEqual(textView.string, "Hell World\nSecond Line\nThird")
    }

    func testDeleteBackwardByDecomposingPreviousCharacter() {
        setCursor(5)
        textView.deleteBackwardByDecomposingPreviousCharacter(nil)
        XCTAssertEqual(textView.string, "Hell World\nSecond Line\nThird")
    }

    func testDeleteForward() {
        setCursor(0)
        textView.deleteForward(nil)
        XCTAssertEqual(textView.string, "ello World\nSecond Line\nThird")
    }

    func testDeleteWordBackward() {
        setCursor(11)
        textView.deleteWordBackward(nil)
        XCTAssertEqual(textView.string, "Hello \nSecond Line\nThird")
    }

    func testDeleteWordForward() {
        setCursor(0)
        textView.deleteWordForward(nil)
        XCTAssertEqual(textView.string, " World\nSecond Line\nThird")
    }

    func testDeleteToBeginningOfLine() {
        setCursor(8)
        textView.deleteToBeginningOfLine(nil)
        XCTAssertEqual(textView.string, "rld\nSecond Line\nThird")
    }

    func testDeleteToEndOfLine() {
        setCursor(3)
        textView.deleteToEndOfLine(nil)
        XCTAssertEqual(textView.string, "Hel\nSecond Line\nThird")
    }

    func testDeleteToBeginningOfParagraph() {
        setCursor(15)
        textView.deleteToBeginningOfParagraph(nil)
        XCTAssertEqual(textView.string, "Hello World\nond Line\nThird")
    }

    func testDeleteToEndOfParagraph() {
        setCursor(13)
        textView.deleteToEndOfParagraph(nil)
        XCTAssertEqual(textView.string, "Hello World\nS\nThird")
    }

    func testDeleteSkipsNonEmptySelections() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 5))
        textView.deleteBackward(nil)
        XCTAssertEqual(textView.string, " World\nSecond Line\nThird")
    }

    func testDeleteAtDocumentStartDoesNothing() {
        setCursor(0)
        textView.deleteBackward(nil)
        XCTAssertEqual(textView.string, sampleText)
    }

    // MARK: - TextView+NSTextInput

    func testInsertTextWithString() {
        setCursor(0)
        textView.insertText("AB", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(textView.string, "AB" + sampleText)
    }

    func testInsertTextWithNSString() {
        setCursor(0)
        textView.insertText(NSString(string: "AB"), replacementRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(textView.string, "AB" + sampleText)
    }

    func testInsertTextWithAttributedString() {
        setCursor(0)
        textView.insertText(
            NSAttributedString(string: "AB"),
            replacementRange: NSRange(location: 0, length: 0)
        )
        XCTAssertEqual(textView.string, "AB" + sampleText)
    }

    func testInsertTextWithExplicitReplacementRange() {
        textView.insertText("XY", replacementRange: NSRange(location: 0, length: 5))
        XCTAssertEqual(textView.string, "XY World\nSecond Line\nThird")
    }

    func testInsertTextIsIgnoredWhenNotEditable() {
        textView.isEditable = false
        setCursor(0)
        textView.insertText("AB", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(textView.string, sampleText)
        textView.isEditable = true
    }

    func testInsertTextWithoutReplacementRangeUsesSelections() {
        setCursor(0)
        textView.insertText("AB")
        XCTAssertEqual(textView.string, "AB" + sampleText)
    }

    func testMarkedTextLifecycle() {
        setCursor(0)
        textView.setMarkedText(
            "あ",
            selectedRange: NSRange(location: 0, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        XCTAssertTrue(textView.hasMarkedText())
        XCTAssertEqual(textView.markedRange(), NSRange(location: 0, length: 1))
        XCTAssertEqual(textView.string, "あ" + sampleText)

        textView.setMarkedText(
            "あい",
            selectedRange: NSRange(location: 0, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        XCTAssertEqual(textView.markedRange(), NSRange(location: 0, length: 2))

        textView.unmarkText()
        XCTAssertFalse(textView.hasMarkedText())
        XCTAssertEqual(textView.markedRange(), NSRange(location: NSNotFound, length: 0))
        XCTAssertEqual(textView.string, sampleText)
    }

    func testSetMarkedTextIsIgnoredWhenNotEditable() {
        textView.isEditable = false
        setCursor(0)
        textView.setMarkedText(
            "あ",
            selectedRange: NSRange(location: 0, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        XCTAssertFalse(textView.hasMarkedText())
        XCTAssertEqual(textView.string, sampleText)
        textView.isEditable = true
    }

    func testUnmarkTextWithNoMarkedTextIsNoOp() {
        textView.unmarkText()
        XCTAssertEqual(textView.string, sampleText)
    }

    func testUnmarkTextIfNeededRemovesMarkedTextWhenSelectionLeaves() {
        setCursor(0)
        textView.setMarkedText(
            "あ",
            selectedRange: NSRange(location: 0, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        XCTAssertTrue(textView.hasMarkedText())

        textView.selectionManager.setSelectedRange(NSRange(location: 5, length: 0))
        textView.unmarkTextIfNeeded()
        XCTAssertFalse(textView.hasMarkedText())
    }

    func testUnmarkTextIfNeededWithoutMarkedText() {
        setCursor(0)
        textView.unmarkTextIfNeeded()
        XCTAssertFalse(textView.hasMarkedText())
    }

    func testSelectedRange() {
        textView.selectionManager.setSelectedRange(NSRange(location: 2, length: 3))
        XCTAssertEqual(textView.selectedRange(), NSRange(location: 2, length: 3))
    }

    func testSelectedRangeWithNoSelections() {
        textView.selectionManager.setSelectedRanges([])
        XCTAssertEqual(textView.selectedRange(), NSRange(location: NSNotFound, length: 0))
    }

    func testValidAttributesForMarkedText() {
        let attributes = textView.validAttributesForMarkedText()
        XCTAssertTrue(attributes.contains(.underlineStyle))
        XCTAssertTrue(attributes.contains(.font))
        XCTAssertEqual(attributes.count, 5)
    }

    func testAttributedSubstringForProposedRange() {
        var actual = NSRange(location: NSNotFound, length: 0)
        let substring = textView.attributedSubstring(
            forProposedRange: NSRange(location: 0, length: 5),
            actualRange: &actual
        )
        XCTAssertEqual(substring?.string, "Hello")
        XCTAssertEqual(actual, NSRange(location: 0, length: 5))
    }

    func testAttributedSubstringClampsOutOfBoundsRange() {
        var actual = NSRange(location: NSNotFound, length: 0)
        let substring = textView.attributedSubstring(
            forProposedRange: NSRange(location: 0, length: 5_000),
            actualRange: &actual
        )
        XCTAssertEqual(substring?.string, sampleText)
        XCTAssertEqual(actual.length, sampleText.count)
    }

    func testAttributedString() {
        XCTAssertEqual(textView.attributedString().string, sampleText)
    }

    func testFirstRectForCharacterRangeWithoutWindow() {
        var actual = NSRange(location: NSNotFound, length: 0)
        let rect = textView.firstRect(forCharacterRange: NSRange(location: 0, length: 1), actualRange: &actual)
        XCTAssertEqual(rect, .zero)
    }

    func testCharacterIndexForPointWithoutWindow() {
        XCTAssertEqual(textView.characterIndex(for: NSPoint(x: 10, y: 10)), NSNotFound)
    }

    func testFractionOfDistanceThroughGlyph() {
        let fraction = textView.fractionOfDistanceThroughGlyph(for: NSPoint(x: 10, y: 5))
        XCTAssertGreaterThanOrEqual(fraction, 0)
    }

    func testFractionOfDistanceThroughGlyphOutsideDocument() {
        XCTAssertEqual(textView.fractionOfDistanceThroughGlyph(for: NSPoint(x: -10_000, y: -10_000)), 0)
    }

    func testBaselineDeltaForCharacter() {
        XCTAssertGreaterThan(textView.baselineDeltaForCharacter(at: 0), 0)
    }

    func testBaselineDeltaForOutOfBoundsCharacter() {
        XCTAssertEqual(textView.baselineDeltaForCharacter(at: 10_000), 0)
    }

    // MARK: - TextView+KeyDown

    func testPerformKeyEquivalentIsIgnoredWhenNotEditable() {
        textView.isEditable = false
        let event = CoverageEventFactory.key(keyCode: 116) // kVK_PageUp
        XCTAssertFalse(textView.performKeyEquivalent(with: event!))
        textView.isEditable = true
    }

    func testPerformKeyEquivalentPageUp() {
        let event = CoverageEventFactory.key(keyCode: 116) // kVK_PageUp
        XCTAssertTrue(textView.performKeyEquivalent(with: event!))
    }

    func testPerformKeyEquivalentPageDown() {
        let event = CoverageEventFactory.key(keyCode: 121) // kVK_PageDown
        XCTAssertTrue(textView.performKeyEquivalent(with: event!))
    }

    func testPerformKeyEquivalentPageUpWithShift() {
        let event = CoverageEventFactory.key(keyCode: 116, modifierFlags: [.shift])
        XCTAssertFalse(textView.performKeyEquivalent(with: event!))
    }

    func testPerformKeyEquivalentPageDownWithShift() {
        let event = CoverageEventFactory.key(keyCode: 121, modifierFlags: [.shift])
        XCTAssertFalse(textView.performKeyEquivalent(with: event!))
    }

    func testPerformKeyEquivalentOtherKey() {
        let event = CoverageEventFactory.key(keyCode: 0x00, characters: "a")
        XCTAssertFalse(textView.performKeyEquivalent(with: event!))
    }

    func testFlagsChangedTogglesOptionPressed() {
        let optionDown = CoverageEventFactory.key(type: .flagsChanged, modifierFlags: [.option])
        textView.flagsChanged(with: optionDown!)
        XCTAssertTrue(textView.isOptionPressed)

        let optionUp = CoverageEventFactory.key(type: .flagsChanged, modifierFlags: [])
        textView.flagsChanged(with: optionUp!)
        XCTAssertFalse(textView.isOptionPressed)
    }

    func testFlagsChangedWithoutChangeDoesNotResetCursorRects() {
        let optionUp = CoverageEventFactory.key(type: .flagsChanged, modifierFlags: [])
        textView.flagsChanged(with: optionUp!)
        XCTAssertFalse(textView.isOptionPressed)
        textView.flagsChanged(with: optionUp!)
        XCTAssertFalse(textView.isOptionPressed)
    }
}
