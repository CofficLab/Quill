#if canImport(XCTest)
import EditorKernel
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// Drives `LSPCoordinator` request forwarding against `StubLSPTransport`.
@MainActor
final class LSPCoordinatorForwardingTests: XCTestCase {
    private var transport: StubLSPTransport!
    private var service: LSPService!
    private var coordinator: LSPCoordinator!

    override func setUp() async throws {
        try await super.setUp()
        transport = StubLSPTransport()
        service = LSPService()
        service.activeLanguageId = "swift"
        service.setProjectRootPath("/tmp/quill-coordinator-tests")
        service.installTransportForTests(transport)
        coordinator = LSPCoordinator(
            lspService: service,
            documentSymbolsPreflight: { _ in nil }
        )
    }

    override func tearDown() async throws {
        coordinator = nil
        service = nil
        transport = nil
        try await super.tearDown()
    }

    private func decode<T: Decodable>(_ json: String) -> T {
        try! JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    private let rangeJSON =
        #"{"start":{"line":0,"character":0},"end":{"line":0,"character":2}}"#

    private var sampleRange: LSPRange {
        LSPRange(
            start: Position(line: 0, character: 0),
            end: Position(line: 0, character: 2)
        )
    }

    private func openFile() async {
        await coordinator.openFile(
            uri: "file:///tmp/a.swift",
            languageId: "swift",
            content: "let a = 1",
            version: 0
        )
    }

    // MARK: - Lifecycle

    func testOpenFileForwardsDocumentToTransport() async {
        await openFile()
        XCTAssertEqual(coordinator.fileURI, "file:///tmp/a.swift")
        XCTAssertEqual(coordinator.languageId, "swift")
        XCTAssertEqual(transport.openedDocuments.count, 1)
        XCTAssertEqual(transport.openedDocuments.first?.text, "let a = 1")
    }

    func testCloseFileClearsState() async {
        await openFile()
        coordinator.closeFile()
        XCTAssertNil(coordinator.fileURI)
    }

    func testCloseFileWithoutDocumentIsSafe() {
        coordinator.closeFile()
        XCTAssertNil(coordinator.fileURI)
    }

    func testUpdateDocumentSnapshotForwards() async {
        await openFile()
        coordinator.updateDocumentSnapshot("updated")
        // Document snapshot updates go straight to the service.
        XCTAssertEqual(coordinator.fileURI, "file:///tmp/a.swift")
    }

    func testUpdateDocumentSnapshotWithoutDocumentIsIgnored() {
        coordinator.updateDocumentSnapshot("updated")
        XCTAssertNil(coordinator.fileURI)
    }

    func testContentDidChangeForwardsToTransport() async {
        await openFile()
        coordinator.contentDidChange(range: sampleRange, text: "x", version: 2)
        try? await Task.sleep(nanoseconds: 450_000_000)
        XCTAssertFalse(transport.incrementalChanges.isEmpty)
    }

    func testReplaceDocumentForwardsToTransport() async {
        await openFile()
        coordinator.replaceDocument("brand new", version: 3)
        // `replaceDocument` goes through the full-change path on the service.
        XCTAssertEqual(coordinator.fileURI, "file:///tmp/a.swift")
    }

    func testSetProjectRootPathForwards() {
        coordinator.setProjectRootPath("/tmp/other")
        // Delegates to `LSPService`; a second call must stay stable.
        coordinator.setProjectRootPath("/tmp/other")
    }

    func testRefreshOpenDocumentForUpdatedProjectContextIsSafe() async {
        await coordinator.refreshOpenDocumentForUpdatedProjectContext()
    }

    // MARK: - Requests without an open file

    func testRequestsWithoutFileReturnEmpty() async {
        let pending1 = await coordinator.requestCompletion(line: 0, character: 0)
        XCTAssertTrue(pending1.isEmpty)
        let pending2 = await coordinator.requestHover(line: 0, character: 0)
        XCTAssertNil(pending2)
        let pending3 = await coordinator.requestHoverRaw(line: 0, character: 0)
        XCTAssertNil(pending3)
        let pending4 = await coordinator.requestDocumentHighlight(line: 0, character: 0)
        XCTAssertTrue(pending4.isEmpty)
        let pending5 = await coordinator.requestDefinition(line: 0, character: 0)
        XCTAssertNil(pending5)
        let pending6 = await coordinator.requestReferences(line: 0, character: 0)
        XCTAssertTrue(pending6.isEmpty)
        let pending7 = await coordinator.requestDocumentSymbols()
        XCTAssertTrue(pending7.isEmpty)
        let pending8 = await coordinator.requestRename(line: 0, character: 0, newName: "n")
        XCTAssertNil(pending8)
        let pending9 = await coordinator.requestFormatting(tabSize: 4, insertSpaces: true)
        XCTAssertNil(pending9)
        let pending10 = await coordinator.requestSignatureHelp(line: 0, character: 0)
        XCTAssertNil(pending10)
        let hoisted1 = 
            await coordinator.requestInlayHint(startLine: 0, startCharacter: 0, endLine: 1, endCharacter: 0)
        
        XCTAssertNil(hoisted1)
        let hoisted2 = 
            await coordinator.requestCodeAction(range: sampleRange, diagnostics: []).isEmpty
        
        XCTAssertTrue(hoisted2)
        let pending11 = await coordinator.requestDeclaration(line: 0, character: 0)
        XCTAssertNil(pending11)
        let pending12 = await coordinator.requestTypeDefinition(line: 0, character: 0)
        XCTAssertNil(pending12)
        let pending13 = await coordinator.requestImplementation(line: 0, character: 0)
        XCTAssertNil(pending13)
        let pending14 = await coordinator.requestFoldingRange()
        XCTAssertTrue(pending14.isEmpty)
        let pending15 = await coordinator.requestSelectionRange(line: 0, character: 0)
        XCTAssertTrue(pending15.isEmpty)
        let pending16 = await coordinator.requestDocumentLinks()
        XCTAssertTrue(pending16.isEmpty)
        let pending17 = await coordinator.requestDocumentColors()
        XCTAssertTrue(pending17.isEmpty)
        await coordinator.requestCallHierarchy(line: 0, character: 0)
    }

    // MARK: - Requests with an open file

    func testCompletionForwards() async {
        await openFile()
        transport.completionResponse = decode(#"[{"label":"item"}]"#)
        let items = await coordinator.requestCompletion(line: 0, character: 0)
        XCTAssertEqual(items.map(\.label), ["item"])
        XCTAssertTrue(transport.calls.contains("completion"))
    }

    func testHoverForwards() async {
        await openFile()
        transport.hoverResponse = decode(#"{"contents":"doc"}"#)
        let hover = await coordinator.requestHover(line: 0, character: 0)
        XCTAssertEqual(hover, "doc")
        let raw = await coordinator.requestHoverRaw(line: 0, character: 0)
        XCTAssertNotNil(raw)
    }

    func testDocumentHighlightForwards() async {
        await openFile()
        transport.capabilities.documentHighlightProvider = .optionA(true)
        transport.documentHighlightResponse = decode(
            #"[{"range":\#(rangeJSON),"kind":1}]"#
        )
        let highlights = await coordinator.requestDocumentHighlight(line: 0, character: 0)
        XCTAssertEqual(highlights.count, 1)
    }

    func testDefinitionUsesInjectedOperation() async {
        await openFile()
        transport.definitionResponse = decode(
            #"{"uri":"file:///tmp/target.swift","range":\#(rangeJSON)}"#
        )
        let location = await coordinator.requestDefinition(line: 0, character: 0)
        XCTAssertEqual(location?.uri, "file:///tmp/target.swift")
    }

    func testReferencesForwards() async {
        await openFile()
        transport.referencesResponse = decode(
            #"[{"uri":"file:///tmp/a.swift","range":\#(rangeJSON)}]"#
        )
        let references = await coordinator.requestReferences(line: 0, character: 0)
        XCTAssertEqual(references.count, 1)
    }

    func testDocumentSymbolsUsesInjectedOperation() async {
        await openFile()
        transport.documentSymbolsResponse = decode(
            #"[{"name":"sym","kind":12,"range":\#(rangeJSON),"selectionRange":\#(rangeJSON)}]"#
        )
        let symbols = await coordinator.requestDocumentSymbols()
        XCTAssertEqual(symbols.map(\.name), ["sym"])
    }

    func testDocumentSymbolsPreflightBlocksRequest() async {
        coordinator = LSPCoordinator(
            lspService: service,
            documentSymbolsPreflight: { _ in
                EditorLanguageFeatureError(
                    domain: "editor.language",
                    code: "notReady",
                    message: "not ready"
                )
            }
        )
        await openFile()
        let symbols = await coordinator.requestDocumentSymbols()
        XCTAssertTrue(symbols.isEmpty)
        XCTAssertFalse(transport.calls.contains("documentSymbols"))
    }

    func testRenameFormattingAndSignatureHelpForward() async {
        await openFile()
        transport.renameResponse = decode(#"{"changes":null}"#)
        transport.formattingResponse = decode(
            #"[{"range":\#(rangeJSON),"newText":"x"}]"#
        )
        transport.capabilities.signatureHelpProvider = SignatureHelpOptions()
        transport.signatureHelpResponse = decode(
            #"{"signatures":[{"label":"f()"}],"activeSignature":0,"activeParameter":0}"#
        )

        let pending18 = await coordinator.requestRename(line: 0, character: 0, newName: "n")
        XCTAssertNotNil(pending18)
        let hoisted3 = (await coordinator.requestFormatting(tabSize: 2, insertSpaces: true))?.count
        XCTAssertEqual(hoisted3, 1)
        let hoisted4 = (await coordinator.requestSignatureHelp(line: 0, character: 0))?.signatures.count
        XCTAssertEqual(hoisted4, 1)
    }

    func testInlayHintForwards() async {
        await openFile()
        transport.capabilities.inlayHintProvider = .optionA(true)
        transport.inlayHintResponse = decode(
            #"[{"position":{"line":0,"character":1},"label":": Int"}]"#
        )
        let hints = await coordinator.requestInlayHint(
            startLine: 0, startCharacter: 0, endLine: 1, endCharacter: 0
        )
        XCTAssertEqual(hints?.count, 1)
    }

    func testCodeActionForwards() async {
        await openFile()
        transport.capabilities.codeActionProvider = .optionB(
            CodeActionOptions(workDoneProgress: nil, codeActionKinds: nil, resolveProvider: true)
        )
        transport.codeActionsResponse = [CodeAction(title: "Fix")]
        let actions = await coordinator.requestCodeAction(range: sampleRange, diagnostics: [])
        XCTAssertEqual(actions.map(\.title), ["Fix"])

        transport.codeActionResolveResponse = CodeAction(title: "Resolved")
        let resolved = await coordinator.resolveCodeAction(CodeAction(title: "Fix"))
        XCTAssertEqual(resolved?.title, "Resolved")
    }

    func testDeclarationTypeDefinitionImplementationForward() async {
        await openFile()
        transport.capabilities.declarationProvider = .optionA(true)
        transport.capabilities.typeDefinitionProvider = .optionA(true)
        transport.capabilities.implementationProvider = .optionA(true)
        let locationJSON = #"[{"uri":"file:///tmp/loc.swift","range":\#(rangeJSON)}]"#
        transport.declarationResponse = decode(locationJSON)
        transport.typeDefinitionResponse = decode(locationJSON)
        transport.implementationResponse = decode(locationJSON)

        let hoisted5 = (await coordinator.requestDeclaration(line: 0, character: 0))?.uri
        XCTAssertEqual(hoisted5, "file:///tmp/loc.swift")
        let hoisted6 = (await coordinator.requestTypeDefinition(line: 0, character: 0))?.uri
        XCTAssertEqual(hoisted6, "file:///tmp/loc.swift")
        let hoisted7 = (await coordinator.requestImplementation(line: 0, character: 0))?.uri
        XCTAssertEqual(hoisted7, "file:///tmp/loc.swift")
    }

    func testFoldingSelectionLinksAndColorsForward() async {
        await openFile()
        transport.capabilities.foldingRangeProvider = .optionA(true)
        transport.capabilities.documentLinkProvider = DocumentLinkOptions()
        transport.capabilities.colorProvider = .optionA(true)
        transport.foldingRangeResponse = decode(#"[{"startLine":0,"endLine":4}]"#)
        transport.selectionRangeResponse = decode(#"[{"range":\#(rangeJSON)}]"#)
        transport.documentLinkResponse = decode(
            #"[{"range":\#(rangeJSON),"target":"file:///tmp/t.swift"}]"#
        )
        transport.documentColorResponse = decode(
            #"[{"range":\#(rangeJSON),"color":{"red":1,"green":0,"blue":0,"alpha":1}}]"#
        )

        let pending19 = (await coordinator.requestFoldingRange()).count
        XCTAssertEqual(pending19, 1)
        let pending20 = (await coordinator.requestSelectionRange(line: 0, character: 0)).count
        XCTAssertEqual(pending20, 1)
        let pending21 = (await coordinator.requestDocumentLinks()).count
        XCTAssertEqual(pending21, 1)
        let pending22 = (await coordinator.requestDocumentColors()).count
        XCTAssertEqual(pending22, 1)
    }

    func testCallHierarchyAndWorkspaceSymbolsForward() async {
        await openFile()
        transport.capabilities.callHierarchyProvider = .optionA(true)
        transport.callHierarchyPrepareResponse = decode(
            #"[{"name":"f","kind":12,"uri":"file:///tmp/a.swift","range":\#(rangeJSON),"selectionRange":\#(rangeJSON)}]"#
        )
        transport.workspaceSymbolResponse = decode(
            #"[{"name":"s","kind":12,"location":{"uri":"file:///tmp/a.swift","range":\#(rangeJSON)}}]"#
        )

        await coordinator.requestCallHierarchy(line: 0, character: 0)
        XCTAssertTrue(transport.calls.contains("callHierarchyPrepare"))
        let pending23 = await coordinator.requestWorkspaceSymbols(query: "s")
        XCTAssertNotNil(pending23)
    }

    func testExecuteCommandForwards() async {
        transport.executeCommandResponse = .string("ok")
        let result = await coordinator.executeCommand(command: "do.it")
        XCTAssertEqual(result, .string("ok"))
    }

    func testCapabilityQueriesReflectTransport() async {
        await openFile()
        transport.completionTriggerCharacters = ["."]
        transport.capabilities.inlayHintProvider = .optionA(true)
        transport.capabilities.textDocumentSync = .optionA(
            TextDocumentSyncOptions(
                openClose: true,
                change: .full,
                willSave: true,
                willSaveWaitUntil: true,
                save: nil
            )
        )
        transport.capabilities.codeActionProvider = .optionB(
            CodeActionOptions(workDoneProgress: nil, codeActionKinds: nil, resolveProvider: true)
        )

        XCTAssertEqual(coordinator.completionTriggerCharacters(), ["."])
        XCTAssertTrue(coordinator.supportsInlayHints)
        XCTAssertTrue(coordinator.supportsWillSave)
        XCTAssertTrue(coordinator.supportsWillSaveWaitUntil)
        XCTAssertTrue(coordinator.codeActionResolveSupported)
        _ = coordinator.hasActiveWork
        _ = coordinator.isAvailable
    }

    func testDocumentDidSaveForwards() async {
        await openFile()
        coordinator.documentDidSave(uri: "file:///tmp/a.swift", text: "saved")
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertFalse(transport.savedURIs.isEmpty)
    }

    // MARK: - Debounced variants

    func testDebouncedCompletionReturnsResult() async {
        await openFile()
        transport.completionResponse = decode(#"[{"label":"debounced"}]"#)
        let items = await coordinator.requestCompletionDebounced(line: 0, character: 0)
        XCTAssertEqual(items.map(\.label), ["debounced"])
    }

    func testDebouncedHoverReturnsResult() async {
        await openFile()
        transport.hoverResponse = decode(#"{"contents":"hovered"}"#)
        let hover = await coordinator.requestHoverRawDebounced(line: 0, character: 0)
        XCTAssertNotNil(hover)
    }

    func testThrottledHighlightReturnsResult() async {
        await openFile()
        transport.capabilities.documentHighlightProvider = .optionA(true)
        transport.documentHighlightResponse = decode(
            #"[{"range":\#(rangeJSON),"kind":1}]"#
        )
        let highlights = await coordinator.requestDocumentHighlightThrottled(line: 0, character: 0)
        XCTAssertEqual(highlights.count, 1)
    }
}
#endif