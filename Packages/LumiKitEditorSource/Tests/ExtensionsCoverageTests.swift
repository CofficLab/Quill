import XCTest
import AppKit
import SwiftUI
import TextStory
import EditorTextView
import SwiftTreeSitter
@testable import EditorSource

/// Coverage for the small, dependency-free extension helpers.
final class ExtensionsCoverageTests: XCTestCase {
    // MARK: - Range + Length

    func testRangeLengthAndLastIndex() {
        XCTAssertEqual((2..<7).length, 5)
        XCTAssertEqual((2..<7).lastIndex, 6)
        XCTAssertEqual((2..<2).lastIndex, 2)
        XCTAssertEqual(Range(lowerBound: 3, length: 4), 3..<7)
    }

    // MARK: - NSRange + isEmpty / intRange / TSRange

    func testNSRangeIntRange() {
        XCTAssertEqual(NSRange(location: 2, length: 3).intRange, 2..<5)
        XCTAssertEqual(NSRange(location: 0, length: 0).intRange, 0..<0)
    }

    func testTreeSitterEndLocationAndByteOffsets() {
        XCTAssertEqual(NSRange(location: 3, length: 5).treeSitterEndLocation, 8)
        XCTAssertNil(NSRange(location: -1, length: 5).treeSitterEndLocation)
        XCTAssertNil(NSRange(location: 0, length: -1).treeSitterEndLocation)
        XCTAssertNil(NSRange(location: Int.max, length: 1).treeSitterEndLocation)

        XCTAssertEqual(Int(4).treeSitterUTF16ByteOffset, 8)
        XCTAssertNil(Int(-1).treeSitterUTF16ByteOffset)
        XCTAssertNil(Int(Int.max).treeSitterUTF16ByteOffset)
    }

    func testTSRange() {
        let range = NSRange(location: 3, length: 5)
        XCTAssertEqual(range.tsRange?.bytes, 6..<16)
        XCTAssertNil(NSRange(location: -1, length: 5).tsRange)
    }

    // MARK: - IndexSet + NSRange

    func testIndexSetNSRangeHelpers() {
        var set = IndexSet(integersIn: NSRange(location: 2, length: 3))
        XCTAssertEqual(set, IndexSet(2...4))

        set.insert(integersIn: NSRange(location: 10, length: 2))
        XCTAssertTrue(set.contains(integersIn: NSRange(location: 10, length: 2)))
        XCTAssertFalse(set.contains(integersIn: NSRange(location: 20, length: 2)))

        set.remove(integersIn: NSRange(location: 2, length: 3))
        XCTAssertFalse(set.contains(integersIn: NSRange(location: 2, length: 3)))
        XCTAssertTrue(set.contains(integersIn: NSRange(location: 10, length: 2)))
    }

    // MARK: - String helpers

    func testStringGroupsForRegex() {
        XCTAssertEqual("key=value".groups(for: "(\\w+)=(\\w+)"), ["key", "value"])
        XCTAssertEqual("abc".groups(for: "(\\d+)"), nil)
        XCTAssertNil("abc".groups(for: "["))
        XCTAssertEqual("a".groups(for: "(a)"), ["a"])
    }

    func testNativeUTF16Encoding() {
        let encoding = String.nativeUTF16Encoding
        XCTAssertTrue(encoding == .utf16LittleEndian || encoding == .utf16BigEndian)
    }

    func testStringNSRangeSubscriptOutOfBoundsReturnsNil() {
        let string = "hello"
        XCTAssertEqual(string[NSRange(location: 1, length: 3)], "ell")
        XCTAssertNil(string[NSRange(location: 0, length: 99)])
        XCTAssertNil(string[NSRange(location: -1, length: 2)])
    }

    func testGrammarIdTagFilter() {
        XCTAssertTrue("html".shouldProcessTags())
        XCTAssertTrue("javascript".shouldProcessTags())
        XCTAssertTrue("typescript".shouldProcessTags())
        XCTAssertTrue("jsx".shouldProcessTags())
        XCTAssertTrue("tsx".shouldProcessTags())
        XCTAssertFalse("swift".shouldProcessTags())
        XCTAssertFalse("".shouldProcessTags())
    }

    // MARK: - TextStory helpers

    func testTextMutationIsEmpty() {
        XCTAssertTrue(TextMutation(string: "", range: NSRange(location: 0, length: 0), limit: 10).isEmpty)
        XCTAssertFalse(TextMutation(delete: NSRange(location: 0, length: 1), limit: 10).isEmpty)
        XCTAssertFalse(TextMutation(insert: "a", at: 0, limit: 10).isEmpty)
    }

