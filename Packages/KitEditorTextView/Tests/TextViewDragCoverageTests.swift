import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextView+Drag.swift` and `DraggingTextRenderer.swift`.
///
/// `NSDraggingSession` has no public initializer but can be subclassed and instantiated, which is
/// enough to exercise the source callbacks. `NSDraggingInfo` is replaced by a double, and a uniquely
/// named pasteboard is used so the user's general pasteboard is never touched.
@MainActor
final class TextViewDragCoverageTests: XCTestCase {
    private var textView: TextView!
    private var pasteboards: [NSPasteboard] = []
    private let sampleText = "Hello World\nSecond Line\nThird"

    /// `NSDraggingSession` cannot be created through AppKit, but an empty subclass can.
    private final class FakeDraggingSession: NSDraggingSession {}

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
        textView?.draggingCursorView?.removeFromSuperview()
        textView?.draggingCursorView = nil
        for pasteboard in pasteboards {
            pasteboard.releaseGlobally()
        }
        pasteboards.removeAll()
        textView = nil
        super.tearDown()
    }

    private var ranges: [NSRange] {
        textView.selectionManager.textSelections.map(\.range)
    }

    private func makePasteboard(string: String? = nil, url: URL? = nil) -> NSPasteboard {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("EditorTextViewDragTests-\(UUID().uuidString)"))
        pasteboards.append(pasteboard)
        pasteboard.clearContents()
        if let string {
            pasteboard.setString(string, forType: .string)
        }
        if let url {
            pasteboard.writeObjects([url as NSURL])
        }
        return pasteboard
    }

    // MARK: - Drag gesture

    func testSetUpDragGestureAddsRecognizer() {
        let before = textView.gestureRecognizers.count
        textView.setUpDragGesture()
        XCTAssertEqual(textView.gestureRecognizers.count, before + 1)
    }

    func testSetUpDragGestureRespectsSelectability() {
        textView.isSelectable = false
        textView.setUpDragGesture()
        let added = textView.gestureRecognizers.last
        XCTAssertEqual(added?.isEnabled, false)
        textView.isSelectable = true
    }

    // MARK: - NSDraggingSource

    func testDraggingSessionSourceOperationMask() {
        let session = FakeDraggingSession()
        XCTAssertEqual(textView.draggingSession(session, sourceOperationMaskFor: .outsideApplication), .copy)
        XCTAssertEqual(textView.draggingSession(session, sourceOperationMaskFor: .withinApplication), .move)
    }

    func testDraggingSessionWillBeginAt() {
        let session = FakeDraggingSession()
        let cursor = NSView(frame: NSRect(x: 0, y: 0, width: 2, height: 10))
        textView.addSubview(cursor)
        textView.draggingCursorView = cursor

        textView.draggingSession(session, willBeginAt: .zero)

        XCTAssertNil(textView.draggingCursorView)
        XCTAssertTrue(textView.isDragging)
        XCTAssertNotNil(textView.mouseDragTimer)
        textView.disableMouseAutoscrollTimer()
    }

    func testDraggingSessionWillBeginAtWithoutExistingCursorView() {
        let session = FakeDraggingSession()
        textView.draggingSession(session, willBeginAt: .zero)
        XCTAssertTrue(textView.isDragging)
        textView.disableMouseAutoscrollTimer()
    }

    func testDraggingSessionMovedToWithoutWindowReturnsEarly() {
        let session = FakeDraggingSession()
        textView.draggingSession(session, movedTo: NSPoint(x: 10, y: 10))
        XCTAssertNil(textView.draggingCursorView)
    }

    func testDraggingSessionEndedAt() {
        let session = FakeDraggingSession()
        let cursor = NSView(frame: NSRect(x: 0, y: 0, width: 2, height: 10))
        textView.addSubview(cursor)
        textView.draggingCursorView = cursor
        textView.isDragging = true
        textView.setUpMouseAutoscrollTimer()

        textView.draggingSession(session, endedAt: .zero, operation: .move)

        XCTAssertNil(textView.draggingCursorView)
        XCTAssertFalse(textView.isDragging)
        XCTAssertNil(textView.mouseDragTimer)
    }

    func testDraggingSessionEndedAtWithoutCursorView() {
        let session = FakeDraggingSession()
        textView.isDragging = true
        textView.draggingSession(session, endedAt: .zero, operation: .move)
        XCTAssertFalse(textView.isDragging)
    }

    // MARK: - Dragging destination

    func testDraggingEnteredAndUpdatedWithUnreadablePasteboard() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard())
        XCTAssertEqual(textView.draggingEntered(info), NSDragOperation())
        XCTAssertEqual(textView.draggingUpdated(info), NSDragOperation())
    }

    func testDraggingEnteredAndUpdatedWithReadablePasteboard() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard(string: "abc"))
        XCTAssertEqual(textView.draggingEntered(info), .move)
        XCTAssertEqual(textView.draggingUpdated(info), .move)
    }

    func testDraggingEnteredWithURLPasteboard() {
        let info = CoverageMockDraggingInfo(
            pasteboard: makePasteboard(url: URL(string: "https://example.com")!)
        )
        XCTAssertEqual(textView.draggingEntered(info), .move)
    }

    // MARK: - performDragOperation

    func testPerformDragOperationWithEmptyPasteboard() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard())
        XCTAssertFalse(textView.performDragOperation(info))
        XCTAssertEqual(textView.string, sampleText)
    }

    func testPerformDragOperationWithoutDraggingCursorView() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard(string: "ABC"))
        textView.draggingCursorView = nil
        XCTAssertFalse(textView.performDragOperation(info))
        XCTAssertEqual(textView.string, sampleText)
    }

    func testPerformDragOperationInsertsText() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard(string: "ABC"))
        let rect = textView.layoutManager.rectForOffset(5)!
        textView.draggingCursorView = NSView(frame: rect)

        XCTAssertTrue(textView.performDragOperation(info))
        XCTAssertEqual(textView.string, "HelloABC World\nSecond Line\nThird")
        XCTAssertEqual(ranges, [NSRange(location: 5, length: 3)])
    }

    func testPerformDragOperationWithURLInsertsAbsoluteString() {
        let info = CoverageMockDraggingInfo(
            pasteboard: makePasteboard(url: URL(string: "https://example.com")!)
        )
        let rect = textView.layoutManager.rectForOffset(0)!
        textView.draggingCursorView = NSView(frame: rect)

        XCTAssertTrue(textView.performDragOperation(info))
        XCTAssertTrue(textView.string.hasPrefix("https://example.com"))
    }

    func testPerformDragOperationCutsSourceSelection() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard(string: "ABC"), source: textView)
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 5))
        let rect = textView.layoutManager.rectForOffset(20)!
        textView.draggingCursorView = NSView(frame: rect)

        XCTAssertTrue(textView.performDragOperation(info))
        XCTAssertFalse(textView.string.hasPrefix("Hello"))
        XCTAssertTrue(textView.string.contains("ABC"))
    }

    func testPerformDragOperationWithSelectionAfterInsertionOffset() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard(string: "ABC"), source: textView)
        textView.selectionManager.setSelectedRange(NSRange(location: 24, length: 5))
        let rect = textView.layoutManager.rectForOffset(0)!
        textView.draggingCursorView = NSView(frame: rect)

        XCTAssertTrue(textView.performDragOperation(info))
        XCTAssertTrue(textView.string.hasPrefix("ABC"))
    }

    func testPerformDragOperationWithSelectionSpanningInsertionOffset() {
        let info = CoverageMockDraggingInfo(pasteboard: makePasteboard(string: "ABC"), source: textView)
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 20))
        let rect = textView.layoutManager.rectForOffset(10)!
        textView.draggingCursorView = NSView(frame: rect)

        XCTAssertTrue(textView.performDragOperation(info))
        XCTAssertTrue(textView.string.contains("ABC"))
    }

    // MARK: - DraggingTextRenderer

    func testDraggingTextRendererFrameAndFlags() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 0, length: 5)],
            layoutManager: textView.layoutManager
        )
        XCTAssertNotNil(renderer)
        XCTAssertTrue(renderer!.isFlipped)
        XCTAssertGreaterThan(renderer!.frame.height, 0)
        XCTAssertGreaterThan(renderer!.frame.width, 0)
        XCTAssertEqual(renderer!.intrinsicContentSize, renderer!.frame.size)
        XCTAssertEqual(renderer!.frame.origin.x, textView.layoutManager.edgeInsets.left)
    }

    func testDraggingTextRendererSpansMultipleLines() {
        let single = DraggingTextRenderer(
            ranges: [NSRange(location: 0, length: 5)],
            layoutManager: textView.layoutManager
        )!
        let multi = DraggingTextRenderer(
            ranges: [NSRange(location: 0, length: 20)],
            layoutManager: textView.layoutManager
        )!
        XCTAssertGreaterThan(multi.frame.height, single.frame.height)
    }

    func testDraggingTextRendererStartsOnSecondLine() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 13, length: 4)],
            layoutManager: textView.layoutManager
        )!
        XCTAssertGreaterThan(renderer.frame.origin.y, 0)
    }

    func testDraggingTextRendererDraws() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 0, length: 5)],
            layoutManager: textView.layoutManager
        )!
        CoverageGraphics.withContext { _ in
            renderer.draw(renderer.bounds)
        }
    }

    func testDraggingTextRendererDrawsMultipleRanges() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 0, length: 5), NSRange(location: 13, length: 4)],
            layoutManager: textView.layoutManager
        )!
        CoverageGraphics.withContext { _ in
            renderer.draw(renderer.bounds)
        }
    }

    func testDraggingTextRendererDrawsRangeEndingInsideFragment() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 2, length: 4)],
            layoutManager: textView.layoutManager
        )!
        CoverageGraphics.withContext { _ in
            renderer.draw(renderer.bounds)
        }
    }

    func testDraggingTextRendererDrawsRangeSpanningLines() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 8, length: 10)],
            layoutManager: textView.layoutManager
        )!
        CoverageGraphics.withContext { _ in
            renderer.draw(renderer.bounds)
        }
    }
}
