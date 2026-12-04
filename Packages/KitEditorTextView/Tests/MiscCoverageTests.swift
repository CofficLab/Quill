import AppKit
import CoreText
import XCTest
@testable import EditorTextView

/// Coverage tests for the smaller utility types that are not owned by a single feature area:
/// `NSBezierPath` extensions, `ViewReuseQueue`, `CursorTimer`, `CTTypesetter` line-break suggestions,
/// `CEUndoManager`, the `TextLayoutManagerRenderDelegate` default implementations, `Typesetter`,
/// `TextAttachmentManager` and assorted `TextView`/`TextLayoutManager` branches.
@MainActor
final class MiscCoverageTests: XCTestCase {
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

    // MARK: - NSBezierPath+CGPathFallback

    func testCGPathFallbackWithAllElementTypes() {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 0, y: 0))
        path.line(to: NSPoint(x: 10, y: 0))
        path.curve(
            to: NSPoint(x: 20, y: 10),
            controlPoint1: NSPoint(x: 12, y: 2),
            controlPoint2: NSPoint(x: 18, y: 8)
        )
        path.close()

        let cgPath = path.cgPathFallback
        XCTAssertFalse(cgPath.isEmpty)
        XCTAssertEqual(cgPath.boundingBox.width, 20, accuracy: 0.001)
    }

    func testCGPathFallbackForEmptyPath() {
        XCTAssertTrue(NSBezierPath().cgPathFallback.isEmpty)
    }

    func testCGPathFallbackForRectPath() {
        let path = NSBezierPath(rect: NSRect(x: 0, y: 0, width: 10, height: 20))
        let cgPath = path.cgPathFallback
        XCTAssertEqual(cgPath.boundingBox.width, 10, accuracy: 0.001)
        XCTAssertEqual(cgPath.boundingBox.height, 20, accuracy: 0.001)
    }

    // MARK: - NSBezierPath+SmoothPath

    func testSmoothPathOpenPath() {
        let path = NSBezierPath.smoothPath(
            [NSPoint(x: 0, y: 0), NSPoint(x: 10, y: 0), NSPoint(x: 10, y: 10)],
            radius: 2
        )
        XCTAssertGreaterThan(path.elementCount, 0)
    }

    func testSmoothPathClosedPath() {
        let points = [
            NSPoint(x: 0, y: 0),
            NSPoint(x: 10, y: 0),
            NSPoint(x: 10, y: 10),
            NSPoint(x: 0, y: 10),
            NSPoint(x: 0, y: 0)
        ]
        let path = NSBezierPath.smoothPath(points, radius: 2)
        XCTAssertGreaterThan(path.elementCount, 0)
    }

    func testSmoothPathWithTooFewPoints() {
        XCTAssertEqual(NSBezierPath.smoothPath([], radius: 2).elementCount, 0)
        XCTAssertEqual(NSBezierPath.smoothPath([NSPoint(x: 0, y: 0)], radius: 2).elementCount, 0)
    }

    func testSmoothPathWithDuplicatePoints() {
        let path = NSBezierPath.smoothPath(
            [NSPoint(x: 0, y: 0), NSPoint(x: 0, y: 0), NSPoint(x: 10, y: 0)],
            radius: 2
        )
        XCTAssertGreaterThan(path.elementCount, 0)
    }

    func testSmoothPathWithZeroLengthSegment() {
        let path = NSBezierPath.smoothPath(
            [NSPoint(x: 0, y: 0), NSPoint(x: 10, y: 0), NSPoint(x: 10, y: 0), NSPoint(x: 20, y: 10)],
            radius: 2
        )
        XCTAssertGreaterThan(path.elementCount, 0)
    }

    func testSmoothPathWithDegenerateClosedPath() {
        // A closed path whose final segment has zero length.
        let path = NSBezierPath.smoothPath(
            [NSPoint(x: 0, y: 0), NSPoint(x: 10, y: 0), NSPoint(x: 0, y: 0)],
            radius: 2
        )
        XCTAssertGreaterThan(path.elementCount, 0)
    }

    // MARK: - ViewReuseQueue

    func testViewReuseQueueCreatesAndReusesViews() {
        let queue = ViewReuseQueue<NSView, Int>()
        let first = queue.getOrCreateView(forKey: 1) { NSView(frame: .zero) }
        XCTAssertTrue(queue.getView(forKey: 1) === first)
        // A second call for the same key returns the same view.
        XCTAssertTrue(queue.getOrCreateView(forKey: 1) { NSView(frame: .zero) } === first)

        queue.enqueueView(forKey: 1)
        XCTAssertNil(queue.getView(forKey: 1))
        XCTAssertEqual(queue.queuedViews.count, 1)

        // The enqueued view is reused for a different key.
        let second = queue.getOrCreateView(forKey: 2) { NSView(frame: .zero) }
        XCTAssertTrue(second === first)
    }

    func testViewReuseQueueEnqueueForUnknownKey() {
        let queue = ViewReuseQueue<NSView, Int>()
        queue.enqueueView(forKey: 42)
        XCTAssertEqual(queue.queuedViews.count, 0)
    }

    func testViewReuseQueueEnqueueViewsInSet() {
        let queue = ViewReuseQueue<NSView, Int>()
        _ = queue.getOrCreateView(forKey: 1) { NSView(frame: .zero) }
        _ = queue.getOrCreateView(forKey: 2) { NSView(frame: .zero) }
        queue.enqueueViews(in: [1, 2])
        XCTAssertTrue(queue.usedViews.isEmpty)
    }

    func testViewReuseQueueEnqueueViewsNotInSet() {
        let queue = ViewReuseQueue<NSView, Int>()
        _ = queue.getOrCreateView(forKey: 1) { NSView(frame: .zero) }
        _ = queue.getOrCreateView(forKey: 2) { NSView(frame: .zero) }
        queue.enqueueViews(notInSet: [1])
        XCTAssertEqual(queue.usedViews.count, 1)
        XCTAssertNotNil(queue.getView(forKey: 1))
    }

    func testViewReuseQueueDiscardsWhenQueueIsFull() {
        let queue = ViewReuseQueue<NSView, UUID>()
        let views = (0..<3).map { _ in queue.getOrCreateView(forKey: UUID()) { NSView(frame: .zero) } }
        XCTAssertEqual(views.count, 3)
        queue.enqueueViews(notInSet: [])
        XCTAssertTrue(queue.usedViews.isEmpty)
    }

    // MARK: - CursorTimer

    func testCursorTimerResetWithNilDurationHidesCursors() {
        let timer = CursorTimer()
        let cursor = CursorView(color: .systemBlue)
        timer.register(cursor)
        timer.resetTimer(newBlinkDuration: nil)
        // NOTE: `resetTimer(newBlinkDuration:)` notifies the cursors directly and leaves `shouldHide`
        // untouched, so the registered cursor is hidden while `shouldHide` stays `false`.
        XCTAssertTrue(cursor.isHidden)
        XCTAssertFalse(timer.shouldHide)
        timer.stopTimer()
    }

    func testCursorTimerFiresAndToggles() {
        let timer = CursorTimer()
        let cursor = CursorView(color: .systemBlue)
        timer.register(cursor)
        timer.resetTimer(newBlinkDuration: 0.01)

        let expectation = expectation(description: "cursor timer fires")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { expectation.fulfill() }
        wait(for: [expectation], timeout: 2)

        timer.stopTimer()
        XCTAssertTrue(timer.shouldHide)
    }

    func testCursorTimerStopWithoutTimer() {
        let timer = CursorTimer()
        timer.stopTimer()
        XCTAssertTrue(timer.shouldHide)
    }

    // MARK: - CTTypesetter+SuggestLineBreak

    private func makeTypesetter(_ string: String) -> (CTTypesetter, NSAttributedString) {
        let attributed = NSAttributedString(string: string, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        ])
        return (CTTypesetterCreateWithAttributedString(attributed), attributed)
    }

    func testSuggestLineBreakCharacterStrategy() {
        let (typesetter, string) = makeTypesetter("Hello World Again")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .character,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 60
        )
        XCTAssertGreaterThan(result, 0)
        XCTAssertLessThanOrEqual(result, string.length)
    }

    func testSuggestLineBreakCharacterStrategyAtEndOfString() {
        let (typesetter, string) = makeTypesetter("Hi")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .character,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 10_000
        )
        XCTAssertEqual(result, string.length)
    }

    func testSuggestLineBreakCharacterStrategyWithCRLF() {
        let (typesetter, string) = makeTypesetter("abcdefghij\r\nklmno")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .character,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 40
        )
        XCTAssertGreaterThan(result, 0)
    }

    func testSuggestLineBreakWordStrategy() {
        let (typesetter, string) = makeTypesetter("Hello World Again")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .word,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 60
        )
        XCTAssertGreaterThan(result, 0)
        XCTAssertLessThanOrEqual(result, string.length)
    }

    func testSuggestLineBreakWordStrategyAtEndOfString() {
        let (typesetter, string) = makeTypesetter("Hi")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .word,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 10_000
        )
        XCTAssertEqual(result, string.length)
    }

    func testSuggestLineBreakWordStrategyWalksBackwards() {
        let (typesetter, string) = makeTypesetter("abcdefghijklmnopqrstuvwxyz")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .word,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 100
        )
        XCTAssertGreaterThan(result, 0)
    }

    func testSuggestLineBreakWordStrategyWithCRLF() {
        let (typesetter, string) = makeTypesetter("abcdefghij\r\nklmnop")
        let result = typesetter.suggestLineBreak(
            using: string,
            strategy: .word,
            subrange: NSRange(location: 0, length: string.length),
            constrainingWidth: 45
        )
        XCTAssertGreaterThan(result, 0)
    }

    // MARK: - CEUndoManager

    func testUndoManagerCountsAndFlags() {
        let manager = CEUndoManager()
        XCTAssertEqual(manager.undoCount, 0)
        XCTAssertEqual(manager.redoCount, 0)
        XCTAssertFalse(manager.canUndo)
        XCTAssertFalse(manager.canRedo)
        XCTAssertFalse(manager.isUndoing)
        XCTAssertFalse(manager.isRedoing)
        manager.clearStack()
    }

    func testUndoManagerRegisterUndoIsNoOp() {
        let manager = CEUndoManager()
        manager.registerUndo(withTarget: self, selector: #selector(noopSelector), object: nil)
        XCTAssertEqual(manager.undoCount, 0)
    }

    @objc private func noopSelector() {}

    func testUndoManagerWithoutTextViewIgnoresUndo() {
        let manager = CEUndoManager()
        manager.undo()
        manager.redo()
        XCTAssertEqual(manager.undoCount, 0)
    }

    func testUndoManagerRegistersMutationsFromTextView() {
        let view = TextView(string: "Hello")
        let manager = CEUndoManager()
        view.setUndoManager(manager)

        view.replaceCharacters(in: NSRange(location: 0, length: 0), with: "AB")
        XCTAssertEqual(view.string, "ABHello")
        XCTAssertTrue(manager.canUndo)
        XCTAssertEqual(manager.undoCount, 1)

        manager.undo()
        XCTAssertEqual(view.string, "Hello")
        XCTAssertTrue(manager.canRedo)

        manager.redo()
        XCTAssertEqual(view.string, "ABHello")

        manager.clearStack()
        XCTAssertFalse(manager.canUndo)
        XCTAssertFalse(manager.canRedo)

        view.selectionManager.removeCursors()
        view.selectionManager.cursorTimer.stopTimer()
    }

    func testUndoManagerGroupingAndDisable() {
        let view = TextView(string: "Hello")
        let manager = CEUndoManager()
        view.setUndoManager(manager)

        manager.beginUndoGrouping()
        XCTAssertTrue(manager.isGrouping)
        // Calling twice is a no-op.
        manager.beginUndoGrouping()
        view.replaceCharacters(in: NSRange(location: 0, length: 0), with: "A")
        view.replaceCharacters(in: NSRange(location: 1, length: 0), with: "B")
        manager.endUndoGrouping()
        XCTAssertFalse(manager.isGrouping)
        // Calling twice is a no-op.
        manager.endUndoGrouping()
        XCTAssertGreaterThanOrEqual(manager.undoCount, 1)

        // SUSPECTED PRODUCT BUG (asserted as-is, production code untouched):
        // `CEUndoManager.registerMutation` never checks `isDisabled`, so mutations registered while
        // the manager is disabled are still pushed onto the undo stack. `disable()` only guards
        // `undo()`/`redo()`.
        let countBeforeDisable = manager.undoCount
        manager.disable()
        view.replaceCharacters(in: NSRange(location: 0, length: 0), with: "C")
        XCTAssertEqual(manager.undoCount, countBeforeDisable + 1)
        manager.enable()

        view.selectionManager.removeCursors()
        view.selectionManager.cursorTimer.stopTimer()
    }

    func testUndoManagerBreaksGroupBetweenInsertAndDelete() {
        let view = TextView(string: "Hello")
        let manager = CEUndoManager()
        view.setUndoManager(manager)

        view.replaceCharacters(in: NSRange(location: 0, length: 0), with: "A")
        view.replaceCharacters(in: NSRange(location: 0, length: 1), with: "")
        XCTAssertEqual(manager.undoCount, 2)

        view.selectionManager.removeCursors()
        view.selectionManager.cursorTimer.stopTimer()
    }

    // MARK: - TextLayoutManagerRenderDelegate defaults

    private final class EmptyRenderDelegate: TextLayoutManagerRenderDelegate {}

    func testRenderDelegateDefaultImplementations() {
        let delegate = EmptyRenderDelegate()
        let line = TextLine()
        let displayData = TextLine.DisplayData(
            maxWidth: 500,
            lineHeightMultiplier: 1.0,
            estimatedLineHeight: 14
        )
        let storage = NSTextStorage(string: "Hello")

        delegate.prepareForDisplay(
            textLine: line,
            displayData: displayData,
            range: NSRange(location: 0, length: 5),
            stringRef: storage,
            markedRanges: nil,
            attachments: []
        )
        XCTAssertNil(delegate.estimatedLineHeight())
        let fragment = textView.layoutManager
            .textLineForOffset(0)?
            .data
            .lineFragments
            .getLine(atIndex: 0)?
            .data
        XCTAssertNotNil(fragment)
        XCTAssertTrue(delegate.lineFragmentView(for: fragment!) is LineFragmentView)
    }

    func testRenderDelegateDefaultCharacterXPosition() {
        let delegate = EmptyRenderDelegate()
        let fragment = textView.layoutManager
            .textLineForOffset(0)?
            .data
            .lineFragments
            .getLine(atIndex: 0)?
            .data
        XCTAssertNotNil(fragment)
        XCTAssertEqual(delegate.characterXPosition(in: fragment!, for: 0), 0)
    }

    // MARK: - Typesetter

    func testTypesetterWithMarkedRanges() {
        let typesetter = Typesetter()
        let string = NSAttributedString(string: "Hello World", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        ])
        typesetter.typeset(
            string,
            documentRange: NSRange(location: 0, length: string.length),
            displayData: TextLine.DisplayData(
                maxWidth: 500,
                lineHeightMultiplier: 1.0,
                estimatedLineHeight: 14
            ),
            markedRanges: MarkedRanges(
                ranges: [NSRange(location: 0, length: 5)],
                attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue]
            ),
            attachments: []
        )
        XCTAssertGreaterThan(typesetter.lineFragments.count, 0)
    }

    func testTypesetterWithEmptyString() {
        let typesetter = Typesetter()
        typesetter.typeset(
            NSAttributedString(string: ""),
            documentRange: NSRange(location: 0, length: 0),
            displayData: TextLine.DisplayData(
                maxWidth: 500,
                lineHeightMultiplier: 1.0,
                estimatedLineHeight: 14
            ),
            markedRanges: nil,
            attachments: []
        )
        XCTAssertEqual(typesetter.lineFragments.count, 1)
    }

    func testTypesetterWithTinyWidthPopsFragments() {
        let typesetter = Typesetter()
        let string = NSAttributedString(string: "Hello World Hello World", attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        ])
        typesetter.typeset(
            string,
            documentRange: NSRange(location: 0, length: string.length),
            displayData: TextLine.DisplayData(
                maxWidth: 8,
                lineHeightMultiplier: 1.0,
                estimatedLineHeight: 14
            ),
            markedRanges: nil,
            attachments: []
        )
        XCTAssertGreaterThanOrEqual(typesetter.lineFragments.count, 1)
    }

    // MARK: - TextAttachmentManager

    private final class RecordingAttachmentDelegate: TextAttachmentManagerDelegate {
        var added: [NSRange] = []
        var removed: [NSRange] = []

        func textAttachmentDidAdd(_ attachment: any TextAttachment, for range: NSRange) {
            added.append(range)
        }

        func textAttachmentDidRemove(_ attachment: any TextAttachment, for range: NSRange) {
            removed.append(range)
        }
    }

    func testAttachmentManagerRemoveMissingAttachment() {
        let manager = TextAttachmentManager()
        XCTAssertNil(manager.remove(atOffset: 5))
    }

    func testAttachmentManagerAddRemoveAndDelegate() {
        let manager = TextAttachmentManager()
        let delegate = RecordingAttachmentDelegate()
        manager.delegate = delegate

        manager.add(CoverageMockAttachment(), for: NSRange(location: 2, length: 1))
        manager.add(CoverageMockAttachment(), for: NSRange(location: 8, length: 2))
        XCTAssertEqual(delegate.added.count, 2)

        XCTAssertNotNil(manager.remove(atOffset: 2))
        XCTAssertEqual(delegate.removed.count, 1)
        XCTAssertNil(manager.remove(atOffset: 2))
    }

    func testAttachmentManagerGetAttachmentsStartingIn() {
        let manager = TextAttachmentManager()
        manager.add(CoverageMockAttachment(), for: NSRange(location: 2, length: 1))
        manager.add(CoverageMockAttachment(), for: NSRange(location: 4, length: 1))
        manager.add(CoverageMockAttachment(), for: NSRange(location: 20, length: 1))

        let found = manager.getAttachmentsStartingIn(NSRange(location: 0, length: 10))
        XCTAssertEqual(found.count, 2)
        XCTAssertEqual(found.map(\.range.location), [2, 4])

        XCTAssertTrue(manager.getAttachmentsStartingIn(NSRange(location: 100, length: 10)).isEmpty)
    }

    func testAttachmentManagerGetAttachmentsOverlapping() {
        let manager = TextAttachmentManager()
        manager.add(CoverageMockAttachment(), for: NSRange(location: 2, length: 3))
        manager.add(CoverageMockAttachment(), for: NSRange(location: 10, length: 3))

        XCTAssertEqual(manager.getAttachmentsOverlapping(NSRange(location: 0, length: 5)).count, 1)
        XCTAssertEqual(manager.getAttachmentsOverlapping(NSRange(location: 4, length: 2)).count, 1)
        XCTAssertTrue(manager.getAttachmentsOverlapping(NSRange(location: 100, length: 5)).isEmpty)
        XCTAssertTrue(manager.getAttachmentsOverlapping(NSRange(location: 0, length: 1)).isEmpty)
    }

    func testAttachmentManagerTextUpdated() {
        let manager = TextAttachmentManager()
        manager.add(CoverageMockAttachment(), for: NSRange(location: 2, length: 1))
        manager.add(CoverageMockAttachment(), for: NSRange(location: 10, length: 1))

        manager.textUpdated(atOffset: 0, delta: 5)
        XCTAssertEqual(manager.getAttachmentsStartingIn(NSRange(location: 0, length: 100)).map(\.range.location), [7, 15])

        // An edit inside an attachment removes it.
        manager.textUpdated(atOffset: 7, delta: 1)
        XCTAssertEqual(manager.getAttachmentsStartingIn(NSRange(location: 0, length: 100)).map(\.range.location), [16])
    }

    func testAttachmentManagerSelectionListenerReplacesObserver() {
        let manager = TextAttachmentManager()
        manager.setUpSelectionListener(for: textView.selectionManager)
        // A second call removes the previous observer first.
        manager.setUpSelectionListener(for: textView.selectionManager)
        manager.add(CoverageMockAttachment(), for: NSRange(location: 2, length: 1))
    }

    func testAttachmentManagerIgnoresUnrelatedNotification() {
        let manager = TextAttachmentManager()
        manager.setUpSelectionListener(for: textView.selectionManager)
        NotificationCenter.default.post(
            name: TextSelectionManager.selectionChangedNotification,
            object: NSObject()
        )
        XCTAssertTrue(manager.getAttachmentsStartingIn(NSRange(location: 0, length: 100)).isEmpty)
    }

    // MARK: - TextView layout / setup / first responder

    func testTextViewDrawsSelectionsAndEmphasis() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 5))
        CoverageGraphics.withContext { _ in
            textView.draw(textView.bounds)
        }
    }

    func testTextViewDrawsWithoutSelection() {
        textView.isSelectable = false
        CoverageGraphics.withContext { _ in
            textView.draw(textView.bounds)
        }
        textView.isSelectable = true
    }

    func testUpdatedViewportLaysOutLines() {
        textView.updatedViewport(textView.visibleRect)
    }

    func testUpdatedViewportAfterFrameChange() {
        textView.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        textView.updatedViewport(textView.visibleRect)
    }

    func testScrollListenersTriggerUpdatedViewport() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        scrollView.documentView = textView
        textView.setUpScrollListeners(scrollView: scrollView)

        NotificationCenter.default.post(
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
        NotificationCenter.default.post(
            name: NSView.frameDidChangeNotification,
            object: scrollView.contentView
        )
        textView.scrollViewWillStartScroll()
        textView.scrollViewDidEndScroll()
    }

    func testKeyWindowSelectors() {
        textView.perform(Selector(("becomeKeyWindow")))
        XCTAssertTrue(textView.isFirstResponder)
        textView.perform(Selector(("resignKeyWindow")))
        XCTAssertFalse(textView.isFirstResponder)
    }

    func testResignFirstResponderWhenEditableTurnsOff() {
        textView.isFirstResponder = true
        textView.isEditable = false
        XCTAssertFalse(textView.isFirstResponder)
        textView.isEditable = true
    }

    func testMarkedTextAttributesGetter() {
        XCTAssertFalse(textView.markedTextAttributes.isEmpty)
        textView.markedTextAttributes = [.underlineStyle: NSUnderlineStyle.thick.rawValue]
        XCTAssertNotNil(textView.markedTextAttributes[.underlineStyle])
    }

    func testUseSystemCursorRoundTrip() {
        textView.useSystemCursor = true
        XCTAssertTrue(textView.useSystemCursor)
        textView.useSystemCursor = false
        XCTAssertFalse(textView.useSystemCursor)
    }

    // MARK: - TextLayoutManager branches

    func testFindOffsetAtPointOutsideFragment() {
        guard let line = textView.layoutManager.textLineForOffset(0),
              let fragment = line.data.lineFragments.getLine(atIndex: 0) else {
            return XCTFail("Expected a line fragment")
        }
        XCTAssertNil(textView.layoutManager.findOffsetAtPoint(
            inFragment: fragment.data,
            xPos: -10_000,
            inLine: line
        ))
    }

    func testRectForOffsetOnEmptyLineStorage() {
        let storage = NSTextStorage(string: "")
        let manager = TextLayoutManager(
            textStorage: storage,
            lineHeightMultiplier: 1.0,
            wrapLines: false,
            textView: NSView(),
            delegate: nil
        )
        XCTAssertNotNil(manager.rectForOffset(0))

        manager.lineStorage.removeAll()
        XCTAssertNotNil(manager.rectForOffset(0))
        withExtendedLifetime(storage) {}
    }

    func testDetermineVisiblePositionWithSpanningAttachment() {
        let attachment = CoverageMockAttachment(width: 10, action: .none)
        textView.layoutManager.attachments.add(attachment, for: NSRange(location: 0, length: 20))
        textView.layoutManager.layoutLines(in: textView.frame)

        let secondLine = textView.layoutManager.lineStorage.getLine(atIndex: 1)
        XCTAssertNotNil(secondLine)
        let visible = textView.layoutManager.determineVisiblePosition(for: secondLine)
        XCTAssertNotNil(visible)
        XCTAssertEqual(visible?.position.range.location, 0)
    }

    func testDetermineVisiblePositionWithAttachmentEndingAtLineEnd() {
        let attachment = CoverageMockAttachment(width: 10, action: .none)
        textView.layoutManager.attachments.add(attachment, for: NSRange(location: 0, length: 12))
        textView.layoutManager.layoutLines(in: textView.frame)

        let firstLine = textView.layoutManager.lineStorage.getLine(atIndex: 0)
        XCTAssertNotNil(textView.layoutManager.determineVisiblePosition(for: firstLine))
    }

    func testVisibleLinesIteratorOnEmptyLayoutManager() {
        let storage = NSTextStorage(string: "")
        let manager = TextLayoutManager(
            textStorage: storage,
            lineHeightMultiplier: 1.0,
            wrapLines: false,
            textView: NSView(),
            delegate: nil
        )
        manager.lineStorage.removeAll()
        XCTAssertEqual(Array(manager.visibleLines()).count, 0)
        withExtendedLifetime(storage) {}
    }

    // MARK: - TextSelectionManager+FillRects

    func testGetFillRectsWithNoVisibleRangeIntersection() {
        let selection = TextSelectionManager.TextSelection(range: NSRange(location: 0, length: 5))
        let rects = textView.selectionManager.getFillRects(
            in: NSRect(x: 0, y: 0, width: 10, height: 10),
            for: selection
        )
        XCTAssertNotNil(rects)
    }

    func testGetFillRectsWithWrappingLines() {
        let wrapping = TextView(string: sampleText, wrapLines: true)
        wrapping.frame = NSRect(x: 0, y: 0, width: 500, height: 500)
        wrapping.layoutSubtreeIfNeeded()
        wrapping.layoutManager.layoutLines()
        XCTAssertNotEqual(wrapping.layoutManager.maxLineLayoutWidth, .greatestFiniteMagnitude)

        let selection = TextSelectionManager.TextSelection(range: NSRange(location: 0, length: 20))
        let rects = wrapping.selectionManager.getFillRects(
            in: NSRect(x: 0, y: 0, width: 500, height: 500),
            for: selection
        )
        XCTAssertFalse(rects.isEmpty)

        wrapping.selectionManager.removeCursors()
        wrapping.selectionManager.cursorTimer.stopTimer()
    }

    // MARK: - TextView+NSTextInput extras

    func testInsertTextConvertsCarriageReturnForCRLFDocument() {
        textView.layoutManager.detectedLineEnding = .carriageReturnLineFeed
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.insertText("\r", replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertTrue(textView.string.hasPrefix("\r\n"))
    }

    func testFirstRectForCharacterRangeAdjustsActualRange() {
        textView.string = "a\u{1F600}b"
        textView.layoutManager.layoutLines()
        var actual = NSRange(location: NSNotFound, length: 0)
        // Splitting a surrogate pair forces `actualRange` to be rewritten.
        _ = textView.firstRect(forCharacterRange: NSRange(location: 1, length: 1), actualRange: &actual)
        XCTAssertEqual(actual.location, 1)
        XCTAssertEqual(actual.length, 2)
    }

    // MARK: - DraggingTextRenderer extras

    func testDraggingTextRendererDrawsRangeOutsideFragments() {
        let renderer = DraggingTextRenderer(
            ranges: [NSRange(location: 0, length: 5)],
            layoutManager: textView.layoutManager
        )!
        // A range that starts beyond the laid out text still draws without crashing.
        CoverageGraphics.withContext { _ in
            renderer.draw(NSRect(x: 0, y: 0, width: 1, height: 1))
        }
    }
}
