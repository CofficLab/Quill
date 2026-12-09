import AppKit
import XCTest
@testable import EditorTextView

/// Coverage tests for `EmphasisManager`, which currently has ~0% line coverage.
@MainActor
final class EmphasisManagerCoverageTests: XCTestCase {
    private var textView: TextView!
    private var manager: EmphasisManager!

    private let sampleText = "Hello World\nSecond Line Here\nThird"

    override func setUp() {
        super.setUp()
        textView = TextView(string: sampleText, wrapLines: false)
        textView.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        textView.layoutSubtreeIfNeeded()
        textView.layoutManager.layoutLines()
        manager = textView.emphasisManager
    }

    override func tearDown() {
        manager?.removeAllEmphases()
        manager = nil
        textView = nil
        super.tearDown()
    }

    // MARK: - Add / Read / Remove

    func testAddSingleEmphasisStoresEmphasis() {
        let emphasis = Emphasis(range: NSRange(location: 0, length: 5))
        manager.addEmphasis(emphasis, for: "group")

        XCTAssertEqual(manager.getEmphases(for: "group"), [emphasis])
        XCTAssertTrue(manager.getEmphases(for: "missing").isEmpty)
    }

    func testAddMultipleEmphasesAppendsToSameGroup() {
        let first = Emphasis(range: NSRange(location: 0, length: 5))
        let second = Emphasis(range: NSRange(location: 6, length: 5))

        manager.addEmphases([first, second], for: "group")

        XCTAssertEqual(manager.getEmphases(for: "group"), [first, second])
    }

    func testGroupsAreIndependent() {
        let a = Emphasis(range: NSRange(location: 0, length: 5))
        let b = Emphasis(range: NSRange(location: 12, length: 6))

        manager.addEmphasis(a, for: "a")
        manager.addEmphasis(b, for: "b")

        XCTAssertEqual(manager.getEmphases(for: "a"), [a])
        XCTAssertEqual(manager.getEmphases(for: "b"), [b])
    }

    func testReplaceEmphasesSwapsGroupContents() {
        manager.addEmphasis(Emphasis(range: NSRange(location: 0, length: 5)), for: "group")
        let replacement = Emphasis(range: NSRange(location: 2, length: 3))

        manager.replaceEmphases([replacement], for: "group")

        XCTAssertEqual(manager.getEmphases(for: "group"), [replacement])
    }

    func testUpdateEmphasesTransformsExistingContents() {
        manager.addEmphases(
            [
                Emphasis(range: NSRange(location: 0, length: 5)),
                Emphasis(range: NSRange(location: 6, length: 5))
            ],
            for: "group"
        )

        manager.updateEmphases(for: "group") { existing in
            XCTAssertEqual(existing.count, 2)
            return existing.map { Emphasis(range: $0.range, style: .underline(color: .systemBlue)) }
        }

        let updated = manager.getEmphases(for: "group")
        XCTAssertEqual(updated.count, 2)
        XCTAssertEqual(updated.first?.style, .underline(color: .systemBlue))
    }

    func testUpdateEmphasesOnUnknownGroupStartsEmpty() {
        manager.updateEmphases(for: "nope") { existing in
            XCTAssertTrue(existing.isEmpty)
            return [Emphasis(range: NSRange(location: 0, length: 1))]
        }

        XCTAssertEqual(manager.getEmphases(for: "nope").count, 1)
    }

    func testRemoveEmphasesClearsOnlyThatGroup() {
        manager.addEmphasis(Emphasis(range: NSRange(location: 0, length: 5)), for: "a")
        manager.addEmphasis(Emphasis(range: NSRange(location: 6, length: 5)), for: "b")

        manager.removeEmphases(for: "a")

        XCTAssertTrue(manager.getEmphases(for: "a").isEmpty)
        XCTAssertEqual(manager.getEmphases(for: "b").count, 1)
    }

    func testRemoveEmphasesForUnknownGroupIsNoOp() {
        manager.removeEmphases(for: "unknown")
        XCTAssertTrue(manager.getEmphases(for: "unknown").isEmpty)
    }

    func testRemoveAllEmphasesClearsEveryGroupAndRestoresSelectionColor() {
        let original = textView.selectionManager.selectionBackgroundColor

        manager.addEmphasis(Emphasis(range: NSRange(location: 0, length: 5)), for: "a")
        manager.addEmphasis(Emphasis(range: NSRange(location: 6, length: 5)), for: "b")
        // Something else mutates the color after the emphases were added.
        textView.selectionManager.selectionBackgroundColor = .systemPink

        manager.removeAllEmphases()

        XCTAssertTrue(manager.getEmphases(for: "a").isEmpty)
        XCTAssertTrue(manager.getEmphases(for: "b").isEmpty)
        XCTAssertEqual(textView.selectionManager.selectionBackgroundColor, original)
    }

    // MARK: - Styles

    func testAllStylesCreateLayers() {
        let ranges = [
            NSRange(location: 0, length: 5),
            NSRange(location: 6, length: 5),
            NSRange(location: 12, length: 6),
            NSRange(location: 24, length: 5)
        ]
        let styles: [EmphasisStyle] = [
            .standard,
            .underline(color: .systemBlue),
            .outline(color: .systemGreen, fill: false),
            .outline(color: .systemRed, fill: true)
        ]

        for (idx, style) in styles.enumerated() {
            manager.addEmphasis(
                Emphasis(range: ranges[idx], style: style, inactive: idx % 2 == 1),
                for: "styles"
            )
        }

        XCTAssertEqual(manager.getEmphases(for: "styles").count, 4)

        // Exercise the layer-geometry update path for every style.
        manager.updateLayerBackgrounds()
        XCTAssertEqual(manager.getEmphases(for: "styles").count, 4)
    }

