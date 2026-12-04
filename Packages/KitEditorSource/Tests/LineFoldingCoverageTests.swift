import AppKit
import EditorTextView
import XCTest
@testable import EditorSource

// MARK: - LineFoldStorage

final class LineFoldStorageCoverageTests: XCTestCase {
    func testEmptyStorageHasNoFolds() {
        let storage = LineFoldStorage(documentLength: 12)
        XCTAssertTrue(storage.folds(in: 0..<12).isEmpty)
    }

    func testUpdateFoldsAssignsDistinctIdsAndSortsByStart() {
        var storage = LineFoldStorage(documentLength: 40)
        storage.updateFolds(
            from: [
                .init(depth: 1, range: 20..<30),
                .init(depth: 0, range: 0..<10)
            ],
            collapsedRanges: []
        )

        let folds = storage.folds(in: 0..<40)
        XCTAssertEqual(folds.count, 2)
        XCTAssertEqual(folds.map(\.range.lowerBound), [0, 20])
        XCTAssertEqual(folds.map(\.depth), [0, 1])
        XCTAssertFalse(folds.contains(where: \.isCollapsed))
        XCTAssertNotEqual(folds[0].id, folds[1].id)
    }

    func testUpdateFoldsReusesIdsAndCollapseState() {
        var storage = LineFoldStorage(documentLength: 30)
        storage.updateFolds(from: [.init(depth: 1, range: 0..<10)], collapsedRanges: [])
        let first = storage.folds(in: 0..<30)[0]

        storage.updateFolds(from: [.init(depth: 1, range: 0..<10)], collapsedRanges: [])
        let second = storage.folds(in: 0..<30)[0]
        XCTAssertEqual(first.id, second.id)
        XCTAssertFalse(second.isCollapsed)

        storage.toggleCollapse(forFold: second)
        XCTAssertTrue(storage.folds(in: 0..<30)[0].isCollapsed)

        storage.updateFolds(from: [.init(depth: 1, range: 0..<10)], collapsedRanges: [])
        XCTAssertTrue(storage.folds(in: 0..<30)[0].isCollapsed)
    }

    func testUpdateFoldsHonorsProvidedCollapsedRanges() {
        var storage = LineFoldStorage(documentLength: 20)
        storage.updateFolds(
            from: [.init(depth: 2, range: 4..<8)],
            collapsedRanges: [.init(depth: 2, start: 4)]
        )
        XCTAssertTrue(storage.folds(in: 0..<20)[0].isCollapsed)
    }

    func testToggleCollapseIgnoresUnknownFold() {
        var storage = LineFoldStorage(documentLength: 10)
        storage.updateFolds(from: [], collapsedRanges: [])
        storage.toggleCollapse(forFold: FoldRange(id: 42, depth: 1, range: 0..<5, isCollapsed: false))
        XCTAssertTrue(storage.folds(in: 0..<10).isEmpty)
    }

    func testStorageUpdatedKeepsStoreInSync() {
        var storage = LineFoldStorage(documentLength: 20)
        storage.updateFolds(from: [.init(depth: 1, range: 0..<20)], collapsedRanges: [])
        storage.storageUpdated(editedRange: NSRange(location: 20, length: 0), changeInLength: 5)
        XCTAssertEqual(storage.folds(in: 0..<25).count, 1)
    }

    func testFoldsQueryRangeIsClampedToStoreLength() {
        var storage = LineFoldStorage(documentLength: 10)
        storage.updateFolds(from: [.init(depth: 1, range: 0..<10)], collapsedRanges: [])
        XCTAssertEqual(storage.folds(in: 0..<1000).count, 1)
    }

    func testFoldRangeIsHoveringEqual() {
        let outer = FoldRange(id: 1, depth: 1, range: 0..<10, isCollapsed: false)
        let inner = FoldRange(id: 2, depth: 1, range: 2..<6, isCollapsed: false)
        let other = FoldRange(id: 3, depth: 2, range: 2..<6, isCollapsed: false)

        XCTAssertTrue(outer.isHoveringEqual(inner))
        XCTAssertFalse(outer.isHoveringEqual(other))
        XCTAssertFalse(inner.isHoveringEqual(outer))
    }
}

// MARK: - LineFoldModel

