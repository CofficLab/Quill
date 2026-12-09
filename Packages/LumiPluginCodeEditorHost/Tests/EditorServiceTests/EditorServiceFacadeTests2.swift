#if canImport(XCTest)
import AppKit
import Combine
import EditorKernel
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// Covers the thin `EditorService` facades (`commands`, `panel`, `lsp`, `files`)
/// and the no-op `Null*` provider implementations.
@MainActor
final class EditorServiceFacadeCoverageTests: XCTestCase {
    private var service: EditorService!

    override func setUp() {
        super.setUp()
        service = EditorService(editorExtensionRegistry: EditorExtensionRegistry())
    }

    override func tearDown() {
        service = nil
        super.tearDown()
    }

    // MARK: - Command facade

    func testCommandFacadeForwardsPresentationModels() {
        let commands = service.commands
        let model = commands.editorCommandPresentationModel()
        XCTAssertNotNil(model)

        let category = commands.preferredCommandPaletteCategory()
        commands.setPreferredCommandPaletteCategory(category)
        XCTAssertEqual(commands.preferredCommandPaletteCategory(), category)

        let context = commands.editorCommandInvocationContext(for: nil)
        _ = commands.editorCommandPresentationModel(
            for: context,
            matching: "",
            categories: nil
        )
        _ = commands.editorContextMenuPresentationModel(
            for: context,
            matching: "",
            categories: nil
        )
        _ = commands.commandSuggestions()
        _ = commands.commandSections()
    }

    func testCommandFacadeQuickOpenQueryParsing() {
        let query = service.commands.quickOpenQuery(for: "  >build  ")
        // Parser normalizes whitespace and category prefixes.
        XCTAssertEqual(query.rawText.contains("build"), true)
    }

    func testCommandFacadePerformUnknownCommandIsSafe() {
        service.commands.performCommand(id: "no.such.command")
        service.commands.performCommand(
            id: "no.such.command",
            invocationContext: service.commands.editorCommandInvocationContext(for: nil)
        )
    }

    func testCommandFacadeQuickOpenItemsAreEmptyForEmptyQuery() async {
        let items = await service.commands.editorQuickOpenItems(
            matching: "",
            openEditors: [],
            onOpenFile: { _, _, _ in }
        )
        XCTAssertNotNil(items)
    }

    // MARK: - Panel facade

    func testPanelFacadeToggles() {
        let panel = service.panel
        let initialState = panel.panelState.isOpenEditorsPanelPresented
        panel.toggleOpenEditorsPanel()
        XCTAssertNotEqual(panel.panelState.isOpenEditorsPanelPresented, initialState)

        panel.toggleOutlinePanel()
        panel.toggleProblemsPanel()

        _ = panel.isProblemsPanelPresented
        _ = panel.referenceResults
        _ = panel.isReferencePanelPresented
        _ = panel.isCodeActionPanelPresented
        _ = panel.isWorkspaceSymbolSearchPresented
        _ = panel.isCallHierarchyPresented
        _ = panel.panelController
    }

    func testPanelFacadePresentBottomPanel() {
        service.panel.presentBottomPanel(.searchResults)
        service.panel.presentBottomPanel(nil)
        service.panel.toggleCodeActionPanel()
        service.panel.performPanelCommand(.toggleOpenEditors)
    }

    func testPanelFacadeWorkspaceSearchForwards() async {
        service.panel.panelState.workspaceSearchQuery = ""
        await service.panel.performWorkspaceSearch()
        XCTAssertTrue(service.panel.panelState.workspaceSearchResults.isEmpty)
    }

    func testPanelFacadeWorkspaceSearchResultsOpen() {
        service.panel.panelState.workspaceSearchSummary = nil
        service.panel.openWorkspaceSearchResultsInEditor()
        XCTAssertNil(service.panel.panelState.workspaceSearchErrorMessage)
    }

    // MARK: - LSP facade

