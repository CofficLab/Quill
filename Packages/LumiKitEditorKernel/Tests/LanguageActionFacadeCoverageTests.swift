import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

// MARK: - Stubs

@MainActor
private final class StubLSPActionProvider: EditorLSPActionProviding {
    var results: [ReferenceResult] = []
    var receivedLocations: [Location] = []

    func referenceResults(
        from locations: [Location],
        currentFileURL: URL,
        relativeFilePath: String,
        projectRootPath: String?,
        previewLine: (URL, Int) -> String?
    ) -> [ReferenceResult] {
        receivedLocations = locations
        return results
    }

    func jumpKindStatusMessage(_ kind: EditorLSPActionJumpKind) -> String {
        switch kind {
        case .definition: return "finding-definition"
        case .declaration: return "finding-declaration"
        case .typeDefinition: return "finding-type-definition"
        case .implementation: return "finding-implementation"
        }
    }
}

@MainActor
private final class StubRenamePrompting: EditorRenamePrompting {
    var newName: String?

    func promptForNewName() -> String? { newName }
    func cancelledMessage() -> String { "cancelled" }
    func inProgressMessage() -> String { "in-progress" }
    func failedMessage() -> String { "failed" }
    func notAppliedMessage() -> String { "not-applied" }
    func completedMessage(changedFiles: Int) -> String { "completed-\(changedFiles)" }
}

// MARK: - Tests

@Suite("Language action facade coverage")
struct LanguageActionFacadeWorkflowCoverageTests {

