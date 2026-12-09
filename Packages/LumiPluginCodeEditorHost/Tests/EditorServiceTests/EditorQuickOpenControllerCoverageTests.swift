#if canImport(XCTest)
import EditorKernel
import EditorSource
import Foundation
import LanguageServerProtocol
import ProviderEditor
import XCTest
@testable import EditorService

/// 覆盖 EditorQuickOpenController / EditorSettingsQuickOpenController。
@MainActor
final class EditorQuickOpenControllerCoverageTests: XCTestCase {

    // MARK: - parse

    func testParseEmptyQueryDefaultsToFiles() {
        let controller = EditorQuickOpenController()
        let query = controller.parse("   ")

        XCTAssertEqual(query.scope, .files)
        XCTAssertEqual(query.searchText, "")
        XCTAssertFalse(query.hasExplicitScope)
        XCTAssertNil(query.line)
        XCTAssertNil(query.column)
    }

    func testParseLineQueryWithoutColumn() {
        let controller = EditorQuickOpenController()
        let query = controller.parse(":42")

        XCTAssertEqual(query.scope, .line)
        XCTAssertEqual(query.line, 42)
        XCTAssertNil(query.column)
    }

    // MARK: - fileSuggestions

    func testFileSuggestionsListsRecentEditorsForEmptyQuery() {
        let controller = EditorQuickOpenController()
        let root = "/tmp/QuickOpenCoverage"
        let context = EditorQuickOpenFileContext(
            projectRootPath: root,
            currentFileURL: URL(fileURLWithPath: "\(root)/Sources/Current.swift")
        )

        let openEditors = [
            makeOpenEditor(fileURL: nil, title: "Untitled", isActive: false, recentRank: 0),
            makeOpenEditor(
                fileURL: URL(fileURLWithPath: "\(root)/Sources/Alpha.swift"),
                title: "Alpha.swift",
                isPinned: true,
                isActive: true,
                recentRank: 1
            ),
            makeOpenEditor(
                fileURL: URL(fileURLWithPath: "\(root)/Sources/Beta.swift"),
                title: "Beta.swift",
                isActive: false,
                recentRank: 0
            ),
        ]

        var opened: [(URL, CursorPosition?, Bool)] = []
        let suggestions = controller.fileSuggestions(
            for: controller.parse(""),
            context: context,
            openEditors: openEditors,
            onOpenFile: { url, cursor, reveal in opened.append((url, cursor, reveal)) }
        )

        XCTAssertEqual(suggestions.count, 2)
        XCTAssertTrue(suggestions.allSatisfy { (item: EditorQuickOpenItemSuggestion) in item.sectionTitle == "Recent Files" })
        XCTAssertEqual(suggestions.first?.title, "Alpha.swift")
        XCTAssertEqual(suggestions.first?.subtitle, "Sources/Alpha.swift")
        XCTAssertEqual(suggestions.map(\.order), [0, 1])
        XCTAssertTrue(suggestions.allSatisfy { (item: EditorQuickOpenItemSuggestion) in item.isEnabled })

        suggestions[0].action()
        XCTAssertEqual(opened.count, 1)
        XCTAssertEqual(opened[0].0.lastPathComponent, "Alpha.swift")
        XCTAssertNil(opened[0].1)
        XCTAssertFalse(opened[0].2)
    }

