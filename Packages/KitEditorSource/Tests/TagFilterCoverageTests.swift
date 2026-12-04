import AppKit
import EditorLanguageRuntime
import EditorTextView
import TextFormation
import TextStory
import XCTest
@testable import EditorSource

/// Coverage for ``TagFilter``.
///
/// The tag filter needs a parsed tree-sitter tree to find tag pairs. No grammar providers are registered in the
/// test process, so every mutation resolves to "no tag pair found" and the filter returns `.none`. These tests
/// cover the guard chain and the public entry points that are reachable in that configuration.
@MainActor
final class TagFilterCoverageTests: XCTestCase {
    private func makeInterface(_ string: String) -> (TextInterfaceAdapter, NSTextStorage) {
        let storage = NSTextStorage(string: string)
        let interface = TextInterfaceAdapter(
            getSelection: { NSRange(location: 0, length: 0) },
            setSelection: { _ in },
            storage: storage
        )
        return (interface, storage)
    }

    private func makeFilter(
        language: EditorLanguageContext = .plainText,
        indentOption: IndentOption = .spaces(count: 4),
        lineEnding: LineEnding = .lineFeed,
        client: TreeSitterClient? = nil
    ) -> TagFilter {
        TagFilter(
            language: language,
            indentOption: indentOption,
            lineEnding: lineEnding,
            treeSitterClient: client ?? TreeSitterClient()
        )
    }

    // MARK: - Static data

    func testVoidTagsContainsTheDocumentedElements() {
        let expected: Set<String> = [
            "area", "base", "br", "col", "embed", "hr", "img",
            "input", "link", "meta", "param", "source", "track", "wbr"
        ]

        XCTAssertEqual(TagFilter.voidTags, expected)
    }

    func testShouldProcessTagsOnlyMatchesMarkupGrammars() {
        XCTAssertTrue("html".shouldProcessTags())
        XCTAssertTrue("javascript".shouldProcessTags())
        XCTAssertTrue("typescript".shouldProcessTags())
        XCTAssertTrue("jsx".shouldProcessTags())
        XCTAssertTrue("tsx".shouldProcessTags())

        XCTAssertFalse("plaintext".shouldProcessTags())
        XCTAssertFalse("swift".shouldProcessTags())
        XCTAssertFalse("HTML".shouldProcessTags())
    }

    // MARK: - processMutation guards

    func testNonPositiveDeltaIsIgnored() {
        let (interface, storage) = makeInterface("<div>")
        let filter = makeFilter()

        let action = filter.processMutation(
            TextMutation(string: "", range: NSRange(location: 5, length: 1), limit: storage.length),
            in: interface,
            with: .none
        )

        XCTAssertEqual(action, .none)
        XCTAssertEqual(storage.string, "<div>")
    }

    func testMutationAtDocumentStartIsIgnored() {
        let (interface, storage) = makeInterface("<div>")
        let filter = makeFilter()

        let action = filter.processMutation(
            TextMutation(string: "x", range: NSRange(location: 0, length: 0), limit: storage.length),
            in: interface,
            with: .none
        )

        XCTAssertEqual(action, .none)
        XCTAssertEqual(storage.string, "<div>")
    }

    func testMutationNotPrecededByClosingAngleBracketIsIgnored() {
        let (interface, storage) = makeInterface("abc")
        let filter = makeFilter()

        let action = filter.processMutation(
            TextMutation(string: "x", range: NSRange(location: 3, length: 0), limit: storage.length),
            in: interface,
            with: .none
        )

        XCTAssertEqual(action, .none)
        XCTAssertEqual(storage.string, "abc")
    }

    func testMutationAfterClosingAngleBracketWithoutTreeSitterStateIsIgnored() {
        let (interface, storage) = makeInterface("<div>")
        let filter = makeFilter()

        let action = filter.processMutation(
            TextMutation(string: "\n", range: NSRange(location: 5, length: 0), limit: storage.length),
            in: interface,
            with: .none
        )

        XCTAssertEqual(action, .none)
        XCTAssertEqual(storage.string, "<div>", "No closing tag must be inserted without a parse tree.")
    }

    func testMutationAfterClosingAngleBracketWithAttachedClientStillFindsNoTags() {
        let textView = TextView(
            string: "<div>",
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            wrapLines: false
        )
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.setUp(textView: textView, codeLanguage: .plainText)

        let (interface, storage) = makeInterface("<div>")
        let filter = makeFilter(client: client)

        let action = filter.processMutation(
            TextMutation(string: "\n", range: NSRange(location: 5, length: 0), limit: storage.length),
            in: interface,
            with: .none
        )

        XCTAssertEqual(action, .none)
        XCTAssertEqual(storage.string, "<div>")
    }

    // MARK: - findTagPairs

    func testFindTagPairsReturnsNilWithoutTreeSitterState() throws {
        let (interface, storage) = makeInterface("<div>")
        let filter = makeFilter()

        let tag = try filter.findTagPairs(
            TextMutation(string: "\n", range: NSRange(location: 5, length: 0), limit: storage.length),
            in: interface
        )

        XCTAssertNil(tag)
    }

    func testFindTagPairsReturnsNilWhenNoNodesExistAtTheLocation() throws {
        let textView = TextView(
            string: "<div>",
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            wrapLines: false
        )
        let client = TreeSitterClient()
        client.forceSyncOperation = true
        client.setUp(textView: textView, codeLanguage: .plainText)

        let (interface, storage) = makeInterface("<div>")
        let filter = makeFilter(client: client)

        let tag = try filter.findTagPairs(
            TextMutation(string: "\n", range: NSRange(location: 5, length: 0), limit: storage.length),
            in: interface
        )

        XCTAssertNil(tag)
    }

    // MARK: - Controller wiring

    func testTagFilterIsNotInstalledForPlainText() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "<div>\n")

        XCTAssertFalse(controller.textFilters.contains { $0 is TagFilter })
    }

    func testTagFilterIsNotInstalledWithoutATreeSitterClient() {
        let controller = EditorCoverageSupport.makeLoadedController(
            text: "<div>\n",
            language: EditorCoverageSupport.slashCommentLanguage
        )

        XCTAssertNil(controller.treeSitterClient)
        XCTAssertFalse(controller.textFilters.contains { $0 is TagFilter })
    }

    func testTagFilterIsInstalledForAnHtmlLikeLanguageWithATreeSitterClient() {
        let language = EditorLanguageContext(
            descriptor: EditorLanguageDescriptor(
                languageId: "html",
                displayName: "HTML",
                fileExtensions: ["html"],
                highlightLanguageId: "html"
            )
        )
        let controller = TextViewController(
            string: "<div>\n",
            language: language,
            configuration: EditorCoverageSupport.makeConfiguration(),
            cursorPositions: [],
            highlightProviders: [TreeSitterClient()],
            foldProvider: nil
        )
        controller.loadView()
        EditorCoverageSupport.layout(controller)

        XCTAssertNotNil(controller.treeSitterClient)
        XCTAssertTrue(controller.textFilters.contains { $0 is TagFilter })
    }
}
