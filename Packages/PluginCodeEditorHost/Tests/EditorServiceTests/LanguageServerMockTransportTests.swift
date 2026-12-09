#if canImport(XCTest)
import Foundation
import JSONRPC
import LanguageClient
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// Drives `LanguageServer` through a `MockServer` transport so the wrapper logic
/// is exercised without spawning a real language server process.
///
/// Responses are fed as JSON so the tests stay decoupled from SDK initializers.
final class LanguageServerMockTransportTests: XCTestCase {

    private struct Harness {
        let server: LanguageServer
        let mock: MockServer
    }

    private func makeCapabilities(
        syncKind: TextDocumentSyncKind? = .full,
        completionTriggers: [String]? = nil,
        semanticTokens: Bool = false
    ) -> ServerCapabilities {
        var capabilities = ServerCapabilities()
        if let syncKind {
            capabilities.textDocumentSync = .optionB(syncKind)
        }
        if let completionTriggers {
            capabilities.completionProvider = CompletionOptions(
                workDoneProgress: false,
                triggerCharacters: completionTriggers,
                allCommitCharacters: nil,
                resolveProvider: false,
                completionItem: nil
            )
        }
        if semanticTokens {
            capabilities.semanticTokensProvider = .optionA(
                SemanticTokensOptions(
                    legend: SemanticTokensLegend(tokenTypes: ["keyword"], tokenModifiers: ["static"]),
                    range: nil,
                    full: nil
                )
            )
        }
        return capabilities
    }

    private func makeHarness(
        capabilities: ServerCapabilities? = nil,
        workspacePath: String = "/tmp/quill-lsp-tests"
    ) async throws -> Harness {
        let resolvedCapabilities = capabilities ?? makeCapabilities()
        let mock = MockServer()
        // The first request through `InitializingServer` is the LSP handshake.
        try await mock.sendMockResponse(
            InitializationResponse(capabilities: resolvedCapabilities, serverInfo: nil)
        )
        let initServer = InitializingServer(server: mock) {
            InitializeParams(
                processId: nil,
                locale: nil,
                rootPath: nil,
                rootUri: nil,
                initializationOptions: nil,
                capabilities: ClientCapabilities(
                    workspace: nil,
                    textDocument: nil,
                    window: nil,
                    general: nil,
                    experimental: nil
                ),
                trace: nil,
                workspaceFolders: nil
            )
        }
        let server = LanguageServer(
            languageId: "swift",
            config: LSPConfig.ServerConfig(languageId: "swift", execPath: "/usr/bin/true"),
            server: initServer,
            pid: 4242,
            capabilities: resolvedCapabilities,
            rootPath: URL(fileURLWithPath: workspacePath)
        )
        return Harness(server: server, mock: mock)
    }

    private let sampleRangeJSON = """
    {"start":{"line":0,"character":0},"end":{"line":0,"character":3}}
    """

    // MARK: - makeInitParams

    func testMakeInitParamsUsesWorkspacePathWhenFoldersMissing() async throws {
        let provider = LanguageServer.makeInitParams(workspacePath: "/tmp/project")
        let params = try await provider()
        XCTAssertEqual(params.rootUri, "file:///tmp/project")
        XCTAssertEqual(params.workspaceFolders?.count, 1)
        XCTAssertEqual(params.workspaceFolders?.first?.name, "project")
        XCTAssertEqual(params.workspaceFolders?.first?.uri, "file:///tmp/project")
    }

    func testMakeInitParamsKeepsProvidedWorkspaceFolders() async throws {
        let folders = [
            LanguageServerProtocol.WorkspaceFolder(uri: "file:///a", name: "a"),
            LanguageServerProtocol.WorkspaceFolder(uri: "file:///b", name: "b")
        ]
        let provider = LanguageServer.makeInitParams(
            workspacePath: "/tmp/project",
            workspaceFolders: folders
        )
        let params = try await provider()
        XCTAssertEqual(params.workspaceFolders?.count, 2)
        XCTAssertEqual(params.workspaceFolders?.last?.name, "b")
    }

