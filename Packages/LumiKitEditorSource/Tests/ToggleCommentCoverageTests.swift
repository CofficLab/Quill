import AppKit
import EditorLanguageRuntime
import EditorTextView
import XCTest
@testable import EditorSource

/// Coverage for `TextViewController.handleCommandSlash` and the comment cache it builds.
///
/// All of this is text manipulation on an offscreen, loaded controller — no window, no drawing.
///
/// Note: a document ending in a newline has a trailing empty line, so multi-line selections stop one character
/// before the end of the document to keep the assertions on the content lines only.
@MainActor
final class ToggleCommentCoverageTests: XCTestCase {
    private func makeController(
        text: String,
        language: EditorLanguageContext = EditorCoverageSupport.slashCommentLanguage
    ) -> TextViewController {
        EditorCoverageSupport.makeLoadedController(text: text, language: language)
    }

    /// Selects from the start of the document up to (but not including) the trailing newline.
    private func selectContentLines(_ controller: TextViewController, text: String) {
        EditorCoverageSupport.select(
            controller,
            NSRange(location: 0, length: max(0, text.utf16.count - 1))
        )
    }

    // MARK: - Guard paths

    func testCursorOutsideTheDocumentIsIgnored() {
        let controller = makeController(text: "let a = 1\n")
        controller.cursorPositions = [CursorPosition(range: NSRange(location: 9_999, length: 0))]

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "let a = 1\n")
    }

    func testLanguageWithoutAnyCommentSupportIsIgnored() {
        let controller = makeController(text: "let a = 1\n", language: .plainText)
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "let a = 1\n")
    }

    // MARK: - Single line

    func testSingleLineInsert() {
        let controller = makeController(text: "alpha\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "//alpha\n")
    }

    func testSingleLineRemoval() {
        let controller = makeController(text: "//alpha\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "alpha\n")
    }

    func testEmptyLineReceivesAComment() {
        let controller = makeController(text: "\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "//\n")
    }

    // MARK: - End line recheck

    /// The first line is already commented, so `shouldInsertCommentChars` is re-evaluated against the end line.
    func testEndLineRecheckWhenTheFirstLineIsAlreadyCommented() {
        let text = "//alpha\nbeta\n"
        let controller = makeController(text: text)
        selectContentLines(controller, text: text)

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "////alpha\n//beta\n")
    }

    /// When every selected line already starts with a comment, the comments are removed.
    func testFullyCommentedSelectionIsUncommented() {
        let text = "//alpha\n//beta\n"
        let controller = makeController(text: text)
        selectContentLines(controller, text: text)

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "alpha\nbeta\n")
    }

    // MARK: - Intermediate lines

    /// Covers the intermediate-line loop while comments are being inserted.
    func testIntermediateLinesAreCommented() {
        let text = "alpha\nbeta\ngamma\n"
        let controller = makeController(text: text)
        selectContentLines(controller, text: text)

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "//alpha\n//beta\n//gamma\n")
    }

    /// Covers the intermediate-line loop while comments are being removed, which also caches every line's content.
    func testIntermediateLinesAreUncommented() {
        let text = "//alpha\n//beta\n//gamma\n"
        let controller = makeController(text: text)
        selectContentLines(controller, text: text)

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "alpha\nbeta\ngamma\n")
    }

    /// With a block-comment language the intermediate line content is always cached.
    func testBlockCommentAcrossThreeLinesCachesIntermediateContent() {
        let text = "alpha\nbeta\ngamma\n"
        let controller = makeController(text: text, language: EditorCoverageSupport.blockCommentLanguage)
        selectContentLines(controller, text: text)

        controller.handleCommandSlash()

        let result = controller.textView.string
        XCTAssertTrue(result.hasPrefix("/*"), "Got: \(result)")
        XCTAssertTrue(result.contains("beta"), "Got: \(result)")
        XCTAssertTrue(result.contains("*/"), "Got: \(result)")
    }

    // MARK: - Block comments

    func testBlockCommentWrapsTheSelectedLines() {
        let text = "alpha\nbeta\n"
        let controller = makeController(text: text, language: EditorCoverageSupport.blockCommentLanguage)
        selectContentLines(controller, text: text)

        controller.handleCommandSlash()

        let result = controller.textView.string
        XCTAssertTrue(result.hasPrefix("/*"), "Got: \(result)")
        XCTAssertTrue(result.contains("*/"), "Got: \(result)")
        XCTAssertTrue(result.contains("alpha"))
        XCTAssertTrue(result.contains("beta"))
    }

    // MARK: - Selection placement

    func testSelectionStartsOnTheSecondLine() {
        let controller = makeController(text: "alpha\nbeta\ngamma\n")
        EditorCoverageSupport.select(controller, NSRange(location: 6, length: 10))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "alpha\n//beta\n//gamma\n")
    }

    func testSelectionEndingAtTheEndOfTheFirstLineIncludesTheSecondLine() {
        let controller = makeController(text: "alpha\nbeta\n")
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 10))

        controller.handleCommandSlash()

        XCTAssertEqual(controller.textView.string, "//alpha\n//beta\n")
    }
}
