#if canImport(XCTest)
import Foundation
import ProviderEditor
import XCTest
@testable import EditorService

@MainActor
private final class MockFeatureHostBridge: EditorFeatureHostBridge {
    private(set) var featureContextRequests: [String] = []
    private(set) var openedLocations: [EditorLocation] = []
    private(set) var appliedWorkspaceEdits: [EditorWorkspaceEdit] = []
    private(set) var appliedTextEdits: [[EditorURITextEdit]] = []

    var uri: URL? = URL(fileURLWithPath: "/tmp/project/Main.swift")
    var revision: UInt64 = 7

    func featureContext(languageID: String) -> EditorFeatureRequestContext {
        featureContextRequests.append(languageID)
        return EditorFeatureRequestContext(uri: uri, languageID: languageID, revision: revision)
    }

    func open(_ location: EditorLocation) {
        openedLocations.append(location)
    }

    func apply(_ edit: EditorWorkspaceEdit) {
        appliedWorkspaceEdits.append(edit)
    }

    func applyTextEdits(_ edits: [EditorURITextEdit]) {
        appliedTextEdits.append(edits)
    }
}

private final class MockCompletionProvider: EditorCompletionProvider, @unchecked Sendable {
    let id: String
    var items: [EditorCompletionItem] = []
    private(set) var lastRequest: EditorCompletionRequest?

    init(id: String = "completion") {
        self.id = id
    }

    func completions(for request: EditorCompletionRequest) async -> [EditorCompletionItem] {
        lastRequest = request
        return items
    }
}

private final class MockHoverProvider: EditorHoverProvider, @unchecked Sendable {
    let id: String
    var sections: [EditorHoverSection] = []
    private(set) var lastRequest: EditorHoverRequest?

    init(id: String = "hover") {
        self.id = id
    }

    func hover(for request: EditorHoverRequest) async -> [EditorHoverSection] {
        lastRequest = request
        return sections
    }
}

private final class MockCodeActionProvider: EditorCodeActionProvider, @unchecked Sendable {
    let id: String
    var items: [EditorCodeActionItem] = []
    private(set) var lastRequest: EditorCodeActionRequest?

    init(id: String = "code-action") {
        self.id = id
    }

    func codeActions(for request: EditorCodeActionRequest) async -> [EditorCodeActionItem] {
        lastRequest = request
        return items
    }
}

private final class MockQuickOpenProvider: EditorQuickOpenProvider, @unchecked Sendable {
    let id: String
    var items: [EditorQuickOpenItem] = []
    private(set) var lastRequest: EditorQuickOpenRequest?

    init(id: String = "quick-open") {
        self.id = id
    }

    func quickOpenItems(for request: EditorQuickOpenRequest) async -> [EditorQuickOpenItem] {
        lastRequest = request
        return items
    }
}

@MainActor
final class EditorFeatureProviderBridgeCoverageTests: XCTestCase {
    private let documentURL = URL(fileURLWithPath: "/tmp/project/Main.swift")

    // MARK: - namespaced id

    func testNamespacedIdentifier() {
        XCTAssertEqual(
            EditorFeatureBridgeID.namespaced(pluginID: "com.example.plugin", providerID: "hover"),
            "com.example.plugin/hover"
        )
        XCTAssertEqual(
            EditorFeatureBridgeID.namespaced(pluginID: "", providerID: ""),
            "/"
        )
    }

    // MARK: - completion

    func testCompletionBridgeMapsItemsAndRequest() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockCompletionProvider()
        provider.items = [
            EditorCompletionItem(
                label: "print",
                insertText: "print(_:)",
                detail: "() -> Void",
                kind: .function,
                priority: 10
            ),
            EditorCompletionItem(label: "value", detail: nil, kind: .variable, priority: -1),
        ]

        let contributor = CompletionProviderBridge(
            pluginID: "com.example.plugin",
            provider: provider,
            bridge: bridge
        )

        XCTAssertEqual(contributor.id, "com.example.plugin/completion")

        let suggestions = await contributor.provideSuggestions(
            context: EditorCompletionContext(
                languageId: "swift",
                line: 3,
                character: 8,
                prefix: "pri",
                isTypeContext: true
            )
        )

        XCTAssertEqual(suggestions.count, 2)
        XCTAssertEqual(suggestions[0].label, "print")
        XCTAssertEqual(suggestions[0].insertText, "print(_:)")
        XCTAssertEqual(suggestions[0].detail, "() -> Void")
        XCTAssertEqual(suggestions[0].priority, 10)
        XCTAssertEqual(suggestions[1].label, "value")
        XCTAssertEqual(suggestions[1].insertText, "value", "insertText falls back to the label")
        XCTAssertNil(suggestions[1].detail)
        XCTAssertEqual(suggestions[1].priority, -1)

