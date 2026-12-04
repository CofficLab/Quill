import Foundation
import SwiftUI
import Testing
@testable import ProviderEditor

// MARK: - 语言契约与贡献包

@Test func themeInfoAndLanguageDescriptorExposeMetadata() {
    let theme = EditorThemeInfo(id: "xcode-dark", displayName: "Xcode Dark", iconName: "moon", isDark: true)
    #expect(theme.id == "xcode-dark")
    #expect(theme.displayName == "Xcode Dark")
    #expect(theme.iconName == "moon")
    #expect(theme.isDark)
    #expect(EditorThemeInfo(id: "light", displayName: "Light", isDark: false).iconName == nil)

    let descriptor = EditorLanguageDescriptor(
        languageId: "swift",
        displayName: "Swift",
        fileExtensions: ["swift"],
        shebangAliases: ["swift"],
        additionalModelineIds: ["swift"],
        lineComment: "//",
        rangeCommentOpen: "/*",
        rangeCommentClose: "*/"
    )
    #expect(descriptor.highlightLanguageId == "swift")
    #expect(descriptor.lspLanguageId == "swift")
    #expect(descriptor.parentHighlightLanguageId == nil)
    #expect(descriptor.additionalHighlightStems.isEmpty)
    #expect(descriptor.rangeComment?.0 == "/*")
    #expect(descriptor.rangeComment?.1 == "*/")

    // 未提供 range comment → nil。
    let plain = EditorLanguageDescriptor(
        languageId: "json",
        displayName: "JSON",
        fileExtensions: ["json"],
        highlightLanguageId: "jsonc",
        lspLanguageId: "jsonls",
        parentHighlightLanguageId: "json",
        additionalHighlightStems: ["highlights-jsonc"]
    )
    #expect(plain.rangeComment == nil)
    #expect(plain.highlightLanguageId == "jsonc")
    #expect(plain.lspLanguageId == "jsonls")
    #expect(plain.parentHighlightLanguageId == "json")
    #expect(plain.additionalHighlightStems == ["highlights-jsonc"])
    #expect(plain.shebangAliases.isEmpty)
    #expect(plain.additionalModelineIds.isEmpty)
    #expect(plain.lineComment == nil)
}

@Test func grammarProviderFallsBackToNilForOptionalQueries() {
    let grammar = StubGrammarProvider(grammarId: "swift")
    #expect(grammar.grammarId == "swift")
    #expect(grammar.treeSitterLanguage() == nil)
    #expect(grammar.highlightQueryURLs().isEmpty)
    #expect(grammar.injectionQueryURL() == nil)
    #expect(grammar.localsQueryURL() == nil)
    #expect(grammar.foldsQueryURL() == nil)
}

@Test func featureProviderDefaultsCoverPriorityTrustAndSelector() {
    let provider = StubFeatureProvider(id: "stub.defaults")
    #expect(provider.id == "stub.defaults")
    #expect(provider.priority == 0)
    #expect(provider.requiredTrust == .none)
    #expect(provider.selector == .any)
}

@Test func completionProviderUsesEmptyTriggerCharactersByDefault() async {
    let provider = StubCompletionProvider(id: "stub.completion")
    #expect(provider.triggerCharacters.isEmpty)

    let request = EditorCompletionRequest(
        context: EditorFeatureRequestContext(uri: nil, languageID: "swift"),
        position: .zero,
        prefix: "fo",
        isTypeContext: true,
        documentText: "let x = 1"
    )
    #expect(await provider.completions(for: request).isEmpty)
}

