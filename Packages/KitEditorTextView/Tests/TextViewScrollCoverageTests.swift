import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextView+ScrollToVisible.swift`, which only does work when the text view is
/// installed as the document view of an `NSScrollView`.
@MainActor
final class TextViewScrollCoverageTests: XCTestCase {
    private var textView: TextView!
    private var scrollView: NSScrollView!
    private let longText = (0..<60).map { "Line number \($0)" }.joined(separator: "\n")

    override func setUp() {
        super.setUp()
        textView = TextView(string: longText, wrapLines: false)
        textView.frame = NSRect(x: 0, y: 0, width: 500, height: 2_000)
        textView.layoutSubtreeIfNeeded()
        textView.layoutManager.layoutLines()

        scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 60))
        scrollView.documentView = textView
    }

    override func tearDown() {
        textView?.selectionManager.removeCursors()
        textView?.selectionManager.cursorTimer.stopTimer()
        textView?.disableMouseAutoscrollTimer()
        scrollView?.documentView = nil
        scrollView = nil
        textView = nil
        super.tearDown()
    }

    private func prepareCursorSelection(at offset: Int) {
        // `updateSelectionViews` early-returns unless the view is the first responder, and it is what
        // populates `TextSelection.boundingRect`.
        textView.isFirstResponder = true
        textView.selectionManager.setSelectedRange(NSRange(location: offset, length: 0))
        textView.selectionManager.updateSelectionViews()
    }

    func testScrollSelectionToVisibleScrollsToCursor() {
        XCTAssertTrue(textView.scrollView === scrollView)
        prepareCursorSelection(at: longText.count - 1)
        XCTAssertNotEqual(textView.selectionManager.textSelections.first?.boundingRect, .zero)

        textView.scrollSelectionToVisible()
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollSelectionToVisibleWithNonEmptySelection() {
        textView.isFirstResponder = true
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 40))
        textView.selectionManager.updateSelectionViews()
        textView.scrollSelectionToVisible()
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollSelectionToVisibleWithoutSelection() {
        textView.selectionManager.setSelectedRanges([])
        textView.scrollSelectionToVisible()
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeOutsideVisibleRectCenters() {
        let offset = longText.count - 1
        let rect = textView.layoutManager.rectForOffset(offset)!
        XCTAssertFalse(textView.visibleRect.contains(rect))
        textView.scrollToRange(NSRange(location: offset, length: 1))
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeOutsideVisibleRectAlignsTopLeft() {
        let offset = longText.count - 1
        textView.scrollToRange(NSRange(location: offset, length: 1), center: false)
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeAlreadyVisibleReturnsEarly() {
        let rect = textView.layoutManager.rectForOffset(0)!
        XCTAssertTrue(textView.visibleRect.contains(rect))
        textView.scrollToRange(NSRange(location: 0, length: 1))
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeWithUnresolvableOffset() {
        textView.scrollToRange(NSRange(location: 10_000_000, length: 1))
        XCTAssertTrue(textView.scrollView === scrollView)
    }

    func testScrollToRangeWithoutScrollView() {
        scrollView.documentView = nil
        textView.scrollToRange(NSRange(location: 0, length: 1))
        XCTAssertNil(textView.scrollView)
    }

    func testScrollSelectionToVisibleWithoutScrollView() {
        scrollView.documentView = nil
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 5))
        textView.scrollSelectionToVisible()
        XCTAssertNil(textView.scrollView)
    }

    func testScrollSelectionToVisibleWithWrappingLines() {
        let wrapping = TextView(string: longText, wrapLines: true)
        wrapping.frame = NSRect(x: 0, y: 0, width: 500, height: 2_000)
        let wrapper = NSScrollView(frame: NSRect(x: 0, y: 0, width: 60, height: 40))
        wrapper.documentView = wrapping
        wrapping.layoutSubtreeIfNeeded()
        wrapping.layoutManager.layoutLines()

        wrapping.isFirstResponder = true
        wrapping.selectionManager.setSelectedRange(NSRange(location: longText.count - 1, length: 0))
        wrapping.selectionManager.updateSelectionViews()
        wrapping.scrollSelectionToVisible()

        wrapping.selectionManager.removeCursors()
        wrapping.selectionManager.cursorTimer.stopTimer()
        wrapper.documentView = nil
    }
}
