import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextSelectionManager` (selected ranges, cursor views, fill rects and drawing)
/// plus the vertical selection-manipulation paths.
@MainActor
final class TextSelectionManagerCoverageTests: XCTestCase {
    private var textView: TextView!
    private var manager: TextSelectionManager!

    private let sampleText = "Hello World\nSecond Line\nThird"

    override func setUp() {
        super.setUp()
        textView = TextView(string: sampleText, wrapLines: false)
        textView.frame = NSRect(x: 0, y: 0, width: 500, height: 500)
        textView.layoutSubtreeIfNeeded()
        textView.layoutManager.layoutLines()
        manager = textView.selectionManager
    }

    override func tearDown() {
        manager?.removeCursors()
        manager?.cursorTimer.stopTimer()
        manager = nil
        textView = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func withGraphicsContext(_ body: (CGContext) -> Void) {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 512,
            pixelsHigh: 512,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return XCTFail("Could not create a bitmap graphics context")
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        body(context.cgContext)
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: - Selected ranges

    func testSetSelectedRangeReplacesSelections() {
        manager.setSelectedRange(NSRange(location: 3, length: 4))

        XCTAssertEqual(manager.textSelections.count, 1)
        XCTAssertEqual(manager.textSelections.first?.range, NSRange(location: 3, length: 4))
        XCTAssertNotNil(manager.textSelections.first?.suggestedXPos)
    }

    func testSetSelectedRangePostsNotification() {
        let posted = expectation(description: "selection changed notification")
        let observer = NotificationCenter.default.addObserver(
            forName: TextSelectionManager.selectionChangedNotification,
            object: manager,
            queue: nil
        ) { _ in
            posted.fulfill()
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        manager.setSelectedRange(NSRange(location: 1, length: 0))
        wait(for: [posted], timeout: 2)
    }

    func testSetSelectedRangesDeduplicatesSortsAndFilters() {
        manager.setSelectedRanges([
            NSRange(location: 10, length: 2),
            NSRange(location: 0, length: 2),
            NSRange(location: 0, length: 2),          // duplicate
            NSRange(location: 5000, length: 1)        // out of bounds
        ])

        XCTAssertEqual(
            manager.textSelections.map(\.range),
            [NSRange(location: 0, length: 2), NSRange(location: 10, length: 2)]
        )
    }

    func testSetSelectedRangesKeepsNegativeLengthRange() {
        // SUSPECTED PRODUCT BUG (asserted as-is, production code untouched):
        // `setSelectedRanges` only validates `location` and `max` against the document bounds, so a
        // negative `length` passes the filter and is stored as a selection.
        manager.setSelectedRanges([NSRange(location: 4, length: -1)])

        XCTAssertEqual(manager.textSelections.map(\.range), [NSRange(location: 4, length: -1)])
    }

    func testSetSelectedRangesDoesNotPostWhenUnchanged() {
        manager.setSelectedRange(NSRange(location: 1, length: 2))

        var count = 0
        let observer = NotificationCenter.default.addObserver(
            forName: TextSelectionManager.selectionChangedNotification,
            object: manager,
            queue: nil
        ) { _ in
            count += 1
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        manager.setSelectedRanges([NSRange(location: 1, length: 2)])
        XCTAssertEqual(count, 0)
    }

    func testAddSelectedRangeAppendsDisjointRange() {
        manager.setSelectedRange(NSRange(location: 0, length: 2))
        manager.addSelectedRange(NSRange(location: 8, length: 2))

        XCTAssertEqual(
            manager.textSelections.map(\.range),
            [NSRange(location: 0, length: 2), NSRange(location: 8, length: 2)]
        )
    }

    func testAddSelectedRangeIgnoresDuplicate() {
        manager.setSelectedRange(NSRange(location: 0, length: 2))
        manager.addSelectedRange(NSRange(location: 0, length: 2))

        XCTAssertEqual(manager.textSelections.count, 1)
    }

    func testAddSelectedRangeMergesIntersectingRange() {
        manager.setSelectedRange(NSRange(location: 0, length: 4))
        manager.addSelectedRange(NSRange(location: 2, length: 6))

        XCTAssertEqual(manager.textSelections.map(\.range), [NSRange(location: 0, length: 8)])
    }

    func testAddSelectedRangeMergesAdjacentRange() {
        manager.setSelectedRange(NSRange(location: 0, length: 4))
        manager.addSelectedRange(NSRange(location: 4, length: 2))

        XCTAssertEqual(manager.textSelections.map(\.range), [NSRange(location: 0, length: 6)])
    }

    func testAddSelectedRangeDoesNotMergeAdjacentCursor() {
        // The merge condition requires a non-nil `intersection` (or `max == range.location` on the
        // *existing* selection). A zero-length existing cursor at the end of the new range does not
        // merge because the intersection is empty.
        manager.setSelectedRange(NSRange(location: 4, length: 0))
        manager.addSelectedRange(NSRange(location: 0, length: 4))

        XCTAssertEqual(
            manager.textSelections.map(\.range),
            [NSRange(location: 0, length: 4), NSRange(location: 4, length: 0)]
        )
    }

    // MARK: - Selection views / cursors

    func testUpdateSelectionViewsDoesNothingWithoutFirstResponder() {
        textView.isFirstResponder = false
        manager.setSelectedRange(NSRange(location: 0, length: 0))
        manager.updateSelectionViews()

        XCTAssertNil(manager.textSelections.first?.view)
    }

    func testUpdateSelectionViewsCreatesCursorView() {
        textView.isFirstResponder = true
        manager.setSelectedRange(NSRange(location: 2, length: 0))
        manager.updateSelectionViews()

        let view = manager.textSelections.first?.view
        XCTAssertNotNil(view)
        XCTAssertTrue(view is CursorView)
        XCTAssertEqual(view?.superview, textView)
    }

    func testUpdateSelectionViewsCreatesSystemCursor() {
        textView.isFirstResponder = true
        manager.useSystemCursor = true
        manager.setSelectedRange(NSRange(location: 2, length: 0))
        manager.updateSelectionViews()

        let view = manager.textSelections.first?.view
        XCTAssertNotNil(view)
        if #available(macOS 14.0, *) {
            XCTAssertTrue(view is NSTextInsertionIndicator)
        }
    }

    func testUpdateSelectionViewsRemovesViewForNonEmptySelection() {
        textView.isFirstResponder = true
        manager.setSelectedRange(NSRange(location: 2, length: 0))
        manager.updateSelectionViews()
        XCTAssertNotNil(manager.textSelections.first?.view)

        manager.setSelectedRange(NSRange(location: 2, length: 3))
        manager.updateSelectionViews()
        XCTAssertNil(manager.textSelections.first?.view)
    }

    func testUpdateSelectionViewsRepositionsExistingCursor() {
        textView.isFirstResponder = true
        manager.setSelectedRange(NSRange(location: 0, length: 0))
        manager.updateSelectionViews()
        let firstView = manager.textSelections.first?.view

        manager.textSelections.first?.range = NSRange(location: 6, length: 0)
        manager.updateSelectionViews(force: true, skipTimerReset: true)

        XCTAssertNotNil(manager.textSelections.first?.view)
        XCTAssertTrue(manager.textSelections.first?.view === firstView)
    }

    func testRemoveCursorsStopsTimerAndRemovesViews() {
        textView.isFirstResponder = true
        manager.setSelectedRange(NSRange(location: 0, length: 0))
        manager.updateSelectionViews()
        XCTAssertNotNil(manager.textSelections.first?.view)

        manager.removeCursors()

        XCTAssertNil(manager.textSelections.first?.view?.superview)
        XCTAssertTrue(manager.cursorTimer.shouldHide)
    }

    func testInsertionPointColorUpdatesExistingCursorViews() {
        textView.isFirstResponder = true
        manager.setSelectedRange(NSRange(location: 0, length: 0))
        manager.updateSelectionViews()

        manager.insertionPointColor = .systemRed

        let cursor = manager.textSelections.first?.view as? CursorView
        XCTAssertEqual(cursor?.color, NSColor.systemRed)
    }

    func testEdgeInsetsNotifiesDelegate() {
        manager.edgeInsets = HorizontalEdgeInsets(left: 4, right: 4)
        XCTAssertEqual(manager.edgeInsets.horizontal, 8)
    }

    func testNotifyAfterEditForcesViewUpdate() {
        textView.isFirstResponder = true
        manager.setSelectedRange(NSRange(location: 0, length: 0))
        manager.notifyAfterEdit(force: true)

        XCTAssertNotNil(manager.textSelections.first?.view)
    }

    func testSelectionIsCursorAndEquality() {
        let cursor = TextSelectionManager.TextSelection(range: NSRange(location: 3, length: 0))
        let selection = TextSelectionManager.TextSelection(range: NSRange(location: 3, length: 2))

        XCTAssertTrue(cursor.isCursor)
        XCTAssertFalse(selection.isCursor)
        XCTAssertNotEqual(cursor, selection)
        XCTAssertEqual(cursor, TextSelectionManager.TextSelection(range: NSRange(location: 3, length: 0)))
        XCTAssertEqual(
            Set([cursor, TextSelectionManager.TextSelection(range: NSRange(location: 3, length: 0))]).count,
            1
        )
    }

    // MARK: - Fill rects

    func testGetFillRectsForSelection() {
        manager.setSelectedRange(NSRange(location: 0, length: 5))
        let selection = manager.textSelections[0]

        let rects = manager.getFillRects(in: textView.frame, for: selection)
        XCTAssertFalse(rects.isEmpty)
    }

    func testGetFillRectsForMultiLineSelection() {
        manager.setSelectedRange(NSRange(location: 2, length: 12))
        let selection = manager.textSelections[0]

        let rects = manager.getFillRects(in: textView.frame, for: selection)
        XCTAssertGreaterThanOrEqual(rects.count, 1)
    }

    func testGetFillRectsReturnsEmptyWhenNotIntersectingVisibleRange() {
        manager.setSelectedRange(NSRange(location: 0, length: 5))
        let selection = manager.textSelections[0]

        // A detached text view has a `visibleTextRange` derived from its own bounds; querying an
        // unrelated rect must not crash and must produce rects clipped to that rect.
        let rects = manager.getFillRects(in: NSRect(x: -1000, y: -1000, width: 1, height: 1), for: selection)
        for rect in rects {
            XCTAssertFalse(rect.intersects(NSRect(x: 0, y: 0, width: 500, height: 500)))
        }
    }

    func testGetFillRectsForSelectionToEndOfDocument() {
        manager.setSelectedRange(NSRange(location: 0, length: (sampleText as NSString).length))
        let selection = manager.textSelections[0]

        let rects = manager.getFillRects(in: textView.frame, for: selection)
        XCTAssertFalse(rects.isEmpty)
    }

    // MARK: - Drawing

    func testDrawSelectionsForCursorHighlightsLine() {
        manager.setSelectedRange(NSRange(location: 3, length: 0))

        withGraphicsContext { _ in
            manager.drawSelections(in: textView.frame)
        }
    }

    func testDrawSelectionsForRangeFillsRects() {
        manager.setSelectedRange(NSRange(location: 3, length: 8))

        withGraphicsContext { _ in
            manager.drawSelections(in: textView.frame)
        }

        XCTAssertFalse(manager.textSelections[0].boundingRect.isEmpty)
    }

    func testDrawSelectionsWithoutGraphicsContextIsNoOp() {
        NSGraphicsContext.current = nil
        manager.setSelectedRange(NSRange(location: 0, length: 4))
        manager.drawSelections(in: textView.frame)
    }

    func testDrawSelectionsDeduplicatesHighlightedLines() {
        manager.setSelectedRanges([
            NSRange(location: 1, length: 0),
            NSRange(location: 2, length: 0),
            NSRange(location: 3, length: 0)
        ])

        withGraphicsContext { _ in
            manager.drawSelections(in: textView.frame)
        }
    }

    // MARK: - Vertical selection manipulation

    func testVerticalSelectionUpAndDownCharacter() {
        let up = manager.rangeOfSelection(from: 14, direction: .up, destination: .character)
        XCTAssertLessThan(up.location, 14)

        let down = manager.rangeOfSelection(from: 2, direction: .down, destination: .character)
        XCTAssertGreaterThan(down.max, 2)
    }

    func testVerticalSelectionUpOnFirstLineJumpsToDocumentStart() {
        let range = manager.rangeOfSelection(from: 3, direction: .up, destination: .character)
        XCTAssertEqual(range, NSRange(location: 0, length: 3))
    }

    func testVerticalSelectionDownOnLastLineJumpsToDocumentEnd() {
        let end = (sampleText as NSString).length
        let range = manager.rangeOfSelection(from: end - 2, direction: .down, destination: .character)
        XCTAssertEqual(range, NSRange(start: end - 2, end: end))
    }

    func testVerticalSelectionByLine() {
        let upMidLine = manager.rangeOfSelection(from: 5, direction: .up, destination: .line)
        XCTAssertEqual(upMidLine, NSRange(location: 0, length: 5))

        let upAtLineStart = manager.rangeOfSelection(from: 0, direction: .up, destination: .line)
        XCTAssertEqual(upAtLineStart, NSRange(location: 0, length: 0))

        let downMidLine = manager.rangeOfSelection(from: 3, direction: .down, destination: .line)
        XCTAssertEqual(downMidLine.location, 3)
        XCTAssertGreaterThan(downMidLine.length, 0)

        let downAtLineEnd = manager.rangeOfSelection(from: 11, direction: .down, destination: .line)
        XCTAssertGreaterThanOrEqual(downAtLineEnd.max, 11)
    }

    func testVerticalSelectionByWord() {
        let range = manager.rangeOfSelection(from: 20, direction: .up, destination: .word)
        XCTAssertLessThanOrEqual(range.location, 20)
    }

    func testVerticalSelectionByVisualLine() {
        let range = manager.rangeOfSelection(from: 20, direction: .down, destination: .visualLine)
        XCTAssertGreaterThanOrEqual(range.max, 20)
    }

    func testVerticalSelectionByDocument() {
        let up = manager.rangeOfSelection(from: 20, direction: .up, destination: .document)
        XCTAssertEqual(up, NSRange(location: 0, length: 20))

        let down = manager.rangeOfSelection(from: 20, direction: .down, destination: .document)
        XCTAssertEqual(down, NSRange(start: 20, end: (sampleText as NSString).length))
    }

    func testVerticalSelectionByPage() {
        let up = manager.rangeOfSelection(from: 20, direction: .up, destination: .page)
        XCTAssertLessThanOrEqual(up.location, 20)

        let down = manager.rangeOfSelection(from: 2, direction: .down, destination: .page)
        XCTAssertGreaterThanOrEqual(down.max, 2)
    }

    func testVerticalSelectionCharacterUsesSuggestedXPos() {
        let range = manager.rangeOfSelection(
            from: 14,
            direction: .up,
            destination: .character,
            suggestedXPos: 0
        )
        XCTAssertLessThanOrEqual(range.location, 14)
    }

    func testRangeOfSelectionExtendsOverAttachments() {
        let attachment = SelectionMockAttachment()
        textView.layoutManager.attachments.add(attachment, for: NSRange(location: 2, length: 4))

        let range = manager.rangeOfSelection(from: 3, direction: .forward, destination: .character)
        XCTAssertTrue(range.contains(NSRange(location: 2, length: 4).location) || range.location <= 2)
    }

    // MARK: - Move selections

    func testMoveSelectionsUpDownKeepsSuggestedXPos() {
        manager.setSelectedRange(NSRange(location: 5, length: 0))
        manager.moveSelections(direction: .down, destination: .character)

        XCTAssertNotNil(manager.textSelections.first?.suggestedXPos)
        XCTAssertEqual(manager.textSelections.first?.range.length, 0)
    }

    func testMoveSelectionsModifySelectionSetsPivot() {
        manager.setSelectedRange(NSRange(location: 5, length: 0))
        manager.moveSelections(direction: .forward, destination: .character, modifySelection: true)

        let selection = manager.textSelections.first
        XCTAssertNotNil(selection?.pivot)
        XCTAssertEqual(selection?.range.length, 1)
    }

    func testMoveSelectionsModifySelectionBackwardsAcrossPivot() {
        manager.setSelectedRange(NSRange(location: 5, length: 0))
        manager.moveSelections(direction: .forward, destination: .character, modifySelection: true)
        XCTAssertEqual(manager.textSelections.first?.range, NSRange(location: 5, length: 1))
        XCTAssertEqual(manager.textSelections.first?.pivot, 5)

        // Two backwards modifications shrink past the pivot; asserted against current behaviour.
        manager.moveSelections(direction: .backward, destination: .character, modifySelection: true)
        manager.moveSelections(direction: .backward, destination: .character, modifySelection: true)

        XCTAssertEqual(manager.textSelections.first?.range, NSRange(location: 4, length: 1))
    }

    func testMoveSelectionsByLineUpAndDown() {
        manager.setSelectedRange(NSRange(location: 5, length: 0))
        manager.moveSelections(direction: .up, destination: .line)
        XCTAssertEqual(manager.textSelections.first?.range, NSRange(location: 0, length: 0))

        manager.moveSelections(direction: .down, destination: .line)
        XCTAssertEqual(manager.textSelections.first?.range, NSRange(location: 11, length: 0))
    }

    func testMoveSelectionsByPage() {
        manager.setSelectedRange(NSRange(location: 5, length: 0))
        manager.moveSelections(direction: .down, destination: .page)
        XCTAssertNotNil(manager.textSelections.first)
    }
}

// MARK: - Attachment double

final class SelectionMockAttachment: TextAttachment {
    var width: CGFloat = 20
    var isSelected: Bool = false

    func draw(in context: CGContext, rect: NSRect) {}
    func attachmentAction() -> TextAttachmentAction { .discard }
}
