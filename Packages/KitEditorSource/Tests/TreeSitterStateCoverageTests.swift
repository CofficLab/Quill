import AppKit
import EditorLanguageRuntime
import EditorTextView
import SwiftTreeSitter
import XCTest
@testable import EditorSource

/// Coverage for ``TreeSitterState``, ``LanguageLayer``, ``TreeSitterDocumentStore`` and
/// ``DocumentHighlightPrewarmWorker``.
///
/// No grammar providers are registered in the test process, so layers are created with a `nil` tree-sitter language
/// and a `nil` tree. The tests assert the "no grammar" behaviour, which is what the editor sees for plain text.
final class TreeSitterStateCoverageTests: XCTestCase {
    private func makeState(_ language: EditorLanguageContext = .plainText) -> TreeSitterState {
        TreeSitterState(
            codeLanguage: language,
            readCallback: { _, _ in nil },
            readBlock: { _, _ in nil }
        )
    }

    private func makeLayer(
        id: String = "plaintext",
        ranges: [NSRange] = [],
        supportsInjections: Bool = false
    ) -> LanguageLayer {
        LanguageLayer(
            id: id,
            tsLanguage: nil,
            parser: Parser(),
            supportsInjections: supportsInjections,
            tree: nil,
            languageQuery: nil,
            ranges: ranges
        )
    }

    private func makeKey(_ name: String, content: String = "abc") -> DocumentHighlightKey {
        DocumentHighlightKey(
            fileURL: URL(fileURLWithPath: "/tmp/\(name)"),
            content: content,
            languageId: "plaintext"
        )
    }

    // MARK: - TreeSitterState

    func testStateHasOnePrimaryLayerWithoutGrammar() {
        let state = makeState()

        XCTAssertEqual(state.layers.count, 1)
        XCTAssertEqual(state.layers[0].id, "plaintext")
        XCTAssertNil(state.layers[0].tsLanguage)
        XCTAssertNil(state.layers[0].tree)
        XCTAssertFalse(state.layers[0].supportsInjections)
        XCTAssertEqual(state.primaryLayer, .plainText)
    }

    func testStateCopyProducesDisconnectedLayers() {
        let state = makeState()

        let copy = state.copy()

        XCTAssertEqual(copy.layers.count, state.layers.count)
        XCTAssertEqual(copy.primaryLayer, state.primaryLayer)
        XCTAssertFalse(copy === state)
        XCTAssertFalse(copy.layers[0] === state.layers[0])
    }

    func testRemoveLanguageLayerAtIndex() {
        let state = makeState()
        state.addLanguageLayer(layerId: "nonexistent-grammar", readBlock: { _, _ in nil })
        XCTAssertEqual(state.layers.count, 1, "An unknown grammar must not add a layer.")

        state.removeLanguageLayer(at: 0)

        XCTAssertTrue(state.layers.isEmpty)
    }

    func testRemoveLanguageLayersInSet() {
        let state = makeState()
        let layer = state.layers[0]

        state.removeLanguageLayers(in: [layer])

        XCTAssertTrue(state.layers.isEmpty)
    }

    func testRemoveLanguageLayersWithUnrelatedSetKeepsLayers() {
        let state = makeState()
        let unrelated = makeLayer(id: "other", ranges: [NSRange(location: 0, length: 2)])

        state.removeLanguageLayers(in: [unrelated])

        XCTAssertEqual(state.layers.count, 1)
    }

    func testAddLanguageLayerWithUnknownGrammarReturnsNil() {
        let state = makeState()

        let layer = state.addLanguageLayer(layerId: "definitely-not-registered", readBlock: { _, _ in nil })

        XCTAssertNil(layer)
        XCTAssertEqual(state.layers.count, 1)
    }

    func testUpdateInjectedLayersWithoutInjectionSupportReturnsEmpty() {
        let state = makeState()

        let updated = state.updateInjectedLayers(
            readCallback: { _, _ in nil },
            readBlock: { _, _ in nil },
            touchedLayers: []
        )

        XCTAssertEqual(updated, IndexSet())
        XCTAssertEqual(state.layers.count, 1)
    }

    func testUpdateInjectedLayersRemovesUntouchedLayers() {
        let state = makeState()
        let layer = state.layers[0]

        _ = state.updateInjectedLayers(
            readCallback: { _, _ in nil },
            readBlock: { _, _ in nil },
            touchedLayers: [layer]
        )

        XCTAssertTrue(state.layers.isEmpty, "A layer that was never touched must be removed.")
    }

    // MARK: - LanguageLayer

