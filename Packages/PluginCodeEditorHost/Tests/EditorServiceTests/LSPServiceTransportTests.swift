#if canImport(XCTest)
import EditorKernel
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// Covers `LSPService` request/lifecycle paths against `StubLSPTransport`.
@MainActor
final class LSPServiceTransportTests: XCTestCase {

    private func decode<T: Decodable>(_ json: String) -> T {
        // Test fixtures are trusted literals, so a failure here is a test bug.
        try! JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    private func makeService(stub: StubLSPTransport) -> LSPService {
        let service = LSPService()
        service.activeLanguageId = "swift"
        service.setProjectRootPath("/tmp/quill-service-tests")
        service.installTransportForTests(stub)
        return service
    }

    private let sampleRange = LSPRange(
        start: Position(line: 0, character: 0),
        end: Position(line: 0, character: 3)
    )

    // MARK: - No transport

    func testRequestsWithoutTransportReturnEmptyResults() async {
        let service = LSPService()
        XCTAssertNil(service.installedTransportForTests)
        XCTAssertNil(service.currentSemanticTokenMap)
        XCTAssertTrue(service.completionTriggerCharacters.isEmpty)
        XCTAssertFalse(service.codeActionResolveSupported)
        XCTAssertFalse(service.supportsInlayHints)
        XCTAssertFalse(service.supportsWillSave)
        XCTAssertFalse(service.supportsWillSaveWaitUntil)

        let items = await service.requestCompletion(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertTrue(items.isEmpty)
        let hover = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(hover)
        let raw = await service.requestHoverRaw(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(raw)
        let definition = await service.requestDefinition(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(definition)
        let references = await service.requestReferences(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertTrue(references.isEmpty)
        let symbols = await service.requestDocumentSymbols(uri: "file:///a.swift")
        XCTAssertTrue(symbols.isEmpty)
        let rename = await service.requestRename(
            uri: "file:///a.swift", line: 0, character: 0, newName: "x"
        )
        XCTAssertNil(rename)
        let formatting = await service.requestFormatting(
            uri: "file:///a.swift", tabSize: 4, insertSpaces: true
        )
        XCTAssertNil(formatting)
        let tokens = await service.requestSemanticTokens(uri: "file:///a.swift")
        XCTAssertNil(tokens)
        let delta = await service.requestSemanticTokensDelta(
            uri: "file:///a.swift", previousResultId: "r"
        )
        XCTAssertNil(delta)
        let signature = await service.requestSignatureHelp(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNil(signature)
        let hints = await service.requestInlayHint(
            uri: "file:///a.swift", startLine: 0, startCharacter: 0, endLine: 1, endCharacter: 0
        )
        XCTAssertNil(hints)
        let highlights = await service.requestDocumentHighlight(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertTrue(highlights.isEmpty)
        let actions = await service.requestCodeAction(
            uri: "file:///a.swift", range: sampleRange, diagnostics: []
        )
        XCTAssertTrue(actions.isEmpty)
        let resolved = await service.resolveCodeAction(CodeAction(title: "a"))
        XCTAssertNil(resolved)
        let declaration = await service.requestDeclaration(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNil(declaration)
        let typeDefinition = await service.requestTypeDefinition(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNil(typeDefinition)
        let implementation = await service.requestImplementation(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNil(implementation)
        let folding = await service.requestFoldingRange(uri: "file:///a.swift")
        XCTAssertTrue(folding.isEmpty)
        let selection = await service.requestSelectionRange(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertTrue(selection.isEmpty)
        let links = await service.requestDocumentLinks(uri: "file:///a.swift")
        XCTAssertTrue(links.isEmpty)
        let colors = await service.requestDocumentColors(uri: "file:///a.swift")
        XCTAssertTrue(colors.isEmpty)
        let presentations = await service.requestColorPresentation(
            uri: "file:///a.swift", red: 1, green: 0, blue: 0, alpha: 1, range: sampleRange
        )
        XCTAssertTrue(presentations.isEmpty)
        let prepare = await service.requestCallHierarchyPrepare(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertTrue(prepare.isEmpty)
        let symbolResponse = await service.requestWorkspaceSymbols(query: "q")
        XCTAssertNil(symbolResponse)
        let command = await service.executeCommand(command: "c")
        XCTAssertNil(command)
    }

    // MARK: - Success paths

    func testCompletionParsesItemArray() async {
        let stub = StubLSPTransport()
        stub.completionResponse = decode(#"[{"label":"a"},{"label":"b"}]"#)
        let service = makeService(stub: stub)

        let items = await service.requestCompletion(uri: "file:///a.swift", line: 1, character: 2)
        XCTAssertEqual(items.map(\.label), ["a", "b"])
        XCTAssertTrue(stub.calls.contains("completion"))
    }

    func testCompletionParsesCompletionList() async {
        let stub = StubLSPTransport()
        stub.completionResponse = decode(#"{"isIncomplete":false,"items":[{"label":"listed"}]}"#)
        let service = makeService(stub: stub)

        let items = await service.requestCompletion(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertEqual(items.map(\.label), ["listed"])
    }

    func testHoverParsesAllContentShapes() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)

        stub.hoverResponse = decode("{\"contents\":{\"kind\":\"markdown\",\"value\":\"# doc\"}}")
        let markup = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertEqual(markup, "# doc")

        stub.hoverResponse = decode(#"{"contents":"plain"}"#)
        let plain = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertEqual(plain, "plain")

        stub.hoverResponse = decode(#"{"contents":{"language":"swift","value":"let a = 1"}}"#)
        let code = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertEqual(code, "```\nlet a = 1\n```")

        stub.hoverResponse = decode(
            #"{"contents":[{"language":"swift","value":"let a = 1"},"plain"]}"#
        )
        let combined = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertEqual(combined, "```\nlet a = 1\n```\n---\nplain")

        stub.hoverResponse = nil
        let missing = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(missing)
    }

    func testHoverInvokesCallback() async {
        let stub = StubLSPTransport()
        stub.hoverResponse = decode(#"{"contents":"doc"}"#)
        let service = makeService(stub: stub)
        let expectation = expectation(description: "hover callback")
        service.onHover = { content in
            XCTAssertEqual(content, "doc")
            expectation.fulfill()
        }
        _ = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        await fulfillment(of: [expectation], timeout: 2)
    }

    func testDefinitionParsingShapes() async throws {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)

        stub.definitionResponse = decode(
            #"{"uri":"file:///single.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}"#
        )
        let single = await service.requestDefinition(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(single?.uri, "file:///single.swift")

        stub.definitionResponse = decode(
            #"[{"uri":"file:///first.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}]"#
        )
        let first = await service.requestDefinition(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(first?.uri, "file:///first.swift")

        stub.definitionResponse = decode(
            #"[{"targetUri":"file:///link.swift","targetRange":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"targetSelectionRange":{"start":{"line":2,"character":1},"end":{"line":2,"character":3}}}]"#
        )
        let linked = await service.requestDefinition(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(linked?.uri, "file:///link.swift")
        XCTAssertEqual(linked?.range.start.line, 2)

        stub.definitionResponse = nil
        let none = await service.requestDefinition(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(none)

        // The same branches are exposed through the public location parser.
        XCTAssertNil(service.parseLocationResponse(nil))
        XCTAssertEqual(
            service.parseLocationResponse(
                decode(#"{"uri":"file:///x.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}"#)
            )?.uri,
            "file:///x.swift"
        )
        XCTAssertNil(service.parseLocationResponse(decode(#"[]"#)))
        XCTAssertNil(
            service.parseLocationResponse(
                ThreeTypeOption<Location, [Location], [LocationLink]>.optionC([])
            )
        )
    }

    func testReferencesAndSymbols() async {
        let stub = StubLSPTransport()
        stub.referencesResponse = decode(
            #"[{"uri":"file:///a.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}]"#
        )
        stub.documentSymbolsResponse = decode(
            #"[{"name":"foo","kind":12,"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"selectionRange":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}]"#
        )
        let service = makeService(stub: stub)

        let references = await service.requestReferences(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(references.count, 1)

        let symbols = await service.requestDocumentSymbols(uri: "file:///a.swift")
        XCTAssertEqual(symbols.map(\.name), ["foo"])
    }

    func testRenameAndFormatting() async {
        let stub = StubLSPTransport()
        stub.renameResponse = decode(#"{"changes":null}"#)
        stub.formattingResponse = decode(
            #"[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"newText":"x"}]"#
        )
        let service = makeService(stub: stub)

        let rename = await service.requestRename(
            uri: "file:///a.swift", line: 0, character: 0, newName: "renamed"
        )
        XCTAssertNotNil(rename)

        let edits = await service.requestFormatting(
            uri: "file:///a.swift", tabSize: 2, insertSpaces: false
        )
        XCTAssertEqual(edits?.first?.newText, "x")
    }

    func testSemanticTokensAndMap() async {
        let stub = StubLSPTransport()
        stub.semanticTokensResponse = decode(#"{"resultId":"r1","data":[0,0,3,0,0]}"#)
        stub.semanticTokensDeltaResponse = decode(
            #"{"resultId":"r2","edits":[{"start":0,"deleteCount":0,"data":[0,0,1,0,0]}]}"#
        )
        stub.completionTriggerCharacters = [".", ":"]
        stub.semanticTokenMap = SemanticTokenMap(
            semanticCapability: .optionA(
                SemanticTokensOptions(
                    legend: SemanticTokensLegend(tokenTypes: ["keyword"], tokenModifiers: []),
                    range: nil,
                    full: nil
                )
            )
        )
        let service = makeService(stub: stub)

        let tokens = await service.requestSemanticTokens(uri: "file:///a.swift")
        XCTAssertEqual(tokens?.resultId, "r1")

        let delta = await service.requestSemanticTokensDelta(
            uri: "file:///a.swift", previousResultId: "r1"
        )
        XCTAssertNotNil(delta)

        XCTAssertEqual(service.completionTriggerCharacters, [".", ":"])
        XCTAssertNotNil(service.currentSemanticTokenMap)
    }

    func testSignatureHelpAndInlayHints() async {
        let stub = StubLSPTransport()
        stub.signatureHelpResponse = decode(
            #"{"signatures":[{"label":"f(x:)"}],"activeSignature":0,"activeParameter":0}"#
        )
        stub.inlayHintResponse = decode(
            #"[{"position":{"line":0,"character":1},"label":": Int"}]"#
        )
        stub.capabilities.inlayHintProvider = .optionA(true)
        stub.capabilities.signatureHelpProvider = SignatureHelpOptions()
        let service = makeService(stub: stub)

        let help = await service.requestSignatureHelp(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(help?.signatures.count, 1)

        XCTAssertTrue(service.supportsInlayHints)
        let hints = await service.requestInlayHint(
            uri: "file:///a.swift", startLine: 0, startCharacter: 0, endLine: 1, endCharacter: 0
        )
        XCTAssertEqual(hints?.count, 1)
    }

    func testDocumentHighlight() async {
        let stub = StubLSPTransport()
        stub.documentHighlightResponse = decode(
            #"[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":3}},"kind":1}]"#
        )
        stub.capabilities.documentHighlightProvider = .optionA(true)
        let service = makeService(stub: stub)

        let highlights = await service.requestDocumentHighlight(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(highlights.count, 1)
    }

    func testCodeActionRequiresProviderCapability() async {
        let stub = StubLSPTransport()
        stub.codeActionsResponse = [CodeAction(title: "Fix")]
        let service = makeService(stub: stub)

        // Without a codeActionProvider the request short-circuits.
        var actions = await service.requestCodeAction(
            uri: "file:///a.swift", range: sampleRange, diagnostics: []
        )
        XCTAssertTrue(actions.isEmpty)
        XCTAssertFalse(stub.calls.contains("codeAction"))

        stub.capabilities.codeActionProvider = .optionB(
            CodeActionOptions(workDoneProgress: nil, codeActionKinds: nil, resolveProvider: true)
        )
        actions = await service.requestCodeAction(
            uri: "file:///a.swift", range: sampleRange, diagnostics: []
        )
        XCTAssertEqual(actions.map(\.title), ["Fix"])
        XCTAssertTrue(service.codeActionResolveSupported)

        stub.codeActionResolveResponse = CodeAction(title: "Resolved")
        let resolved = await service.resolveCodeAction(CodeAction(title: "Fix"))
        XCTAssertEqual(resolved?.title, "Resolved")

        // resolveProvider false -> resolve is unsupported.
        stub.capabilities.codeActionProvider = .optionB(
            CodeActionOptions(workDoneProgress: nil, codeActionKinds: nil, resolveProvider: false)
        )
        XCTAssertFalse(service.codeActionResolveSupported)
        let value1 = await service.resolveCodeAction(CodeAction(title: "Fix"))
        XCTAssertNil(value1)
    }

    func testDeclarationTypeDefinitionImplementationRequireCapabilities() async {
        let stub = StubLSPTransport()
        let locationJSON =
            #"[{"uri":"file:///target.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}]"#
        let service = makeService(stub: stub)

        // Capabilities missing -> nil, transport untouched.
        let value2 = await service.requestDeclaration(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value2)
        let value3 = await service.requestTypeDefinition(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value3)
        let value4 = await service.requestImplementation(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value4)

        stub.capabilities.declarationProvider = .optionA(true)
        stub.capabilities.typeDefinitionProvider = .optionA(true)
        stub.capabilities.implementationProvider = .optionA(true)
        stub.declarationResponse = decode(locationJSON)
        stub.typeDefinitionResponse = decode(locationJSON)
        stub.implementationResponse = decode(locationJSON)

        let declaration = await service.requestDeclaration(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNotNil(declaration)
        let typeDefinition = await service.requestTypeDefinition(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNotNil(typeDefinition)
        let implementation = await service.requestImplementation(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertNotNil(implementation)
    }

    func testFoldingSelectionAndLinks() async {
        let stub = StubLSPTransport()
        stub.foldingRangeResponse = decode(#"[{"startLine":0,"endLine":4}]"#)
        stub.selectionRangeResponse = decode(
            #"[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":2}}}]"#
        )
        stub.documentLinkResponse = decode(
            #"[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":2}},"target":"file:///t.swift"}]"#
        )
        stub.resolvedLinkResponse = decode(
            #"{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":2}},"target":"file:///r.swift"}"#
        )
        stub.capabilities.foldingRangeProvider = .optionA(true)
        stub.capabilities.documentLinkProvider = DocumentLinkOptions()
        let service = makeService(stub: stub)

        let folding = await service.requestFoldingRange(uri: "file:///a.swift")
        XCTAssertEqual(folding.first?.endLine, 4)

        let selection = await service.requestSelectionRange(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(selection.count, 1)

        let links = await service.requestDocumentLinks(uri: "file:///a.swift")
        XCTAssertEqual(links.first?.target, "file:///t.swift")

        let resolved = await service.resolveDocumentLinkLSP(
            DocumentLink(range: sampleRange, target: nil, tooltip: nil, data: nil)
        )
        XCTAssertEqual(resolved?.target, "file:///r.swift")
    }

    func testColorsAndCallHierarchy() async {
        let stub = StubLSPTransport()
        stub.documentColorResponse = decode(
            #"[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":2}},"color":{"red":1,"green":0,"blue":0,"alpha":1}}]"#
        )
        stub.colorPresentationResponse = decode("[{\"label\":\"#ff0000\"}]")
        stub.callHierarchyPrepareResponse = decode(
            #"[{"name":"f","kind":12,"uri":"file:///a.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"selectionRange":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}]"#
        )
        stub.incomingCallsResponse = decode(
            #"[{"from":{"name":"g","kind":12,"uri":"file:///a.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"selectionRange":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}},"fromRanges":[]}]"#
        )
        stub.outgoingCallsResponse = decode(
            #"[{"to":{"name":"h","kind":12,"uri":"file:///a.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"selectionRange":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}},"fromRanges":[]}]"#
        )
        stub.capabilities.colorProvider = .optionA(true)
        stub.capabilities.callHierarchyProvider = .optionA(true)
        let service = makeService(stub: stub)

        let colors = await service.requestDocumentColors(uri: "file:///a.swift")
        XCTAssertEqual(colors.count, 1)

        let presentations = await service.requestColorPresentation(
            uri: "file:///a.swift", red: 1, green: 0, blue: 0, alpha: 1, range: sampleRange
        )
        XCTAssertEqual(presentations.first?.label, "#ff0000")

        let prepared = await service.requestCallHierarchyPrepare(
            uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertEqual(prepared.count, 1)

        let item = try! decode(#"{"name":"f","kind":12,"uri":"file:///a.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"selectionRange":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}"#) as CallHierarchyItem
        let incoming = await service.requestCallHierarchyIncomingCalls(item: item)
        XCTAssertEqual(incoming.count, 1)
        let outgoing = await service.requestCallHierarchyOutgoingCalls(item: item)
        XCTAssertEqual(outgoing.count, 1)
    }

    func testWorkspaceSymbolsAndExecuteCommand() async {
        let stub = StubLSPTransport()
        stub.workspaceSymbolResponse = decode(
            #"[{"name":"sym","kind":12,"location":{"uri":"file:///a.swift","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}}}}]"#
        )
        stub.executeCommandResponse = .string("done")
        let service = makeService(stub: stub)

        let symbols = await service.requestWorkspaceSymbols(query: "sym")
        XCTAssertNotNil(symbols)

        let result = await service.executeCommand(command: "do.it", arguments: [.string("a")])
        XCTAssertEqual(result, .string("done"))
        XCTAssertEqual(stub.executedCommands.first?.command, "do.it")
    }

    // MARK: - Error paths

    func testRequestsSwallowTransportErrors() async {
        let stub = StubLSPTransport()
        stub.requestError = StubLSPTransport.StubError.boom
        stub.capabilities.declarationProvider = .optionA(true)
        stub.capabilities.typeDefinitionProvider = .optionA(true)
        stub.capabilities.implementationProvider = .optionA(true)
        stub.capabilities.codeActionProvider = .optionB(
            CodeActionOptions(workDoneProgress: nil, codeActionKinds: nil, resolveProvider: true)
        )
        let service = makeService(stub: stub)

        let items = await service.requestCompletion(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertTrue(items.isEmpty)
        let value5 = await service.requestHover(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value5)
        let value6 = await service.requestHoverRaw(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value6)
        let value7 = await service.requestDefinition(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value7)
        let value8 = await service.requestReferences(uri: "file:///a.swift", line: 0, character: 0).isEmpty
        XCTAssertTrue(value8)
        let value9 = await service.requestDocumentSymbols(uri: "file:///a.swift").isEmpty
        XCTAssertTrue(value9)
        let value101 = await service.requestRename(uri: "file:///a.swift", line: 0, character: 0, newName: "n")
        XCTAssertNil(value101)
        let value102 = await service.requestFormatting(uri: "file:///a.swift", tabSize: 4, insertSpaces: true)
        XCTAssertNil(value102)
        let value10 = await service.requestSemanticTokens(uri: "file:///a.swift")
        XCTAssertNil(value10)
        let value103 = await service.requestSemanticTokensDelta(uri: "file:///a.swift", previousResultId: "r")
        XCTAssertNil(value103)
        let value104 = await service.requestSignatureHelp(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value104)
        let value105 = await service.requestInlayHint(
uri: "file:///a.swift", startLine: 0, startCharacter: 0, endLine: 1, endCharacter: 0
        )
        XCTAssertNil(value105)
        let value106 = await service.requestDocumentHighlight(
uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertTrue(value106.isEmpty)
        let value107 = await service.requestCodeAction(
uri: "file:///a.swift", range: sampleRange, diagnostics: []
        )
        XCTAssertTrue(value107.isEmpty)
        let value11 = await service.resolveCodeAction(CodeAction(title: "a"))
        XCTAssertNil(value11)
        let value12 = await service.requestDeclaration(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value12)
        let value13 = await service.requestTypeDefinition(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value13)
        let value14 = await service.requestImplementation(uri: "file:///a.swift", line: 0, character: 0)
        XCTAssertNil(value14)
        let value15 = await service.requestFoldingRange(uri: "file:///a.swift").isEmpty
        XCTAssertTrue(value15)
        let value16 = await service.requestSelectionRange(uri: "file:///a.swift", line: 0, character: 0).isEmpty
        XCTAssertTrue(value16)
        let value17 = await service.requestDocumentLinks(uri: "file:///a.swift").isEmpty
        XCTAssertTrue(value17)
        let value18 = await service.requestDocumentColors(uri: "file:///a.swift").isEmpty
        XCTAssertTrue(value18)
        let value108 = await service.requestColorPresentation(
uri: "file:///a.swift", red: 0, green: 0, blue: 0, alpha: 1, range: sampleRange
        )
        XCTAssertTrue(value108.isEmpty)
        let value109 = await service.requestCallHierarchyPrepare(
uri: "file:///a.swift", line: 0, character: 0
        )
        XCTAssertTrue(value109.isEmpty)
        let value19 = await service.requestWorkspaceSymbols(query: "q")
        XCTAssertNil(value19)
        let value20 = await service.executeCommand(command: "c")
        XCTAssertNil(value20)
    }

    // MARK: - Document lifecycle

    func testOpenDocumentForwardsToTransportAndTracksState() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)

        await service.openDocument(
            uri: "file:///a.swift", languageId: "swift", text: "let a = 1", version: 2
        )
        XCTAssertEqual(stub.openedDocuments.count, 1)
        XCTAssertEqual(stub.openedDocuments.first?.text, "let a = 1")
        XCTAssertEqual(stub.openedDocuments.first?.version, 2)
    }

    func testOpenDocumentWithoutProjectRootIsIgnored() async {
        let stub = StubLSPTransport()
        let service = LSPService()
        service.activeLanguageId = "swift"
        service.installTransportForTests(stub)

        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "x")
        XCTAssertTrue(stub.openedDocuments.isEmpty)
    }

    func testSwitchingDocumentsClosesPrevious() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)

        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a")
        await service.openDocument(uri: "file:///b.swift", languageId: "swift", text: "b")

        XCTAssertEqual(stub.closedURIs, ["file:///a.swift"])
        XCTAssertEqual(stub.openedDocuments.count, 2)
    }

    func testOpenDocumentFailureIsSwallowed() async {
        let stub = StubLSPTransport()
        stub.lifecycleError = StubLSPTransport.StubError.boom
        let service = makeService(stub: stub)

        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a")
        XCTAssertTrue(stub.openedDocuments.isEmpty)
    }

    func testCloseDocumentForwardsToTransport() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)
        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a")

        service.closeDocument(uri: "file:///a.swift")
        // `closeDocument` dispatches onto a task; let it run.
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(stub.closedURIs, ["file:///a.swift"])
    }

    func testCloseDocumentWithoutTransportIsSafe() async {
        let service = LSPService()
        service.closeDocument(uri: "file:///a.swift")
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(service.installedTransportForTests)
    }

    func testUpdateDocumentSnapshotOnlyTracksCurrentDocument() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)
        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a", version: 1)

        service.updateDocumentSnapshot(uri: "file:///a.swift", text: "updated")
        service.documentDidChange(
            uri: "file:///a.swift",
            range: sampleRange,
            text: "x",
            version: 2
        )
        service.updateDocumentSnapshot(uri: "file:///other.swift", text: "ignored")

        try? await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(stub.incrementalChanges.count, 1)
        XCTAssertEqual(stub.incrementalChanges.first?.fullText, "updated")
    }

    func testDocumentDidChangeIgnoresNonCurrentDocument() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)
        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a")

        service.documentDidChange(
            uri: "file:///other.swift",
            range: sampleRange,
            text: "x",
            version: 1
        )
        try? await Task.sleep(nanoseconds: 450_000_000)
        XCTAssertTrue(stub.incrementalChanges.isEmpty)
    }

    // MARK: - Capability flags

    func testWillSaveFlagsFollowCapabilities() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)

        stub.capabilities.textDocumentSync = .optionA(
            TextDocumentSyncOptions(
                openClose: true,
                change: .full,
                willSave: true,
                willSaveWaitUntil: true,
                save: nil
            )
        )
        XCTAssertTrue(service.supportsWillSave)
        XCTAssertTrue(service.supportsWillSaveWaitUntil)

        stub.capabilities.textDocumentSync = .optionB(.incremental)
        XCTAssertFalse(service.supportsWillSave)
        XCTAssertFalse(service.supportsWillSaveWaitUntil)
    }

    // MARK: - Static helpers

    func testBuildServerPathAndKindParsing() {
        XCTAssertEqual(
            LSPService.buildServerKind(from: .hash(["buildServerKind": .string("xcode")])),
            "xcode"
        )
        XCTAssertNil(LSPService.buildServerKind(from: .hash(["buildServerKind": .string("  ")])))
        XCTAssertNil(LSPService.buildServerKind(from: nil))

        XCTAssertEqual(
            LSPService.buildServerPath(from: .hash(["buildServerPath": .string("/tmp/build")])),
            "/tmp/build"
        )
        XCTAssertNil(LSPService.buildServerPath(from: .hash(["buildServerPath": .string(" ")])))
        XCTAssertNil(LSPService.buildServerPath(from: nil))
    }

    // MARK: - Diagnostics

    func testPublishDiagnosticsFiltersToCurrentDocument() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)
        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a")

        service.handlePublishDiagnostics(
            PublishDiagnosticsParams(
                uri: "file:///other.swift",
                version: nil,
                diagnostics: []
            )
        )
        XCTAssertTrue(service.currentDiagnostics.isEmpty)
    }

    func testPublishDiagnosticsUsesCurrentDocumentDiagnostics() async {
        let stub = StubLSPTransport()
        let service = makeService(stub: stub)
        await service.openDocument(uri: "file:///a.swift", languageId: "swift", text: "a")

        let diagnostic: Diagnostic = try! JSONDecoder().decode(
            Diagnostic.self,
            from: Data(
                #"{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":1}},"severity":1,"message":"boom"}"#
                    .utf8
            )
        )
        service.handlePublishDiagnostics(
            PublishDiagnosticsParams(uri: "file:///a.swift", version: nil, diagnostics: [diagnostic])
        )
        XCTAssertEqual(service.currentDiagnostics.count, 1)
    }

    func testPublishDiagnosticsWithoutCurrentDocumentIsIgnored() async {
        let service = LSPService()
        service.handlePublishDiagnostics(
            PublishDiagnosticsParams(uri: "file:///a.swift", version: nil, diagnostics: [])
        )
        XCTAssertTrue(service.currentDiagnostics.isEmpty)
    }
}
#endif