    private func makeTextEdit(_ text: String = "x") -> TextEdit {
        TextEdit(
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 0, character: 0)),
            newText: text
        )
    }

    private func makeLocation(_ uri: String, line: Int = 0, character: Int = 0) -> Location {
        Location(
            uri: uri,
            range: LSPRange(
                start: Position(line: line, character: character),
                end: Position(line: line, character: character + 1)
            )
        )
    }

    // MARK: formatDocument

    @MainActor
    @Test("formatDocument delegates to the formatting controller")
    func formatDocumentDelegation() async {
        let facade = EditorLanguageActionFacade()
        let controller = EditorFormattingController()

        var applied: [TextEdit] = []
        var statuses: [(String, EditorStatusLevel)] = []

        await facade.formatDocument(
            formattingController: controller,
            canPreview: true,
            isEditable: true,
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in [self.makeTextEdit()] },
            applyTextEdits: { edits, _ in applied = edits },
            showStatus: { message, level, _ in statuses.append((message, level)) }
        )
        #expect(applied.count == 1)
        #expect(statuses.last?.1 == .success)

        // 不可预览时不触发请求
        var requested = false
        await facade.formatDocument(
            formattingController: controller,
            canPreview: false,
            isEditable: true,
            tabSize: 4,
            insertSpaces: true,
            requestFormatting: { _, _ in
                requested = true
                return nil
            },
            applyTextEdits: { _, _ in },
            showStatus: { _, _, _ in }
        )
        #expect(requested == false)
    }

    @MainActor
    @Test("formatDocument reports when there is nothing to format")
    func formatDocumentNoChanges() async {
        let controller = EditorFormattingController()
        var statuses: [(String, EditorStatusLevel)] = []

        await controller.formatDocument(
            canPreview: true,
            isEditable: true,
            tabSize: 2,
            insertSpaces: true,
            requestFormatting: { _, _ in nil },
            applyTextEdits: { _, _ in },
            showStatus: { message, level, _ in statuses.append((message, level)) }
        )
        #expect(statuses.last?.1 == .warning)

        statuses.removeAll()
        await controller.formatDocument(
            canPreview: true,
            isEditable: true,
            tabSize: 2,
            insertSpaces: true,
            requestFormatting: { _, _ in [] },
            applyTextEdits: { _, _ in },
            showStatus: { message, level, _ in statuses.append((message, level)) }
        )
        #expect(statuses.last?.1 == .warning)
    }

    @MainActor
    @Test("prepareSaveFormatting returns nil without edits")
    func prepareSaveFormatting() async {
        let controller = EditorFormattingController()
        #expect(await controller.prepareSaveFormatting(
            text: "abc", tabSize: 4, insertSpaces: true, requestFormatting: { _, _ in nil }
        ) == nil)
        #expect(await controller.prepareSaveFormatting(
            text: "abc", tabSize: 4, insertSpaces: true, requestFormatting: { _, _ in [] }
        ) == nil)
        #expect(await controller.prepareSaveFormatting(
            text: "abc", tabSize: 4, insertSpaces: true, requestFormatting: { _, _ in [self.makeTextEdit("Z")] }
        ) == "Zabc")
    }

    // MARK: showReferences

    @MainActor
    @Test("showReferences returns early without a current file")
    func showReferencesWithoutFile() async {
        let facade = EditorLanguageActionFacade()
        var generationCalls = 0

        await facade.showReferences(
            currentFileURL: nil,
            relativeFilePath: "a.swift",
            projectRootPath: nil,
            requestGenerationNext: { generationCalls += 1; return 1 },
            isRequestCurrent: { _ in true },
            currentPosition: { (0, 0) },
            requestReferences: { _, _ in [] },
            lspActionProvider: StubLSPActionProvider(),
            previewLine: { _, _ in nil },
            clearReferences: {},
            setReferenceResults: { _ in },
            updateReferenceVisibility: { _ in },
            syncSession: {},
            showStatus: { _, _, _ in }
        )
        #expect(generationCalls == 0)
    }

    @MainActor
    @Test("showReferences handles an empty result set")
    func showReferencesEmpty() async {
        let facade = EditorLanguageActionFacade()
        var cleared = false
        var synced = false
        var statuses: [(String, EditorStatusLevel)] = []

        await facade.showReferences(
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            relativeFilePath: "a.swift",
            projectRootPath: "/tmp",
            requestGenerationNext: { 7 },
            isRequestCurrent: { _ in true },
            currentPosition: { (1, 2) },
            requestReferences: { line, character in
                #expect(line == 1)
                #expect(character == 2)
                return []
            },
            lspActionProvider: StubLSPActionProvider(),
            previewLine: { _, _ in nil },
            clearReferences: { cleared = true },
            setReferenceResults: { _ in },
            updateReferenceVisibility: { _ in },
            syncSession: { synced = true },
            showStatus: { message, level, _ in statuses.append((message, level)) }
        )
        #expect(cleared)
        #expect(synced)
        #expect(statuses.count == 2)
        #expect(statuses.last?.1 == .warning)
    }

    @MainActor
    @Test("showReferences bails out when the request generation is stale")
    func showReferencesStaleGeneration() async {
        let facade = EditorLanguageActionFacade()
        var applied = false

        await facade.showReferences(
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            relativeFilePath: "a.swift",
            projectRootPath: nil,
            requestGenerationNext: { 1 },
            isRequestCurrent: { _ in false },
            currentPosition: { (0, 0) },
            requestReferences: { _, _ in [self.makeLocation("file:///tmp/b.swift")] },
            lspActionProvider: StubLSPActionProvider(),
            previewLine: { _, _ in nil },
            clearReferences: { applied = true },
            setReferenceResults: { _ in applied = true },
            updateReferenceVisibility: { _ in },
            syncSession: {},
            showStatus: { _, _, _ in }
        )
        #expect(applied == false)
    }

    @MainActor
    @Test("showReferences publishes sorted results")
    func showReferencesSuccess() async {
        let facade = EditorLanguageActionFacade()
        let provider = StubLSPActionProvider()
        let url = URL(fileURLWithPath: "/tmp/a.swift")
        provider.results = [
            ReferenceResult(url: url, line: 1, column: 1, path: "a.swift", preview: "let x = 1")
        ]

        var stored: [ReferenceResult] = []
        var visibility: Bool?
        var synced = false
        var statuses: [(String, EditorStatusLevel)] = []

        await facade.showReferences(
            currentFileURL: url,
            relativeFilePath: "a.swift",
            projectRootPath: "/tmp",
            requestGenerationNext: { 3 },
            isRequestCurrent: { _ in true },
            currentPosition: { (0, 0) },
            requestReferences: { _, _ in [self.makeLocation("file:///tmp/b.swift")] },
            lspActionProvider: provider,
            previewLine: { _, _ in "preview" },
            clearReferences: {},
            setReferenceResults: { stored = $0 },
            updateReferenceVisibility: { visibility = $0 },
            syncSession: { synced = true },
            showStatus: { message, level, _ in statuses.append((message, level)) }
        )
        #expect(stored.count == 1)
        #expect(visibility == true)
        #expect(synced)
        #expect(provider.receivedLocations.count == 1)
        #expect(statuses.last?.1 == .success)
    }

    @MainActor
    @Test("showReferences stops when the generation changes after mapping")
    func showReferencesSecondGuard() async {
        let facade = EditorLanguageActionFacade()
        let provider = StubLSPActionProvider()
        provider.results = [
            ReferenceResult(url: URL(fileURLWithPath: "/tmp/a.swift"), line: 1, column: 1, path: "a", preview: "p")
        ]
        var callCount = 0
        var stored = false

        await facade.showReferences(
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            relativeFilePath: "a.swift",
            projectRootPath: nil,
            requestGenerationNext: { 5 },
            isRequestCurrent: { _ in
                callCount += 1
                return callCount == 1
            },
            currentPosition: { (0, 0) },
            requestReferences: { _, _ in [self.makeLocation("file:///tmp/b.swift")] },
            lspActionProvider: provider,
            previewLine: { _, _ in nil },
            clearReferences: {},
            setReferenceResults: { _ in stored = true },
            updateReferenceVisibility: { _ in },
            syncSession: {},
            showStatus: { _, _, _ in }
        )
        #expect(callCount == 2)
        #expect(stored == false)
    }

    // MARK: jump

    @MainActor
    @Test("jump ignores NSNotFound selections and otherwise performs")
    func jumpBranches() async {
        let facade = EditorLanguageActionFacade()
        let provider = StubLSPActionProvider()
        var statuses: [String] = []
        var performed: [NSRange] = []

        await facade.jump(
            selection: NSRange(location: NSNotFound, length: 0),
            kind: .definition,
            lspActionProvider: provider,
            showStatus: { message, _, _ in statuses.append(message) },
            perform: { performed.append($0) }
        )
        #expect(statuses.isEmpty)
        #expect(performed.isEmpty)

        await facade.jump(
            selection: NSRange(location: 3, length: 2),
            kind: .implementation,
            lspActionProvider: provider,
            showStatus: { message, _, _ in statuses.append(message) },
            perform: { performed.append($0) }
        )
        #expect(statuses == ["finding-implementation"])
        #expect(performed == [NSRange(location: 3, length: 2)])
    }

    // MARK: promptRenameSymbol

    @MainActor
    @Test("promptRenameSymbol guards preview/editability and cancellation")
    func promptRenameSymbolBranches() {
        let facade = EditorLanguageActionFacade()
        let prompting = StubRenamePrompting()
        prompting.newName = "renamed"

        var statuses: [String] = []
        var renamed: String?

        func run(canPreview: Bool, isEditable: Bool, name: String?) {
            prompting.newName = name
            facade.promptRenameSymbol(
                canPreview: canPreview,
                isEditable: isEditable,
                renamePrompting: prompting,
                showStatus: { message, _, _ in statuses.append(message) },
                runRename: { renamed = $0 }
            )
        }

        run(canPreview: false, isEditable: true, name: "renamed")
        #expect(statuses.isEmpty)
        #expect(renamed == nil)

        run(canPreview: true, isEditable: false, name: "renamed")
        #expect(statuses.isEmpty)

        run(canPreview: true, isEditable: true, name: nil)
        #expect(statuses == ["cancelled"])
        #expect(renamed == nil)

        statuses.removeAll()
        run(canPreview: true, isEditable: true, name: "renamed")
        #expect(statuses == ["in-progress"])
        #expect(renamed == "renamed")
    }

    // MARK: rename

    @MainActor
    @Test("rename covers missing URI, failed request, no-op and success")
    func renameBranches() async {
        let facade = EditorLanguageActionFacade()
        let prompting = StubRenamePrompting()
        let editController = EditorWorkspaceEditController()
        let currentURI = "file:///tmp/current.swift"

        var statuses: [String] = []

        // currentURI 为 nil
        await facade.rename(
            newName: "b",
            currentURI: nil,
            currentPosition: { (0, 0) },
            requestRename: { _, _, _ in nil },
            workspaceEditController: editController,
            renamePrompting: prompting,
            applyCurrentDocumentEdits: { _, _ in },
            applyExternalFileEdits: { _, _ in false },
            showStatus: { message, _, _ in statuses.append(message) }
        )
        #expect(statuses.isEmpty)

        // 请求返回 nil
        await facade.rename(
            newName: "b",
            currentURI: currentURI,
            currentPosition: { (2, 3) },
            requestRename: { _, _, _ in nil },
            workspaceEditController: editController,
            renamePrompting: prompting,
            applyCurrentDocumentEdits: { _, _ in },
            applyExternalFileEdits: { _, _ in false },
            showStatus: { message, _, _ in statuses.append(message) }
        )
        #expect(statuses == ["failed"])

        // 无任何改动
        statuses.removeAll()
        await facade.rename(
            newName: "b",
            currentURI: currentURI,
            currentPosition: { (0, 0) },
            requestRename: { _, _, _ in WorkspaceEdit(changes: nil, documentChanges: nil) },
            workspaceEditController: editController,
            renamePrompting: prompting,
            applyCurrentDocumentEdits: { _, _ in },
            applyExternalFileEdits: { _, _ in false },
            showStatus: { message, _, _ in statuses.append(message) }
        )
        #expect(statuses == ["not-applied"])

        // 成功
        statuses.removeAll()
        var appliedReason: String?
        await facade.rename(
            newName: "b",
            currentURI: currentURI,
            currentPosition: { (0, 0) },
            requestRename: { _, _, _ in
                WorkspaceEdit(changes: [currentURI: [self.makeTextEdit()]], documentChanges: nil)
            },
            workspaceEditController: editController,
            renamePrompting: prompting,
            applyCurrentDocumentEdits: { _, reason in appliedReason = reason },
            applyExternalFileEdits: { _, _ in false },
            showStatus: { message, _, _ in statuses.append(message) }
        )
        #expect(statuses == ["completed-1"])
        #expect(appliedReason == "lsp_workspace_edit")
    }

    // MARK: openCallHierarchy

    @MainActor
    @Test("openCallHierarchy covers missing file, missing root item and success")
    func openCallHierarchyBranches() async {
        let facade = EditorLanguageActionFacade()
        let controller = EditorCallHierarchyController()

        var warnings: [String] = []
        var opened = false
        var prepared: (String, Int, Int)?

        await facade.openCallHierarchy(
            callHierarchyController: controller,
            currentFileURL: nil,
            cursorLine: 1,
            cursorColumn: 1,
            prepare: { _, _, _ in },
            hasRootItem: { true },
            showWarning: { warnings.append($0) },
            openPanel: { opened = true }
        )
        #expect(warnings.isEmpty)
        #expect(opened == false)

        await facade.openCallHierarchy(
            callHierarchyController: controller,
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            cursorLine: 3,
            cursorColumn: 5,
            prepare: { uri, line, character in prepared = (uri, line, character) },
            hasRootItem: { false },
            showWarning: { warnings.append($0) },
            openPanel: { opened = true }
        )
        #expect(prepared?.1 == 2)
        #expect(prepared?.2 == 4)
        #expect(warnings.count == 1)
        #expect(opened == false)

        warnings.removeAll()
        await facade.openCallHierarchy(
            callHierarchyController: controller,
            currentFileURL: URL(fileURLWithPath: "/tmp/a.swift"),
            cursorLine: 0,
            cursorColumn: 0,
            prepare: { _, _, _ in },
            hasRootItem: { true },
            showWarning: { warnings.append($0) },
            openPanel: { opened = true }
        )
        #expect(opened)
        #expect(warnings.isEmpty)
    }
}

