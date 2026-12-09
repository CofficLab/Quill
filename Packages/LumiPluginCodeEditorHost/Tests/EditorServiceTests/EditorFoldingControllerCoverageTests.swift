#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import EditorTextView
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

@MainActor
final class EditorFoldingControllerCoverageTests: XCTestCase {
    private let fixture = """
    func outer() {
        if condition {
            body()
        }
    }

    func sibling() {
        other()
    }
    """

    private func makeController(content: String? = nil) -> TextViewController {
        let controller = TextViewController(
            string: content ?? fixture,
            language: JumpToDefinitionTestSupport.swiftLanguage(),
            configuration: JumpToDefinitionTestSupport.makeConfiguration(),
            cursorPositions: [],
            highlightProviders: []
        )
        controller.loadView()
        return controller
    }

    private func makeRange(
        _ start: Int,
        _ end: Int,
        kind: FoldingRangeKind? = nil
    ) -> FoldingRangeItem {
        FoldingRangeItem(
            startLine: start,
            endLine: end,
            startCharacter: nil,
            kind: kind,
            collapsedText: nil
        )
    }

    private var lineTable: LineOffsetTable {
        LineOffsetTable(content: fixture)
    }

    // MARK: - annotate

    func testAnnotateComputesNestingDepth() {
        let controller = makeController()
        let outer = makeRange(0, 4)
        let inner = makeRange(1, 3)
        let sibling = makeRange(6, 8)

        let candidates = EditorFoldingController.annotate(
            ranges: [inner, sibling, outer],
            textView: controller.textView,
            lineTable: lineTable
        )

        XCTAssertEqual(candidates.map(\.range.startLine), [0, 1, 6])
        XCTAssertEqual(candidates.map(\.depth), [1, 2, 1])
        XCTAssertTrue(candidates.allSatisfy { !$0.isCollapsed })
    }

    func testAnnotateSortsSameStartLineByDescendingEndLine() {
        let controller = makeController()
        let wide = makeRange(2, 10)
        let narrow = makeRange(2, 5)

        let candidates = EditorFoldingController.annotate(
            ranges: [narrow, wide],
            textView: controller.textView,
            lineTable: lineTable
        )

        XCTAssertEqual(candidates.map(\.range.endLine), [10, 5])
        XCTAssertEqual(candidates.map(\.depth), [1, 2])
    }

    func testAnnotateReturnsEmptyForEmptyInput() {
        let controller = makeController()

        XCTAssertTrue(
            EditorFoldingController.annotate(
                ranges: [],
                textView: controller.textView,
                lineTable: lineTable
            ).isEmpty
        )
    }

    // MARK: - isCollapsed