    func testNSStringTextStoringConformance() {
        let string = "abcdef" as NSString

        XCTAssertEqual(string.substring(from: NSRange(location: 1, length: 2)), "bc")
        // `applyMutation` is a no-op on an immutable `NSString`; assert it does not throw or crash.
        string.applyMutation(TextMutation(insert: "x", at: 0, limit: 6))
        XCTAssertEqual(string.substring(from: NSRange(location: 0, length: 6)), "abcdef")
    }

    // MARK: - Geometry / AppKit helpers

    func testNSRectTransform() {
        let rect = NSRect(x: 1, y: 2, width: 3, height: 4)

        XCTAssertEqual(rect.transform(), rect)
        XCTAssertEqual(
            rect.transform(x: 1, y: 1, width: 1, height: 1),
            NSRect(x: 2, y: 3, width: 4, height: 5)
        )
        XCTAssertEqual(
            rect.transform(width: -3),
            NSRect(x: 1, y: 2, width: 0, height: 4)
        )
    }

    func testNSEdgeInsetsHelpersAndEquatable() {
        let insets = NSEdgeInsets(top: 1, left: 2, bottom: 3, right: 4)

        XCTAssertEqual(insets.vertical, 4)
        XCTAssertEqual(insets.horizontal, 6)
        XCTAssertTrue(insets == NSEdgeInsets(top: 1, left: 2, bottom: 3, right: 4))
        XCTAssertFalse(insets == NSEdgeInsets(top: 9, left: 2, bottom: 3, right: 4))
        XCTAssertFalse(insets == NSEdgeInsets(top: 1, left: 9, bottom: 3, right: 4))
    }

    func testNSFontRulerFontAndCharWidth() {
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)

        XCTAssertGreaterThan(font.charWidth, 0)
        let ruler = font.rulerFont
        XCTAssertGreaterThan(ruler.pointSize, 0)
    }

    func testNSColorLightDark() {
        let color = NSColor(light: .red, dark: .blue)
        XCTAssertNotNil(color)

        var light: NSColor?
        var dark: NSColor?
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            light = color.usingColorSpace(.deviceRGB)
        }
        NSAppearance(named: .darkAqua)?.performAsCurrentDrawingAppearance {
            dark = color.usingColorSpace(.deviceRGB)
        }
        XCTAssertNotNil(light)
        XCTAssertNotNil(dark)
    }

    func testScrollViewPercentScrolledAndMaxOrigin() {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        let documentView = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 400))
        scrollView.documentView = documentView

        let expectedMax = (documentView.frame.height + scrollView.contentInsets.vertical)
            - scrollView.documentVisibleRect.height
        XCTAssertEqual(scrollView.documentMaxOriginY, expectedMax, accuracy: 0.001)
        XCTAssertEqual(scrollView.percentScrolled, 0, accuracy: 0.001)
    }

    // MARK: - NSBezierPath rounded corners

    func testBezierPathCornersOptionSet() {
        XCTAssertEqual(NSBezierPath.Corners.topLeft.rawValue, 1)
        XCTAssertEqual(NSBezierPath.Corners.bottomLeft.rawValue, 2)
        XCTAssertEqual(NSBezierPath.Corners.topRight.rawValue, 4)
        XCTAssertEqual(NSBezierPath.Corners.bottomRight.rawValue, 8)
        XCTAssertTrue(NSBezierPath.Corners.all.contains(.topLeft))
        XCTAssertTrue(NSBezierPath.Corners.all.contains(.bottomRight))
        XCTAssertFalse(NSBezierPath.Corners.topLeft.contains(.bottomLeft))
    }

    func testBezierPathRoundedCornersEveryCombination() {
        let rect = NSRect(x: 0, y: 0, width: 40, height: 40)
        let allOptions: [NSBezierPath.Corners] = [
            [],
            .topLeft,
            .bottomLeft,
            .topRight,
            .bottomRight,
            [.topLeft, .bottomLeft],
            [.topLeft, .topRight],
            [.bottomLeft, .bottomRight],
            [.topRight, .bottomRight],
            [.topLeft, .bottomRight],
            [.bottomLeft, .topRight],
            .all
        ]

        for corners in allOptions {
            let path = NSBezierPath(rect: rect, roundedCorners: corners, cornerRadius: 6)
            XCTAssertFalse(path.isEmpty, "Empty path for corners \(corners.rawValue)")
        }
    }

    func testBezierPathRoundedCornersClampsRadius() {
        let rect = NSRect(x: 0, y: 0, width: 10, height: 10)
        let path = NSBezierPath(rect: rect, roundedCorners: .all, cornerRadius: 100)

        XCTAssertFalse(path.isEmpty)
    }

    func testBezierPathRoundingRectCapCombinations() {
        let rect = NSRect(x: 0, y: 0, width: 20, height: 20)

        XCTAssertFalse(NSBezierPath(roundingRect: rect, capTop: true, capBottom: true, cornerRadius: 4).isEmpty)
        XCTAssertFalse(NSBezierPath(roundingRect: rect, capTop: false, capBottom: true, cornerRadius: 4).isEmpty)
        XCTAssertFalse(NSBezierPath(roundingRect: rect, capTop: true, capBottom: false, cornerRadius: 4).isEmpty)
        XCTAssertFalse(NSBezierPath(roundingRect: rect, capTop: false, capBottom: false, cornerRadius: 4).isEmpty)
    }

    // MARK: - Color + Hex

    func testSwiftUIColorHexRoundTrip() {
        let color = Color(hex: 0x112233)

        XCTAssertEqual(color.hex, 0x112233)
        XCTAssertEqual(color.hexString, "#112233")
        XCTAssertEqual(color.alphaComponent, 1.0, accuracy: 0.001)
    }

    func testSwiftUIColorHexStringInit() {
        let color = Color(hex: "#1D2E3F")

        XCTAssertEqual(color.hex, 0x1D2E3F)
    }

    func testSwiftUIColorHexWithAlpha() {
        let color = Color(hex: 0xFF0000, alpha: 0.5)

        XCTAssertEqual(color.hex, 0xFF0000)
        XCTAssertEqual(color.alphaComponent, 0.5, accuracy: 0.01)
    }

    func testNSColorHexRoundTrip() {
        let color = NSColor(hex: 0x112233)

        XCTAssertEqual(color.hex, 0x112233)
        XCTAssertEqual(color.hexString, "#112233")
    }

    func testNSColorHexStringInit() {
        let color = NSColor(hex: "#1D2E3F", alpha: 0.5)

        XCTAssertEqual(color.hex, 0x1D2E3F)
        XCTAssertEqual(color.alphaComponent, 0.5, accuracy: 0.01)
    }
}

