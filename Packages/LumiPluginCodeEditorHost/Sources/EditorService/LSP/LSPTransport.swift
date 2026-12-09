import Foundation
import LanguageServerProtocol

/// The subset of a language-server connection that `LSPService` depends on.
///
/// `LanguageServer` is the production conformer. Extracting the protocol lets the
/// service be exercised against a stub instead of a live server process.
public protocol LSPTransport: AnyObject, Sendable {
    // MARK: State

    var rootPath: URL { get }
    var capabilities: ServerCapabilities { get }
    var semanticTokenMap: SemanticTokenMap? { get }
    var completionTriggerCharacters: Set<String> { get }

    // MARK: Document lifecycle

    func openDocument(uri: String, languageId: String, text: String, version: Int) async throws
    func closeDocument(uri: String) async throws
    func documentDidSave(uri: String, text: String?) async throws
    func documentDidChange(uri: String, text: String, version explicitVersion: Int?) async throws
    func documentDidChange(
        uri: String,
        changes: [LanguageServer.DocumentChange],
        fullText: String?,
        version explicitVersion: Int?
    ) async throws

    // MARK: Requests

    func completion(uri: String, line: Int, character: Int) async throws -> CompletionResponse
    func hover(uri: String, line: Int, character: Int) async throws -> HoverResponse
    func definition(uri: String, line: Int, character: Int) async throws -> DefinitionResponse
    func references(uri: String, line: Int, character: Int) async throws -> [Location]
    func documentSymbols(uri: String) async throws -> [DocumentSymbol]
    func rename(uri: String, line: Int, character: Int, newName: String) async throws -> WorkspaceEdit?
    func formatting(uri: String, tabSize: Int, insertSpaces: Bool) async throws -> [TextEdit]?
    func semanticTokens(uri: String) async throws -> SemanticTokens?
    func semanticTokensDelta(uri: String, previousResultId: String) async throws
        -> SemanticTokensDeltaResponse
    func signatureHelp(uri: String, line: Int, character: Int) async throws -> SignatureHelpResponse
    func inlayHint(
        uri: String,
        startLine: Int,
        startCharacter: Int,
        endLine: Int,
        endCharacter: Int
    ) async throws -> InlayHintResponse
    func documentHighlight(uri: String, line: Int, character: Int) async throws -> [DocumentHighlight]
    func codeAction(
        uri: String,
        range: LSPRange,
        context: CodeActionContext
    ) async throws -> [CodeAction]
    func codeActionResolve(_ action: CodeAction) async throws -> CodeAction
    func declaration(uri: String, line: Int, character: Int) async throws -> DeclarationResponse
    func typeDefinition(uri: String, line: Int, character: Int) async throws -> TypeDefinitionResponse
    func implementation(uri: String, line: Int, character: Int) async throws -> ImplementationResponse
    func foldingRange(uri: String) async throws -> FoldingRangeResponse
    func selectionRange(uri: String, line: Int, character: Int) async throws -> [SelectionRange]?
    func documentLink(uri: String) async throws -> [DocumentLink]?
    func resolveDocumentLink(_ link: DocumentLink) async throws -> DocumentLink
    func documentColor(uri: String) async throws -> [ColorInformation]
    func colorPresentation(uri: String, color: Color, range: LSPRange) async throws
        -> [ColorPresentation]
    func callHierarchyPrepare(uri: String, line: Int, character: Int) async throws
        -> [CallHierarchyItem]?
    func callHierarchyIncomingCalls(item: CallHierarchyItem) async throws
        -> [CallHierarchyIncomingCall]?
    func callHierarchyOutgoingCalls(item: CallHierarchyItem) async throws
        -> [CallHierarchyOutgoingCall]?
    func workspaceSymbol(query: String) async throws -> WorkspaceSymbolResponse
    func executeCommand(
        command: String,
        arguments: [LanguageServerProtocol.LSPAny]?
    ) async throws -> LSPAny?

    // MARK: Shutdown

    func shutdown() async throws
}

extension LanguageServer: LSPTransport {}