// MARK: - Workspace edit controller / summary coverage

@Suite("Workspace edit controller coverage")
struct WorkspaceEditControllerCoverageTests {

    private func makeTextEdit(_ text: String = "x") -> TextEdit {
        TextEdit(
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 0, character: 0)),
            newText: text
        )
    }

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    @MainActor
    @Test("apply handles documentChanges for the current document")
    func applyDocumentChanges() throws {
        let controller = EditorWorkspaceEditController()
        let currentURI = "file:///tmp/current.swift"
        var currentReasons: [String] = []
        var externalURLs: [URL] = []

        let changed = controller.apply(
            changes: nil,
            documentChanges: [
                .textDocumentEdit(TextDocumentEdit(
                    textDocument: VersionedTextDocumentIdentifier(uri: currentURI, version: 1),
                    edits: [makeTextEdit()]
                )),
                .textDocumentEdit(TextDocumentEdit(
                    textDocument: VersionedTextDocumentIdentifier(uri: "file:///tmp/other.swift", version: 1),
                    edits: [makeTextEdit()]
                )),
                .textDocumentEdit(TextDocumentEdit(
                    textDocument: VersionedTextDocumentIdentifier(uri: currentURI, version: 1),
                    edits: []
                ))
            ],
            currentURI: currentURI,
            applyCurrentDocumentEdits: { _, reason in currentReasons.append(reason) },
            applyExternalFileEdits: { _, url in externalURLs.append(url); return true },
            applyCreateFile: { _ in true },
            applyRenameFile: { _ in true },
            applyDeleteFile: { _ in true }
        )
        #expect(changed == 2)
        #expect(currentReasons == ["lsp_document_edit"])
        #expect(externalURLs.count == 1)
    }

    @MainActor
    @Test("apply counts file operations")
    func applyFileOperations() throws {
        let controller = EditorWorkspaceEditController()
        let options = try decode(CreateFileOptions.self, "{\"overwrite\": false, \"ignoreIfExists\": false}")
        let deleteOptions = try decode(DeleteFileOptions.self, "{\"recursive\": false, \"ignoreIfNotExists\": false}")

        let changed = controller.apply(
            changes: ["file:///tmp/a.swift": []],
            documentChanges: [
                .createFile(CreateFile(kind: "create", uri: "file:///tmp/new.swift", options: nil)),
                .renameFile(RenameFile(
                    kind: "rename",
                    oldUri: "file:///tmp/old.swift",
                    newUri: "file:///tmp/new2.swift",
                    options: options
                )),
                .deleteFile(DeleteFile(kind: "delete", uri: "file:///tmp/gone.swift", options: deleteOptions))
            ],
            currentURI: "file:///tmp/current.swift",
            applyCurrentDocumentEdits: { _, _ in },
            applyExternalFileEdits: { _, _ in false },
            applyCreateFile: { _ in true },
            applyRenameFile: { _ in false },
            applyDeleteFile: { _ in true }
        )
        #expect(changed == 2)
    }

    @MainActor
    @Test("summarize counts locations and labels")
    func summarize() throws {
        let controller = EditorWorkspaceEditController()
        let currentURI = "file:///tmp/current.swift"
        let options = try decode(CreateFileOptions.self, "{\"overwrite\": false, \"ignoreIfExists\": false}")
        let deleteOptions = try decode(DeleteFileOptions.self, "{\"recursive\": false, \"ignoreIfNotExists\": false}")

        let edit = WorkspaceEdit(
            changes: [currentURI: [makeTextEdit(), makeTextEdit()]],
            documentChanges: [
                .textDocumentEdit(TextDocumentEdit(
                    textDocument: VersionedTextDocumentIdentifier(uri: "file:///tmp/other.swift", version: 1),
                    edits: [makeTextEdit()]
                )),
                .createFile(CreateFile(kind: "create", uri: "file:///tmp/new.swift", options: nil)),
                .renameFile(RenameFile(
                    kind: "rename",
                    oldUri: "file:///tmp/old.swift",
                    newUri: "not-a-uri",
                    options: options
                )),
                .deleteFile(DeleteFile(kind: "delete", uri: "file:///tmp/gone.swift", options: deleteOptions))
            ]
        )

        let summary = controller.summarize(edit, currentURI: currentURI, projectRootPath: "/tmp")
        #expect(summary.changedFiles >= 5)
        #expect(summary.changedLocations == 6)
        #expect(summary.fileLabels.first == "Current File")
        #expect(summary.summaryText.contains("changes in"))
        #expect(summary.fileLabels.contains("not-a-uri"))
    }

    @MainActor
    @Test("applyTextEditsToFile writes changes and reports no-ops")
    func applyTextEditsToFile() throws {
        let controller = EditorWorkspaceEditController()
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("workspace-edit-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let file = root.appendingPathComponent("a.swift")
        try "hello".write(to: file, atomically: true, encoding: .utf8)

        // 无变化
        #expect(controller.applyTextEditsToFile([], url: file) == false)

        // 有变化
        let edit = TextEdit(
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 0, character: 5)),
            newText: "world"
        )
        #expect(controller.applyTextEditsToFile([edit], url: file))
        #expect(try String(contentsOf: file, encoding: .utf8) == "world")

        // 文件不存在 -> catch 分支
        #expect(controller.applyTextEditsToFile([edit], url: root.appendingPathComponent("missing.swift")) == false)
    }

    @Test("EditorInlineRenameState exposes preview/apply gating")
    func inlineRenameState() {
        var state = EditorInlineRenameState(
            originalName: "old",
            draftName: "  ",
            isLoadingPreview: false,
            errorMessage: "boom",
            previewSummary: nil,
            previewEdit: nil
        )
        #expect(!state.canPreview)
        #expect(!state.canApply)
        #expect(state.trimmedDraftName.isEmpty)

        state.draftName = "new"
        #expect(state.canPreview)

        state.invalidatePreview()
        #expect(state.errorMessage == nil)
        #expect(state.previewSummary == nil)
        #expect(state.previewEdit == nil)
    }

    @Test("TextEditApplier rejects out-of-range positions")
    func textEditApplierFailures() {
        let outOfRange = TextEdit(
            range: LSPRange(start: Position(line: 9, character: 0), end: Position(line: 9, character: 1)),
            newText: "x"
        )
        #expect(TextEditApplier.apply(edits: [outOfRange], to: "abc") == nil)

        let reversed = TextEdit(
            range: LSPRange(start: Position(line: 0, character: 2), end: Position(line: 0, character: 1)),
            newText: "x"
        )
        #expect(TextEditApplier.apply(edits: [reversed], to: "abc") == nil)

        #expect(TextEditApplier.apply(edits: [], to: "abc") == "abc")
    }
}
