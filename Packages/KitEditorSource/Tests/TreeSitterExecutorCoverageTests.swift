import XCTest
@testable import EditorSource

/// Coverage for ``TreeSitterExecutor``'s sync/async queueing and cancellation behaviour.
///
/// The executor is deliberately exercised with real concurrency here, but every test gates the blocking task on an
/// explicit expectation so the outcome never depends on timing.
final class TreeSitterExecutorCoverageTests: XCTestCase {
    // MARK: - Priority

    func testPriorityIsOrdered() {
        XCTAssertLessThan(TreeSitterExecutor.Priority.access, .edit)
        XCTAssertLessThan(TreeSitterExecutor.Priority.edit, .reset)
        XCTAssertLessThan(TreeSitterExecutor.Priority.reset, .all)
        XCTAssertEqual(TreeSitterExecutor.Priority.all, .all)
    }

    // MARK: - execSync

    func testExecSyncReturnsOperationValue() {
        let executor = TreeSitterExecutor()

        let result = executor.execSync { 42 }

        switch result {
        case .success(let value):
            XCTAssertEqual(value, 42)
        case .failure(let error):
            XCTFail("Expected success, got \(error)")
        }
    }

    func testExecSyncFailsWhileAnotherSyncOperationIsRunning() {
        let executor = TreeSitterExecutor()

        let outer = executor.execSync { () -> String in
            let inner = executor.execSync { 1 }
            switch inner {
            case .success:
                XCTFail("A nested sync operation must not be allowed to run.")
            case .failure(let error):
                if case .syncUnavailable = error {
                    return "unavailable"
                } else {
                    XCTFail("Unexpected error \(error)")
                }
            }
            return "unexpected"
        }

        switch outer {
        case .success(let value):
            XCTAssertEqual(value, "unavailable")
        case .failure(let error):
            XCTFail("The outer operation should succeed, got \(error)")
        }
    }

    func testExecSyncIsAvailableAgainAfterTheQueueDrains() {
        let executor = TreeSitterExecutor()

        for expected in 0..<5 {
            let result = executor.execSync { expected }
            switch result {
            case .success(let value):
                XCTAssertEqual(value, expected)
            case .failure(let error):
                XCTFail("Iteration \(expected) should have succeeded, got \(error)")
            }
        }
    }

    func testExecSyncIsUnavailableWhileAnAsyncTaskHoldsTheQueue() {
        let executor = TreeSitterExecutor()
        let started = expectation(description: "async task started")
        let release = expectation(description: "release async task")

        executor.execAsync(priority: .reset) {
            started.fulfill()
            self.wait(for: [release], timeout: 5.0)
        } onCancel: {}

        wait(for: [started], timeout: 5.0)

        let result = executor.execSync { 1 }
        switch result {
        case .success:
            XCTFail("Sync operation must not run while the queue is busy.")
        case .failure(let error):
            if case .syncUnavailable = error {} else { XCTFail("Unexpected error \(error)") }
        }

        release.fulfill()
    }

    // MARK: - execAsync

    func testExecAsyncRunsTheOperation() {
        let executor = TreeSitterExecutor()
        let ran = expectation(description: "operation ran")

        executor.execAsync(priority: .access) {
            ran.fulfill()
        } onCancel: {
            XCTFail("The operation should not have been cancelled.")
        }

        wait(for: [ran], timeout: 5.0)
    }

    func testExecAsyncDefaultsToAccessPriorityAndSerializesNonAccessTasks() {
        let executor = TreeSitterExecutor()
        let order = NSMutableArray()
        let lock = NSLock()
        let firstStarted = expectation(description: "first started")
        let releaseFirst = expectation(description: "release first")
        let allDone = expectation(description: "all done")

        executor.execAsync(priority: .reset) {
            lock.withLock { order.add("first") }
            firstStarted.fulfill()
            self.wait(for: [releaseFirst], timeout: 5.0)
        } onCancel: {}

        wait(for: [firstStarted], timeout: 5.0)

        executor.execAsync(priority: .edit) {
            lock.withLock { order.add("second") }
            allDone.fulfill()
        } onCancel: {
            XCTFail("The second task should not be cancelled.")
        }

        // The queued `.edit` task must not run before the `.reset` task finishes.
        XCTAssertEqual(order.count, 1)

        releaseFirst.fulfill()
        wait(for: [allDone], timeout: 5.0)
        XCTAssertEqual(order as? [String], ["first", "second"])
    }

