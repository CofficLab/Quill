#if canImport(XCTest)
import AppKit
import EditorLanguageRuntime
@preconcurrency import EditorSource
import EditorTextView
import Foundation
import XCTest
@testable import EditorService

// MARK: - Mocks

@MainActor
private final class MockAdapterHighlightProvider: HighlightProviding {
    let name: String

    init(name: String) {
        self.name = name
    }

    func setUp(textView: TextView, codeLanguage: EditorLanguageContext) {}

    func willApplyEdit(textView: TextView, range: NSRange) {}

    func applyEdit(
        textView: TextView,
        range: NSRange,
        delta: Int,
        completion: @escaping @MainActor (Result<IndexSet, Error>) -> Void
    ) {
        completion(.success(IndexSet()))
    }

    func queryHighlightsFor(
        textView: TextView,
        range: NSRange,
        completion: @escaping @MainActor (Result<[HighlightRange], Error>) -> Void
    ) {
        completion(.success([]))
    }
}

@MainActor
private final class MockAdapterHighlightContributor: SuperEditorHighlightProviderContributor {
    let id: String
    private let supportedLanguageIDs: Set<String>
    private let providers: [any HighlightProviding]

    init(id: String, supportedLanguageIDs: Set<String>, providers: [any HighlightProviding]) {
        self.id = id
        self.supportedLanguageIDs = supportedLanguageIDs
        self.providers = providers
    }

    func supports(languageId: String) -> Bool {
        supportedLanguageIDs.contains(languageId)
    }

    func provideHighlightProviders(languageId: String) -> [any HighlightProviding] {
        providers
    }
}

private final class MockAdapterHoverCoordinator: TextViewCoordinator, @unchecked Sendable {
    nonisolated func prepareCoordinator(controller: TextViewController) {}
}

// MARK: - Tests

@MainActor
final class SourceEditorAdapterCoverageTests: XCTestCase {
    private let adapter = SourceEditorAdapter()

    private func makeState(registry: EditorExtensionRegistry = EditorExtensionRegistry()) -> EditorState {
        EditorState(editorExtensions: registry)
    }

    private func makeController(content: String) -> TextViewController {
        let controller = TextViewController(
            string: content,
            language: JumpToDefinitionTestSupport.swiftLanguage(),
            configuration: JumpToDefinitionTestSupport.makeConfiguration(),
            cursorPositions: [],
            highlightProviders: []
        )
        controller.loadView()
        return controller
    }

    // MARK: - resolvedLanguage

    func testResolvedLanguageUsesDetectedLanguage() {
        let state = makeState()
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()

        let resolved = adapter.resolvedLanguage(for: state)

        XCTAssertEqual(resolved, state.detectedLanguage)
        XCTAssertEqual(resolved.tsName, "swift")
    }

    func testResolvedLanguageFallsBackWhenUndetected() {
        let state = makeState()
        state.detectedLanguage = nil

        let resolved = adapter.resolvedLanguage(for: state)
        let expected = LanguageRegistry.shared.context(for: "swift") ?? .plainText

        XCTAssertEqual(resolved, expected)
    }

    // MARK: - activeHighlightProviders

    func testActiveHighlightProvidersIncludesTreeSitterClient() {
        let state = makeState()
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()
        let treeSitterClient = TreeSitterClient()

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: treeSitterClient,
            semanticTokenProvider: nil,
            documentHighlightProvider: nil
        )

