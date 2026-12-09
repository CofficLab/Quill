#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorTextView
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

// MARK: - Presentation Models

final class EditorLSPPresentationModelsCoverageTests: XCTestCase {
    private func makeRange(_ line: Int = 0) -> LSPRange {
        LSPRange(
            start: Position(line: line, character: 0),
            end: Position(line: line, character: 3)
        )
    }

    // MARK: Signature Help

    func testSignatureHelpItemKeepsProvidedValuesAndGeneratesUniqueIDs() {
        let first = SignatureHelpItem(
            label: "foo(bar: Int)",
            documentation: "docs",
            parameters: [SignatureParam(label: "bar: Int", documentation: "param docs")],
            activeParameterIndex: 0
        )
        let second = SignatureHelpItem(
            label: "foo(bar: Int)",
            documentation: "docs",
            parameters: [],
            activeParameterIndex: 1
        )

        XCTAssertEqual(first.label, "foo(bar: Int)")
        XCTAssertEqual(first.documentation, "docs")
        XCTAssertEqual(first.parameters.count, 1)
        XCTAssertEqual(first.parameters.first?.label, "bar: Int")
        XCTAssertEqual(first.parameters.first?.documentation, "param docs")
        XCTAssertEqual(first.activeParameterIndex, 0)
        XCTAssertEqual(second.activeParameterIndex, 1)
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertNotEqual(first.parameters.first?.id, SignatureParam(label: "x", documentation: nil).id)
    }

    func testSignatureHelpItemAcceptsExplicitIdentifier() {
        let id = UUID()
        let paramID = UUID()
        let item = SignatureHelpItem(
            id: id,
            label: "bar()",
            documentation: nil,
            parameters: [SignatureParam(id: paramID, label: "x", documentation: nil)],
            activeParameterIndex: 0
        )

        XCTAssertEqual(item.id, id)
        XCTAssertEqual(item.parameters.first?.id, paramID)
        XCTAssertNil(item.documentation)
    }

    // MARK: Inlay Hints

    func testInlayHintItemIdentifierIsComposedFromPositionAndText() {
        let hint = InlayHintItem(
            line: 12,
            character: 4,
            text: ": Int",
            kind: .type,
            tooltip: "tooltip",
            paddingLeft: true,
            paddingRight: false
        )

        XCTAssertEqual(hint.id, "12:4:: Int")
        XCTAssertTrue(hint.isTypeHint)
        XCTAssertFalse(hint.isParameterHint)
        XCTAssertEqual(hint.tooltip, "tooltip")
        XCTAssertTrue(hint.paddingLeft)
        XCTAssertFalse(hint.paddingRight)
    }

    func testInlayHintItemKindFlagsForParameterAndNil() {
        let parameter = InlayHintItem(
            line: 0,
            character: 0,
            text: "name:",
            kind: .parameter,
            tooltip: nil,
            paddingLeft: false,
            paddingRight: true
        )
        let plain = InlayHintItem(
            line: 1,
            character: 1,
            text: "hint",
            kind: nil,
            tooltip: nil,
            paddingLeft: false,
            paddingRight: false
        )

        XCTAssertTrue(parameter.isParameterHint)
        XCTAssertFalse(parameter.isTypeHint)
        XCTAssertFalse(plain.isParameterHint)
        XCTAssertFalse(plain.isTypeHint)
        XCTAssertEqual(plain.id, "1:1:hint")
    }

    // MARK: Code Actions

    func testCodeActionItemIconSelection() {
        func icon(kind: String) -> String {
            CodeActionItem(
                title: "t",
                kind: kind,
                payload: .plugin(
                    EditorCodeActionSuggestion(id: "id", title: "t", command: "cmd", priority: 0)
                ),
                isPreferred: false
            ).icon
        }

        XCTAssertEqual(icon(kind: "plugin"), "puzzlepiece.extension")
        XCTAssertEqual(icon(kind: "quickfix"), "lightbulb")
        XCTAssertEqual(icon(kind: "quickfix.something"), "lightbulb")
        XCTAssertEqual(icon(kind: "refactor.extract"), "arrow.triangle.2.circlepath")
        XCTAssertEqual(icon(kind: "source.organizeImports"), "gearshape")
        XCTAssertEqual(icon(kind: "unknown"), "hammer")
    }

