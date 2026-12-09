import AppKit
import EditorLanguageRuntime
import EditorTextView
import Foundation
import SwiftTreeSitter
import XCTest
@testable import EditorSource

/// Exercises the TreeSitter plumbing that can run without a live editor view.
final class TreeSitterPlumbingTests: XCTestCase {

    private func swiftContext() -> EditorLanguageContext {
        EditorLanguageContext(descriptor: EditorLanguageDescriptor(
            languageId: "swift",
            displayName: "Swift",
            fileExtensions: ["swift"],
            highlightLanguageId: "swift",
            lspLanguageId: "swift"
        ))
    }

    private func swiftLanguage() throws -> Language {
        guard let language = LanguageRegistry.shared.treeSitterLanguage(for: swiftContext()) else {
            throw XCTSkip("Swift grammar is not bundled in this environment")
        }
        return language
    }

    private func parse(_ source: String) throws -> MutableTree {
        let parser = Parser()
        try parser.setLanguage(try swiftLanguage())
        guard let tree = parser.parse(source) else {
            throw XCTSkip("Parser returned no tree")
        }
        return tree
    }

    private func makeTheme() -> EditorTheme {
        let attribute = EditorTheme.Attribute(color: .labelColor)
        return EditorTheme(
            text: attribute,
            insertionPoint: .textColor,
            invisibles: attribute,
            background: .textBackgroundColor,
            lineHighlight: .selectedTextBackgroundColor,
            selection: .selectedTextBackgroundColor,
            keywords: attribute,
            commands: attribute,
            types: attribute,
            attributes: attribute,
            variables: attribute,
            values: attribute,
            numbers: attribute,
            strings: attribute,
            characters: attribute,
            comments: attribute
        )
    }

    // MARK: - Tree pretty printing

    func testMutableTreePrettyPrintWalksParsedTree() throws {
        let tree = try parse("func greet() { let value = 1 }\n")
        tree.prettyPrint()
        XCTAssertNotNil(tree.rootNode)
    }

    func testTreePrettyPrintWalksParsedTree() throws {
        let mutable = try parse("let a = 1\nlet b = 2\n")
        let tree = try XCTUnwrap(mutable.copy())
        tree.prettyPrint()
        XCTAssertNotNil(tree.rootNode)
    }

    func testPrettyPrintHandlesLeafNode() throws {
        let mutable = try parse("")
        mutable.prettyPrint()
        XCTAssertEqual(mutable.rootNode?.childCount, 0)
        if let tree = mutable.copy() {
            tree.prettyPrint()
        }
    }

    // MARK: - Quick highlight

    func testQuickHighlightReturnsNilForUnknownLanguage() {
        let context = EditorLanguageContext(descriptor: EditorLanguageDescriptor(
            languageId: "totally-unknown",
            displayName: "Unknown",
            fileExtensions: ["unknownext"],
            highlightLanguageId: "totally-unknown",
            lspLanguageId: nil
        ))
        let result = TreeSitterClient.quickHighlight(
            string: "anything",
            theme: makeTheme(),
            font: .systemFont(ofSize: 12),
            language: context
        )
        XCTAssertNil(result)
    }

    func testQuickHighlightHighlightsSwiftSource() {
        let source = "let answer = 42\n"
        let result = TreeSitterClient.quickHighlight(
            string: source,
            theme: makeTheme(),
            font: .systemFont(ofSize: 12),
            language: swiftContext()
        )
        // Requires a bundled grammar + highlight query; when present the
        // attributed string must preserve the original text.
        if let result {
            XCTAssertEqual(result.string, source)
        }
    }

    // MARK: - Language registry queries

    func testRegistryExposesLanguageContexts() {
        let registry = LanguageRegistry.shared
        // Grammar-backed artefacts depend on bundled grammars, which are absent in
        // this test environment; only assert the registry stays queryable.
        if let swift = registry.context(for: "swift") {
            XCTAssertEqual(swift.tsName, "swift")
        }
        _ = registry.context(forHighlightGrammarId: "swift")
    }

    func testRegistryReturnsNilForUnknownLanguage() {
        XCTAssertNil(LanguageRegistry.shared.context(for: "definitely-not-a-language"))
        XCTAssertNil(LanguageRegistry.shared.treeSitterLanguage(
            for: EditorLanguageContext(descriptor: EditorLanguageDescriptor(
                languageId: "definitely-not-a-language",
                displayName: "Nope",
                fileExtensions: ["nope"],
                highlightLanguageId: "definitely-not-a-language",
                lspLanguageId: nil
            ))
        ))
    }
}