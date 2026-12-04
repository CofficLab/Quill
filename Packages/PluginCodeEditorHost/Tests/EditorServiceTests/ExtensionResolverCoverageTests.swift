#if canImport(XCTest)
import Foundation
import XCTest
@testable import EditorService

/// 覆盖 ExtensionResolver 的注册去重与异步聚合逻辑。
@MainActor
final class ExtensionResolverCoverageTests: XCTestCase {

    override func setUp() {
        super.setUp()
        ExtensionResolver.shared.reset()
    }

    override func tearDown() {
        ExtensionResolver.shared.reset()
        super.tearDown()
    }

    func testResolveReturnsEmptyWhenNoContributorsRegistered() async {
        let completion = await ExtensionResolver.shared.resolveCompletion(
            context: makeCompletionContext()
        )
        XCTAssertTrue(completion.isEmpty)

        let hover = await ExtensionResolver.shared.resolveHover(context: makeHoverContext())
        XCTAssertTrue(hover.isEmpty)

        let codeActions = await ExtensionResolver.shared.resolveCodeActions(
            context: makeCodeActionContext()
        )
        XCTAssertTrue(codeActions.isEmpty)
    }

    func testRegisterDeduplicatesContributorsByID() async {
        let resolver = ExtensionResolver.shared
        resolver.registerCompletionContributor(StubCompletionContributor(id: "dup", suggestions: []))
        resolver.registerCompletionContributor(StubCompletionContributor(id: "dup", suggestions: [
            EditorCompletionSuggestion(label: "ShouldNotAppear", insertText: "x", detail: nil, priority: 0),
        ]))

        let result = await resolver.resolveCompletion(context: makeCompletionContext())
        XCTAssertTrue(result.isEmpty)
    }

    func testCompletionAggregationDeduplicatesAndSorts() async {
        let resolver = ExtensionResolver.shared
        resolver.registerCompletionContributor(StubCompletionContributor(id: "a", suggestions: [
            EditorCompletionSuggestion(label: "beta", insertText: "beta", detail: nil, priority: 1),
            EditorCompletionSuggestion(label: "Alpha", insertText: "AlphaUpper", detail: "d", priority: 5),
            EditorCompletionSuggestion(label: "ALPHA", insertText: "alphaUpper", detail: nil, priority: 1),
        ]))
        resolver.registerCompletionContributor(StubCompletionContributor(id: "b", suggestions: [
            EditorCompletionSuggestion(label: "gamma", insertText: "gamma", detail: nil, priority: 5),
        ]))

        let result = await resolver.resolveCompletion(context: makeCompletionContext())

        XCTAssertEqual(result.map(\.label), ["Alpha", "gamma", "beta"])
        XCTAssertEqual(result.first?.insertText, "AlphaUpper")
        XCTAssertEqual(result.first?.detail, "d")
    }

    func testHoverAggregationDeduplicatesTrimsAndSorts() async {
        let resolver = ExtensionResolver.shared
        resolver.registerHoverContributor(StubHoverContributor(id: "hover", suggestions: [
            EditorHoverSuggestion(markdown: "low", priority: 1),
            EditorHoverSuggestion(markdown: "  high  ", priority: 10),
            EditorHoverSuggestion(markdown: "   ", priority: 100),
            EditorHoverSuggestion(markdown: "low", priority: 2),
        ]))

        let result = await resolver.resolveHover(context: makeHoverContext())
        XCTAssertEqual(result.map(\.markdown), ["  high  ", "low"])
    }

    func testHoverContentContributorIsIncluded() async {
        let resolver = ExtensionResolver.shared
        resolver.registerHoverContentContributor(StubHoverContentContributor(id: "content", suggestions: [
            EditorHoverSuggestion(markdown: "content", priority: 3),
        ]))

        let result = await resolver.resolveHover(context: makeHoverContext())
        XCTAssertEqual(result.map(\.markdown), ["content"])
    }