    func testCodeActionItemKeepsExplicitIdentifierAndPayload() {
        let id = UUID()
        let action = CodeAction(
            title: "Fix",
            kind: "quickfix",
            diagnostics: nil,
            edit: nil,
            command: nil
        )
        let item = CodeActionItem(
            title: "Fix",
            kind: "quickfix",
            payload: .lsp(action),
            isPreferred: true,
            id: id
        )

        XCTAssertEqual(item.id, id)
        XCTAssertTrue(item.isPreferred)
        if case let .lsp(payload) = item.payload {
            XCTAssertEqual(payload.title, "Fix")
        } else {
            XCTFail("Expected an LSP payload")
        }
    }

    // MARK: Workspace Symbols

    func testWorkspaceSymbolItemKindDisplayNames() {
        let expectations: [(SymbolKind, String)] = [
            (.function, "函数"),
            (.method, "方法"),
            (.variable, "变量"),
            (.class, "类"),
            (.interface, "接口"),
            (.struct, "结构体"),
            (.enum, "枚举"),
            (.property, "属性"),
            (.constant, "常量"),
            (.field, "字段"),
            (.typeParameter, "类型参数"),
        ]

        for (kind, expected) in expectations {
            XCTAssertEqual(makeSymbol(kind: kind).kindDisplayName, expected, "kind=\(kind)")
        }
        XCTAssertEqual(makeSymbol(kind: .module).kindDisplayName, String(SymbolKind.module.rawValue))
        XCTAssertEqual(makeSymbol(kind: .event).kindDisplayName, String(SymbolKind.event.rawValue))
    }

    func testWorkspaceSymbolItemIconSymbols() {
        let expectations: [(SymbolKind, String)] = [
            (.function, "f.cursive"),
            (.method, "cube"),
            (.variable, "text.word.spacing"),
            (.class, "square.stack"),
            (.interface, "circle.square"),
            (.struct, "box"),
            (.enum, "list.bullet"),
            (.property, "p.circle"),
            (.constant, "c.circle"),
            (.field, "f.circle"),
        ]

        for (kind, expected) in expectations {
            XCTAssertEqual(makeSymbol(kind: kind).iconSymbol, expected, "kind=\(kind)")
        }
        XCTAssertEqual(makeSymbol(kind: .module).iconSymbol, "doc")
        XCTAssertEqual(makeSymbol(kind: .operator).iconSymbol, "doc")
    }