@MainActor
final class LineFoldModelCoverageTests: XCTestCase {
    private func makeModel(text: String) -> (TextViewController, LineFoldModel) {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let model = LineFoldModel(controller: controller, foldView: NSView())
        return (controller, model)
    }

    private func storage(
        length: Int,
        folds: [LineFoldStorage.RawFold],
        collapsed: Set<LineFoldStorage.DepthStartPair> = []
    ) -> LineFoldStorage {
        var storage = LineFoldStorage(documentLength: length)
        storage.updateFolds(from: folds, collapsedRanges: collapsed)
        return storage
    }

    func testGetFoldsReadsFoldCache() {
        let (controller, model) = makeModel(text: "a\nb\nc\n")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [.init(depth: 1, range: 0..<6)]
        )
        XCTAssertEqual(model.getFolds(in: 0..<6).count, 1)
    }

    func testGetCachedDepthAtLine() {
        let (controller, model) = makeModel(text: "a\nb\nc\n")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [.init(depth: 3, range: 0..<6)]
        )
        XCTAssertEqual(model.getCachedDepthAt(lineNumber: 0), 3)
    }

    func testGetCachedFoldAtOutOfBoundsLineReturnsNil() {
        let (_, model) = makeModel(text: "a\nb\n")
        XCTAssertNil(model.getCachedFoldAt(lineNumber: 999))
    }

    func testGetCachedFoldAtPrefersCollapsedFold() {
        let (controller, model) = makeModel(text: "a\nb\nc\n")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [
                .init(depth: 1, range: 0..<6),
                .init(depth: 2, range: 0..<4)
            ],
            collapsed: [.init(depth: 2, start: 0)]
        )
        let fold = model.getCachedFoldAt(lineNumber: 0)
        XCTAssertEqual(fold?.depth, 2)
        XCTAssertEqual(fold?.isCollapsed, true)
    }

    func testEmphasizeBracketsForFoldAddsAndClearsEmphasis() {
        let (controller, model) = makeModel(text: "x{y}z")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [.init(depth: 1, range: 2..<3)]
        )

        model.emphasizeBracketsForFold(FoldRange(id: 1, depth: 1, range: 2..<3, isCollapsed: false))
        model.clearEmphasis()
    }

    func testEmphasizeBracketsForFoldRejectsDocumentEdges() {
        let (controller, model) = makeModel(text: "()")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [.init(depth: 1, range: 0..<2)]
        )
        model.emphasizeBracketsForFold(FoldRange(id: 1, depth: 1, range: 0..<2, isCollapsed: false))
        model.clearEmphasis()
    }

    func testEmphasizeBracketsForFoldRejectsNonBracketCharacters() {
        let (controller, model) = makeModel(text: "xaybz")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [.init(depth: 1, range: 2..<3)]
        )
        model.emphasizeBracketsForFold(FoldRange(id: 1, depth: 1, range: 2..<3, isCollapsed: false))
        model.clearEmphasis()
    }

    func testTextStorageDelegateIgnoresNonCharacterEdits() {
        let (controller, model) = makeModel(text: "a\nb\n")
        model.textStorage(
            controller.textView.textStorage,
            didProcessEditing: .editedAttributes,
            range: NSRange(location: 0, length: 1),
            changeInLength: 0
        )
        XCTAssertNotNil(model.foldCache)
    }

    func testTextStorageDelegateUpdatesFoldCache() {
        let (controller, model) = makeModel(text: "a\nb\n")
        model.textStorage(
            controller.textView.textStorage,
            didProcessEditing: .editedCharacters,
            range: NSRange(location: 0, length: 1),
            changeInLength: 0
        )
        XCTAssertNotNil(model.foldCache)
    }

    func testPlaceholderDelegateColors() {
        let (_, model) = makeModel(text: "a\n")
        XCTAssertNotNil(model.placeholderBackgroundColor())
        XCTAssertNotNil(model.placeholderTextColor())
        XCTAssertNotNil(model.placeholderSelectedColor())
        XCTAssertNotNil(model.placeholderSelectedTextColor())
    }

    func testPlaceholderDiscardedTogglesCollapse() {
        let (controller, model) = makeModel(text: "a\nb\n")
        model.foldCache = storage(
            length: controller.textView.documentRange.length,
            folds: [.init(depth: 1, range: 0..<4)]
        )
        let fold = model.getFolds(in: 0..<4)[0]
        XCTAssertFalse(fold.isCollapsed)

        model.placeholderDiscarded(fold: fold)
        XCTAssertTrue(model.getFolds(in: 0..<4)[0].isCollapsed)
    }
}

