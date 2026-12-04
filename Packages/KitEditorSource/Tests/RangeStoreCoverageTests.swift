import XCTest
@testable import EditorSource

/// Element type used by the `RangeStore` coverage tests.
private struct CoverageStoreElement: RangeStoreElement {
    let value: Int
    var isEmpty: Bool { value == 0 }
}

private typealias CoverageStore = RangeStore<CoverageStoreElement>
private typealias CoverageRun = RangeStoreRun<CoverageStoreElement>
private typealias CoverageStoredRun = RangeStore<CoverageStoreElement>.StoredRun

final class RangeStoreCoverageTests: XCTestCase {
    // MARK: - Init / length

    func testInitialStoreIsSingleEmptyRun() {
        let store = CoverageStore(documentLength: 12)

        XCTAssertEqual(store.length, 12)
        let runs = store.runs(in: 0..<12)
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].length, 12)
        XCTAssertNil(runs[0].value)
        XCTAssertTrue(runs[0].isEmpty)
    }

    func testZeroLengthDocumentHasNoRuns() {
        let store = CoverageStore(documentLength: 0)

        XCTAssertEqual(store.length, 0)
        XCTAssertTrue(store.runs(in: 0..<0).isEmpty)
    }

    // MARK: - set(value:for:) / set(runs:for:)

    func testSetValueSplitsSurroundingRuns() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 1), for: 2..<5)

        XCTAssertEqual(store.length, 10)
        XCTAssertEqual(store.runs(in: 0..<10), [
            .empty(length: 2),
            CoverageRun(length: 3, value: CoverageStoreElement(value: 1)),
            .empty(length: 5)
        ])
        XCTAssertEqual(store.findValue(at: 3), CoverageStoreElement(value: 1))
        XCTAssertNil(store.findValue(at: 1))
        XCTAssertNil(store.findValue(at: 5))
    }

    func testSetAdjacentEqualValuesCoalesces() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 7), for: 0..<4)
        store.set(value: CoverageStoreElement(value: 7), for: 4..<8)

        let runs = store.runs(in: 0..<10)
        XCTAssertEqual(runs.count, 2)
        XCTAssertEqual(runs[0], CoverageRun(length: 8, value: CoverageStoreElement(value: 7)))
        XCTAssertEqual(runs[1], .empty(length: 2))
    }

    func testSetRunsWithEmptyValuedElementCoalescesWithNil() {
        var store = CoverageStore(documentLength: 6)
        store.set(runs: [CoverageRun(length: 6, value: CoverageStoreElement(value: 0))], for: 0..<6)

        // An element whose `isEmpty` is true compares equal to a nil-valued run and coalesces.
        let runs = store.runs(in: 0..<6)
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].length, 6)
    }

    func testSetRunsBeyondDocumentExtendsStorage() {
        var store = CoverageStore(documentLength: 4)
        store.set(runs: [CoverageRun(length: 3, value: CoverageStoreElement(value: 2))], for: 4..<7)

        XCTAssertEqual(store.length, 7)
        XCTAssertEqual(store.findValue(at: 5), CoverageStoreElement(value: 2))
    }

    func testRunsInPartialRangeIsClippedToRunBoundaries() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 1), for: 2..<8)

        XCTAssertEqual(store.runs(in: 3..<5), [
            CoverageRun(length: 2, value: CoverageStoreElement(value: 1))
        ])
        XCTAssertEqual(store.runs(in: 1..<4), [
            .empty(length: 1),
            CoverageRun(length: 2, value: CoverageStoreElement(value: 1))
        ])
    }

    func testRunsInRepeatedIdenticalQueryUsesCache() {
        var store = CoverageStore(documentLength: 8)
        store.set(value: CoverageStoreElement(value: 4), for: 0..<8)

        let first = store.runs(in: 0..<8)
        let second = store.runs(in: 0..<8)
        XCTAssertEqual(first, second)
    }

    // MARK: - findIndex / findValue

    func testFindIndexReportsOffsetInsideRun() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 3), for: 2..<5)

        let found = store.findIndex(at: 3)
        XCTAssertEqual(found.remaining, 1)
        XCTAssertEqual(store.findValue(at: 3), CoverageStoreElement(value: 3))
    }

    // MARK: - Storage sync

    func testStorageUpdatedDeletion() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 1), for: 0..<10)

        store.storageUpdated(editedRange: NSRange(location: 2, length: 0), changeInLength: -3)

        XCTAssertEqual(store.length, 7)
    }

    func testStorageUpdatedReplacementGrowsDocument() {
        var store = CoverageStore(documentLength: 10)

        store.storageUpdated(editedRange: NSRange(location: 2, length: 5), changeInLength: 3)

        XCTAssertEqual(store.length, 13)
    }

    func testStorageUpdatedReplacedCharactersInsert() {
        var store = CoverageStore(documentLength: 10)

        store.storageUpdated(replacedCharactersIn: 5..<5, withCount: 4)

        XCTAssertEqual(store.length, 14)
    }

    func testStorageUpdatedReplacedCharactersRemove() {
        var store = CoverageStore(documentLength: 10)

        store.storageUpdated(replacedCharactersIn: 2..<6, withCount: 0)

        XCTAssertEqual(store.length, 6)
    }

    func testStorageUpdatedRemovesAllContent() {
        var store = CoverageStore(documentLength: 4)

        store.storageUpdated(replacedCharactersIn: 0..<4, withCount: 0)

        XCTAssertEqual(store.length, 0)
    }

    // MARK: - Coalesce

    func testCoalesceNearbyMergesEqualRunBefore() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 1), for: 0..<2)
        store.set(runs: [CoverageRun(length: 3, value: CoverageStoreElement(value: 1))], for: 2..<5)

        let runs = store.runs(in: 0..<10)
        XCTAssertEqual(runs.count, 2)
        XCTAssertEqual(runs[0], CoverageRun(length: 5, value: CoverageStoreElement(value: 1)))
        XCTAssertEqual(runs[1], .empty(length: 5))
    }

    func testCoalesceNearbyMergesEqualRunAfter() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 1), for: 5..<10)
        store.set(runs: [CoverageRun(length: 3, value: CoverageStoreElement(value: 1))], for: 2..<5)

        let runs = store.runs(in: 0..<10)
        XCTAssertEqual(runs.count, 2)
        XCTAssertEqual(runs[0], .empty(length: 2))
        XCTAssertEqual(runs[1], CoverageRun(length: 8, value: CoverageStoreElement(value: 1)))
    }

    func testCoalesceNearbyLeavesDifferentValuesAlone() {
        var store = CoverageStore(documentLength: 10)
        store.set(value: CoverageStoreElement(value: 1), for: 0..<2)
        store.set(runs: [CoverageRun(length: 3, value: CoverageStoreElement(value: 2))], for: 2..<5)

        let runs = store.runs(in: 0..<10)
        XCTAssertEqual(runs.count, 3)
        XCTAssertEqual(runs[0], CoverageRun(length: 2, value: CoverageStoreElement(value: 1)))
        XCTAssertEqual(runs[1], CoverageRun(length: 3, value: CoverageStoreElement(value: 2)))
        XCTAssertEqual(runs[2], .empty(length: 5))
    }

    // MARK: - OffsetMetric

    func testOffsetMetricSizes() {
        let metric = CoverageStore.OffsetMetric()

        XCTAssertEqual(metric.size(of: CoverageStoredRun.Summary(length: 5)), 5)
        XCTAssertEqual(
            metric.index(at: 3, in: CoverageStoredRun(length: 5, value: nil)),
            3
        )
    }

    // MARK: - StoredRun

    func testStoredRunCompareValue() {
        let one = CoverageStoredRun(length: 2, value: CoverageStoreElement(value: 1))
        let alsoOne = CoverageStoredRun(length: 4, value: CoverageStoreElement(value: 1))
        let two = CoverageStoredRun(length: 2, value: CoverageStoreElement(value: 2))
        let emptyValue = CoverageStoredRun(length: 1, value: CoverageStoreElement(value: 0))
        let nilRun = CoverageStoredRun.empty(length: 1)

        XCTAssertTrue(one.compareValue(alsoOne))
        XCTAssertFalse(one.compareValue(two))
        XCTAssertTrue(nilRun.compareValue(nilRun))
        XCTAssertTrue(emptyValue.compareValue(nilRun))
        XCTAssertTrue(nilRun.compareValue(emptyValue))
        XCTAssertFalse(one.compareValue(nilRun))
    }

    func testStoredRunRopeElementProperties() {
        let run = CoverageStoredRun(length: 4, value: nil)

        XCTAssertEqual(run.summary.length, 4)
        XCTAssertFalse(run.isEmpty)
        XCTAssertFalse(run.isUndersized)
        run.invariantCheck()

        XCTAssertEqual(CoverageStoredRun.Summary.maxNodeSize, 10)

        var summary = CoverageStoredRun.Summary.zero
        XCTAssertTrue(summary.isZero)
        summary.add(CoverageStoredRun.Summary(length: 5))
        XCTAssertFalse(summary.isZero)
        XCTAssertEqual(summary.length, 5)
        summary.subtract(CoverageStoredRun.Summary(length: 5))
        XCTAssertTrue(summary.isZero)
    }

    func testStoredRunSplit() {
        var run = CoverageStoredRun(length: 6, value: CoverageStoreElement(value: 1))
        let tail = run.split(at: 2)

        XCTAssertEqual(run.length, 2)
        XCTAssertEqual(tail.length, 4)
        XCTAssertEqual(tail.value, CoverageStoreElement(value: 1))
    }

    func testStoredRunEmptyLengthIsZeroLength() {
        let run = CoverageStoredRun.empty(length: 0)

        XCTAssertTrue(run.isEmpty)
        XCTAssertNil(run.value)
    }

    // MARK: - RangeStoreRun

    func testRangeStoreRunBasics() {
        var run = CoverageRun.empty(length: 3)
        XCTAssertTrue(run.isEmpty)
        XCTAssertNil(run.value)

        run.value = CoverageStoreElement(value: 1)
        XCTAssertFalse(run.isEmpty)

        var other = CoverageRun(length: 2, value: nil)
        run.subtractLength(other)
        XCTAssertEqual(run.length, 1)

        other.length = 2
        XCTAssertEqual(other.length, 2)
    }

    func testRangeStoreRunDebugDescription() {
        // Note: `value as? CustomDebugStringConvertible` always succeeds because `Optional` itself conforms to
        // `CustomDebugStringConvertible`, so the *optional's* description is interpolated.
        XCTAssertEqual(CoverageRun.empty(length: 2).debugDescription, "2 (nil)")

        let withValue = CoverageRun(length: 3, value: CoverageStoreElement(value: 9)).debugDescription
        XCTAssertTrue(withValue.hasPrefix("3 ("), "Unexpected description: \(withValue)")
        XCTAssertTrue(withValue.contains("9"))
    }
}