    func testWorkspaceSymbolItemEqualityAndStoredFields() {
        let id = UUID()
        let location = SymbolLocation(uri: "file:///tmp/a.swift", range: makeRange(2))
        let first = WorkspaceSymbolItem(
            id: id,
            name: "run",
            kind: .function,
            location: location,
            containerName: "Container",
            tags: [SymbolTag.Deprecated],
            detail: "detail",
            data: nil
        )
        let second = WorkspaceSymbolItem(
            id: id,
            name: "run",
            kind: .function,
            location: location,
            containerName: "Container",
            tags: [SymbolTag.Deprecated],
            detail: "detail",
            data: nil
        )

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.name, "run")
        XCTAssertEqual(first.containerName, "Container")
        XCTAssertEqual(first.detail, "detail")
        XCTAssertEqual(first.tags, [SymbolTag.Deprecated])
        XCTAssertEqual(first.location, location)
        XCTAssertEqual(location.uri, "file:///tmp/a.swift")
        XCTAssertEqual(location.range, makeRange(2))
        XCTAssertNotEqual(location, SymbolLocation(uri: "file:///tmp/b.swift", range: makeRange(2)))
    }

    private func makeSymbol(kind: SymbolKind) -> WorkspaceSymbolItem {
        WorkspaceSymbolItem(
            name: "symbol",
            kind: kind,
            location: SymbolLocation(uri: "file:///tmp/a.swift", range: makeRange()),
            containerName: nil,
            tags: nil,
            detail: nil,
            data: nil
        )
    }

    // MARK: Call Hierarchy

    func testEditorCallHierarchyItemKindDisplayNamesAndIcons() {
        let displayNames: [(SymbolKind, String)] = [
            (.function, "函数"),
            (.method, "方法"),
            (.constructor, "构造函数"),
            (.class, "类"),
            (.interface, "接口"),
            (.struct, "结构体"),
            (.enum, "枚举"),
            (.enumMember, "枚举成员"),
        ]
        for (kind, expected) in displayNames {
            XCTAssertEqual(makeCallItem(kind: kind).kindDisplayName, expected, "kind=\(kind)")
        }
        XCTAssertEqual(makeCallItem(kind: .module).kindDisplayName, String(SymbolKind.module.rawValue))

        let icons: [(SymbolKind, String)] = [
            (.function, "f.cursive"),
            (.method, "cube"),
            (.constructor, "plus.square"),
            (.class, "square.stack"),
            (.interface, "circle.square"),
            (.struct, "box"),
            (.enum, "list.bullet"),
            (.enumMember, "bullet"),
        ]
        for (kind, expected) in icons {
            XCTAssertEqual(makeCallItem(kind: kind).iconSymbol, expected, "kind=\(kind)")
        }
        XCTAssertEqual(makeCallItem(kind: .module).iconSymbol, "doc")
    }

    func testEditorCallHierarchyItemFromLSPItem() {
        let lspItem = LanguageServerProtocol.CallHierarchyItem(
            name: "run",
            kind: .method,
            tag: [SymbolTag.Deprecated],
            detail: "detail",
            uri: "file:///tmp/project/Main.swift",
            range: makeRange(4),
            selectionRange: makeRange(5),
            data: nil
        )

        let item = EditorCallHierarchyItem(item: lspItem)

        XCTAssertEqual(item.name, "run")
        XCTAssertEqual(item.kind, .method)
        XCTAssertEqual(item.uri, "file:///tmp/project/Main.swift")
        XCTAssertEqual(item.range, makeRange(4))
        XCTAssertEqual(item.selectionRange, makeRange(5))
        XCTAssertEqual(item.fileBadge, "Main.swift")
        XCTAssertNil(item.data)
    }

    func testEditorCallHierarchyCallFromLSPItem() {
        let lspItem = LanguageServerProtocol.CallHierarchyItem(
            name: "caller",
            kind: .function,
            uri: "file:///tmp/project/Caller.swift",
            range: makeRange(1),
            selectionRange: makeRange(1)
        )

        let call = EditorCallHierarchyCall(item: lspItem, fromRanges: [makeRange(9)])

        XCTAssertEqual(call.item.name, "caller")
        XCTAssertEqual(call.item.fileBadge, "Caller.swift")
        XCTAssertEqual(call.fromRanges, [makeRange(9)])

        let explicitID = UUID()
        let explicit = EditorCallHierarchyCall(
            id: explicitID,
            item: EditorCallHierarchyItem(item: lspItem),
            fromRanges: []
        )
        XCTAssertEqual(explicit.id, explicitID)
        XCTAssertTrue(explicit.fromRanges.isEmpty)
    }

    private func makeCallItem(kind: SymbolKind) -> EditorCallHierarchyItem {
        EditorCallHierarchyItem(
            name: "item",
            kind: kind,
            uri: "file:///tmp/project/Item.swift",
            range: makeRange(),
            selectionRange: makeRange(),
            data: nil
        )
    }

    // MARK: Folding

    func testFoldingRangeItemKindFlags() {
        let comment = FoldingRangeItem(
            startLine: 1,
            endLine: 5,
            startCharacter: 0,
            kind: .comment,
            collapsedText: nil
        )
        let imports = FoldingRangeItem(
            startLine: 2,
            endLine: 4,
            startCharacter: nil,
            kind: .imports,
            collapsedText: nil
        )
        let region = FoldingRangeItem(
            startLine: 3,
            endLine: 3,
            startCharacter: nil,
            kind: .region,
            collapsedText: "…"
        )
        let plain = FoldingRangeItem(
            startLine: 6,
            endLine: 2,
            startCharacter: nil,
            kind: nil,
            collapsedText: nil
        )

        XCTAssertTrue(comment.isComment)
        XCTAssertFalse(comment.isImports)
        XCTAssertFalse(comment.isRegion)
        XCTAssertEqual(comment.hiddenLineCount, 4)

        XCTAssertTrue(imports.isImports)
        XCTAssertFalse(imports.isComment)
        XCTAssertEqual(imports.hiddenLineCount, 2)

        XCTAssertTrue(region.isRegion)
        XCTAssertEqual(region.collapsedText, "…")
        XCTAssertEqual(region.hiddenLineCount, 0)

        XCTAssertFalse(plain.isComment)
        XCTAssertFalse(plain.isImports)
        XCTAssertFalse(plain.isRegion)
        XCTAssertEqual(plain.hiddenLineCount, 0, "hiddenLineCount must never be negative")
    }

    func testFoldingRangeItemIsHashableByIdentity() {
        let id = UUID()
        let first = FoldingRangeItem(
            id: id,
            startLine: 0,
            endLine: 3,
            startCharacter: nil,
            kind: .comment,
            collapsedText: nil
        )
        let second = FoldingRangeItem(
            id: id,
            startLine: 0,
            endLine: 3,
            startCharacter: nil,
            kind: .comment,
            collapsedText: nil
        )
        let other = FoldingRangeItem(
            startLine: 0,
            endLine: 3,
            startCharacter: nil,
            kind: .comment,
            collapsedText: nil
        )

        XCTAssertEqual(first, second)
        XCTAssertEqual(Set([first, second, other]).count, 2)
    }
}

