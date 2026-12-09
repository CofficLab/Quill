import AppKit
import EditorLanguageRuntime
import EditorTextView
import SwiftTreeSitter
import XCTest
@testable import EditorSource

/// A grammar provider that advertises an injections query but has no tree-sitter language.
///
/// Registering it makes `TreeSitterState.setLanguage` mark the primary layer as injection-capable, which is the only
/// way to reach `TreeSitterState.updateInjectedLayers`'s injection branch without shipping a real grammar.
private final class FakeInjectionGrammarProvider: LanguageGrammarProviding {
    let grammarId: String
    private let injectionURL: URL?

    init(grammarId: String, injectionURL: URL?) {
        self.grammarId = grammarId
        self.injectionURL = injectionURL
    }

    func treeSitterLanguage() -> OpaquePointer? { nil }
    func highlightQueryURLs() -> [URL] { [] }
    func injectionQueryURL() -> URL? { injectionURL }
}

/// Coverage for the injection branch of ``TreeSitterState`` and for ``HighlightRangeOverlapResolver``.
///
/// Both areas are pure logic. The injection tests register a throw-away grammar provider on
/// `LanguageRegistry.shared` and always unregister it again, so no other test observes the registration.
@MainActor
final class HighlightOverlapAndInjectionCoverageTests: XCTestCase {
    private static let languageId = "coverage-injection-lang"
    private static let grammarId = "coverage-injection-grammar"

    // MARK: - Registry fixtures

    /// Registers a descriptor plus a grammar provider for the duration of `body`, then removes both.
    private func withInjectionGrammar<T>(
        injectionURL: URL? = URL(fileURLWithPath: "/tmp/coverage-injections.scm"),
        _ body: (EditorLanguageContext) throws -> T
    ) rethrows -> T {
        let provider = FakeInjectionGrammarProvider(
            grammarId: Self.grammarId,
            injectionURL: injectionURL
        )
        let descriptor = EditorLanguageDescriptor(
            languageId: Self.languageId,
            displayName: "Coverage Injection",
            fileExtensions: ["covi"],
            highlightLanguageId: Self.grammarId
        )
        LanguageRegistry.shared.registerGrammarProvider(provider)
        LanguageRegistry.shared.register(descriptor)
        defer {
            LanguageRegistry.shared.unregister(languageId: Self.languageId)
            LanguageRegistry.shared.unregisterGrammarProvider(grammarId: Self.grammarId)
        }
        return try body(EditorLanguageContext(descriptor: descriptor))
    }

    private func makeTextView(_ string: String) -> TextView {
        TextView(
            string: string,
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            wrapLines: false
        )
    }

    // MARK: - TreeSitterState injections

