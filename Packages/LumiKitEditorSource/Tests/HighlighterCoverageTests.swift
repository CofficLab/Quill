import AppKit
import EditorLanguageRuntime
import EditorTextView
import XCTest
@testable import EditorSource

/// Coverage for ``Highlighter`` — the coordinator between highlight providers, the styled range container and the
/// text storage.
///
/// The text view is created offscreen inside a scroll view so layout works, but no window is ever ordered front and
/// nothing is drawn.
@MainActor
final class HighlighterCoverageTests: XCTestCase {
    /// `Highlighter` holds the text view and attribute provider weakly, so fixtures must outlive each test.
    private var retained: [AnyObject] = []

    override func tearDown() {
        retained.removeAll()
        super.tearDown()
    }

    // MARK: - Fixtures

    @MainActor
    private final class RecordingProvider: HighlightProviding {
        var setUpCallCount = 0
        var lastSetUpLanguage: EditorLanguageContext?
        var willApplyEditRanges: [NSRange] = []
        var applyEditCalls: [(range: NSRange, delta: Int)] = []
        var applyEditResult: Result<IndexSet, Error> = .success(IndexSet())
        var queryResult: Result<[HighlightRange], Error> = .success([])
        private(set) var queryCallCount = 0
        private(set) var queriedRanges: [NSRange] = []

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
            queryCallCount += 1
            queriedRanges.append(range)
            completion(queryResult)
        }
    }

    private final class RecordingAttributes: ThemeAttributesProviding {
        static let keywordColor = NSColor.systemPink
        static let plainColor = NSColor.labelColor

        func attributesFor(_ capture: CaptureName?) -> [NSAttributedString.Key: Any] {
            [.foregroundColor: capture == .keyword ? Self.keywordColor : Self.plainColor]
        }
    }

    private func makeHighlighter(
        text: String = "let alpha = 1\nlet beta = 2\n",
        providers: [HighlightProviding]
    ) -> (highlighter: Highlighter, textView: TextView, attributes: RecordingAttributes) {
        let textView = EditorHighlightTestSupport.makeTextViewInScrollView(text: text)
        let attributes = RecordingAttributes()
        retained.append(textView)
        retained.append(attributes)
        providers.forEach { retained.append($0) }

        let highlighter = Highlighter(
            textView: textView,
            minimapView: nil,
            providers: providers,
            attributeProvider: attributes,
            language: .plainText
        )
        retained.append(highlighter)
        return (highlighter, textView, attributes)
    }

    private func settle(times: Int = 6) {
        for _ in 0..<times {
            let expectation = expectation(description: "settle")
            DispatchQueue.main.async { expectation.fulfill() }
            wait(for: [expectation], timeout: 1.0)
        }
    }

    /// Pumps the main run loop until `condition` holds or the (generous) timeout elapses.
    private func waitUntil(timeout: TimeInterval = 3.0, _ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            let expectation = expectation(description: "pump")
            DispatchQueue.main.async { expectation.fulfill() }
            wait(for: [expectation], timeout: 0.1)
        }
    }

    private func color(_ textView: TextView, at location: Int) -> NSColor? {
        textView.textStorage.attribute(.foregroundColor, at: location, effectiveRange: nil) as? NSColor
    }

    // MARK: - Setup

    func testInitSetsUpEveryProvider() {
        let first = RecordingProvider()
        let second = RecordingProvider()
        let _ = makeHighlighter(providers: [first, second])

        XCTAssertEqual(first.setUpCallCount, 1)
        XCTAssertEqual(second.setUpCallCount, 1)
        XCTAssertEqual(first.lastSetUpLanguage, .plainText)
    }

    func testInitWithNoProvidersDoesNotCrash() {
        let (highlighter, _, _) = makeHighlighter(providers: [])

        XCTAssertNil(highlighter.exportSnapshot(
            highlightRevision: 1,
            key: DocumentHighlightKey(fileURL: URL(fileURLWithPath: "/tmp/a"), content: "x", languageId: "plaintext")
        ))
    }

    // MARK: - invalidate

    func testInvalidateQueriesTheProviderForTheVisibleRange() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])

        highlighter.invalidate()

        XCTAssertGreaterThan(provider.queryCallCount, 0, "The visible range must produce at least one query.")
    }

    func testInvalidateWithIndexSetQueriesTheProvider() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])

        highlighter.invalidate(IndexSet(integersIn: NSRange(location: 0, length: 4)))

        XCTAssertGreaterThan(provider.queryCallCount, 0)
    }

    func testInvalidateWithEmptyIndexSetDoesNotQuery() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])

        highlighter.invalidate(IndexSet())

        XCTAssertEqual(provider.queryCallCount, 0)
    }

    func testVisibleSetDidUpdateTriggersQueries() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])

        highlighter.visibleSetDidUpdate(IndexSet(integersIn: NSRange(location: 0, length: 4)))

        XCTAssertGreaterThan(provider.queryCallCount, 0)
    }

    // MARK: - setLanguage

    func testSetLanguagePreservesAttributesByDefault() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(text: "ArchivePath: value\n", providers: [provider])
        textView.textStorage.addAttribute(
            .foregroundColor,
            value: NSColor.systemGreen,
            range: NSRange(location: 0, length: 11)
        )

        highlighter.setLanguage(language: .plainText)

        XCTAssertEqual(color(textView, at: 0), NSColor.systemGreen)
        XCTAssertEqual(provider.setUpCallCount, 2, "The provider is re-set-up with the new language.")
    }

    func testSetLanguageWithClearAllResetsAttributes() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(text: "ArchivePath: value\n", providers: [provider])
        textView.textStorage.addAttribute(
            .foregroundColor,
            value: NSColor.systemGreen,
            range: NSRange(location: 0, length: 11)
        )

        highlighter.setLanguage(language: .plainText, policy: .clearAll)

        XCTAssertEqual(color(textView, at: 0), RecordingAttributes.plainColor)
        XCTAssertEqual(provider.setUpCallCount, 2)
    }

    // MARK: - styleContainerDidUpdate

    func testApplyingHighlightsWritesAttributesIntoTheTextStorage() {
        let provider = RecordingProvider()
        provider.queryResult = .success([
            HighlightRange(range: NSRange(location: 0, length: 3), capture: .keyword)
        ])
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])

        highlighter.invalidate()

        XCTAssertEqual(color(textView, at: 0), RecordingAttributes.keywordColor)
        XCTAssertEqual(color(textView, at: 12), RecordingAttributes.plainColor)
    }

    func testStyleContainerDidUpdateForAnEmptyRangeIsHarmless() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])

        highlighter.styleContainerDidUpdate(in: NSRange(location: 0, length: 0))

        XCTAssertEqual(textView.textStorage.length, "let alpha = 1\nlet beta = 2\n".utf16.count)
    }

    // MARK: - Snapshots

    func testExportSnapshotWithoutHighlightsReturnsNil() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])
        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/export.txt"),
            content: "let alpha = 1\nlet beta = 2\n",
            languageId: "plaintext"
        )

        XCTAssertNil(highlighter.exportSnapshot(highlightRevision: 3, key: key))
    }

    func testExportSnapshotAfterHighlightsReturnsRuns() {
        let provider = RecordingProvider()
        provider.queryResult = .success([
            HighlightRange(range: NSRange(location: 0, length: 3), capture: .keyword)
        ])
        let (highlighter, _, _) = makeHighlighter(providers: [provider])
        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/export.txt"),
            content: "let alpha = 1\nlet beta = 2\n",
            languageId: "plaintext"
        )

        highlighter.invalidate()
        let snapshot = highlighter.exportSnapshot(highlightRevision: 3, key: key)

        XCTAssertNotNil(snapshot)
        XCTAssertEqual(snapshot?.highlightRevision, 3)
        XCTAssertEqual(snapshot?.key, key)
        XCTAssertEqual(snapshot?.runs.first?.capture, .keyword)
    }

    func testMarkSnapshotRestoredWithMismatchedContentIsANoOp() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])
        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/restore.txt"),
            content: "something else",
            languageId: "plaintext"
        )

        highlighter.markSnapshotRestored(
            key: key,
            content: "let alpha = 1\nlet beta = 2\n",
            highlightRevision: 1,
            runs: [HighlightRange(range: NSRange(location: 0, length: 3), capture: .keyword)]
        )

        XCTAssertEqual(provider.queryCallCount, 0)
    }

    func testMarkSnapshotRestoredWithExplicitRunsDoesNotQuery() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])
        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/restore.txt"),
            content: "let alpha = 1\nlet beta = 2\n",
            languageId: "plaintext"
        )

        highlighter.markSnapshotRestored(
            key: key,
            content: "let alpha = 1\nlet beta = 2\n",
            highlightRevision: 1,
            runs: [HighlightRange(range: NSRange(location: 0, length: 3), capture: .keyword)]
        )

        XCTAssertEqual(provider.queryCallCount, 0, "Restoring a snapshot must not query the provider.")
    }

    func testMarkSnapshotRestoredWithEmptyRunsIsANoOp() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])
        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/restore.txt"),
            content: "let alpha = 1\nlet beta = 2\n",
            languageId: "plaintext"
        )

        highlighter.markSnapshotRestored(key: key, content: key.contentDigest, highlightRevision: 1, runs: [])

        XCTAssertEqual(provider.queryCallCount, 0)
    }

    func testMarkSnapshotRestoredWithoutRunsFallsBackToTheContainer() {
        let provider = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [provider])
        let content = "let alpha = 1\nlet beta = 2\n"
        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/restore.txt"),
            content: content,
            languageId: "plaintext"
        )

        highlighter.markSnapshotRestored(key: key, content: content, highlightRevision: 1)

        XCTAssertEqual(provider.queryCallCount, 0)
    }

    // MARK: - setProviders

    func testSetProvidersRemovesAProvider() {
        let first = RecordingProvider()
        let second = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [first, second])

        highlighter.setProviders([first])

        XCTAssertEqual(first.setUpCallCount, 1)
        XCTAssertEqual(second.setUpCallCount, 1)
    }

    func testSetProvidersAddsANewProvider() {
        let first = RecordingProvider()
        let second = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [first])

        highlighter.setProviders([first, second])

        XCTAssertEqual(second.setUpCallCount, 1, "A newly inserted provider must be set up.")
        XCTAssertEqual(first.setUpCallCount, 1, "An existing provider must not be set up again.")
    }

    func testSetProvidersReordersProviders() {
        let first = RecordingProvider()
        let second = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [first, second])

        highlighter.setProviders([second, first])

        XCTAssertEqual(first.setUpCallCount, 1)
        XCTAssertEqual(second.setUpCallCount, 1)
    }

    func testSetProvidersToAnEmptyArrayRemovesEverything() {
        let first = RecordingProvider()
        let (highlighter, _, _) = makeHighlighter(providers: [first])

        highlighter.setProviders([])

        XCTAssertEqual(first.setUpCallCount, 1)
    }

    // MARK: - NSTextStorageDelegate

    func testWillProcessEditingIgnoresAttributeOnlyEdits() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])

        highlighter.textStorage(
            textView.textStorage,
            willProcessEditing: .editedAttributes,
            range: NSRange(location: 0, length: 4),
            changeInLength: 0
        )

        XCTAssertTrue(provider.willApplyEditRanges.isEmpty)
    }

    func testWillProcessEditingForwardsCharacterEdits() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])

        highlighter.textStorage(
            textView.textStorage,
            willProcessEditing: .editedCharacters,
            range: NSRange(location: 0, length: 4),
            changeInLength: 0
        )

        XCTAssertEqual(provider.willApplyEditRanges, [NSRange(location: 0, length: 4)])
    }

    func testDidProcessEditingIgnoresAttributeOnlyEdits() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])
        highlighter.highlightDebounceDuration = .milliseconds(1)

        highlighter.textStorage(
            textView.textStorage,
            didProcessEditing: .editedAttributes,
            range: NSRange(location: 0, length: 4),
            changeInLength: 0
        )
        settle()

        XCTAssertTrue(provider.applyEditCalls.isEmpty)
    }

    func testDidProcessEditingForwardsCharacterEditsAfterDebounce() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])
        highlighter.highlightDebounceDuration = .milliseconds(1)

        highlighter.textStorage(
            textView.textStorage,
            didProcessEditing: .editedCharacters,
            range: NSRange(location: 4, length: 6),
            changeInLength: 2
        )

        waitUntil { !provider.applyEditCalls.isEmpty }

        XCTAssertEqual(provider.applyEditCalls.count, 1)
        XCTAssertEqual(provider.applyEditCalls.first?.range, NSRange(location: 4, length: 4))
        XCTAssertEqual(provider.applyEditCalls.first?.delta, 2)
    }

    func testDidProcessEditingCoalescesRapidEdits() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])
        highlighter.highlightDebounceDuration = .milliseconds(40)

        highlighter.textStorage(
            textView.textStorage,
            didProcessEditing: .editedCharacters,
            range: NSRange(location: 0, length: 3),
            changeInLength: 3
        )
        highlighter.textStorage(
            textView.textStorage,
            didProcessEditing: .editedCharacters,
            range: NSRange(location: 4, length: 3),
            changeInLength: 3
        )

        waitUntil { !provider.applyEditCalls.isEmpty }
        settle()

        XCTAssertEqual(provider.applyEditCalls.count, 1, "The debounce task cancels the earlier request.")
        XCTAssertEqual(provider.applyEditCalls.first?.range, NSRange(location: 4, length: 0))
    }

    func testDidProcessEditingWithDeletionsSkipsVisibleSetInsertion() {
        let provider = RecordingProvider()
        let (highlighter, textView, _) = makeHighlighter(providers: [provider])
        highlighter.highlightDebounceDuration = .milliseconds(1)

        highlighter.textStorage(
            textView.textStorage,
            didProcessEditing: .editedCharacters,
            range: NSRange(location: 0, length: 0),
            changeInLength: -3
        )

        waitUntil { !provider.applyEditCalls.isEmpty }

        XCTAssertEqual(provider.applyEditCalls.first?.delta, -3)
    }
}