// MARK: - Runtime Mode Controller

@MainActor
private final class MockInlayHintProvider: SuperEditorInlayHintProvider {
    var hints: [InlayHintItem] = []
    var isAvailable: Bool = true
    private(set) var clearCount = 0
    private(set) var resetCount = 0
    private(set) var requestCount = 0
    private(set) var fullDocumentRequestCount = 0
    private(set) var lastRequest: (uri: String, startLine: Int, startCharacter: Int, endLine: Int, endCharacter: Int)?

    func requestHints(uri: String, startLine: Int, startCharacter: Int, endLine: Int, endCharacter: Int) async {
        requestCount += 1
        lastRequest = (uri, startLine, startCharacter, endLine, endCharacter)
    }

    func requestFullDocumentHints(uri: String, lineCount: Int) async {
        fullDocumentRequestCount += 1
    }

    func clear() {
        clearCount += 1
        hints = []
    }

    func reset() {
        resetCount += 1
    }
}

@MainActor
private final class MockDocumentHighlightProvider: SuperEditorDocumentHighlightProvider {
    var highlightRanges: [NSRange] = []
    var isActive: Bool = false
    private(set) var clearCount = 0

    func requestHighlight(uri: String, line: Int, character: Int, content: String) async {}
    func clear() { clearCount += 1; highlightRanges = []; isActive = false }
    func reset() {}
}

@MainActor
private final class MockSignatureHelpProvider: SuperEditorSignatureHelpProvider {
    var currentHelp: SignatureHelpItem?
    var isLoading: Bool = false
    var triggerCharacters: Set<String> = []
    var isAvailable: Bool = true
    private(set) var clearCount = 0

    func requestSignatureHelp(uri: String, line: Int, character: Int, preflight: (() -> Bool)?) async {}
    func clear() { clearCount += 1; currentHelp = nil }
    func reset() {}
}

@MainActor
private final class MockCodeActionProvider: SuperEditorCodeActionProvider {
    var actions: [CodeActionItem] = []
    var isLoading: Bool = false
    var isVisible: Bool = false
    private(set) var clearCount = 0

    func requestCodeActions(uri: String, range: LSPRange, diagnostics: [Diagnostic]) async {}
    func requestCodeActionsForLine(
        uri: String,
        line: Int,
        character: Int,
        diagnostics: [Diagnostic],
        languageId: String,
        selectedText: String?
    ) async {}
    func performAction(
        _ item: CodeActionItem,
        textView: TextView?,
        documentURL: URL?,
        applyWorkspaceEditViaTransaction: ((WorkspaceEdit) -> Void)?,
        onFailureMessage: (String) -> Void
    ) async {}
    func clear() { clearCount += 1; actions = []; isVisible = false }
    func reset() {}
}

@MainActor
final class EditorRuntimeModeControllerCoverageTests: XCTestCase {
    func testApplyViewportObservationClampsAndReturnsRenderRange() {
        let controller = EditorRuntimeModeController()

        let observation = controller.applyViewportObservation(
            startLine: 100,
            endLine: 120,
            totalLines: 1_000,
            areInlayHintsEnabled: false,
            requestInlayHints: {},
            clearInlayHints: {}
        )

        XCTAssertEqual(observation.visibleLineRange, 100..<120)
        XCTAssertEqual(observation.renderLineRange, 50..<170)
        XCTAssertEqual(controller.viewportRenderController.totalLines, 1_000)
    }