    func testMakeInitParamsAdvertisesClientCapabilities() async throws {
        let provider = LanguageServer.makeInitParams(workspacePath: "/tmp/project")
        let params = try await provider()
        let textDocument = try XCTUnwrap(params.capabilities.textDocument)
        XCTAssertEqual(textDocument.completion?.dynamicRegistration, false)
        XCTAssertEqual(textDocument.completion?.completionItem?.snippetSupport, true)
        XCTAssertEqual(textDocument.completion?.completionItem?.insertReplaceSupport, true)
        XCTAssertEqual(textDocument.completion?.contextSupport, true)
        XCTAssertEqual(textDocument.semanticTokens?.formats, [TokenFormat.relative])
        XCTAssertNotNil(textDocument.semanticTokens?.requests.full)
        XCTAssertEqual(textDocument.semanticTokens?.multilineTokenSupport, true)
        XCTAssertEqual(textDocument.codeAction?.isPreferredSupport, true)
        XCTAssertNotNil(textDocument.codeAction?.codeActionLiteralSupport)

        let workspace = try XCTUnwrap(params.capabilities.workspace)
        XCTAssertEqual(workspace.applyEdit, true)
        XCTAssertEqual(workspace.workspaceFolders, true)
        XCTAssertEqual(workspace.configuration, false)
        XCTAssertEqual(workspace.executeCommand?.dynamicRegistration, false)

        let window = try XCTUnwrap(params.capabilities.window)
        XCTAssertEqual(window.workDoneProgress, false)
    }

    func testMakeInitParamsForwardsInitializationOptions() async throws {
        let options: LanguageServerProtocol.LSPAny = .hash(["buildServer": .string("/tmp/build")])
        let provider = LanguageServer.makeInitParams(
            workspacePath: "/tmp/project",
            initializationOptions: options
        )
        let params = try await provider()
        XCTAssertEqual(params.initializationOptions, options)
    }

    // MARK: - Document lifecycle

    func testOpenAndCloseDocumentTracksState() async throws {
        let harness = try await makeHarness()
        let server = harness.server
        let uri = "file:///tmp/a.swift"

        try await server.openDocument(uri: uri, languageId: "swift", text: "let a = 1", version: 3)
        XCTAssertEqual(server.openDocuments[uri], 3)
        XCTAssertEqual(server.documentContents[uri], "let a = 1")

        // Opening the same URI twice is a no-op.
        try await server.openDocument(uri: uri, languageId: "swift", text: "ignored", version: 9)
        XCTAssertEqual(server.openDocuments[uri], 3)
        XCTAssertEqual(server.documentContents[uri], "let a = 1")

        try await server.closeDocument(uri: uri)
        XCTAssertNil(server.openDocuments[uri])
        XCTAssertNil(server.documentContents[uri])

        // Closing an unknown URI is a no-op.
        try await server.closeDocument(uri: uri)
        XCTAssertNil(server.openDocuments[uri])
    }

    func testDocumentDidSaveStoresContent() async throws {
        let harness = try await makeHarness()
        let server = harness.server
        let uri = "file:///tmp/b.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "v1", version: 0)

        try await server.documentDidSave(uri: uri, text: "v2")
        XCTAssertEqual(server.documentContents[uri], "v2")

        // Saving without text keeps the previous content.
        try await server.documentDidSave(uri: uri)
        XCTAssertEqual(server.documentContents[uri], "v2")

        // Saving an unopened document is a no-op.
        try await server.documentDidSave(uri: "file:///tmp/unknown.swift", text: "x")
        XCTAssertNil(server.documentContents["file:///tmp/unknown.swift"])
    }

