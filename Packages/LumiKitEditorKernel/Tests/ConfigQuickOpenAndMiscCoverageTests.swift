import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖配置存储 / 持久化策略 / 快速打开 / 格式化 / 撤销 / 渲染范围 / 多光标控制器等零散分支。
@Suite("Config, quick open and misc coverage")
struct ConfigQuickOpenAndMiscCoverageTests {

    private func makeTempDirectory(_ prefix: String) throws -> URL {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func makeTextEdit(line: Int, character: Int, length: Int, newText: String) -> TextEdit {
        TextEdit(
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: line, character: character + length)
            ),
            newText: newText
        )
    }

    // MARK: - EditorConfigFileStore

    @Test("config file store round-trips values and quarantines corrupt files")
    func configFileStoreRoundTrip() throws {
        let root = try makeTempDirectory("cfg")
        defer { try? FileManager.default.removeItem(at: root) }

        let store = EditorConfigFileStore(settingsDirectoryURL: root)
        #expect(store.settingsFileURL().lastPathComponent == "editor_config.plist")
        #expect(store.corruptSettingsFileURL().lastPathComponent == "editor_config.corrupt.plist")
        #expect(store.loadDict().isEmpty)

        store.saveDict(["a": 1])
        #expect(store.loadDict()["a"] as? Int == 1)
        #expect(store.loadingValue(forKey: "a", as: Int.self) == 1)

        store.savingValue("x", forKey: "b")
        #expect(store.loadingValue(forKey: "b", as: String.self) == "x")

        store.removingValue(forKey: "a")
        #expect(store.loadingValue(forKey: "a", as: Int.self) == nil)

        // 非字典 plist -> 隔离
        let arrayData = try PropertyListSerialization.data(
            fromPropertyList: ["only"],
            format: .binary,
            options: 0
        )
        try arrayData.write(to: store.settingsFileURL())
        #expect(store.loadDict().isEmpty)
        #expect(FileManager.default.fileExists(atPath: store.corruptSettingsFileURL().path))

        // 隔离文件已存在 -> 先删除再移动
        try arrayData.write(to: store.settingsFileURL())
        #expect(store.loadDict().isEmpty)
        #expect(FileManager.default.fileExists(atPath: store.corruptSettingsFileURL().path))

        // 非法 plist 数据 -> catch 分支
        try Data("not-a-plist".utf8).write(to: store.settingsFileURL())
        #expect(store.loadDict().isEmpty)
    }

    @Test("config file store tolerates unreadable and unwritable locations")
    func configFileStoreFailures() throws {
        let root = try makeTempDirectory("cfg-fail")
        defer { try? FileManager.default.removeItem(at: root) }

        // settings 路径是一个目录 -> Data(contentsOf:) 失败
        let directoryStore = EditorConfigFileStore(settingsDirectoryURL: root)
        try FileManager.default.createDirectory(
            at: directoryStore.settingsFileURL(),
            withIntermediateDirectories: true
        )
        #expect(directoryStore.loadDict().isEmpty)

        // settings 目录位置被普通文件占据 -> createDirectory 抛错
        let blocked = root.appendingPathComponent("blocked", isDirectory: true)
        try "x".write(to: blocked, atomically: true, encoding: .utf8)
        let blockedStore = EditorConfigFileStore(settingsDirectoryURL: blocked)
        blockedStore.saveDict(["a": 1])
        #expect(blockedStore.loadDict().isEmpty)
    }

    @Test("config file store swallows quarantine failures")
    func configFileStoreQuarantineFailure() throws {
        guard getuid() != 0 else { return }

        let root = try makeTempDirectory("cfg-quarantine")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }

        let store = EditorConfigFileStore(settingsDirectoryURL: root)
        let arrayData = try PropertyListSerialization.data(
            fromPropertyList: ["only"],
            format: .binary,
            options: 0
        )
        try arrayData.write(to: store.settingsFileURL())
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)

        #expect(store.loadDict().isEmpty)
        #expect(FileManager.default.fileExists(atPath: store.settingsFileURL().path))
    }

    // MARK: - EditorConfigModels

    @Test("config context normalizes paths, languages and override keys")
    func configContextNormalization() {
        #expect(EditorConfigContext.normalizePath(nil) == nil)
        #expect(EditorConfigContext.normalizePath("   ") == nil)
        #expect(EditorConfigContext.normalizePath(" /tmp/a/../b ") == "/tmp/b")
        #expect(EditorConfigContext.normalizeLanguageId(nil) == nil)
        #expect(EditorConfigContext.normalizeLanguageId("  ") == nil)
        #expect(EditorConfigContext.normalizeLanguageId(" SWIFT ") == "swift")

        let context = EditorConfigContext(workspacePath: " /tmp ", languageId: " SWIFT ")
        #expect(context.normalizedWorkspacePath == "/tmp")
        #expect(context.normalizedLanguageId == "swift")

        #expect(EditorConfigOverrideScope.workspace("  ").normalizedKey == "  ")
        #expect(EditorConfigOverrideScope.workspace("/tmp/a").normalizedKey == "/tmp/a")
        #expect(EditorConfigOverrideScope.language("  ").normalizedKey == "  ")
        #expect(EditorConfigOverrideScope.language(" SWIFT ").normalizedKey == "swift")

        #expect(EditorScopedOverrideSnapshot().isEmpty)
        #expect(EditorScopedOverrideSnapshot(tabWidth: 2).isEmpty == false)
    }

    // MARK: - EditorConfigPersistencePolicy

    @Test("config persistence policy reads and updates scoped overrides")
    func configPersistencePolicy() {
        let global = EditorConfigSnapshot(
            fontSize: 13,
            tabWidth: 4,
            useSpaces: true,
            formatOnSave: false,
            organizeImportsOnSave: false,
            fixAllOnSave: false,
            trimTrailingWhitespaceOnSave: true,
            insertFinalNewlineOnSave: true,
            wrapLines: false,
            showMinimap: true,
            showGutter: true,
            showFoldingRibbon: true,
            currentThemeId: "dark"
        )
        var scoped = EditorScopedConfigSnapshot(
            global: global,
            workspaceOverrides: [:],
            languageOverrides: [:]
        )

        #expect(EditorConfigPersistencePolicy.overrideSnapshot(in: scoped, for: .workspace("/tmp/a")).isEmpty)
        #expect(EditorConfigPersistencePolicy.overrideSnapshot(in: scoped, for: .language("swift")).isEmpty)

        scoped = EditorConfigPersistencePolicy.updating(
            scoped,
            overrideSnapshot: EditorScopedOverrideSnapshot(tabWidth: 2),
            for: .workspace("/tmp/a")
        )
        #expect(scoped.workspaceOverrides["/tmp/a"]?.tabWidth == 2)
        #expect(EditorConfigPersistencePolicy.overrideSnapshot(in: scoped, for: .workspace("/tmp/a")).tabWidth == 2)

        scoped = EditorConfigPersistencePolicy.updating(
            scoped,
            overrideSnapshot: EditorScopedOverrideSnapshot(),
            for: .workspace("/tmp/a")
        )
        #expect(scoped.workspaceOverrides["/tmp/a"] == nil)

        scoped = EditorConfigPersistencePolicy.updating(
            scoped,
            overrideSnapshot: EditorScopedOverrideSnapshot(useSpaces: false),
            for: .language("SWIFT")
        )
        #expect(scoped.languageOverrides["swift"]?.useSpaces == false)

        scoped = EditorConfigPersistencePolicy.updating(
            scoped,
            overrideSnapshot: EditorScopedOverrideSnapshot(),
            for: .language("swift")
        )
        #expect(scoped.languageOverrides["swift"] == nil)

        let resolved = EditorConfigPersistencePolicy.resolveConfig(
            for: EditorConfigContext(workspacePath: "/tmp/a", languageId: "swift"),
            scoped: EditorScopedConfigSnapshot(
                global: global,
                workspaceOverrides: ["/tmp/a": EditorScopedOverrideSnapshot(tabWidth: 2)],
                languageOverrides: ["swift": EditorScopedOverrideSnapshot(wrapLines: true)]
            )
        )
        #expect(resolved.tabWidth == 2)
        #expect(resolved.wrapLines)

        let decoded = EditorConfigPersistencePolicy.decodeOverrideMap([
            "/tmp/a": ["tabWidth": 2],
            "bad": "not-a-dict"
        ])
        #expect(decoded["/tmp/a"]?.tabWidth == 2)
        #expect(decoded["bad"] == nil)
        #expect(EditorConfigPersistencePolicy.decodeOverrideMap(nil).isEmpty)

        let encoded = EditorConfigPersistencePolicy.encodeOverrideMap([
            "/tmp/a": EditorScopedOverrideSnapshot(tabWidth: 2),
            "empty": EditorScopedOverrideSnapshot()
        ])
        #expect(encoded.count == 1)
        #expect((encoded["/tmp/a"] as? [String: Any])?["tabWidth"] as? Int == 2)
    }

    // MARK: - EditorQuickOpenFilePolicy

    @Test("quick open file policy covers path, priority and icon branches")
    func quickOpenFilePolicyBranches() {
        let root = URL(fileURLWithPath: "/tmp/project")
        #expect(EditorQuickOpenFilePolicy.relativePath(for: root, projectRootPath: root.path) == "project")
        #expect(EditorQuickOpenFilePolicy.relativePath(
            for: root.appendingPathComponent("a/b.swift"),
            projectRootPath: root.path
        ) == "a/b.swift")
        #expect(EditorQuickOpenFilePolicy.relativePath(
            for: URL(fileURLWithPath: "/tmp/other.swift"),
            projectRootPath: root.path
        ) == "other.swift")
        #expect(EditorQuickOpenFilePolicy.relativePath(
            for: URL(fileURLWithPath: "/tmp/other.swift"),
            projectRootPath: nil
        ) == "other.swift")
        #expect(EditorQuickOpenFilePolicy.relativePath(
            for: URL(fileURLWithPath: "/tmp/other.swift"),
            projectRootPath: "   "
        ) == "other.swift")

        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/Package.swift")) == 20)
        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/project.pbxproj")) == 16)
        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/a.xcconfig")) == 18)
        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/a.plist")) == 12)
        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/a.entitlements")) == 12)
        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/a.pbxproj")) == 16)
        #expect(EditorQuickOpenFilePolicy.engineeringFilePriorityBonus(for: URL(fileURLWithPath: "/x/a.swift")) == 0)

        #expect(EditorQuickOpenFilePolicy.systemImage(for: URL(fileURLWithPath: "/x/project.pbxproj")) == "hammer")
        #expect(EditorQuickOpenFilePolicy.systemImage(for: URL(fileURLWithPath: "/x/a.plist")) == "list.bullet.rectangle")
        #expect(EditorQuickOpenFilePolicy.systemImage(for: URL(fileURLWithPath: "/x/a.entitlements")) == "list.bullet.rectangle")
        #expect(EditorQuickOpenFilePolicy.systemImage(for: URL(fileURLWithPath: "/x/a.pbxproj")) == "hammer")
        #expect(EditorQuickOpenFilePolicy.systemImage(for: URL(fileURLWithPath: "/x/a.swift")) == "doc")
    }

    @Test("quick open candidates order by score, recency, title then subtitle")
    func quickOpenCandidateOrdering() {
        func make(_ path: String, title: String, subtitle: String, score: Int, rank: Int) -> EditorQuickOpenFileCandidate {
            EditorQuickOpenFileCandidate(
                fileURL: URL(fileURLWithPath: path),
                title: title,
                subtitle: subtitle,
                parentLabel: nil,
                score: score,
                recentRank: rank
            )
        }

        let ordered = EditorQuickOpenFilePolicy.orderedCandidates([
            make("/a", title: "Same", subtitle: "b", score: 1, rank: 0),
            make("/b", title: "Same", subtitle: "a", score: 1, rank: 0),
            make("/c", title: "Alpha", subtitle: "z", score: 1, rank: 0),
            make("/d", title: "Zeta", subtitle: "z", score: 2, rank: 0),
            make("/e", title: "Recent", subtitle: "z", score: 1, rank: -1)
        ])
        #expect(ordered.map(\.fileURL.lastPathComponent) == ["d", "e", "c", "b", "a"])

        #expect(EditorQuickOpenFilePolicy.duplicateTitles(in: ordered) == ["Same"])
        #expect(EditorQuickOpenFilePolicy.parentLabel(for: "a/b/c.swift") == "b")
        #expect(EditorQuickOpenFilePolicy.parentLabel(for: "c.swift") == nil)
    }

    // MARK: - EditorQuickOpenQueryParser

    @MainActor
    @Test("quick open query parser handles empty and scoped queries")
    func quickOpenQueryParser() {
        let empty = EditorQuickOpenQueryParser.parse("   ")
        #expect(empty.scope == .files)
        #expect(empty.searchText.isEmpty)
        #expect(empty.hasExplicitScope == false)
        #expect(empty.rawText == "   ")

        #expect(EditorQuickOpenQueryParser.parse("@sym").scope == .documentSymbols)
        #expect(EditorQuickOpenQueryParser.parse("#sym").scope == .workspaceSymbols)
        #expect(EditorQuickOpenQueryParser.parse(">cmd").scope == .commands)

        let line = EditorQuickOpenQueryParser.parse(":12:5")
        #expect(line.scope == .line)
        #expect(line.line == 12)
        #expect(line.column == 5)
        #expect(EditorQuickOpenQueryParser.parse(":12").column == nil)

        let plain = EditorQuickOpenQueryParser.parse("plain")
        #expect(plain.scope == .files)
        #expect(plain.hasExplicitScope == false)
        #expect(plain.searchText == "plain")
    }

    // MARK: - EditorFormattingController

    @MainActor
    @Test("formatting controller reports missing edits")
    func formattingControllerNoChanges() async {
        let controller = EditorFormattingController()
        var statuses: [String] = []
        var applied = false

        await controller.formatDocument(
            canPreview: true,
            isEditable: true,
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in nil },
            applyTextEdits: { _, _ in applied = true },
            showStatus: { message, _, _ in statuses.append(message) }
        )
        #expect(applied == false)
        #expect(statuses.count == 2)

        await controller.formatDocument(
            canPreview: true,
            isEditable: true,
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in [] },
            applyTextEdits: { _, _ in applied = true },
            showStatus: { _, _, _ in }
        )
        #expect(applied == false)

        await controller.formatDocument(
            canPreview: false,
            isEditable: true,
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in nil },
            applyTextEdits: { _, _ in applied = true },
            showStatus: { _, _, _ in }
        )
        #expect(applied == false)

        #expect(await controller.prepareSaveFormatting(
            text: "abc",
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in nil }
        ) == nil)
        #expect(await controller.prepareSaveFormatting(
            text: "abc",
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in [] }
        ) == nil)

        let formatted = await controller.prepareSaveFormatting(
            text: "abc",
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in [makeTextEdit(line: 0, character: 0, length: 1, newText: "X")] }
        )
        #expect(formatted == "Xbc")
    }

    // MARK: - EditorUndoController

    @MainActor
    @Test("undo controller covers restoring guard and reset")
    func undoControllerBranches() {
        let controller = EditorUndoController()
        let manager = EditorUndoManager()
        let before = EditorUndoState(text: "a", selections: [])
        let after = EditorUndoState(text: "b", selections: [])

        #expect(controller.captureState(currentText: "a", selections: []).text == "a")

        let restoring = controller.recordChange(
            in: manager,
            from: before,
            to: after,
            reason: "r",
            isRestoringUndoState: true
        )
        #expect(restoring.canUndo == false)
        #expect(restoring.canRedo == false)
        #expect(manager.undoStack.isEmpty)

        let recorded = controller.recordChange(
            in: manager,
            from: before,
            to: after,
            reason: "r",
            isRestoringUndoState: false
        )
        #expect(recorded.canUndo)

        #expect(controller.performUndo(in: manager)?.state == before)
        #expect(controller.performRedo(in: manager)?.state == after)
        #expect(controller.performUndo(in: manager)?.state == before)
        #expect(controller.performRedo(in: manager)?.state == after)

        let reset = controller.reset(in: manager)
        #expect(reset.canUndo == false)
        #expect(reset.canRedo == false)
        #expect(controller.performUndo(in: manager) == nil)
        #expect(controller.performRedo(in: manager) == nil)
    }

    // MARK: - EditorRenderedRangePolicy

    @Test("rendered range policy treats out-of-range offsets as rendered")
    func renderedRangePolicyOutOfBounds() {
        let table = LineOffsetTable(content: "abc")
        #expect(EditorRenderedRangePolicy.isRenderedOffset(100, renderRange: 0..<1, lineTable: table))
        #expect(EditorRenderedRangePolicy.intersectsRenderedRange(
            EditorRange(location: 100, length: 1),
            renderRange: 0..<1,
            lineTable: table
        ))
        #expect(EditorRenderedRangePolicy.isRenderedLine(0, renderRange: 0..<0))
        #expect(EditorRenderedRangePolicy.isRenderedLine(-5, renderRange: 0..<1))
        #expect(EditorRenderedRangePolicy.isRenderedOffset(1, renderRange: 0..<1, lineTable: table))
        #expect(EditorRenderedRangePolicy.renderedFindMatches(
            [EditorFindMatch(range: EditorRange(location: 0, length: 1), matchedText: "a")],
            renderRange: 0..<1,
            lineTable: table
        ).count == 1)
    }

    // MARK: - EditorStatusToastPolicy

    @MainActor
    @Test("status toast policy clamps durations per level")
    func statusToastPolicy() {
        #expect(EditorStatusToastPolicy.presentation(level: .info).autoDismiss == false)
        #expect(EditorStatusToastPolicy.presentation(level: .success).duration == 1.8)
        #expect(EditorStatusToastPolicy.presentation(level: .success).autoDismiss == false)
        #expect(EditorStatusToastPolicy.presentation(level: .warning, duration: 0.1).duration == 2.0)
        #expect(EditorStatusToastPolicy.presentation(level: .error).autoDismiss)
    }

    // MARK: - Diff / project context models

    @Test("diff hunk exposes change accessors")
    func diffHunkAccessors() {
        let hunk = EditorDiffHunk(oldStart: 1, newStart: 1, lines: [
            EditorDiffLine(kind: .unchanged, oldLineNumber: 1, newLineNumber: 1, content: "a"),
            EditorDiffLine(kind: .added, oldLineNumber: nil, newLineNumber: 2, content: "b"),
            EditorDiffLine(kind: .removed, oldLineNumber: 2, newLineNumber: nil, content: "c")
        ])
        #expect(hunk.hasChanges)
        #expect(hunk.addedContents == ["b"])
        #expect(hunk.removedContents == ["c"])
        #expect(hunk.newChangeRange == 2...2)
        #expect(hunk.oldChangeRange == 2...2)

        let unchanged = EditorDiffHunk(oldStart: 1, newStart: 1, lines: [
            EditorDiffLine(kind: .unchanged, oldLineNumber: 1, newLineNumber: 1, content: "a")
        ])
        #expect(unchanged.hasChanges == false)
        #expect(unchanged.newChangeRange == nil)
        #expect(unchanged.oldChangeRange == nil)
    }

    @Test("project context status exposes every description")
    func projectContextStatus() {
        #expect(EditorProjectContextStatus.unknown.displayDescription == "未初始化")
        #expect(EditorProjectContextStatus.resolving.displayDescription == "解析中")
        #expect(EditorProjectContextStatus.available(nil).displayDescription == "可用")
        #expect(EditorProjectContextStatus.available("detail").displayDescription == "detail")
        #expect(EditorProjectContextStatus.unavailable("x").displayDescription == "不可用: x")
        #expect(EditorProjectContextStatus.needsResync.displayDescription == "需要重新同步")
    }

    // MARK: - EditorMultiCursorController

    @MainActor
    @Test("multi cursor controller exposes range, state and operation helpers")
    func multiCursorControllerHelpers() {
        let controller = EditorMultiCursorController()

        #expect(controller.nsRanges(from: [MultiCursorSelection(location: 1, length: 2)]) == [NSRange(location: 1, length: 2)])
        #expect(controller.clearSession() == nil)

        let state = controller.addingSelection(
            MultiCursorSelection(location: 3, length: 0),
            to: MultiCursorState(primary: MultiCursorSelection(location: 0, length: 0))
        )
        #expect(state.all.count == 2)
        #expect(controller.nsRanges(from: state).count == 2)

        let inserted = controller.operationResult(
            text: "abc",
            selections: [MultiCursorSelection(location: 0, length: 1)],
            operation: .insert("X")
        )
        #expect(inserted.result.text == "Xbc")
        #expect(inserted.transaction.replacements.count == 1)

        let indented = controller.operationResult(
            text: "abc",
            selections: [MultiCursorSelection(location: 0, length: 0)],
            operation: .indent("  ")
        )
        #expect(indented.result.text == "  abc")
        #expect(indented.transaction.replacements.first?.range == EditorRange(location: 0, length: 3))
    }

    // MARK: - EditorSelectionSet

    @Test("selection set exposes primary and emptiness")
    func selectionSetAccessors() {
        let empty = EditorSelectionSet(selections: [])
        #expect(empty.isEmpty == false)
        #expect(empty.primary?.range == EditorRange(location: 0, length: 0))
        #expect(empty.count == 1)
        #expect(empty.isMultiCursor == false)

        let multi = EditorSelectionSet(selections: [
            EditorSelection(range: EditorRange(location: 5, length: 0)),
            EditorSelection(range: EditorRange(location: 1, length: 2))
        ])
        #expect(multi.primary?.range.location == 1)
        #expect(multi.isMultiCursor)
        #expect(multi.toMultiCursorSelections().map(\.location) == [1, 5])
    }
}
