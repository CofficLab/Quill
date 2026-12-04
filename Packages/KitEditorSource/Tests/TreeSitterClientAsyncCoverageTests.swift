import AppKit
import EditorLanguageRuntime
import EditorTextView
import SwiftTreeSitter
import XCTest
@testable import EditorSource

/// Coverage for the asynchronous branches of ``TreeSitterClient``.
///
/// The test process registers no tree-sitter grammars, so every language layer has a `nil` language and a `nil`
/// tree. Instead of building enormous documents to reach the asynchronous branches, these tests temporarily lower
/// `TreeSitterClient.Constants.maxSyncEditLength` / `maxSyncQueryLength` / `maxSyncContentLength` and restore them
/// with `defer`. Every assertion therefore only checks that the completion handler runs with the documented
/// "no grammar" payload.
@MainActor
final class TreeSitterClientAsyncCoverageTests: XCTestCase {
    // MARK: - Fixtures

    private func makeTextView(_ string: String) -> TextView {
        TextView(
            string: string,
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            wrapLines: false
        )
    }

    /// Creates a client whose state is already built synchronously, then switches it to asynchronous operation.
    private func makeAsyncClient(_ string: String = "hello world\n") -> (TreeSitterClient, TextView) {
        let textView = makeTextView(string)
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.setUp(textView: textView, codeLanguage: .plainText)
        client.forceSyncOperation = false
        return (client, textView)
    }

    /// Occupies the executor's queue so that any following `.edit` / `.access` operation has to wait in the
    /// spin-lock loop. This makes both "sync is unavailable" and cancellation deterministic.
    private func blockExecutor(_ executor: TreeSitterExecutor, seconds: TimeInterval = 1.0) {
        executor.execAsync(
            priority: .reset,
            operation: { Thread.sleep(forTimeInterval: seconds) },
            onCancel: {}
        )
    }

    // MARK: - Verbose logging

    func testAttachLogsWhenVerboseIsEnabled() {
        let previous = TreeSitterClient.verbose
        TreeSitterClient.verbose = true
        defer { TreeSitterClient.verbose = previous }

        let textView = makeTextView("verbose\n")
        let client = TreeSitterClient()
        client.forceSyncOperation = true

        client.setUp(textView: textView, codeLanguage: .plainText)

        XCTAssertNotNil(client.state)
        XCTAssertNotNil(client.attachedDocumentKey)
    }

    func testAttachLogsWhenVerboseIsEnabledAndTheStateComesFromTheStore() {
        let previous = TreeSitterClient.verbose
        TreeSitterClient.verbose = true
        defer { TreeSitterClient.verbose = previous }

        let store = TreeSitterDocumentStore()
        let textView = makeTextView("verbose cached\n")
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.documentStore = store

        let key = DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/tree-sitter-async-verbose.txt"),
            content: "verbose cached\n",
            languageId: "plaintext"
        )
        client.attach(documentKey: key, textView: textView, codeLanguage: .plainText)
        let firstState = client.state

        client.attach(documentKey: key, textView: textView, codeLanguage: .plainText)