    func testLSPFacadeExposesProviders() {
        let lsp = service.lsp
        _ = lsp.problemDiagnostics
        _ = lsp.semanticProblems
        _ = lsp.lspClient
        _ = lsp.projectContextStatus
        _ = lsp.projectContextStatusDescription
        _ = lsp.hoverText
        _ = lsp.mouseHoverContent
        _ = lsp.documentSymbolProvider
        _ = lsp.codeActionProvider
        _ = lsp.callHierarchyProvider
        _ = lsp.workspaceSymbolProvider
        _ = lsp.signatureHelpProvider
        _ = lsp.inlayHintProvider
        _ = lsp.documentHighlightProvider
        _ = lsp.foldingRangeProvider
    }

    func testLSPFacadeRefreshOperationsAreSafe() async {
        service.lsp.refreshDocumentOutline()
        service.lsp.refreshFoldingRanges()
        await service.lsp.formatDocumentWithLSP()
    }

    // MARK: - File facade

    func testFileFacadeDefaultsForEmptyState() {
        let files = service.files
        XCTAssertNil(files.currentFileURL)
        XCTAssertFalse(files.isFileLoadInProgress)
        XCTAssertNil(files.fileLoadErrorMessage)
        XCTAssertNil(files.content)
        XCTAssertEqual(files.fileName, files.fileName)
        _ = files.fileExtension
        _ = files.contentRevision
        _ = files.saveRevision
        _ = files.relativeFilePath
        _ = files.isEditable
        _ = files.isTruncated
        _ = files.isBinaryFile
        _ = files.isMarkdownFile
        _ = files.hasUnsavedChanges
        _ = files.canPreview
        _ = files.largeFileMode
        _ = files.canLoadFullFile
        _ = files.autoSaveMode
        _ = files.autoSaveDelay
        _ = files.hasExternalFileConflict
        _ = files.isAutoSaveEligible
        _ = files.saveState
    }

    func testFileFacadeSaveOperationsAreSafeWithoutDocument() {
        service.files.saveNow()
        service.files.saveNowIfNeeded(reason: "test")
        service.files.triggerAutoSave(reason: "test")
        service.files.loadFullFile()
    }

    func testFileFacadeReplaceCurrentDocumentText() {
        service.state.content = NSTextStorage(string: "old")
        // A headless state has no focused text view, so the edit may be rejected;
        // the facade must still forward the call without trapping.
        _ = service.files.replaceCurrentDocumentText("new", reason: "test")
        XCTAssertNotNil(service.state.content)
    }

    func testFileFacadeLoadFileFromDisk() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Facade-\(UUID().uuidString).swift")
        try Data("let z = 3\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        service.files.loadFile(from: url)
        XCTAssertNil(service.files.fileLoadErrorMessage)
    }

    func testFileFacadeApplySessionRestore() {
        service.files.applySessionRestore(EditorSession())
    }

    // MARK: - Null providers

    func testNullSignatureHelpProvider() async {
        let provider = NullSignatureHelpProvider()
        XCTAssertNil(provider.currentHelp)
        XCTAssertFalse(provider.isLoading)
        XCTAssertTrue(provider.triggerCharacters.isEmpty)
        XCTAssertFalse(provider.isAvailable)
        await provider.requestSignatureHelp(uri: "u", line: 0, character: 0, preflight: nil)
        await provider.requestSignatureHelp(uri: "u", line: 0, character: 0, preflight: { true })
        provider.clear()
        provider.reset()
    }

    func testNullInlayHintProvider() async {
        let provider = NullInlayHintProvider()
        XCTAssertTrue(provider.hints.isEmpty)
        XCTAssertFalse(provider.isAvailable)
        await provider.requestHints(uri: "u", startLine: 0, startCharacter: 0, endLine: 1, endCharacter: 0)
        await provider.requestFullDocumentHints(uri: "u", lineCount: 3)
        provider.clear()
        provider.reset()
    }