/// Coverage for extension helpers that need a real `TextView`.
@MainActor
final class TextViewExtensionsCoverageTests: XCTestCase {
    func testInputEditFromTextViewRange() {
        let textView = EditorHighlightTestSupport.makeTextViewInScrollView(
            text: "let a = 1\nlet b = 2\n"
        )

        let edit = InputEdit(
            range: NSRange(location: 0, length: 5),
            delta: 2,
            oldEndPoint: .zero,
            textView: textView
        )

        XCTAssertNotNil(edit)
        XCTAssertEqual(edit?.startByte, 0)
        XCTAssertEqual(edit?.oldEndByte, 10)
        XCTAssertEqual(edit?.newEndByte, 14)
    }

    func testInputEditPureInsertion() {
        let textView = EditorHighlightTestSupport.makeTextViewInScrollView(text: "abcdef")

        let edit = InputEdit(
            range: NSRange(location: 3, length: 0),
            delta: 3,
            oldEndPoint: .zero,
            textView: textView
        )

        XCTAssertNotNil(edit)
        XCTAssertEqual(edit?.startByte, 6)
        XCTAssertEqual(edit?.oldEndByte, 6)
        XCTAssertEqual(edit?.newEndByte, 12)
    }

    func testCreateReadBlockReturnsDocumentData() {
        let textView = EditorHighlightTestSupport.makeTextViewInScrollView(text: "hello world")
        let readBlock = textView.createReadBlock()

        let data = readBlock(0, .zero)
        XCTAssertNotNil(data)
        XCTAssertEqual(data?.count, "hello world".utf16.count * 2)

        // Beyond the end of the document returns nothing.
        XCTAssertNil(readBlock(textView.documentRange.length * 2 + 2, .zero))
    }

    func testCreateReadCallbackReturnsSubstring() {
        let textView = EditorHighlightTestSupport.makeTextViewInScrollView(text: "hello world")
        let provider = textView.createReadCallback()

        XCTAssertEqual(provider(NSRange(location: 0, length: 5), .zero..<Point.zero), "hello")
    }
}