@Test func languageFeatureDTOsCarryAllFields() {
    let context = EditorFeatureRequestContext(
        uri: URL(fileURLWithPath: "/workspace/a.swift"),
        languageID: "swift",
        revision: 7
    )
    #expect(context.uri?.lastPathComponent == "a.swift")
    #expect(context.languageID == "swift")
    #expect(context.revision == 7)
    #expect(EditorFeatureRequestContext(uri: nil, languageID: "plain").revision == 0)

    let item = EditorCompletionItem(
        label: "foo",
        insertText: "foo()",
        detail: "func foo()",
        kind: .function,
        priority: 10
    )
    #expect(item.insertText == "foo()")
    #expect(item.detail == "func foo()")
    #expect(item.kind == .function)
    #expect(item.priority == 10)
    // insertText 缺省回退为 label。
    #expect(EditorCompletionItem(label: "bar").insertText == "bar")
    #expect(EditorCompletionItem(label: "bar").kind == .text)
    #expect(EditorCompletionItem(label: "bar").priority == 0)
    #expect(EditorCompletionItem(label: "bar").detail == nil)

    let hoverRequest = EditorHoverRequest(context: context, position: .zero, symbol: "foo")
    #expect(hoverRequest.symbol == "foo")
    #expect(hoverRequest.context == context)

    let section = EditorHoverSection(markdown: "**foo**", priority: 3, dedupeKey: "foo")
    #expect(section.markdown == "**foo**")
    #expect(section.priority == 3)
    #expect(section.dedupeKey == "foo")
    #expect(EditorHoverSection(markdown: "x").dedupeKey == nil)

    let textEdit = EditorURITextEdit(
        uri: URL(fileURLWithPath: "/workspace/a.swift"),
        edits: [EditorTextEdit(range: EditorRange(at: .zero), newText: "x")]
    )
    #expect(textEdit.edits.count == 1)

    let codeActionRequest = EditorCodeActionRequest(
        context: context,
        position: .zero,
        range: EditorRange(at: .zero),
        selectedText: nil
    )
    #expect(codeActionRequest.selectedText == nil)
    #expect(codeActionRequest.range.isEmpty)

    let action = EditorCodeActionItem(
        id: "fix",
        title: "Fix",
        kind: .refactorExtract,
        isPreferred: true,
        priority: 5,
        edit: EditorWorkspaceEdit(),
        textEdits: [textEdit],
        commandID: "editor.fix"
    )
    #expect(action.kind == .refactorExtract)
    #expect(action.isPreferred)
    #expect(action.priority == 5)
    #expect(action.edit != nil)
    #expect(action.textEdits.count == 1)
    #expect(action.commandID == "editor.fix")
    #expect(EditorCodeActionItem(id: "d", title: "Default").kind == .quickFix)

    let quickOpenRequest = EditorQuickOpenRequest(query: "foo", context: context)
    #expect(quickOpenRequest.query == "foo")

    let quickOpenItem = EditorQuickOpenItem(
        id: "q1",
        title: "foo",
        subtitle: "sub",
        systemImage: "swift",
        badge: "b",
        location: EditorLocation(uri: URL(fileURLWithPath: "/workspace/a.swift"), range: EditorRange(at: .zero))
    )
    #expect(quickOpenItem.subtitle == "sub")
    #expect(quickOpenItem.systemImage == "swift")
    #expect(quickOpenItem.badge == "b")
    #expect(quickOpenItem.location != nil)
    #expect(EditorQuickOpenItem(id: "q2", title: "bar").systemImage == "doc")
    #expect(EditorQuickOpenItem(id: "q2", title: "bar").location == nil)
}

@Test func commandAndSettingContributionsStoreDeclaredValues() {
    let command = EditorCommandContribution(
        id: EditorCommandID(rawValue: "editor.file.save"),
        title: "Save",
        category: "File"
    )
    #expect(command.id.rawValue == "editor.file.save")
    #expect(command.title == "Save")
    #expect(command.category == "File")
    #expect(EditorCommandContribution(id: EditorCommandID(rawValue: "x"), title: "X").category.isEmpty)

    let setting = EditorSettingContribution(key: EditorSettingKey(rawValue: "editor.tabSize"), title: "Tab Size")
    #expect(setting.key.rawValue == "editor.tabSize")
    #expect(setting.title == "Tab Size")
}

