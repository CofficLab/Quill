import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖事务控制器、代码片段解析、性能统计、文本输入计划。
@Suite("Transaction, snippet, performance and text input coverage")
@MainActor
struct TransactionSnippetInputCoverageTests {

    private let controller = EditorTransactionController()

    private func makeTextEdit(line: Int, character: Int, length: Int, newText: String) -> TextEdit {
        TextEdit(
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: line, character: character + length)
            ),
            newText: newText
        )
    }

    private func busyWait(milliseconds: Double) {
        let deadline = CFAbsoluteTimeGetCurrent() + milliseconds / 1000.0
        while CFAbsoluteTimeGetCurrent() < deadline {
            _ = UUID().uuidString
        }
    }

    // MARK: - EditorSnippetParser

    @Test("snippet parser handles escapes, trailing markers and malformed braces")
    func snippetParserEdgeCases() {
        #expect(EditorSnippetParser.parse("a\\$b").text == "a$b")
        #expect(EditorSnippetParser.parse("ab\\").text == "ab")
        #expect(EditorSnippetParser.parse("a$").text == "a$")
        #expect(EditorSnippetParser.parse("$99999999999999999999").text == "$99999999999999999999")
        #expect(EditorSnippetParser.parse("${}").text == "${}")
        #expect(EditorSnippetParser.parse("${1").text == "${1")
        #expect(EditorSnippetParser.parse("${1:abc").text == "${1:abc")
    }

    @Test("snippet parser seeds repeated placeholders and escaped bodies")
    func snippetParserPlaceholders() {
        let seeded = EditorSnippetParser.parse("${1:name} $1")
        #expect(seeded.text == "name name")
        #expect(seeded.groups.map(\.index) == [1])
        #expect(seeded.groups[0].ranges == [
            NSRange(location: 0, length: 4),
            NSRange(location: 5, length: 4)
        ])

        let escaped = EditorSnippetParser.parse("${1:a\\}b}")
        #expect(escaped.text == "a}b")
        #expect(escaped.groups[0].ranges == [NSRange(location: 0, length: 3)])

        let explicitExit = EditorSnippetParser.parse("a$0b")
        #expect(explicitExit.text == "ab")
        #expect(explicitExit.groups.isEmpty)
        #expect(explicitExit.exitSelection == NSRange(location: 1, length: 0))

        let multi = EditorSnippetParser.parse("func ${1:name}(${2}) {}")
        #expect(multi.text == "func name() {}")
        #expect(multi.groups.map(\.index) == [1, 2])

        let bare = EditorSnippetParser.parse("${1}")
        #expect(bare.text.isEmpty)
        #expect(bare.groups[0].ranges == [NSRange(location: 0, length: 0)])
    }

    // MARK: - EditorTransactionController

    @Test("text edit transaction returns nil for unusable LSP ranges")
    func textEditTransactionInvalidRange() {
        #expect(controller.transactionForTextEdits(
            [makeTextEdit(line: 9, character: 0, length: 0, newText: "x")],
            in: "world",
            currentSelections: []
        ) == nil)
    }

    @Test("text edit transaction falls back to raw transaction without usable selections")
    func textEditTransactionWithoutSelections() {
        let insert = [makeTextEdit(line: 0, character: 0, length: 0, newText: "hi ")]

        let withoutSelections = controller.transactionForTextEdits(
            insert,
            in: "world",
            currentSelections: []
        )
        #expect(withoutSelections?.updatedSelections == nil)
        #expect(withoutSelections?.replacements.count == 1)

        let invalidSelections = controller.transactionForTextEdits(
            insert,
            in: "world",
            currentSelections: [NSRange(location: -1, length: 0)]
        )
        #expect(invalidSelections?.updatedSelections == nil)
    }

    @Test("text edit transaction sorts replacements and clamps selections inside edits")
    func textEditTransactionSorting() {
        let edits = [
            makeTextEdit(line: 0, character: 0, length: 3, newText: "XY"),
            makeTextEdit(line: 0, character: 0, length: 0, newText: "Z")
        ]
        let transaction = controller.transactionForTextEdits(
            edits,
            in: "hello world",
            currentSelections: [NSRange(location: 1, length: 1)]
        )
        #expect(transaction?.replacements.count == 2)
        #expect(transaction?.updatedSelections?.first?.range == EditorRange(location: 2, length: 0))

        // 不同 location -> 走排序闭包第一个分支
        let spread = controller.transactionForTextEdits(
            [
                makeTextEdit(line: 0, character: 8, length: 0, newText: "!"),
                makeTextEdit(line: 0, character: 0, length: 0, newText: ">")
            ],
            in: "hello world",
            currentSelections: [NSRange(location: 0, length: 0)]
        )
        #expect(spread?.updatedSelections?.first?.range == EditorRange(location: 1, length: 0))
    }

    @Test("completion edit rejects unusable additional text edits")
    func completionEditRejectsAdditionalEdits() {
        #expect(controller.transactionForCompletionEdit(
            text: "abc",
            replacementRange: NSRange(location: 0, length: 0),
            replacementText: "x",
            additionalTextEdits: [makeTextEdit(line: 9, character: 0, length: 0, newText: "!")]
        ) == nil)
    }

    @Test("snippet edit combines additional text edits")
    func snippetEditWithAdditionalEdits() {
        let parsed = EditorSnippetParser.parse("${1:name}")

        let combined = controller.transactionForSnippetEdit(
            text: "hello world",
            replacementRange: NSRange(location: 0, length: 0),
            snippet: parsed,
            additionalTextEdits: [makeTextEdit(line: 0, character: 11, length: 0, newText: "!")]
        )
        #expect(combined?.transaction.replacements.count == 2)
        #expect(combined?.session?.groups.first?.ranges.first == NSRange(location: 0, length: 4))
        #expect(combined?.transaction.updatedSelections?.first?.range == EditorRange(location: 0, length: 4))

        #expect(controller.transactionForSnippetEdit(
            text: "abc",
            replacementRange: NSRange(location: 0, length: 0),
            snippet: parsed,
            additionalTextEdits: [makeTextEdit(line: 9, character: 0, length: 0, newText: "!")]
        ) == nil)
    }

    @Test("snippet edit falls back to exit selection without placeholder ranges")
    func snippetEditWithoutGroups() {
        let noGroups = EditorSnippetParseResult(
            text: "abc",
            groups: [],
            exitSelection: NSRange(location: 1, length: 2)
        )
        let payload = controller.transactionForSnippetEdit(
            text: "",
            replacementRange: NSRange(location: 0, length: 0),
            snippet: noGroups,
            additionalTextEdits: nil
        )
        #expect(payload?.session == nil)
        #expect(payload?.transaction.updatedSelections?.count == 1)
        #expect(payload?.transaction.updatedSelections?.first?.range == EditorRange(location: 1, length: 2))

        let emptyFirstGroup = EditorSnippetParseResult(
            text: "abc",
            groups: [EditorSnippetSession.PlaceholderGroup(index: 1, ranges: [])],
            exitSelection: NSRange(location: 0, length: 0)
        )
        let emptyPayload = controller.transactionForSnippetEdit(
            text: "",
            replacementRange: NSRange(location: 0, length: 0),
            snippet: emptyFirstGroup,
            additionalTextEdits: nil
        )
        #expect(emptyPayload?.session != nil)
        #expect(emptyPayload?.transaction.updatedSelections?.count == 1)
    }

    @Test("snippet edit guards invalid and overflowing placeholder ranges")
    func snippetEditRangeGuards() {
        let invalid = EditorSnippetParseResult(
            text: "x",
            groups: [EditorSnippetSession.PlaceholderGroup(index: 1, ranges: [NSRange(location: -1, length: 0)])],
            exitSelection: NSRange(location: 0, length: 0)
        )
        let invalidPayload = controller.transactionForSnippetEdit(
            text: "",
            replacementRange: NSRange(location: 0, length: 0),
            snippet: invalid,
            additionalTextEdits: nil
        )
        #expect(invalidPayload?.transaction.updatedSelections?.first?.range == EditorRange(location: 0, length: 0))

        let overflow = EditorSnippetParseResult(
            text: "x",
            groups: [
                EditorSnippetSession.PlaceholderGroup(
                    index: 1,
                    ranges: [NSRange(location: Int.max - 5, length: 5)]
                )
            ],
            exitSelection: NSRange(location: 0, length: 0)
        )
        let overflowPayload = controller.transactionForSnippetEdit(
            text: "abc",
            replacementRange: NSRange(location: 3, length: 0),
            snippet: overflow,
            additionalTextEdits: nil
        )
        #expect(overflowPayload?.transaction.updatedSelections?.first?.range.location == Int.max - 2)
    }

    // MARK: - EditorTextInputController

    @Test("newline / tab / backtab plans bail out without a single selection")
    func inputPlansRequireSingleSelection() {
        let input = EditorTextInputController()
        #expect(input.insertNewlinePlan(
            textViewSelections: [],
            multiCursorSelectionCount: 1,
            currentText: "abc",
            tabSize: 4,
            useSpaces: true
        ) == nil)
        #expect(input.insertBacktabPlan(
            textViewSelections: [],
            multiCursorSelectionCount: 1,
            currentText: "abc",
            tabSize: 4,
            useSpaces: true
        ) == nil)
        #expect(input.insertTabPlan(
            textViewSelections: [NSRange(location: 0, length: 0)],
            multiCursorSelectionCount: 2,
            currentText: "abc",
            tabSize: 4,
            useSpaces: true
        ) == nil)
    }

    @Test("tab and backtab plans indent selections and reject out-of-range ones")
    func tabAndBacktabPlans() {
        let input = EditorTextInputController()

        let tabPlan = input.insertTabPlan(
            textViewSelections: [NSRange(location: 0, length: 3)],
            multiCursorSelectionCount: 1,
            currentText: "abc",
            tabSize: 4,
            useSpaces: true
        )
        #expect(tabPlan?.reason == "smart_outdent")
        #expect(tabPlan?.replacementRange == NSRange(location: 0, length: 3))
        #expect(tabPlan?.replacementText == "    abc")

        let backtabPlan = input.insertBacktabPlan(
            textViewSelections: [NSRange(location: 0, length: 3)],
            multiCursorSelectionCount: 1,
            currentText: "    abc",
            tabSize: 4,
            useSpaces: true
        )
        #expect(backtabPlan?.reason == "smart_outdent")

        // 选区超出文本长度 -> SmartIndentHandler 返回 nil
        #expect(input.insertTabPlan(
            textViewSelections: [NSRange(location: 0, length: 10)],
            multiCursorSelectionCount: 1,
            currentText: "abc",
            tabSize: 4,
            useSpaces: true
        ) == nil)
        #expect(input.insertBacktabPlan(
            textViewSelections: [NSRange(location: 0, length: 10)],
            multiCursorSelectionCount: 1,
            currentText: "abc",
            tabSize: 4,
            useSpaces: true
        ) == nil)
    }

    @Test("multi cursor auto closing bails out on unusable edits")
    func multiCursorAutoClosingBailouts() {
        let input = EditorTextInputController()

        // 非括号字符 -> autoClosingEdit 返回 nil
        #expect(input.textInputPlan(
            text: "a",
            replacementRange: NSRange(location: NSNotFound, length: 0),
            textViewSelections: [NSRange(location: 0, length: 0), NSRange(location: 1, length: 0)],
            multiCursorSelectionCount: 2,
            currentText: "ab",
            languageId: "swift"
        ) == nil)

    }

    // MARK: - EditorPerformance

    @Test("performance reports empty state and cancelled spans")
    func performanceEmptyState() async {
        let perf = EditorPerformance()
        #expect(perf.summary(for: .fileOpen) == nil)
        #expect(perf.allSummaries().isEmpty)
        #expect(perf.recentSlowEvents(limit: 0).isEmpty)
        #expect(perf.report().contains("(no data)"))

        let token = perf.begin(.fileOpen)
        perf.cancel(token)
        perf.end(token)
        #expect(perf.summary(for: .fileOpen) == nil)

        await perf.measure(.fileSave) { await Task.yield() }
        #expect(perf.summary(for: .fileSave)?.count == 1)
        #expect(perf.report().contains("file.save"))
    }

    @Test("performance records slow events and renders the slow section")
    func performanceSlowEvents() {
        let perf = EditorPerformance()

        let slowDuration = perf.measure(.renderBracketMatch) { busyWait(milliseconds: 20) }
        #expect(slowDuration > 5)
        #expect(perf.recentSlowEvents().count == 1)

        // 超过 1ms 但未超阈值 -> debug 日志分支
        perf.measure(.lspDiagnostics) { busyWait(milliseconds: 3) }

        let report = perf.report()
        #expect(report.contains("--- Recent Slow Events ---"))
        #expect(report.contains("render.bracket"))
        #expect(perf.allSummaries().count == 2)

        perf.clear()
        #expect(perf.allSummaries().isEmpty)
    }

    @Test("performance trims the recent result buffer")
    func performanceTrimsBuffer() {
        let perf = EditorPerformance()
        for _ in 0..<1005 {
            perf.measure(.editTransaction) {}
        }
        #expect(perf.summary(for: .editTransaction)?.count == 1000)
    }

    @Test("slow thresholds exist for every perf event")
    func perfThresholds() {
        for event in EditorPerfEvent.allCases {
            #expect(EditorPerfResult.slowThreshold(for: event) > 0)
        }
        let slow = EditorPerfResult(
            event: .renderBracketMatch,
            duration: 10,
            timestamp: Date(timeIntervalSince1970: 0),
            metadata: ["k": "v"]
        )
        #expect(slow.isSlow)
        #expect(slow.metadata["k"] == "v")
        #expect(EditorPerfSummary(
            event: .renderBracketMatch,
            count: 0,
            averageMs: 0,
            minMs: 0,
            maxMs: 0,
            p50Ms: 0,
            p95Ms: 0,
            slowCount: 0
        ).slowRate == 0)
    }
}
