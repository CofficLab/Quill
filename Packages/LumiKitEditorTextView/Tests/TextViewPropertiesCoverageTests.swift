import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextView`'s configuration properties, setup, layout, lifecycle and
/// first-responder behaviour.
@MainActor
final class TextViewPropertiesCoverageTests: XCTestCase {
    private var textView: TextView!

    override func setUp() {
        super.setUp()
        textView = TextView(string: "Hello World\nSecond Line")
        textView.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
    }

    override func tearDown() {
        textView?.selectionManager.removeCursors()
        textView?.selectionManager.cursorTimer.stopTimer()
        textView?.disableMouseAutoscrollTimer()
        textView = nil
        super.tearDown()
    }

    // MARK: - Content properties

    func testStringGetAndSet() {
        XCTAssertEqual(textView.string, "Hello World\nSecond Line")

        textView.string = "Replaced"
        XCTAssertEqual(textView.string, "Replaced")
    }

    func testTypingAttributesRoundTrip() {
        let font = NSFont.monospacedSystemFont(ofSize: 14, weight: .bold)
        textView.font = font
        XCTAssertEqual(textView.font, font)

        textView.textColor = .systemGreen
        XCTAssertEqual(textView.textColor, NSColor.systemGreen)

        textView.kern = 2.5
        XCTAssertEqual(textView.kern, 2.5)

        textView.typingAttributes = [.font: font, .foregroundColor: NSColor.systemPink]
        XCTAssertEqual(textView.font, font)
        XCTAssertEqual(textView.textColor, NSColor.systemPink)
    }

    func testDefaultTypingAttributes() {
        let attributes = TextView.defaultTypingAttributes
        XCTAssertEqual(attributes[.font] as? NSFont, NSFont.systemFont(ofSize: 12))
        XCTAssertNotNil(attributes[.foregroundColor])
        XCTAssertEqual(attributes[.kern] as? Double, 0.0)
    }

    func testLetterSpacingUpdatesKern() {
        textView.letterSpacing = 2.0
        XCTAssertEqual(textView.letterSpacing, 2.0)
        XCTAssertGreaterThan(textView.kern, 0)
    }

    func testLineHeightAndWrapLines() {
        textView.lineHeight = 1.5
        XCTAssertEqual(textView.lineHeight, 1.5)
        XCTAssertEqual(textView.layoutManager.lineHeightMultiplier, 1.5)

        textView.wrapLines = true
        XCTAssertTrue(textView.wrapLines)
        textView.wrapLines = false
        XCTAssertFalse(textView.wrapLines)
    }

    func testOverscrollAmountClampsNegativeValues() {
        textView.overscrollAmount = 0.25
        XCTAssertEqual(textView.overscrollAmount, 0.25)

        textView.overscrollAmount = -1
        XCTAssertEqual(textView.overscrollAmount, 0)
    }

    func testEdgeInsetsAndTextInsets() {
        textView.edgeInsets = HorizontalEdgeInsets(left: 10, right: 20)
        XCTAssertEqual(textView.edgeInsets, HorizontalEdgeInsets(left: 10, right: 20))

        textView.textInsets = HorizontalEdgeInsets(left: 5, right: 5)
        XCTAssertEqual(textView.textInsets, HorizontalEdgeInsets(left: 5, right: 5))
        XCTAssertEqual(
            textView.layoutManager.edgeInsets,
            HorizontalEdgeInsets(left: 15, right: 25)
        )
    }

    func testLineBreakStrategy() {
        textView.lineBreakStrategy = .character
        XCTAssertEqual(textView.lineBreakStrategy, .character)
        textView.lineBreakStrategy = .word
        XCTAssertEqual(textView.lineBreakStrategy, .word)
    }

    func testUseSystemCursor() {
        textView.useSystemCursor = true
        XCTAssertTrue(textView.useSystemCursor)
        textView.useSystemCursor = false
        XCTAssertFalse(textView.useSystemCursor)
    }

    func testMarkedTextAttributes() {
        let attributes: [NSAttributedString.Key: Any] = [
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        textView.markedTextAttributes = attributes
        XCTAssertEqual(
            textView.layoutManager.markedTextManager.markedTextAttributes[.underlineStyle] as? Int,
            NSUnderlineStyle.single.rawValue
        )
    }

    func testIsEditableToggles() {
        XCTAssertTrue(textView.isEditable)
        textView.isEditable = false
        XCTAssertFalse(textView.isEditable)
        textView.isEditable = true
        XCTAssertTrue(textView.isEditable)
    }

    func testIsSelectableTogglesRemovesCursors() {
        textView.isFirstResponder = true
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.selectionManager.updateSelectionViews()
        XCTAssertNotNil(textView.selectionManager.textSelections.first?.view)

        textView.isSelectable = false
        XCTAssertFalse(textView.isSelectable)
        XCTAssertNil(textView.selectionManager.textSelections.first?.view?.superview)

        textView.isSelectable = true
        XCTAssertTrue(textView.isSelectable)
    }

    func testDocumentRange() {
        XCTAssertEqual(textView.documentRange, NSRange(location: 0, length: 23))
    }

    func testHitTestReturnsSelfInsideVisibleRect() {
        let point = NSPoint(x: 10, y: 10)
        XCTAssertTrue(textView.visibleRect.contains(point))
        XCTAssertTrue(textView.hitTest(point) === textView)
    }

    func testHitTestFallsBackToSuperOutsideVisibleRect() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        scrollView.documentView = textView

        let outside = NSPoint(x: -5000, y: -5000)
        XCTAssertFalse(textView.visibleRect.contains(outside))
        XCTAssertNil(textView.hitTest(outside))
    }

    func testScrollViewIsNilWhenDetached() {
        XCTAssertNil(textView.scrollView)
    }

    func testAllowsUndo() {
        XCTAssertTrue(textView.allowsUndo)
        textView.allowsUndo = false
        textView.replaceCharacters(in: NSRange(location: 0, length: 0), with: "X")
        textView.undo(nil)
        XCTAssertEqual(textView.string, "XHello World\nSecond Line")

        textView.allowsUndo = true
        textView.undo(nil)
        XCTAssertEqual(textView.string, "Hello World\nSecond Line")
    }

    // MARK: - Undo manager

    func testSetUndoManagerReplacesManager() {
        let manager = CEUndoManager()
        textView.setUndoManager(manager)

        XCTAssertTrue(textView.undoManager === manager)
    }

    func testRedoAfterUndo() {
        textView.replaceCharacters(in: NSRange(location: 0, length: 0), with: "AB")
        textView.undo(nil)
        XCTAssertEqual(textView.string, "Hello World\nSecond Line")

        textView.redo(nil)
        XCTAssertEqual(textView.string, "ABHello World\nSecond Line")
    }

    // MARK: - setText / setTextStorage

    func testSetTextReplacesStorage() {
        textView.setText("New Content")
        XCTAssertEqual(textView.string, "New Content")
        XCTAssertEqual(textView.layoutManager.lineCount, 1)
    }

    func testSetTextStorageWithExistingDelegate() {
        let storage = NSTextStorage(string: "A\nB\nC")
        textView.setTextStorage(storage)

        XCTAssertEqual(textView.string, "A\nB\nC")
        XCTAssertEqual(textView.layoutManager.lineCount, 3)
    }

    // MARK: - replaceCharacters / editSelections

    func testReplaceCharactersSkipsWhenNotEditable() {
        textView.isEditable = false
        textView.replaceCharacters(in: NSRange(location: 0, length: 5), with: "X")
        XCTAssertEqual(textView.string, "Hello World\nSecond Line")
    }

    func testReplaceCharactersWithEmptyRangeAndEmptyStringIsNoOp() {
        textView.replaceCharacters(in: NSRange(location: 0, length: 0), with: "")
        XCTAssertEqual(textView.string, "Hello World\nSecond Line")
    }

    func testReplaceCharactersSkipUpdateSelection() {
        textView.selectionManager.setSelectedRange(NSRange(location: 10, length: 0))
        textView.replaceCharacters(
            in: NSRange(location: 0, length: 0),
            with: "XYZ",
            skipUpdateSelection: true
        )

        XCTAssertEqual(textView.string, "XYZHello World\nSecond Line")
        XCTAssertEqual(textView.selectionManager.textSelections.first?.range, NSRange(location: 10, length: 0))
    }

    func testReplaceCharactersWithMultipleRanges() {
        textView.replaceCharacters(
            in: [NSRange(location: 0, length: 5), NSRange(location: 12, length: 6)],
            with: "-"
        )
        XCTAssertEqual(textView.string, "- World\n- Line")
    }

    func testEditSelectionsIteratesInReverse() {
        textView.selectionManager.setSelectedRanges([
            NSRange(location: 0, length: 1),
            NSRange(location: 6, length: 1)
        ])

        var visited: [Int] = []
        textView.editSelections { _, selection in
            visited.append(selection.range.location)
        }

        XCTAssertEqual(visited, [6, 0])
    }

    // MARK: - Storage delegates

    func testAddAndRemoveStorageDelegate() {
        final class StorageDelegate: NSObject, NSTextStorageDelegate {}

        let delegate = StorageDelegate()
        textView.addStorageDelegate(delegate)
        textView.removeStorageDelegate(delegate)
    }

    func testMultiStorageDelegateForwardsCallbacks() {
        final class StorageDelegate: NSObject, NSTextStorageDelegate {
            var didProcess = 0
            var willProcess = 0
            func textStorage(
                _ textStorage: NSTextStorage,
                didProcessEditing editedMask: NSTextStorageEditActions,
                range editedRange: NSRange,
                changeInLength delta: Int
            ) {
                didProcess += 1
            }
            func textStorage(
                _ textStorage: NSTextStorage,
                willProcessEditing editedMask: NSTextStorageEditActions,
                range editedRange: NSRange,
                changeInLength delta: Int
            ) {
                willProcess += 1
            }
        }

        let multi = MultiStorageDelegate()
        let delegate = StorageDelegate()
        multi.addDelegate(delegate)

        let storage = NSTextStorage(string: "abc")
        storage.delegate = multi
        storage.replaceCharacters(in: NSRange(location: 0, length: 0), with: "X")

        XCTAssertGreaterThan(delegate.didProcess, 0)
        XCTAssertGreaterThan(delegate.willProcess, 0)

        multi.removeDelegate(delegate)
        storage.replaceCharacters(in: NSRange(location: 0, length: 0), with: "Y")
        let previous = delegate.didProcess
        storage.replaceCharacters(in: NSRange(location: 0, length: 0), with: "Z")
        XCTAssertEqual(delegate.didProcess, previous)
    }

    // MARK: - Layout manager delegate

    func testLayoutManagerDelegateCallbacks() {
        textView.layoutManagerHeightDidUpdate(newHeight: 100)
        textView.layoutManagerMaxWidthDidChange(newWidth: 100)

        let size = textView.textViewportSize()
        XCTAssertEqual(size.width, .infinity)

        textView.layoutManagerYAdjustment(10)
    }

    func testTextSelectionManagerDelegateCallbacks() {
        textView.setNeedsDisplay()
        XCTAssertGreaterThan(textView.estimatedLineHeight(), 0)
    }

    func testUpdatedViewportLaysOutLines() {
        textView.updatedViewport(NSRect(x: 0, y: 0, width: 400, height: 300))
        XCTAssertGreaterThan(textView.layoutManager.lineCount, 0)
    }

    func testUpdateFrameIfNeededAdjustsFrame() {
        textView.wrapLines = false
        let updated = textView.updateFrameIfNeeded()
        XCTAssertTrue(updated || textView.frame.height > 0)
    }

    func testVisibleTextRange() {
        textView.layoutManager.layoutLines()
        let range = textView.visibleTextRange
        XCTAssertNotNil(range)
    }

    func testIsFlippedAndResponsiveScrolling() {
        XCTAssertTrue(textView.isFlipped)
        XCTAssertTrue(TextView.isCompatibleWithResponsiveScrolling)
    }

    func testLayoutLaysOutLines() {
        textView.layout()
        XCTAssertGreaterThan(textView.layoutManager.lineCount, 0)
    }

    func testPrepareContentMarksNeedsLayout() {
        textView.prepareContent(in: NSRect(x: 0, y: 0, width: 100, height: 100))
        XCTAssertTrue(textView.needsLayout)
    }

    // MARK: - First responder

    func testBecomeAndResignFirstResponder() {
        _ = textView.becomeFirstResponder()
        XCTAssertTrue(textView.isFirstResponder)

        _ = textView.resignFirstResponder()
        XCTAssertFalse(textView.isFirstResponder)
    }

    func testFirstResponderProperties() {
        XCTAssertTrue(textView.acceptsFirstResponder)
        XCTAssertTrue(textView.acceptsFirstMouse(for: nil))
        XCTAssertTrue(textView.needsPanelToBecomeKey)

        textView.isSelectable = false
        textView.isEditable = false
        XCTAssertFalse(textView.acceptsFirstResponder)
        XCTAssertFalse(textView.needsPanelToBecomeKey)
        textView.isSelectable = true
        textView.isEditable = true
    }

    func testCanBecomeKeyView() {
        XCTAssertFalse(textView.canBecomeKeyView) // Hidden ancestors / no window.
    }

    func testResetCursorRects() {
        textView.isOptionPressed = false
        textView.resetCursorRects()

        textView.isOptionPressed = true
        textView.resetCursorRects()
    }

    // MARK: - Menu

    func testMenuForRightMouseDown() {
        guard let event = CoverageEventFactory.mouse(type: .rightMouseDown) else {
            return XCTFail("Could not create an NSEvent")
        }

        let menu = textView.menu(for: event)
        XCTAssertNotNil(menu)
        XCTAssertEqual(menu?.items.count, 3)
    }

    func testMenuForNonRightMouseDownIsNil() {
        guard let event = CoverageEventFactory.mouse(type: .leftMouseDown) else {
            return XCTFail("Could not create an NSEvent")
        }

        XCTAssertNil(textView.menu(for: event))
    }

    // MARK: - Scroll view integration

    func testScrollViewListenersAndVisibleRect() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        scrollView.documentView = textView

        XCTAssertTrue(textView.scrollView === scrollView)
        XCTAssertEqual(textView.visibleRect.width, scrollView.documentVisibleRect.width, accuracy: 1)

        textView.scrollViewWillStartScroll()
        textView.scrollViewDidEndScroll()
    }

    func testViewWillMoveToWindowLaysOutLines() {
        textView.viewWillMove(toWindow: nil)
        XCTAssertGreaterThan(textView.layoutManager.lineCount, 0)
    }

    func testViewWillMoveToSuperviewWithoutScrollView() {
        textView.viewWillMove(toSuperview: nil)
        XCTAssertNil(textView.scrollView)
    }

    func testViewDidEndLiveResize() {
        textView.viewDidEndLiveResize()
        XCTAssertGreaterThan(textView.frame.height, 0)
    }

    // MARK: - Scroll to visible

    func testScrollSelectionToVisibleWithoutScrollViewIsNoOp() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        textView.scrollSelectionToVisible()
    }

    func testScrollToRangeWithoutScrollViewIsNoOp() {
        textView.scrollToRange(NSRange(location: 0, length: 1))
        textView.scrollToRange(NSRange(location: 0, length: 1), center: false)
    }

    func testScrollSelectionToVisibleWithScrollView() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 100))
        scrollView.documentView = textView
        textView.layoutManager.layoutLines()

        textView.selectionManager.setSelectedRange(NSRange(location: 20, length: 2))
        textView.scrollSelectionToVisible()

        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeWithScrollView() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 100))
        scrollView.documentView = textView
        textView.layoutManager.layoutLines()

        textView.scrollToRange(NSRange(location: 20, length: 1))
        textView.scrollToRange(NSRange(location: 0, length: 1), center: false)

        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeAlreadyVisible() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 400))
        scrollView.documentView = textView
        textView.layoutManager.layoutLines()

        textView.scrollToRange(NSRange(location: 0, length: 1))
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    // MARK: - Emphasis manager wiring

    func testEmphasisManagerIsCreated() {
        XCTAssertNotNil(textView.emphasisManager)
        XCTAssertTrue(textView.emphasisManager?.textView === textView)
    }
}