    func testPrimaryLayerSupportsInjectionsWhenTheGrammarProvidesAnInjectionQuery() throws {
        try withInjectionGrammar { context in
            let state = TreeSitterState(
                codeLanguage: context,
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil }
            )

            XCTAssertEqual(state.layers.count, 1)
            XCTAssertEqual(state.layers[0].id, Self.grammarId)
            XCTAssertTrue(state.layers[0].supportsInjections)
            XCTAssertNil(state.layers[0].tsLanguage, "The fake provider has no tree-sitter language.")
            XCTAssertNil(state.layers[0].tree)
            XCTAssertNil(state.layers[0].languageQuery)
        }
    }

    func testPrimaryLayerDoesNotSupportInjectionsWithoutAnInjectionQuery() throws {
        try withInjectionGrammar(injectionURL: nil) { context in
            let state = TreeSitterState(
                codeLanguage: context,
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil }
            )

            XCTAssertFalse(state.layers[0].supportsInjections)
        }
    }

    func testUpdateInjectedLayersVisitsInjectionCapableLayersWithoutATree() throws {
        try withInjectionGrammar { context in
            let state = TreeSitterState(
                codeLanguage: context,
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil }
            )

            let updated = state.updateInjectedLayers(
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil },
                touchedLayers: []
            )

            // The layer has no tree, so the injections query bails out before producing any range.
            XCTAssertEqual(updated, IndexSet())
            XCTAssertEqual(state.layers.count, 1, "Nothing was touched, so nothing is removed.")
        }
    }

    func testUpdateInjectedLayersRemovesUntouchedInjectionCapableLayers() throws {
        try withInjectionGrammar { context in
            let state = TreeSitterState(
                codeLanguage: context,
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil }
            )
            let layer = state.layers[0]

            _ = state.updateInjectedLayers(
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil },
                touchedLayers: [layer]
            )

            XCTAssertTrue(
                state.layers.isEmpty,
                "The injections query never ran, so the layer was never marked as touched."
            )
        }
    }

    func testAddLanguageLayerForAGrammarWithoutATreeSitterLanguageReturnsNil() throws {
        try withInjectionGrammar { context in
            let state = TreeSitterState(
                codeLanguage: context,
                readCallback: { _, _ in nil },
                readBlock: { _, _ in nil }
            )

            let added = state.addLanguageLayer(layerId: Self.grammarId, readBlock: { _, _ in nil })

            XCTAssertNil(added, "A grammar without a tree-sitter language cannot back a layer.")
            XCTAssertEqual(state.layers.count, 1)
        }
    }

    func testClientApplyEditRunsTheInjectionQueryPath() throws {
        try withInjectionGrammar { context in
            let textView = makeTextView("alpha beta\n")
            let client = TreeSitterClient()
            client.forceSyncOperation = true
            client.setUp(textView: textView, codeLanguage: context)

            XCTAssertTrue(client.state?.layers.first?.supportsInjections == true)

            let invalidated = client.applyEdit(
                edit: InputEdit(
                    startByte: 0,
                    oldEndByte: 0,
                    newEndByte: 2,
                    startPoint: .zero,
                    oldEndPoint: .zero,
                    newEndPoint: .zero
                )
            )

            XCTAssertNotNil(client.state)
            XCTAssertEqual(invalidated, IndexSet())
            XCTAssertTrue(client.pendingEdits.value().isEmpty)
        }
    }

    // MARK: - HighlightRangeOverlapResolver

    private func prioritized(
        _ range: NSRange,
        _ capture: CaptureName?,
        priority: Int,
        modifiers: CaptureModifierSet = []
    ) -> HighlightRangeOverlapResolver.PrioritizedHighlight {
        HighlightRangeOverlapResolver.PrioritizedHighlight(
            range: range,
            capture: capture,
            modifiers: modifiers,
            priority: priority
        )
    }

    func testResolveOverlapsWithoutAnIncludedRangeKeepsEveryHighlight() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps([
            prioritized(NSRange(location: 0, length: 4), .keyword, priority: 0),
            prioritized(NSRange(location: 8, length: 2), .comment, priority: 1)
        ])

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword),
            HighlightRange(range: NSRange(location: 8, length: 2), capture: .comment)
        ])
    }

    func testResolveOverlapsDropsHighlightsOutsideTheIncludedRange() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps(
            [
                prioritized(NSRange(location: 0, length: 4), .keyword, priority: 0),
                prioritized(NSRange(location: 20, length: 4), .comment, priority: 1)
            ],
            in: NSRange(location: 0, length: 10)
        )

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword)
        ])
    }

    func testResolveOverlapsDropsHighlightsThatOnlyTouchTheIncludedRange() {
        // `NSRange.intersection` returns a zero-length range for an adjacent highlight, which is filtered out.
        let result = HighlightRangeOverlapResolver.resolveOverlaps(
            [prioritized(NSRange(location: 10, length: 4), .keyword, priority: 0)],
            in: NSRange(location: 0, length: 10)
        )

        XCTAssertTrue(result.isEmpty)
    }

    func testResolveOverlapsClipsHighlightsToTheIncludedRange() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps(
            [prioritized(NSRange(location: 6, length: 10), .string, priority: 0)],
            in: NSRange(location: 0, length: 10)
        )

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 6, length: 4), capture: .string)
        ])
    }

    func testResolveOverlapsDropsEmptyHighlights() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps([
            prioritized(NSRange(location: 4, length: 0), .keyword, priority: 0)
        ])

        XCTAssertTrue(result.isEmpty)
    }

    func testResolveOverlapsOrdersEqualLengthAndPriorityByLocation() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps([
            prioritized(NSRange(location: 8, length: 4), .comment, priority: 0),
            prioritized(NSRange(location: 0, length: 4), .keyword, priority: 0)
        ])

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword),
            HighlightRange(range: NSRange(location: 8, length: 4), capture: .comment)
        ])
    }

    func testResolveOverlapsKeepsTheRemainderWhenTheBlockerHasAHigherPriorityNumber() {
        // The blocker has a *higher* priority number, so it does not count as a non-nested blocker and the
        // remainder of the longer highlight is kept.
        let result = HighlightRangeOverlapResolver.resolveOverlaps([
            prioritized(NSRange(location: 0, length: 4), .keyword, priority: 5),
            prioritized(NSRange(location: 2, length: 6), .comment, priority: 1)
        ])

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 0, length: 4), capture: .keyword),
            HighlightRange(range: NSRange(location: 4, length: 4), capture: .comment)
        ])
    }

    func testResolveOverlapsSkipsHighlightsThatAreFullyCovered() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps([
            prioritized(NSRange(location: 0, length: 10), .keyword, priority: 0),
            prioritized(NSRange(location: 0, length: 10), .comment, priority: 1)
        ])

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 0, length: 10), capture: .keyword)
        ])
    }

    func testResolveOverlapsSplitsALongHighlightAroundAShorterOne() {
        let result = HighlightRangeOverlapResolver.resolveOverlaps([
            prioritized(NSRange(location: 0, length: 10), .keyword, priority: 0),
            prioritized(NSRange(location: 2, length: 4), .comment, priority: 1)
        ])

        XCTAssertEqual(result, [
            HighlightRange(range: NSRange(location: 0, length: 2), capture: .keyword),
            HighlightRange(range: NSRange(location: 2, length: 4), capture: .comment),
            HighlightRange(range: NSRange(location: 6, length: 4), capture: .keyword)
        ])
    }
}
