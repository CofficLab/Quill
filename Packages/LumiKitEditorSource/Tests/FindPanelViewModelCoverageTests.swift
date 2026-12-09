import AppKit
import EditorLanguageRuntime
import EditorTextView
import XCTest
@testable import EditorSource

/// Coverage for `FindPanelViewModel` and its `+Find` / `+Move` / `+Replace` / `+Emphasis` extensions.
///
/// A real `TextViewController` is used as the `FindPanelTarget` so the find/replace pipeline exercises the real
/// text view. Cases that would trigger `BezelNotification` / `NSSound.beep()` (wrap-around at the limits and
/// empty match lists) are intentionally avoided so no window or sound is created.
@MainActor
final class FindPanelViewModelCoverageTests: XCTestCase {
    private func makeViewModel(
        text: String,
        cursorLocation: Int = 0
    ) -> (FindPanelViewModel, TextViewController) {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: text,
            cursorPositions: [CursorPosition(range: NSRange(location: cursorLocation, length: 0))]
        )
        return (FindPanelViewModel(target: controller), controller)
    }

    // MARK: - Basic accessors

    func testPanelHeightAndMatchCount() {
        let (viewModel, controller) = makeViewModel(text: "abc")

        XCTAssertEqual(viewModel.panelHeight, 28)
        XCTAssertEqual(viewModel.matchCount, 0)
        XCTAssertTrue(viewModel.matchesEmpty)
        XCTAssertFalse(viewModel.isTargetFirstResponder)
        XCTAssertNil(viewModel.validCurrentFindMatchIndex())
        XCTAssertNotNil(controller.textView)
    }

    func testPanelHeightInReplaceModeWithMockTarget() {
        // `MockFindPanelTarget` has no-op panel callbacks, so switching modes is side-effect free.
        let viewModel = FindPanelViewModel(target: MockFindPanelTarget())

        XCTAssertEqual(viewModel.panelHeight, 28)
        viewModel.mode = .replace
        XCTAssertEqual(viewModel.panelHeight, 54)
        viewModel.mode = .find
        XCTAssertEqual(viewModel.panelHeight, 28)
    }

    // MARK: - Find

    func testFindContainsIsCaseInsensitiveByDefault() {
        let (viewModel, _) = makeViewModel(text: "abc ABC abc")
        viewModel.findText = "abc"

        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 3)
        XCTAssertEqual(viewModel.findMatches[0], NSRange(location: 0, length: 3))
        XCTAssertEqual(viewModel.findMatches[1], NSRange(location: 4, length: 3))
        XCTAssertEqual(viewModel.findMatches[2], NSRange(location: 8, length: 3))
    }

    func testFindRespectsMatchCase() {
        let (viewModel, _) = makeViewModel(text: "abc ABC abc")
        viewModel.findText = "abc"
        viewModel.matchCase = true

        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 2)
    }

    func testFindWithEmptyTextClearsMatches() {
        let (viewModel, _) = makeViewModel(text: "abc")
        viewModel.findText = "abc"
        viewModel.find()
        XCTAssertEqual(viewModel.findMatches.count, 1)

        viewModel.findText = ""
        viewModel.find()
        XCTAssertTrue(viewModel.findMatches.isEmpty)
    }

    func testFindMatchesWord() {
        let (viewModel, _) = makeViewModel(text: "abc abcd abc")
        viewModel.findText = "abc"
        viewModel.findMethod = .matchesWord
        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 2)
    }

    func testFindStartsWith() {
        // `^` only anchors at the start of the document and `\b` does not match inside `xabc`, so the middle
        // line does not produce a match.
        let (viewModel, controller) = makeViewModel(text: "abc\nxabc\nabc")
        viewModel.findText = "abc"
        viewModel.findMethod = .startsWith
        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 2)
        XCTAssertEqual(viewModel.findMatches[0], NSRange(location: 0, length: 3))
        XCTAssertEqual(viewModel.findMatches[1], NSRange(location: 9, length: 3))
        XCTAssertNotNil(controller.textView)
    }

    func testFindEndsWith() {
        let (viewModel, _) = makeViewModel(text: "abc\nabcx\nabc")
        viewModel.findText = "abc"
        viewModel.findMethod = .endsWith
        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 2)
    }

    func testFindRegularExpression() {
        let (viewModel, _) = makeViewModel(text: "a1c a2c abc")
        viewModel.findText = "a[0-9]c"
        viewModel.findMethod = .regularExpression
        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 2)
    }

    func testFindInvalidRegularExpressionClearsState() {
        let (viewModel, _) = makeViewModel(text: "abc")
        viewModel.findText = "["
        viewModel.findMethod = .regularExpression
        viewModel.find()

        XCTAssertTrue(viewModel.findMatches.isEmpty)
        XCTAssertNil(viewModel.currentFindMatchIndex)
    }

    func testFindFiltersOutEmptyMatches() {
        let (viewModel, _) = makeViewModel(text: "abc")
        viewModel.findText = "x*"
        viewModel.findMethod = .regularExpression
        viewModel.find()

        XCTAssertTrue(viewModel.findMatches.allSatisfy { $0.length > 0 })
    }

    func testFindSelectsNearestMatchToCursor() {
        let (viewModel, _) = makeViewModel(text: "aa bb aa bb aa", cursorLocation: 9)
        viewModel.findText = "aa"

        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 3)
        XCTAssertEqual(viewModel.currentFindMatchIndex, 1)
    }

    func testFindSelectsExactMatchWhenCursorIsOnMatch() {
        let (viewModel, _) = makeViewModel(text: "aa bb aa", cursorLocation: 6)
        viewModel.findText = "aa"

        viewModel.find()

        XCTAssertEqual(viewModel.currentFindMatchIndex, 1)
    }

    func testFindMethodChangeTriggersRefind() {
        let (viewModel, _) = makeViewModel(text: "abc abcd")
        viewModel.findText = "abc"
        viewModel.find()
        XCTAssertEqual(viewModel.findMatches.count, 2)

        viewModel.findMethod = .matchesWord
        XCTAssertEqual(viewModel.findMatches.count, 1)
    }

    func testFindAddsEmphasesWhenFocused() {
        let (viewModel, controller) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.isFocused = true

        viewModel.find()

        XCTAssertEqual(viewModel.findMatches.count, 2)
        XCTAssertNotNil(controller.textView.emphasisManager)
    }

    // MARK: - Move

    func testMoveToNextAndPreviousMatch() {
        let (viewModel, _) = makeViewModel(text: "aa bb aa bb aa")
        viewModel.findText = "aa"
        viewModel.find()
        viewModel.currentFindMatchIndex = 0

        viewModel.moveToNextMatch()
        XCTAssertEqual(viewModel.currentFindMatchIndex, 1)

        viewModel.moveToNextMatch()
        XCTAssertEqual(viewModel.currentFindMatchIndex, 2)

        viewModel.moveToPreviousMatch()
        XCTAssertEqual(viewModel.currentFindMatchIndex, 1)
    }

    func testMoveFromNilIndexStartsAtZero() {
        let (viewModel, _) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.find()
        viewModel.currentFindMatchIndex = nil

        viewModel.moveToNextMatch()

        XCTAssertEqual(viewModel.currentFindMatchIndex, 0)
    }

    func testMovePreviousFromMiddle() {
        let (viewModel, _) = makeViewModel(text: "aa bb aa bb aa")
        viewModel.findText = "aa"
        viewModel.find()
        viewModel.currentFindMatchIndex = 2

        viewModel.moveToPreviousMatch()

        XCTAssertEqual(viewModel.currentFindMatchIndex, 1)
    }

    // MARK: - Replace

    func testReplaceCurrentMatch() {
        let (viewModel, controller) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.replaceText = "ccc"
        viewModel.find()
        viewModel.currentFindMatchIndex = 0

        viewModel.replace()

        XCTAssertEqual(controller.textView.string, "ccc bb aa")
        XCTAssertEqual(viewModel.findMatches.count, 1)
        XCTAssertEqual(viewModel.findMatches[0], NSRange(location: 7, length: 2))
    }

    func testReplaceWithoutValidIndexDoesNothing() {
        let (viewModel, controller) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.replaceText = "ccc"
        viewModel.find()
        viewModel.currentFindMatchIndex = nil

        viewModel.replace()

        XCTAssertEqual(controller.textView.string, "aa bb aa")
        XCTAssertEqual(viewModel.findMatches.count, 2)
    }

    func testReplaceAllMatches() {
        let (viewModel, controller) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.replaceText = "x"
        viewModel.find()

        viewModel.replaceAll()

        XCTAssertEqual(controller.textView.string, "x bb x")
        XCTAssertTrue(viewModel.findMatches.isEmpty)
        XCTAssertNil(viewModel.currentFindMatchIndex)
    }

    func testReplaceAllWithoutMatchesDoesNothing() {
        let (viewModel, controller) = makeViewModel(text: "abc")
        viewModel.findText = "zzz"
        viewModel.replaceText = "x"
        viewModel.find()

        viewModel.replaceAll()

        XCTAssertEqual(controller.textView.string, "abc")
    }

    func testReplaceLastMatchClearsIndex() {
        let (viewModel, controller) = makeViewModel(text: "aa")
        viewModel.findText = "aa"
        viewModel.replaceText = "bb"
        viewModel.find()
        viewModel.currentFindMatchIndex = 0

        viewModel.replace()

        XCTAssertEqual(controller.textView.string, "bb")
        XCTAssertTrue(viewModel.findMatches.isEmpty)
        XCTAssertNil(viewModel.currentFindMatchIndex)
    }

    func testReplaceWithoutWrapAroundClampsIndex() {
        let (viewModel, _) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.replaceText = "aa"
        viewModel.wrapAround = false
        viewModel.find()
        viewModel.currentFindMatchIndex = 1

        viewModel.replace()

        XCTAssertEqual(viewModel.findMatches.count, 1)
        XCTAssertEqual(viewModel.currentFindMatchIndex, 0)
    }

    func testUpdateMatchesAfterReplacementGuards() {
        var matches = [NSRange(location: 0, length: 3)]

        FindPanelViewModel.updateMatchesAfterReplacement(
            index: 5,
            replacementLength: 4,
            matches: &matches
        )
        XCTAssertEqual(matches, [NSRange(location: 0, length: 3)])

        FindPanelViewModel.updateMatchesAfterReplacement(
            index: 0,
            replacementLength: -1,
            matches: &matches
        )
        XCTAssertEqual(matches, [NSRange(location: 0, length: 3)])
    }

    // MARK: - Emphasis

    func testAddFlashAndClearMatchEmphases() {
        let (viewModel, controller) = makeViewModel(text: "aa bb aa")
        viewModel.findText = "aa"
        viewModel.find()
        viewModel.currentFindMatchIndex = 0

        viewModel.addMatchEmphases(flashCurrent: true)
        viewModel.flashCurrentMatch()
        viewModel.clearMatchEmphases()

        XCTAssertNotNil(controller.textView.emphasisManager)
        XCTAssertEqual(viewModel.findMatches.count, 2)
    }

    func testFlashCurrentMatchWithoutValidIndexIsSafe() {
        let (viewModel, _) = makeViewModel(text: "aa")
        viewModel.findText = "aa"
        viewModel.find()
        viewModel.currentFindMatchIndex = nil

        viewModel.flashCurrentMatch()

        XCTAssertNil(viewModel.validCurrentFindMatchIndex())
    }

    // MARK: - Notifications

    func testReplaceTextDidChangePostsNotification() {
        let (viewModel, _) = makeViewModel(text: "abc")
        let expectation = expectation(
            forNotification: FindPanelViewModel.Notifications.replaceTextDidChange,
            object: nil
        )

        viewModel.replaceTextDidChange()

        wait(for: [expectation], timeout: 1.0)
    }
}
