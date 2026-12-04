import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖 `EditorMultiCursorWorkflowController` 及其依赖的 matcher / search / state 控制器。
@Suite("Multi cursor workflow coverage")
struct MultiCursorWorkflowCoverageTests {

    private func ns(_ text: String) -> NSString { text as NSString }

    // MARK: - cleared / primary

    @MainActor
    @Test("clearedState drops secondary selections")
    func clearedState() {
        let controller = EditorMultiCursorWorkflowController()
        let current = MultiCursorState(
            primary: MultiCursorSelection(location: 1, length: 2),
            secondary: [MultiCursorSelection(location: 5, length: 1)]
        )
        let result = controller.clearedState(currentState: current)
        #expect(result.state.secondary.isEmpty)
        #expect(result.state.primary == MultiCursorSelection(location: 1, length: 2))
        #expect(result.session == nil)
        #expect(result.warningMessage == nil)
        #expect(result.logAction == "clearMultiCursors")
    }

    @MainActor
    @Test("primarySelectionState replaces the primary cursor")
    func primarySelectionState() {
        let controller = EditorMultiCursorWorkflowController()
        let current = MultiCursorState(
            primary: MultiCursorSelection(location: 0, length: 0),
            secondary: [MultiCursorSelection(location: 5, length: 1)]
        )
        let result = controller.primarySelectionState(
            MultiCursorSelection(location: 3, length: 1),
            currentState: current
        )
        #expect(result.state.primary == MultiCursorSelection(location: 3, length: 1))
        #expect(result.state.secondary == [MultiCursorSelection(location: 5, length: 1)])
        #expect(result.logAction == "setPrimarySelection")
    }

    // MARK: - setSelectionsResult

    @MainActor
    @Test("setSelectionsResult returns nil for empty selections")
    func setSelectionsEmpty() {
        let controller = EditorMultiCursorWorkflowController()
        #expect(controller.setSelectionsResult([], existingSession: nil, text: ns("abc")) == nil)
    }

    @MainActor
    @Test("setSelectionsResult collapses an existing session for a single selection")
    func setSelectionsCollapsesSession() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("foo bar foo")
        let base = MultiCursorSelection(location: 0, length: 3)
        let session = EditorMultiCursorSearchSession(
            query: "foo",
            baseSelection: base,
            history: [base, MultiCursorSelection(location: 8, length: 3)]
        )