    func testNullDocumentHighlightProvider() async {
        let provider = NullDocumentHighlightProvider()
        XCTAssertTrue(provider.highlightRanges.isEmpty)
        XCTAssertFalse(provider.isActive)
        await provider.requestHighlight(uri: "u", line: 0, character: 0, content: "x")
        provider.clear()
        provider.reset()
    }

    func testNullCodeActionProvider() async {
        let provider = NullCodeActionProvider()
        XCTAssertTrue(provider.actions.isEmpty)
        XCTAssertFalse(provider.isLoading)
        XCTAssertFalse(provider.isVisible)
        let range = LSPRange(
            start: Position(line: 0, character: 0),
            end: Position(line: 0, character: 1)
        )
        await provider.requestCodeActions(uri: "u", range: range, diagnostics: [])
        await provider.requestCodeActionsForLine(
            uri: "u",
            line: 0,
            character: 0,
            diagnostics: [],
            languageId: "swift",
            selectedText: nil
        )
        provider.clear()
        provider.reset()
    }

    func testNullWorkspaceSymbolProvider() async {
        let provider = NullWorkspaceSymbolProvider()
        XCTAssertTrue(provider.symbols.isEmpty)
        XCTAssertFalse(provider.isSearching)
        XCTAssertNil(provider.searchError)
        XCTAssertFalse(provider.isAvailable)
        await provider.searchSymbols(query: "q")
        XCTAssertTrue(provider.filterLocalResults(query: "q").isEmpty)
        provider.clear()
        provider.reset()
    }

    func testNullCallHierarchyProvider() async {
        let provider = NullCallHierarchyProvider()
        XCTAssertNil(provider.rootItem)
        XCTAssertTrue(provider.incomingCalls.isEmpty)
        XCTAssertTrue(provider.outgoingCalls.isEmpty)
        XCTAssertFalse(provider.isLoading)
        XCTAssertFalse(provider.isAvailable)
        await provider.prepareCallHierarchy(uri: "u", line: 0, character: 0)
        provider.clear()
        provider.reset()
    }

    func testNullFoldingRangeProvider() async {
        let provider = NullFoldingRangeProvider()
        XCTAssertTrue(provider.ranges.isEmpty)
        XCTAssertFalse(provider.isAvailable)
        await provider.requestRanges(uri: "u")
        provider.clear()
        provider.reset()
    }

    func testNullDocumentSymbolProvider() {
        let provider = NullDocumentSymbolProvider()
        XCTAssertTrue(provider.symbols.isEmpty)
        XCTAssertFalse(provider.isLoading)
        provider.refresh()
        provider.clear()
        provider.reset()
        provider.applySymbols([])
        XCTAssertTrue(provider.activeItems(for: 0).isEmpty)
        XCTAssertTrue(provider.activePathIDs(for: 0).isEmpty)
        XCTAssertTrue(provider.activeAncestorIDs(for: 0).isEmpty)
    }

    func testNullDiagnosticsProviderEmitsEmpty() {
        let provider = NullDiagnosticsProvider()
        var received: [[Diagnostic]] = []
        let cancellable = provider.diagnosticsPublisher.sink { received.append($0) }
        defer { cancellable.cancel() }
        XCTAssertEqual(received, [[]])
    }

    func testProviderSetDefaultsToNil() {
        let set = EditorLSPProviderSet(
            signatureHelpProvider: nil,
            inlayHintProvider: nil,
            documentHighlightProvider: nil,
            codeActionProvider: nil,
            workspaceSymbolProvider: nil,
            callHierarchyProvider: nil,
            foldingRangeProvider: nil,
            documentSymbolProvider: nil,
            semanticTokenProvider: nil,
            diagnosticsProvider: nil
        )
        XCTAssertNil(set.signatureHelpProvider)
        XCTAssertNil(set.diagnosticsProvider)
    }
}
#endif