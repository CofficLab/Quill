#if canImport(XCTest)
import AppKit
import Combine
import EditorKernel
import EditorSource
import EditorTextView
import Foundation
import LanguageServerProtocol
import SwiftUI
import XCTest
@testable import EditorService

// MARK: - Stubs

@MainActor
private final class StubCompletionContributor: SuperEditorCompletionContributor {
    let id: String
    private let items: [EditorCompletionSuggestion]

    init(id: String, items: [EditorCompletionSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideSuggestions(context: EditorCompletionContext) async -> [EditorCompletionSuggestion] {
        items
    }
}

@MainActor
private final class StubHoverContributor: SuperEditorHoverContributor {
    let id: String
    private let items: [EditorHoverSuggestion]

    init(id: String, items: [EditorHoverSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideHover(context: EditorHoverContext) async -> [EditorHoverSuggestion] {
        items
    }
}

@MainActor
private final class StubHoverContentContributor: SuperEditorHoverContentContributor {
    let id: String
    private let items: [EditorHoverSuggestion]

    init(id: String, items: [EditorHoverSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideHoverContent(context: EditorHoverContext) async -> [EditorHoverSuggestion] {
        items
    }
}

@MainActor
private final class StubCodeActionContributor: SuperEditorCodeActionContributor {
    let id: String
    private let items: [EditorCodeActionSuggestion]

    init(id: String, items: [EditorCodeActionSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideCodeActions(context: EditorCodeActionContext) async -> [EditorCodeActionSuggestion] {
        items
    }
}

@MainActor
private final class StubCommandContributor: SuperEditorCommandContributor {
    let id: String
    private let items: [EditorCommandSuggestion]

    init(id: String, items: [EditorCommandSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideCommands(
        context: EditorCommandContext,
        state: EditorState,
        textView: TextView?
    ) -> [EditorCommandSuggestion] {
        items
    }
}

@MainActor
private final class StubContextMenuContributor: SuperEditorContextMenuContributor {
    let id: String
    private let items: [EditorContextMenuItemSuggestion]

    init(id: String, items: [EditorContextMenuItemSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideContextMenuItems(
        context: EditorCommandContext,
        state: EditorState,
        textView: TextView?
    ) -> [EditorContextMenuItemSuggestion] {
        items
    }
}

@MainActor
private final class StubGutterContributor: SuperEditorGutterDecorationContributor {    let id: String
    private let items: [EditorGutterDecorationSuggestion]

    init(id: String, items: [EditorGutterDecorationSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideGutterDecorations(
        context: EditorGutterDecorationContext,
        state: EditorState
    ) -> [EditorGutterDecorationSuggestion] {
        items
    }
}

extension StubGutterContributor: SuperEditorDecorationContributor {}

@MainActor
private final class StubPanelContributor: SuperEditorPanelContributor {
    let id: String
    private let items: [EditorPanelSuggestion]

    init(id: String, items: [EditorPanelSuggestion]) {
        self.id = id
        self.items = items
    }

    func providePanels(state: EditorState) -> [EditorPanelSuggestion] {
        items
    }
}

@MainActor
private final class StubSheetContributor: SuperEditorSheetContributor {
    let id: String
    private let items: [EditorSheetSuggestion]

    init(id: String, items: [EditorSheetSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideSheets(state: EditorState) -> [EditorSheetSuggestion] {
        items
    }
}

@MainActor
private final class StubSettingsContributor: SuperEditorSettingsContributor {
    let id: String
    private let items: [EditorSettingsItemSuggestion]

    init(id: String, items: [EditorSettingsItemSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideSettingsItems(state: EditorSettingsState) -> [EditorSettingsItemSuggestion] {
        items
    }
}

@MainActor
private final class StubStatusItemContributor: SuperEditorStatusItemContributor {
    let id: String
    private let items: [EditorStatusItemSuggestion]

    init(id: String, items: [EditorStatusItemSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideStatusItems(state: EditorState) -> [EditorStatusItemSuggestion] {
        items
    }
}

@MainActor
private final class StubQuickOpenContributor: SuperEditorQuickOpenContributor {
    let id: String
    private let items: [EditorQuickOpenItemSuggestion]

    init(id: String, items: [EditorQuickOpenItemSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideQuickOpenItems(
        query: String,
        state: EditorState
    ) async -> [EditorQuickOpenItemSuggestion] {
        items
    }
}

@MainActor
private final class StubToolbarContributor: SuperEditorToolbarContributor {
    let id: String
    private let items: [EditorToolbarItemSuggestion]

    init(id: String, items: [EditorToolbarItemSuggestion]) {
        self.id = id
        self.items = items
    }

    func provideToolbarItems(state: EditorState) -> [EditorToolbarItemSuggestion] {
        items
    }
}

@MainActor
private final class StubInteractionContributor: SuperEditorInteractionContributor {
    let id: String
    private(set) var textDidChangeCount = 0
    private(set) var selectionDidChangeCount = 0

    init(id: String) {
        self.id = id
    }

    func onTextDidChange(
        context: EditorInteractionContext,
        state: EditorState,
        controller: TextViewController
    ) async {
        textDidChangeCount += 1
    }

    func onSelectionDidChange(
        context: EditorInteractionContext,
        state: EditorState,
        controller: TextViewController
    ) async {
        selectionDidChangeCount += 1
    }
}

@MainActor
private final class StubHighlightContributor: SuperEditorHighlightProviderContributor {
    let id: String
    private let supportedLanguageIds: Set<String>

    init(id: String, supportedLanguageIds: Set<String>) {
        self.id = id
        self.supportedLanguageIds = supportedLanguageIds
    }

    func supports(languageId: String) -> Bool {
        supportedLanguageIds.contains(languageId)
    }

    func provideHighlightProviders(languageId: String) -> [any HighlightProviding] {
        []
    }
}

@MainActor
private final class StubProjectContextCapability: SuperEditorProjectContextCapability {
    let id: String
    let priority: Int
    private let handles: Bool
    private(set) var closedCount = 0

    init(id: String, priority: Int, handles: Bool = true) {
        self.id = id
        self.priority = priority
        self.handles = handles
    }

    func canHandleProject(at path: String?) -> Bool { handles }

    func projectOpened(at path: String) async {}
    func projectClosed() { closedCount += 1 }
    func resyncProjectContext() async {}
    func makeEditorContextSnapshot(currentFileURL: URL?) -> EditorProjectContextSnapshot? { nil }
    func updateLatestEditorSnapshot(_ snapshot: EditorProjectContextSnapshot?) {}
}

@MainActor
private final class StubLanguageIntegrationCapability: SuperEditorLanguageIntegrationCapability {
    let id: String
    let priority: Int
    private let supportedLanguageIds: Set<String>

    init(id: String, priority: Int, supportedLanguageIds: Set<String>) {
        self.id = id
        self.priority = priority
        self.supportedLanguageIds = supportedLanguageIds
    }

    func supports(languageId: String, projectPath: String?) -> Bool {
        supportedLanguageIds.contains(languageId)
    }

    func workspaceFolders(for languageId: String, projectPath: String) -> [EditorWorkspaceFolder]? { nil }
    func initializationOptions(for languageId: String, projectPath: String) -> [String: String]? { nil }
}

@MainActor
private final class StubSemanticCapability: SuperEditorSemanticCapability {
    let id: String
    let priority: Int
    private let handles: Bool

    init(id: String, priority: Int, handles: Bool = true) {
        self.id = id
        self.priority = priority
        self.handles = handles
    }

    func canHandle(uri: String?) -> Bool { handles }

    func inspectCurrentFileContext(uri: String?) -> EditorSemanticAvailabilityReport { .empty }

    func preflightMessage(
        uri: String?,
        operation: String,
        symbolName: String?,
        strength: EditorSemanticPreflightStrength
    ) -> String? { nil }

    func preflightError(
        uri: String?,
        operation: String,
        symbolName: String?,
        strength: EditorSemanticPreflightStrength
    ) -> EditorLanguageFeatureError? { nil }
}

@MainActor
private final class StubThemeContributor: SuperEditorThemeContributor {
    let id: String
    let displayName: String
    let icon: String?
    let isDark: Bool

    init(id: String, displayName: String, icon: String? = nil, isDark: Bool = false) {
        self.id = id
        self.displayName = displayName
        self.icon = icon
        self.isDark = isDark
    }

    func createTheme() -> EditorTheme {
        EditorThemeAdapter.fallbackTheme()
    }
}

@MainActor
private final class StubSemanticTokenProvider: SuperEditorSemanticTokenProvider {
    func setUp(textView: TextView, codeLanguage: EditorLanguageContext) {}
    func setEnabled(_ enabled: Bool) {}
    func scheduleViewportRefresh() {}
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

// MARK: - Tests

/// 覆盖 EditorExtensionRegistry 的注册 / 撤回、聚合去重、能力选择与 provider 查询。
@MainActor
final class EditorExtensionRegistryCoverageTests: XCTestCase {

    private func makeState(_ registry: EditorExtensionRegistry) -> EditorState {
        EditorState(editorExtensions: registry)
    }

    private var commandContext: EditorCommandContext {
        EditorCommandContext(languageId: "swift", hasSelection: false, line: 0, character: 0)
    }

    private func command(_ id: String, order: Int = 0, isEnabled: Bool = true) -> EditorCommandSuggestion {
        EditorCommandSuggestion(
            id: id,
            title: id,
            systemImage: "circle",
            order: order,
            isEnabled: isEnabled,
            action: {}
        )
    }

    // MARK: - installedPlugins

    func testRecordInstalledPluginsSortsByOrderThenID() {
        let registry = EditorExtensionRegistry()

        registry.recordInstalledPlugins([
            EditorInstalledPluginRecord(id: "b", displayName: "B", description: "", order: 1, isConfigurable: false),
            EditorInstalledPluginRecord(id: "a", displayName: "A", description: "", order: 1, isConfigurable: true),
            EditorInstalledPluginRecord(id: "z", displayName: "Z", description: "", order: 0, isConfigurable: false),
        ])

        XCTAssertEqual(registry.installedPlugins.map(\.id), ["z", "a", "b"])

        registry.recordInstalledPlugins([])
        XCTAssertTrue(registry.installedPlugins.isEmpty)
    }

    // MARK: - rail outline

    func testRailOutlineRegistration() {
        let registry = EditorExtensionRegistry()
        XCTAssertNil(registry.railOutlineRegistration(for: "swift"))

        registry.registerRailOutlineProvider(
            languageId: "swift",
            tabID: "outline",
            title: "Outline",
            systemImage: "list.bullet",
            makeView: { AnyView(EmptyView()) }
        )

        let registration = registry.railOutlineRegistration(for: "swift")
        XCTAssertEqual(registration?.tabID, "outline")
        XCTAssertEqual(registration?.title, "Outline")
        XCTAssertEqual(registration?.systemImage, "list.bullet")
        XCTAssertNil(registry.railOutlineRegistration(for: "python"))
    }

    // MARK: - register / unregister

    func testRegisterAndUnregisterCompletionContributor() async {
        let registry = EditorExtensionRegistry()
        let context = EditorCompletionContext(
            languageId: "swift",
            line: 0,
            character: 0,
            prefix: "fo",
            isTypeContext: false
        )

        // 空 registry → 空结果
        let empty = await registry.completionSuggestions(for: context)
        XCTAssertTrue(empty.isEmpty)

        let contributor = StubCompletionContributor(
            id: "c1",
            items: [
                EditorCompletionSuggestion(label: "foo", insertText: "foo", detail: nil, priority: 10),
                EditorCompletionSuggestion(label: "FOO", insertText: "FOO", detail: nil, priority: 5),
                EditorCompletionSuggestion(label: "bar", insertText: "bar", detail: nil, priority: 1),
            ]
        )
        registry.registerCompletionContributor(contributor)
        // 重复 id 被忽略
        registry.registerCompletionContributor(contributor)

        let merged = await registry.completionSuggestions(for: context)
        // 去重按小写 label，优先级高者胜出
        XCTAssertEqual(merged.map(\.label), ["foo", "bar"])
        XCTAssertEqual(merged.first?.priority, 10)

        registry.unregisterCompletionContributor(id: "c1")
        let afterRemoval = await registry.completionSuggestions(for: context)
        XCTAssertTrue(afterRemoval.isEmpty)
    }

    func testRegisterAndUnregisterHoverContributors() async {
        let registry = EditorExtensionRegistry()
        let context = EditorHoverContext(languageId: "swift", line: 0, character: 0, symbol: "foo")

        let empty = await registry.hoverSuggestions(for: context)
        XCTAssertTrue(empty.isEmpty)

        let hover = StubHoverContributor(
            id: "h1",
            items: [
                EditorHoverSuggestion(markdown: "doc", priority: 10),
                EditorHoverSuggestion(markdown: "  doc  ", priority: 5),
                EditorHoverSuggestion(markdown: "   ", priority: 100),
            ]
        )
        let hoverContent = StubHoverContentContributor(
            id: "hc1",
            items: [EditorHoverSuggestion(markdown: "extra", priority: 1, dedupeKey: "extra")]
        )
        registry.registerHoverContributor(hover)
        registry.registerHoverContributor(hover)
        registry.registerHoverContentContributor(hoverContent)
        registry.registerHoverContentContributor(hoverContent)

        let merged = await registry.hoverSuggestions(for: context)
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged.first?.markdown, "doc")
        XCTAssertEqual(merged.last?.dedupeKey, "extra")

        registry.unregisterHoverContributor(id: "h1")
        let afterRemoval = await registry.hoverSuggestions(for: context)
        XCTAssertEqual(afterRemoval.map(\.markdown), ["extra"])
    }

    func testRegisterAndUnregisterCodeActionContributor() async {
        let registry = EditorExtensionRegistry()
        let context = EditorCodeActionContext(
            languageId: "swift",
            line: 0,
            character: 0,
            selectedText: nil
        )

        let empty = await registry.codeActionSuggestions(for: context)
        XCTAssertTrue(empty.isEmpty)

        let contributor = StubCodeActionContributor(
            id: "ca1",
            items: [
                EditorCodeActionSuggestion(id: "Fix", title: "Fix", command: "fix", priority: 3),
                EditorCodeActionSuggestion(id: "fix", title: "fix", command: "fix", priority: 1),
                EditorCodeActionSuggestion(id: "", title: "blank", command: "", priority: 9),
            ]
        )
        registry.registerCodeActionContributor(contributor)
        registry.registerCodeActionContributor(contributor)

        let merged = await registry.codeActionSuggestions(for: context)
        // 空 id 被丢弃，同名 id 去重
        XCTAssertEqual(merged.map(\.id), ["Fix"])

        registry.unregisterCodeActionContributor(id: "ca1")
        let afterRemoval = await registry.codeActionSuggestions(for: context)
        XCTAssertTrue(afterRemoval.isEmpty)
    }

    func testCommandContributorRegistrationAndDedup() {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)

        XCTAssertTrue(
            registry.commandSuggestions(for: commandContext, state: state, textView: nil).isEmpty
        )
        XCTAssertEqual(registry.commandContributorsCount, 0)

        let contributor = StubCommandContributor(
            id: "cmd1",
            items: [command("b", order: 1), command("A", order: 1), command("a", order: 2)]
        )
        registry.registerCommandContributor(contributor)
        registry.registerCommandContributor(contributor)
        XCTAssertEqual(registry.commandContributorsCount, 1)

        let suggestions = registry.commandSuggestions(for: commandContext, state: state, textView: nil)
        XCTAssertEqual(suggestions.map(\.id), ["A", "b"])

        registry.unregisterCommandContributor(id: "cmd1")
        XCTAssertEqual(registry.commandContributorsCount, 0)
    }

    func testContextMenuContributorMergesCommandsAndFiltersDisabled() {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)

        let commandContributor = StubCommandContributor(
            id: "cmd",
            items: [command("enabled", order: 1), command("disabled", order: 2, isEnabled: false)]
        )
        let menuContributor = StubContextMenuContributor(
            id: "menu",
            items: [
                EditorContextMenuItemSuggestion(
                    id: "custom",
                    title: "Custom",
                    systemImage: "star",
                    order: 3,
                    isEnabled: true,
                    action: {}
                ),
                EditorContextMenuItemSuggestion(
                    id: "custom-disabled",
                    title: "Custom Disabled",
                    systemImage: "star",
                    order: 4,
                    isEnabled: false,
                    action: {}
                ),
            ]
        )

        registry.registerCommandContributor(commandContributor)
        registry.registerContextMenuContributor(menuContributor)
        registry.registerContextMenuContributor(menuContributor)

        let items = registry.contextMenuSuggestions(for: commandContext, state: state, textView: nil)
        XCTAssertEqual(Set(items.map(\.id)), ["enabled", "custom"])

        registry.unregisterContextMenuContributor(id: "menu")
        let afterRemoval = registry.contextMenuSuggestions(for: commandContext, state: state, textView: nil)
        XCTAssertEqual(afterRemoval.map(\.id), ["enabled"])
    }

    func testGutterDecorationContributorAggregation() {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)
        let context = EditorGutterDecorationContext(
            languageId: "swift",
            currentLine: 1,
            visibleLineRange: 0..<10,
            renderLineRange: 0..<10,
            isLargeFileMode: false
        )

        XCTAssertTrue(registry.gutterDecorationSuggestions(for: context, state: state).isEmpty)

        let contributor = StubGutterContributor(
            id: "g1",
            items: [
                EditorGutterDecorationSuggestion(
                    id: "dup",
                    line: 2,
                    lane: 0,
                    kind: .diagnostic(.warning),
                    priority: 5
                ),
                EditorGutterDecorationSuggestion(
                    id: "DUP",
                    line: 2,
                    lane: 0,
                    kind: .diagnostic(.error),
                    priority: 9
                ),
                EditorGutterDecorationSuggestion(
                    id: "other",
                    line: 1,
                    lane: 1,
                    kind: .gitChange(.added),
                    priority: 1
                ),
            ]
        )
        registry.registerGutterDecorationContributor(contributor)
        registry.registerGutterDecorationContributor(contributor)
        // 兼容别名入口
        registry.registerDecorationContributor(contributor)

        let suggestions = registry.gutterDecorationSuggestions(for: context, state: state)
        XCTAssertEqual(suggestions.count, 2)
        XCTAssertEqual(suggestions.first?.line, 1)
        XCTAssertEqual(suggestions.last?.kind, .diagnostic(.error))
    }

    func testPanelAndSheetSuggestions() {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)

        XCTAssertTrue(registry.panelSuggestions(state: state).isEmpty)
        XCTAssertTrue(registry.sheetSuggestions(state: state).isEmpty)

        let panelContributor = StubPanelContributor(
            id: "p1",
            items: [
                EditorPanelSuggestion(
                    id: "sheet-panel",
                    title: "Sheet",
                    systemImage: "square",
                    placement: .sheet,
                    order: 1,
                    isPresented: { _ in false },
                    onDismiss: { _ in },
                    content: { _ in AnyView(EmptyView()) }
                ),
                EditorPanelSuggestion(
                    id: "bottom-panel",
                    title: "Bottom",
                    systemImage: "rectangle",
                    placement: .bottom,
                    order: 2,
                    isPresented: { _ in false },
                    onDismiss: { _ in },
                    content: { _ in AnyView(EmptyView()) }
                ),
            ]
        )
        let sheetContributor = StubSheetContributor(
            id: "s1",
            items: [
                EditorSheetSuggestion(
                    id: "sheet-panel",
                    order: 1,
                    isPresented: { _ in false },
                    onDismiss: { _ in },
                    content: { _ in AnyView(EmptyView()) }
                )
            ]
        )

        registry.registerPanelContributor(panelContributor)
        registry.registerPanelContributor(panelContributor)
        registry.registerSheetContributor(sheetContributor)
        registry.registerSheetContributor(sheetContributor)

        XCTAssertEqual(registry.panelSuggestions(state: state).count, 2)

        let sheets = registry.sheetSuggestions(state: state)
        // panel 的 sheet + sheet contributor 同 id → 去重成一个
        XCTAssertEqual(sheets.map(\.id), ["sheet-panel"])
    }

    func testSettingsSuggestions() {
        let registry = EditorExtensionRegistry()
        XCTAssertTrue(registry.settingsSuggestions(state: EditorSettingsState.shared).isEmpty)

        let contributor = StubSettingsContributor(
            id: "set1",
            items: [
                EditorSettingsItemSuggestion(
                    id: "b",
                    sectionTitle: "Editor",
                    title: "B",
                    order: 1,
                    content: { _ in AnyView(EmptyView()) }
                ),
                EditorSettingsItemSuggestion(
                    id: "a",
                    sectionTitle: "Editor",
                    title: "A",
                    order: 1,
                    content: { _ in AnyView(EmptyView()) }
                ),
            ]
        )
        registry.registerSettingsContributor(contributor)
        registry.registerSettingsContributor(contributor)

        let items = registry.settingsSuggestions(state: EditorSettingsState.shared)
        XCTAssertEqual(items.map(\.id), ["a", "b"])
    }

    func testStatusItemAndToolbarSuggestions() {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)

        XCTAssertTrue(registry.statusItemSuggestions(state: state).isEmpty)
        XCTAssertTrue(registry.toolbarItemSuggestions(state: state).isEmpty)

        let statusContributor = StubStatusItemContributor(
            id: "st1",
            items: [
                EditorStatusItemSuggestion(
                    id: "center",
                    order: 1,
                    placement: .toolbarCenter,
                    content: { _ in AnyView(EmptyView()) }
                ),
                EditorStatusItemSuggestion(
                    id: "trailing",
                    order: 2,
                    placement: .toolbarTrailing,
                    content: { _ in AnyView(EmptyView()) }
                ),
                EditorStatusItemSuggestion(
                    id: "title",
                    order: 3,
                    placement: .titleTrailing,
                    content: { _ in AnyView(EmptyView()) }
                ),
            ]
        )
        registry.registerStatusItemContributor(statusContributor)
        registry.registerStatusItemContributor(statusContributor)

        XCTAssertEqual(registry.statusItemSuggestions(state: state).count, 3)

        // toolbar 只收 center / trailing 两个 placement（titleTrailing 被排除）
        XCTAssertEqual(registry.toolbarItemSuggestions(state: state).map(\.id), ["center", "trailing"])
    }

    func testToolbarContributorItemsAreMerged() {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)

        let toolbarContributor = StubToolbarContributor(
            id: "tb1",
            items: [
                EditorToolbarItemSuggestion(
                    id: "extra",
                    order: 1,
                    placement: .trailing,
                    content: { _ in AnyView(EmptyView()) }
                )
            ]
        )
        registry.registerToolbarContributor(toolbarContributor)
        registry.registerToolbarContributor(toolbarContributor)

        XCTAssertEqual(registry.toolbarItemSuggestions(state: state).map(\.id), ["extra"])
    }

    func testQuickOpenSuggestionsRequireNonBlankQuery() async {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)

        let contributor = StubQuickOpenContributor(
            id: "q1",
            items: [
                EditorQuickOpenItemSuggestion(
                    id: "file",
                    sectionTitle: "Files",
                    title: "File",
                    subtitle: nil,
                    systemImage: "doc",
                    order: 1,
                    isEnabled: true,
                    action: {}
                ),
                EditorQuickOpenItemSuggestion(
                    id: "disabled",
                    sectionTitle: "Files",
                    title: "Disabled",
                    subtitle: nil,
                    systemImage: "doc",
                    order: 2,
                    isEnabled: false,
                    action: {}
                ),
            ]
        )
        registry.registerQuickOpenContributor(contributor)
        registry.registerQuickOpenContributor(contributor)

        let blank = await registry.quickOpenSuggestions(matching: "   ", state: state)
        XCTAssertTrue(blank.isEmpty)

        let results = await registry.quickOpenSuggestions(matching: " file ", state: state)
        XCTAssertEqual(results.map(\.id), ["file"])

        registry.unregisterQuickOpenContributor(id: "q1")
        let afterRemoval = await registry.quickOpenSuggestions(matching: "file", state: state)
        XCTAssertTrue(afterRemoval.isEmpty)
    }

    func testInteractionContributorsRun() async {
        let registry = EditorExtensionRegistry()
        let state = makeState(registry)
        let controller = JumpToDefinitionTestSupport.makeController(content: "let a = 1\n")

        // 空 registry → 直接返回
        await registry.runInteractionTextDidChange(
            context: EditorInteractionContext(languageId: "swift", line: 0, character: 0, typedCharacter: nil),
            state: state,
            controller: controller
        )

        let contributor = StubInteractionContributor(id: "i1")
        registry.registerInteractionContributor(contributor)
        registry.registerInteractionContributor(contributor)

        await registry.runInteractionTextDidChange(
            context: EditorInteractionContext(languageId: "swift", line: 0, character: 0, typedCharacter: "a"),
            state: state,
            controller: controller
        )
        await registry.runInteractionSelectionDidChange(
            context: EditorInteractionContext(languageId: "swift", line: 0, character: 0, typedCharacter: nil),
            state: state,
            controller: controller
        )

        XCTAssertEqual(contributor.textDidChangeCount, 1)
        XCTAssertEqual(contributor.selectionDidChangeCount, 1)
    }

    // MARK: - Highlight provider contributors

    func testHighlightProviderContributorRegistrationAndCacheInvalidation() {
        let registry = EditorExtensionRegistry()

        XCTAssertTrue(registry.highlightProviders(for: "swift").isEmpty)

        let contributor = StubHighlightContributor(id: "hp1", supportedLanguageIds: ["swift"])
        registry.registerHighlightProviderContributor(contributor)
        registry.registerHighlightProviderContributor(contributor)

        XCTAssertTrue(registry.highlightProviders(for: "swift").isEmpty)
        XCTAssertTrue(registry.highlightProviders(for: "python").isEmpty)

        registry.unregisterHighlightProviderContributor(id: "hp1")
        registry.unregisterHighlightProviderContributor(id: "missing")
        XCTAssertTrue(registry.highlightProviders(for: "swift").isEmpty)
    }

    // MARK: - Capabilities

    func testProjectContextCapabilityBestMatch() {
        let registry = EditorExtensionRegistry()
        XCTAssertNil(registry.projectContextCapability(for: "/tmp/project"))

        let low = StubProjectContextCapability(id: "low", priority: 1)
        let high = StubProjectContextCapability(id: "high", priority: 9)
        let skipped = StubProjectContextCapability(id: "skipped", priority: 99, handles: false)
        registry.registerProjectContextCapability(low)
        registry.registerProjectContextCapability(low)
        registry.registerProjectContextCapability(high)
        registry.registerProjectContextCapability(skipped)

        XCTAssertEqual(registry.projectContextCapability(for: "/tmp/project")?.id, "high")

        registry.closeAllProjectContexts()
        XCTAssertEqual(low.closedCount, 1)
        XCTAssertEqual(high.closedCount, 1)
        XCTAssertEqual(skipped.closedCount, 1)
    }

    func testLanguageIntegrationCapabilityBestMatch() {
        let registry = EditorExtensionRegistry()
        XCTAssertNil(registry.languageIntegrationCapability(for: "swift", projectPath: "/tmp"))

        let low = StubLanguageIntegrationCapability(
            id: "low",
            priority: 1,
            supportedLanguageIds: ["swift"]
        )
        let high = StubLanguageIntegrationCapability(
            id: "high",
            priority: 5,
            supportedLanguageIds: ["swift"]
        )
        registry.registerLanguageIntegrationCapability(low)
        registry.registerLanguageIntegrationCapability(low)
        registry.registerLanguageIntegrationCapability(high)

        XCTAssertEqual(
            registry.languageIntegrationCapability(for: "swift", projectPath: "/tmp")?.id,
            "high"
        )
        XCTAssertNil(registry.languageIntegrationCapability(for: "python", projectPath: "/tmp"))
    }

    func testSemanticCapabilityBestMatch() {
        let registry = EditorExtensionRegistry()
        XCTAssertNil(registry.semanticCapability(for: "file:///tmp/a.swift"))

        let low = StubSemanticCapability(id: "low", priority: 1)
        let high = StubSemanticCapability(id: "high", priority: 7)
        registry.registerSemanticCapability(low)
        registry.registerSemanticCapability(low)
        registry.registerSemanticCapability(high)

        XCTAssertEqual(registry.semanticCapability(for: "file:///tmp/a.swift")?.id, "high")
    }

    // MARK: - LSP client / providers

    func testLSPClientRegistration() {
        let registry = EditorExtensionRegistry()
        XCTAssertNil(registry.editorLSPClient)

        let client = NullLSPClient()
        registry.registerSuperEditorLSPClient(client)
        XCTAssertTrue(registry.editorLSPClient === client)
    }

    func testLSPProviderRegistrationAndQuery() {
        let registry = EditorExtensionRegistry()

        XCTAssertNil(registry.signatureHelpProvider)
        XCTAssertNil(registry.inlayHintProvider)
        XCTAssertNil(registry.documentHighlightProvider)
        XCTAssertNil(registry.codeActionProvider)
        XCTAssertNil(registry.workspaceSymbolProvider)
        XCTAssertNil(registry.callHierarchyProvider)
        XCTAssertNil(registry.foldingRangeProvider)
        XCTAssertNil(registry.documentSymbolProvider)
        XCTAssertNil(registry.semanticTokenProvider)
        XCTAssertNil(registry.diagnosticsProvider)

        let signatureHelp = NullSignatureHelpProvider()
        let inlayHint = NullInlayHintProvider()
        let documentHighlight = NullDocumentHighlightProvider()
        let codeAction = NullCodeActionProvider()
        let workspaceSymbol = NullWorkspaceSymbolProvider()
        let callHierarchy = NullCallHierarchyProvider()
        let foldingRange = NullFoldingRangeProvider()
        let documentSymbol = NullDocumentSymbolProvider()
        let semanticToken = StubSemanticTokenProvider()
        let diagnostics = NullDiagnosticsProvider()

        registry.registerSignatureHelpProvider(signatureHelp)
        registry.registerInlayHintProvider(inlayHint)
        registry.registerDocumentHighlightProvider(documentHighlight)
        registry.registerCodeActionProvider(codeAction)
        registry.registerWorkspaceSymbolProvider(workspaceSymbol)
        registry.registerCallHierarchyProvider(callHierarchy)
        registry.registerFoldingRangeProvider(foldingRange)
        registry.registerDocumentSymbolProvider(documentSymbol)
        registry.registerSemanticTokenProvider(semanticToken)
        registry.registerDiagnosticsProvider(diagnostics)

        XCTAssertTrue(registry.signatureHelpProvider === signatureHelp)
        XCTAssertTrue(registry.inlayHintProvider === inlayHint)
        XCTAssertTrue(registry.documentHighlightProvider === documentHighlight)
        XCTAssertTrue(registry.codeActionProvider === codeAction)
        XCTAssertTrue(registry.workspaceSymbolProvider === workspaceSymbol)
        XCTAssertTrue(registry.callHierarchyProvider === callHierarchy)
        XCTAssertTrue(registry.foldingRangeProvider === foldingRange)
        XCTAssertTrue(registry.documentSymbolProvider === documentSymbol)
        XCTAssertTrue(registry.semanticTokenProvider === semanticToken)
        XCTAssertTrue(registry.diagnosticsProvider === diagnostics)

        let set = registry.lspProviderSet()
        XCTAssertTrue(set.signatureHelpProvider === signatureHelp)
        XCTAssertTrue(set.inlayHintProvider === inlayHint)
        XCTAssertTrue(set.documentHighlightProvider === documentHighlight)
        XCTAssertTrue(set.codeActionProvider === codeAction)
        XCTAssertTrue(set.workspaceSymbolProvider === workspaceSymbol)
        XCTAssertTrue(set.callHierarchyProvider === callHierarchy)
        XCTAssertTrue(set.foldingRangeProvider === foldingRange)
        XCTAssertTrue(set.documentSymbolProvider === documentSymbol)
        XCTAssertTrue(set.semanticTokenProvider === semanticToken)
        XCTAssertTrue(set.diagnosticsProvider === diagnostics)
    }

    // MARK: - Themes

    func testThemeContributorRegistrationSortingAndReplacement() {
        let registry = EditorExtensionRegistry()
        XCTAssertTrue(registry.allThemes().isEmpty)
        XCTAssertNil(registry.theme(for: "dark"))

        let zulu = StubThemeContributor(id: "zulu", displayName: "Zulu", isDark: true)
        let alpha = StubThemeContributor(id: "alpha", displayName: "Alpha")
        registry.registerThemeContributor(zulu)
        registry.registerThemeContributor(zulu)
        registry.registerThemeContributor(alpha)

        XCTAssertEqual(registry.allThemes().map(\.id), ["alpha", "zulu"])
        XCTAssertEqual(registry.theme(for: "zulu")?.displayName, "Zulu")

        let replacement = StubThemeContributor(id: "zulu", displayName: "Aardvark", isDark: false)
        registry.registerOrReplaceThemeContributor(replacement)
        XCTAssertEqual(registry.allThemes().map(\.id), ["zulu", "alpha"])
        XCTAssertEqual(registry.theme(for: "zulu")?.displayName, "Aardvark")

        let brandNew = StubThemeContributor(id: "brand", displayName: "Brand")
        registry.registerOrReplaceThemeContributor(brandNew)
        XCTAssertEqual(registry.allThemes().count, 3)

        registry.unregisterThemeContributor(id: "alpha")
        XCTAssertNil(registry.theme(for: "alpha"))
    }

    // MARK: - Language registry passthrough

    func testLanguageRegistryPassthrough() {
        let registry = EditorExtensionRegistry()
        XCTAssertTrue(registry.languageRegistry === LanguageRegistry.shared)
    }
}
#endif
