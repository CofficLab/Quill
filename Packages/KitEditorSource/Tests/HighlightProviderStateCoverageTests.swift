import AppKit
import EditorLanguageRuntime
import EditorTextView
import XCTest
@testable import EditorSource

/// Coverage for `HighlightProviderState`.
///
/// Every test drives the state machine through a recording `HighlightProviding` stub and a recording
/// `HighlightProviderStateDelegate`, so no real highlighting, layout or window is involved. The visible set is set
/// explicitly so the chunking behaviour is deterministic.
@MainActor
final class HighlightProviderStateCoverageTests: XCTestCase {
    /// `HighlightProviderState` holds its text view and visible range provider weakly, so the fixtures have to be
    /// retained by the test case for the duration of each test.
    private var retainedFixtures: [AnyObject] = []

    override func tearDown() {
        retainedFixtures.removeAll()
        super.tearDown()
    }

    // MARK: - Fixtures

    @MainActor
    private final class RecordingHighlightProvider: HighlightProviding {
        var setUpCallCount = 0
        var lastSetUpLanguage: EditorLanguageContext?
        var willApplyEditRanges: [NSRange] = []
        var applyEditCalls: [(range: NSRange, delta: Int)] = []
        var applyEditResult: Result<IndexSet, Error> = .success(IndexSet())

        var queryResults: [Result<[HighlightRange], Error>] = []
        var defaultQueryResult: Result<[HighlightRange], Error> = .success([])
        private(set) var queryCallCount = 0
        private(set) var queriedRanges: [NSRange] = []

        /// Runs immediately before the query completion is delivered. Used to mutate the text view.
        var beforeCompletion: ((TextView, NSRange) -> Void)?

        func setUp(textView: TextView, codeLanguage: EditorLanguageContext) {
            setUpCallCount += 1
            lastSetUpLanguage = codeLanguage
        }

        func willApplyEdit(textView: TextView, range: NSRange) {
            willApplyEditRanges.append(range)
        }

        func applyEdit(
            textView: TextView,
            range: NSRange,
            delta: Int,
            completion: @escaping @MainActor (Result<IndexSet, Error>) -> Void
        ) {
            applyEditCalls.append((range: range, delta: delta))
            completion(applyEditResult)
        }

        func queryHighlightsFor(
            textView: TextView,
            range: NSRange,
            completion: @escaping @MainActor (Result<[HighlightRange], Error>) -> Void
        ) {
            let index = queryCallCount
            queryCallCount += 1
            queriedRanges.append(range)
            beforeCompletion?(textView, range)
            completion(index < queryResults.count ? queryResults[index] : defaultQueryResult)
        }
    }

    @MainActor
    private final class RecordingHighlightDelegate: HighlightProviderStateDelegate {
        struct Applied {
            let provider: Int
            let highlights: [HighlightRange]
            let rangeToHighlight: NSRange
        }

        private(set) var applied: [Applied] = []

        func applyHighlightResult(
            provider: Int,
            highlights: [HighlightRange],
            rangeToHighlight: NSRange
        ) {
            applied.append(
                Applied(provider: provider, highlights: highlights, rangeToHighlight: rangeToHighlight)
            )
        }
    }

    private func makeTextView(_ text: String) -> TextView {
        TextView(
            string: text,
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            wrapLines: false
        )
    }

    private func makeState(
        text: String,
        provider: RecordingHighlightProvider,
        delegate: RecordingHighlightDelegate,
        id: Int = 7
    ) -> HighlightProviderState {
        let textView = makeTextView(text)
        let visibleRangeProvider = VisibleRangeProvider(textView: textView, minimapView: nil)
        visibleRangeProvider.visibleSet = IndexSet(integersIn: textView.documentRange)
        retainedFixtures.append(textView)
        retainedFixtures.append(visibleRangeProvider)

        return HighlightProviderState(
            id: id,
            delegate: delegate,
            highlightProvider: provider,
            textView: textView,
            visibleRangeProvider: visibleRangeProvider,
            language: .plainText
        )
    }

    private func makeSnapshot(text: String, runs: [HighlightRange]) -> DocumentHighlightSnapshot {
        DocumentHighlightSnapshot(
            key: DocumentHighlightKey(
                fileURL: URL(fileURLWithPath: "/tmp/highlight-provider-state-coverage.txt"),
                content: text,
                languageId: "plaintext"
            ),
            highlightRevision: 1,
            runs: runs
        )
    }

    // MARK: - Set up

    func testInitSendsSetUpToTheProvider() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()