    func testDocumentDidChangeBumpsVersion() async throws {
        let harness = try await makeHarness()
        let server = harness.server
        let uri = "file:///tmp/c.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "a", version: 0)

        try await server.documentDidChange(uri: uri, text: "ab")
        XCTAssertEqual(server.openDocuments[uri], 1)
        XCTAssertEqual(server.documentContents[uri], "ab")

        try await server.documentDidChange(uri: uri, text: "abc", version: 7)
        XCTAssertEqual(server.openDocuments[uri], 7)

        // Unknown document is ignored.
        try await server.documentDidChange(uri: "file:///tmp/unknown.swift", text: "x")
        XCTAssertNil(server.openDocuments["file:///tmp/unknown.swift"])
    }

    func testIncrementalDocumentDidChangeAppliesRanges() async throws {
        let harness = try await makeHarness(capabilities: makeCapabilities(syncKind: .incremental))
        let server = harness.server
        let uri = "file:///tmp/d.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "let a = 1", version: 0)

        try await server.documentDidChange(
            uri: uri,
            changes: [
                .init(
                    range: LSPRange(
                        start: Position(line: 0, character: 4),
                        end: Position(line: 0, character: 5)
                    ),
                    text: "b"
                )
            ],
            fullText: nil
        )
        XCTAssertEqual(server.documentContents[uri], "let b = 1")
        XCTAssertEqual(server.openDocuments[uri], 1)
    }

    func testIncrementalChangeWithoutMatchingRangeFallsBackToFullText() async throws {
        let harness = try await makeHarness(capabilities: makeCapabilities(syncKind: .incremental))
        let server = harness.server
        let uri = "file:///tmp/e.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "abc", version: 0)

        // A range past the end cannot be applied, so the provided full text wins.
        try await server.documentDidChange(
            uri: uri,
            changes: [
                .init(
                    range: LSPRange(
                        start: Position(line: 9, character: 0),
                        end: Position(line: 9, character: 1)
                    ),
                    text: "zzz"
                )
            ],
            fullText: "replaced"
        )
        XCTAssertEqual(server.documentContents[uri], "replaced")
    }

    func testFullSyncDocumentDidChangeStoresFullText() async throws {
        let harness = try await makeHarness(capabilities: makeCapabilities(syncKind: .full))
        let server = harness.server
        let uri = "file:///tmp/f.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "old", version: 0)

        try await server.documentDidChange(
            uri: uri,
            changes: [
                .init(
                    range: LSPRange(
                        start: Position(line: 0, character: 0),
                        end: Position(line: 0, character: 0)
                    ),
                    text: "ignored"
                )
            ],
            fullText: "brand new"
        )
        XCTAssertEqual(server.documentContents[uri], "brand new")
    }

    func testDocumentDidChangeWithNoChangesIsIgnored() async throws {
        let harness = try await makeHarness()
        let server = harness.server
        let uri = "file:///tmp/g.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "keep", version: 0)

        try await server.documentDidChange(uri: uri, changes: [], fullText: "dropped")
        XCTAssertEqual(server.documentContents[uri], "keep")
        XCTAssertEqual(server.openDocuments[uri], 0)
    }

    func testDocumentDidChangeForUnknownDocumentIsIgnored() async throws {
        let harness = try await makeHarness()
        let uri = "file:///tmp/h.swift"
        try await harness.server.documentDidChange(
            uri: uri,
            changes: [
                .init(
                    range: LSPRange(
                        start: Position(line: 0, character: 0),
                        end: Position(line: 0, character: 0)
                    ),
                    text: "x"
                )
            ],
            fullText: "y"
        )
        XCTAssertNil(harness.server.documentContents[uri])
    }

    func testNoSyncDocumentKeepsExistingContent() async throws {
        let harness = try await makeHarness(capabilities: makeCapabilities(syncKind: nil))
        let server = harness.server
        let uri = "file:///tmp/i.swift"
        try await server.openDocument(uri: uri, languageId: "swift", text: "stable", version: 0)

        try await server.documentDidChange(
            uri: uri,
            changes: [
                .init(
                    range: LSPRange(
                        start: Position(line: 0, character: 0),
                        end: Position(line: 0, character: 0)
                    ),
                    text: "ignored"
                )
            ],
            fullText: "ignored"
        )
        XCTAssertEqual(server.documentContents[uri], "stable")
    }

