import AppKit
import TextFormation
import TextStory
import XCTest
@testable import EditorSource

/// Coverage for the text-formation filters owned by this package.
@MainActor
final class FiltersCoverageTests: XCTestCase {
    /// Wraps an `NSTextStorage` in a `TextInterface` with a fixed, deterministic selection.
    private func makeInterface(_ string: String) -> (TextInterfaceAdapter, NSTextStorage) {
        let storage = NSTextStorage(string: string)
        let interface = TextInterfaceAdapter(
            getSelection: { NSRange(location: 0, length: 0) },
            setSelection: { _ in },
            storage: storage
        )
        return (interface, storage)
    }

    // MARK: - DeleteWhitespaceFilter

    func testDeleteWhitespaceRemovesWholeIndentColumn() {
        let (interface, storage) = makeInterface("        hello")
        let filter = DeleteWhitespaceFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "", range: NSRange(location: 7, length: 1), limit: storage.length)

        let action = filter.processMutation(mutation, in: interface, with: .none)

        XCTAssertEqual(action, .discard)
        XCTAssertEqual(storage.string, "    hello")
    }

    func testDeleteWhitespaceRemovesPartialColumn() {
        let (interface, storage) = makeInterface("      hello")
        let filter = DeleteWhitespaceFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "", range: NSRange(location: 5, length: 1), limit: storage.length)

        let action = filter.processMutation(mutation, in: interface, with: .none)

        XCTAssertEqual(action, .discard)
        XCTAssertEqual(storage.string, "    hello")
    }

    func testDeleteWhitespaceIgnoresTabIndentOption() {
        let (interface, storage) = makeInterface("    hello")
        let filter = DeleteWhitespaceFilter(indentOption: .tab)
        let mutation = TextMutation(string: "", range: NSRange(location: 3, length: 1), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "    hello")
    }

    func testDeleteWhitespaceIgnoresInsertions() {
        let (interface, storage) = makeInterface("    hello")
        let filter = DeleteWhitespaceFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "x", range: NSRange(location: 2, length: 0), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "    hello")
    }

    func testDeleteWhitespaceIgnoresMultiCharacterDeletes() {
        let (interface, storage) = makeInterface("    hello")
        let filter = DeleteWhitespaceFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "", range: NSRange(location: 1, length: 3), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "    hello")
    }

    func testDeleteWhitespaceIgnoresDeletesOutsideLeadingWhitespace() {
        let (interface, storage) = makeInterface("    hello")
        let filter = DeleteWhitespaceFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "", range: NSRange(location: 5, length: 1), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "    hello")
    }

    func testDeleteWhitespaceOnSecondLine() {
        let (interface, storage) = makeInterface("a\n        b")
        let filter = DeleteWhitespaceFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "", range: NSRange(location: 9, length: 1), limit: storage.length)

        let action = filter.processMutation(mutation, in: interface, with: .none)

        XCTAssertEqual(action, .discard)
        XCTAssertEqual(storage.string, "a\n    b")
    }

    // MARK: - TabReplacementFilter

    func testTabReplacementInsertsSpaces() {
        let (interface, storage) = makeInterface("ab")
        let filter = TabReplacementFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "\t", range: NSRange(location: 1, length: 0), limit: storage.length)

        let action = filter.processMutation(mutation, in: interface, with: .none)

        XCTAssertEqual(action, .discard)
        XCTAssertEqual(storage.string, "a    b")
    }

    func testTabReplacementInsertsTwoSpaces() {
        let (interface, storage) = makeInterface("")
        let filter = TabReplacementFilter(indentOption: .spaces(count: 2))
        let mutation = TextMutation(string: "\t", range: NSRange(location: 0, length: 0), limit: 0)

        let action = filter.processMutation(mutation, in: interface, with: .none)

        XCTAssertEqual(action, .discard)
        XCTAssertEqual(storage.string, "  ")
    }

    func testTabReplacementIgnoredForTabIndentOption() {
        let (interface, storage) = makeInterface("ab")
        let filter = TabReplacementFilter(indentOption: .tab)
        let mutation = TextMutation(string: "\t", range: NSRange(location: 1, length: 0), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "ab")
    }

    func testTabReplacementIgnoredForOtherStrings() {
        let (interface, storage) = makeInterface("ab")
        let filter = TabReplacementFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "x", range: NSRange(location: 1, length: 0), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "ab")
    }

    func testTabReplacementIgnoredForDeletions() {
        let (interface, storage) = makeInterface("ab")
        let filter = TabReplacementFilter(indentOption: .spaces(count: 4))
        let mutation = TextMutation(string: "\t", range: NSRange(location: 0, length: 2), limit: storage.length)

        XCTAssertEqual(filter.processMutation(mutation, in: interface, with: .none), .none)
        XCTAssertEqual(storage.string, "ab")
    }

    // MARK: - Filter protocol conveniences

    func testShouldProcessMutationConvenience() {
        let (interface, storage) = makeInterface("ab")
        let filter = TabReplacementFilter(indentOption: .spaces(count: 4))

        XCTAssertFalse(
            filter.shouldProcessMutation(
                TextMutation(string: "\t", range: NSRange(location: 1, length: 0), limit: storage.length),
                in: interface,
                with: .none
            )
        )

        let (otherInterface, otherStorage) = makeInterface("ab")
        XCTAssertTrue(
            filter.shouldProcessMutation(
                TextMutation(string: "x", range: NSRange(location: 1, length: 0), limit: otherStorage.length),
                in: otherInterface,
                with: .none
            )
        )
    }
}
