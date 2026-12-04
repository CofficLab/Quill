#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import EditorTextView
import LanguageServerProtocol
import SwiftUI
import XCTest
@testable import EditorService

/// 覆盖 EditorOverlayController 的 overlay 计算：表面高亮、内联展示、gutter 装饰、
/// hover / signature help / code action overlay 判定与几何。
@MainActor
final class EditorOverlayControllerCoverageTests: XCTestCase {

    private let sampleText = """
    let alpha = 1
    let beta = 2
    let gamma = 3
    let delta = 4
    """

    private func makeTextView(width: CGFloat = 800, height: CGFloat = 400) -> TextView {
        let textView = TextView(string: sampleText)
        textView.frame = NSRect(x: 0, y: 0, width: width, height: height)
        textView.layoutManager.layoutLines()
        return textView
    }

    private func makeLineTable() -> LineOffsetTable {
        LineOffsetTable(content: sampleText)
    }

    private func diagnostic(
        line: Int,
        severity: DiagnosticSeverity?,
        message: String = "boom",
        source: String? = "swiftc"
    ) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: line, character: 0),
                end: Position(line: line, character: 5)
            ),
            severity: severity,
            source: source,
            message: message
        )
    }

    // MARK: - currentLineHighlightSeeds

    func testCurrentLineHighlightSeedsRequiresRenderedPrimaryCursor() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        XCTAssertTrue(
            controller.currentLineHighlightSeeds(
                cursorLine: 1,
                isPrimaryCursorRendered: false,
                textView: textView,
                lineTable: table
            ).isEmpty
        )
        XCTAssertTrue(
            controller.currentLineHighlightSeeds(
                cursorLine: 0,
                isPrimaryCursorRendered: true,
                textView: textView,
                lineTable: table
            ).isEmpty
        )
        XCTAssertTrue(
            controller.currentLineHighlightSeeds(
                cursorLine: 999,
                isPrimaryCursorRendered: true,
                textView: textView,
                lineTable: table
            ).isEmpty
        )

        let seeds = controller.currentLineHighlightSeeds(
            cursorLine: 2,
            isPrimaryCursorRendered: true,
            textView: textView,
            lineTable: table
        )
        XCTAssertEqual(seeds.count, 1)
        XCTAssertEqual(seeds.first?.kind, .currentLine)
    }

    func testCurrentLineHighlightSeedsSpansVisibleWidth() {
        let controller = EditorOverlayController()
        let textView = makeTextView(width: 640, height: 400)

        let seeds = controller.currentLineHighlightSeeds(
            cursorLine: 1,
            isPrimaryCursorRendered: true,
            textView: textView,
            lineTable: makeLineTable()
        )
        XCTAssertEqual(seeds.count, 1)
        XCTAssertEqual(seeds.first?.rect.width, textView.visibleRect.width)
        XCTAssertGreaterThanOrEqual(seeds.first?.rect.height ?? 0, 2)
    }

    // MARK: - findMatchHighlightSeeds

    func testFindMatchHighlightSeedsDistinguishesCurrentMatch() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let visibleRect = textView.visibleRect

        let current = EditorFindMatch(range: EditorRange(location: 0, length: 3), matchedText: "let")
        let other = EditorFindMatch(range: EditorRange(location: 16, length: 4), matchedText: "beta")

        let seeds = controller.findMatchHighlightSeeds(
            matches: [current, other],
            selectedRange: EditorRange(location: 0, length: 3),
            textView: textView,
            visibleRect: visibleRect
        )

        XCTAssertEqual(seeds.count, 2)
        XCTAssertEqual(seeds.map(\.kind), [.currentMatch, .findMatch])
    }

    func testFindMatchHighlightSeedsRejectsInvalidAndOffscreenRanges() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let visibleRect = textView.visibleRect

        let invalid = EditorFindMatch(range: EditorRange(location: -5, length: 2), matchedText: "x")
        let negativeLength = EditorFindMatch(range: EditorRange(location: 0, length: -2), matchedText: "x")
        let offscreen = EditorFindMatch(
            range: EditorRange(location: 0, length: 3),
            matchedText: "let"
        )

        // 越界 / 负数范围被丢弃
        XCTAssertTrue(
            controller.findMatchHighlightSeeds(
                matches: [invalid, negativeLength],
                selectedRange: nil,
                textView: textView,
                visibleRect: visibleRect
            ).isEmpty
        )

        // 偏移 0 处的矩形位于视口之外（visibleRect 起点很高）
        let shifted = CGRect(x: 0, y: 100_000, width: 10, height: 10)
        XCTAssertTrue(
            controller.findMatchHighlightSeeds(
                matches: [offscreen],
                selectedRange: nil,
                textView: textView,
                visibleRect: shifted
            ).isEmpty
        )
    }

    // MARK: - bracketHighlightSeeds

    func testBracketHighlightSeeds() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        XCTAssertTrue(
            controller.bracketHighlightSeeds(match: nil, textView: textView).isEmpty
        )

        let seeds = controller.bracketHighlightSeeds(
            match: BracketMatchResult(openOffset: 4, closeOffset: 6),
            textView: textView
        )
        XCTAssertEqual(seeds.count, 2)
        XCTAssertTrue(seeds.allSatisfy { $0.kind == .bracketMatch })
    }

    // MARK: - hoverSymbolHighlightSeeds

    func testHoverSymbolHighlightSeedsRejectsDegenerateRects() {
        let controller = EditorOverlayController()

        XCTAssertTrue(controller.hoverSymbolHighlightSeeds(hoverSymbolRect: nil).isEmpty)
        XCTAssertTrue(controller.hoverSymbolHighlightSeeds(hoverSymbolRect: .zero).isEmpty)
        XCTAssertTrue(
            controller.hoverSymbolHighlightSeeds(
                hoverSymbolRect: CGRect(x: 0, y: 0, width: 0, height: 10)
            ).isEmpty
        )
        XCTAssertTrue(
            controller.hoverSymbolHighlightSeeds(
                hoverSymbolRect: CGRect(x: 0, y: 0, width: 10, height: 0)
            ).isEmpty
        )

        let rect = CGRect(x: 3, y: 4, width: 20, height: 12)
        let seeds = controller.hoverSymbolHighlightSeeds(hoverSymbolRect: rect)
        XCTAssertEqual(seeds.count, 1)
        XCTAssertEqual(seeds.first?.kind, .hoverSymbol)
        XCTAssertEqual(seeds.first?.rect, rect)
    }

    // MARK: - surfaceHighlights

    func testSurfaceHighlightsSortsByZIndex() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let highlights = controller.surfaceHighlights(
            matches: [EditorFindMatch(range: EditorRange(location: 0, length: 3), matchedText: "let")],
            selectedRange: EditorRange(location: 0, length: 3),
            bracketMatch: BracketMatchResult(openOffset: 4, closeOffset: 6),
            cursorLine: 1,
            isPrimaryCursorRendered: true,
            textView: textView,
            lineTable: table,
            theme: nil,
            hoverSymbolRect: CGRect(x: 5, y: 5, width: 30, height: 14)
        )

        XCTAssertFalse(highlights.isEmpty)
        let zIndexes = highlights.map(\.style.zIndex)
        XCTAssertEqual(zIndexes, zIndexes.sorted())
        XCTAssertEqual(highlights.first?.kind, .currentLine)
        XCTAssertEqual(highlights.last?.kind, .hoverSymbol)
    }

    func testSurfaceHighlightsWithoutAnySeed() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        let highlights = controller.surfaceHighlights(
            matches: [],
            selectedRange: nil,
            bracketMatch: nil,
            cursorLine: 0,
            isPrimaryCursorRendered: false,
            textView: textView,
            lineTable: makeLineTable(),
            theme: nil,
            hoverSymbolRect: nil
        )
        XCTAssertTrue(highlights.isEmpty)
    }

    // MARK: - Hover overlay

    func testShouldPresentHoverOverlayCombinations() {
        let controller = EditorOverlayController()

        XCTAssertFalse(
            controller.shouldPresentHoverOverlay(
                areHoversEnabled: false,
                hasActiveHover: true,
                hoverText: "doc"
            )
        )
        XCTAssertFalse(
            controller.shouldPresentHoverOverlay(
                areHoversEnabled: true,
                hasActiveHover: false,
                hoverText: "doc"
            )
        )
        XCTAssertFalse(
            controller.shouldPresentHoverOverlay(
                areHoversEnabled: true,
                hasActiveHover: true,
                hoverText: "   \n "
            )
        )
        XCTAssertFalse(
            controller.shouldPresentHoverOverlay(
                areHoversEnabled: true,
                hasActiveHover: true,
                hoverText: nil
            )
        )
        XCTAssertTrue(
            controller.shouldPresentHoverOverlay(
                areHoversEnabled: true,
                hasActiveHover: true,
                hoverText: "doc"
            )
        )
    }

    func testHoverOverlayTextTrimsAndRespectsPresentation() {
        let controller = EditorOverlayController()

        XCTAssertNil(controller.hoverOverlayText(shouldPresent: false, hoverText: "  doc  "))
        XCTAssertNil(controller.hoverOverlayText(shouldPresent: true, hoverText: nil))
        XCTAssertEqual(controller.hoverOverlayText(shouldPresent: true, hoverText: "  doc  "), "doc")
    }

    func testHoverOverlayOffsetPresentsAboveWhenSpaceAvailable() {
        let controller = EditorOverlayController()
        let placement = controller.hoverOverlayOffset(
            symbolRect: CGRect(x: 100, y: 400, width: 40, height: 16),
            containerSize: CGSize(width: 600, height: 800),
            popoverSize: CGSize(width: 300, height: 120)
        )

        XCTAssertTrue(placement.isPresentedAboveSymbol)
        XCTAssertEqual(placement.anchor, .bottomLeading)
        XCTAssertEqual(placement.cardSize, CGSize(width: 300, height: 120))
        XCTAssertLessThan(placement.origin.y + placement.cardSize.height, 400)
    }

    func testHoverOverlayOffsetFallsBackBelowAndClamps() {
        let controller = EditorOverlayController()
        let placement = controller.hoverOverlayOffset(
            symbolRect: CGRect(x: 5, y: 4, width: 20, height: 10),
            containerSize: CGSize(width: 200, height: 100),
            popoverSize: CGSize(width: 900, height: 900)
        )

        XCTAssertFalse(placement.isPresentedAboveSymbol)
        XCTAssertEqual(placement.anchor, .topLeading)
        XCTAssertEqual(placement.cardSize.width, EditorHoverOverlayStyle.standard.maxWidth)
        XCTAssertEqual(placement.cardSize.height, EditorHoverOverlayStyle.standard.maxHeight)
        XCTAssertGreaterThanOrEqual(placement.origin.x, EditorHoverOverlayStyle.standard.outerPadding)
    }

    func testHoverOverlayOffsetClampsSmallPopoverToMinimums() {
        let controller = EditorOverlayController()
        let placement = controller.hoverOverlayOffset(
            symbolRect: CGRect(x: 300, y: 300, width: 20, height: 10),
            containerSize: CGSize(width: 800, height: 800),
            popoverSize: CGSize(width: 10, height: 5)
        )

        XCTAssertEqual(placement.cardSize.width, 220)
        XCTAssertEqual(placement.cardSize.height, EditorHoverOverlayStyle.standard.minHeight)
    }

    // MARK: - Signature help / code action overlay

    func testSignatureHelpOverlayGating() {
        let controller = EditorOverlayController()
        let item = SignatureHelpItem(
            label: "foo(bar:)",
            documentation: nil,
            parameters: [],
            activeParameterIndex: 0
        )

        XCTAssertFalse(
            controller.shouldPresentSignatureHelpOverlay(
                areSignatureHelpEnabled: false,
                isPrimaryCursorRendered: true,
                currentHelp: item
            )
        )
        XCTAssertFalse(
            controller.shouldPresentSignatureHelpOverlay(
                areSignatureHelpEnabled: true,
                isPrimaryCursorRendered: false,
                currentHelp: item
            )
        )
        XCTAssertFalse(
            controller.shouldPresentSignatureHelpOverlay(
                areSignatureHelpEnabled: true,
                isPrimaryCursorRendered: true,
                currentHelp: nil
            )
        )
        XCTAssertTrue(
            controller.shouldPresentSignatureHelpOverlay(
                areSignatureHelpEnabled: true,
                isPrimaryCursorRendered: true,
                currentHelp: item
            )
        )

        XCTAssertNil(controller.signatureHelpOverlayItem(shouldPresent: false, currentHelp: item))
        XCTAssertEqual(
            controller.signatureHelpOverlayItem(shouldPresent: true, currentHelp: item)?.id,
            item.id
        )
    }

    func testCodeActionOverlayGating() {
        let controller = EditorOverlayController()
        let action = CodeActionItem(
            title: "Fix",
            kind: "quickfix",
            payload: .lsp(CodeAction(title: "Fix", kind: "quickfix")),
            isPreferred: true
        )

        XCTAssertFalse(
            controller.shouldPresentCodeActionOverlay(
                areCodeActionsEnabled: false,
                isVisible: true,
                isPrimaryCursorRendered: true
            )
        )
        XCTAssertFalse(
            controller.shouldPresentCodeActionOverlay(
                areCodeActionsEnabled: true,
                isVisible: false,
                isPrimaryCursorRendered: true
            )
        )
        XCTAssertFalse(
            controller.shouldPresentCodeActionOverlay(
                areCodeActionsEnabled: true,
                isVisible: true,
                isPrimaryCursorRendered: false
            )
        )
        XCTAssertTrue(
            controller.shouldPresentCodeActionOverlay(
                areCodeActionsEnabled: true,
                isVisible: true,
                isPrimaryCursorRendered: true
            )
        )

        XCTAssertTrue(controller.codeActionOverlayActions(shouldPresent: false, actions: [action]).isEmpty)
        XCTAssertEqual(controller.codeActionOverlayActions(shouldPresent: true, actions: [action]).count, 1)
    }

    func testCodeActionIndicatorPlacement() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        XCTAssertNil(
            controller.codeActionIndicatorPlacement(
                cursorLine: 0,
                textView: textView,
                lineTable: table,
                containerSize: CGSize(width: 800, height: 400)
            )
        )
        XCTAssertNil(
            controller.codeActionIndicatorPlacement(
                cursorLine: 500,
                textView: textView,
                lineTable: table,
                containerSize: CGSize(width: 800, height: 400)
            )
        )

        let placement = controller.codeActionIndicatorPlacement(
            cursorLine: 2,
            textView: textView,
            lineTable: table,
            containerSize: CGSize(width: 800, height: 400)
        )
        XCTAssertNotNil(placement)
        XCTAssertGreaterThanOrEqual(placement?.origin.x ?? 0, 4)
        XCTAssertGreaterThanOrEqual(placement?.origin.y ?? 0, 4)
    }

    // MARK: - inlinePresentations

    func testInlinePresentationsRequiresValidCursorLine() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        XCTAssertTrue(
            controller.inlinePresentations(
                diagnostics: [],
                selectedDiagnostic: nil,
                inlayHints: [],
                currentMatch: nil,
                replacementText: nil,
                cursorLine: 0,
                textView: textView,
                lineTable: makeLineTable(),
                containerSize: CGSize(width: 800, height: 400)
            ).isEmpty
        )
    }

    func testInlinePresentationsCombinesDiagnosticInlayAndReplace() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let selected = diagnostic(line: 1, severity: .error, message: "unresolved identifier")
        let hint = InlayHintItem(
            line: 1,
            character: 4,
            text: "Int",
            kind: .type,
            tooltip: nil,
            paddingLeft: true,
            paddingRight: false
        )
        let match = EditorFindMatch(range: EditorRange(location: 0, length: 3), matchedText: "let")

        let presentations = controller.inlinePresentations(
            diagnostics: [diagnostic(line: 1, severity: .warning)],
            selectedDiagnostic: selected,
            inlayHints: [hint],
            currentMatch: match,
            replacementText: "var",
            cursorLine: 2,
            textView: textView,
            lineTable: table,
            containerSize: CGSize(width: 800, height: 400)
        )

        XCTAssertEqual(presentations.count, 3)
        XCTAssertEqual(presentations[0].kind, .message(.error))
        XCTAssertEqual(presentations[0].badgeText, "ERROR")
        XCTAssertEqual(presentations[0].iconName, "exclamationmark.octagon.fill")
        XCTAssertEqual(presentations[0].detail, "swiftc")
        XCTAssertEqual(presentations[1].kind, .value)
        XCTAssertEqual(presentations[1].badgeText, "TYPE")
        XCTAssertEqual(presentations[2].kind, .diff)
        XCTAssertEqual(presentations[2].badgeText, "REPLACE")
    }

    func testInlinePresentationsClampsLongTitlesAndBadges() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        let longMessage = String(repeating: "x", count: 120)
        let presentations = controller.inlinePresentations(
            diagnostics: [diagnostic(line: 0, severity: .hint, message: longMessage, source: nil)],
            selectedDiagnostic: nil,
            inlayHints: [],
            currentMatch: nil,
            replacementText: nil,
            cursorLine: 1,
            textView: textView,
            lineTable: makeLineTable(),
            containerSize: CGSize(width: 800, height: 400)
        )

        XCTAssertEqual(presentations.count, 1)
        XCTAssertEqual(presentations[0].badgeText, "HINT")
        XCTAssertEqual(presentations[0].iconName, "info.circle.fill")
        XCTAssertTrue(presentations[0].title.hasSuffix("..."))
        XCTAssertLessThanOrEqual(presentations[0].size.width, EditorInlinePresentationStyle.standard.maxWidth)
    }

    func testInlinePresentationsWithoutSourceDetailUsesShortCard() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        let presentations = controller.inlinePresentations(
            diagnostics: [diagnostic(line: 0, severity: .warning, message: "warn", source: nil)],
            selectedDiagnostic: nil,
            inlayHints: [],
            currentMatch: nil,
            replacementText: nil,
            cursorLine: 1,
            textView: textView,
            lineTable: makeLineTable(),
            containerSize: CGSize(width: 800, height: 400)
        )

        XCTAssertEqual(presentations.count, 1)
        XCTAssertEqual(presentations[0].badgeText, "WARN")
        XCTAssertEqual(presentations[0].iconName, "exclamationmark.triangle.fill")
        XCTAssertNil(presentations[0].detail)
        XCTAssertEqual(presentations[0].size.height, 24)
    }

    func testInlinePresentationsSkipsEmptyReplacementAndMissingMatch() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let match = EditorFindMatch(range: EditorRange(location: 0, length: 3), matchedText: "let")

        let emptyReplacement = controller.inlinePresentations(
            diagnostics: [],
            selectedDiagnostic: nil,
            inlayHints: [],
            currentMatch: match,
            replacementText: "",
            cursorLine: 1,
            textView: textView,
            lineTable: makeLineTable(),
            containerSize: CGSize(width: 800, height: 400)
        )
        XCTAssertTrue(emptyReplacement.isEmpty)

        let noMatch = controller.inlinePresentations(
            diagnostics: [],
            selectedDiagnostic: nil,
            inlayHints: [],
            currentMatch: nil,
            replacementText: "var",
            cursorLine: 1,
            textView: textView,
            lineTable: makeLineTable(),
            containerSize: CGSize(width: 800, height: 400)
        )
        XCTAssertTrue(noMatch.isEmpty)
    }

    func testInlinePresentationsInlayHintBadges() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        let paramHint = InlayHintItem(
            line: 0,
            character: 0,
            text: "name:",
            kind: .parameter,
            tooltip: nil,
            paddingLeft: false,
            paddingRight: true
        )
        let plainHint = InlayHintItem(
            line: 0,
            character: 0,
            text: "42",
            kind: nil,
            tooltip: nil,
            paddingLeft: false,
            paddingRight: false
        )

        let paramPresentations = controller.inlinePresentations(
            diagnostics: [],
            selectedDiagnostic: nil,
            inlayHints: [paramHint],
            currentMatch: nil,
            replacementText: nil,
            cursorLine: 1,
            textView: textView,
            lineTable: makeLineTable(),
            containerSize: CGSize(width: 800, height: 400)
        )
        XCTAssertEqual(paramPresentations.first?.badgeText, "PARAM")

        let plainPresentations = controller.inlinePresentations(
            diagnostics: [],
            selectedDiagnostic: nil,
            inlayHints: [plainHint],
            currentMatch: nil,
            replacementText: nil,
            cursorLine: 1,
            textView: textView,
            lineTable: makeLineTable(),
            containerSize: CGSize(width: 800, height: 400)
        )
        XCTAssertEqual(plainPresentations.first?.badgeText, "VALUE")
    }

    // MARK: - gutterDecorations

    func testGutterDecorationsCoalescesByLaneAndPriority() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let lowPriority = EditorGutterDecorationSuggestion(
            id: "ext-low",
            line: 1,
            lane: 0,
            kind: .custom(name: "low", tone: .neutral, symbolName: "circle"),
            priority: 10
        )
        let highPriority = EditorGutterDecorationSuggestion(
            id: "ext-high",
            line: 1,
            lane: 0,
            kind: .custom(name: "high", tone: .accent, symbolName: "star"),
            priority: 50
        )

        let decorations = controller.gutterDecorations(
            diagnostics: [],
            selectedDiagnostic: nil,
            documentSymbols: [],
            extensionSuggestions: [lowPriority, highPriority],
            textView: textView,
            lineTable: table,
            renderRange: 0..<table.lineCount
        )

        let laneZero = decorations.filter { $0.lane == 0 }
        XCTAssertEqual(laneZero.count, 1)
        XCTAssertEqual(laneZero.first?.symbolName, "star")
    }

    func testGutterDecorationsDiagnosticOutranksLowPriorityExtensionOnSameLane() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let lowPriority = EditorGutterDecorationSuggestion(
            id: "ext-low",
            line: 1,
            lane: 0,
            kind: .custom(name: "low", tone: .neutral, symbolName: "circle"),
            priority: 10
        )

        let decorations = controller.gutterDecorations(
            diagnostics: [diagnostic(line: 0, severity: .error)],
            selectedDiagnostic: nil,
            documentSymbols: [],
            extensionSuggestions: [lowPriority],
            textView: textView,
            lineTable: table,
            renderRange: 0..<table.lineCount
        )

        XCTAssertEqual(decorations.count, 1)
        XCTAssertEqual(decorations.first?.kind, .diagnostic(.error))
        XCTAssertNil(decorations.first?.symbolName)
    }

    func testGutterDecorationsReportsDiagnosticBadgeForMultipleOnSameLine() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let decorations = controller.gutterDecorations(
            diagnostics: [
                diagnostic(line: 0, severity: .warning),
                diagnostic(line: 0, severity: .error),
            ],
            selectedDiagnostic: nil,
            documentSymbols: [],
            extensionSuggestions: [],
            textView: textView,
            lineTable: table,
            renderRange: 0..<table.lineCount
        )

        XCTAssertEqual(decorations.count, 1)
        XCTAssertEqual(decorations.first?.badgeText, "2")
        XCTAssertEqual(decorations.first?.kind, .diagnostic(.error))
    }

    func testGutterDecorationsFiltersByRenderRangeAndEmitsSymbolLane() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let symbol = EditorDocumentSymbolItem(
            id: "root",
            name: "alpha",
            detail: nil,
            kind: .class,
            range: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 10)
            ),
            selectionRange: LSPRange(
                start: Position(line: 0, character: 4),
                end: Position(line: 0, character: 9)
            ),
            children: []
        )

        let inRange = controller.gutterDecorations(
            diagnostics: [],
            selectedDiagnostic: nil,
            documentSymbols: [symbol],
            extensionSuggestions: [],
            textView: textView,
            lineTable: table,
            renderRange: 0..<1
        )
        XCTAssertEqual(inRange.count, 1)
        XCTAssertEqual(inRange.first?.lane, 1)
        XCTAssertEqual(inRange.first?.symbolName, "diamond.fill")

        let outOfRange = controller.gutterDecorations(
            diagnostics: [],
            selectedDiagnostic: nil,
            documentSymbols: [symbol],
            extensionSuggestions: [],
            textView: textView,
            lineTable: table,
            renderRange: 5..<6
        )
        XCTAssertTrue(outOfRange.isEmpty)
    }

    func testGutterDecorationsSymbolNamesCoverAllBranches() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        func symbol(_ kind: SymbolKind) -> EditorDocumentSymbolItem {
            EditorDocumentSymbolItem(
                id: "s-\(kind.rawValue)",
                name: "s",
                detail: nil,
                kind: kind,
                range: LSPRange(
                    start: Position(line: 0, character: 0),
                    end: Position(line: 0, character: 1)
                ),
                selectionRange: LSPRange(
                    start: Position(line: 0, character: 0),
                    end: Position(line: 0, character: 1)
                ),
                children: []
            )
        }

        let decorations = controller.gutterDecorations(
            diagnostics: [],
            selectedDiagnostic: nil,
            documentSymbols: [symbol(.class), symbol(.function), symbol(.variable)],
            extensionSuggestions: [],
            textView: textView,
            lineTable: table,
            renderRange: 0..<1
        )

        // 三个 symbol 同在 line 1 / lane 1，会被合并成优先级最高的一个
        XCTAssertEqual(decorations.count, 1)

        // 逐个验证，避免合并掩盖分支
        XCTAssertEqual(
            controller.gutterDecorations(
                diagnostics: [],
                selectedDiagnostic: nil,
                documentSymbols: [symbol(.struct)],
                extensionSuggestions: [],
                textView: textView,
                lineTable: table,
                renderRange: 0..<1
            ).first?.symbolName,
            "diamond.fill"
        )
        XCTAssertEqual(
            controller.gutterDecorations(
                diagnostics: [],
                selectedDiagnostic: nil,
                documentSymbols: [symbol(.method)],
                extensionSuggestions: [],
                textView: textView,
                lineTable: table,
                renderRange: 0..<1
            ).first?.symbolName,
            "circle.fill"
        )
        XCTAssertEqual(
            controller.gutterDecorations(
                diagnostics: [],
                selectedDiagnostic: nil,
                documentSymbols: [symbol(.property)],
                extensionSuggestions: [],
                textView: textView,
                lineTable: table,
                renderRange: 0..<1
            ).first?.symbolName,
            "square.fill"
        )
    }

    func testGutterDecorationsSelectedDiagnosticRaisesPriority() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let selected = diagnostic(line: 0, severity: .information)
        let decorations = controller.gutterDecorations(
            diagnostics: [selected],
            selectedDiagnostic: selected,
            documentSymbols: [],
            extensionSuggestions: [],
            textView: textView,
            lineTable: table,
            renderRange: 0..<table.lineCount
        )

        XCTAssertEqual(decorations.count, 1)
        XCTAssertNil(decorations.first?.badgeText)
        XCTAssertEqual(decorations.first?.kind, .diagnostic(.info))
    }

    func testGutterDecorationsDropsLinesOutsideLineTable() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let table = makeLineTable()

        let decorations = controller.gutterDecorations(
            diagnostics: [diagnostic(line: 900, severity: .error)],
            selectedDiagnostic: nil,
            documentSymbols: [],
            extensionSuggestions: [],
            textView: textView,
            lineTable: table,
            renderRange: 0..<1000
        )
        XCTAssertTrue(decorations.isEmpty)
    }

    // MARK: - secondaryCursorHighlights

    func testSecondaryCursorHighlights() {
        let controller = EditorOverlayController()
        let textView = makeTextView()
        let visibleRect = textView.visibleRect

        let highlights = controller.secondaryCursorHighlights(
            selections: [
                MultiCursorSelection(location: 0, length: 0),
                MultiCursorSelection(location: 4, length: 3),
                MultiCursorSelection(location: -1, length: 0),
                MultiCursorSelection(location: 0, length: -2),
            ],
            textView: textView,
            visibleRect: visibleRect
        )

        XCTAssertEqual(highlights.count, 2)
        XCTAssertEqual(highlights[0].kind, .secondaryCaret)
        XCTAssertEqual(highlights[1].kind, .secondarySelection)
    }

    func testSecondaryCursorHighlightsClipsOutsideVisibleRect() {
        let controller = EditorOverlayController()
        let textView = makeTextView()

        let highlights = controller.secondaryCursorHighlights(
            selections: [
                MultiCursorSelection(location: 0, length: 0),
                MultiCursorSelection(location: 4, length: 3),
            ],
            textView: textView,
            visibleRect: CGRect(x: 0, y: 100_000, width: 10, height: 10)
        )
        XCTAssertTrue(highlights.isEmpty)
    }
}
#endif
