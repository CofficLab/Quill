#if canImport(XCTest)
import AppKit
import EditorSource
import Foundation
import XCTest
@testable import EditorService

/// 覆盖 EditorSessionStore 的会话/标签/导航历史联动，以及 EditorNavigationHistory 的剩余分支。
@MainActor
final class EditorSessionStoreCoverageTests: XCTestCase {

    private func url(_ name: String) -> URL {
        URL(fileURLWithPath: "/tmp/SessionStoreCoverage/\(name).swift")
    }

    // MARK: - openOrActivate / openSessionWithoutActivating

    func testOpenOrActivateWithNilURLClearsActiveSession() {
        let store = EditorSessionStore()

        let opened = store.openOrActivate(fileURL: url("A"))
        XCTAssertNotNil(opened)
        XCTAssertNotNil(store.activeSessionID)

        XCTAssertNil(store.openOrActivate(fileURL: nil))
        XCTAssertNil(store.activeSessionID)
        // 会话本身仍然保留
        XCTAssertEqual(store.sessions.count, 1)
    }

    func testOpenOrActivateReusesExistingSessionForSameFile() {
        let store = EditorSessionStore()
        let first = store.openOrActivate(fileURL: url("A"))
        let second = store.openOrActivate(fileURL: url("A"))

        XCTAssertEqual(first?.id, second?.id)
        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.tabs.count, 1)
    }

    func testOpenSessionWithoutActivatingDoesNotChangeActiveSession() {
        let store = EditorSessionStore()
        let active = store.openOrActivate(fileURL: url("A"))
        let background = store.openSessionWithoutActivating(fileURL: url("B"))

        XCTAssertEqual(store.activeSessionID, active?.id)
        XCTAssertEqual(store.sessions.count, 2)
        XCTAssertEqual(store.tabs.count, 2)

        // 已存在的文件直接复用，不新增
        let again = store.openSessionWithoutActivating(fileURL: url("B"))
        XCTAssertEqual(again.id, background.id)
        XCTAssertEqual(store.sessions.count, 2)
    }

    // MARK: - syncActiveSession

    func testSyncActiveSessionIgnoresSnapshotWithoutFileURL() {
        let store = EditorSessionStore()
        let session = store.openOrActivate(fileURL: url("A"))
        let snapshot = EditorSession(fileURL: nil, isDirty: true)

        store.syncActiveSession(from: snapshot)

        XCTAssertEqual(store.activeSessionID, session?.id)
        XCTAssertFalse(store.activeSession?.isDirty ?? true)
    }

    func testSyncActiveSessionIgnoresSnapshotForDifferentFile() {
        let store = EditorSessionStore()
        let active = store.openOrActivate(fileURL: url("A"))
        let snapshot = EditorSession(fileURL: url("B"), isDirty: true)

        store.syncActiveSession(from: snapshot)

        XCTAssertEqual(store.activeSessionID, active?.id)
        XCTAssertEqual(store.sessions.count, 1)
    }

    func testSyncActiveSessionAppliesSnapshotForActiveFile() {
        let store = EditorSessionStore()
        let session = store.openOrActivate(fileURL: url("A"))
        let snapshot = EditorSession(
            fileURL: url("A"),
            isDirty: true,
            findReplaceState: EditorFindReplaceState(findText: "synced"),
            scrollState: EditorScrollState(viewportOrigin: CGPoint(x: 4, y: 5))
        )

        store.syncActiveSession(from: snapshot)

        XCTAssertEqual(store.activeSessionID, session?.id)
        XCTAssertTrue(store.activeSession?.isDirty ?? false)
        XCTAssertEqual(store.activeSession?.findReplaceState.findText, "synced")
        XCTAssertEqual(store.tabs.first?.isDirty, true)
        XCTAssertEqual(store.tabs.first?.title, "A.swift")
    }

    func testSyncActiveSessionCreatesSessionWhenNoneActive() {
        let store = EditorSessionStore()
        let snapshot = EditorSession(fileURL: url("A"), isDirty: true)

        store.syncActiveSession(from: snapshot)

        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.tabs.count, 1)
        XCTAssertTrue(store.activeSession?.isDirty ?? false)
        XCTAssertFalse(store.canNavigateBack)
        XCTAssertFalse(store.canNavigateForward)
    }

    // MARK: - activate / session lookup

    func testActivateAndSessionLookup() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))
        let b = store.openOrActivate(fileURL: url("B"))

        XCTAssertEqual(store.activeSessionID, b?.id)

        let activated = store.activate(sessionID: a!.id)
        XCTAssertEqual(activated?.id, a?.id)
        XCTAssertEqual(store.activeSessionID, a?.id)

        XCTAssertNil(store.activate(sessionID: UUID()))
        XCTAssertNil(store.session(for: UUID()))
        XCTAssertEqual(store.session(for: a!.id)?.id, a?.id)
    }

    func testRecentActivationRankReflectsHistoryOrder() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))
        let b = store.openOrActivate(fileURL: url("B"))
        let c = store.openOrActivate(fileURL: url("C"))

        // 历史顺序 A → B → C，最近激活的 rank 为 0
        XCTAssertEqual(store.recentActivationRank(for: c!.id), 0)
        XCTAssertEqual(store.recentActivationRank(for: b!.id), 1)
        XCTAssertEqual(store.recentActivationRank(for: a!.id), 2)
        XCTAssertNil(store.recentActivationRank(for: UUID()))
    }

    // MARK: - pinned / reorder

    func testTogglePinnedMovesTabToFront() {
        let store = EditorSessionStore()
        _ = store.openOrActivate(fileURL: url("A"))
        _ = store.openOrActivate(fileURL: url("B"))
        let b = store.sessions[1]

        store.togglePinned(sessionID: b.id)

        XCTAssertEqual(store.tabs.map(\.sessionID), [b.id, store.sessions[1].id])
        XCTAssertTrue(store.tabs.first?.isPinned ?? false)
        // sessions 顺序同步到 tab 顺序
        XCTAssertEqual(store.sessions.first?.id, b.id)

        // 未知 sessionID 是空操作
        store.togglePinned(sessionID: UUID())
        XCTAssertEqual(store.tabs.count, 2)
    }

    func testReorderSessionBeforeTargetAndToEnd() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!
        let c = store.openOrActivate(fileURL: url("C"))!

        XCTAssertTrue(store.reorderSession(sessionID: c.id, before: a.id))
        XCTAssertEqual(store.tabs.map(\.sessionID), [c.id, a.id, b.id])

        XCTAssertTrue(store.reorderSession(sessionID: c.id, before: nil))
        XCTAssertEqual(store.tabs.map(\.sessionID), [a.id, b.id, c.id])

        XCTAssertFalse(store.reorderSession(sessionID: UUID(), before: a.id))
    }

    // MARK: - close

    func testCloseUnknownSessionReturnsActiveSession() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))

        let result = store.close(sessionID: UUID())
        XCTAssertEqual(result?.id, a?.id)
        XCTAssertEqual(store.sessions.count, 1)
    }

    func testCloseInactiveSessionKeepsActiveSession() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!

        let result = store.close(sessionID: a.id)
        XCTAssertEqual(result?.id, b.id)
        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.tabs.count, 1)
    }

    func testCloseActiveSessionFallsBackToHistory() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!

        let result = store.close(sessionID: b.id)
        XCTAssertEqual(result?.id, a.id)
        XCTAssertEqual(store.activeSessionID, a.id)
    }

    func testCloseLastSessionClearsActiveSession() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!

        XCTAssertNil(store.close(sessionID: a.id))
        XCTAssertNil(store.activeSessionID)
        XCTAssertTrue(store.sessions.isEmpty)
        XCTAssertTrue(store.tabs.isEmpty)
    }

    func testCloseActiveSessionWithoutHistoryUsesNeighbourIndex() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!
        let c = store.openOrActivate(fileURL: url("C"))!

        // 关闭中间的活跃 session；历史里没有它以外的可用项时按索引回退
        store.close(sessionID: b.id)
        XCTAssertNotNil(store.activeSessionID)
        XCTAssertNotEqual(store.activeSessionID, b.id)
        XCTAssertEqual(store.sessions.count, 2)
        XCTAssertTrue(store.sessions.contains(where: { $0.id == a.id }))
        XCTAssertTrue(store.sessions.contains(where: { $0.id == c.id }))
    }

    func testCloseOthersKeepsOnlyRequestedSession() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        _ = store.openOrActivate(fileURL: url("B"))
        _ = store.openOrActivate(fileURL: url("C"))

        let kept = store.closeOthers(keeping: a.id)
        XCTAssertEqual(kept?.id, a.id)
        XCTAssertEqual(store.sessions.map(\.id), [a.id])
        XCTAssertEqual(store.tabs.map(\.sessionID), [a.id])
        XCTAssertEqual(store.activeSessionID, a.id)
        XCTAssertFalse(store.canNavigateBack)

        // 未知 sessionID 返回当前活跃会话且不做改动
        XCTAssertEqual(store.closeOthers(keeping: UUID())?.id, a.id)
    }

    // MARK: - closeTabsToLeft / closeTabsToRight

    func testCloseTabsToLeft() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!
        let c = store.openOrActivate(fileURL: url("C"))!

        let result = store.closeTabsToLeft(of: b.id)
        XCTAssertEqual(result?.id, c.id)
        XCTAssertEqual(store.tabs.map(\.sessionID), [b.id, c.id])
        XCTAssertFalse(store.sessions.contains(where: { $0.id == a.id }))
    }

    func testCloseTabsToRightClosesActiveTab() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!
        let c = store.openOrActivate(fileURL: url("C"))!

        let result = store.closeTabsToRight(of: a.id)
        XCTAssertEqual(result?.id, a.id)
        XCTAssertEqual(store.tabs.map(\.sessionID), [a.id])
        XCTAssertFalse(store.sessions.contains(where: { $0.id == b.id }))
        XCTAssertFalse(store.sessions.contains(where: { $0.id == c.id }))
    }

    func testCloseTabsForUnknownSessionIsNoOp() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!

        XCTAssertEqual(store.closeTabsToLeft(of: UUID())?.id, a.id)
        XCTAssertEqual(store.closeTabsToRight(of: UUID())?.id, a.id)
        XCTAssertEqual(store.sessions.count, 1)
    }

    func testCloseTabsWithNothingToCloseKeepsActiveSession() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!

        // 左侧没有可关闭的标签
        XCTAssertEqual(store.closeTabsToLeft(of: a.id)?.id, a.id)
        XCTAssertEqual(store.sessions.count, 1)
    }

    func testCloseTabsToLeftClosesEverything() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        _ = store.openOrActivate(fileURL: url("B"))
        let c = store.openOrActivate(fileURL: url("C"))!

        let result = store.closeTabsToLeft(of: c.id)
        XCTAssertEqual(result?.id, c.id)
        XCTAssertEqual(store.sessions.map(\.id), [c.id])
        XCTAssertFalse(store.sessions.contains(where: { $0.id == a.id }))
    }

    // MARK: - goBack / goForward / closeAll

    func testGoBackAndForwardWithoutHistoryReturnNil() {
        let store = EditorSessionStore()
        XCTAssertNil(store.goBack())
        XCTAssertNil(store.goForward())

        _ = store.openOrActivate(fileURL: url("A"))
        XCTAssertNil(store.goBack())
        XCTAssertNil(store.goForward())
    }

    func testGoBackAndForwardMoveThroughHistory() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        let b = store.openOrActivate(fileURL: url("B"))!

        XCTAssertTrue(store.canNavigateBack)
        XCTAssertFalse(store.canNavigateForward)

        let back = store.goBack()
        XCTAssertEqual(back?.id, a.id)
        XCTAssertEqual(store.activeSessionID, a.id)
        XCTAssertTrue(store.canNavigateForward)

        let forward = store.goForward()
        XCTAssertEqual(forward?.id, b.id)
        XCTAssertEqual(store.activeSessionID, b.id)
    }

    func testGoBackDoesNotRecordNewHistoryEntry() {
        let store = EditorSessionStore()
        let a = store.openOrActivate(fileURL: url("A"))!
        _ = store.openOrActivate(fileURL: url("B"))

        _ = store.goBack()
        // bypass 生效：再次激活同一 session 不会追加历史
        let reactivated = store.activate(sessionID: a.id)
        XCTAssertEqual(reactivated?.id, a.id)
        XCTAssertFalse(store.canNavigateBack)
    }

    func testCloseAllClearsEverything() {
        let store = EditorSessionStore()
        _ = store.openOrActivate(fileURL: url("A"))
        _ = store.openOrActivate(fileURL: url("B"))

        store.closeAll()

        XCTAssertTrue(store.sessions.isEmpty)
        XCTAssertTrue(store.tabs.isEmpty)
        XCTAssertNil(store.activeSessionID)
        XCTAssertFalse(store.canNavigateBack)
        XCTAssertFalse(store.canNavigateForward)
    }

    // MARK: - sessionsByIDPreservingFirst

    func testSessionsByIDPreservingFirstKeepsFirstDuplicate() {
        let id = UUID()
        let first = EditorSession(id: id, fileURL: url("First"))
        let duplicate = EditorSession(id: id, fileURL: url("Duplicate"))
        let other = EditorSession(fileURL: url("Other"))

        let map = EditorSessionStore.sessionsByIDPreservingFirst([first, duplicate, other])

        XCTAssertEqual(map.count, 2)
        XCTAssertEqual(map[id]?.fileURL, url("First"))
        XCTAssertEqual(map[other.id]?.fileURL, url("Other"))
    }

    // MARK: - EditorNavigationHistory 剩余分支

    func testHistoryReplacesCurrentForRepeatedVisit() {
        var history = EditorNavigationHistory()
        let a = EditorSession(fileURL: url("A"), isDirty: false)
        history.recordVisit(a)

        let updated = EditorSession(id: a.id, fileURL: url("A"), isDirty: true)
        history.recordVisit(updated)

        XCTAssertEqual(history.entries.count, 1)
        XCTAssertTrue(history.currentEntry?.snapshot.isDirty ?? false)
    }

    func testHistoryTruncatesForwardEntriesOnNewVisit() {
        var history = EditorNavigationHistory()
        let a = EditorSession(fileURL: url("A"))
        let b = EditorSession(fileURL: url("B"))
        let c = EditorSession(fileURL: url("C"))

        history.recordVisit(a)
        history.recordVisit(b)
        history.recordVisit(c)
        _ = history.goBack()
        XCTAssertTrue(history.canGoForward)

        history.recordVisit(EditorSession(fileURL: url("D")))
        XCTAssertFalse(history.canGoForward)
        XCTAssertEqual(history.entries.count, 3)
    }

    func testHistoryReplaceCurrentIsNoOpWithoutEntries() {
        var history = EditorNavigationHistory()
        history.replaceCurrent(with: EditorSession(fileURL: url("A")))
        XCTAssertTrue(history.entries.isEmpty)
        XCTAssertNil(history.currentSessionID)
    }

    func testHistoryGoBackAndForwardReturnNilAtBounds() {
        var history = EditorNavigationHistory()
        XCTAssertNil(history.goBack())
        XCTAssertNil(history.goForward())

        history.recordVisit(EditorSession(fileURL: url("A")))
        XCTAssertNil(history.goBack())
        XCTAssertNil(history.goForward())
    }

    func testHistoryRemoveUnknownSessionIsNoOp() {
        var history = EditorNavigationHistory()
        history.recordVisit(EditorSession(fileURL: url("A")))

        history.remove(UUID())
        XCTAssertEqual(history.entries.count, 1)
    }

    func testHistoryRemoveLastEntryClearsCurrentIndex() {
        var history = EditorNavigationHistory()
        let a = EditorSession(fileURL: url("A"))
        history.recordVisit(a)

        history.remove(a.id)
        XCTAssertTrue(history.entries.isEmpty)
        XCTAssertNil(history.currentSessionID)
        XCTAssertFalse(history.canGoBack)
    }

    func testHistoryTrimsToMaximumDepth() {
        var history = EditorNavigationHistory(maximumDepth: 2)
        let a = EditorSession(fileURL: url("A"))
        let b = EditorSession(fileURL: url("B"))
        let c = EditorSession(fileURL: url("C"))

        history.recordVisit(a)
        history.recordVisit(b)
        history.recordVisit(c)

        XCTAssertEqual(history.entries.count, 2)
        XCTAssertEqual(history.sessionIDs, [b.id, c.id])
        XCTAssertEqual(history.currentSessionID, c.id)
    }

    func testHistoryClearResetsEverything() {
        var history = EditorNavigationHistory()
        history.recordVisit(EditorSession(fileURL: url("A")))
        history.recordVisit(EditorSession(fileURL: url("B")))

        history.clear()
        XCTAssertTrue(history.entries.isEmpty)
        XCTAssertNil(history.currentSessionID)
        XCTAssertFalse(history.canGoBack)
        XCTAssertFalse(history.canGoForward)
    }
}
#endif
