import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `LineFragmentRenderer`, `LineFragment` and `LineFragmentView`.
///
/// All drawing happens into an off-screen bitmap context created by `CoverageGraphics`.
@MainActor
final class LineFragmentRendererCoverageTests: XCTestCase {
    private var textView: TextView!

    override func setUp() {
        super.setUp()
        textView = TextView(string: "ab cd\nef gh", wrapLines: false)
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

    private var storage: NSTextStorage { textView.textStorage }

    private func fragment(atOffset offset: Int, fragmentIndex: Int = 0) -> LineFragment {
        let line = textView.layoutManager.textLineForOffset(offset)!
        return line.data.lineFragments.getLine(atIndex: fragmentIndex)!.data
    }

    private func makeRenderer(
        delegate: InvisibleCharactersDelegate? = nil,
        textStorage: NSTextStorage? = nil
    ) -> LineFragmentRenderer {
        LineFragmentRenderer(
            textStorage: textStorage ?? storage,
            invisibleCharacterDelegate: delegate
        )
    }

    private func draw(_ renderer: LineFragmentRenderer, _ lineFragment: LineFragment) {
        CoverageGraphics.withContext { context in
            renderer.draw(lineFragment: lineFragment, in: context, yPos: 0)
        }
    }

    // MARK: - Basic drawing

    func testDrawTextFragmentWithoutDelegate() {
        draw(makeRenderer(), fragment(atOffset: 0))
    }

    func testDrawWithoutTextStorage() {
        draw(makeRenderer(delegate: CoverageMockInvisibleDelegate(), textStorage: nil), fragment(atOffset: 0))
    }

    func testDrawWithEmptyTriggerCharacters() {
        let delegate = CoverageMockInvisibleDelegate(triggerCharacters: [], style: nil)
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 0))
        XCTAssertTrue(delegate.requestedCharacters.isEmpty)
    }

    // MARK: - Invisible characters

    func testDrawReplacementCharacters() {
        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x20],
            style: .replace(
                replacementCharacter: "·",
                color: .systemGray,
                font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
            )
        )
        let renderer = makeRenderer(delegate: delegate)
        draw(renderer, fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters, [0x20])

        // Drawing again exercises the cached `CTLine` branch.
        delegate.requestedCharacters.removeAll()
        draw(renderer, fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters, [0x20])
    }

    func testDrawEmphasizedInvisibles() {
        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x20],
            style: .emphasize(color: .systemBlue)
        )
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters, [0x20])
    }

    func testDrawInvisiblesWithNilStyle() {
        let delegate = CoverageMockInvisibleDelegate(triggerCharacters: [0x20], style: nil)
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters, [0x20])
    }

    func testDrawInvisiblesClearsCache() {
        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x20],
            style: .replace(
                replacementCharacter: "·",
                color: .systemGray,
                font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
            )
        )
        delegate.shouldClearCache = true
        let renderer = makeRenderer(delegate: delegate)
        draw(renderer, fragment(atOffset: 0))
        draw(renderer, fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters.count, 2)
    }

    func testDrawInvisiblesForMultipleMatchingCharacters() {
        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x20],
            style: .emphasize(color: .systemRed)
        )
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters.count, 1)
    }

    func testDrawInvisiblesOnSecondLine() {
        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x20],
            style: .emphasize(color: .systemRed)
        )
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 6))
        XCTAssertEqual(delegate.requestedCharacters, [0x20])
    }

    func testDrawZeroWidthInvisibleCharacter() {
        textView.string = "a\u{200B}b"
        textView.layoutManager.layoutLines()
        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x200B],
            style: .emphasize(color: .systemRed)
        )
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 0))
        XCTAssertEqual(delegate.requestedCharacters, [0x200B])
    }

    // MARK: - Attachments

    func testDrawFragmentWithAttachment() {
        let attachment = CoverageMockAttachment(width: 20, action: .none)
        textView.layoutManager.attachments.add(attachment, for: NSRange(location: 2, length: 1))
        textView.layoutManager.layoutLines(in: textView.frame)

        draw(makeRenderer(), fragment(atOffset: 0))
        XCTAssertEqual(attachment.drawCallCount, 1)
    }

    func testDrawFragmentWithAttachmentAndInvisibles() {
        let attachment = CoverageMockAttachment(width: 20, action: .none)
        textView.layoutManager.attachments.add(attachment, for: NSRange(location: 2, length: 1))
        textView.layoutManager.layoutLines(in: textView.frame)

        let delegate = CoverageMockInvisibleDelegate(
            triggerCharacters: [0x20],
            style: .emphasize(color: .systemRed)
        )
        draw(makeRenderer(delegate: delegate), fragment(atOffset: 0))
        XCTAssertEqual(attachment.drawCallCount, 1)
        XCTAssertEqual(delegate.requestedCharacters, [0x20])
    }

    // MARK: - LineFragment

    func testLineFragmentHeightDifference() {
        let lineFragment = fragment(atOffset: 0)
        XCTAssertEqual(lineFragment.heightDifference, lineFragment.scaledHeight - lineFragment.height)
    }

    func testLineFragmentEquality() {
        let lineFragment = fragment(atOffset: 0)
        XCTAssertEqual(lineFragment, lineFragment)
        XCTAssertNotEqual(lineFragment, fragment(atOffset: 6))
    }

    func testLineFragmentFindContentAtOffset() {
        let lineFragment = fragment(atOffset: 0)
        XCTAssertNotNil(lineFragment.findContent(at: 0))
        XCTAssertNotNil(lineFragment.findContent(at: 2))
        XCTAssertNil(lineFragment.findContent(at: 5_000))
    }

    func testLineFragmentFindContentAtX() {
        let lineFragment = fragment(atOffset: 0)
        XCTAssertNotNil(lineFragment.findContent(atX: 0))
        XCTAssertNil(lineFragment.findContent(atX: 100_000))
    }

    func testLineFragmentXPos() {
        let lineFragment = fragment(atOffset: 0)
        XCTAssertEqual(lineFragment._xPos(for: 0), 0)
        XCTAssertGreaterThan(lineFragment._xPos(for: 3), 0)
        // Out of range falls back to the fragment width.
        XCTAssertEqual(lineFragment._xPos(for: 5_000), lineFragment.width)
    }

    func testLineFragmentContentLength() {
        let lineFragment = fragment(atOffset: 0)
        let content = lineFragment.contents[0]
        XCTAssertEqual(content.length, 6) // "ab cd" plus the line ending
        XCTAssertTrue(content.isText)
    }

    func testLineFragmentAttachmentContentLength() {
        let attachment = CoverageMockAttachment(width: 20, action: .none)
        textView.layoutManager.attachments.add(attachment, for: NSRange(location: 2, length: 1))
        textView.layoutManager.layoutLines(in: textView.frame)

        let lineFragment = fragment(atOffset: 0)
        let attachmentContent = lineFragment.contents.first { !$0.isText }
        XCTAssertNotNil(attachmentContent)
        XCTAssertEqual(attachmentContent?.length, 1)
    }

    // MARK: - LineFragmentView

    func testLineFragmentViewDefaults() {
        let view = LineFragmentView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        XCTAssertTrue(view.isFlipped)
        XCTAssertFalse(view.isOpaque)
        XCTAssertNil(view.hitTest(NSPoint(x: 1, y: 1)))
    }

    func testLineFragmentViewSetLineFragment() {
        let view = LineFragmentView(frame: .zero)
        let lineFragment = fragment(atOffset: 0)
        let renderer = makeRenderer()
        view.setLineFragment(lineFragment, fragmentRange: lineFragment.documentRange, renderer: renderer)
        XCTAssertTrue(view.lineFragment === lineFragment)
        XCTAssertTrue(view.renderer === renderer)
        XCTAssertEqual(view.frame.size.width, lineFragment.width)
        XCTAssertEqual(view.frame.size.height, lineFragment.scaledHeight)
    }

    func testLineFragmentViewDrawWithoutFragment() {
        let view = LineFragmentView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        CoverageGraphics.withContext { _ in
            view.draw(view.bounds)
        }
        XCTAssertNil(view.lineFragment)
    }

    func testLineFragmentViewDrawWithFragment() {
        let view = LineFragmentView(frame: .zero)
        let lineFragment = fragment(atOffset: 0)
        view.setLineFragment(lineFragment, fragmentRange: lineFragment.documentRange, renderer: makeRenderer())
        CoverageGraphics.withContext { _ in
            view.draw(view.bounds)
        }
        XCTAssertNotNil(view.lineFragment)
    }

    func testLineFragmentViewPrepareForReuse() {
        let view = LineFragmentView(frame: .zero)
        let lineFragment = fragment(atOffset: 0)
        view.setLineFragment(lineFragment, fragmentRange: lineFragment.documentRange, renderer: makeRenderer())
        view.prepareForReuse()
        XCTAssertNil(view.lineFragment)
    }
}