@MainActor
@Test func contributionBundleStampsValidatesAndChecksCompatibility() {
    let bundle = EditorContributionBundle(
        pluginID: "self.reported",
        apiVersion: EditorPluginAPIVersion(major: 2, minor: 0),
        generation: 0,
        languages: [
            EditorLanguageContribution(
                language: EditorLanguageDescriptor(
                    languageId: "swift",
                    displayName: "Swift",
                    fileExtensions: ["swift"]
                ),
                grammar: StubGrammarProvider(grammarId: "swift"),
                highlightContributors: [StubHighlightContributor(id: "hl")]
            )
        ],
        providers: [StubFeatureProvider(id: "p1")],
        commands: [EditorCommandContribution(id: EditorCommandID(rawValue: "c1"), title: "C1")],
        settings: [EditorSettingContribution(key: EditorSettingKey(rawValue: "k"), title: "K")],
        contextMenuProviders: [StubContextMenuProvider(id: "m1")]
    )

    #expect(bundle.validationIssues.isEmpty)
    #expect(bundle.isCompatible(with: EditorPluginAPIVersion(major: 2, minor: 0)))
    #expect(!bundle.isCompatible(with: EditorPluginAPIVersion(major: 1, minor: 0)))

    let stamped = bundle.stamped(pluginID: "host.verified", generation: 42)
    #expect(stamped.pluginID == "host.verified")
    #expect(stamped.generation == 42)
    #expect(stamped.languages.count == bundle.languages.count)
    #expect(stamped.providers.count == bundle.providers.count)
    #expect(stamped.commands.count == bundle.commands.count)
    #expect(stamped.settings.count == bundle.settings.count)
    #expect(stamped.contextMenuProviders.count == bundle.contextMenuProviders.count)
    #expect(bundle.pluginID == "self.reported")

    // 重复 id / 空语言 id 的校验。
    let duplicated = EditorContributionBundle(
        pluginID: "dup",
        languages: [
            EditorLanguageContribution(
                language: EditorLanguageDescriptor(languageId: "swift", displayName: "S", fileExtensions: [])
            ),
            EditorLanguageContribution(
                language: EditorLanguageDescriptor(languageId: "swift", displayName: "S", fileExtensions: [])
            ),
            EditorLanguageContribution(
                language: EditorLanguageDescriptor(languageId: "", displayName: "E", fileExtensions: [])
            ),
        ],
        providers: [StubFeatureProvider(id: "p"), StubFeatureProvider(id: "p")],
        commands: [
            EditorCommandContribution(id: EditorCommandID(rawValue: "c"), title: "C"),
            EditorCommandContribution(id: EditorCommandID(rawValue: "c"), title: "C"),
        ],
        contextMenuProviders: [
            StubContextMenuProvider(id: "m"),
            StubContextMenuProvider(id: "m"),
        ]
    )
    let issues = duplicated.validationIssues
    #expect(issues.count == 5)
    #expect(issues.contains { $0.hasPrefix("duplicate language ids") })
    #expect(issues.contains { $0.hasPrefix("duplicate provider ids") })
    #expect(issues.contains { $0.hasPrefix("duplicate command ids") })
    #expect(issues.contains("empty language id"))
    #expect(issues.contains { $0.hasPrefix("duplicate context menu provider ids") })

    // 默认参数构造。
    let minimal = EditorContributionBundle(pluginID: "min")
    #expect(minimal.apiVersion == .current)
    #expect(minimal.generation == 0)
    #expect(minimal.languages.isEmpty)
    #expect(minimal.providers.isEmpty)
    #expect(minimal.commands.isEmpty)
    #expect(minimal.settings.isEmpty)
    #expect(minimal.contextMenuProviders.isEmpty)
    #expect(minimal.validationIssues.isEmpty)
}

// MARK: - 服务协议与默认实现

@MainActor
@Test func commandProvidingConvenienceExecuteForwardsEmptyArguments() async throws {
    let provider = StubCommandProvider()
    let id = EditorCommandID(rawValue: "editor.file.save")

    try await provider.execute(id)
    #expect(provider.receivedArguments.count == 1)
    #expect(provider.receivedArguments.first?.0 == id)
    #expect(provider.receivedArguments.first?.1.isEmpty == true)

    try await provider.execute(id, arguments: [.string("payload")])
    #expect(provider.receivedArguments.count == 2)
    #expect(provider.receivedArguments.last?.1 == [.string("payload")])

    let presentation = provider.presentation(
        matching: "save",
        context: EditorCommandContext(document: nil)
    )
    #expect(presentation.id.rawValue == "stub")
    #expect(presentation.title == "save")
    #expect(presentation.isEnabled)
    #expect(presentation.category.isEmpty)
    #expect(presentation.keybindingLabel == nil)
    #expect(provider.keybinding(for: id, context: EditorCommandContext(document: nil)) == nil)
}

