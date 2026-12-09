#if canImport(XCTest)
import EditorKernel
import EditorSource
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// A configurable in-memory `LSPTransport` used to drive `LSPService` without a
/// language server process.
final class StubLSPTransport: LSPTransport, @unchecked Sendable {

    enum StubError: Error, Equatable {
        case boom
        case transportClosed
    }

    // MARK: State

    var rootPath = URL(fileURLWithPath: "/tmp/stub-root")
    var capabilities = ServerCapabilities()
    var semanticTokenMap: SemanticTokenMap?
    var completionTriggerCharacters: Set<String> = []

    // MARK: Recorded calls

    private(set) var calls: [String] = []
    private(set) var openedDocuments: [(uri: String, languageId: String, text: String, version: Int)] = []
    private(set) var closedURIs: [String] = []
    private(set) var savedURIs: [(uri: String, text: String?)] = []
    private(set) var changedDocuments: [(uri: String, text: String, version: Int?)] = []
    private(set) var incrementalChanges:
        [(uri: String, changes: [LanguageServer.DocumentChange], fullText: String?)] = []
    private(set) var executedCommands: [(command: String, arguments: [LSPAny]?)] = []

    /// When set, every request throws this error.
    var requestError: Error?
    /// When set, document lifecycle calls throw this error.
    var lifecycleError: Error?

    // MARK: Configurable responses

    var completionResponse: CompletionResponse = nil
    var hoverResponse: HoverResponse = nil
    var definitionResponse: DefinitionResponse = nil
    var referencesResponse: [Location] = []
    var documentSymbolsResponse: [DocumentSymbol] = []
    var renameResponse: WorkspaceEdit?
    var formattingResponse: [TextEdit]?
    var semanticTokensResponse: SemanticTokens?
    var semanticTokensDeltaResponse: SemanticTokensDeltaResponse = nil
    var signatureHelpResponse: SignatureHelpResponse = nil
    var inlayHintResponse: InlayHintResponse = nil
    var documentHighlightResponse: [DocumentHighlight] = []
    var codeActionsResponse: [CodeAction] = []
    var codeActionResolveResponse: CodeAction?
    var declarationResponse: DeclarationResponse = nil
    var typeDefinitionResponse: TypeDefinitionResponse = nil
    var implementationResponse: ImplementationResponse = nil
    var foldingRangeResponse: FoldingRangeResponse = nil
    var selectionRangeResponse: [SelectionRange]?
    var documentLinkResponse: [DocumentLink]?
    var resolvedLinkResponse: DocumentLink?
    var documentColorResponse: [ColorInformation] = []
    var colorPresentationResponse: [ColorPresentation] = []
    var callHierarchyPrepareResponse: [CallHierarchyItem]?
    var incomingCallsResponse: [CallHierarchyIncomingCall]?
    var outgoingCallsResponse: [CallHierarchyOutgoingCall]?
    var workspaceSymbolResponse: WorkspaceSymbolResponse = nil
    var executeCommandResponse: LSPAny?

    private func record(_ name: String) {
        calls.append(name)
    }

    private func failIfNeeded() throws {
        if let requestError { throw requestError }
    }

    private func failLifecycleIfNeeded() throws {
        if let lifecycleError { throw lifecycleError }
    }

    // MARK: Document lifecycle

    func openDocument(uri: String, languageId: String, text: String, version: Int) async throws {
        record("openDocument")
        try failLifecycleIfNeeded()
        openedDocuments.append((uri, languageId, text, version))
    }

    func closeDocument(uri: String) async throws {
        record("closeDocument")
        try failLifecycleIfNeeded()
        closedURIs.append(uri)
    }

    func documentDidSave(uri: String, text: String?) async throws {
        record("documentDidSave")
        try failLifecycleIfNeeded()
        savedURIs.append((uri, text))
    }

    func documentDidChange(uri: String, text: String, version explicitVersion: Int?) async throws {
        record("documentDidChangeFull")
        try failLifecycleIfNeeded()
        changedDocuments.append((uri, text, explicitVersion))
    }

    func documentDidChange(
        uri: String,
        changes: [LanguageServer.DocumentChange],
        fullText: String?,
        version explicitVersion: Int?
    ) async throws {
        record("documentDidChangeIncremental")
        try failLifecycleIfNeeded()
        incrementalChanges.append((uri, changes, fullText))
    }

    // MARK: Requests

    func completion(uri: String, line: Int, character: Int) async throws -> CompletionResponse {
        record("completion")
        try failIfNeeded()
        return completionResponse
    }

    func hover(uri: String, line: Int, character: Int) async throws -> HoverResponse {
        record("hover")
        try failIfNeeded()
        return hoverResponse
    }

    func definition(uri: String, line: Int, character: Int) async throws -> DefinitionResponse {
        record("definition")
        try failIfNeeded()
        return definitionResponse
    }

    func references(uri: String, line: Int, character: Int) async throws -> [Location] {
        record("references")
        try failIfNeeded()
        return referencesResponse
    }