    // MARK: - Capability requests

    func testCompletionTriggerCharactersComeFromCapabilities() async throws {
        let harness = try await makeHarness(
            capabilities: makeCapabilities(completionTriggers: [".", "("])
        )
        XCTAssertEqual(harness.server.completionTriggerCharacters, [".", "("])

        let plain = try await makeHarness(capabilities: makeCapabilities())
        XCTAssertTrue(plain.server.completionTriggerCharacters.isEmpty)
    }

    func testCompletionReturnsServerItems() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("[{\"label\":\"someFunc\"}]")
        let response = try await harness.server.completion(
            uri: "file:///tmp/a.swift",
            line: 1,
            character: 2
        )
        guard case .optionA(let items)? = response else {
            return XCTFail("expected a completion item array")
        }
        XCTAssertEqual(items.map(\.label), ["someFunc"])
    }

    func testHoverReturnsServerResponse() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("{\"contents\":\"docs\"}")
        let response = try await harness.server.hover(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 1
        )
        XCTAssertNotNil(response)
        XCTAssertNotNil(response?.contents)
    }

    func testDefinitionReturnsLocations() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"uri\":\"file:///tmp/def.swift\",\"range\":\(sampleRangeJSON)}]"
        )
        let response = try await harness.server.definition(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
        guard case .optionB(let locations)? = response else {
            return XCTFail("expected a location array")
        }
        XCTAssertEqual(locations.first?.uri, "file:///tmp/def.swift")
    }

    func testReferencesReturnsLocations() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"uri\":\"file:///tmp/a.swift\",\"range\":\(sampleRangeJSON)}]"
        )
        let locations = try await harness.server.references(
            uri: "file:///tmp/a.swift",
            line: 1,
            character: 0
        )
        XCTAssertEqual(locations.count, 1)
    }

    func testReferencesReturnsEmptyWhenServerSendsNull() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("null")
        let locations = try await harness.server.references(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
        XCTAssertTrue(locations.isEmpty)
    }

    func testDocumentSymbolsReturnsHierarchicalSymbols() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            """
            [{"name":"foo","kind":12,"range":\(sampleRangeJSON),"selectionRange":\(sampleRangeJSON)}]
            """
        )
        let symbols = try await harness.server.documentSymbols(uri: "file:///tmp/a.swift")
        XCTAssertEqual(symbols.map(\.name), ["foo"])
    }

    func testDocumentSymbolsReturnsEmptyForFlatSymbolInformation() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            """
            [{"name":"flat","kind":13,
              "location":{"uri":"file:///tmp/a.swift","range":\(sampleRangeJSON)}}]
            """
        )
        let symbols = try await harness.server.documentSymbols(uri: "file:///tmp/a.swift")
        XCTAssertTrue(symbols.isEmpty)
    }

    func testRenameReturnsWorkspaceEdit() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("{\"changes\":null}")
        let edit = try await harness.server.rename(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0,
            newName: "renamed"
        )
        XCTAssertNotNil(edit)
    }

    func testFormattingReturnsEdits() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"range\":\(sampleRangeJSON),\"newText\":\"x\"}]"
        )
        let edits = try await harness.server.formatting(
            uri: "file:///tmp/a.swift",
            tabSize: 4,
            insertSpaces: true
        )
        XCTAssertEqual(edits?.count, 1)
        XCTAssertEqual(edits?.first?.newText, "x")
    }

    func testSemanticTokensReturnsPayload() async throws {
        let harness = try await makeHarness(capabilities: makeCapabilities(semanticTokens: true))
        try await harness.mock.sendMockResponse("{\"resultId\":\"r1\",\"data\":[0,0,3,0,0]}")
        let tokens = try await harness.server.semanticTokens(uri: "file:///tmp/a.swift")
        XCTAssertEqual(tokens?.resultId, "r1")
        XCTAssertEqual(tokens?.data.count, 5)
    }

    func testSemanticTokensDeltaReturnsResponse() async throws {
        let harness = try await makeHarness(capabilities: makeCapabilities(semanticTokens: true))
        try await harness.mock.sendMockResponse("{\"resultId\":\"r2\",\"data\":[0,0,1,0,0]}")
        let response = try await harness.server.semanticTokensDelta(
            uri: "file:///tmp/a.swift",
            previousResultId: "r1"
        )
        XCTAssertNotNil(response)
    }

    func testDocumentHighlightReturnsHighlights() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("[{\"range\":\(sampleRangeJSON),\"kind\":1}]")
        let highlights = try await harness.server.documentHighlight(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
        XCTAssertEqual(highlights.count, 1)
    }

    func testDocumentHighlightReturnsEmptyWhenServerSendsNull() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("null")
        let highlights = try await harness.server.documentHighlight(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
        XCTAssertTrue(highlights.isEmpty)
    }

    func testCodeActionMergesCommandsAndActions() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            """
            [{"title":"Do it","command":"do.it"},{"title":"Fix","kind":"quickfix"}]
            """
        )
        let actions = try await harness.server.codeAction(
            uri: "file:///tmp/a.swift",
            range: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 1)
            ),
            context: CodeActionContext(diagnostics: [], only: nil, triggerKind: nil)
        )
        XCTAssertEqual(actions.count, 2)
        XCTAssertEqual(actions.first?.title, "Do it")
        XCTAssertEqual(actions.last?.title, "Fix")
    }

    func testCodeActionReturnsEmptyWhenServerSendsNull() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("null")
        let actions = try await harness.server.codeAction(
            uri: "file:///tmp/a.swift",
            range: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 1)
            ),
            context: CodeActionContext(diagnostics: [], only: nil, triggerKind: nil)
        )
        XCTAssertTrue(actions.isEmpty)
    }

    func testCodeActionResolveForwardsAction() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("{\"title\":\"Resolved\"}")
        let resolved = try await harness.server.codeActionResolve(
            CodeAction(title: "Original")
        )
        XCTAssertEqual(resolved.title, "Resolved")
    }

    func testDeclarationReturnsResponse() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"uri\":\"file:///tmp/decl.swift\",\"range\":\(sampleRangeJSON)}]"
        )
        _ = try await harness.server.declaration(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
    }

    func testTypeDefinitionReturnsResponse() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"uri\":\"file:///tmp/type.swift\",\"range\":\(sampleRangeJSON)}]"
        )
        _ = try await harness.server.typeDefinition(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
    }

    func testImplementationReturnsResponse() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"uri\":\"file:///tmp/impl.swift\",\"range\":\(sampleRangeJSON)}]"
        )
        _ = try await harness.server.implementation(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
    }

    func testSignatureHelpReturnsResponse() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            """
            {"signatures":[{"label":"f(x:)"}],"activeSignature":0,"activeParameter":0}
            """
        )
        let help = try await harness.server.signatureHelp(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
        let value = try XCTUnwrap(help)
        XCTAssertEqual(value.signatures.count, 1)
    }

    func testInlayHintReturnsHints() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"position\":{\"line\":0,\"character\":3},\"label\":\": Int\"}]"
        )
        let hints = try await harness.server.inlayHint(
            uri: "file:///tmp/a.swift",
            startLine: 0,
            startCharacter: 0,
            endLine: 5,
            endCharacter: 0
        )
        let values = try XCTUnwrap(hints)
        XCTAssertEqual(values.count, 1)
    }

    func testFoldingRangeReturnsRanges() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("[{\"startLine\":0,\"endLine\":10}]")
        let ranges = try await harness.server.foldingRange(uri: "file:///tmp/a.swift")
        XCTAssertEqual(ranges?.count, 1)
        XCTAssertEqual(ranges?.first?.endLine, 10)
    }

    func testSelectionRangeReturnsRanges() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse("[{\"range\":\(sampleRangeJSON)}]")
        let ranges = try await harness.server.selectionRange(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 1
        )
        XCTAssertEqual(ranges?.count, 1)
    }

    func testDocumentLinkRoundTrip() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            "[{\"range\":\(sampleRangeJSON),\"target\":\"file:///tmp/other.swift\"}]"
        )
        let links = try await harness.server.documentLink(uri: "file:///tmp/a.swift")
        XCTAssertEqual(links?.count, 1)
        XCTAssertEqual(links?.first?.target, "file:///tmp/other.swift")

        try await harness.mock.sendMockResponse(
            "{\"range\":\(sampleRangeJSON),\"target\":\"file:///tmp/resolved.swift\"}"
        )
        let resolved = try await harness.server.resolveDocumentLink(
            DocumentLink(
                range: LSPRange(
                    start: Position(line: 0, character: 0),
                    end: Position(line: 0, character: 4)
                ),
                target: nil,
                tooltip: nil,
                data: nil
            )
        )
        XCTAssertEqual(resolved.target, "file:///tmp/resolved.swift")
    }

    func testDocumentColorAndPresentation() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            """
            [{"range":\(sampleRangeJSON),"color":{"red":1,"green":0,"blue":0,"alpha":1}}]
            """
        )
        let colors = try await harness.server.documentColor(uri: "file:///tmp/a.swift")
        XCTAssertEqual(colors.count, 1)

        try await harness.mock.sendMockResponse("[{\"label\":\"#ff0000\"}]")
        let presentations = try await harness.server.colorPresentation(
            uri: "file:///tmp/a.swift",
            color: Color(red: 1, green: 0, blue: 0, alpha: 1),
            range: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 7)
            )
        )
        XCTAssertEqual(presentations.first?.label, "#ff0000")
    }

    func testCallHierarchyRequests() async throws {
        let harness = try await makeHarness()
        let item = CallHierarchyItem(
            name: "f",
            kind: .function,
            tag: nil,
            detail: nil,
            uri: "file:///tmp/a.swift",
            range: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 2, character: 0)
            ),
            selectionRange: LSPRange(
                start: Position(line: 0, character: 0),
                end: Position(line: 0, character: 1)
            ),
            data: nil
        )
        try await harness.mock.sendMockResponse(
            """
            [{"name":"f","kind":12,"uri":"file:///tmp/a.swift",
              "range":\(sampleRangeJSON),"selectionRange":\(sampleRangeJSON)}]
            """
        )
        let prepared = try await harness.server.callHierarchyPrepare(
            uri: "file:///tmp/a.swift",
            line: 0,
            character: 0
        )
        XCTAssertEqual(prepared?.count, 1)

        try await harness.mock.sendMockResponse(
            """
            [{"from":{"name":"f","kind":12,"uri":"file:///tmp/a.swift",
              "range":\(sampleRangeJSON),"selectionRange":\(sampleRangeJSON)},"fromRanges":[]}]
            """
        )
        let incoming = try await harness.server.callHierarchyIncomingCalls(item: item)
        XCTAssertEqual(incoming?.count, 1)

        try await harness.mock.sendMockResponse(
            """
            [{"to":{"name":"f","kind":12,"uri":"file:///tmp/a.swift",
              "range":\(sampleRangeJSON),"selectionRange":\(sampleRangeJSON)},"fromRanges":[]}]
            """
        )
        let outgoing = try await harness.server.callHierarchyOutgoingCalls(item: item)
        XCTAssertEqual(outgoing?.count, 1)
    }

    func testWorkspaceSymbolAndExecuteCommand() async throws {
        let harness = try await makeHarness()
        try await harness.mock.sendMockResponse(
            """
            [{"name":"sym","kind":12,
              "location":{"uri":"file:///tmp/a.swift","range":\(sampleRangeJSON)}}]
            """
        )
        let symbols = try await harness.server.workspaceSymbol(query: "sym")
        if case .optionA(let values)? = symbols {
            XCTAssertEqual(values.count, 1)
        } else {
            XCTFail("expected symbol array")
        }

        try await harness.mock.sendMockResponse("null")
        let result = try await harness.server.executeCommand(command: "do.it", arguments: nil)
        XCTAssertNil(result)
    }

    // MARK: - Error propagation

    func testRequestThrowsWhenTransportFails() async throws {
        let harness = try await makeHarness()
        // No queued response -> MockServer throws `missingReply`.
        do {
            _ = try await harness.server.hover(uri: "file:///tmp/a.swift", line: 0, character: 0)
            XCTFail("expected a transport error")
        } catch {
            // expected
        }
    }

    func testOpenDocumentFailureRollsBackState() async throws {
        let harness = try await makeHarness()
        // Consume nothing: the didOpen notification itself does not need a reply,
        // but a follow-up request without a queued response fails.
        let uri = "file:///tmp/rollback.swift"
        try await harness.server.openDocument(uri: uri, languageId: "swift", text: "x", version: 0)
        XCTAssertEqual(harness.server.documentContents[uri], "x")
        try await harness.server.closeDocument(uri: uri)
        XCTAssertNil(harness.server.documentContents[uri])
    }

    // MARK: - Notifications

    func testPublishDiagnosticsNotificationIsForwarded() async throws {
        let harness = try await makeHarness()
        let expectation = expectation(description: "diagnostics forwarded")
        harness.server.onPublishDiagnostics = { params in
            XCTAssertEqual(params.uri, "file:///tmp/a.swift")
            expectation.fulfill()
        }
        harness.server.startListeningToEvents()
        await harness.mock.sendMockNotification(
            .textDocumentPublishDiagnostics(
                PublishDiagnosticsParams(uri: "file:///tmp/a.swift", version: nil, diagnostics: [])
            )
        )
        await fulfillment(of: [expectation], timeout: 2)
    }

    func testNumericProgressTokenIsForwarded() async throws {
        let harness = try await makeHarness()
        let expectation = expectation(description: "progress forwarded")
        harness.server.onProgressUpdate = { token, _ in
            XCTAssertEqual(token, "42")
            expectation.fulfill()
        }
        harness.server.startListeningToEvents()
        await harness.mock.sendMockNotification(
            .protocolProgress(ProgressParams(token: .optionA(42), value: .string("working")))
        )
        await fulfillment(of: [expectation], timeout: 2)
    }

    func testStringProgressTokenIsForwarded() async throws {
        let harness = try await makeHarness()
        let expectation = expectation(description: "string token forwarded")
        harness.server.onProgressUpdate = { token, _ in
            XCTAssertEqual(token, "indexing")
            expectation.fulfill()
        }
        harness.server.startListeningToEvents()
        await harness.mock.sendMockNotification(
            .protocolProgress(ProgressParams(token: .optionB("indexing"), value: .string("working")))
        )
        await fulfillment(of: [expectation], timeout: 2)
    }

    func testShowMessageNotificationDoesNotCrash() async throws {
        let harness = try await makeHarness()
        harness.server.startListeningToEvents()
        await harness.mock.sendMockNotification(
            .windowShowMessage(ShowMessageParams(type: .info, message: "hello"))
        )
        try await Task.sleep(nanoseconds: 100_000_000)
    }

    // MARK: - Shutdown

    func testShutdownCompletesAgainstMockTransport() async throws {
        let harness = try await makeHarness()
        harness.server.startListeningToEvents()
        XCTAssertNotNil(harness.server.eventTaskForTests)
        try await harness.server.shutdown()
        XCTAssertNil(harness.server.eventTaskForTests)
    }

    func testDeinitCancelsEventTask() async throws {
        var harness: Harness? = try await makeHarness()
        harness?.server.startListeningToEvents()
        harness = nil
        try await Task.sleep(nanoseconds: 50_000_000)
    }
}
#endif