        XCTAssertEqual(providers.count, 1)
        XCTAssertTrue(providers.first === treeSitterClient)
    }

    func testActiveHighlightProvidersInsertsSemanticProviderFirst() {
        let state = makeState()
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()
        let treeSitterClient = TreeSitterClient()
        let semantic = MockAdapterHighlightProvider(name: "semantic")

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: treeSitterClient,
            semanticTokenProvider: semantic,
            documentHighlightProvider: nil
        )

        XCTAssertEqual(providers.count, 2)
        XCTAssertTrue(providers[0] === semantic)
        XCTAssertTrue(providers[1] === treeSitterClient)
    }

    func testActiveHighlightProvidersAppendsDocumentHighlightProvider() {
        let state = makeState()
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()
        let treeSitterClient = TreeSitterClient()
        let documentHighlight = MockAdapterHighlightProvider(name: "document")

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: treeSitterClient,
            semanticTokenProvider: nil,
            documentHighlightProvider: documentHighlight
        )

        XCTAssertEqual(providers.count, 2)
        XCTAssertTrue(providers[0] === treeSitterClient)
        XCTAssertTrue(providers[1] === documentHighlight)
    }

    func testActiveHighlightProvidersSkipsNilOptionalProviders() {
        let state = makeState()
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: TreeSitterClient(),
            semanticTokenProvider: nil,
            documentHighlightProvider: nil
        )

        XCTAssertEqual(providers.count, 1)
    }

    func testActiveHighlightProvidersAppendsPluginProvidersForDetectedLanguage() {
        let registry = EditorExtensionRegistry()
        let pluginProvider = MockAdapterHighlightProvider(name: "plugin")
        registry.registerHighlightProviderContributor(
            MockAdapterHighlightContributor(
                id: "plugin.highlight",
                supportedLanguageIDs: ["swift"],
                providers: [pluginProvider]
            )
        )
        let state = makeState(registry: registry)
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: TreeSitterClient(),
            semanticTokenProvider: nil,
            documentHighlightProvider: nil
        )

        XCTAssertEqual(providers.count, 2)
        XCTAssertTrue(providers.contains { $0 === pluginProvider })
    }

    func testActiveHighlightProvidersSkipsPluginProvidersForUnsupportedLanguage() {
        let registry = EditorExtensionRegistry()
        let pluginProvider = MockAdapterHighlightProvider(name: "plugin")
        registry.registerHighlightProviderContributor(
            MockAdapterHighlightContributor(
                id: "plugin.highlight",
                supportedLanguageIDs: ["rust"],
                providers: [pluginProvider]
            )
        )
        let state = makeState(registry: registry)
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: TreeSitterClient(),
            semanticTokenProvider: nil,
            documentHighlightProvider: nil
        )

        XCTAssertEqual(providers.count, 1)
        XCTAssertFalse(providers.contains { $0 === pluginProvider })
    }

    func testActiveHighlightProvidersUsesSwiftLanguageIDWhenUndetected() {
        let registry = EditorExtensionRegistry()
        let pluginProvider = MockAdapterHighlightProvider(name: "plugin")
        registry.registerHighlightProviderContributor(
            MockAdapterHighlightContributor(
                id: "plugin.highlight",
                supportedLanguageIDs: ["swift"],
                providers: [pluginProvider]
            )
        )
        let state = makeState(registry: registry)
        state.detectedLanguage = nil

        let providers = adapter.activeHighlightProviders(
            for: state,
            treeSitterClient: TreeSitterClient(),
            semanticTokenProvider: nil,
            documentHighlightProvider: nil
        )

        XCTAssertTrue(providers.contains { $0 === pluginProvider })
    }

    // MARK: - activeCoordinators

    func testActiveCoordinatorsIsEmptyWhenAllCoordinatorsAreNil() {
        let coordinators = adapter.activeCoordinators(
            textCoordinator: nil,
            cursorCoordinator: nil,
            scrollCoordinator: nil,
            contextMenuCoordinator: nil,
            hoverCoordinator: nil
        )

        XCTAssertTrue(coordinators.isEmpty)
    }

    func testActiveCoordinatorsPreservesDeclaredOrder() {
        let state = makeState()
        let textCoordinator = EditorCoordinator(state: state)
        let cursorCoordinator = CursorCoordinator(state: state)
        let scrollCoordinator = ScrollCoordinator(state: state)
        let contextMenuCoordinator = ContextMenuCoordinator(state: state)
        let hoverCoordinator = MockAdapterHoverCoordinator()

        let coordinators = adapter.activeCoordinators(
            textCoordinator: textCoordinator,
            cursorCoordinator: cursorCoordinator,
            scrollCoordinator: scrollCoordinator,
            contextMenuCoordinator: contextMenuCoordinator,
            hoverCoordinator: hoverCoordinator
        )

        XCTAssertEqual(coordinators.count, 5)
        XCTAssertTrue(coordinators[0] === textCoordinator)
        XCTAssertTrue(coordinators[1] === cursorCoordinator)
        XCTAssertTrue(coordinators[2] === scrollCoordinator)
        XCTAssertTrue(coordinators[3] === contextMenuCoordinator)
        XCTAssertTrue(coordinators[4] === hoverCoordinator)
    }

    func testActiveCoordinatorsSkipsNilEntries() {
        let state = makeState()
        let scrollCoordinator = ScrollCoordinator(state: state)
        let hoverCoordinator = MockAdapterHoverCoordinator()

        let coordinators = adapter.activeCoordinators(
            textCoordinator: nil,
            cursorCoordinator: nil,
            scrollCoordinator: scrollCoordinator,
            contextMenuCoordinator: nil,
            hoverCoordinator: hoverCoordinator
        )

        XCTAssertEqual(coordinators.count, 2)
        XCTAssertTrue(coordinators[0] === scrollCoordinator)
        XCTAssertTrue(coordinators[1] === hoverCoordinator)
    }

    // MARK: - configuration

    func testConfigurationUsesMonospacedFallbackFontWhenFontNameIsNil() {
        let state = makeState()
        state.fontName = nil
        state.fontSize = 15

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertEqual(config.appearance.font, NSFont.monospacedSystemFont(ofSize: 15, weight: .regular))
    }

    func testConfigurationUsesCustomFontWhenFontNameResolves() throws {
        let state = makeState()
        let fontName = "Menlo"
        try XCTSkipIf(NSFont(name: fontName, size: 17) == nil, "Menlo is unavailable")
        state.fontName = fontName
        state.fontSize = 17

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertEqual(config.appearance.font, NSFont(name: fontName, size: 17))
    }

    func testConfigurationFallsBackWhenFontNameIsInvalid() {
        let state = makeState()
        state.fontName = "QuillDefinitelyNotAnInstalledFont"
        state.fontSize = 14

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertEqual(config.appearance.font, NSFont.monospacedSystemFont(ofSize: 14, weight: .regular))
    }

    func testConfigurationMapsSpacesIndentOption() {
        let state = makeState()
        state.useSpaces = true
        state.tabWidth = 2

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertEqual(config.behavior.indentOption, .spaces(count: 2))
        XCTAssertEqual(config.appearance.tabWidth, 2)
    }

    func testConfigurationMapsTabIndentOption() {
        let state = makeState()
        state.useSpaces = false
        state.tabWidth = 8

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertEqual(config.behavior.indentOption, .tab)
        XCTAssertEqual(config.appearance.tabWidth, 8)
    }

    func testConfigurationReflectsEditableAndWrapFlags() {
        let state = makeState()
        state.isEditable = false
        state.wrapLines = false

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertFalse(config.behavior.isEditable)
        XCTAssertFalse(config.appearance.wrapLines)
    }

    func testConfigurationPeripheralsReflectStateFlags() {
        let state = makeState()
        state.showGutter = false
        state.showMinimap = false
        state.showFoldingRibbon = false

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertFalse(config.peripherals.showGutter)
        XCTAssertFalse(config.peripherals.showMinimap)
        XCTAssertFalse(config.peripherals.showFoldingRibbon)
    }

    func testConfigurationForwardsCompletionTriggerCharacters() {
        let state = makeState()
        let triggers: Set<String> = [".", ":", "@"]

        let config = adapter.configuration(for: state, completionTriggerCharacters: triggers)

        XCTAssertEqual(config.peripherals.codeSuggestionTriggerCharacters, triggers)
    }

    func testConfigurationUsesFixedAppearanceAndLayoutConstants() {
        let state = makeState()

        let config = adapter.configuration(for: state, completionTriggerCharacters: [])

        XCTAssertEqual(config.appearance.themeIdentifier, state.currentThemeId)
        XCTAssertTrue(config.appearance.useThemeBackground)
        XCTAssertEqual(config.appearance.lineHeightMultiple, 1.2)
        XCTAssertEqual(config.appearance.letterSpacing, 1.0)
        XCTAssertTrue(config.appearance.useSystemCursor)
        XCTAssertEqual(config.appearance.bracketPairEmphasis, .flash)
        XCTAssertEqual(config.layout.editorOverscroll, 0.1)
        XCTAssertNil(config.layout.contentInsets)
        XCTAssertNil(config.layout.additionalTextInsets)
    }

    // MARK: - visibleSurfaceHighlights

    func testVisibleSurfaceHighlightsReturnsEmptyWithoutTextView() {
        let state = makeState()
        let lineTable = LineOffsetTable(content: "let a = 1\n")

        let highlights = adapter.visibleSurfaceHighlights(for: state, textView: nil, lineTable: lineTable)

        XCTAssertTrue(highlights.isEmpty)
    }

    func testVisibleSurfaceHighlightsReturnsEmptyWithoutLineTable() {
        let state = makeState()
        let controller = makeController(content: "let a = 1\n")
        let textView: TextView = controller.textView

        let highlights = adapter.visibleSurfaceHighlights(for: state, textView: textView, lineTable: nil)

        XCTAssertTrue(highlights.isEmpty)
    }

    func testVisibleSurfaceHighlightsMatchesStateRendering() {
        let state = makeState()
        let controller = makeController(content: "let a = 1\nlet b = 2\n")
        let textView: TextView = controller.textView
        let lineTable = LineOffsetTable(content: textView.string)

        let highlights = adapter.visibleSurfaceHighlights(for: state, textView: textView, lineTable: lineTable)
        let expected = state.renderedSurfaceHighlights(textView: textView, lineTable: lineTable)

        XCTAssertEqual(highlights.count, expected.count)
    }

    // MARK: - visibleGutterDecorations

    func testVisibleGutterDecorationsReturnsEmptyWithoutTextView() {
        let state = makeState()
        let lineTable = LineOffsetTable(content: "let a = 1\n")

        let decorations = adapter.visibleGutterDecorations(for: state, textView: nil, lineTable: lineTable)

        XCTAssertTrue(decorations.isEmpty)
    }

    func testVisibleGutterDecorationsReturnsEmptyWithoutLineTable() {
        let state = makeState()
        let controller = makeController(content: "let a = 1\n")
        let textView: TextView = controller.textView

        let decorations = adapter.visibleGutterDecorations(for: state, textView: textView, lineTable: nil)

        XCTAssertTrue(decorations.isEmpty)
    }

    func testVisibleGutterDecorationsMatchesStateRendering() {
        let state = makeState()
        state.showGutter = true
        let controller = makeController(content: "let a = 1\nlet b = 2\n")
        let textView: TextView = controller.textView
        let lineTable = LineOffsetTable(content: textView.string)

        let decorations = adapter.visibleGutterDecorations(for: state, textView: textView, lineTable: lineTable)
        let expected = state.renderedGutterDecorations(textView: textView, lineTable: lineTable)

        XCTAssertEqual(decorations.count, expected.count)
    }

    func testVisibleGutterDecorationsIsEmptyWhenGutterHidden() {
        let state = makeState()
        state.showGutter = false
        let controller = makeController(content: "let a = 1\n")
        let textView: TextView = controller.textView
        let lineTable = LineOffsetTable(content: textView.string)

        let decorations = adapter.visibleGutterDecorations(for: state, textView: textView, lineTable: lineTable)

        XCTAssertTrue(decorations.isEmpty)
    }
}
#endif
