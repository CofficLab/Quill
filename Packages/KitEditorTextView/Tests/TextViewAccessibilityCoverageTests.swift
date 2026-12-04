import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextView+Accessibility.swift`.
///
/// Every accessor is an `open override` of an `NSView` accessibility method, so each one can be
/// invoked directly without an accessibility client.
@MainActor
final class TextViewAccessibilityCoverageTests: XCTestCase {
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

    // MARK: - Element metadata

    func testIsAccessibilityElementAndEnabled() {
        XCTAssertTrue(textView.isAccessibilityElement())
        XCTAssertTrue(textView.isAccessibilityEnabled())
    }

    func testIsAccessibilityFocusedFollowsFirstResponderFlag() {
        XCTAssertFalse(textView.isAccessibilityFocused())

        textView.isFirstResponder = true
        XCTAssertTrue(textView.isAccessibilityFocused())
        textView.isFirstResponder = false
    }

    func testSetAccessibilityFocusedWithoutWindowDoesNotCrash() {
        // `window` is nil in a unit test, so `makeFirstResponder` is never reached.
        textView.setAccessibilityFocused(true)
        XCTAssertFalse(textView.isFirstResponder)
    }

    func testSetAccessibilityFocusedIsIgnoredWhenAlreadyFirstResponder() {
        textView.isFirstResponder = true
        textView.setAccessibilityFocused(true)
        XCTAssertTrue(textView.isFirstResponder)
        textView.isFirstResponder = false
    }

    func testAccessibilityLabelAndRole() {
        XCTAssertEqual(textView.accessibilityLabel(), "Text Editor")
        XCTAssertEqual(textView.accessibilityRole(), .textArea)
    }

    func testAccessibilityValueReadsString() {
        XCTAssertEqual(textView.accessibilityValue() as? String, sampleText)
    }

    func testSetAccessibilityValueReplacesString() {
        textView.setAccessibilityValue("New Value")
        XCTAssertEqual(textView.string, "New Value")
    }

    func testSetAccessibilityValueIgnoresNonString() {
        textView.setAccessibilityValue(42)
        XCTAssertEqual(textView.string, sampleText)

        textView.setAccessibilityValue(nil)
        XCTAssertEqual(textView.string, sampleText)
    }

    // MARK: - Contents

    func testAccessibilityStringForRange() {
        XCTAssertEqual(textView.accessibilityString(for: NSRange(location: 0, length: 5)), "Hello")
        XCTAssertEqual(textView.accessibilityString(for: NSRange(location: 11, length: 1)), "\n")
    }

    func testAccessibilityStringForOutOfBoundsRangeIsNil() {
        XCTAssertNil(textView.accessibilityString(for: NSRange(location: 0, length: 5_000)))
        XCTAssertNil(textView.accessibilityString(for: NSRange(location: 5_000, length: 1)))
    }

    func testAccessibilityNumberOfCharacters() {
        XCTAssertEqual(textView.accessibilityNumberOfCharacters(), sampleText.count)
    }

    func testAccessibilityVisibleCharacterRange() {
        XCTAssertEqual(textView.accessibilityVisibleCharacterRange(), textView.visibleTextRange)
    }

    // MARK: - Selections

    func testAccessibilitySelectedTextRangeWithNoSelections() {
        textView.selectionManager.setSelectedRanges([])
        XCTAssertEqual(textView.accessibilitySelectedTextRange(), .notFound)
        XCTAssertNil(textView.accessibilitySelectedText())
    }

    func testAccessibilitySelectedTextRangeWithEmptySelection() {
        textView.selectionManager.setSelectedRange(NSRange(location: 3, length: 0))
        XCTAssertEqual(textView.accessibilitySelectedTextRange(), NSRange(location: 3, length: 0))
        XCTAssertEqual(textView.accessibilitySelectedText(), "")
    }

    func testAccessibilitySelectedTextRangeWithNonEmptySelection() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 5))
        XCTAssertEqual(textView.accessibilitySelectedTextRange(), NSRange(location: 0, length: 5))
        XCTAssertEqual(textView.accessibilitySelectedText(), "Hello")
    }

    func testAccessibilitySelectedTextRanges() {
        textView.selectionManager.setSelectedRanges([
            NSRange(location: 0, length: 5),
            NSRange(location: 12, length: 6)
        ])
        let ranges = textView.accessibilitySelectedTextRanges()
        XCTAssertEqual(ranges?.count, 2)
        XCTAssertEqual(ranges?.first as? NSRange, NSRange(location: 0, length: 5))
    }

    func testAccessibilityInsertionPointLineNumber() {
        textView.selectionManager.setSelectedRange(NSRange(location: 0, length: 0))
        XCTAssertEqual(textView.accessibilityInsertionPointLineNumber(), 0)

        textView.selectionManager.setSelectedRange(NSRange(location: 13, length: 0))
        XCTAssertEqual(textView.accessibilityInsertionPointLineNumber(), 1)
    }

    func testAccessibilityInsertionPointLineNumberWithoutSelection() {
        textView.selectionManager.setSelectedRanges([])
        XCTAssertEqual(textView.accessibilityInsertionPointLineNumber(), -1)
    }

    func testSetAccessibilitySelectedTextRange() {
        textView.setAccessibilitySelectedTextRange(NSRange(location: 2, length: 3))
        XCTAssertEqual(textView.selectionManager.textSelections.map(\.range), [NSRange(location: 2, length: 3)])
    }

    func testSetAccessibilitySelectedTextRanges() {
        textView.setAccessibilitySelectedTextRanges([
            NSRange(location: 0, length: 2) as NSValue,
            NSRange(location: 6, length: 2) as NSValue
        ])
        XCTAssertEqual(textView.selectionManager.textSelections.count, 2)

        textView.setAccessibilitySelectedTextRanges(nil)
        XCTAssertEqual(textView.selectionManager.textSelections.count, 0)
    }

    // MARK: - Text ranges

    func testAccessibilityRangeForLine() {
        let first = textView.accessibilityRange(forLine: 0)
        XCTAssertEqual(first.location, 0)
        XCTAssertGreaterThan(first.length, 0)

        let second = textView.accessibilityRange(forLine: 1)
        XCTAssertGreaterThan(second.location, 0)
    }

    func testAccessibilityRangeForInvalidLine() {
        XCTAssertEqual(textView.accessibilityRange(forLine: -1), .zero)
        XCTAssertEqual(textView.accessibilityRange(forLine: 999), .zero)
    }

    func testAccessibilityRangeForPoint() {
        let range = textView.accessibilityRange(for: NSPoint(x: 10, y: 5))
        XCTAssertEqual(range.length, 0)
        XCTAssertGreaterThanOrEqual(range.location, 0)
    }

    func testAccessibilityRangeForPointOutsideDocument() {
        XCTAssertEqual(textView.accessibilityRange(for: NSPoint(x: -10_000, y: -10_000)), .zero)
    }

    func testAccessibilityRangeForIndex() {
        XCTAssertEqual(textView.accessibilityRange(for: 0), NSRange(location: 0, length: 1))
        XCTAssertEqual(textView.accessibilityRange(for: 3), NSRange(location: 3, length: 1))
    }

    func testAccessibilityRangeForOutOfBoundsIndex() {
        XCTAssertEqual(textView.accessibilityRange(for: sampleText.count + 100), .notFound)
    }

    func testAccessibilityLineForIndex() {
        XCTAssertEqual(textView.accessibilityLine(for: 0), 0)
        XCTAssertEqual(textView.accessibilityLine(for: 13), 1)
    }

    func testAccessibilityLineForOutOfBoundsIndex() {
        XCTAssertEqual(textView.accessibilityLine(for: sampleText.count + 100), -1)
    }

    // MARK: - Frames

    func testAccessibilityFrameForRange() {
        let frame = textView.accessibilityFrame(for: NSRange(location: 0, length: 5))
        XCTAssertGreaterThan(frame.width, 0)
        XCTAssertGreaterThan(frame.height, 0)
    }

    func testAccessibilityFrameForEmptyRange() {
        XCTAssertEqual(textView.accessibilityFrame(for: NSRange(location: 3, length: 0)), .zero)
    }

    func testAccessibilityFrameForOutOfBoundsRange() {
        XCTAssertEqual(textView.accessibilityFrame(for: NSRange(location: 0, length: 5_000)), .zero)
    }
}