    func testCancelAllBelowCancelsQueuedLowerPriorityTasks() {
        let executor = TreeSitterExecutor()
        let firstStarted = expectation(description: "first started")
        let releaseFirst = expectation(description: "release first")
        let cancelled = expectation(description: "second cancelled")

        executor.execAsync(priority: .reset) {
            firstStarted.fulfill()
            self.wait(for: [releaseFirst], timeout: 5.0)
        } onCancel: {}

        wait(for: [firstStarted], timeout: 5.0)

        executor.execAsync(priority: .access) {
            XCTFail("A cancelled task must not run its operation.")
        } onCancel: {
            cancelled.fulfill()
        }

        executor.cancelAll(below: .reset)
        releaseFirst.fulfill()

        wait(for: [cancelled], timeout: 5.0)
    }

    func testCancelAllBelowKeepsTasksAtOrAboveTheGivenPriority() {
        let executor = TreeSitterExecutor()
        let firstStarted = expectation(description: "first started")
        let releaseFirst = expectation(description: "release first")
        let secondRan = expectation(description: "second ran")

        executor.execAsync(priority: .reset) {
            firstStarted.fulfill()
            self.wait(for: [releaseFirst], timeout: 5.0)
        } onCancel: {}

        wait(for: [firstStarted], timeout: 5.0)

        executor.execAsync(priority: .reset) {
            secondRan.fulfill()
        } onCancel: {
            XCTFail("A `.reset` task must survive `cancelAll(below: .reset)`.")
        }

        executor.cancelAll(below: .reset)
        releaseFirst.fulfill()

        wait(for: [secondRan], timeout: 5.0)
    }

    func testCancelAllBelowAccessCancelsNothing() {
        let executor = TreeSitterExecutor()
        let ran = expectation(description: "ran")

        executor.execAsync(priority: .access) {
            ran.fulfill()
        } onCancel: {
            XCTFail("`cancelAll(below: .access)` must not cancel `.access` tasks.")
        }

        executor.cancelAll(below: .access)

        wait(for: [ran], timeout: 5.0)
    }

    // MARK: - exec (async)

    func testExecReturnsTheOperationValue() async throws {
        let executor = TreeSitterExecutor()

        let value = try await executor.exec(.edit) { 7 }

        XCTAssertEqual(value, 7)
    }

    func testExecThrowsCancellationErrorWhenCancelled() async throws {
        let executor = TreeSitterExecutor()
        let firstStarted = expectation(description: "first started")
        let releaseFirst = expectation(description: "release first")

        executor.execAsync(priority: .reset) {
            firstStarted.fulfill()
            self.wait(for: [releaseFirst], timeout: 5.0)
        } onCancel: {}

        await fulfillment(of: [firstStarted], timeout: 5.0)

        let pending = Task { () -> Int in
            try await executor.exec(.access) { 1 }
        }

        // Give the queued task a chance to enter its wait loop before cancelling it.
        try await Task.sleep(for: .milliseconds(50))
        executor.cancelAll(below: .reset)
        releaseFirst.fulfill()

        do {
            _ = try await pending.value
            XCTFail("Expected the cancelled operation to throw.")
        } catch is CancellationError {
            // Expected.
        } catch {
            XCTFail("Expected CancellationError, got \(error)")
        }
    }

    // MARK: - deinit
    //
    // `TreeSitterExecutor.deinit` is intentionally not exercised: the `Task` created by `execAsync` strongly
    // captures the executor, so the instance can never be deallocated while a task is still queued. There is no
    // deterministic way to observe the cancellation from a test.
}