// MARK: - LineFoldCalculator

@MainActor
final class LineFoldCalculatorCoverageTests: XCTestCase {
    func testChunkedLineIteratorProducesLineInfo() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "a\n    b\n    c\nd\n",
            foldProvider: LineIndentationFoldProvider()
        )

        var iterator = LineFoldCalculator.ChunkedLineIterator(
            controller: controller,
            foldProvider: controller.foldProvider,
            textIterator: controller.textView.layoutManager.lineStorage.makeIterator()
        )

        var all: [LineFoldProviderLineInfo] = []
        while let chunk = iterator.next() {
            all.append(contentsOf: chunk)
        }

        XCTAssertFalse(all.isEmpty)
    }

    func testCalculatorYieldsStorageForIndentedDocument() async {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "a\n    b\n    c\nd\n",
            foldProvider: LineIndentationFoldProvider()
        )

        let (textChangedStream, continuation) = AsyncStream<Void>.makeStream()
        let calculator = LineFoldCalculator(
            foldProvider: controller.foldProvider,
            controller: controller,
            textChangedStream: textChangedStream
        )
        let valueStream = await calculator.valueStream
        var iterator = valueStream.makeAsyncIterator()

        continuation.yield()

        let storage = await iterator.next()
        XCTAssertNotNil(storage)
        if let storage {
            let folds = storage.folds(in: 0..<controller.textView.documentRange.length)
            XCTAssertFalse(folds.isEmpty)
        }

        continuation.finish()
    }
}

// MARK: - LineFoldPlaceholder

@MainActor
final class LineFoldPlaceholderCoverageTests: XCTestCase {
    private final class RecordingDelegate: LineFoldPlaceholderDelegate {
        var discarded: [FoldRange] = []

        func placeholderBackgroundColor() -> NSColor { .lightGray }
        func placeholderTextColor() -> NSColor { .labelColor }
        func placeholderSelectedColor() -> NSColor { .controlAccentColor }
        func placeholderSelectedTextColor() -> NSColor { .white }

        func placeholderDiscarded(fold: FoldRange) {
            discarded.append(fold)
        }
    }

    private func makePlaceholder(
        delegate: LineFoldPlaceholderDelegate?,
        isSelected: Bool = false
    ) -> LineFoldPlaceholder {
        let placeholder = LineFoldPlaceholder(
            delegate: delegate,
            fold: FoldRange(id: 7, depth: 1, range: 0..<4, isCollapsed: true),
            charWidth: 8
        )
        placeholder.isSelected = isSelected
        return placeholder
    }

    func testWidthIsFiveCharacters() {
        XCTAssertEqual(makePlaceholder(delegate: nil).width, 40)
    }

    func testDrawWithoutDelegateDoesNotCrash() {
        guard let context = EditorCoverageSupport.makeGraphicsContext()?.cgContext else {
            return XCTFail("Unable to create an offscreen graphics context")
        }
        makePlaceholder(delegate: nil).draw(in: context, rect: NSRect(x: 0, y: 0, width: 40, height: 16))
    }

    func testDrawUnselected() {
        guard let context = EditorCoverageSupport.makeGraphicsContext()?.cgContext else {
            return XCTFail("Unable to create an offscreen graphics context")
        }
        let placeholder = makePlaceholder(delegate: RecordingDelegate(), isSelected: false)
        placeholder.draw(in: context, rect: NSRect(x: 0, y: 0, width: 40, height: 16))
    }

    func testDrawSelected() {
        guard let context = EditorCoverageSupport.makeGraphicsContext()?.cgContext else {
            return XCTFail("Unable to create an offscreen graphics context")
        }
        let placeholder = makePlaceholder(delegate: RecordingDelegate(), isSelected: true)
        placeholder.draw(in: context, rect: NSRect(x: 0, y: 0, width: 40, height: 16))
    }

