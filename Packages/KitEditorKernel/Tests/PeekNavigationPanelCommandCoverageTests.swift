import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖 peek / navigation / panel 模型与策略 / 快捷键目录 / 命令模型。
@Suite("Peek, navigation, panel and command coverage")
struct PeekNavigationPanelCommandCoverageTests {

    private func makeLocation(_ uri: String, line: Int = 0, character: Int = 0) -> Location {
        Location(
            uri: uri,
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: line, character: character + 1)
            )
        )
    }

    private func makeDiagnostic(startLine: Int, startChar: Int, endLine: Int, endChar: Int) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: startLine, character: startChar),
                end: Position(line: endLine, character: endChar)
            ),
            severity: .warning,
            code: nil,
            codeDescription: nil,
            source: nil,
            message: "msg",
            tags: nil,
            relatedInformation: nil
        )
    }

    private func makePanelSnapshot(allPresented: Bool) -> EditorPanelSnapshot {
        EditorPanelSnapshot(
            isOpenEditorsPanelPresented: allPresented,
            isOutlinePanelPresented: allPresented,
            isProblemsPanelPresented: allPresented,
            isReferencePanelPresented: allPresented,
            isWorkspaceSearchPresented: allPresented,
            isWorkspaceSymbolSearchPresented: allPresented,
            isCallHierarchyPresented: allPresented
        )
    }

    // MARK: - EditorPeekController

    @MainActor
    @Test("EditorPeekMode exposes distinct titles")
    func peekModeTitles() {
        #expect(EditorPeekMode.definition.title == "Peek Definition")
        #expect(EditorPeekMode.references.title == "Peek References")
    }

    @MainActor
    @Test("buildDefinitionPresentation returns nil for unusable locations")
    func peekDefinitionNil() {
        let controller = EditorPeekController()
        #expect(controller.buildDefinitionPresentation(
            location: makeLocation("not-a-uri"),
            currentFileURL: nil,
            projectRootPath: nil,
            currentContent: nil
        ) == nil)
    }

    @MainActor
    @Test("buildDefinitionPresentation reads preview from current content")
    func peekDefinitionFromCurrentContent() {
        let controller = EditorPeekController()
        let url = URL(fileURLWithPath: "/tmp/project/a.swift")
        let presentation = controller.buildDefinitionPresentation(
            location: makeLocation(url.absoluteString, line: 1, character: 2),
            currentFileURL: url,
            projectRootPath: "/tmp/project",
            currentContent: "first\n  second  \nthird"
        )
        #expect(presentation?.mode == .definition)
        #expect(presentation?.items.count == 1)
        #expect(presentation?.items.first?.preview == "second")
        #expect(presentation?.items.first?.title == "a.swift")
        #expect(presentation?.items.first?.subtitle.hasSuffix(":2:3") == true)
        #expect(presentation?.items.first?.badgeText == "Definition")
        #expect(presentation?.items.first?.target.highlightLine == true)
        #expect(presentation?.summary == presentation?.items.first?.subtitle)
    }

    @MainActor
    @Test("buildDefinitionPresentation reports unavailable and blank previews")
    func peekDefinitionPreviewFallbacks() throws {
        let controller = EditorPeekController()
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("peek-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let file = root.appendingPathComponent("a.swift")
        try "alpha\n\nbeta".write(to: file, atomically: true, encoding: .utf8)

        // 读盘：空行 -> "Blank line"
        let blank = controller.buildDefinitionPresentation(
            location: makeLocation(file.absoluteString, line: 1, character: 0),
            currentFileURL: nil,
            projectRootPath: root.path,
            currentContent: nil
        )
        #expect(blank?.items.first?.preview == "Blank line")

        // 读盘：正常行
        let normal = controller.buildDefinitionPresentation(
            location: makeLocation(file.absoluteString, line: 0, character: 0),
            currentFileURL: nil,
            projectRootPath: root.path,
            currentContent: nil
        )
        #expect(normal?.items.first?.preview == "alpha")

        // 文件不存在 -> "Preview unavailable"
        let missing = controller.buildDefinitionPresentation(
            location: makeLocation(root.appendingPathComponent("missing.swift").absoluteString),
            currentFileURL: nil,
            projectRootPath: root.path,
            currentContent: nil
        )
        #expect(missing?.items.first?.preview == "Preview unavailable")
    }

    @MainActor
    @Test("buildReferencesPresentation summarises results")
    func peekReferences() {
        let controller = EditorPeekController()
        let url = URL(fileURLWithPath: "/tmp/project/a.swift")

        let withItems = controller.buildReferencesPresentation(
            locations: [makeLocation(url.absoluteString, line: 0, character: 0)],
            currentFileURL: url,
            relativeFilePath: "a.swift",
            projectRootPath: "/tmp/project",
            currentContent: "alpha"
        )
        #expect(withItems.mode == .references)
        #expect(withItems.summary == "1 results")
        #expect(withItems.items.first?.badgeText == "Reference")
        #expect(withItems.items.first?.target.highlightLine == false)

        let empty = controller.buildReferencesPresentation(
            locations: [],
            currentFileURL: url,
            relativeFilePath: "a.swift",
            projectRootPath: nil,
            currentContent: nil
        )
        #expect(empty.items.isEmpty)
        #expect(empty.summary == "a.swift")

        let unusable = controller.buildReferencesPresentation(
            locations: [makeLocation("not-a-uri")],
            currentFileURL: url,
            relativeFilePath: "a.swift",
            projectRootPath: nil,
            currentContent: nil
        )
        #expect(unusable.items.isEmpty)
        #expect(unusable.summary == "a.swift")
    }

    // MARK: - EditorNavigationController

    @Test("resolve handles every navigation request case")
    func navigationResolve() {
        let url = URL(fileURLWithPath: "/tmp/a.swift")
        let target = EditorCursorPosition(start: EditorCursorLocation(line: 2, column: 3), end: nil)

        let reference = ReferenceResult(
            url: url,
            line: 7,
            column: 4,
            path: "a.swift",
            preview: "let a = 1"
        )
        let resolvedReference = EditorNavigationController.resolve(.reference(reference))
        #expect(resolvedReference.url == url)
        #expect(resolvedReference.target.start == EditorCursorLocation(line: 7, column: 4))
        #expect(resolvedReference.target.end == nil)
        #expect(resolvedReference.highlightLine == false)

        let symbol = EditorNavigationController.resolve(.workspaceSymbol(url, target))
        #expect(symbol.url == url)
        #expect(symbol.target == target)
        #expect(symbol.highlightLine == false)

        let hierarchy = EditorNavigationController.resolve(.callHierarchyItem(url, target))
        #expect(hierarchy.target == target)
        #expect(hierarchy.highlightLine == false)

        let definition = EditorNavigationController.resolve(.definition(url, target, highlightLine: true))
        #expect(definition.highlightLine == true)
    }

    @Test("cursorPositions handles point and ranged diagnostics")
    func cursorPositions() {
        let point = EditorNavigationController.cursorPositions(
            for: makeDiagnostic(startLine: 0, startChar: 0, endLine: 0, endChar: 0)
        )
        #expect(point.count == 1)
        #expect(point[0].start == EditorCursorLocation(line: 1, column: 1))
        #expect(point[0].end == nil)

        let ranged = EditorNavigationController.cursorPositions(
            for: makeDiagnostic(startLine: 1, startChar: 2, endLine: 1, endChar: 9)
        )
        #expect(ranged[0].end == EditorCursorLocation(line: 2, column: 10))
    }

    @Test("resolvedDefinitionTarget handles missing content and out-of-range lines")
    func resolvedDefinitionTargetBranches() {
        let target = EditorCursorPosition(start: EditorCursorLocation(line: 0, column: 5), end: nil)

        // 未高亮：原样返回
        #expect(EditorNavigationController.resolvedDefinitionTarget(
            from: target, highlightLine: false, content: "abc"
        ) == target)

        // 无内容：退化到列范围
        let noContent = EditorNavigationController.resolvedDefinitionTarget(
            from: target, highlightLine: true, content: nil
        )
        #expect(noContent.start.line == 1)
        #expect(noContent.start.column == 1)
        #expect(noContent.end?.column == 5)

        // 正常行
        let normal = EditorNavigationController.resolvedDefinitionTarget(
            from: target, highlightLine: true, content: "abc"
        )
        #expect(normal.start == EditorCursorLocation(line: 1, column: 1))
        #expect(normal.end == EditorCursorLocation(line: 1, column: 4))

        // 行号越界：clamp 到最后一行
        let clamped = EditorNavigationController.resolvedDefinitionTarget(
            from: EditorCursorPosition(start: EditorCursorLocation(line: 99, column: 1), end: nil),
            highlightLine: true,
            content: "one\ntwo"
        )
        #expect(clamped.start.line == 99)
        #expect(clamped.end?.column == 4)
    }

    // MARK: - Panel models / policies

    @Test("EditorBottomPanelKind exposes titles, icons and sort order")
    func bottomPanelKind() {
        let kinds = EditorBottomPanelKind.allCases
        #expect(kinds.map(\.title).allSatisfy { !$0.isEmpty })
        #expect(Set(kinds.map(\.icon)).count == kinds.count)
        #expect(kinds.map(\.sortOrder) == [0, 1, 2, 3, 4])
        #expect(EditorBottomPanelKind.problems.title == "Problems")
        #expect(EditorBottomPanelKind.references.title == "References")
        #expect(EditorBottomPanelKind.searchResults.title == "Search")
        #expect(EditorBottomPanelKind.workspaceSymbols.title == "Workspace Symbols")
        #expect(EditorBottomPanelKind.callHierarchy.title == "Call Hierarchy")
        #expect(EditorBottomPanelKind.callHierarchy.icon == "point.3.connected.trianglepath.dotted")
    }

    @Test("EditorPanelSnapshot stores every flag")
    func panelSnapshot() {
        let snapshot = EditorPanelSnapshot(
            isOpenEditorsPanelPresented: true,
            isOutlinePanelPresented: false,
            isProblemsPanelPresented: true,
            isReferencePanelPresented: false,
            isWorkspaceSearchPresented: true,
            isWorkspaceSymbolSearchPresented: false,
            isCallHierarchyPresented: true
        )
        #expect(snapshot.isOpenEditorsPanelPresented)
        #expect(!snapshot.isOutlinePanelPresented)
        #expect(snapshot.isProblemsPanelPresented)
        #expect(!snapshot.isReferencePanelPresented)
        #expect(snapshot.isWorkspaceSearchPresented)
        #expect(!snapshot.isWorkspaceSymbolSearchPresented)
        #expect(snapshot.isCallHierarchyPresented)
    }

    @Test("panel command controller toggles open editors off when already presented")
    func panelToggleOpenEditorsOff() {
        let allOpen = makePanelSnapshot(allPresented: true)
        let toggled = EditorPanelCommandController.apply(.toggleOpenEditors, to: allOpen)
        #expect(toggled.isOpenEditorsPanelPresented == false)
        #expect(toggled.isOutlinePanelPresented == true)
        #expect(toggled.isProblemsPanelPresented == true)
        #expect(toggled.isReferencePanelPresented == true)
        #expect(toggled.isWorkspaceSearchPresented == true)
        #expect(toggled.isWorkspaceSymbolSearchPresented == true)
        #expect(toggled.isCallHierarchyPresented == true)
    }

    @Test("panel visibility policy presents each bottom panel kind")
    func presentingBottomPanel() {
        let allOpen = makePanelSnapshot(allPresented: true)

        for kind in EditorBottomPanelKind.allCases {
            let presented = EditorPanelVisibilityPolicy.presentingBottomPanel(kind, in: allOpen)
            #expect(presented.isProblemsPanelPresented == (kind == .problems))
            #expect(presented.isReferencePanelPresented == (kind == .references))
            #expect(presented.isWorkspaceSearchPresented == (kind == .searchResults))
            #expect(presented.isWorkspaceSymbolSearchPresented == (kind == .workspaceSymbols))
            #expect(presented.isCallHierarchyPresented == (kind == .callHierarchy))
        }

        let none = EditorPanelVisibilityPolicy.presentingBottomPanel(nil, in: allOpen)
        #expect(!none.isProblemsPanelPresented)
        #expect(!none.isReferencePanelPresented)
        #expect(!none.isWorkspaceSearchPresented)
        #expect(!none.isWorkspaceSymbolSearchPresented)
        #expect(!none.isCallHierarchyPresented)
        #expect(none.isOpenEditorsPanelPresented)
        #expect(none.isOutlinePanelPresented)

        let updated = EditorPanelVisibilityPolicy.updating(allOpen, openEditors: false, outline: false)
        #expect(!updated.isOpenEditorsPanelPresented)
        #expect(!updated.isOutlinePanelPresented)
        #expect(updated.isProblemsPanelPresented)
    }

    @Test("selectedDiagnostic matches single-line and multi-line diagnostics")
    func selectedDiagnostic() {
        let single = makeDiagnostic(startLine: 0, startChar: 2, endLine: 0, endChar: 6)
        let multi = makeDiagnostic(startLine: 1, startChar: 0, endLine: 3, endChar: 4)
        let diagnostics = [single, multi]

        // 单行内
        #expect(EditorPanelVisibilityPolicy.selectedDiagnostic(in: diagnostics, line: 1, column: 3) == single)
        // 越界
        #expect(EditorPanelVisibilityPolicy.selectedDiagnostic(in: diagnostics, line: 1, column: 9) == nil)
        // 多行起始行（line 65）
        #expect(EditorPanelVisibilityPolicy.selectedDiagnostic(in: diagnostics, line: 2, column: 1) == multi)
        // 多行结束行（line 68）
        #expect(EditorPanelVisibilityPolicy.selectedDiagnostic(in: diagnostics, line: 4, column: 2) == multi)
        // 多行中间行
        #expect(EditorPanelVisibilityPolicy.selectedDiagnostic(in: diagnostics, line: 3, column: 0) == multi)
        // 结束行超出列范围
        #expect(EditorPanelVisibilityPolicy.selectedDiagnostic(in: diagnostics, line: 4, column: 99) == nil)
    }

    @Test("panel data policy normalises selections and collapsed paths")
    func panelDataPolicy() {
        let url = URL(fileURLWithPath: "/tmp/a.swift")
        let first = EditorReferenceResult(url: url, line: 1, column: 2, path: "a.swift", preview: "p1")
        let second = EditorReferenceResult(url: url, line: 3, column: 4, path: "a.swift", preview: "p2")

        #expect(EditorPanelDataPolicy.normalizedReferenceSelection(selected: nil, availableResults: [first]) == nil)
        #expect(EditorPanelDataPolicy.normalizedReferenceSelection(selected: first, availableResults: [first, second]) == first)
        #expect(EditorPanelDataPolicy.normalizedReferenceSelection(selected: second, availableResults: [first]) == nil)

        let match = EditorWorkspaceSearchMatch(url: url, line: 1, column: 1, path: "a.swift", preview: "p")
        let fileResult = EditorWorkspaceSearchFileResult(url: url, path: "a.swift", matches: [match])

        let kept = EditorPanelDataPolicy.normalizedWorkspaceSearchState(
            collapsedFilePaths: ["a.swift", "gone.swift"],
            selectedMatchID: match.id,
            results: [fileResult]
        )
        #expect(kept.collapsedFilePaths == ["a.swift"])
        #expect(kept.selectedMatchID == match.id)

        let dropped = EditorPanelDataPolicy.normalizedWorkspaceSearchState(
            collapsedFilePaths: ["gone.swift"],
            selectedMatchID: "missing",
            results: [fileResult]
        )
        #expect(dropped.collapsedFilePaths.isEmpty)
        #expect(dropped.selectedMatchID == nil)

        #expect(EditorPanelDataPolicy.toggledCollapsedFilePath("a.swift", in: []) == ["a.swift"])
        #expect(EditorPanelDataPolicy.toggledCollapsedFilePath("a.swift", in: ["a.swift"]).isEmpty)
    }

    // MARK: - Command category

    @Test("command category exposes localized titles and ordering")
    func commandCategory() {
        let titles = EditorCommandCategory.allCases.map(\.displayTitle)
        #expect(titles.allSatisfy { !$0.isEmpty })
        #expect(EditorCommandCategory.orderedCases.count == EditorCommandCategory.allCases.count)
        #expect(EditorCommandCategory.resolve(nil) == .other)
        #expect(EditorCommandCategory.resolve("unknown") == .other)
        #expect(EditorCommandCategory.resolve("multi-cursor") == .multiCursor)
        #expect(EditorCommandCategory.orderIndex(for: "edit") == 0)
        #expect(EditorCommandCategory.orderIndex(for: nil) == EditorCommandCategory.orderedCases.count - 1)
        #expect(EditorCommandCategoryScope.lspActions.contains(.lsp))
        #expect(EditorCommandCategoryScope.editorContextMenu.contains(.chat))
    }

    @MainActor
    @Test("suggestions sort by category, order, title then id")
    func suggestionSorting() {
        func make(
            id: String,
            title: String,
            category: String?,
            order: Int
        ) -> EditorCommandSuggestion {
            EditorCommandSuggestion(
                id: id,
                title: title,
                systemImage: "circle",
                category: category,
                order: order,
                isEnabled: true,
                action: {}
            )
        }

        let suggestions = [
            make(id: "z", title: "Same", category: "edit", order: 0),
            make(id: "a", title: "Same", category: "edit", order: 0),
            make(id: "b", title: "Beta", category: "edit", order: 0),
            make(id: "c", title: "Alpha", category: "edit", order: 1),
            make(id: "d", title: "Find", category: "find", order: 0),
            make(id: "e", title: "Unknown", category: nil, order: 0)
        ]

        let sorted = suggestions.sortedForCommandPresentation()
        #expect(sorted.map(\.id) == ["b", "a", "z", "c", "d", "e"])
    }

    @MainActor
    @Test("command section exposes id and title from its category")
    func commandSection() {
        let suggestion = EditorCommandSuggestion(
            id: "edit.copy",
            title: "Copy",
            systemImage: "doc.on.doc",
            category: "edit",
            order: 0,
            isEnabled: true,
            action: {}
        )
        let section = EditorCommandSection(category: .edit, commands: [suggestion])
        #expect(section.id == "edit")
        #expect(section.title == EditorCommandCategory.edit.displayTitle)
        #expect(section.commands.map(\.id) == ["edit.copy"])
    }

    // MARK: - Presentation model

    @MainActor
    @Test("presentation model dedupes, filters and groups suggestions")
    func presentationModel() {
        func make(
            id: String,
            title: String,
            category: String?,
            shortcut: EditorCommandShortcut? = nil,
            order: Int = 0
        ) -> EditorCommandSuggestion {
            EditorCommandSuggestion(
                id: id,
                title: title,
                systemImage: "circle",
                category: category,
                shortcut: shortcut,
                order: order,
                isEnabled: true,
                action: {}
            )
        }

        let suggestions = [
            make(id: "edit.copy", title: "Copy", category: "edit", shortcut: EditorCommandShortcut(key: "c", modifiers: [.command])),
            make(id: "edit.copy", title: "Copy duplicate", category: "edit"),
            make(id: "edit.paste", title: "Paste", category: "edit", order: 1),
            make(id: "find.next", title: "Find Next", category: "find"),
            make(id: "misc", title: "Misc", category: nil)
        ]

        let model = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: ["edit.paste"],
            commandUsageCounts: ["edit.copy": 9, "find.next": 5],
            query: "",
            recentLimit: 5,
            frequentLimit: 5,
            allowedCategories: nil
        )
        #expect(model.recentCommands.map(\.id) == ["edit.paste"])
        #expect(model.frequentCommands.map(\.id) == ["edit.copy", "find.next"])
        #expect(model.sections.map(\.id) == ["other"])
        #expect(model.flattenedCommands.count == 4)

        // 类别过滤
        let filtered = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: [],
            allowedCategories: [.edit]
        )
        #expect(filtered.sections.map(\.id) == ["edit"])
        #expect(filtered.recentCommands.isEmpty)
        #expect(filtered.frequentCommands.isEmpty)

        // 查询过滤命中快捷键文本
        let byShortcut = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: [],
            query: "⌘C"
        )
        #expect(byShortcut.flattenedCommands.map(\.id) == ["edit.copy"])

        // 查询命中分类原始值
        let byCategory = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: [],
            query: "find"
        )
        #expect(byCategory.flattenedCommands.map(\.id) == ["find.next"])

        // 查询命中 id / 标题
        let byId = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: [],
            query: "misc"
        )
        #expect(byId.flattenedCommands.map(\.id) == ["misc"])

        // recentLimit / frequentLimit 截断
        let truncated = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: ["edit.paste", "misc"],
            commandUsageCounts: ["edit.copy": 9],
            recentLimit: 1,
            frequentLimit: 1
        )
        #expect(truncated.recentCommands.map(\.id) == ["edit.paste"])
        #expect(truncated.frequentCommands.map(\.id) == ["edit.copy"])
    }

    // MARK: - Suggestion policy / router bridge

    @MainActor
    @Test("suggestion policy dedupes and records executions")
    func suggestionPolicy() {
        func make(id: String, title: String, order: Int) -> EditorCommandSuggestion {
            EditorCommandSuggestion(
                id: id,
                title: title,
                systemImage: "circle",
                category: "edit",
                order: order,
                isEnabled: true,
                action: {}
            )
        }

        let deduped = EditorCommandSuggestionPolicy.deduplicatingSuggestions([
            make(id: "a", title: "Alpha", order: 0),
            make(id: "a", title: "Alpha duplicate", order: 1),
            make(id: "b", title: "Beta", order: 0)
        ])
        #expect(deduped.map(\.id) == ["a", "b"])
        #expect(deduped.first?.title == "Alpha")

        var recents: [String] = ["x", "y", "a"]
        var counts: [String: Int] = ["a": 1]
        EditorCommandSuggestionPolicy.recordExecution(id: "a", recentCommandIDs: &recents, commandUsageCounts: &counts)
        #expect(recents == ["a", "x", "y"])
        #expect(counts["a"] == 2)

        var many = (0..<20).map { "id-\($0)" }
        var emptyCounts: [String: Int] = [:]
        EditorCommandSuggestionPolicy.recordExecution(id: "new", recentCommandIDs: &many, commandUsageCounts: &emptyCounts)
        #expect(many.count == 12)
        #expect(many.first == "new")
        #expect(emptyCounts["new"] == 1)
    }

    @MainActor
    @Test("router bridge returns false for unknown legacy suggestions")
    func routerBridgeExecuteMissing() {
        #expect(EditorCommandRouterBridge.execute(
            id: "router-bridge-missing-\(UUID().uuidString)",
            in: CommandContext(),
            legacySuggestions: []
        ) == false)
    }

    // MARK: - Shortcut catalog

    @Test("keybinding entries round-trip through dictionaries")
    func keybindingDictionary() {
        let entry = EditorKeybindingEntry(
            commandID: "edit.copy",
            key: "c",
            modifiers: [.command, .shift]
        )
        let dictionary = entry.dictionaryValue
        #expect(dictionary["commandID"] as? String == "edit.copy")
        #expect(dictionary["key"] as? String == "c")
        #expect(dictionary["modifiers"] as? [String] == ["command", "shift"])
        #expect(entry.shortcut == EditorCommandShortcut(key: "c", modifiers: [.command, .shift]))

        let restored = EditorKeybindingEntry(dictionary: dictionary)
        #expect(restored == entry)

        // 缺失字段
        #expect(EditorKeybindingEntry(dictionary: [:]) == nil)
        #expect(EditorKeybindingEntry(dictionary: ["commandID": "a", "key": "b"]) == nil)
        // 未知 modifier 被丢弃
        let partial = EditorKeybindingEntry(dictionary: [
            "commandID": "a",
            "key": "b",
            "modifiers": ["command", "bogus"]
        ])
        #expect(partial?.modifiers == [.command])
    }

    @Test("shortcut definition exposes search tokens")
    func shortcutSearchTokens() {
        let withShortcut = EditorShortcutDefinition(
            id: "edit.copy",
            title: "Copy",
            category: .edit,
            defaultShortcut: EditorCommandShortcut(key: "c", modifiers: [.command])
        )
        #expect(withShortcut.searchTokens.contains("edit.copy"))
        #expect(withShortcut.searchTokens.contains("Copy"))
        #expect(withShortcut.searchTokens.contains("edit"))
        #expect(withShortcut.searchTokens.contains("⌘C"))

        let withoutShortcut = EditorShortcutDefinition(
            id: "edit.paste",
            title: "Paste",
            category: .edit,
            defaultShortcut: nil
        )
        #expect(withoutShortcut.searchTokens.count == 4)
    }

    @MainActor
    @Test("shortcut catalog policy filters, sorts and detects conflicts")
    func shortcutCatalogPolicy() {
        let commands = [
            EditorShortcutDefinition(
                id: "b",
                title: "Beta",
                category: .edit,
                defaultShortcut: EditorCommandShortcut(key: "b", modifiers: [.command])
            ),
            EditorShortcutDefinition(
                id: "a",
                title: "Alpha",
                category: .edit,
                defaultShortcut: EditorCommandShortcut(key: "a", modifiers: [.command])
            ),
            EditorShortcutDefinition(
                id: "c",
                title: "Gamma",
                category: .find,
                defaultShortcut: nil
            )
        ]
        let custom = [
            "c": EditorKeybindingEntry(commandID: "c", key: "g", modifiers: [.command, .shift])
        ]

        #expect(EditorShortcutCatalogPolicy.effectiveShortcut(for: commands[2], customBindings: custom)
            == EditorCommandShortcut(key: "g", modifiers: [.command, .shift]))
        #expect(EditorShortcutCatalogPolicy.effectiveShortcut(for: commands[0], customBindings: custom)
            == EditorCommandShortcut(key: "b", modifiers: [.command]))

        // 类别过滤 + 排序（分类顺序 → 标题）
        let byCategory = EditorShortcutCatalogPolicy.filteredCommands(
            commands, query: "", category: .edit, customBindings: custom
        )
        #expect(byCategory.map(\.id) == ["a", "b"])

        let all = EditorShortcutCatalogPolicy.filteredCommands(
            commands, query: "  ", category: nil, customBindings: custom
        )
        #expect(all.map(\.id) == ["a", "b", "c"])

        // 查询命中自定义快捷键文本
        let byCustomShortcut = EditorShortcutCatalogPolicy.filteredCommands(
            commands, query: "⇧G", category: nil, customBindings: custom
        )
        #expect(byCustomShortcut.map(\.id) == ["c"])

        // 查询无命中
        #expect(EditorShortcutCatalogPolicy.filteredCommands(
            commands, query: "zzz", category: nil, customBindings: custom
        ).isEmpty)

        // 冲突检测（修饰键顺序无关、key 大小写无关）
        let conflicts = EditorShortcutCatalogPolicy.conflicts(
            in: commands,
            for: "a",
            candidate: EditorCommandShortcut(key: "B", modifiers: [.command]),
            customBindings: custom
        )
        #expect(conflicts.map(\.id) == ["b"])

        #expect(EditorShortcutCatalogPolicy.conflicts(
            in: commands,
            for: "a",
            candidate: EditorCommandShortcut(key: "z", modifiers: [.control]),
            customBindings: custom
        ).isEmpty)
    }

    // MARK: - Command registry

    @Test("command context exposes typed accessors")
    func commandContextAccessors() {
        var context = CommandContext()
        #expect(context.hasSelection == false)
        #expect(context.languageId == nil)
        #expect(context.line == nil)
        #expect(context.character == nil)
        #expect(context.isEditorActive == false)
        #expect(context.isMultiCursor == false)

        context.hasSelection = true
        context.languageId = "swift"
        context.line = 3
        context.character = 7
        context.isEditorActive = true
        context.isMultiCursor = true
        context[CommandKey("custom")] = "value"

        #expect(context.hasSelection)
        #expect(context.languageId == "swift")
        #expect(context.line == 3)
        #expect(context.character == 7)
        #expect(context.isEditorActive)
        #expect(context.isMultiCursor)
        #expect(context[CommandKey("custom")] as? String == "value")
        #expect(context[CommandKey("missing")] == nil)
    }

    @Test("command enablement evaluates every case")
    func commandEnablement() {
        var context = CommandContext()
        context[CommandKey("flag")] = true
        context[CommandKey("present")] = 0

        #expect(CommandEnablement.always.evaluate(in: context))
        #expect(CommandEnablement.whenTrue(CommandKey("flag")).evaluate(in: context))
        #expect(!CommandEnablement.whenTrue(CommandKey("missing")).evaluate(in: context))
        #expect(CommandEnablement.whenPresent(CommandKey("present")).evaluate(in: context))
        #expect(!CommandEnablement.whenPresent(CommandKey("missing")).evaluate(in: context))
        #expect(CommandEnablement.custom { $0.hasSelection == false }.evaluate(in: context))
    }

    @MainActor
    @Test("command registry registers, lists, executes and unregisters")
    func commandRegistry() {
        let registry = CommandRegistry()
        var executed: [String] = []

        let always = KernelEditorCommand.command(
            id: "always",
            title: "Always",
            order: 1,
            enablement: .always,
            handler: { executed.append("always") }
        )
        let selection = KernelEditorCommand.selectionCommand(
            id: "selection",
            title: "Selection",
            order: 0,
            handler: { executed.append("selection") }
        )

        registry.register([always, selection])
        registry.register(always)
        #expect(registry.allCommands().map(\.id) == ["selection", "always"])
        #expect(registry.command(id: "always")?.title == "Always")
        #expect(registry.command(id: "missing") == nil)
        #expect(always.isEnabled(in: CommandContext()))
        #expect(!selection.isEnabled(in: CommandContext()))

        var context = CommandContext()
        #expect(registry.availableCommands(in: context).map(\.id) == ["always"])
        context.hasSelection = true
        #expect(registry.availableCommands(in: context).map(\.id) == ["selection", "always"])

        #expect(registry.execute(id: "selection", context: context))
        #expect(registry.execute(id: "selection", context: CommandContext()) == false)
        #expect(registry.execute(id: "missing", context: context) == false)
        #expect(executed == ["selection"])

        registry.unregister(id: "selection")
        #expect(registry.command(id: "selection") == nil)
        registry.clear()
        #expect(registry.allCommands().isEmpty)
    }

    // MARK: - Settings quick open

    @MainActor
    @Test("settings quick open matches title, subtitle, keywords and section")
    func settingsQuickOpen() {
        let items = [
            EditorSettingsQuickOpenSearchItem(
                id: "a",
                title: "Editor",
                subtitle: "Font size",
                keywords: ["text"],
                sectionTitle: "General"
            ),
            EditorSettingsQuickOpenSearchItem(
                id: "b",
                title: "Terminal",
                subtitle: nil,
                keywords: [],
                sectionTitle: "Tools"
            )
        ]

        #expect(EditorSettingsQuickOpenPolicy.matchingItems(items, query: "  ").isEmpty)
        #expect(EditorSettingsQuickOpenPolicy.matchingItems(items, query: "font").map(\.id) == ["a"])
        #expect(EditorSettingsQuickOpenPolicy.matchingItems(items, query: "text").map(\.id) == ["a"])
        #expect(EditorSettingsQuickOpenPolicy.matchingItems(items, query: "tools").map(\.id) == ["b"])
        #expect(EditorSettingsQuickOpenPolicy.matchingItems(items, query: "e").map(\.id) == ["a", "b"])

        #expect(EditorSettingsQuickOpenPolicy.matches(
            query: "editor", title: "Editor", subtitle: nil, keywords: [], section: ""
        ))
        #expect(!EditorSettingsQuickOpenPolicy.matches(
            query: "zzz", title: "Editor", subtitle: nil, keywords: [], section: ""
        ))
    }

    // MARK: - Command shortcut display

    @Test("shortcut modifiers expose symbols")
    func shortcutSymbols() {
        #expect(EditorCommandShortcut.Modifier.command.symbol == "⌘")
        #expect(EditorCommandShortcut.Modifier.shift.symbol == "⇧")
        #expect(EditorCommandShortcut.Modifier.option.symbol == "⌥")
        #expect(EditorCommandShortcut.Modifier.control.symbol == "⌃")
        #expect(EditorCommandShortcut(key: "s", modifiers: [.command, .shift]).displayText == "⌘⇧S")
    }
}
