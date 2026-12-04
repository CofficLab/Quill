import AppKit
import XCTest
@testable import EditorSource

/// Coverage for ``StyledRangeContainer`` — the pure storage layer that coalesces highlight runs from multiple
/// providers. No text view, window or drawing is involved.
@MainActor
final class StyledRangeContainerCoverageTests: XCTestCase {
    @MainActor
    private final class MockDelegate: StyledRangeContainerDelegate {
        private(set) var updatedRanges: [NSRange] = []

        func styleContainerDidUpdate(in range: NSRange) {
            updatedRanges.append(range)
        }

        func reset() {
            updatedRanges.removeAll()
        }
    }

    private func makeContainer(
        documentLength: Int = 20,
        providers: [Int] = [0]
    ) -> StyledRangeContainer {
        StyledRangeContainer(documentLength: documentLength, providers: providers)
    }

    // MARK: - StyleElement

    func testStyleElementIsEmpty() {
        let empty = StyledRangeContainer.StyleElement(capture: nil, modifiers: [])
        let captureOnly = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [])
        let modifiersOnly = StyledRangeContainer.StyleElement(capture: nil, modifiers: [.declaration])

        XCTAssertTrue(empty.isEmpty)
        XCTAssertFalse(captureOnly.isEmpty)
        XCTAssertFalse(modifiersOnly.isEmpty)
    }

    func testStyleElementCombineLowerPriorityKeepsOwnCapture() {
        let own = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [.declaration])
        let other = StyledRangeContainer.StyleElement(capture: .string, modifiers: [.documentation])

        let combined = own.combineLowerPriority(other)

        XCTAssertEqual(combined.capture, .keyword)
        XCTAssertEqual(combined.modifiers, [.declaration, .documentation])
    }

    func testStyleElementCombineLowerPriorityFallsBackToOtherCapture() {
        let own = StyledRangeContainer.StyleElement(capture: nil, modifiers: [])
        let other = StyledRangeContainer.StyleElement(capture: .string, modifiers: [.documentation])

        let combined = own.combineLowerPriority(other)

        XCTAssertEqual(combined.capture, .string)
        XCTAssertEqual(combined.modifiers, [.documentation])
    }

    func testStyleElementCombineLowerPriorityWithNilOther() {
        let own = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [.declaration])

        let combined = own.combineLowerPriority(nil)

        XCTAssertEqual(combined, own)
    }

    func testStyleElementCombineHigherPriorityPrefersOtherCapture() {
        let own = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [.declaration])
        let other = StyledRangeContainer.StyleElement(capture: .string, modifiers: [.documentation])

        let combined = own.combineHigherPriority(other)

        XCTAssertEqual(combined.capture, .string)
        XCTAssertEqual(combined.modifiers, [.declaration, .documentation])
    }

    func testStyleElementCombineHigherPriorityFallsBackToOwnCapture() {
        let own = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [])
        let other = StyledRangeContainer.StyleElement(capture: nil, modifiers: [.documentation])

        let combined = own.combineHigherPriority(other)

        XCTAssertEqual(combined.capture, .keyword)
        XCTAssertEqual(combined.modifiers, [.documentation])
    }

    func testStyleElementCombineHigherPriorityWithNilOther() {
        let own = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [.declaration])

        let combined = own.combineHigherPriority(nil)

        XCTAssertEqual(combined, own)
    }

    func testStyleElementDebugDescription() {
        let empty = StyledRangeContainer.StyleElement(capture: nil, modifiers: [])
        let keyword = StyledRangeContainer.StyleElement(capture: .keyword, modifiers: [])

        XCTAssertTrue(empty.debugDescription.hasPrefix("(empty)"))
        XCTAssertTrue(keyword.debugDescription.hasPrefix("keyword"))
    }

    // MARK: - RunState

    func testRunStateAccessors() {
        let empty = StyledRangeContainer.RunState.empty
        let value = StyledRangeContainer.RunState.value(
            RangeStoreRun(length: 4, value: StyledRangeContainer.StyleElement(capture: .keyword, modifiers: []))
        )
        let exhausted = StyledRangeContainer.RunState.exhausted

        XCTAssertFalse(empty.isExhausted)
        XCTAssertFalse(empty.hasValue)
        XCTAssertEqual(empty.length, 0)

        XCTAssertFalse(value.isExhausted)
        XCTAssertTrue(value.hasValue)
        XCTAssertEqual(value.length, 4)

        XCTAssertTrue(exhausted.isExhausted)
        XCTAssertFalse(exhausted.hasValue)
        XCTAssertEqual(exhausted.length, 0)
    }

    // MARK: - Provider management

    func testInitCreatesAStoreForEveryProvider() {
        let container = makeContainer(documentLength: 12, providers: [0, 1, 2])

        XCTAssertEqual(container._storage.count, 3)
        XCTAssertEqual(container._storage[0]?.priority, 0)
        XCTAssertEqual(container._storage[1]?.priority, 1)
        XCTAssertEqual(container._storage[2]?.priority, 2)
        XCTAssertEqual(container._storage[0]?.store.length, 12)
    }

    func testAddProviderUsesTheGivenPriority() {
        let container = makeContainer(documentLength: 8, providers: [0])

        container.addProvider(7, priority: 3, documentLength: 8)

        XCTAssertEqual(container._storage.count, 2)
        XCTAssertEqual(container._storage[7]?.priority, 3)
        XCTAssertEqual(container._storage[7]?.store.length, 8)
    }

    func testSetPriorityUpdatesAnExistingProvider() {
        let container = makeContainer(providers: [0, 1])

        container.setPriority(providerId: 1, priority: 99)

        XCTAssertEqual(container._storage[1]?.priority, 99)
    }

    func testSetPriorityForUnknownProviderIsANoOp() {
        let container = makeContainer(providers: [0])

        container.setPriority(providerId: 42, priority: 99)

        XCTAssertNil(container._storage[42])
        XCTAssertEqual(container._storage.count, 1)
    }

    func testRemoveProviderClearsHighlightsAndNotifiesDelegate() {
        let container = makeContainer(documentLength: 20, providers: [0])
        let delegate = MockDelegate()
        container.delegate = delegate
        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 5), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )
        delegate.reset()

        container.removeProvider(0)

        XCTAssertNil(container._storage[0])
        XCTAssertEqual(delegate.updatedRanges, [NSRange(location: 0, length: 20)])
    }

    func testRemoveUnknownProviderIsANoOp() {
        let container = makeContainer(providers: [0])

        container.removeProvider(42)

        XCTAssertEqual(container._storage.count, 1)
    }

    // MARK: - applyHighlightResult

    func testApplyHighlightResultFillsGapsWithEmptyRuns() {
        let container = makeContainer(documentLength: 20)

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 2, length: 3), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )

        let runs = container.runsIn(range: NSRange(location: 0, length: 20))
        XCTAssertEqual(runs.count, 3)
        XCTAssertEqual(runs[0].length, 2)
        XCTAssertNil(runs[0].value)
        XCTAssertEqual(runs[1].length, 3)
        XCTAssertEqual(runs[1].value?.capture, .keyword)
        XCTAssertEqual(runs[2].length, 15)
        XCTAssertNil(runs[2].value)
    }

    func testApplyHighlightResultSkipsOverlappingHighlights() {
        let container = makeContainer(documentLength: 20)

        container.applyHighlightResult(
            provider: 0,
            highlights: [
                HighlightRange(range: NSRange(location: 2, length: 3), capture: .keyword),
                HighlightRange(range: NSRange(location: 4, length: 2), capture: .string)
            ],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )

        let runs = container.runsIn(range: NSRange(location: 0, length: 20))
        XCTAssertEqual(runs.map(\.length), [2, 3, 15])
        XCTAssertEqual(runs[1].value?.capture, .keyword, "The overlapping second highlight must be dropped.")
    }

    func testApplyHighlightResultClipsHighlightsToTheRange() {
        let container = makeContainer(documentLength: 20)

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 8, length: 30), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 10)
        )

        let exported = container.exportHighlightRanges(providerId: 0)
        XCTAssertEqual(exported.count, 1)
        XCTAssertEqual(exported[0].range, NSRange(location: 8, length: 2))
    }

    func testApplyHighlightResultDropsHighlightsOutsideTheRange() {
        let container = makeContainer(documentLength: 20)

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 15, length: 3), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 10)
        )

        XCTAssertTrue(container.exportHighlightRanges(providerId: 0).isEmpty)
    }

    func testApplyHighlightResultWithRangeOutsideTheDocumentDoesNothing() {
        let container = makeContainer(documentLength: 20)
        let delegate = MockDelegate()
        container.delegate = delegate

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 30, length: 3), capture: .keyword)],
            rangeToHighlight: NSRange(location: 30, length: 3)
        )

        XCTAssertTrue(delegate.updatedRanges.isEmpty)
        XCTAssertTrue(container.exportHighlightRanges(providerId: 0).isEmpty)
    }

    func testApplyHighlightResultWithEmptyRangeDoesNothing() {
        let container = makeContainer(documentLength: 20)
        let delegate = MockDelegate()
        container.delegate = delegate

        container.applyHighlightResult(
            provider: 0,
            highlights: [],
            rangeToHighlight: NSRange(location: 5, length: 0)
        )

        XCTAssertTrue(delegate.updatedRanges.isEmpty)
    }

    func testApplyHighlightResultClampsRangeToStorageLength() {
        let container = makeContainer(documentLength: 10)
        let delegate = MockDelegate()
        container.delegate = delegate

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 8, length: 2), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 100)
        )

        XCTAssertEqual(delegate.updatedRanges, [NSRange(location: 0, length: 10)])
        let exported = container.exportHighlightRanges(providerId: 0)
        XCTAssertEqual(exported.count, 1)
        XCTAssertEqual(exported[0].range, NSRange(location: 8, length: 2))
    }

    func testApplyHighlightResultNotifiesDelegateWithTheClampedRange() {
        let container = makeContainer(documentLength: 20)
        let delegate = MockDelegate()
        container.delegate = delegate

        container.applyHighlightResult(
            provider: 0,
            highlights: [],
            rangeToHighlight: NSRange(location: 4, length: 6)
        )

        XCTAssertEqual(delegate.updatedRanges, [NSRange(location: 4, length: 6)])
    }

    func testApplyHighlightResultPreservesModifiers() {
        let container = makeContainer(documentLength: 10)

        container.applyHighlightResult(
            provider: 0,
            highlights: [
                HighlightRange(
                    range: NSRange(location: 0, length: 4),
                    capture: .variable,
                    modifiers: [.declaration]
                )
            ],
            rangeToHighlight: NSRange(location: 0, length: 10)
        )

        let exported = container.exportHighlightRanges(providerId: 0)
        XCTAssertEqual(exported.count, 1)
        XCTAssertEqual(exported[0].modifiers, [.declaration])
    }

    // MARK: - runsIn conflict resolution

    func testRunsInPrefersTheLowerPriorityProvider() {
        let container = makeContainer(documentLength: 4, providers: [0, 1])

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )
        container.applyHighlightResult(
            provider: 1,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .string)],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )

        let runs = container.runsIn(range: NSRange(location: 0, length: 4))

        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].length, 4)
        XCTAssertEqual(runs[0].value?.capture, .keyword)
    }

    func testRunsInHonoursUpdatedPriorities() {
        let container = makeContainer(documentLength: 4, providers: [0, 1])

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )
        container.applyHighlightResult(
            provider: 1,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .string)],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )
        container.setPriority(providerId: 1, priority: -1)

        let runs = container.runsIn(range: NSRange(location: 0, length: 4))

        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].value?.capture, .string)
    }

    func testRunsInSlicesProvidersWithDifferentLengths() {
        let container = makeContainer(documentLength: 4, providers: [0, 1])

        container.applyHighlightResult(
            provider: 0,
            highlights: [
                HighlightRange(range: NSRange(location: 0, length: 2), capture: .keyword),
                HighlightRange(range: NSRange(location: 2, length: 2), capture: .variable)
            ],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )
        container.applyHighlightResult(
            provider: 1,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .comment)],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )

        let runs = container.runsIn(range: NSRange(location: 0, length: 4))

        XCTAssertEqual(runs.map(\.length), [2, 2])
        XCTAssertEqual(runs[0].value?.capture, .keyword)
        XCTAssertEqual(runs[1].value?.capture, .variable)
    }

    func testRunsInUnionsModifiersFromBothProviders() {
        let container = makeContainer(documentLength: 4, providers: [0, 1])

        container.applyHighlightResult(
            provider: 0,
            highlights: [
                HighlightRange(
                    range: NSRange(location: 0, length: 4),
                    capture: .keyword,
                    modifiers: [.declaration]
                )
            ],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )
        container.applyHighlightResult(
            provider: 1,
            highlights: [
                HighlightRange(
                    range: NSRange(location: 0, length: 4),
                    capture: .string,
                    modifiers: [.documentation]
                )
            ],
            rangeToHighlight: NSRange(location: 0, length: 4)
        )

        let runs = container.runsIn(range: NSRange(location: 0, length: 4))

        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].value?.capture, .keyword)
        XCTAssertEqual(runs[0].value?.modifiers, [.declaration, .documentation])
    }

    func testRunsInForASubRange() {
        let container = makeContainer(documentLength: 20)

        container.applyHighlightResult(
            provider: 0,
            highlights: [
                HighlightRange(range: NSRange(location: 0, length: 5), capture: .keyword),
                HighlightRange(range: NSRange(location: 10, length: 5), capture: .string)
            ],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )

        let runs = container.runsIn(range: NSRange(location: 3, length: 10))

        XCTAssertEqual(runs.map(\.length), [2, 5, 3])
        XCTAssertEqual(runs[0].value?.capture, .keyword)
        XCTAssertNil(runs[1].value)
        XCTAssertEqual(runs[2].value?.capture, .string)
    }

    // MARK: - Storage sync

    func testStorageUpdatedShiftsEveryProviderStore() {
        let container = makeContainer(documentLength: 20, providers: [0, 1])

        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 5, length: 5), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )
        container.applyHighlightResult(
            provider: 1,
            highlights: [HighlightRange(range: NSRange(location: 5, length: 5), capture: .string)],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )

        container.storageUpdated(editedRange: NSRange(location: 2, length: 3), changeInLength: 3)

        XCTAssertEqual(container._storage[0]?.store.length, 23)
        XCTAssertEqual(container._storage[1]?.store.length, 23)
        XCTAssertEqual(container.exportHighlightRanges(providerId: 0).first?.range, NSRange(location: 8, length: 5))
        XCTAssertEqual(container.exportHighlightRanges(providerId: 1).first?.range, NSRange(location: 8, length: 5))
    }

    func testUpdateStorageLengthGrowsEveryStore() {
        let container = makeContainer(documentLength: 10, providers: [0, 1])
        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 10)
        )

        container.updateStorageLength(newLength: 25)

        XCTAssertEqual(container._storage[0]?.store.length, 25)
        XCTAssertEqual(container._storage[1]?.store.length, 25)
        let exported = container.exportHighlightRanges(providerId: 0)
        XCTAssertEqual(exported.count, 1)
        XCTAssertEqual(exported[0].range, NSRange(location: 0, length: 4))
    }

    func testUpdateStorageLengthShrinksEveryStore() {
        let container = makeContainer(documentLength: 20, providers: [0, 1])
        container.applyHighlightResult(
            provider: 0,
            highlights: [
                HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword),
                HighlightRange(range: NSRange(location: 15, length: 5), capture: .string)
            ],
            rangeToHighlight: NSRange(location: 0, length: 20)
        )

        container.updateStorageLength(newLength: 10)

        XCTAssertEqual(container._storage[0]?.store.length, 10)
        XCTAssertEqual(container._storage[1]?.store.length, 10)
        let exported = container.exportHighlightRanges(providerId: 0)
        XCTAssertEqual(exported.count, 1)
        XCTAssertEqual(exported[0].range, NSRange(location: 0, length: 4))
    }

    func testUpdateStorageLengthToTheSameLengthIsANoOp() {
        let container = makeContainer(documentLength: 10, providers: [0])
        container.applyHighlightResult(
            provider: 0,
            highlights: [HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword)],
            rangeToHighlight: NSRange(location: 0, length: 10)
        )

        container.updateStorageLength(newLength: 10)

        XCTAssertEqual(container._storage[0]?.store.length, 10)
        XCTAssertEqual(container.exportHighlightRanges(providerId: 0).first?.range, NSRange(location: 0, length: 4))
    }

    func testExportHighlightRangesForEmptyDocumentIsEmpty() {
        let container = makeContainer(documentLength: 0, providers: [0])

        XCTAssertTrue(container.exportHighlightRanges(providerId: 0).isEmpty)
    }
}