        XCTAssertTrue(client.state === firstState)
    }

    // MARK: - applyEdit

    func testApplyEditRunsAsynchronouslyForLongEdits() {
        let (client, textView) = makeAsyncClient()
        let previous = TreeSitterClient.Constants.maxSyncEditLength
        TreeSitterClient.Constants.maxSyncEditLength = -1
        defer { TreeSitterClient.Constants.maxSyncEditLength = previous }

        let expectation = expectation(description: "async edit applied")
        client.applyEdit(textView: textView, range: NSRange(location: 0, length: 0), delta: 1) { result in
            switch result {
            case .success(let ranges):
                XCTAssertTrue(ranges.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testApplyEditRunsAsynchronouslyForLongDocuments() {
        let (client, textView) = makeAsyncClient()
        let previous = TreeSitterClient.Constants.maxSyncContentLength
        TreeSitterClient.Constants.maxSyncContentLength = -1
        defer { TreeSitterClient.Constants.maxSyncContentLength = previous }

        let expectation = expectation(description: "async edit applied")
        client.applyEdit(textView: textView, range: NSRange(location: 0, length: 0), delta: 1) { result in
            switch result {
            case .success(let ranges):
                XCTAssertTrue(ranges.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testApplyEditFallsBackToAsyncWhenSyncIsUnavailable() {
        let (client, textView) = makeAsyncClient()
        blockExecutor(client.executor, seconds: 0.3)

        let expectation = expectation(description: "edit applied after the queue drains")
        client.applyEdit(textView: textView, range: NSRange(location: 0, length: 0), delta: 1) { result in
            switch result {
            case .success(let ranges):
                XCTAssertTrue(ranges.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testApplyEditCancellationQueuesTheEditAndReportsCancellation() {
        let (client, textView) = makeAsyncClient()
        let previous = TreeSitterClient.Constants.maxSyncEditLength
        TreeSitterClient.Constants.maxSyncEditLength = -1
        defer { TreeSitterClient.Constants.maxSyncEditLength = previous }

        blockExecutor(client.executor)

        let expectation = expectation(description: "edit cancelled")
        client.applyEdit(textView: textView, range: NSRange(location: 0, length: 0), delta: 1) { result in
            switch result {
            case .success(let ranges):
                XCTFail("Expected a cancellation, got \(ranges)")
            case .failure(let error):
                XCTAssertTrue(error is HighlightProvidingError, "Unexpected error: \(error)")
            }
            expectation.fulfill()
        }

        // The `.edit` task cannot run while the `.reset` task holds the queue, so cancelling it here is
        // deterministic: the task is guaranteed to observe `Task.isCancelled` while waiting.
        client.executor.cancelAll(below: .reset)

        wait(for: [expectation], timeout: 5.0)
        XCTAssertEqual(client.pendingEdits.value().count, 1, "A cancelled edit must be queued for replay.")
    }

    // MARK: - queryHighlightsFor

    func testQueryHighlightsForRunsAsynchronouslyForLongQueries() {
        let (client, textView) = makeAsyncClient()
        let previous = TreeSitterClient.Constants.maxSyncQueryLength
        TreeSitterClient.Constants.maxSyncQueryLength = -1
        defer { TreeSitterClient.Constants.maxSyncQueryLength = previous }

        let expectation = expectation(description: "async query finished")
        client.queryHighlightsFor(textView: textView, range: NSRange(location: 0, length: 4)) { result in
            switch result {
            case .success(let highlights):
                XCTAssertTrue(highlights.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testQueryHighlightsForRunsAsynchronouslyForLongDocuments() {
        let (client, textView) = makeAsyncClient()
        let previous = TreeSitterClient.Constants.maxSyncContentLength
        TreeSitterClient.Constants.maxSyncContentLength = -1
        defer { TreeSitterClient.Constants.maxSyncContentLength = previous }

        let expectation = expectation(description: "async query finished")
        client.queryHighlightsFor(textView: textView, range: NSRange(location: 0, length: 4)) { result in
            switch result {
            case .success(let highlights):
                XCTAssertTrue(highlights.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testQueryHighlightsForFallsBackToAsyncWhenSyncIsUnavailable() {
        let (client, textView) = makeAsyncClient()
        blockExecutor(client.executor, seconds: 0.3)

        let expectation = expectation(description: "query finished after the queue drains")
        client.queryHighlightsFor(textView: textView, range: NSRange(location: 0, length: 4)) { result in
            switch result {
            case .success(let highlights):
                XCTAssertTrue(highlights.isEmpty)
            case .failure(let error):
                XCTFail("Unexpected failure: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    func testQueryHighlightsForCancellationReportsCancellation() {
        let (client, textView) = makeAsyncClient()
        let previous = TreeSitterClient.Constants.maxSyncQueryLength
        TreeSitterClient.Constants.maxSyncQueryLength = -1
        defer { TreeSitterClient.Constants.maxSyncQueryLength = previous }

        blockExecutor(client.executor)

        let expectation = expectation(description: "query cancelled")
        client.queryHighlightsFor(textView: textView, range: NSRange(location: 0, length: 4)) { result in
            switch result {
            case .success(let highlights):
                XCTFail("Expected a cancellation, got \(highlights)")
            case .failure(let error):
                XCTAssertTrue(error is HighlightProvidingError, "Unexpected error: \(error)")
            }
            expectation.fulfill()
        }

        client.executor.cancelAll(below: .reset)

        wait(for: [expectation], timeout: 5.0)
    }

    func testQueryHighlightsForFailsWhenTheClientHasNoState() {
        let textView = makeTextView("hello world\n")
        let client = TreeSitterClient()
        let previous = TreeSitterClient.Constants.maxSyncQueryLength
        TreeSitterClient.Constants.maxSyncQueryLength = -1
        defer { TreeSitterClient.Constants.maxSyncQueryLength = previous }

        let expectation = expectation(description: "query failed")
        client.queryHighlightsFor(textView: textView, range: NSRange(location: 0, length: 4)) { result in
            switch result {
            case .success(let highlights):
                XCTFail("Expected a failure without a state, got \(highlights)")
            case .failure(let error):
                XCTAssertTrue(error is HighlightProvidingError, "Unexpected error: \(error)")
            }
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)
    }

    // MARK: - Async node queries

    func testAsyncNodesAtWithInvalidRangeReturnsEmpty() async throws {
        let (client, _) = makeAsyncClient()

        // `NSRange.tsRange` rejects negative locations, so the async guard returns early.
        let nodes = try await client.nodesAt(range: NSRange(location: -1, length: 4))

        XCTAssertTrue(nodes.isEmpty)
    }

    func testAsyncNodesAtLocationForwardsToTheRangeVariant() async throws {
        let (client, _) = makeAsyncClient()

        let nodes = try await client.nodesAt(location: 2)

        XCTAssertTrue(nodes.isEmpty)
    }

    func testAsyncNodesAtWorksBeforeSetUp() async throws {
        let client = TreeSitterClient()

        let nodes = try await client.nodesAt(range: NSRange(location: 0, length: 2))

        XCTAssertTrue(nodes.isEmpty)
    }
}
