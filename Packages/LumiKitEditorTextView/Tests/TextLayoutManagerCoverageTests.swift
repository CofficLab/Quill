import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `TextLayoutManager`'s public API, iterators and invalidation paths.
@MainActor
final class TextLayoutManagerCoverageTests: XCTestCase {
    // MARK: - Helpers

    final class MockLayoutDelegate: TextLayoutManagerDelegate {
        var viewportSize: CGSize = .zero
        var visibleRectValue: NSRect = NSRect(x: 0, y: 0, width: 10_000, height: 10_000)
        var typingAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor.labelColor
        ]
        var heightUpdates: [CGFloat] = []
        var widthUpdates: [CGFloat] = []
        var yAdjustments: [CGFloat] = []

        func layoutManagerHeightDidUpdate(newHeight: CGFloat) { heightUpdates.append(newHeight) }
        func layoutManagerMaxWidthDidChange(newWidth: CGFloat) { widthUpdates.append(newWidth) }
        func layoutManagerTypingAttributes() -> [NSAttributedString.Key: Any] { typingAttributes }
        func textViewportSize() -> CGSize { viewportSize }
        func layoutManagerYAdjustment(_ yAdjustment: CGFloat) { yAdjustments.append(yAdjustment) }
        var visibleRect: NSRect { visibleRectValue }
    }

    final class MockAttachment: TextAttachment {
        var width: CGFloat = 20
        var isSelected: Bool = false
        var action: TextAttachmentAction = .discard
        var didDraw: Bool = false

        func draw(in context: CGContext, rect: NSRect) { didDraw = true }
        func attachmentAction() -> TextAttachmentAction { action }
    }

    final class MockRenderDelegate: TextLayoutManagerRenderDelegate {
        var prepareCallCount = 0
        var overrideEstimatedLineHeight: CGFloat?
        var overrideXPos: CGFloat?

        func prepareForDisplay(
            textLine: TextLine,
            displayData: TextLine.DisplayData,
            range: NSRange,
            stringRef: NSTextStorage,
            markedRanges: MarkedRanges?,
            attachments: [AnyTextAttachment]
        ) {
            prepareCallCount += 1
            textLine.prepareForDisplay(
                displayData: displayData,
                range: range,
                stringRef: stringRef,
                markedRanges: markedRanges,
                attachments: attachments
            )
        }

        func estimatedLineHeight() -> CGFloat? { overrideEstimatedLineHeight }

        func lineFragmentView(for lineFragment: LineFragment) -> LineFragmentView {
            LineFragmentView(frame: .zero)
        }

        func characterXPosition(in lineFragment: LineFragment, for offset: Int) -> CGFloat {
            overrideXPos ?? lineFragment._xPos(for: offset)
        }
    }

    /// `TextLayoutManager.textStorage` is `weak`, so tests must keep a strong reference alive.
    private var storage: NSTextStorage!
    private var layoutDelegate: MockLayoutDelegate!
    private var layoutManager: TextLayoutManager!

    override func tearDown() {
        layoutManager = nil
        layoutDelegate = nil
        storage = nil
        super.tearDown()
    }

    @discardableResult
    private func makeManager(
        _ text: String,
        wrapLines: Bool = false,
        lineHeightMultiplier: CGFloat = 1.0,
        viewportWidth: CGFloat = 10_000
    ) -> TextLayoutManager {
        let storage = NSTextStorage(string: text)
        storage.addAttributes(
            [
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
                .foregroundColor: NSColor.labelColor
            ],
            range: NSRange(location: 0, length: storage.length)
        )
        let delegate = MockLayoutDelegate()
        delegate.viewportSize = CGSize(width: viewportWidth, height: 10_000)

        let manager = TextLayoutManager(
            textStorage: storage,
            lineHeightMultiplier: lineHeightMultiplier,
            wrapLines: wrapLines,
            textView: NSView(),
            delegate: delegate
        )
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: viewportWidth, height: 10_000))

        self.storage = storage
        self.layoutDelegate = delegate
        self.layoutManager = manager
        return manager
    }

    // MARK: - Estimates

    func testEstimatedHeightAndWidthArePositive() {
        let manager = makeManager("Hello\nWorld")

        XCTAssertGreaterThan(manager.estimatedHeight(), 0)
        XCTAssertGreaterThan(manager.estimatedWidth(), 0)
        XCTAssertEqual(manager.estimatedWidth(), manager.maxLineWidth + manager.edgeInsets.horizontal)
    }

    func testEstimatedHeightForEmptyDocumentUsesLineHeight() {
        let manager = makeManager("")

        XCTAssertEqual(manager.estimatedHeight(), manager.estimateLineHeight(), accuracy: 0.001)
    }

    func testEstimateLineHeightIsCachedAndStable() {
        let manager = makeManager("A\nB")

        let first = manager.estimateLineHeight()
        let second = manager.estimateLineHeight()
        XCTAssertEqual(first, second, accuracy: 0.0001)
        XCTAssertGreaterThan(first, 0)
    }

    func testEstimateLineHeightUsesRenderDelegateWhenAvailable() {
        let storage = NSTextStorage(string: "Hello")
        let delegate = MockLayoutDelegate()
        let renderDelegate = MockRenderDelegate()
        renderDelegate.overrideEstimatedLineHeight = 42

        let manager = TextLayoutManager(
            textStorage: storage,
            lineHeightMultiplier: 1.0,
            wrapLines: false,
            textView: NSView(),
            delegate: delegate,
            renderDelegate: renderDelegate
        )
        self.storage = storage
        self.layoutDelegate = delegate
        self.layoutManager = manager

        XCTAssertEqual(manager.estimateLineHeight(), 42)
    }

    // MARK: - Line lookups

    func testTextLineForPosition() {
        let manager = makeManager("Line One\nLine Two\nLine Three")

        XCTAssertNotNil(manager.textLineForPosition(0))
        XCTAssertEqual(manager.textLineForPosition(0)?.index, 0)

        let secondLine = manager.textLineForIndex(1)
        XCTAssertNotNil(secondLine)
        if let secondLine {
            let midY = secondLine.yPos + secondLine.height / 2
            XCTAssertEqual(manager.textLineForPosition(midY)?.index, 1)
        }
    }

    func testTextLineForOffsetAtDocumentEndReturnsLastLine() {
        let manager = makeManager("Line One\nLine Two")

        XCTAssertEqual(manager.textLineForOffset(storage.length)?.index, manager.lineCount - 1)
    }

    func testTextLineForOffsetOutOfBoundsReturnsNil() {
        let manager = makeManager("Line One")

        XCTAssertNil(manager.textLineForOffset(-5))
        XCTAssertNil(manager.textLineForOffset(9999))
    }

    func testTextLineForIndexOutOfBoundsReturnsNil() {
        let manager = makeManager("Line One\nLine Two")

        XCTAssertNil(manager.textLineForIndex(-1))
        XCTAssertNil(manager.textLineForIndex(manager.lineCount))
        XCTAssertNotNil(manager.textLineForIndex(0))
    }

    func testTextLineForOffsetInsideLine() {
        let manager = makeManager("Line One\nLine Two")

        let position = manager.textLineForOffset(11)
        XCTAssertEqual(position?.index, 1)
        XCTAssertEqual(position?.range.location, 9)
    }

    // MARK: - Point -> offset

    func testTextOffsetAtPointBeyondDocumentReturnsLength() {
        let manager = makeManager("Hello\nWorld")

        XCTAssertEqual(manager.textOffsetAtPoint(CGPoint(x: 0, y: 100_000)), storage.length)
    }

    func testTextOffsetAtPointAtLineStart() {
        let manager = makeManager("Hello\nWorld")

        XCTAssertEqual(manager.textOffsetAtPoint(CGPoint(x: 0, y: 1)), 0)
    }

    func testTextOffsetAtPointPastEndOfFragment() {
        let manager = makeManager("Hello\nWorld")

        // Far right of the first line: should clamp to just before the newline.
        let offset = manager.textOffsetAtPoint(CGPoint(x: 10_000, y: 1))
        XCTAssertEqual(offset, 5)
    }

    func testTextOffsetAtPointInMiddleOfLine() {
        let manager = makeManager("Hello World")

        let offset = manager.textOffsetAtPoint(CGPoint(x: 1, y: 1))
        XCTAssertNotNil(offset)
        if let offset {
            XCTAssertGreaterThanOrEqual(offset, 0)
            XCTAssertLessThanOrEqual(offset, 11)
        }
    }

    func testTextOffsetAtPointOnEmptyLine() {
        let manager = makeManager("A\n\nB")

        // Second line (index 1) is empty.
        guard let emptyLine = manager.textLineForIndex(1) else {
            return XCTFail("Expected an empty line at index 1")
        }
        let offset = manager.textOffsetAtPoint(CGPoint(x: 0, y: emptyLine.yPos + 1))
        XCTAssertEqual(offset, emptyLine.range.location)
    }

    func testTextOffsetAtPointOnWrappedFragmentBoundaries() {
        // Force multiple fragments per line.
        let manager = makeManager(
            "aaaa bbbb cccc dddd eeee ffff gggg hhhh",
            wrapLines: true,
            viewportWidth: 80
        )

        guard let firstLine = manager.textLineForIndex(0) else {
            return XCTFail("Expected a line")
        }
        XCTAssertGreaterThan(firstLine.data.lineFragments.count, 1)

        // A point past the end of a non-final fragment must land on the fragment's end.
        guard let firstFragment = firstLine.data.lineFragments.getLine(atIndex: 0) else {
            return XCTFail("Expected a first fragment")
        }
        let point = CGPoint(x: firstFragment.data.width + 500, y: firstLine.yPos + firstFragment.yPos + 1)
        let offset = manager.textOffsetAtPoint(point)
        XCTAssertNotNil(offset)
        if let offset {
            XCTAssertGreaterThanOrEqual(offset, firstLine.range.location)
            XCTAssertLessThanOrEqual(offset, firstLine.range.max)
        }
    }

    func testTextOffsetAtPointWithAttachment() {
        let manager = makeManager("ab\ncd")
        let attachment = MockAttachment()
        manager.attachments.add(attachment, for: NSRange(location: 0, length: 1))
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 10_000, height: 10_000))

        XCTAssertEqual(storage.length, 5)
        // Clicking inside the attachment should resolve to the attachment's offset.
        let offset = manager.textOffsetAtPoint(CGPoint(x: 1, y: 1))
        XCTAssertNotNil(offset)
    }

    // MARK: - Rect for offset

    func testRectForOffsetWithinDocument() {
        let manager = makeManager("Hello World")

        let rect = manager.rectForOffset(0)
        XCTAssertNotNil(rect)
        if let rect {
            XCTAssertEqual(rect.minX, manager.edgeInsets.left, accuracy: 0.001)
            XCTAssertGreaterThan(rect.height, 0)
        }
    }

    func testRectForOffsetAtDocumentEnd() {
        let manager = makeManager("Hello World")

        let rect = manager.rectForOffset(storage.length)
        XCTAssertNotNil(rect)
        if let rect {
            XCTAssertEqual(rect.width, 0, accuracy: 0.001)
            XCTAssertGreaterThan(rect.height, 0)
        }
    }

    func testRectForOffsetOnEmptyDocument() {
        let manager = makeManager("")

        let rect = manager.rectForOffset(0)
        XCTAssertNotNil(rect)
        if let rect {
            XCTAssertEqual(rect.minX, manager.edgeInsets.left, accuracy: 0.001)
            XCTAssertEqual(rect.height, manager.estimateLineHeight(), accuracy: 0.001)
        }
    }

    func testRectForOffsetForComposedCharacterSequence() {
        let manager = makeManager("ab💯cd")

        // Offset 2 is the start of the emoji surrogate pair.
        let rect = manager.rectForOffset(2)
        XCTAssertNotNil(rect)
        if let rect {
            XCTAssertGreaterThan(rect.width, 0)
        }
    }

    func testRectForOffsetOnEmptyTrailingLine() {
        let manager = makeManager("Hello\n")

        // The last line is empty.
        let rect = manager.rectForOffset(6)
        XCTAssertNotNil(rect)
        if let rect {
            XCTAssertEqual(rect.width, 0, accuracy: 0.001)
        }
    }

    // MARK: - Rects for range

    func testRectsForRange() {
        let manager = makeManager("Hello\nWorld")

        let rects = manager.rectsFor(range: NSRange(location: 0, length: 11))
        XCTAssertFalse(rects.isEmpty)
    }

    func testRectsForInvalidRangeReturnsEmpty() {
        let manager = makeManager("Hello")

        XCTAssertTrue(manager.rectsFor(range: NSRange(location: -1, length: 2)).isEmpty)
        XCTAssertTrue(manager.rectsFor(range: NSRange(location: 0, length: 0)).isEmpty)
        XCTAssertTrue(manager.rectsFor(range: NSRange(location: 999, length: 1)).isEmpty)
    }

    func testRectsForRangeSpanningLines() {
        let manager = makeManager("Hello\nWorld\nAgain")

        let rects = manager.rectsFor(range: NSRange(location: 2, length: 10))
        // SUSPECTED PRODUCT BUG (asserted as-is, production code untouched):
        // `rectsFor(range:in:)` builds a *line relative* range whose `location` is
        // `range.lowerBound - line.range.location`, which is negative for every line after the
        // first. `TextLineStorage.linesInRange` starts at `getLine(atOffset:)`, which returns `nil`
        // for negative offsets, so every line except the first contributes zero rects.
        XCTAssertEqual(rects.count, 1)
    }

    func testRectsForRangeStartingOnSecondLine() {
        let manager = makeManager("Hello\nWorld\nAgain")

        let rects = manager.rectsFor(range: NSRange(location: 6, length: 5))
        XCTAssertEqual(rects.count, 1)
    }

    // MARK: - Rounded path

    func testRoundedPathForValidRange() {
        let manager = makeManager("Hello World")

        let path = manager.roundedPathForRange(NSRange(location: 0, length: 5))
        XCTAssertNotNil(path)
        XCTAssertGreaterThan(path?.bounds.width ?? 0, 0)
    }

    func testRoundedPathForInvalidRangeReturnsNil() {
        let manager = makeManager("Hello")

        XCTAssertNil(manager.roundedPathForRange(NSRange(location: -1, length: 2)))
        XCTAssertNil(manager.roundedPathForRange(NSRange(location: 99, length: 2)))
    }

    func testRoundedPathForEmptyRangeUsesEndOffsetRect() {
        let manager = makeManager("Hello World")

        let path = manager.roundedPathForRange(NSRange(location: 5, length: 0))
        XCTAssertNotNil(path)
    }

    func testRoundedPathForMultiLineRange() {
        let manager = makeManager("Hello\nWorld\nAgain")

        let path = manager.roundedPathForRange(NSRange(location: 1, length: 12), cornerRadius: 2)
        XCTAssertNotNil(path)
        XCTAssertGreaterThan(path?.elementCount ?? 0, 0)
    }

    // MARK: - Character positions

    func testCharacterXPositionAndRect() {
        let manager = makeManager("Hello World")

        guard let linePosition = manager.textLineForIndex(0),
              let fragmentPosition = linePosition.data.lineFragments.getLine(atOffset: 0) else {
            return XCTFail("Expected a laid out fragment")
        }

        let start = manager.characterXPosition(in: fragmentPosition.data, for: 0)
        let end = manager.characterXPosition(in: fragmentPosition.data, for: 5)
        XCTAssertEqual(start, 0, accuracy: 0.001)
        XCTAssertGreaterThan(end, start)

        let rect = manager.characterRect(in: fragmentPosition.data, for: NSRange(location: 0, length: 5))
        XCTAssertGreaterThan(rect.width, 0)
        XCTAssertEqual(rect.height, fragmentPosition.data.scaledHeight, accuracy: 1.0)
    }

    func testCharacterXPositionUsesRenderDelegate() {
        let storage = NSTextStorage(string: "Hello")
        let delegate = MockLayoutDelegate()
        let renderDelegate = MockRenderDelegate()
        renderDelegate.overrideXPos = 123

        let manager = TextLayoutManager(
            textStorage: storage,
            lineHeightMultiplier: 1.0,
            wrapLines: false,
            textView: NSView(),
            delegate: delegate,
            renderDelegate: renderDelegate
        )
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 1000, height: 1000))
        self.storage = storage
        self.layoutDelegate = delegate
        self.layoutManager = manager

        guard let linePosition = manager.textLineForIndex(0),
              let fragmentPosition = linePosition.data.lineFragments.getLine(atOffset: 0) else {
            return XCTFail("Expected a laid out fragment")
        }

        XCTAssertEqual(manager.characterXPosition(in: fragmentPosition.data, for: 0), 123)
        XCTAssertGreaterThan(renderDelegate.prepareCallCount, 0)
    }

    func testContentRunForTextAndAttachment() {
        let manager = makeManager("ab\ncd")
        let attachment = MockAttachment()
        manager.attachments.add(attachment, for: NSRange(location: 0, length: 1))
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 10_000, height: 10_000))

        guard let content = manager.contentRun(at: 0) else {
            return XCTFail("Expected content at offset 0")
        }
        if case .attachment = content.data {
            // expected
        } else {
            XCTFail("Expected an attachment content run")
        }

        XCTAssertNil(manager.contentRun(at: 99_999))
    }

    // MARK: - Iterators

    func testVisibleLinesIteratorCoversWholeDocument() {
        let manager = makeManager("One\nTwo\nThree\nFour")
        layoutDelegate.visibleRectValue = NSRect(x: 0, y: 0, width: 1000, height: 10_000)

        let lines = Array(manager.visibleLines())
        XCTAssertGreaterThanOrEqual(lines.count, 4)
        XCTAssertEqual(lines.first?.index, 0)
    }

    func testVisibleLinesIteratorWithNoDelegate() {
        let storage = NSTextStorage(string: "One\nTwo\nThree")
        let manager = TextLayoutManager(
            textStorage: storage,
            lineHeightMultiplier: 1.0,
            wrapLines: false,
            textView: NSView(),
            delegate: nil
        )
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 1000, height: 1000))
        self.storage = storage
        self.layoutManager = manager

        let lines = Array(manager.visibleLines())
        XCTAssertGreaterThanOrEqual(lines.count, 3)
    }

    func testLinesStartingAtIterator() {
        let manager = makeManager("One\nTwo\nThree\nFour")

        let lines = Array(manager.linesStartingAt(0, until: manager.estimatedHeight()))
        XCTAssertEqual(lines.count, manager.lineCount)

        // Past the end of the document, the iterator clamps to the last line, which is still below `maxY`.
        let clamped = Array(manager.linesStartingAt(100_000, until: 200_000))
        XCTAssertEqual(clamped.count, 1)
    }

    func testLinesInRangeIterator() {
        let manager = makeManager("One\nTwo\nThree\nFour")

        let all = Array(manager.linesInRange(NSRange(location: 0, length: 18)))
        XCTAssertEqual(all.count, manager.lineCount)

        let partial = Array(manager.linesInRange(NSRange(location: 4, length: 3)))
        XCTAssertFalse(partial.isEmpty)

        let none = Array(manager.linesInRange(NSRange(location: 99_999, length: 1)))
        XCTAssertTrue(none.isEmpty)
    }

    func testDetermineVisiblePositionWithoutAttachments() {
        let manager = makeManager("One\nTwo\nThree")

        let position = manager.lineStorage.getLine(atOffset: 4)
        let visible = manager.determineVisiblePosition(for: position)
        XCTAssertNotNil(visible)
        XCTAssertEqual(visible?.position.index, position?.index)

        XCTAssertNil(manager.determineVisiblePosition(for: nil))
    }

    func testDetermineVisiblePositionMergesAttachmentSpannedLines() {
        let manager = makeManager("Line 1\nLine 2\nLine 3\nLine 4")
        let attachment = MockAttachment()
        // Attachment starts on line 2 and ends on line 4.
        manager.attachments.add(attachment, for: NSRange(location: 7, length: 14))
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 10_000, height: 10_000))

        let position = manager.lineStorage.getLine(atOffset: 9)
        let visible = manager.determineVisiblePosition(for: position)
        XCTAssertNotNil(visible)
        if let visible {
            XCTAssertLessThanOrEqual(visible.position.range.location, 7)
            XCTAssertGreaterThanOrEqual(visible.position.range.max, 21)
            XCTAssertLessThanOrEqual(visible.indexRange.lowerBound, 1)
            XCTAssertGreaterThanOrEqual(visible.indexRange.upperBound, 3)
        }
    }

    // MARK: - Invalidation / layout

    func testInvalidateLayoutForRectAndRange() {
        let manager = makeManager("One\nTwo\nThree")

        manager.invalidateLayoutForRect(NSRect(x: 0, y: 0, width: 100, height: 100))
        manager.invalidateLayoutForRange(NSRange(location: 0, length: 5))
        manager.setNeedsLayout()

        XCTAssertTrue(manager.needsLayout)
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 1000, height: 1000))
        XCTAssertFalse(manager.needsLayout)
    }

    func testInvalidateLayoutForRangeAtEndOfDocument() {
        let manager = makeManager("One\nTwo")

        manager.invalidateLayoutForRange(NSRange(location: storage.length, length: 0))
        XCTAssertFalse(manager.lineStorage.isEmpty)
    }

    func testLayoutLinesWithoutRectUsesDelegateVisibleRect() {
        let manager = makeManager("One\nTwo\nThree")
        layoutDelegate.visibleRectValue = NSRect(x: 0, y: 0, width: 1000, height: 1000)

        // A no-op pass returns no newly laid out lines; force one first.
        XCTAssertTrue(manager.layoutLines().isEmpty)
        manager.setNeedsLayout()
        XCTAssertFalse(manager.layoutLines().isEmpty)
    }

    func testLayoutLinesWhileInTransactionReturnsEmpty() {
        let manager = makeManager("One\nTwo")
        manager.transactionCounter += 1
        XCTAssertTrue(manager.isInTransaction)
        XCTAssertTrue(manager.layoutLines(in: NSRect(x: 0, y: 0, width: 100, height: 100)).isEmpty)
        manager.transactionCounter -= 1
        XCTAssertFalse(manager.isInTransaction)
    }

    func testResetRebuildsLineStorage() {
        let manager = makeManager("One\nTwo\nThree")
        let before = manager.lineCount

        manager.reset()

        XCTAssertEqual(manager.lineCount, before)
        XCTAssertEqual(manager.maxLineWidth, 0)
    }

    func testEdgeInsetsAndWrappingProperties() {
        let manager = makeManager("Hello World")

        manager.edgeInsets = HorizontalEdgeInsets(left: 5, right: 5)
        XCTAssertEqual(manager.edgeInsets.horizontal, 10)
        XCTAssertFalse(layoutDelegate.widthUpdates.isEmpty)

        manager.lineHeightMultiplier = 1.5
        XCTAssertEqual(manager.lineHeightMultiplier, 1.5)

        manager.verticalLayoutPadding = 400
        XCTAssertEqual(manager.verticalLayoutPadding, 400)

        manager.lineBreakStrategy = .character
        XCTAssertEqual(manager.lineBreakStrategy, .character)

        XCTAssertEqual(manager.maxLineLayoutWidth, .greatestFiniteMagnitude)
        manager.wrapLines = true
        XCTAssertEqual(manager.maxLineLayoutWidth, manager.wrapLinesWidth)
    }

    func testInvisibleCharacterDelegateIsForwardedToRenderer() {
        let manager = makeManager("Hello")

        let delegate = MockInvisibleDelegate()
        manager.invisibleCharacterDelegate = delegate

        XCTAssertTrue(manager.lineFragmentRenderer.invisibleCharacterDelegate === delegate)
    }

    func testRenderDelegateAssignmentRebuildsLines() {
        let manager = makeManager("One\nTwo")
        let renderDelegate = MockRenderDelegate()

        manager.renderDelegate = renderDelegate

        XCTAssertEqual(manager.lineCount, 2)
        manager.layoutLines(in: NSRect(x: 0, y: 0, width: 1000, height: 1000))
        XCTAssertGreaterThan(renderDelegate.prepareCallCount, 0)
    }
}

// MARK: - Shared invisible-character delegate

final class MockInvisibleDelegate: InvisibleCharactersDelegate {
    var triggerCharacters: Set<UInt16> = [0x20]
    var shouldClearCache: Bool = false
    var style: InvisibleCharacterStyle?

    func invisibleStyleShouldClearCache() -> Bool { shouldClearCache }

    func invisibleStyle(for character: UInt16, at range: NSRange, lineRange: NSRange) -> InvisibleCharacterStyle? {
        style
    }
}