    func testIsCollapsedIsFalseWithoutFoldAttachments() {
        let controller = makeController()

        XCTAssertFalse(
            EditorFoldingController.isCollapsed(
                range: makeRange(0, 4),
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    func testIsCollapsedIsFalseWhenStartLineIsOutsideDocument() {
        let controller = makeController()

        XCTAssertFalse(
            EditorFoldingController.isCollapsed(
                range: makeRange(9_000, 9_100),
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    func testIsCollapsedClampsProbeRangeToDocumentEnd() {
        let controller = makeController()
        let shortTable = LineOffsetTable(content: "a\nb\n")

        // endLine + 1 is past the table, so the probe falls back to totalUTF16Length.
        XCTAssertFalse(
            EditorFoldingController.isCollapsed(
                range: makeRange(0, 50),
                textView: controller.textView,
                lineTable: shortTable
            )
        )
    }

    // MARK: - captureState / restore

    func testCaptureStateProducesEmptyStateWithoutCollapsedRanges() {
        let controller = makeController()

        let state = EditorFoldingController.captureState(
            textView: controller.textView,
            ranges: [makeRange(0, 4), makeRange(1, 3)],
            lineTable: lineTable
        )

        XCTAssertTrue(state.collapsedRanges.isEmpty)
        XCTAssertTrue(state.isEmpty)
    }

    func testRestoreReturnsTrueForEmptyState() {
        let controller = makeController()

        XCTAssertTrue(
            EditorFoldingController.restore(
                EditorFoldingState(),
                textView: controller.textView,
                ranges: [makeRange(0, 4)],
                lineTable: lineTable
            )
        )
    }

    func testRestoreReportsFailureWhenNothingCanBeToggled() {
        let controller = makeController()
        let state = EditorFoldingState(collapsedRanges: [
            EditorFoldingState.CollapsedRange(startLine: 0, endLine: 4, kind: nil)
        ])

        // Without a ribbon window `toggle` fails, and the target is still not collapsed.
        XCTAssertFalse(
            EditorFoldingController.restore(
                state,
                textView: controller.textView,
                ranges: [makeRange(0, 4)],
                lineTable: lineTable
            )
        )
    }

    func testRestoreIgnoresRangesThatDoNotMatchState() {
        let controller = makeController()
        let state = EditorFoldingState(collapsedRanges: [
            EditorFoldingState.CollapsedRange(startLine: 40, endLine: 44, kind: .comment)
        ])

        // No range matches the stored collapsed range, so nothing is toggled and the
        // `allSatisfy` fallback (over an empty target list) reports success.
        XCTAssertTrue(
            EditorFoldingController.restore(
                state,
                textView: controller.textView,
                ranges: [makeRange(0, 4)],
                lineTable: lineTable
            )
        )
    }

    // MARK: - currentFoldCandidate

    func testCurrentFoldCandidatePrefersSmallestHiddenLineCount() {
        let controller = makeController()
        let ranges = [makeRange(0, 4), makeRange(1, 3)]

        let candidate = EditorFoldingController.currentFoldCandidate(
            cursorLine: 3,
            ranges: ranges,
            textView: controller.textView,
            lineTable: lineTable
        )

        XCTAssertEqual(candidate?.range.startLine, 1)
        XCTAssertEqual(candidate?.range.endLine, 3)
        XCTAssertEqual(candidate?.depth, 2)
        XCTAssertEqual(candidate?.isCollapsed, false)
    }

    func testCurrentFoldCandidatePrefersDeeperRangeWhenHiddenLineCountMatches() {
        let controller = makeController()
        let ranges = [makeRange(1, 4), makeRange(1, 4)]

        let candidate = EditorFoldingController.currentFoldCandidate(
            cursorLine: 2,
            ranges: ranges,
            textView: controller.textView,
            lineTable: lineTable
        )

        XCTAssertEqual(candidate?.depth, 2)
    }

    func testCurrentFoldCandidateReturnsNilOutsideAnyRange() {
        let controller = makeController()

        XCTAssertNil(
            EditorFoldingController.currentFoldCandidate(
                cursorLine: 40,
                ranges: [makeRange(0, 4)],
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    func testCurrentFoldCandidateClampsCursorLineToZero() {
        let controller = makeController()

        let candidate = EditorFoldingController.currentFoldCandidate(
            cursorLine: -5,
            ranges: [makeRange(0, 4)],
            textView: controller.textView,
            lineTable: lineTable
        )

        XCTAssertEqual(candidate?.range.startLine, 0)
    }

    // MARK: - collapse / expand

    func testCollapseAndExpandCurrentFailWithoutCollapsibleCandidate() {
        let controller = makeController()
        let ranges = [makeRange(0, 4), makeRange(1, 3)]

        XCTAssertFalse(
            EditorFoldingController.collapseCurrent(
                cursorLine: 2,
                ranges: ranges,
                textView: controller.textView,
                lineTable: lineTable
            )
        )
        XCTAssertFalse(
            EditorFoldingController.expandCurrent(
                cursorLine: 2,
                ranges: ranges,
                textView: controller.textView,
                lineTable: lineTable
            )
        )
        XCTAssertFalse(
            EditorFoldingController.collapseCurrent(
                cursorLine: 999,
                ranges: ranges,
                textView: controller.textView,
                lineTable: lineTable
            )
        )
        XCTAssertFalse(
            EditorFoldingController.expandCurrent(
                cursorLine: 999,
                ranges: ranges,
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    func testCollapseAllAndExpandAllReportNoChangeWithoutRibbonWindow() {
        let controller = makeController()
        let ranges = [makeRange(0, 4), makeRange(1, 3)]

        XCTAssertFalse(
            EditorFoldingController.collapseAll(
                ranges: ranges,
                textView: controller.textView,
                lineTable: lineTable
            )
        )
        XCTAssertFalse(
            EditorFoldingController.expandAll(
                ranges: ranges,
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    func testCollapseToLevelRejectsNonPositiveLevels() {
        let controller = makeController()

        XCTAssertFalse(
            EditorFoldingController.collapseToLevel(
                0,
                ranges: [makeRange(0, 4)],
                textView: controller.textView,
                lineTable: lineTable
            )
        )
        XCTAssertFalse(
            EditorFoldingController.collapseToLevel(
                -3,
                ranges: [makeRange(0, 4)],
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    func testCollapseToLevelTogglesOnlyShallowRanges() {
        let controller = makeController()

        // Depth-1 range is targeted for collapsing, depth-2 range is not collapsed already.
        XCTAssertFalse(
            EditorFoldingController.collapseToLevel(
                1,
                ranges: [makeRange(0, 4), makeRange(1, 3)],
                textView: controller.textView,
                lineTable: lineTable
            )
        )
    }

    // MARK: - toggle

    func testToggleFailsWithoutEnclosingScrollView() {
        let controller = makeController()
        let textView: TextView = controller.textView
        textView.removeFromSuperview()

        XCTAssertNil(textView.enclosingScrollView)
        XCTAssertFalse(
            EditorFoldingController.toggle(range: makeRange(0, 4), textView: textView)
        )
    }

    func testToggleFailsWithoutWindow() {
        let controller = makeController()

        // The controller's view hierarchy is loaded but never installed in a window.
        XCTAssertFalse(
            EditorFoldingController.toggle(range: makeRange(0, 4), textView: controller.textView)
        )
    }
}
#endif