        let result = controller.setSelectionsResult(
            [base],
            existingSession: session,
            text: text
        )
        #expect(result?.session?.history == [base])
        #expect(result?.logAction == "setSelections")
        #expect(result?.logNote == "incomingCount=1")
    }

    @MainActor
    @Test("setSelectionsResult keeps session nil when it cannot collapse")
    func setSelectionsWithoutCollapse() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("foo bar foo")
        let base = MultiCursorSelection(location: 0, length: 3)
        let session = EditorMultiCursorSearchSession(
            query: "baz",
            baseSelection: base,
            history: [base]
        )

        // query 不匹配 -> collapsedSession 返回 nil
        let mismatch = controller.setSelectionsResult([base], existingSession: session, text: text)
        #expect(mismatch?.session == nil)

        // 多光标 -> 直接跳过折叠逻辑
        let multi = controller.setSelectionsResult(
            [base, MultiCursorSelection(location: 8, length: 3)],
            existingSession: nil,
            text: text
        )
        #expect(multi?.session == nil)
        #expect(multi?.state.secondary.count == 1)
        #expect(multi?.logNote == "incomingCount=2")
    }

    // MARK: - addNextOccurrenceResult

    @MainActor
    @Test("addNextOccurrence warns when nothing can be resolved")
    func addNextOccurrenceUnresolved() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("   ")
        let result = controller.addNextOccurrenceResult(
            from: NSRange(location: 1, length: 0),
            currentState: MultiCursorState(),
            existingSession: nil,
            text: text
        )
        #expect(result?.warningMessage?.isEmpty == false)
        #expect(result?.session == nil)
        #expect(result?.logAction == nil)
    }

    @MainActor
    @Test("addNextOccurrence starts a session and appends the next match")
    func addNextOccurrenceAddsMatch() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("a a a")
        let result = controller.addNextOccurrenceResult(
            from: NSRange(location: 0, length: 1),
            currentState: MultiCursorState(),
            existingSession: nil,
            text: text
        )
        #expect(result?.logAction == "addNextOccurrence.added")
        #expect(result?.session?.query == "a")
        #expect(result?.session?.history.count == 2)
        #expect(result?.state.all.count == 2)
        #expect(result?.logNote == "query=a")
        #expect(result?.warningMessage == nil)
    }

    @MainActor
    @Test("addNextOccurrence reuses an existing session")
    func addNextOccurrenceReusesSession() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("a a a")
        let base = MultiCursorSelection(location: 0, length: 1)
        let session = EditorMultiCursorSearchSession(query: "a", baseSelection: base, history: [base])
        let current = MultiCursorState(primary: base, secondary: [])

        let result = controller.addNextOccurrenceResult(
            from: NSRange(location: 0, length: 1),
            currentState: current,
            existingSession: session,
            text: text
        )
        #expect(result?.logAction == "addNextOccurrence.added")
        #expect(result?.session?.history.count == 2)
    }

    @MainActor
    @Test("addNextOccurrence reports when every occurrence is selected")
    func addNextOccurrenceNoMoreMatches() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("a a a")
        let base = MultiCursorSelection(location: 0, length: 1)
        let all = [
            base,
            MultiCursorSelection(location: 2, length: 1),
            MultiCursorSelection(location: 4, length: 1)
        ]
        let session = EditorMultiCursorSearchSession(query: "a", baseSelection: base, history: all)
        let current = MultiCursorState(primary: base, secondary: Array(all.dropFirst()))

        let result = controller.addNextOccurrenceResult(
            from: NSRange(location: 0, length: 1),
            currentState: current,
            existingSession: session,
            text: text
        )
        #expect(result?.warningMessage?.isEmpty == false)
        #expect(result?.logAction == nil)
        #expect(result?.state.all.count == 3)
    }

    @MainActor
    @Test("addNextOccurrence returns early when whole-word filtering removes every match")
    func addNextOccurrenceNoWholeWordMatches() {
        let controller = EditorMultiCursorWorkflowController()
        let text = ns("xaby")
        let result = controller.addNextOccurrenceResult(
            from: NSRange(location: 1, length: 2),
            currentState: MultiCursorState(),
            existingSession: nil,
            text: text
        )
        #expect(result?.warningMessage == nil)
        #expect(result?.state.all.count == 1)
        #expect(result?.session?.query == "ab")
    }

    // MARK: - addAllOccurrencesResult

    @MainActor
    @Test("addAllOccurrences warns without a resolvable context")
    func addAllOccurrencesUnresolved() {
        let controller = EditorMultiCursorWorkflowController()
        let result = controller.addAllOccurrencesResult(
            from: NSRange(location: 1, length: 0),
            currentState: MultiCursorState(),
            text: ns("   ")
        )
        #expect(result?.warningMessage?.isEmpty == false)
        #expect(result?.session == nil)
    }

    @MainActor
    @Test("addAllOccurrences returns nil when whole-word filtering yields nothing")
    func addAllOccurrencesNoMatches() {
        let controller = EditorMultiCursorWorkflowController()
        let result = controller.addAllOccurrencesResult(
            from: NSRange(location: 1, length: 2),
            currentState: MultiCursorState(),
            text: ns("xaby")
        )
        #expect(result == nil)
    }

    @MainActor
    @Test("addAllOccurrences selects every match")
    func addAllOccurrencesSuccess() {
        let controller = EditorMultiCursorWorkflowController()
        let result = controller.addAllOccurrencesResult(
            from: NSRange(location: 0, length: 1),
            currentState: MultiCursorState(),
            text: ns("a a a")
        )
        #expect(result?.state.all.count == 3)
        #expect(result?.session?.history.count == 3)
        #expect(result?.logAction == "addAllOccurrences")
        #expect(result?.logNote == "query=a")
    }

    // MARK: - removeLastOccurrenceResult

    @MainActor
    @Test("removeLastOccurrence requires an enabled state")
    func removeLastOccurrenceDisabled() {
        let controller = EditorMultiCursorWorkflowController()
        #expect(controller.removeLastOccurrenceResult(
            currentState: MultiCursorState(),
            existingSession: nil
        ) == nil)
    }

    @MainActor
    @Test("removeLastOccurrence clears state without a session")
    func removeLastOccurrenceWithoutSession() {
        let controller = EditorMultiCursorWorkflowController()
        let current = MultiCursorState(
            primary: MultiCursorSelection(location: 0, length: 1),
            secondary: [MultiCursorSelection(location: 4, length: 1)]
        )
        let result = controller.removeLastOccurrenceResult(currentState: current, existingSession: nil)
        #expect(result?.state.secondary.isEmpty == true)
        #expect(result?.logAction == "clearMultiCursors")
    }

    @MainActor
    @Test("removeLastOccurrence clears state when history has a single entry")
    func removeLastOccurrenceSingleHistory() {
        let controller = EditorMultiCursorWorkflowController()
        let base = MultiCursorSelection(location: 0, length: 1)
        let current = MultiCursorState(primary: base, secondary: [MultiCursorSelection(location: 4, length: 1)])
        let session = EditorMultiCursorSearchSession(query: "a", baseSelection: base, history: [base])
        let result = controller.removeLastOccurrenceResult(currentState: current, existingSession: session)
        #expect(result?.logAction == "clearMultiCursors")
    }

    @MainActor
    @Test("removeLastOccurrence drops the most recent selection")
    func removeLastOccurrenceDropsLast() {
        let controller = EditorMultiCursorWorkflowController()
        let base = MultiCursorSelection(location: 0, length: 1)
        let second = MultiCursorSelection(location: 2, length: 1)
        let current = MultiCursorState(primary: base, secondary: [second])
        let session = EditorMultiCursorSearchSession(
            query: "a",
            baseSelection: base,
            history: [base, second]
        )
        let result = controller.removeLastOccurrenceResult(currentState: current, existingSession: session)
        #expect(result?.session?.history == [base])
        #expect(result?.state.all == [base])
        #expect(result?.logAction == "removeLastOccurrenceSelection")
    }

    // MARK: - Supporting controllers

    @Test("multi cursor matcher resolves words and rejects out-of-bounds ranges")
    func matcherEdgeCases() {
        let text = ns("ab cd")
        // 光标位于词尾：pivot 回退一个字符
        #expect(EditorMultiCursorMatcher.resolvedBaseSelection(
            from: NSRange(location: 2, length: 0), in: text
        ) == MultiCursorSelection(location: 0, length: 2))
        // 光标位于空白且前一个字符是词字符
        #expect(EditorMultiCursorMatcher.resolvedBaseSelection(
            from: NSRange(location: 3, length: 0), in: text
        ) == MultiCursorSelection(location: 3, length: 2))
        // 越界范围 -> searchContext 返回 nil
        #expect(EditorMultiCursorMatcher.searchContext(
            from: NSRange(location: 0, length: 100), in: text
        ) == nil)
        // 空白位置无法解析
        #expect(EditorMultiCursorMatcher.resolvedBaseSelection(
            from: NSRange(location: 2, length: 0), in: ns("  ")
        ) == nil)
        #expect(EditorMultiCursorMatcher.selectionText(
            for: NSRange(location: NSNotFound, length: 0), in: text
        ) == nil)
        #expect(EditorMultiCursorMatcher.normalizedRange(
            NSRange(location: NSNotFound, length: 3), in: text
        ).location == NSNotFound)
        #expect(EditorMultiCursorMatcher.ranges(of: "", in: text).isEmpty)
    }

    @Test("search controller falls back to the first match as anchor")
    func searchControllerAnchorFallback() {
        let matches = [
            MultiCursorSelection(location: 0, length: 1),
            MultiCursorSelection(location: 2, length: 1)
        ]
        let session = EditorMultiCursorSearchSession(
            query: "a",
            baseSelection: MultiCursorSelection(location: 5, length: 1),
            history: []
        )
        let state = MultiCursorState(primary: MultiCursorSelection(location: 9, length: 1))
        #expect(EditorMultiCursorSearchController.nextSelection(
            in: matches, currentState: state, session: session
        ) == MultiCursorSelection(location: 2, length: 1))

        // 所有候选都已被选中
        let full = MultiCursorState(primary: matches[0], secondary: [matches[1]])
        #expect(EditorMultiCursorSearchController.nextSelection(
            in: matches, currentState: full, session: session
        ) == nil)
        #expect(EditorMultiCursorSearchController.nextSelection(
            in: [], currentState: full, session: session
        ) == nil)
    }

    @Test("search controller helpers")
    func searchControllerHelpers() {
        let base = MultiCursorSelection(location: 0, length: 1)
        #expect(EditorMultiCursorSearchController.shouldReuse(
            session: EditorMultiCursorSearchSession(query: "a", baseSelection: base, history: []),
            baseSelectionText: "a",
            currentSelectionText: "a"
        ))
        #expect(!EditorMultiCursorSearchController.shouldReuse(
            session: EditorMultiCursorSearchSession(query: "a", baseSelection: base, history: []),
            baseSelectionText: "b",
            currentSelectionText: "a"
        ))
        #expect(EditorMultiCursorSearchController.removingLast(
            from: EditorMultiCursorSearchSession(query: "a", baseSelection: base, history: [base])
        ) == nil)
        #expect(EditorMultiCursorSearchController.collapsedSession(
            from: nil, singleSelection: base, in: "abc" as NSString
        ) == nil)
        #expect(EditorMultiCursorSearchController.startedSession(
            query: "a", baseSelection: base
        ).history == [base])
        #expect(EditorMultiCursorSearchController.allOccurrencesSession(
            query: "a", baseSelection: base, matches: [base]
        ).history == [base])
    }

    @Test("state controller and MultiCursorState mutators")
    func stateControllerAndMutators() {
        #expect(EditorMultiCursorStateController.state(from: []) == MultiCursorState())

        var state = MultiCursorState()
        state.clearSecondary()
        state.setPrimary(MultiCursorSelection(location: 2, length: 1))
        #expect(state.primary == MultiCursorSelection(location: 2, length: 1))

        // 非法选择被忽略
        state.addSecondary(MultiCursorSelection(location: -1, length: 0))
        #expect(state.secondary.isEmpty)
        // 与主光标相同被忽略
        state.addSecondary(MultiCursorSelection(location: 2, length: 1))
        #expect(state.secondary.isEmpty)
        // 正常追加
        state.addSecondary(MultiCursorSelection(location: 6, length: 1))
        #expect(state.secondary == [MultiCursorSelection(location: 6, length: 1)])
        // 重复追加被忽略
        state.addSecondary(MultiCursorSelection(location: 6, length: 1))
        #expect(state.secondary.count == 1)

        // replaceAll 忽略空数组
        state.replaceAll([])
        #expect(state.secondary.count == 1)
        state.replaceAll([
            MultiCursorSelection(location: 0, length: 0),
            MultiCursorSelection(location: 4, length: 0)
        ])
        #expect(state.primary == MultiCursorSelection(location: 0, length: 0))
        #expect(state.secondary.count == 1)
    }
}