@MainActor
@Test func contextMenuContextAndItemsExposeSelectionAwareState() {
    let url = URL(fileURLWithPath: "/workspace/a.swift")
    let withSelection = EditorContextMenuContext(
        languageID: "swift",
        fileURL: url,
        projectRootPath: "/workspace",
        selectedText: "let x",
        documentText: "let x = 1",
        selection: NSRange(location: 0, length: 5),
        isEditorActive: true,
        isLargeFileMode: false
    )
    #expect(withSelection.languageID == "swift")
    #expect(withSelection.fileURL == url)
    #expect(withSelection.projectRootPath == "/workspace")
    #expect(withSelection.documentText == "let x = 1")
    #expect(withSelection.selection == NSRange(location: 0, length: 5))
    #expect(withSelection.isEditorActive)
    #expect(!withSelection.isLargeFileMode)
    #expect(withSelection.hasSelection)

    let emptySelection = EditorContextMenuContext(
        languageID: "swift",
        fileURL: nil,
        projectRootPath: nil,
        selectedText: "",
        documentText: nil,
        selection: nil,
        isEditorActive: false,
        isLargeFileMode: true
    )
    #expect(!emptySelection.hasSelection)

    let noSelection = EditorContextMenuContext(
        languageID: "swift",
        fileURL: nil,
        projectRootPath: nil,
        selectedText: nil,
        documentText: nil,
        selection: nil,
        isEditorActive: false,
        isLargeFileMode: true
    )
    #expect(!noSelection.hasSelection)

    var invoked = 0
    let item = EditorContextMenuItem(
        id: "menu.copy",
        title: "Copy",
        systemImage: "doc.on.doc",
        category: "Edit",
        order: 3,
        priority: 9,
        dedupeKey: "copy",
        isEnabled: true,
        requiresSelection: true
    ) {
        invoked += 1
    }
    #expect(item.id == "menu.copy")
    #expect(item.title == "Copy")
    #expect(item.systemImage == "doc.on.doc")
    #expect(item.category == "Edit")
    #expect(item.order == 3)
    #expect(item.priority == 9)
    #expect(item.dedupeKey == "copy")
    #expect(item.isEnabled)
    #expect(item.requiresSelection)
    item.action()
    #expect(invoked == 1)

    let minimalItem = EditorContextMenuItem(id: "m", title: "M", systemImage: "x") {}
    #expect(minimalItem.category == nil)
    #expect(minimalItem.order == 0)
    #expect(minimalItem.priority == 0)
    #expect(minimalItem.dedupeKey == nil)
    #expect(minimalItem.isEnabled)
    #expect(!minimalItem.requiresSelection)

    let provider = StubContextMenuProvider(id: "menu.provider")
    #expect(provider.id == "menu.provider")
    #expect(provider.provideItems(context: withSelection).isEmpty)
}

@Test func documentSymbolsStateExposesSymbolsAndLoadingFlag() {
    let state = EditorDocumentSymbolsState(symbols: [], isLoading: true)
    #expect(state.symbols.isEmpty)
    #expect(state.isLoading)
    #expect(EditorDocumentSymbolsState.empty.symbols.isEmpty)
    #expect(!EditorDocumentSymbolsState.empty.isLoading)
}