        _ = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        XCTAssertEqual(provider.setUpCallCount, 1)
        XCTAssertEqual(provider.lastSetUpLanguage?.descriptor.languageId, "plaintext")
    }

    func testSetLanguageForwardsToTheProvider() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.setLanguage(language: .plainText)

        XCTAssertEqual(provider.setUpCallCount, 2)
    }

    // MARK: - restore(snapshot:)

    func testRestoreMarksTheSnapshotRangesAsValid() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.restore(
            snapshot: makeSnapshot(
                text: text,
                runs: [HighlightRange(range: NSRange(location: 0, length: length), capture: nil)]
            )
        )
        state.highlightInvalidRanges()

        XCTAssertEqual(provider.queryCallCount, 0)
        XCTAssertTrue(delegate.applied.isEmpty)
    }

    func testRestoreIgnoresNotFoundAndEmptyRuns() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.restore(
            snapshot: makeSnapshot(
                text: text,
                runs: [
                    HighlightRange(range: NSRange(location: NSNotFound, length: 0), capture: nil),
                    HighlightRange(range: NSRange(location: 3, length: 0), capture: nil)
                ]
            )
        )
        state.highlightInvalidRanges()

        XCTAssertEqual(provider.queryCallCount, 1)
        XCTAssertEqual(provider.queriedRanges, [NSRange(location: 0, length: length)])
    }

    func testRestoreReplacesPreviouslyValidRanges() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.restore(
            snapshot: makeSnapshot(
                text: text,
                runs: [HighlightRange(range: NSRange(location: 0, length: length), capture: nil)]
            )
        )
        state.restore(snapshot: makeSnapshot(text: text, runs: []))
        state.highlightInvalidRanges()

        XCTAssertEqual(provider.queryCallCount, 1)
        XCTAssertEqual(provider.queriedRanges, [NSRange(location: 0, length: length)])
    }

    // MARK: - Invalidation

    func testInvalidateWithAnEmptySetIsANoOp() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate(IndexSet())

        XCTAssertEqual(provider.queryCallCount, 0)
        XCTAssertTrue(delegate.applied.isEmpty)
    }

    func testInvalidateQueriesTheWholeDocumentOnce() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(provider.queryCallCount, 1)
        XCTAssertEqual(provider.queriedRanges, [NSRange(location: 0, length: length)])
        XCTAssertEqual(delegate.applied.count, 1)
        XCTAssertEqual(delegate.applied.first?.provider, 7)
        XCTAssertEqual(delegate.applied.first?.rangeToHighlight, NSRange(location: 0, length: length))
    }

    func testValidRangesAreNotQueriedTwice() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()
        state.highlightInvalidRanges()

        XCTAssertEqual(provider.queryCallCount, 1)
    }

    func testInvalidateRequeriesOnlyTheInvalidatedRange() {
        let text = "hello world\n"
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.invalidate()
        provider.queryResults = []
        let baseline = provider.queryCallCount

        state.invalidate(IndexSet(integersIn: NSRange(location: 5, length: 5)))

        XCTAssertEqual(provider.queryCallCount, baseline + 1)
        XCTAssertEqual(provider.queriedRanges.last, NSRange(location: 5, length: 5))
    }

    func testHighlightInvalidRangesChunksLargeRanges() {
        let text = String(repeating: "ab\n", count: 3334) // 10002 UTF-16 units
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(provider.queryCallCount, 3)
        XCTAssertEqual(provider.queriedRanges, [
            NSRange(location: 0, length: 4096),
            NSRange(location: 4096, length: 4096),
            NSRange(location: 8192, length: length - 8192)
        ])
    }

    // MARK: - Query results

    func testHighlightsAreClampedToTheQueriedRange() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        provider.defaultQueryResult = .success([
            HighlightRange(range: NSRange(location: 0, length: 5), capture: .property),
            HighlightRange(range: NSRange(location: 10, length: 20), capture: .keyword)
        ])
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(delegate.applied.count, 1)
        let highlights = delegate.applied.first?.highlights ?? []
        XCTAssertEqual(highlights.count, 2)
        XCTAssertEqual(highlights.first?.range, NSRange(location: 0, length: 5))
        XCTAssertEqual(highlights.first?.capture, .property)
        XCTAssertEqual(highlights.last?.range, NSRange(location: 10, length: length - 10))
        XCTAssertEqual(highlights.last?.capture, .keyword)
    }

    func testHighlightsOutsideTheQueriedRangeAreDropped() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        provider.defaultQueryResult = .success([
            HighlightRange(range: NSRange(location: length + 8, length: 5), capture: .property),
            HighlightRange(range: NSRange(location: length, length: 4), capture: .keyword)
        ])
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(delegate.applied.count, 1)
        XCTAssertTrue(delegate.applied.first?.highlights.isEmpty ?? false)
    }

    func testQueryForARangeOutsideTheDocumentIsIgnored() {
        let provider = RecordingHighlightProvider()
        provider.beforeCompletion = { textView, _ in
            textView.string = ""
        }
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(provider.queryCallCount, 1)
        XCTAssertTrue(delegate.applied.isEmpty)
    }

    func testNonCancellationFailureDoesNotApplyOrRetry() {
        let provider = RecordingHighlightProvider()
        provider.defaultQueryResult = .failure(NSError(domain: "coverage", code: 1))
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(provider.queryCallCount, 1)
        XCTAssertTrue(delegate.applied.isEmpty)
    }

    func testCancellationFailureRetriesTheRange() {
        let text = "hello world\n"
        let length = (text as NSString).length
        let provider = RecordingHighlightProvider()
        provider.queryResults = [
            .failure(HighlightProvidingError.operationCancelled),
            .success([HighlightRange(range: NSRange(location: 0, length: 5), capture: .property)])
        ]
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: text, provider: provider, delegate: delegate)

        state.invalidate()

        XCTAssertEqual(provider.queryCallCount, 2)
        XCTAssertEqual(provider.queriedRanges, [
            NSRange(location: 0, length: length),
            NSRange(location: 0, length: length)
        ])
        XCTAssertEqual(delegate.applied.count, 1)
        XCTAssertEqual(delegate.applied.first?.highlights.first?.range, NSRange(location: 0, length: 5))
    }

    // MARK: - Storage edits

    func testStorageWillUpdateForwardsToTheProvider() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.storageWillUpdate(in: NSRange(location: 2, length: 3))

        XCTAssertEqual(provider.willApplyEditRanges, [NSRange(location: 2, length: 3)])
    }

    func testStorageDidUpdateForwardsTheEditToTheProvider() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.storageDidUpdate(range: NSRange(location: 5, length: 0), delta: 3)

        XCTAssertEqual(provider.applyEditCalls.count, 1)
        XCTAssertEqual(provider.applyEditCalls.first?.range, NSRange(location: 5, length: 0))
        XCTAssertEqual(provider.applyEditCalls.first?.delta, 3)
        XCTAssertEqual(provider.queryCallCount, 1)
    }

    func testStorageDidUpdateInvalidatesTheEditedRange() {
        let provider = RecordingHighlightProvider()
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()
        let baseline = provider.queryCallCount

        state.storageDidUpdate(range: NSRange(location: 5, length: 0), delta: 3)

        XCTAssertEqual(provider.queryCallCount, baseline + 1)
        XCTAssertEqual(provider.queriedRanges.last, NSRange(location: 5, length: 3))
    }

    func testStorageDidUpdateInvalidatesTheProviderIndices() {
        let provider = RecordingHighlightProvider()
        provider.applyEditResult = .success(IndexSet(integersIn: NSRange(location: 0, length: 2)))
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()
        let baseline = provider.queryCallCount

        state.storageDidUpdate(range: NSRange(location: 8, length: 0), delta: 0)

        XCTAssertEqual(provider.queryCallCount, baseline + 1)
        XCTAssertEqual(provider.queriedRanges.last, NSRange(location: 0, length: 2))
    }

    func testStorageDidUpdateCancellationInvalidatesTheEditedRange() {
        let provider = RecordingHighlightProvider()
        provider.applyEditResult = .failure(HighlightProvidingError.operationCancelled)
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()
        let baseline = provider.queryCallCount

        state.storageDidUpdate(range: NSRange(location: 5, length: 2), delta: 0)

        XCTAssertEqual(provider.queryCallCount, baseline + 1)
        XCTAssertEqual(provider.queriedRanges.last, NSRange(location: 5, length: 2))
    }

    func testStorageDidUpdateWithAnEmptyInvalidatedRangeDoesNotQuery() {
        let provider = RecordingHighlightProvider()
        provider.applyEditResult = .failure(HighlightProvidingError.operationCancelled)
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()
        let baseline = provider.queryCallCount

        state.storageDidUpdate(range: NSRange(location: 5, length: 0), delta: 0)

        XCTAssertEqual(provider.queryCallCount, baseline)
    }

    func testStorageDidUpdateFailureDoesNothing() {
        let provider = RecordingHighlightProvider()
        provider.applyEditResult = .failure(NSError(domain: "coverage", code: 2))
        let delegate = RecordingHighlightDelegate()
        let state = makeState(text: "hello world\n", provider: provider, delegate: delegate)

        state.invalidate()
        let baseline = provider.queryCallCount
        let appliedBaseline = delegate.applied.count

        state.storageDidUpdate(range: NSRange(location: 5, length: 2), delta: 0)

        XCTAssertEqual(provider.queryCallCount, baseline)
        XCTAssertEqual(delegate.applied.count, appliedBaseline)
    }
}