    func testApplyViewportObservationClampsOutOfBoundsInput() {
        let controller = EditorRuntimeModeController()

        let observation = controller.applyViewportObservation(
            startLine: -50,
            endLine: 5_000,
            totalLines: 20,
            areInlayHintsEnabled: false,
            requestInlayHints: {},
            clearInlayHints: {}
        )

        XCTAssertEqual(observation.visibleLineRange, 0..<20)
        XCTAssertEqual(controller.viewportRenderController.totalLines, 20)
    }

    func testApplyViewportObservationClampsNegativeTotalLines() {
        let controller = EditorRuntimeModeController()

        let observation = controller.applyViewportObservation(
            startLine: 5,
            endLine: 10,
            totalLines: -3,
            areInlayHintsEnabled: false,
            requestInlayHints: {},
            clearInlayHints: {}
        )

        XCTAssertEqual(observation.visibleLineRange, 0..<0)
        XCTAssertEqual(controller.viewportRenderController.totalLines, 0)
    }

    func testApplyViewportObservationClearsInlayHintsWhenDisabled() {
        let controller = EditorRuntimeModeController()
        var clearCount = 0
        var requestCount = 0

        _ = controller.applyViewportObservation(
            startLine: 0,
            endLine: 10,
            totalLines: 100,
            areInlayHintsEnabled: false,
            requestInlayHints: { requestCount += 1 },
            clearInlayHints: { clearCount += 1 }
        )

        XCTAssertEqual(clearCount, 1)
        XCTAssertEqual(requestCount, 0)
    }

    func testApplyViewportObservationSchedulesInlayHintsWhenEnabled() async {
        let controller = EditorRuntimeModeController()
        let scheduled = expectation(description: "inlay hints scheduled")
        var requestCount = 0

        _ = controller.applyViewportObservation(
            startLine: 0,
            endLine: 10,
            totalLines: 100,
            areInlayHintsEnabled: true,
            requestInlayHints: {
                requestCount += 1
                scheduled.fulfill()
            },
            clearInlayHints: {}
        )

        await fulfillment(of: [scheduled], timeout: 3)
        XCTAssertEqual(requestCount, 1)
    }

    func testResetViewportObservationClearsRangesAndCancelsPendingWork() {
        let controller = EditorRuntimeModeController()
        _ = controller.applyViewportObservation(
            startLine: 100,
            endLine: 120,
            totalLines: 1_000,
            areInlayHintsEnabled: false,
            requestInlayHints: {},
            clearInlayHints: {}
        )

        let observation = controller.resetViewportObservation(totalLines: 42)

        XCTAssertEqual(observation.visibleLineRange, 0..<0)
        XCTAssertEqual(observation.renderLineRange, 0..<0)
        XCTAssertEqual(controller.viewportRenderController.totalLines, 42)

        let defaulted = controller.resetViewportObservation()
        XCTAssertEqual(defaulted.visibleLineRange, 0..<0)
        XCTAssertEqual(controller.viewportRenderController.totalLines, 0)
    }

    func testRenderedRangeHelpersDelegateToPolicies() {
        let controller = EditorRuntimeModeController()
        let lineTable = LineOffsetTable(content: "a\nbb\nccc\ndddd\n")
        let renderRange = 0..<2

        XCTAssertTrue(controller.isRenderedLine(0, renderRange: renderRange))
        XCTAssertFalse(controller.isRenderedLine(3, renderRange: renderRange))
        XCTAssertTrue(controller.isRenderedOffset(2, renderRange: renderRange, lineTable: lineTable))
        XCTAssertFalse(controller.isRenderedOffset(10, renderRange: renderRange, lineTable: lineTable))
        XCTAssertTrue(
            controller.intersectsRenderedRange(
                EditorRange(location: 0, length: 1),
                renderRange: renderRange,
                lineTable: lineTable
            )
        )
        XCTAssertFalse(
            controller.intersectsRenderedRange(
                EditorRange(location: 10, length: 2),
                renderRange: renderRange,
                lineTable: lineTable
            )
        )

        let matches = [
            EditorFindMatch(range: EditorRange(location: 0, length: 1), matchedText: "a"),
            EditorFindMatch(range: EditorRange(location: 10, length: 2), matchedText: "dd"),
        ]
        XCTAssertEqual(controller.renderedFindMatches(matches, renderRange: renderRange, lineTable: lineTable).count, 1)
    }