    func testAttachmentActionNotifiesDelegate() {
        let delegate = RecordingDelegate()
        let placeholder = makePlaceholder(delegate: delegate)

        let action = placeholder.attachmentAction()
        if case .discard = action {
            // expected
        } else {
            XCTFail("Expected `.discard`, got \(action)")
        }
        XCTAssertEqual(delegate.discarded.count, 1)
        XCTAssertEqual(delegate.discarded.first?.id, 7)
    }

    func testAttachmentActionWithoutDelegate() {
        let action = makePlaceholder(delegate: nil).attachmentAction()
        if case .discard = action {
            // expected
        } else {
            XCTFail("Expected `.discard`, got \(action)")
        }
    }
}

// MARK: - LineFoldRibbonView

@MainActor
final class LineFoldRibbonViewCoverageTests: XCTestCase {
    private let text = "a\n    b\n    c\nd\n"

    private func makeRibbon(
        folds: [LineFoldStorage.RawFold],
        collapsed: Set<LineFoldStorage.DepthStartPair> = []
    ) -> (TextViewController, LineFoldRibbonView) {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let ribbon = LineFoldRibbonView(controller: controller)
        var storage = LineFoldStorage(documentLength: controller.textView.documentRange.length)
        storage.updateFolds(from: folds, collapsedRanges: collapsed)
        ribbon.model?.foldCache = storage
        ribbon.frame = NSRect(x: 0, y: 0, width: LineFoldRibbonView.width, height: 400)
        return (controller, ribbon)
    }