@MainActor
@Test func embeddedEditorOptionsAndDefaultForwarding() {
    let diagnostic = EditorEmbeddedDiagnostic(range: NSRange(location: 0, length: 3), severity: .error)
    #expect(diagnostic.range == NSRange(location: 0, length: 3))
    #expect(diagnostic.severity == .error)
    #expect(EditorEmbeddedDiagnostic(range: NSRange(location: 1, length: 0), severity: .warning).severity == .warning)

    #expect(EditorDocumentLimits.largeDocumentUTF16Threshold == 2_000_000)

    let options = EditorEmbeddedEditorOptions(
        languageID: "sql",
        isEditable: false,
        isSelectable: false,
        wrapLines: false,
        showGutter: false,
        fontSize: 13,
        useThemeBackground: false,
        completionProvider: StubCompletionProvider(id: "sql.completion"),
        foldRanges: { _ in [NSRange(location: 0, length: 4)] },
        diagnostics: { _ in [diagnostic] }
    )
    #expect(options.languageID == "sql")
    #expect(!options.isEditable)
    #expect(!options.isSelectable)
    #expect(!options.wrapLines)
    #expect(!options.showGutter)
    #expect(options.fontSize == 13)
    #expect(!options.useThemeBackground)
    #expect(options.completionProvider != nil)
    #expect(options.foldRanges?("").count == 1)
    #expect(options.diagnostics?("").count == 1)

    let defaults = EditorEmbeddedEditorOptions(languageID: "plain")
    #expect(defaults.isEditable)
    #expect(defaults.isSelectable)
    #expect(defaults.wrapLines)
    #expect(defaults.showGutter)
    #expect(defaults.fontSize == 0)
    #expect(defaults.useThemeBackground)
    #expect(defaults.completionProvider == nil)
    #expect(defaults.foldRanges == nil)
    #expect(defaults.diagnostics == nil)

    // 协议默认实现：带光标 / 带选区的重载转发到更简单的版本。
    let provider = StubEmbeddedEditorProvider()
    let text = Binding.constant("select 1")
    _ = provider.makeEmbeddedEditorView(text: text, options: defaults)
    #expect(provider.baseCallCount == 1)

    let cursor = Binding.constant(3)
    _ = provider.makeEmbeddedEditorView(text: text, options: defaults, cursorLocation: cursor)
    #expect(provider.baseCallCount == 2)

    let selection = Binding.constant(NSRange(location: 0, length: 6))
    _ = provider.makeEmbeddedEditorView(
        text: text,
        options: defaults,
        cursorLocation: cursor,
        selectionRange: selection
    )
    #expect(provider.baseCallCount == 3)
}

@Test func openOptionsExposeFocusAndRevealPolicies() {
    let defaults = EditorOpenOptions()
    #expect(defaults.focus == .activate)
    #expect(defaults.reveal == .minimal)

    let options = EditorOpenOptions(focus: .keepCurrent, reveal: .center)
    #expect(options.focus == .keepCurrent)
    #expect(options.reveal == .center)
    #expect(EditorOpenOptions(focus: .preview, reveal: .none).focus == .preview)
}

@Test func syntaxPaletteAndThemeContributionCarryStyles() {
    let plain = EditorSyntaxTextStyle(colorHex: "#FFFFFF")
    #expect(plain.colorHex == "#FFFFFF")
    #expect(!plain.bold)
    #expect(!plain.italic)

    let bold = EditorSyntaxTextStyle(colorHex: "#FF0000", bold: true, italic: true)
    #expect(bold.bold)
    #expect(bold.italic)
    #expect(EditorSyntaxTextStyle.color("#00FF00") == EditorSyntaxTextStyle(colorHex: "#00FF00"))

    let palette = EditorSyntaxPalette(
        text: plain,
        insertionPointHex: "#FFFFFF",
        invisibles: plain,
        backgroundHex: "#000000",
        lineHighlightHex: "#111111",
        selectionHex: "#222222",
        selectionAlpha: 0.5,
        keywords: bold,
        commands: bold,
        types: bold,
        attributes: bold,
        variables: plain,
        values: plain,
        numbers: plain,
        strings: plain,
        characters: plain,
        comments: plain
    )
    #expect(palette.text == plain)
    #expect(palette.insertionPointHex == "#FFFFFF")
    #expect(palette.invisibles == plain)
    #expect(palette.backgroundHex == "#000000")
    #expect(palette.lineHighlightHex == "#111111")
    #expect(palette.selectionHex == "#222222")
    #expect(palette.selectionAlpha == 0.5)
    #expect(palette.keywords == bold)
    #expect(palette.commands == bold)
    #expect(palette.types == bold)
    #expect(palette.attributes == bold)
    #expect(palette.variables == plain)
    #expect(palette.values == plain)
    #expect(palette.numbers == plain)
    #expect(palette.strings == plain)
    #expect(palette.characters == plain)
    #expect(palette.comments == plain)

    let defaultAlpha = EditorSyntaxPalette(
        text: plain,
        insertionPointHex: "#FFFFFF",
        invisibles: plain,
        backgroundHex: "#000000",
        lineHighlightHex: "#111111",
        selectionHex: "#222222",
        keywords: bold,
        commands: bold,
        types: bold,
        attributes: bold,
        variables: plain,
        values: plain,
        numbers: plain,
        strings: plain,
        characters: plain,
        comments: plain
    )
    #expect(defaultAlpha.selectionAlpha == 0.6)

    let contribution = EditorThemeContribution(
        id: "quill-dark",
        displayName: "Quill Dark",
        icon: "moon",
        isDark: true,
        palette: palette
    )
    #expect(contribution.id == "quill-dark")
    #expect(contribution.displayName == "Quill Dark")
    #expect(contribution.icon == "moon")
    #expect(contribution.isDark)
    #expect(contribution.palette == palette)
    #expect(EditorThemeContribution(id: "x", displayName: "X", isDark: false, palette: palette).icon == nil)
}

