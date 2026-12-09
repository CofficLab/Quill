import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextView+Mouse.swift`.
///
/// Mouse events are constructed deterministically with `NSEvent.mouseEvent(with:...)`, and the
/// window-space location is derived from a view-space point so that the resulting offsets are
/// predictable without a real window.
@MainActor
final class TextViewMouseCoverageTests: XCTestCase {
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
        textView?.disableMouseAutoscrollTimer()
        textView?.selectionManager.removeCursors()
        textView?.selectionManager.cursorTimer.stopTimer()
        textView = nil
        super.tearDown()
    }

    private var ranges: [NSRange] {
        textView.selectionManager.textSelections.map(\.range)
    }

    /// The text view is flipped and windowless, so `convert(_:from: nil)` mirrors `y` around the
    /// bounds height. This inverts that mapping so a view point can be handed to an `NSEvent`.
    private func windowPoint(forViewPoint point: NSPoint) -> NSPoint {
        NSPoint(x: point.x, y: textView.bounds.height - point.y)
    }

    private func mouseEvent(
        viewPoint: NSPoint,
        type: NSEvent.EventType = .leftMouseDown,
        modifierFlags: NSEvent.ModifierFlags = [],
        clickCount: Int = 1
    ) -> NSEvent {
        let event = CoverageEventFactory.mouse(
            type: type,
            location: windowPoint(forViewPoint: viewPoint),
            modifierFlags: modifierFlags,
            clickCount: clickCount
        )!
        XCTAssertEqual(textView.convert(event.locationInWindow, from: nil), viewPoint)
        return event
    }

    /// A view point that resolves to the given document offset.
    private func viewPoint(forOffset offset: Int) -> NSPoint {
        guard let rect = textView.layoutManager.rectForOffset(offset) else {
            return NSPoint(x: 1, y: 1)
        }
        let candidates = [rect.minX, rect.midX, rect.maxX - 0.1, rect.minX + 0.1]
        for x in candidates {
            let point = NSPoint(x: x, y: rect.midY)
            if textView.layoutManager.textOffsetAtPoint(point) == offset {
                return point
            }
        }
        return NSPoint(x: rect.minX, y: rect.midY)
    }

    private func resolvedOffset(forViewPoint point: NSPoint) -> Int {
        textView.layoutManager.textOffsetAtPoint(point) ?? 0
    }

    // MARK: - mouseDown

    func testSingleClickSetsCursor() {
        let offset = 3
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: offset)))
        XCTAssertEqual(ranges.count, 1)
        XCTAssertEqual(ranges.first?.length, 0)
        XCTAssertEqual(textView.cursorSelectionMode, .character)
    }

    func testSingleClickWithControlShiftAddsCursor() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 5),
            modifierFlags: [.control, .shift]
        ))
        XCTAssertEqual(ranges.count, 2)
    }

    func testSingleClickWithShiftExtendsSelection() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 5),
            modifierFlags: [.shift]
        ))
        XCTAssertEqual(ranges.count, 1)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testShiftClickTrimsSelectionFromNearestEdge() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 10))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            modifierFlags: [.shift]
        ))
        XCTAssertEqual(ranges.first?.location, 2)
    }

    func testShiftClickTrimsSelectionFromFarEdge() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 10))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 9),
            modifierFlags: [.shift]
        ))
        XCTAssertEqual(ranges.first, NSRange(location: 0, length: 9))
    }

    func testShiftClickWithNoSelectionsDoesNothing() {
        textView.selectionManager.setSelectedRanges([])
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 5),
            modifierFlags: [.shift]
        ))
        XCTAssertEqual(ranges, [])
    }

    func testSingleClickWhenNotEditableFallsBackToSuper() {
        textView.isEditable = false
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 5)))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
        textView.isEditable = true
    }

    func testDoubleClickSelectsWord() {
        textView.selectionManager.setSelectedRange(NSRange(location: 2, length: 0))
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 2), clickCount: 2))
        XCTAssertEqual(textView.cursorSelectionMode, .word)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 5)])
    }

    func testDoubleClickWithShiftFallsBackToSuper() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            modifierFlags: [.shift],
            clickCount: 2
        ))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testTripleClickSelectsLine() {
        textView.selectionManager.setSelectedRange(NSRange(location: 2, length: 0))
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 2), clickCount: 3))
        XCTAssertEqual(textView.cursorSelectionMode, .line)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 12)])
    }

    func testTripleClickWithShiftFallsBackToSuper() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            modifierFlags: [.shift],
            clickCount: 3
        ))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMouseDownWithMoreThanThreeClicksDoesNothing() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 2), clickCount: 4))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMouseDownWithNonLeftButtonFallsBackToSuper() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            type: .rightMouseDown
        ))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMouseDownWhenNotSelectableFallsBackToSuper() {
        textView.isSelectable = false
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 2)))
        XCTAssertTrue(ranges.isEmpty)
        textView.isSelectable = true
    }

    func testMouseDownOutsideDocumentFallsBackToSuper() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.mouseDown(with: mouseEvent(viewPoint: NSPoint(x: -10_000, y: -10_000)))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMouseDownStartsAutoscrollTimer() {
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 2)))
        XCTAssertNotNil(textView.mouseDragTimer)
        textView.disableMouseAutoscrollTimer()
        XCTAssertNil(textView.mouseDragTimer)
    }

    // MARK: - Attachment clicks

    private func installAttachment(at range: NSRange, action: TextAttachmentAction) -> CoverageMockAttachment {
        let attachment = CoverageMockAttachment(width: 20, action: action)
        textView.layoutManager.attachments.add(attachment, for: range)
        textView.layoutManager.layoutLines(in: textView.frame)
        return attachment
    }

    func testSingleClickOnAttachmentSelectsIt() {
        let range = NSRange(location: 2, length: 1)
        _ = installAttachment(at: range, action: .none)
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: range.location)))
        XCTAssertEqual(ranges, [range])
    }

    func testDoubleClickOnAttachmentPerformsAction() {
        let range = NSRange(location: 2, length: 1)
        _ = installAttachment(at: range, action: .replace(text: "XY"))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: range.location),
            clickCount: 2
        ))
        XCTAssertEqual(textView.string, "HeXYlo World\nSecond Line\nThird")
    }

    func testTripleClickOnAttachmentFallsThroughToLineSelection() {
        let range = NSRange(location: 2, length: 1)
        _ = installAttachment(at: range, action: .none)
        textView.selectionManager.setSelectedRange(NSRange(location: range.location, length: 0))
        textView.mouseDown(with: mouseEvent(
            viewPoint: viewPoint(forOffset: range.location),
            clickCount: 3
        ))
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 12)])
    }

    // MARK: - performAttachmentAction

    func testPerformAttachmentActionNone() {
        let range = NSRange(location: 2, length: 1)
        let attachment = installAttachment(at: range, action: .none)
        textView.performAttachmentAction(attachment: AnyTextAttachment(range: range, attachment: attachment))
        XCTAssertEqual(textView.string, sampleText)
    }

    func testPerformAttachmentActionDiscard() {
        let range = NSRange(location: 2, length: 1)
        let attachment = installAttachment(at: range, action: .discard)
        textView.performAttachmentAction(attachment: AnyTextAttachment(range: range, attachment: attachment))
        XCTAssertEqual(textView.string, sampleText)
        XCTAssertTrue(textView.layoutManager.attachments.getAttachmentsStartingIn(range).isEmpty)
    }

    func testPerformAttachmentActionReplace() {
        let range = NSRange(location: 2, length: 1)
        let attachment = installAttachment(at: range, action: .replace(text: "ZZ"))
        textView.performAttachmentAction(attachment: AnyTextAttachment(range: range, attachment: attachment))
        XCTAssertEqual(textView.string, "HeZZlo World\nSecond Line\nThird")
    }

    // MARK: - mouseUp

    func testMouseUpClearsDragAnchorAndTimer() {
        textView.mouseDown(with: mouseEvent(viewPoint: viewPoint(forOffset: 2)))
        textView.mouseDragAnchor = NSPoint(x: 5, y: 5)
        textView.mouseUp(with: mouseEvent(viewPoint: viewPoint(forOffset: 2), type: .leftMouseUp))
        XCTAssertNil(textView.mouseDragAnchor)
        XCTAssertNil(textView.mouseDragTimer)
    }

    // MARK: - mouseDragged

    func testMouseDraggedFirstEventOnlyRecordsAnchor() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        let point = viewPoint(forOffset: 2)
        textView.mouseDragged(with: mouseEvent(viewPoint: point, type: .leftMouseDragged))
        XCTAssertNotNil(textView.mouseDragAnchor)
        XCTAssertEqual(ranges, [NSRange(location: 0, length: 0)])
    }

    func testMouseDraggedExtendsCharacterSelection() {
        textView.cursorSelectionMode = .character
        let start = viewPoint(forOffset: 1)
        textView.mouseDragged(with: mouseEvent(viewPoint: start, type: .leftMouseDragged))
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 6),
            type: .leftMouseDragged
        ))
        XCTAssertEqual(ranges.count, 1)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testMouseDraggedExtendsWordSelection() {
        textView.cursorSelectionMode = .word
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 1),
            type: .leftMouseDragged
        ))
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 8),
            type: .leftMouseDragged
        ))
        XCTAssertEqual(ranges.count, 1)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testMouseDraggedExtendsLineSelection() {
        textView.cursorSelectionMode = .line
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 1),
            type: .leftMouseDragged
        ))
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 15),
            type: .leftMouseDragged
        ))
        XCTAssertEqual(ranges.count, 1)
        XCTAssertGreaterThan(ranges.first?.length ?? 0, 0)
    }

    func testMouseDraggedWithOptionPerformsColumnSelection() {
        textView.cursorSelectionMode = .character
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 1),
            type: .leftMouseDragged
        ))
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 15),
            type: .leftMouseDragged,
            modifierFlags: [.option]
        ))
        XCTAssertFalse(textView.selectionManager.textSelections.isEmpty)
    }

    func testMouseDraggedIsIgnoredWhileDragging() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.isDragging = true
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            type: .leftMouseDragged
        ))
        XCTAssertNil(textView.mouseDragAnchor)
        textView.isDragging = false
    }

    func testMouseDraggedIsIgnoredWhenNotSelectable() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.isSelectable = false
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            type: .leftMouseDragged
        ))
        XCTAssertNil(textView.mouseDragAnchor)
        textView.isSelectable = true
    }

    func testMouseDraggedWithUnresolvableAnchorReturnsEarly() {
        textView.mouseDragAnchor = NSPoint(x: -10_000, y: -10_000)
        textView.mouseDragged(with: mouseEvent(
            viewPoint: viewPoint(forOffset: 2),
            type: .leftMouseDragged
        ))
        XCTAssertNotNil(textView.mouseDragAnchor)
    }

    // MARK: - Autoscroll timer

    func testAutoscrollTimerIsReplacedOnRepeatedSetup() {
        textView.setUpMouseAutoscrollTimer()
        let first = textView.mouseDragTimer
        textView.setUpMouseAutoscrollTimer()
        XCTAssertNotNil(textView.mouseDragTimer)
        XCTAssertFalse(first === textView.mouseDragTimer)
        textView.disableMouseAutoscrollTimer()
        XCTAssertNil(textView.mouseDragTimer)
    }

    func testDisableMouseAutoscrollTimerIsIdempotent() {
        textView.disableMouseAutoscrollTimer()
        textView.disableMouseAutoscrollTimer()
        XCTAssertNil(textView.mouseDragTimer)
    }

    // MARK: - TextViewDragSelectionRange

    func testBetweenOffsetsForward() {
        XCTAssertEqual(TextViewDragSelectionRange.betweenOffsets(3, 7), NSRange(location: 3, length: 4))
    }

    func testBetweenOffsetsBackward() {
        XCTAssertEqual(TextViewDragSelectionRange.betweenOffsets(7, 3), NSRange(location: 3, length: 4))
    }

    func testBetweenOffsetsEqual() {
        XCTAssertEqual(TextViewDragSelectionRange.betweenOffsets(4, 4), NSRange(location: 4, length: 0))
    }

    func testBetweenOffsetsRejectsNegatives() {
        XCTAssertNil(TextViewDragSelectionRange.betweenOffsets(-1, 5))
        XCTAssertNil(TextViewDragSelectionRange.betweenOffsets(5, -1))
    }

    func testEnclosingRanges() {
        XCTAssertEqual(
            TextViewDragSelectionRange.enclosing(
                NSRange(location: 2, length: 3),
                NSRange(location: 6, length: 2)
            ),
            NSRange(location: 2, length: 6)
        )
    }

    func testEnclosingRangesWithReversedInput() {
        XCTAssertEqual(
            TextViewDragSelectionRange.enclosing(
                NSRange(location: 6, length: 2),
                NSRange(location: 2, length: 3)
            ),
            NSRange(location: 2, length: 6)
        )
    }

    func testEnclosingRejectsNegativeRanges() {
        XCTAssertNil(TextViewDragSelectionRange.enclosing(
            NSRange(location: -1, length: 3),
            NSRange(location: 6, length: 2)
        ))
        XCTAssertNil(TextViewDragSelectionRange.enclosing(
            NSRange(location: 2, length: -3),
            NSRange(location: 6, length: 2)
        ))
        XCTAssertNil(TextViewDragSelectionRange.enclosing(
            NSRange(location: 2, length: 3),
            NSRange(location: -6, length: 2)
        ))
        XCTAssertNil(TextViewDragSelectionRange.enclosing(
            NSRange(location: 2, length: 3),
            NSRange(location: 6, length: -2)
        ))
    }

    func testEnclosingRejectsOverflowingUpperBound() {
        XCTAssertNil(TextViewDragSelectionRange.enclosing(
            NSRange(location: Int.max, length: 1),
            NSRange(location: 6, length: 2)
        ))
    }
}