    func testFileSuggestionsFiltersRecentEditorsByQuery() {
        let controller = EditorQuickOpenController()
        let root = "/tmp/QuickOpenCoverageFilter"
        let context = EditorQuickOpenFileContext(projectRootPath: root, currentFileURL: nil)

        let openEditors = [
            makeOpenEditor(
                fileURL: URL(fileURLWithPath: "\(root)/Alpha.swift"),
                title: "Alpha.swift",
                recentRank: 0
            ),
            makeOpenEditor(
                fileURL: URL(fileURLWithPath: "\(root)/Beta.swift"),
                title: "Beta.swift",
                recentRank: 1
            ),
        ]

        let suggestions = controller.fileSuggestions(
            for: controller.parse("alph"),
            context: context,
            openEditors: openEditors,
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(suggestions.map(\.title), ["Alpha.swift"])
        XCTAssertEqual(suggestions.first?.sectionTitle, "Files")
    }

    func testFileSuggestionsUsesInjectedFileSearchAndSkipsDirectories() {
        let root = "/tmp/QuickOpenCoverageSearch"
        var captured: (String, String, Int)?
        let controller = EditorQuickOpenController(fileSearch: { query, path, limit in
            captured = (query, path, limit)
            return [
                FileResult(name: "Gamma.swift", path: "\(path)/Gamma.swift", relativePath: "Gamma.swift", isDirectory: false, score: 50),
                FileResult(name: "Sources", path: "\(path)/Sources", relativePath: "Sources", isDirectory: true, score: 90),
                FileResult(name: "Package.swift", path: "\(path)/Package.swift", relativePath: "Package.swift", isDirectory: false, score: 10),
            ]
        })

        let suggestions = controller.fileSuggestions(
            for: controller.parse("g"),
            context: EditorQuickOpenFileContext(projectRootPath: root, currentFileURL: nil),
            openEditors: [],
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(captured?.0, "g")
        XCTAssertEqual(captured?.1, root)
        XCTAssertEqual(captured?.2, 40)

        XCTAssertFalse(suggestions.contains { $0.title == "Sources" })
        XCTAssertEqual(suggestions.map(\.title), ["Gamma.swift", "Package.swift"])
        XCTAssertEqual(suggestions.first?.systemImage, "doc")
        // Package.swift 有工程文件优先级加成与专属图标
        XCTAssertEqual(suggestions.last?.systemImage, "shippingbox")
    }

    func testFileSuggestionsFallsBackToCurrentFileDirectoryWhenProjectRootMissing() {
        let controller = EditorQuickOpenController()
        var capturedPath: String?
        let searching = EditorQuickOpenController(fileSearch: { _, path, _ in
            capturedPath = path
            return []
        })

        _ = controller.fileSuggestions(
            for: controller.parse("x"),
            context: EditorQuickOpenFileContext(
                projectRootPath: "   ",
                currentFileURL: URL(fileURLWithPath: "/tmp/FallbackDir/File.swift")
            ),
            openEditors: [],
            onOpenFile: { _, _, _ in }
        )

        _ = searching.fileSuggestions(
            for: searching.parse("x"),
            context: EditorQuickOpenFileContext(
                projectRootPath: "   ",
                currentFileURL: URL(fileURLWithPath: "/tmp/FallbackDir/File.swift")
            ),
            openEditors: [],
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(capturedPath, "/tmp/FallbackDir")
    }

    func testFileSuggestionsSkipsProjectSearchWhenQueryIsEmpty() {
        var searchCallCount = 0
        let controller = EditorQuickOpenController(fileSearch: { _, _, _ in
            searchCallCount += 1
            return []
        })

        _ = controller.fileSuggestions(
            for: controller.parse(""),
            context: EditorQuickOpenFileContext(projectRootPath: "/tmp/root", currentFileURL: nil),
            openEditors: [],
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(searchCallCount, 0)
    }

    func testFileSuggestionsAddsParentBadgeForDuplicateTitles() {
        let controller = EditorQuickOpenController()
        let root = "/tmp/QuickOpenCoverageDup"
        let openEditors = [
            makeOpenEditor(
                fileURL: URL(fileURLWithPath: "\(root)/Sources/Same.swift"),
                title: "Same.swift",
                recentRank: 0
            ),
            makeOpenEditor(
                fileURL: URL(fileURLWithPath: "\(root)/Tests/Same.swift"),
                title: "Same.swift",
                recentRank: 1
            ),
        ]

        let suggestions = controller.fileSuggestions(
            for: controller.parse(""),
            context: EditorQuickOpenFileContext(projectRootPath: root, currentFileURL: nil),
            openEditors: openEditors,
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(suggestions.count, 2)
        XCTAssertEqual(Set(suggestions.compactMap(\.badge)), ["Sources", "Tests"])
    }

    func testFileSuggestionsMergesRecentEditorAndSearchResultForSamePath() {
        let root = "/tmp/QuickOpenCoverageMerge"
        let sharedURL = URL(fileURLWithPath: "\(root)/Shared.swift")
        let controller = EditorQuickOpenController(fileSearch: { _, path, _ in
            [FileResult(name: "Shared.swift", path: "\(path)/Shared.swift", relativePath: "Shared.swift", isDirectory: false, score: 100)]
        })

        let suggestions = controller.fileSuggestions(
            for: controller.parse("shared"),
            context: EditorQuickOpenFileContext(projectRootPath: root, currentFileURL: nil),
            openEditors: [
                makeOpenEditor(fileURL: sharedURL, title: "Shared.swift", isActive: true, recentRank: 0),
            ],
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(suggestions.count, 1)
        XCTAssertEqual(suggestions.first?.id, "file:\(sharedURL.standardizedFileURL.path)")
    }

    // MARK: - documentSymbolSuggestions

    func testDocumentSymbolSuggestionsFlattensChildrenAndInvokesAction() {
        let controller = EditorQuickOpenController()
        let child = makeSymbol(id: "Parent/child", name: "child", detail: "Int", kind: .property, line: 2)
        let parent = makeSymbol(
            id: "Parent",
            name: "Parent",
            detail: "struct",
            kind: .struct,
            line: 0,
            children: [child]
        )

        var opened: [EditorDocumentSymbolItem] = []
        let suggestions = controller.documentSymbolSuggestions(
            for: controller.parse("@"),
            symbols: [parent],
            onOpenSymbol: { opened.append($0) }
        )

        XCTAssertEqual(suggestions.count, 2)
        XCTAssertEqual(suggestions.map(\.title), ["Parent", "child"])
        XCTAssertEqual(suggestions.map(\.sectionTitle), ["Document Symbols", "Document Symbols"])
        XCTAssertEqual(suggestions[0].badge, "Struct")
        XCTAssertEqual(suggestions[1].badge, "Property")
        XCTAssertEqual(suggestions[0].subtitle, "L1 · struct")
        XCTAssertEqual(suggestions[1].subtitle, "L3 · Int")
        XCTAssertEqual(suggestions.map(\.order), [0, 1])

        suggestions[1].action()
        XCTAssertEqual(opened.map(\.name), ["child"])
    }

    func testDocumentSymbolSuggestionsFiltersByNameIdAndDetail() {
        let controller = EditorQuickOpenController()
        let symbols = [
            makeSymbol(id: "Alpha", name: "Alpha", detail: "AlphaDetail", kind: .function, line: 1),
            makeSymbol(id: "Beta", name: "Beta", detail: nil, kind: .class, line: 2),
        ]

        let byName = controller.documentSymbolSuggestions(
            for: controller.parse("@ alp"),
            symbols: symbols,
            onOpenSymbol: { _ in }
        )
        XCTAssertEqual(byName.map(\.title), ["Alpha"])

        let byId = controller.documentSymbolSuggestions(
            for: controller.parse("@ beta"),
            symbols: symbols,
            onOpenSymbol: { _ in }
        )
        XCTAssertEqual(byId.map(\.title), ["Beta"])

        let byDetail = controller.documentSymbolSuggestions(
            for: controller.parse("@ alphadetail"),
            symbols: symbols,
            onOpenSymbol: { _ in }
        )
        XCTAssertEqual(byDetail.map(\.title), ["Alpha"])

        let none = controller.documentSymbolSuggestions(
            for: controller.parse("@ zzz"),
            symbols: symbols,
            onOpenSymbol: { _ in }
        )
        XCTAssertTrue(none.isEmpty)
    }

    func testDocumentSymbolSuggestionsBadgeCoversSymbolKindNames() {
        let controller = EditorQuickOpenController()
        let kinds: [(SymbolKind, String)] = [
            (.class, "Class"),
            (.struct, "Struct"),
            (.interface, "Interface"),
            (.enum, "Enum"),
            (.enumMember, "Member"),
            (.function, "Function"),
            (.method, "Method"),
            (.property, "Property"),
            (.field, "Field"),
            (.variable, "Variable"),
            (.constant, "Constant"),
            (.namespace, "Namespace"),
            (.module, "Module"),
            (.constructor, "Init"),
            (.typeParameter, "Symbol"),
        ]

        let symbols = kinds.enumerated().map { index, entry in
            makeSymbol(id: "sym-\(index)", name: "sym\(index)", detail: nil, kind: entry.0, line: index)
        }

        let suggestions = controller.documentSymbolSuggestions(
            for: controller.parse("@"),
            symbols: symbols,
            onOpenSymbol: { _ in }
        )

        XCTAssertEqual(suggestions.map(\.badge), kinds.map(\.1))
    }

    // MARK: - lineSuggestions

    func testLineSuggestionsBuildsGoToLineEntry() {
        let controller = EditorQuickOpenController()
        let fileURL = URL(fileURLWithPath: "/tmp/QuickOpenCoverageLine/File.swift")

        var opened: [(URL, CursorPosition?, Bool)] = []
        let suggestions = controller.lineSuggestions(
            for: controller.parse(":12:7"),
            currentFileURL: fileURL,
            fileName: "File.swift",
            relativeFilePath: "Sources/File.swift",
            onOpenFile: { url, cursor, reveal in opened.append((url, cursor, reveal)) }
        )

        XCTAssertEqual(suggestions.count, 1)
        let suggestion = suggestions[0]
        XCTAssertEqual(suggestion.sectionTitle, "Go to Line")
        XCTAssertEqual(suggestion.title, "Line 12, Column 7")
        XCTAssertEqual(suggestion.subtitle, "File.swift")
        XCTAssertEqual(suggestion.badge, "Sources/File.swift")
        XCTAssertEqual(suggestion.order, 0)
        XCTAssertTrue(suggestion.isEnabled)

        suggestion.action()
        XCTAssertEqual(opened.count, 1)
        XCTAssertEqual(opened[0].0, fileURL)
        XCTAssertTrue(opened[0].2)
        XCTAssertEqual(opened[0].1?.start.line, 12)
        XCTAssertEqual(opened[0].1?.start.column, 7)
    }

    func testLineSuggestionsClampsColumnAndHandlesEmptyFileName() {
        let controller = EditorQuickOpenController()
        let fileURL = URL(fileURLWithPath: "/tmp/QuickOpenCoverageLine/Other.swift")

        let suggestions = controller.lineSuggestions(
            for: controller.parse(":5"),
            currentFileURL: fileURL,
            fileName: "",
            relativeFilePath: "Other.swift",
            onOpenFile: { _, _, _ in }
        )

        XCTAssertEqual(suggestions.first?.title, "Line 5, Column 1")
        XCTAssertEqual(suggestions.first?.subtitle, "Other.swift")
    }

    func testLineSuggestionsReturnsEmptyWithoutFileOrValidLine() {
        let controller = EditorQuickOpenController()

        XCTAssertTrue(
            controller.lineSuggestions(
                for: controller.parse(":12"),
                currentFileURL: nil,
                fileName: "File.swift",
                relativeFilePath: "File.swift",
                onOpenFile: { _, _, _ in }
            ).isEmpty
        )

        XCTAssertTrue(
            controller.lineSuggestions(
                for: controller.parse(":0"),
                currentFileURL: URL(fileURLWithPath: "/tmp/File.swift"),
                fileName: "File.swift",
                relativeFilePath: "File.swift",
                onOpenFile: { _, _, _ in }
            ).isEmpty
        )

        XCTAssertTrue(
            controller.lineSuggestions(
                for: controller.parse("plain"),
                currentFileURL: URL(fileURLWithPath: "/tmp/File.swift"),
                fileName: "File.swift",
                relativeFilePath: "File.swift",
                onOpenFile: { _, _, _ in }
            ).isEmpty
        )
    }

    // MARK: - Helpers

    private func makeOpenEditor(
        fileURL: URL?,
        title: String,
        isDirty: Bool = false,
        isPinned: Bool = false,
        isActive: Bool = false,
        recentRank: Int?
    ) -> EditorOpenEditorItem {
        EditorOpenEditorItem(
            sessionID: UUID(),
            fileURL: fileURL,
            title: title,
            isDirty: isDirty,
            isPinned: isPinned,
            isActive: isActive,
            recentActivationRank: recentRank
        )
    }

    private func makeSymbol(
        id: String,
        name: String,
        detail: String?,
        kind: SymbolKind,
        line: Int,
        children: [EditorDocumentSymbolItem] = []
    ) -> EditorDocumentSymbolItem {
        let range = LSPRange(
            start: Position(line: line, character: 0),
            end: Position(line: line, character: 1)
        )
        return EditorDocumentSymbolItem(
            id: id,
            name: name,
            detail: detail,
            kind: kind,
            range: range,
            selectionRange: range,
            children: children
        )
    }
}

/// 覆盖 EditorSettingsQuickOpenController。
@MainActor
final class EditorSettingsQuickOpenControllerCoverageTests: XCTestCase {

    func testEmptyQueryProducesNoSuggestions() {
        let controller = EditorSettingsQuickOpenController()
        XCTAssertTrue(controller.suggestions(matching: "   ").isEmpty)
    }

    func testSuggestionsMatchBuiltinSettingsAndInvokeHook() {
        let previousHook = EditorSettingsLifecycle.onQuickOpenSettingSelected
        defer { EditorSettingsLifecycle.onQuickOpenSettingSelected = previousHook }

        var receivedQueries: [String] = []
        EditorSettingsLifecycle.onQuickOpenSettingSelected = { receivedQueries.append($0) }

        let controller = EditorSettingsQuickOpenController()
        let suggestions = controller.suggestions(matching: "Font Size")

        XCTAssertFalse(suggestions.isEmpty)
        let suggestion = try? XCTUnwrap(suggestions.first)
        XCTAssertEqual(suggestion?.sectionTitle, "Settings")
        XCTAssertEqual(suggestion?.systemImage, "slider.horizontal.3")
        XCTAssertEqual(suggestion?.order, 0)
        XCTAssertTrue(suggestion?.isEnabled ?? false)
        XCTAssertTrue(suggestion?.id.hasPrefix("setting.") ?? false)
        XCTAssertEqual(suggestion?.metadata.priority, 60)

        suggestion?.action()
        XCTAssertEqual(receivedQueries, ["Font Size"])
    }

    func testSuggestionsAreSortedByTitle() {
        let controller = EditorSettingsQuickOpenController()
        let suggestions = controller.suggestions(matching: "Save")

        let titles = suggestions.map(\.title)
        XCTAssertEqual(titles, titles.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
    }

    func testSuggestionsReturnEmptyForUnknownQuery() {
        let controller = EditorSettingsQuickOpenController()
        XCTAssertTrue(controller.suggestions(matching: "zzz-nonexistent-setting").isEmpty)
    }
}
#endif