    private func draw(_ ribbon: LineFoldRibbonView) {
        EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 60, height: 400)) {
            ribbon.draw(NSRect(x: 0, y: 0, width: LineFoldRibbonView.width, height: 400))
        }
    }

    func testIsFlipped() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        XCTAssertTrue(LineFoldRibbonView(controller: controller).isFlipped)
    }

    func testHoverAnimationDetailsEquality() {
        let lhs = LineFoldRibbonView.HoverAnimationDetails.empty
        let rhs = LineFoldRibbonView.HoverAnimationDetails.empty
        XCTAssertEqual(lhs, rhs)
        XCTAssertEqual(LineFoldRibbonView.HoverAnimationDetails.empty.progress, 0)
        XCTAssertNil(LineFoldRibbonView.HoverAnimationDetails.empty.fold)
    }

    func testDrawWithoutModelReturnsEarly() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let ribbon = LineFoldRibbonView(controller: controller)
        ribbon.model = nil
        draw(ribbon)
    }

    func testDrawNestedFolds() {
        let (_, ribbon) = makeRibbon(folds: [
            .init(depth: 1, range: 0..<text.utf16.count),
            .init(depth: 2, range: 2..<13)
        ])
        draw(ribbon)
    }

    func testDrawCollapsedFold() {
        let (_, ribbon) = makeRibbon(
            folds: [.init(depth: 1, range: 2..<13)],
            collapsed: [.init(depth: 1, start: 2)]
        )
        draw(ribbon)
    }

    func testDrawHoveredFold() {
        let (_, ribbon) = makeRibbon(folds: [
            .init(depth: 1, range: 0..<text.utf16.count),
            .init(depth: 2, range: 2..<13)
        ])
        let fold = FoldRange(id: 1, depth: 1, range: 0..<text.utf16.count, isCollapsed: false)
        ribbon.hoveringFold = LineFoldRibbonView.HoverAnimationDetails(fold: fold, progress: 1.0)
        draw(ribbon)
    }

    func testSetHoveredFoldStartsAnimationThenSkipsIt() {
        let (_, ribbon) = makeRibbon(folds: [.init(depth: 1, range: 0..<text.utf16.count)])
        let first = FoldRange(id: 1, depth: 1, range: 0..<text.utf16.count, isCollapsed: false)
        let second = FoldRange(id: 2, depth: 1, range: 2..<13, isCollapsed: false)

        ribbon.setHoveredFold(fold: first)
        XCTAssertEqual(ribbon.hoveringFold.fold, first)
        XCTAssertNotNil(ribbon.hoveringFold.timer)

        ribbon.setHoveredFold(fold: second)
        XCTAssertEqual(ribbon.hoveringFold.fold, second)
        XCTAssertEqual(ribbon.hoveringFold.progress, 1.0)

        ribbon.clearHoveredFold()
        XCTAssertNil(ribbon.hoveringFold.fold)
    }

    func testResetCursorRectsAndTrackingAreas() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let ribbon = LineFoldRibbonView(controller: controller)
        ribbon.frame = NSRect(x: 0, y: 0, width: LineFoldRibbonView.width, height: 100)

        ribbon.resetCursorRects()
        ribbon.updateTrackingAreas()
        XCTAssertEqual(ribbon.trackingAreas.count, 1)
    }

    func testFoldCapInfo() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        guard let layoutManager = controller.textView.layoutManager else {
            return XCTFail("Expected a layout manager")
        }
        guard let start = layoutManager.textLineForIndex(0),
              let middle = layoutManager.textLineForIndex(1),
              let end = layoutManager.textLineForIndex(3) else {
            return XCTFail("Expected laid out lines")
        }

        let outer = LineFoldRibbonView.DrawingFoldInfo(
            fold: FoldRange(id: 1, depth: 1, range: 0..<text.utf16.count, isCollapsed: false),
            startLine: start,
            endLine: end
        )
        let nested = LineFoldRibbonView.DrawingFoldInfo(
            fold: FoldRange(id: 2, depth: 2, range: 2..<13, isCollapsed: true),
            startLine: middle,
            endLine: middle
        )

        let caps = LineFoldRibbonView.FoldCapInfo([outer, nested])
        // The outer fold's start/end lines are not shared with any other fold.
        XCTAssertFalse(caps.foldNeedsTopCap(outer))
        XCTAssertFalse(caps.foldNeedsBottomCap(outer))
        XCTAssertTrue(caps.hoveredFoldShouldDrawTopChevron(outer))
        XCTAssertTrue(caps.hoveredFoldShouldDrawBottomChevron(outer))
        // The collapsed nested fold owns line 1 on both sides.
        XCTAssertTrue(caps.foldNeedsTopCap(nested))
        XCTAssertTrue(caps.foldNeedsBottomCap(nested))
        XCTAssertFalse(caps.hoveredFoldShouldDrawTopChevron(nested))
        XCTAssertFalse(caps.hoveredFoldShouldDrawBottomChevron(nested))

        let rect = NSRect(x: 0, y: 10, width: 7, height: 100)
        let adjusted = caps.adjustFoldRect(using: outer, rect: rect)
        XCTAssertEqual(adjusted.origin.x, rect.origin.x)
        XCTAssertEqual(adjusted.size.width, rect.size.width)
        XCTAssertEqual(adjusted, rect)

        // Two adjacent, uncollapsed folds share line 1, so the lower one is capped on top.
        let upper = LineFoldRibbonView.DrawingFoldInfo(
            fold: FoldRange(id: 3, depth: 1, range: 0..<2, isCollapsed: false),
            startLine: start,
            endLine: middle
        )
        let lower = LineFoldRibbonView.DrawingFoldInfo(
            fold: FoldRange(id: 4, depth: 1, range: 2..<text.utf16.count, isCollapsed: false),
            startLine: middle,
            endLine: end
        )
        let adjacentCaps = LineFoldRibbonView.FoldCapInfo([upper, lower])
        XCTAssertTrue(adjacentCaps.foldNeedsTopCap(lower))
        XCTAssertTrue(adjacentCaps.foldNeedsBottomCap(upper))
        let adjustedLower = adjacentCaps.adjustFoldRect(using: lower, rect: rect)
        XCTAssertEqual(adjustedLower.origin.y, rect.origin.y + middle.height / 2.0, accuracy: 0.001)
        XCTAssertEqual(adjustedLower.size.height, rect.size.height - middle.height / 2.0, accuracy: 0.001)

        let emptyCaps = LineFoldRibbonView.FoldCapInfo([])
        XCTAssertFalse(emptyCaps.foldNeedsTopCap(outer))
        XCTAssertFalse(emptyCaps.foldNeedsBottomCap(outer))
        XCTAssertTrue(emptyCaps.hoveredFoldShouldDrawTopChevron(outer))
        XCTAssertTrue(emptyCaps.hoveredFoldShouldDrawBottomChevron(outer))
    }
}