        XCTAssertEqual(bridge.featureContextRequests, ["swift"])
        let request = provider.lastRequest
        XCTAssertEqual(request?.position, EditorPosition(line: 3, character: 8))
        XCTAssertEqual(request?.prefix, "pri")
        XCTAssertEqual(request?.isTypeContext, true)
        XCTAssertEqual(request?.context.languageID, "swift")
        XCTAssertEqual(request?.context.uri, documentURL)
        XCTAssertEqual(request?.context.revision, 7)
    }

    func testCompletionBridgeReturnsEmptyForEmptyProvider() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockCompletionProvider()

        let contributor = CompletionProviderBridge(
            pluginID: "p",
            provider: provider,
            bridge: bridge
        )

        let suggestions = await contributor.provideSuggestions(
            context: EditorCompletionContext(
                languageId: "swift",
                line: 0,
                character: 0,
                prefix: "",
                isTypeContext: false
            )
        )

        XCTAssertTrue(suggestions.isEmpty)
    }

    // MARK: - hover

    func testHoverBridgeMapsSections() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockHoverProvider()
        provider.sections = [
            EditorHoverSection(markdown: "**doc**", priority: 5, dedupeKey: "doc"),
            EditorHoverSection(markdown: "plain"),
        ]

        let contributor = HoverProviderBridge(
            pluginID: "com.example.plugin",
            provider: provider,
            bridge: bridge
        )

        XCTAssertEqual(contributor.id, "com.example.plugin/hover")

        let suggestions = await contributor.provideHover(
            context: EditorHoverContext(languageId: "swift", line: 2, character: 4, symbol: "value")
        )

        XCTAssertEqual(suggestions.count, 2)
        XCTAssertEqual(suggestions[0].markdown, "**doc**")
        XCTAssertEqual(suggestions[0].priority, 5)
        XCTAssertEqual(suggestions[0].dedupeKey, "doc")
        XCTAssertEqual(suggestions[1].markdown, "plain")
        XCTAssertEqual(suggestions[1].priority, 0)
        XCTAssertNil(suggestions[1].dedupeKey)

        XCTAssertEqual(provider.lastRequest?.symbol, "value")
        XCTAssertEqual(provider.lastRequest?.position, EditorPosition(line: 2, character: 4))
    }

    // MARK: - code actions

    func testCodeActionBridgeMapsEditForm() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockCodeActionProvider()
        provider.items = [
            EditorCodeActionItem(
                id: "fix.edit",
                title: "Fix via edit",
                kind: .quickFix,
                isPreferred: true,
                priority: 3,
                edit: EditorWorkspaceEdit(
                    documentEdits: [
                        EditorDocumentEdit(
                            documentID: EditorDocumentID(rawValue: UUID()),
                            edits: [
                                EditorTextEdit(
                                    range: EditorV2Range(
                                        start: EditorPosition(line: 0, character: 0),
                                        end: EditorPosition(line: 0, character: 1)
                                    ),
                                    newText: "x"
                                )
                            ]
                        )
                    ]
                )
            )
        ]

        let contributor = CodeActionProviderBridge(
            pluginID: "com.example.plugin",
            provider: provider,
            bridge: bridge
        )

        XCTAssertEqual(contributor.id, "com.example.plugin/code-action")

        let suggestions = await contributor.provideCodeActions(
            context: EditorCodeActionContext(
                languageId: "swift",
                line: 1,
                character: 2,
                selectedText: "abc"
            )
        )

        XCTAssertEqual(suggestions.count, 1)
        XCTAssertEqual(suggestions[0].id, "fix.edit")
        XCTAssertEqual(suggestions[0].title, "Fix via edit")
        XCTAssertEqual(suggestions[0].command, "fix.edit", "edit form routes through the host")
        XCTAssertEqual(suggestions[0].priority, 3)

        let request = provider.lastRequest
        XCTAssertEqual(request?.position, EditorPosition(line: 1, character: 2))
        XCTAssertEqual(request?.range, EditorV2Range(at: EditorPosition(line: 1, character: 2)))
        XCTAssertEqual(request?.selectedText, "abc")
    }

    func testCodeActionBridgeMapsTextEditsForm() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockCodeActionProvider()
        provider.items = [
            EditorCodeActionItem(
                id: "fix.textEdits",
                title: "Fix via text edits",
                textEdits: [
                    EditorURITextEdit(
                        uri: documentURL,
                        edits: [
                            EditorTextEdit(
                                range: EditorV2Range(
                                    start: EditorPosition(line: 0, character: 0),
                                    end: EditorPosition(line: 0, character: 0)
                                ),
                                newText: "y"
                            )
                        ]
                    )
                ]
            )
        ]

        let contributor = CodeActionProviderBridge(
            pluginID: "p",
            provider: provider,
            bridge: bridge
        )

        let suggestions = await contributor.provideCodeActions(
            context: EditorCodeActionContext(
                languageId: "swift",
                line: 0,
                character: 0,
                selectedText: nil
            )
        )

        XCTAssertEqual(suggestions.count, 1)
        XCTAssertEqual(suggestions[0].command, "fix.textEdits")
        XCTAssertNil(provider.lastRequest?.selectedText)
    }

    func testCodeActionBridgeMapsCommandForm() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockCodeActionProvider()
        provider.items = [
            EditorCodeActionItem(id: "cmd.action", title: "Run command", commandID: "editor.run"),
            EditorCodeActionItem(id: "cmd.fallback", title: "Fallback", commandID: nil),
        ]

        let contributor = CodeActionProviderBridge(
            pluginID: "p",
            provider: provider,
            bridge: bridge
        )

        let suggestions = await contributor.provideCodeActions(
            context: EditorCodeActionContext(
                languageId: "swift",
                line: 0,
                character: 0,
                selectedText: nil
            )
        )

        XCTAssertEqual(suggestions.map(\.command), ["editor.run", "cmd.fallback"])
        XCTAssertEqual(suggestions.map(\.id), ["cmd.action", "cmd.fallback"])
    }

    func testCodeActionBridgeReturnsEmptyForEmptyProvider() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockCodeActionProvider()

        let contributor = CodeActionProviderBridge(
            pluginID: "p",
            provider: provider,
            bridge: bridge
        )

        let suggestions = await contributor.provideCodeActions(
            context: EditorCodeActionContext(
                languageId: "swift",
                line: 0,
                character: 0,
                selectedText: nil
            )
        )

        XCTAssertTrue(suggestions.isEmpty)
    }

    // MARK: - quick open

    func testQuickOpenBridgeMapsItemsAndOpensLocation() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockQuickOpenProvider()
        let location = EditorLocation(
            uri: documentURL,
            range: EditorV2Range(
                start: EditorPosition(line: 4, character: 2),
                end: EditorPosition(line: 4, character: 8)
            )
        )
        provider.items = [
            EditorQuickOpenItem(
                id: "item-1",
                title: "Main.swift",
                subtitle: "project",
                systemImage: "swift",
                badge: "swift",
                location: location
            ),
            EditorQuickOpenItem(id: "item-2", title: "No location"),
        ]

        let contributor = QuickOpenProviderBridge(
            pluginID: "com.example.plugin",
            provider: provider,
            bridge: bridge
        )

        XCTAssertEqual(contributor.id, "com.example.plugin/quick-open")

        let state = EditorState(editorExtensions: EditorExtensionRegistry())
        let suggestions = await contributor.provideQuickOpenItems(query: "main", state: state)

        XCTAssertEqual(suggestions.count, 2)
        XCTAssertEqual(suggestions[0].id, "item-1")
        XCTAssertEqual(suggestions[0].sectionTitle, "")
        XCTAssertEqual(suggestions[0].title, "Main.swift")
        XCTAssertEqual(suggestions[0].subtitle, "project")
        XCTAssertEqual(suggestions[0].systemImage, "swift")
        XCTAssertEqual(suggestions[0].badge, "swift")
        XCTAssertEqual(suggestions[0].order, 0)
        XCTAssertTrue(suggestions[0].isEnabled)

        XCTAssertEqual(provider.lastRequest?.query, "main")
        XCTAssertEqual(provider.lastRequest?.context.languageID, "")

        suggestions[0].action()
        XCTAssertEqual(bridge.openedLocations, [location])

        // An item without a location must not open anything.
        suggestions[1].action()
        XCTAssertEqual(bridge.openedLocations.count, 1)
    }

    func testQuickOpenBridgeUsesDetectedLanguageIdentifier() async {
        let bridge = MockFeatureHostBridge()
        let provider = MockQuickOpenProvider()
        let contributor = QuickOpenProviderBridge(
            pluginID: "p",
            provider: provider,
            bridge: bridge
        )

        let state = EditorState(editorExtensions: EditorExtensionRegistry())
        state.detectedLanguage = JumpToDefinitionTestSupport.swiftLanguage()

        let suggestions = await contributor.provideQuickOpenItems(query: "q", state: state)

        XCTAssertTrue(suggestions.isEmpty)
        XCTAssertFalse(provider.lastRequest?.context.languageID.isEmpty ?? true)
    }
}
#endif
