import AppKit
import EditorLanguageRuntime
import EditorTextView
import SwiftUI
import XCTest
@testable import EditorSource

/// Coverage for ``JumpToDefinitionModel`` and ``JumpToDefinitionLink``.
///
/// Paths that would beep (`NSSound.beep()`), show a `BezelNotification` window, or open the suggestion popover are
/// deliberately avoided so no window or sound is created during the test run.
@MainActor
final class JumpToDefinitionCoverageTests: XCTestCase {
    @MainActor
    private final class MockDelegate: JumpToDefinitionDelegate {
        var links: [JumpToDefinitionLink]?
        private(set) var queriedRanges: [NSRange] = []
        private(set) var openedLinks: [JumpToDefinitionLink] = []

        func queryLinks(forRange range: NSRange, textView: TextViewController) async -> [JumpToDefinitionLink]? {
            queriedRanges.append(range)
            return links
        }

        func openLink(link: JumpToDefinitionLink) {
            openedLinks.append(link)
        }
    }

    private struct PlainEntry: CodeSuggestionEntry {
        var label: String { "plain" }
        var detail: String? { nil }
        var documentation: String? { nil }
        var pathComponents: [String]? { nil }
        var targetPosition: CursorPosition? { nil }
        var sourcePreview: String? { nil }
        var image: Image { Image(systemName: "circle") }
        var imageColor: Color { .gray }
        var deprecated: Bool { false }
    }

    private func makeLink(url: URL?, range: NSRange) -> JumpToDefinitionLink {
        JumpToDefinitionLink(
            url: url,
            targetRange: CursorPosition(range: range),
            typeName: "Symbol",
            sourcePreview: "let symbol = 1",
            documentation: "docs"
        )
    }

    private func makeModel(
        text: String = "let alpha = 1\nlet beta = 2\n",
        delegate: JumpToDefinitionDelegate?,
        client: TreeSitterClient? = nil
    ) -> (JumpToDefinitionModel, TextViewController) {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let model = JumpToDefinitionModel(controller: controller, treeSitterClient: client, delegate: delegate)
        return (model, controller)
    }

    /// Lets main-actor `Task`s created by the model finish before asserting.
    private func settle() {
        for _ in 0..<4 {
            let expectation = expectation(description: "settle")
            DispatchQueue.main.async { expectation.fulfill() }
            wait(for: [expectation], timeout: 2.0)
        }
    }

    // MARK: - JumpToDefinitionLink

    func testLinkComputedPropertiesForLocalLink() {
        let link = makeLink(url: nil, range: NSRange(location: 4, length: 5))

        XCTAssertEqual(link.id, "\(CursorPosition(range: NSRange(location: 4, length: 5)))")
        XCTAssertEqual(link.targetPosition, link.targetRange)
        XCTAssertNil(link.detail)
        XCTAssertEqual(link.pathComponents, [])
        XCTAssertFalse(link.deprecated)
        XCTAssertEqual(link.label, "Symbol")
        XCTAssertEqual(link.documentation, "docs")
        XCTAssertEqual(link.sourcePreview, "let symbol = 1")
    }

    func testLinkComputedPropertiesForRemoteLink() {
        let url = URL(fileURLWithPath: "/tmp/sources/Other.swift")
        let link = makeLink(url: url, range: NSRange(location: 0, length: 1))

        XCTAssertEqual(link.id, url.absoluteString)
        XCTAssertEqual(link.detail, "Other.swift")
        XCTAssertEqual(link.pathComponents, ["", "tmp", "sources", "Other.swift"])
    }

    func testModelEmphasisIdentifier() {
        XCTAssertEqual(JumpToDefinitionModel.emphasisId, "jumpToDefinition")
    }

    // MARK: - Hover

    func testMouseHoverWithoutDelegateCancelsHover() {
        let (model, _) = makeModel(delegate: nil)

        model.mouseHovered(windowCoordinates: CGPoint(x: 10, y: 10))

        XCTAssertNil(model.hoveredRange)
    }

    func testMouseHoverWithOutOfBoundsCoordinatesCancelsHover() {
        let delegate = MockDelegate()
        let (model, _) = makeModel(delegate: delegate)

        model.mouseHovered(windowCoordinates: CGPoint(x: -100_000, y: -100_000))

        XCTAssertNil(model.hoveredRange)
    }

    func testMouseHoverWithoutTreeSitterClientLeavesHoveredRangeNil() {
        let delegate = MockDelegate()
        let (model, _) = makeModel(delegate: delegate)

        model.mouseHovered(windowCoordinates: CGPoint(x: 10, y: 10))
        settle()

        XCTAssertNil(model.hoveredRange)
    }

    func testMouseHoverWithTreeSitterClientButNoGrammarLeavesHoveredRangeNil() {
        let delegate = MockDelegate()
        let textView = TextView(
            string: "let alpha = 1\n",
            font: EditorCoverageSupport.font,
            wrapLines: false
        )
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.setUp(textView: textView, codeLanguage: .plainText)

        let (model, _) = makeModel(delegate: delegate, client: client)

        model.mouseHovered(windowCoordinates: CGPoint(x: 10, y: 10))
        settle()

        XCTAssertNil(model.hoveredRange)
    }