    func documentSymbols(uri: String) async throws -> [DocumentSymbol] {
        record("documentSymbols")
        try failIfNeeded()
        return documentSymbolsResponse
    }

    func rename(uri: String, line: Int, character: Int, newName: String) async throws -> WorkspaceEdit? {
        record("rename")
        try failIfNeeded()
        return renameResponse
    }

    func formatting(uri: String, tabSize: Int, insertSpaces: Bool) async throws -> [TextEdit]? {
        record("formatting")
        try failIfNeeded()
        return formattingResponse
    }

    func semanticTokens(uri: String) async throws -> SemanticTokens? {
        record("semanticTokens")
        try failIfNeeded()
        return semanticTokensResponse
    }

    func semanticTokensDelta(uri: String, previousResultId: String) async throws
        -> SemanticTokensDeltaResponse {
        record("semanticTokensDelta")
        try failIfNeeded()
        return semanticTokensDeltaResponse
    }

    func signatureHelp(uri: String, line: Int, character: Int) async throws -> SignatureHelpResponse {
        record("signatureHelp")
        try failIfNeeded()
        return signatureHelpResponse
    }

    func inlayHint(
        uri: String,
        startLine: Int,
        startCharacter: Int,
        endLine: Int,
        endCharacter: Int
    ) async throws -> InlayHintResponse {
        record("inlayHint")
        try failIfNeeded()
        return inlayHintResponse
    }

    func documentHighlight(uri: String, line: Int, character: Int) async throws -> [DocumentHighlight] {
        record("documentHighlight")
        try failIfNeeded()
        return documentHighlightResponse
    }

    func codeAction(
        uri: String,
        range: LSPRange,
        context: CodeActionContext
    ) async throws -> [CodeAction] {
        record("codeAction")
        try failIfNeeded()
        return codeActionsResponse
    }

    func codeActionResolve(_ action: CodeAction) async throws -> CodeAction {
        record("codeActionResolve")
        try failIfNeeded()
        return codeActionResolveResponse ?? action
    }

    func declaration(uri: String, line: Int, character: Int) async throws -> DeclarationResponse {
        record("declaration")
        try failIfNeeded()
        return declarationResponse
    }

    func typeDefinition(uri: String, line: Int, character: Int) async throws -> TypeDefinitionResponse {
        record("typeDefinition")
        try failIfNeeded()
        return typeDefinitionResponse
    }

    func implementation(uri: String, line: Int, character: Int) async throws -> ImplementationResponse {
        record("implementation")
        try failIfNeeded()
        return implementationResponse
    }

    func foldingRange(uri: String) async throws -> FoldingRangeResponse {
        record("foldingRange")
        try failIfNeeded()
        return foldingRangeResponse
    }

    func selectionRange(uri: String, line: Int, character: Int) async throws -> [SelectionRange]? {
        record("selectionRange")
        try failIfNeeded()
        return selectionRangeResponse
    }

    func documentLink(uri: String) async throws -> [DocumentLink]? {
        record("documentLink")
        try failIfNeeded()
        return documentLinkResponse
    }

    func resolveDocumentLink(_ link: DocumentLink) async throws -> DocumentLink {
        record("resolveDocumentLink")
        try failIfNeeded()
        return resolvedLinkResponse ?? link
    }

    func documentColor(uri: String) async throws -> [ColorInformation] {
        record("documentColor")
        try failIfNeeded()
        return documentColorResponse
    }

    func colorPresentation(uri: String, color: Color, range: LSPRange) async throws
        -> [ColorPresentation] {
        record("colorPresentation")
        try failIfNeeded()
        return colorPresentationResponse
    }

    func callHierarchyPrepare(uri: String, line: Int, character: Int) async throws
        -> [CallHierarchyItem]? {
        record("callHierarchyPrepare")
        try failIfNeeded()
        return callHierarchyPrepareResponse
    }

    func callHierarchyIncomingCalls(item: CallHierarchyItem) async throws
        -> [CallHierarchyIncomingCall]? {
        record("callHierarchyIncomingCalls")
        try failIfNeeded()
        return incomingCallsResponse
    }

    func callHierarchyOutgoingCalls(item: CallHierarchyItem) async throws
        -> [CallHierarchyOutgoingCall]? {
        record("callHierarchyOutgoingCalls")
        try failIfNeeded()
        return outgoingCallsResponse
    }

    func workspaceSymbol(query: String) async throws -> WorkspaceSymbolResponse {
        record("workspaceSymbol")
        try failIfNeeded()
        return workspaceSymbolResponse
    }

    func executeCommand(
        command: String,
        arguments: [LanguageServerProtocol.LSPAny]?
    ) async throws -> LSPAny? {
        record("executeCommand")
        executedCommands.append((command, arguments))
        try failIfNeeded()
        return executeCommandResponse
    }

    func shutdown() async throws {
        record("shutdown")
        try failIfNeeded()
    }
}
#endif