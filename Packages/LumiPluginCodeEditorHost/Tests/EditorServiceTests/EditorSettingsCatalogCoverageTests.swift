#if canImport(XCTest)
import EditorKernel
import EditorLanguageRuntime
import Foundation
import SwiftUI
import XCTest
@testable import EditorService

/// 覆盖 EditorSettingsCatalog / EditorSettingsSettingRows / EditorSettingsState 的只读路径。
///
/// 注意：这里刻意只读取状态、不写入属性，避免把配置持久化到真实用户目录。
@MainActor
final class EditorSettingsCatalogCoverageTests: XCTestCase {

    private func makeState() -> EditorSettingsState {
        EditorSettingsState()
    }

    func testBuiltinSectionsExposeStableIdentifiers() {
        let sections = EditorSettingsCatalog.builtInSections()

        XCTAssertEqual(sections.map(\.id), ["editor.typography", "editor.display", "editor.save-pipeline"])
        XCTAssertTrue(sections.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(sections.allSatisfy { ($0.subtitle?.isEmpty == false) })

        let entryIDs = sections.flatMap { (section: EditorSettingsCatalogSection) in
            section.entries.map { (entry: EditorSettingsCatalogEntry) in entry.id }
        }
        XCTAssertEqual(entryIDs, [
            "editor.font-size",
            "editor.tab-width",
            "editor.use-spaces",
            "editor.wrap-lines",
            "editor.minimap",
            "editor.line-numbers",
            "editor.folding",
            "editor.render-whitespace",
            "editor.format-on-save",
            "editor.organize-imports-on-save",
            "editor.fix-all-on-save",
            "editor.trim-trailing-whitespace",
            "editor.insert-final-newline",
        ])
    }

    func testBuiltinEntriesExposeKeywordsAndSubtitles() {
        let entries = EditorSettingsCatalog.builtInSections().flatMap(\.entries)

        XCTAssertTrue(entries.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(entries.allSatisfy { !$0.keywords.isEmpty })
        XCTAssertTrue(entries.allSatisfy { ($0.subtitle?.isEmpty == false) })
    }

    func testEveryBuiltinEntryContentClosureBuildsAView() {
        let state = makeState()
        var builtCount = 0

        for section in EditorSettingsCatalog.builtInSections() {
            for entry in section.entries {
                let view = entry.content(state)
                XCTAssertNotNil(view)
                builtCount += 1
            }
        }

        XCTAssertEqual(builtCount, 13)
    }

    func testRenderWhitespaceEntryReflectsUnsupportedBackend() {
        let state = makeState()
        let entry = EditorSettingsCatalog.builtInSections()
            .flatMap(\.entries)
            .first { $0.id == "editor.render-whitespace" }

        XCTAssertNotNil(entry)
        XCTAssertFalse(state.supportsRenderWhitespace)
        XCTAssertNotNil(entry?.content(state))
    }

    // MARK: - Setting rows

    func testToggleSettingRowBuildsBody() {
        var value = false
        let row = EditorToggleSettingRow(
            title: "Title",
            subtitle: "Subtitle",
            isOn: Binding(get: { value }, set: { value = $0 })
        )
        XCTAssertNotNil(row.body)
    }

    func testStepperSettingRowBuildsBody() {
        var value = 12
        let row = EditorStepperSettingRow(
            title: "Title",
            subtitle: "Subtitle",
            value: Binding(get: { value }, set: { value = $0 }),
            range: 10...28
        )
        XCTAssertNotNil(row.body)
    }

    func testSegmentedSettingRowBuildsBody() {
        var value = 4
        let row = EditorSegmentedSettingRow(
            title: "Title",
            subtitle: "Subtitle",
            selection: Binding(get: { value }, set: { value = $0 }),
            options: [2, 4, 8]
        )
        XCTAssertNotNil(row.body)
    }

    func testReadOnlySettingRowBuildsBody() {
        let row = EditorReadOnlySettingRow(title: "Title", subtitle: "Subtitle", badge: "Unavailable")
        XCTAssertNotNil(row.body)
    }
}

/// 覆盖 EditorSettingsState 的只读计算属性与作用域切换。
@MainActor
final class EditorSettingsStateCoverageTests: XCTestCase {

    func testScopeSelectionCasesAndTitles() {
        XCTAssertEqual(EditorSettingsScopeSelection.allCases.map(\.rawValue), ["global", "workspace", "language"])
        XCTAssertEqual(EditorSettingsScopeSelection.global.id, "global")
        XCTAssertEqual(EditorSettingsScopeSelection.global.title, "Global")
        XCTAssertEqual(EditorSettingsScopeSelection.workspace.title, "Workspace")
        XCTAssertEqual(EditorSettingsScopeSelection.language.title, "Language")
    }

    func testGlobalScopeDisablesScopedOverrideEditing() {
        let state = EditorSettingsState()
        state.selectedScope = .global

        XCTAssertFalse(state.canEditScopedOverrides)
        XCTAssertEqual(state.activeOverrideScopeLabel, "Global settings apply to every editor.")
        XCTAssertNil(state.currentWorkspacePath)
    }

    func testWorkspaceScopeWithoutWorkspacePathFallsBackToHint() {
        let state = EditorSettingsState()
        state.selectedScope = .workspace

        XCTAssertFalse(state.canEditScopedOverrides)
        XCTAssertEqual(state.activeOverrideScopeLabel, "Open a workspace to edit workspace overrides.")
    }

    func testWorkspaceScopeWithWorkspacePathEnablesScopedOverrides() {
        let state = EditorSettingsState(currentWorkspacePathProvider: { "/tmp/workspace" })
        state.selectedScope = .workspace

        XCTAssertTrue(state.canEditScopedOverrides)
        XCTAssertEqual(state.activeOverrideScopeLabel, "/tmp/workspace")
        XCTAssertEqual(state.currentWorkspacePath, "/tmp/workspace")
    }

    func testLanguageScopeUsesSelectedLanguageID() {
        let state = EditorSettingsState()
        state.selectedLanguageID = "go"
        state.selectedScope = .language

        XCTAssertTrue(state.canEditScopedOverrides)
        XCTAssertEqual(state.activeOverrideScopeLabel, "go")
    }

    func testContributedSettingsAndLanguagesAreEmptyWithoutRegistry() {
        let state = EditorSettingsState()

        XCTAssertTrue(state.contributedSettings.isEmpty)
        XCTAssertTrue(state.availableLanguageIDs.isEmpty)
    }

    func testConfigureRegistryExposesContributedSettingsAndLanguages() {
        let state = EditorSettingsState()
        let registry = EditorExtensionRegistry()
        registry.registerSettingsContributor(StubSettingsContributor())
        registry.registerLanguage(
            EditorLanguageDescriptor(
                languageId: "coverage-lang",
                displayName: "Coverage",
                fileExtensions: ["cov"],
                highlightLanguageId: "coverage"
            )
        )
        state.configureRegistry(registry)

        XCTAssertEqual(state.contributedSettings.map(\.id), ["coverage.setting"])
        XCTAssertTrue(state.availableLanguageIDs.contains("coverage-lang"))
    }

    func testRestoreKeepsScopedOverrideDraftConsistent() {
        let state = EditorSettingsState()
        state.restore()

        state.selectedScope = .global
        XCTAssertFalse(state.scopedTabWidthEnabled)
        XCTAssertFalse(state.scopedUseSpacesEnabled)
        XCTAssertFalse(state.scopedWrapLinesEnabled)
        XCTAssertFalse(state.scopedFormatOnSaveEnabled)
    }
}

@MainActor
private final class StubSettingsContributor: SuperEditorSettingsContributor {
    let id = "coverage.settings"

    func provideSettingsItems(state: EditorSettingsState) -> [EditorSettingsItemSuggestion] {
        [
            EditorSettingsItemSuggestion(
                id: "coverage.setting",
                sectionTitle: "Coverage",
                title: "Coverage Setting",
                order: 0,
                content: { _ in AnyView(EmptyView()) }
            ),
        ]
    }
}
#endif