    func testCancelHoverIsIdempotent() {
        let (model, controller) = makeModel(delegate: MockDelegate())

        model.cancelHover()
        model.cancelHover()

        XCTAssertNil(model.hoveredRange)
        XCTAssertNotNil(controller.textView)
    }

    // MARK: - performJump

    func testPerformJumpWithSingleLocalLinkSelectsTargetRange() {
        let delegate = MockDelegate()
        delegate.links = [makeLink(url: nil, range: NSRange(location: 4, length: 5))]
        let (model, controller) = makeModel(delegate: delegate)

        model.performJump(at: NSRange(location: 0, length: 3))
        settle()

        XCTAssertEqual(delegate.queriedRanges, [NSRange(location: 0, length: 3)])
        XCTAssertTrue(delegate.openedLinks.isEmpty)
        XCTAssertEqual(controller.textView.selectionManager.textSelections.first?.range, NSRange(location: 4, length: 5))
    }

    func testPerformJumpWithSingleRemoteLinkOpensIt() {
        let delegate = MockDelegate()
        let link = makeLink(url: URL(fileURLWithPath: "/tmp/Other.swift"), range: NSRange(location: 0, length: 1))
        delegate.links = [link]
        let (model, _) = makeModel(delegate: delegate)

        model.performJump(at: NSRange(location: 0, length: 3))
        settle()

        XCTAssertEqual(delegate.openedLinks.count, 1)
        XCTAssertEqual(delegate.openedLinks.first?.id, link.id)
    }

    func testPerformJumpCancelsAPreviousJumpRequest() {
        let delegate = MockDelegate()
        delegate.links = [makeLink(url: nil, range: NSRange(location: 0, length: 1))]
        let (model, _) = makeModel(delegate: delegate)

        model.performJump(at: NSRange(location: 0, length: 3))
        model.performJump(at: NSRange(location: 4, length: 4))
        settle()

        XCTAssertEqual(delegate.queriedRanges.count, 2)
    }

    // MARK: - CodeSuggestionDelegate conformance

    func testCompletionSuggestionsRequestedWithoutLinksReturnsNil() async {
        let (model, controller) = makeModel(delegate: MockDelegate())

        let result = await model.completionSuggestionsRequested(
            textView: controller,
            cursorPosition: CursorPosition(range: NSRange(location: 0, length: 0))
        )

        XCTAssertNil(result)
    }

    func testCompletionOnCursorMoveAlwaysReturnsNil() {
        let (model, controller) = makeModel(delegate: MockDelegate())

        let result = model.completionOnCursorMove(
            textView: controller,
            cursorPosition: CursorPosition(range: NSRange(location: 0, length: 0))
        )

        XCTAssertNil(result)
    }

    func testCompletionWindowApplyCompletionIgnoresForeignEntries() {
        let delegate = MockDelegate()
        let (model, controller) = makeModel(delegate: delegate)

        model.completionWindowApplyCompletion(
            item: PlainEntry(),
            textView: controller,
            cursorPosition: nil
        )

        XCTAssertTrue(delegate.openedLinks.isEmpty)
        XCTAssertTrue(controller.textView.selectionManager.textSelections.isEmpty)
    }

    func testCompletionWindowApplyCompletionOpensRemoteLinks() {
        let delegate = MockDelegate()
        let (model, controller) = makeModel(delegate: delegate)
        let link = makeLink(url: URL(fileURLWithPath: "/tmp/Other.swift"), range: NSRange(location: 0, length: 1))

        model.completionWindowApplyCompletion(item: link, textView: controller, cursorPosition: nil)

        XCTAssertEqual(delegate.openedLinks.count, 1)
        XCTAssertEqual(delegate.openedLinks.first?.id, link.id)
    }

    func testCompletionWindowApplyCompletionSelectsLocalLinks() {
        let delegate = MockDelegate()
        let (model, controller) = makeModel(delegate: delegate)
        let link = makeLink(url: nil, range: NSRange(location: 4, length: 5))

        model.completionWindowApplyCompletion(item: link, textView: controller, cursorPosition: nil)

        XCTAssertTrue(delegate.openedLinks.isEmpty)
        XCTAssertEqual(controller.textView.selectionManager.textSelections.first?.range, NSRange(location: 4, length: 5))
    }

    func testCompletionWindowApplyCompletionWithUnresolvableTargetDoesNothing() {
        let delegate = MockDelegate()
        let (model, controller) = makeModel(delegate: delegate)
        // The target line/column does not exist in the document, so `resolveCursorPosition` returns nil.
        let link = makeLink(url: nil, range: NSRange(location: 9_999, length: 5))

        model.completionWindowApplyCompletion(item: link, textView: controller, cursorPosition: nil)

        XCTAssertTrue(delegate.openedLinks.isEmpty)
        XCTAssertTrue(controller.textView.selectionManager.textSelections.isEmpty)
    }
}