    func testCodeActionAggregationDeduplicatesAndSorts() async {
        let resolver = ExtensionResolver.shared
        resolver.registerCodeActionContributor(StubCodeActionContributor(id: "actions", suggestions: [
            EditorCodeActionSuggestion(id: "b", title: "Bravo", command: "cmd.b", priority: 1),
            EditorCodeActionSuggestion(id: "A", title: "Alpha", command: "cmd.a", priority: 5),
            EditorCodeActionSuggestion(id: "a", title: "Duplicate", command: "cmd.dup", priority: 9),
            EditorCodeActionSuggestion(id: "", title: "Empty", command: "cmd.empty", priority: 100),
        ]))

        let result = await resolver.resolveCodeActions(context: makeCodeActionContext())
        // 去重按小写 id 进行，且保留优先级最高的那一条；空 id 被丢弃。
        XCTAssertEqual(result.map(\.id), ["a", "b"])
        XCTAssertEqual(result.first?.command, "cmd.dup")
        XCTAssertEqual(result.first?.title, "Duplicate")
    }

    func testResetClearsAllContributors() async {
        let resolver = ExtensionResolver.shared
        resolver.registerCompletionContributor(StubCompletionContributor(id: "a", suggestions: [
            EditorCompletionSuggestion(label: "x", insertText: "x", detail: nil, priority: 0),
        ]))
        resolver.registerHoverContributor(StubHoverContributor(id: "h", suggestions: [
            EditorHoverSuggestion(markdown: "x", priority: 0),
        ]))
        resolver.registerHoverContentContributor(StubHoverContentContributor(id: "hc", suggestions: [
            EditorHoverSuggestion(markdown: "x", priority: 0),
        ]))
        resolver.registerCodeActionContributor(StubCodeActionContributor(id: "c", suggestions: [
            EditorCodeActionSuggestion(id: "x", title: "x", command: "x", priority: 0),
        ]))

        resolver.reset()

        let completions = await resolver.resolveCompletion(context: makeCompletionContext())
        let hovers = await resolver.resolveHover(context: makeHoverContext())
        let codeActions = await resolver.resolveCodeActions(context: makeCodeActionContext())

        XCTAssertTrue(completions.isEmpty)
        XCTAssertTrue(hovers.isEmpty)
        XCTAssertTrue(codeActions.isEmpty)
    }

    // MARK: - Helpers

    private func makeCompletionContext() -> EditorCompletionContext {
        EditorCompletionContext(languageId: "swift", line: 1, character: 2, prefix: "fo", isTypeContext: false)
    }

    private func makeHoverContext() -> EditorHoverContext {
        EditorHoverContext(languageId: "swift", line: 1, character: 2, symbol: "foo")
    }

    private func makeCodeActionContext() -> EditorCodeActionContext {
        EditorCodeActionContext(languageId: "swift", line: 1, character: 2, selectedText: nil)
    }
}

@MainActor
private final class StubCompletionContributor: SuperEditorCompletionContributor {
    let id: String
    private let suggestions: [EditorCompletionSuggestion]

    init(id: String, suggestions: [EditorCompletionSuggestion]) {
        self.id = id
        self.suggestions = suggestions
    }

    func provideSuggestions(context: EditorCompletionContext) async -> [EditorCompletionSuggestion] {
        suggestions
    }
}

@MainActor
private final class StubHoverContributor: SuperEditorHoverContributor {
    let id: String
    private let suggestions: [EditorHoverSuggestion]

    init(id: String, suggestions: [EditorHoverSuggestion]) {
        self.id = id
        self.suggestions = suggestions
    }

    func provideHover(context: EditorHoverContext) async -> [EditorHoverSuggestion] {
        suggestions
    }
}

@MainActor
private final class StubHoverContentContributor: SuperEditorHoverContentContributor {
    let id: String
    private let suggestions: [EditorHoverSuggestion]

    init(id: String, suggestions: [EditorHoverSuggestion]) {
        self.id = id
        self.suggestions = suggestions
    }

    func provideHoverContent(context: EditorHoverContext) async -> [EditorHoverSuggestion] {
        suggestions
    }
}

@MainActor
private final class StubCodeActionContributor: SuperEditorCodeActionContributor {
    let id: String
    private let suggestions: [EditorCodeActionSuggestion]

    init(id: String, suggestions: [EditorCodeActionSuggestion]) {
        self.id = id
        self.suggestions = suggestions
    }

    func provideCodeActions(context: EditorCodeActionContext) async -> [EditorCodeActionSuggestion] {
        suggestions
    }
}
#endif