    func testRenderedInlayHintsFiltersByRenderRange() {
        let controller = EditorRuntimeModeController()
        let hints = [
            InlayHintItem(line: 0, character: 0, text: "a", kind: nil, tooltip: nil, paddingLeft: false, paddingRight: false),
            InlayHintItem(line: 5, character: 0, text: "b", kind: nil, tooltip: nil, paddingLeft: false, paddingRight: false),
        ]

        XCTAssertEqual(controller.renderedInlayHints(hints, renderRange: 0..<3).count, 1)
        XCTAssertEqual(controller.renderedInlayHints(hints, renderRange: 0..<10).count, 2)
        XCTAssertTrue(controller.renderedInlayHints(hints, renderRange: 10..<20).isEmpty)
    }

    func testScheduleInlayHintsRefreshGuards() {
        let controller = EditorRuntimeModeController()
        let provider = MockInlayHintProvider()

        // LSP does not support inlay hints.
        controller.scheduleInlayHintsRefreshIfNeeded(
            textView: nil,
            lspSupportsInlayHints: false,
            isInlayHintsEnabledInViewport: { true },
            currentFileURL: { URL(fileURLWithPath: "/tmp/a.swift") },
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.clearCount, 0)

        // Missing provider.
        controller.scheduleInlayHintsRefreshIfNeeded(
            textView: nil,
            lspSupportsInlayHints: true,
            isInlayHintsEnabledInViewport: { true },
            currentFileURL: { URL(fileURLWithPath: "/tmp/a.swift") },
            inlayHintProvider: nil
        )
        XCTAssertEqual(provider.clearCount, 0)

        // Disabled in viewport clears immediately.
        controller.scheduleInlayHintsRefreshIfNeeded(
            textView: nil,
            lspSupportsInlayHints: true,
            isInlayHintsEnabledInViewport: { false },
            currentFileURL: { URL(fileURLWithPath: "/tmp/a.swift") },
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.clearCount, 1)

        // Missing file URL does nothing.
        controller.scheduleInlayHintsRefreshIfNeeded(
            textView: nil,
            lspSupportsInlayHints: true,
            isInlayHintsEnabledInViewport: { true },
            currentFileURL: { nil },
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.clearCount, 1)

        controller.cancelPendingInlayHintsRefresh()
    }