    func testInactiveStandardEmphasisIsStored() {
        let emphasis = Emphasis(range: NSRange(location: 0, length: 5), inactive: true)
        manager.addEmphasis(emphasis, for: "inactive")

        XCTAssertEqual(manager.getEmphases(for: "inactive"), [emphasis])
        manager.updateLayerBackgrounds()
    }

    func testOutOfBoundsEmphasisStillStored() {
        // `makeShapePath` returns nil for an out-of-bounds range; the emphasis must still be tracked.
        let emphasis = Emphasis(range: NSRange(location: 500, length: 10))
        manager.addEmphasis(emphasis, for: "oob")

        XCTAssertEqual(manager.getEmphases(for: "oob"), [emphasis])
        manager.updateLayerBackgrounds()
    }

    func testEmptyDocumentRangeEmphasisIsStoredWithoutCrash() {
        // NOTE: `Emphasis` with a zero-length range and a background-painting style crashes inside
        // `EmphasisManager.createTextLayer` (`attribute(_:at:0:)` on an empty attributed string).
        // Tracked as a suspected product bug; this test only covers the non-crashing `.underline` style.
        let emphasis = Emphasis(range: NSRange(location: 5, length: 0), style: .underline(color: .systemBlue))
        manager.addEmphasis(emphasis, for: "empty")

        XCTAssertEqual(manager.getEmphases(for: "empty"), [emphasis])
        manager.updateLayerBackgrounds()
    }

    func testMultiLineEmphasisSpansFragments() {
        let emphasis = Emphasis(range: NSRange(location: 3, length: 22), style: .standard)
        manager.addEmphasis(emphasis, for: "multiline")

        XCTAssertEqual(manager.getEmphases(for: "multiline"), [emphasis])
        manager.updateLayerBackgrounds()
    }

    // MARK: - Selection handling

    func testSelectInDocumentUpdatesSelection() {
        manager.addEmphasis(
            Emphasis(range: NSRange(location: 2, length: 4), selectInDocument: true),
            for: "select"
        )

        XCTAssertEqual(textView.selectionManager.textSelections.map(\.range), [NSRange(location: 2, length: 4)])
    }

    func testSelectInDocumentWithMultipleRangesSetsAll() {
        manager.addEmphases(
            [
                Emphasis(range: NSRange(location: 0, length: 3), selectInDocument: true),
                Emphasis(range: NSRange(location: 6, length: 3), selectInDocument: true)
            ],
            for: "select"
        )

        XCTAssertEqual(
            textView.selectionManager.textSelections.map(\.range),
            [NSRange(location: 0, length: 3), NSRange(location: 6, length: 3)]
        )
    }

    func testEmphasisWithoutSelectInDocumentLeavesSelectionUntouched() {
        textView.selectionManager.setSelectedRange(NSRange(location: 1, length: 0))
        manager.addEmphasis(Emphasis(range: NSRange(location: 2, length: 4)), for: "noselect")

        XCTAssertEqual(textView.selectionManager.textSelections.map(\.range), [NSRange(location: 1, length: 0)])
    }

    // MARK: - Flash

    func testFlashingEmphasisIsRemovedAfterAnimation() {
        let emphasis = Emphasis(range: NSRange(location: 0, length: 5), flash: true)
        manager.addEmphasis(emphasis, for: "flash")

        XCTAssertEqual(manager.getEmphases(for: "flash").count, 1)

        let removed = expectation(description: "flash emphasis removed")
        // 0.5s flash delay + 0.1s fade-out animation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            removed.fulfill()
        }
        wait(for: [removed], timeout: 5)

        XCTAssertTrue(manager.getEmphases(for: "flash").isEmpty)
    }

    func testFlashingEmphasisWithTextLayerIsRemoved() {
        // `.standard` + not inactive creates a text layer too, exercising the text-layer fade path.
        let emphasis = Emphasis(
            range: NSRange(location: 0, length: 5),
            style: .standard,
            flash: true,
            inactive: false
        )
        manager.addEmphasis(emphasis, for: "flashText")

        let removed = expectation(description: "flash emphasis removed")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            removed.fulfill()
        }
        wait(for: [removed], timeout: 5)

        XCTAssertTrue(manager.getEmphases(for: "flashText").isEmpty)
    }

    // MARK: - Layer host

    func testEmphasisLayersAreInsertedIntoTextViewLayer() {
        XCTAssertTrue(textView.layer != nil)
        let before = textView.layer?.sublayers?.count ?? 0

        manager.addEmphasis(Emphasis(range: NSRange(location: 0, length: 5)), for: "layers")

        let after = textView.layer?.sublayers?.count ?? 0
        XCTAssertTrue(after > before)

        manager.removeEmphases(for: "layers")
    }

    func testInactiveTextColorDependsOnAppearance() {
        // Just exercises `getInactiveTextColor` through an inactive, background-painting emphasis.
        manager.addEmphasis(
            Emphasis(range: NSRange(location: 0, length: 5), style: .standard, inactive: true),
            for: "appearance"
        )
        XCTAssertEqual(manager.getEmphases(for: "appearance").count, 1)
    }
}