@Test func sourceControlModelsExposeChangeIdentityAndRepositoryFlag() {
    let uri = URL(fileURLWithPath: "/repo/Sources/a.swift")
    let change = EditorSCMChange(uri: uri, state: .modified, isStaged: true)
    #expect(change.id == uri.path)
    #expect(change.uri == uri)
    #expect(change.state == .modified)
    #expect(change.isStaged)

    let states: [EditorSCMChange.State] = [.modified, .added, .deleted, .renamed, .untracked, .conflicted]
    #expect(states.map(\.rawValue) == ["modified", "added", "deleted", "renamed", "untracked", "conflicted"])

    let status = EditorSCMStatus(repositoryRoot: URL(fileURLWithPath: "/repo"), changes: [change])
    #expect(status.isRepository)
    #expect(status.changes.count == 1)

    #expect(!EditorSCMStatus.none.isRepository)
    #expect(EditorSCMStatus.none.changes.isEmpty)
    #expect(EditorSCMStatus.none.repositoryRoot == nil)
}

// MARK: - 测试替身

private final class StubGrammarProvider: LanguageGrammarProviding {
    let grammarId: String

    init(grammarId: String) {
        self.grammarId = grammarId
    }

    func treeSitterLanguage() -> OpaquePointer? { nil }
    func highlightQueryURLs() -> [URL] { [] }
}

private final class StubFeatureProvider: EditorFeatureProvider, @unchecked Sendable {
    let id: String

    init(id: String) {
        self.id = id
    }
}

private final class StubCompletionProvider: EditorCompletionProvider, @unchecked Sendable {
    let id: String

    init(id: String) {
        self.id = id
    }

    func completions(for request: EditorCompletionRequest) async -> [EditorCompletionItem] { [] }
}

private final class StubHighlightProvider: EditorHighlightProvider {}

@MainActor
private final class StubHighlightContributor: EditorHighlightContributor {
    let id: String

    init(id: String) {
        self.id = id
    }

    func supports(languageId: String) -> Bool { true }
    func highlightProviders(for languageId: String) -> [any EditorHighlightProvider] { [StubHighlightProvider()] }
}

@MainActor
private final class StubContextMenuProvider: EditorContextMenuProviding {
    let id: String

    init(id: String) {
        self.id = id
    }

    func provideItems(context: EditorContextMenuContext) -> [EditorContextMenuItem] { [] }
}

@MainActor
private final class StubCommandProvider: EditorCommandProviding {
    var receivedArguments: [(EditorCommandID, [EditorCommandArgument])] = []

    func execute(_ id: EditorCommandID, arguments: [EditorCommandArgument]) async throws {
        receivedArguments.append((id, arguments))
    }

    func presentation(matching query: String, context: EditorCommandContext) -> EditorCommandPresentation {
        EditorCommandPresentation(id: EditorCommandID(rawValue: "stub"), title: query)
    }

    func keybinding(for commandID: EditorCommandID, context: EditorCommandContext) -> EditorKeybinding? { nil }
}

@MainActor
private final class StubEmbeddedEditorProvider: EditorEmbeddedEditorProviding {
    var baseCallCount = 0

    func makeEmbeddedEditorView(text: Binding<String>, options: EditorEmbeddedEditorOptions) -> AnyView {
        baseCallCount += 1
        return AnyView(EmptyView())
    }
}