    func testScheduleInlayHintsRefreshRequestsHintsForVisibleRange() async {
        let modeController = EditorRuntimeModeController()
        let provider = MockInlayHintProvider()
        let controller = makeController(content: "let a = 1\nlet b = 2\n")
        let textView = controller.textView

        modeController.scheduleInlayHintsRefreshIfNeeded(
            textView: textView,
            lspSupportsInlayHints: true,
            isInlayHintsEnabledInViewport: { true },
            currentFileURL: { URL(fileURLWithPath: "/tmp/a.swift") },
            inlayHintProvider: provider
        )

        // Wait for the 380ms debounce plus scheduling slack.
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline, provider.requestCount == 0 {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        XCTAssertEqual(provider.requestCount, 1)
        XCTAssertEqual(provider.lastRequest?.uri, URL(fileURLWithPath: "/tmp/a.swift").absoluteString)
        modeController.cancelPendingInlayHintsRefresh()
    }

    func testRequestInlayHintsForVisibleRangeGuards() {
        let controller = EditorRuntimeModeController()
        let provider = MockInlayHintProvider()

        controller.requestInlayHintsForVisibleRange(
            lspSupportsInlayHints: false,
            areInlayHintsEnabledInViewport: true,
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            focusedTextView: nil,
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.clearCount, 0)
        XCTAssertEqual(provider.requestCount, 0)

        controller.requestInlayHintsForVisibleRange(
            lspSupportsInlayHints: true,
            areInlayHintsEnabledInViewport: false,
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            focusedTextView: nil,
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.clearCount, 1)

        controller.requestInlayHintsForVisibleRange(
            lspSupportsInlayHints: true,
            areInlayHintsEnabledInViewport: true,
            currentFileURL: nil,
            focusedTextView: nil,
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.requestCount, 0)

        controller.requestInlayHintsForVisibleRange(
            lspSupportsInlayHints: true,
            areInlayHintsEnabledInViewport: true,
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            focusedTextView: nil,
            inlayHintProvider: provider
        )
        XCTAssertEqual(provider.requestCount, 0)
    }

    func testRequestInlayHintsForVisibleRangeRequestsHints() async {
        let modeController = EditorRuntimeModeController()
        let provider = MockInlayHintProvider()
        let controller = makeController(content: "let a = 1\nlet b = 2\n")
        let textView = controller.textView

        modeController.requestInlayHintsForVisibleRange(
            lspSupportsInlayHints: true,
            areInlayHintsEnabledInViewport: true,
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            focusedTextView: textView,
            inlayHintProvider: provider
        )

        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline, provider.requestCount == 0 {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(provider.requestCount, 1)
        XCTAssertEqual(provider.lastRequest?.uri, URL(fileURLWithPath: "/tmp/a.swift").absoluteString)
    }

    func testHandleViewportRuntimeTransitionClearsOnlyWhenCursorNotRendered() {
        let controller = EditorRuntimeModeController()
        let highlights = MockDocumentHighlightProvider()
        let signature = MockSignatureHelpProvider()
        let codeActions = MockCodeActionProvider()

        controller.handleViewportRuntimeTransition(
            isPrimaryCursorRendered: true,
            documentHighlightProvider: highlights,
            signatureHelpProvider: signature,
            codeActionProvider: codeActions
        )
        XCTAssertEqual(highlights.clearCount, 0)
        XCTAssertEqual(signature.clearCount, 0)
        XCTAssertEqual(codeActions.clearCount, 0)

        controller.handleViewportRuntimeTransition(
            isPrimaryCursorRendered: false,
            documentHighlightProvider: highlights,
            signatureHelpProvider: signature,
            codeActionProvider: codeActions
        )
        XCTAssertEqual(highlights.clearCount, 1)
        XCTAssertEqual(signature.clearCount, 1)
        XCTAssertEqual(codeActions.clearCount, 1)

        // Nil providers must not trap.
        controller.handleViewportRuntimeTransition(
            isPrimaryCursorRendered: false,
            documentHighlightProvider: nil,
            signatureHelpProvider: nil,
            codeActionProvider: nil
        )
    }

    func testAvailabilityChangeHandlersClearOnlyWhenDisabling() {
        let controller = EditorRuntimeModeController()
        let highlights = MockDocumentHighlightProvider()
        let signature = MockSignatureHelpProvider()
        let codeActions = MockCodeActionProvider()

        controller.handleDocumentHighlightRuntimeAvailabilityChange(true, documentHighlightProvider: highlights)
        controller.handleSignatureHelpRuntimeAvailabilityChange(true, signatureHelpProvider: signature)
        controller.handleCodeActionRuntimeAvailabilityChange(true, codeActionProvider: codeActions)
        XCTAssertEqual(highlights.clearCount, 0)
        XCTAssertEqual(signature.clearCount, 0)
        XCTAssertEqual(codeActions.clearCount, 0)

        controller.handleDocumentHighlightRuntimeAvailabilityChange(false, documentHighlightProvider: highlights)
        controller.handleSignatureHelpRuntimeAvailabilityChange(false, signatureHelpProvider: signature)
        controller.handleCodeActionRuntimeAvailabilityChange(false, codeActionProvider: codeActions)
        XCTAssertEqual(highlights.clearCount, 1)
        XCTAssertEqual(signature.clearCount, 1)
        XCTAssertEqual(codeActions.clearCount, 1)

        controller.handleDocumentHighlightRuntimeAvailabilityChange(false, documentHighlightProvider: nil)
        controller.handleSignatureHelpRuntimeAvailabilityChange(false, signatureHelpProvider: nil)
        controller.handleCodeActionRuntimeAvailabilityChange(false, codeActionProvider: nil)
    }

    private func makeController(content: String) -> TextViewController {
        let controller = TextViewController(
            string: content,
            language: JumpToDefinitionTestSupport.swiftLanguage(),
            configuration: JumpToDefinitionTestSupport.makeConfiguration(),
            cursorPositions: [],
            highlightProviders: []
        )
        controller.loadView()
        return controller
    }
}
#endif