    func testLanguageLayerEqualityAndHashing() {
        let a = makeLayer(id: "html", ranges: [NSRange(location: 0, length: 4)])
        let b = makeLayer(id: "html", ranges: [NSRange(location: 0, length: 4)])
        let differentId = makeLayer(id: "jsx", ranges: [NSRange(location: 0, length: 4)])
        let differentRanges = makeLayer(id: "html", ranges: [NSRange(location: 4, length: 4)])

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, differentId)
        XCTAssertNotEqual(a, differentRanges)
        XCTAssertEqual(a.hashValue, b.hashValue)
        XCTAssertEqual(Set([a, b]).count, 1)
    }

    func testLanguageLayerCopyKeepsIdentityFields() {
        let layer = makeLayer(id: "html", ranges: [NSRange(location: 2, length: 3)], supportsInjections: true)

        let copy = layer.copy()

        XCTAssertEqual(copy.id, layer.id)
        XCTAssertEqual(copy.ranges, layer.ranges)
        XCTAssertEqual(copy.supportsInjections, layer.supportsInjections)
        XCTAssertNil(copy.tsLanguage)
        XCTAssertNil(copy.tree)
        XCTAssertFalse(copy === layer)
    }

    func testFindChangedByteRangesWithoutTreeOrGrammarReportsDocumentStart() {
        let layer = makeLayer()

        let ranges = layer.findChangedByteRanges(
            edits: [],
            timeout: 0,
            readBlock: { _, _ in nil }
        )

        XCTAssertEqual(ranges, [.zero])
        XCTAssertNil(layer.tree)
    }

    func testCalculateNewStateWithoutTreeReturnsNil() {
        let layer = makeLayer()

        let result = layer.calculateNewState(
            tree: nil,
            parser: layer.parser,
            edits: [],
            readBlock: { _, _ in nil }
        )

        XCTAssertNil(result.tree)
        XCTAssertFalse(result.didCancel)
    }

    func testChangedByteRangesWithMissingTrees() {
        let layer = makeLayer()

        XCTAssertEqual(layer.changedByteRanges(nil, nil), [])
    }

    func testParserWithoutLanguageCannotParse() {
        let parser = Parser()

        // `Parser.reset()` is ambiguous between this package's extension and SwiftTreeSitter's own method when both
        // modules are imported, so only the parse behaviour is asserted here.
        XCTAssertNil(parser.parse(tree: nil as Tree?, readBlock: { _, _ in nil }))
    }

    // MARK: - TreeSitterDocumentStore

    func testStoreAndReadState() {
        let store = TreeSitterDocumentStore()
        let key = makeKey("a")
        let state = makeState()

        XCTAssertNil(store.state(for: key))
        XCTAssertEqual(store.count, 0)

        store.store(state, for: key)

        XCTAssertEqual(store.count, 1)
        XCTAssertTrue(store.state(for: key) === state)
    }

    func testTakeStateRemovesTheEntry() {
        let store = TreeSitterDocumentStore()
        let key = makeKey("b")
        let state = makeState()
        store.store(state, for: key)

        XCTAssertTrue(store.takeState(for: key) === state)
        XCTAssertEqual(store.count, 0)
        XCTAssertNil(store.takeState(for: key))
    }

    func testRemoveAndInvalidateAll() {
        let store = TreeSitterDocumentStore()
        let first = makeKey("c")
        let second = makeKey("d")
        store.store(makeState(), for: first)
        store.store(makeState(), for: second)

        store.remove(key: first)
        XCTAssertEqual(store.count, 1)

        store.invalidateAll()
        XCTAssertEqual(store.count, 0)
        XCTAssertNil(store.state(for: second))
    }

    func testStoreEvictsLeastRecentlyUsedEntry() {
        let store = TreeSitterDocumentStore(capacity: 2)
        let a = makeKey("e")
        let b = makeKey("f")
        let c = makeKey("g")

        store.store(makeState(), for: a)
        store.store(makeState(), for: b)
        // Touch `a` so `b` becomes the least recently used entry.
        _ = store.state(for: a)
        store.store(makeState(), for: c)

        XCTAssertEqual(store.count, 2)
        XCTAssertNotNil(store.state(for: a))
        XCTAssertNil(store.state(for: b))
        XCTAssertNotNil(store.state(for: c))
    }

    func testStoreClampsCapacityToAtLeastOne() {
        let store = TreeSitterDocumentStore(capacity: 0)
        let a = makeKey("h")
        let b = makeKey("i")

        store.store(makeState(), for: a)
        store.store(makeState(), for: b)

        XCTAssertEqual(store.count, 1)
        XCTAssertNil(store.state(for: a))
        XCTAssertNotNil(store.state(for: b))
    }

    func testMakeStateReusesAnExistingState() {
        let store = TreeSitterDocumentStore()
        let key = makeKey("j")
        let existing = makeState()
        store.store(existing, for: key)

        let made = store.makeState(
            for: key,
            language: .plainText,
            readCallback: { _, _ in nil },
            readBlock: { _, _ in nil }
        )

        XCTAssertTrue(made === existing)
        XCTAssertEqual(store.count, 0, "`makeState` takes the entry out of the store.")
    }

    func testMakeStateCreatesAndStoresANewState() {
        let store = TreeSitterDocumentStore()
        let key = makeKey("k")

        let made = store.makeState(
            for: key,
            language: .plainText,
            readCallback: { _, _ in nil },
            readBlock: { _, _ in nil }
        )

        XCTAssertEqual(made.layers.count, 1)
        XCTAssertEqual(store.count, 0)
    }

    // MARK: - DocumentHighlightPrewarmWorker

    func testBuildSnapshotWithoutGrammarReturnsNil() {
        let snapshot = DocumentHighlightPrewarmWorker.buildSnapshot(
            fileURL: URL(fileURLWithPath: "/tmp/prewarm.txt"),
            content: "let a = 1\n",
            language: .plainText,
            highlightRevision: 1
        )

        XCTAssertNil(snapshot)
    }
}
