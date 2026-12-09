#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// Covers the pure-logic surface of `LSPCoordinator.swift`:
/// `SemanticTokenMap`, `CompletionProvider` mapping helpers,
/// `SemanticTokenDeltaGuard`, `SemanticTokenStorage` and `DiagnosticsManager`.
@MainActor
final class LSPCoordinatorPureLogicTests: XCTestCase {

    // MARK: - SemanticTokenMap.captureName

    func testCaptureNameMapsStandardTokenTypes() {
        let expectations: [(String, CaptureName?)] = [
            ("namespace", .type),
            ("type", .type),
            ("class", .type),
            ("enum", .type),
            ("interface", .type),
            ("struct", .type),
            ("typeParameter", .type),
            ("parameter", .parameter),
            ("variable", .variable),
            ("property", .property),
            ("enumMember", .property),
            ("event", .property),
            ("function", .function),
            ("method", .method),
            ("macro", .function),
            ("keyword", .keyword),
            ("modifier", .keyword),
            ("operator", .keyword),
            ("comment", .comment),
            ("string", .string),
            ("regexp", .string),
            ("number", .number)
        ]
        for (tokenType, expected) in expectations {
            XCTAssertEqual(
                SemanticTokenMap.captureName(forSemanticTokenType: tokenType),
                expected,
                "unexpected mapping for \(tokenType)"
            )
        }
    }

    func testCaptureNameFallsBackToCaptureNameStrings() {
        XCTAssertEqual(SemanticTokenMap.captureName(forSemanticTokenType: "variable.builtin"), .variableBuiltin)
        XCTAssertEqual(SemanticTokenMap.captureName(forSemanticTokenType: "keyword.return"), .keywordReturn)
        XCTAssertEqual(SemanticTokenMap.captureName(forSemanticTokenType: "include"), .include)
        XCTAssertNil(SemanticTokenMap.captureName(forSemanticTokenType: "no-such-token"))
    }

    // MARK: - SemanticTokenMap init

    func testMapWithNilCapabilityProducesHighlightsWithoutCapture() {
        let map = SemanticTokenMap(semanticCapability: nil)
        let tokens = [SemanticToken(line: 0, char: 0, length: 3, type: 0)]
        // Without a legend there is nothing to map the type index to, but the
        // ranges themselves are still resolvable.
        let decoded = map.decode(tokens: tokens, content: "abc")
        XCTAssertEqual(decoded.count, 1)
        XCTAssertNil(decoded[0].capture)
        XCTAssertEqual(decoded[0].range, NSRange(location: 0, length: 3))

        let sync = map.decodeSync(tokens: tokens, content: "abc")
        XCTAssertEqual(sync.count, 1)
        XCTAssertNil(sync[0].capture)

        let tabled = map.decodeWithTable(tokens: tokens, table: LineOffsetTable(content: "abc"))
        XCTAssertEqual(tabled.count, 1)
        XCTAssertNil(tabled[0].capture)
    }

    func testMapWithOptionACapabilityDecodesTokens() {
        let legend = SemanticTokensLegend(
            tokenTypes: ["keyword", "string", "number"],
            tokenModifiers: ["declaration", "static"]
        )
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionA(
            SemanticTokensOptions(legend: legend, range: nil, full: nil)
        )
        let map = SemanticTokenMap(semanticCapability: capability)

        let content = "let value = 12\nlet other = \"x\""
        let tokens = [
            SemanticToken(line: 0, char: 0, length: 3, type: 0),
            SemanticToken(line: 0, char: 12, length: 2, type: 2),
            SemanticToken(line: 1, char: 12, length: 3, type: 1)
        ]
        let highlights = map.decode(tokens: tokens, content: content)
        XCTAssertEqual(highlights.count, 3)
        XCTAssertEqual(highlights[0].range, NSRange(location: 0, length: 3))
        XCTAssertEqual(highlights[0].capture, .keyword)
        XCTAssertEqual(highlights[1].range, NSRange(location: 12, length: 2))
        XCTAssertEqual(highlights[1].capture, .number)
        XCTAssertEqual(highlights[2].range, NSRange(location: 27, length: 3))
        XCTAssertEqual(highlights[2].capture, .string)
    }

    func testMapWithOptionBCapabilityDecodesTokens() {
        let legend = SemanticTokensLegend(tokenTypes: ["comment"], tokenModifiers: [])
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionB(
            SemanticTokensRegistrationOptions(
                documentSelector: nil,
                legend: legend,
                range: nil,
                full: nil
            )
        )
        let map = SemanticTokenMap(semanticCapability: capability)
        let content = "// hi"
        let highlights = map.decode(
            tokens: [SemanticToken(line: 0, char: 0, length: 5, type: 0)],
            content: content
        )
        XCTAssertEqual(highlights.count, 1)
        XCTAssertEqual(highlights[0].capture, .comment)
    }

    func testDecodeAppliesModifierBits() {
        let legend = SemanticTokensLegend(
            tokenTypes: ["variable"],
            tokenModifiers: ["declaration", "static", "readonly"]
        )
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionA(
            SemanticTokensOptions(legend: legend, range: nil, full: nil)
        )
        let map = SemanticTokenMap(semanticCapability: capability)

        // bits 0 (declaration) and 2 (readonly)
        let modifiers: UInt32 = (1 << 0) | (1 << 2)
        let highlights = map.decode(
            tokens: [SemanticToken(line: 0, char: 0, length: 1, type: 0, modifiers: modifiers)],
            content: "x"
        )
        XCTAssertEqual(highlights.count, 1)
        XCTAssertTrue(highlights[0].modifiers.contains(.declaration))
        XCTAssertTrue(highlights[0].modifiers.contains(.readonly))
        XCTAssertFalse(highlights[0].modifiers.contains(.static))
    }

    func testDecodeSkipsTokensWithOutOfBoundsTypeIndex() {
        let legend = SemanticTokensLegend(tokenTypes: ["keyword"], tokenModifiers: [])
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionA(
            SemanticTokensOptions(legend: legend, range: nil, full: nil)
        )
        let map = SemanticTokenMap(semanticCapability: capability)
        let highlights = map.decode(
            tokens: [SemanticToken(line: 0, char: 0, length: 1, type: 99)],
            content: "x"
        )
        XCTAssertEqual(highlights.count, 1)
        XCTAssertNil(highlights[0].capture)
    }

    func testDecodeSkipsTokensOutsideContent() {
        let legend = SemanticTokensLegend(tokenTypes: ["keyword"], tokenModifiers: [])
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionA(
            SemanticTokensOptions(legend: legend, range: nil, full: nil)
        )
        let map = SemanticTokenMap(semanticCapability: capability)
        let highlights = map.decode(
            tokens: [
                SemanticToken(line: 5, char: 0, length: 2, type: 0),
                SemanticToken(line: 0, char: 0, length: 50, type: 0)
            ],
            content: "abc"
        )
        XCTAssertTrue(highlights.isEmpty)
    }

    func testDecodeWithTableMatchesDecode() {
        let legend = SemanticTokensLegend(tokenTypes: ["keyword", "string"], tokenModifiers: [])
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionA(
            SemanticTokensOptions(legend: legend, range: nil, full: nil)
        )
        let map = SemanticTokenMap(semanticCapability: capability)
        let content = "abc\ndefgh"
        let table = LineOffsetTable(content: content)
        let tokens = [
            SemanticToken(line: 0, char: 1, length: 2, type: 0),
            SemanticToken(line: 1, char: 0, length: 5, type: 1)
        ]
        XCTAssertEqual(
            map.decodeWithTable(tokens: tokens, table: table),
            map.decode(tokens: tokens, content: content)
        )
        // Out-of-range line drops the token.
        XCTAssertTrue(
            map.decodeWithTable(
                tokens: [SemanticToken(line: 9, char: 0, length: 1, type: 0)],
                table: table
            ).isEmpty
        )
    }

    func testDecodeSyncAndBackgroundMatchDecode() async {
        let legend = SemanticTokensLegend(tokenTypes: ["keyword", "number"], tokenModifiers: ["static"])
        let capability = TwoTypeOption<SemanticTokensOptions, SemanticTokensRegistrationOptions>.optionA(
            SemanticTokensOptions(legend: legend, range: nil, full: nil)
        )
        let map = SemanticTokenMap(semanticCapability: capability)
        let content = "let a = 1\nlet b = 2"
        let tokens = [
            SemanticToken(line: 0, char: 0, length: 3, type: 0, modifiers: 1),
            SemanticToken(line: 1, char: 8, length: 1, type: 1)
        ]
        let expected = map.decode(tokens: tokens, content: content)
        XCTAssertEqual(map.decodeSync(tokens: tokens, content: content), expected)
        let background = await map.decodeInBackground(tokens: tokens, content: content)
        XCTAssertEqual(background, expected)
    }

    // MARK: - SemanticTokenMap.nsRange

    func testNsRangeResolvesMultiByteContent() {
        let content = "a\nb\u{1F600}c"
        XCTAssertEqual(
            SemanticTokenMap.nsRange(line: 0, character: 0, length: 1, in: content),
            NSRange(location: 0, length: 1)
        )
        XCTAssertEqual(
            SemanticTokenMap.nsRange(line: 1, character: 0, length: 1, in: content),
            NSRange(location: 2, length: 1)
        )
        // Emoji is two UTF-16 units, so `c` starts at offset 4.
        XCTAssertEqual(
            SemanticTokenMap.nsRange(line: 1, character: 3, length: 1, in: content),
            NSRange(location: 5, length: 1)
        )
    }

    func testNsRangeRejectsInvalidInput() {
        let content = "abc"
        XCTAssertNil(SemanticTokenMap.nsRange(line: -1, character: 0, length: 1, in: content))
        XCTAssertNil(SemanticTokenMap.nsRange(line: 0, character: -1, length: 1, in: content))
        XCTAssertNil(SemanticTokenMap.nsRange(line: 0, character: 0, length: -1, in: content))
        XCTAssertNil(SemanticTokenMap.nsRange(line: 3, character: 0, length: 1, in: content))
        XCTAssertNil(SemanticTokenMap.nsRange(line: 0, character: 2, length: 5, in: content))
    }

    func testNsRangeClampsCharacterToLineEnd() {
        // Character past the line content clamps to the total length.
        XCTAssertEqual(
            SemanticTokenMap.nsRange(line: 0, character: 99, length: 0, in: "abc"),
            NSRange(location: 3, length: 0)
        )
    }

    // MARK: - SemanticTokenDeltaGuard

    func testValidatedEditRangeAcceptsInBoundsEdits() {
        XCTAssertEqual(
            SemanticTokenDeltaGuard.validatedEditRange(start: 0, deleteCount: 5, tokenCount: 10),
            0..<5
        )
        XCTAssertEqual(
            SemanticTokenDeltaGuard.validatedEditRange(start: 10, deleteCount: 0, tokenCount: 10),
            10..<10
        )
    }

    func testValidatedEditRangeRejectsOutOfBoundsEdits() {
        XCTAssertNil(SemanticTokenDeltaGuard.validatedEditRange(start: 0, deleteCount: 11, tokenCount: 10))
        XCTAssertNil(SemanticTokenDeltaGuard.validatedEditRange(start: 11, deleteCount: 0, tokenCount: 10))
        XCTAssertNil(
            SemanticTokenDeltaGuard.validatedEditRange(
                start: UInt.max,
                deleteCount: 0,
                tokenCount: 10
            )
        )
    }

    func testValidatedInsertIndexBounds() {
        XCTAssertEqual(SemanticTokenDeltaGuard.validatedInsertIndex(start: 0, tokenCount: 4), 0)
        XCTAssertEqual(SemanticTokenDeltaGuard.validatedInsertIndex(start: 4, tokenCount: 4), 4)
        XCTAssertNil(SemanticTokenDeltaGuard.validatedInsertIndex(start: 5, tokenCount: 4))
        XCTAssertNil(SemanticTokenDeltaGuard.validatedInsertIndex(start: UInt.max, tokenCount: 4))
    }

    // MARK: - SemanticTokenStorage

    /// `SemanticTokensDelta` has no public memberwise initializer, so build it via Codable.
    private func makeDelta(
        resultId: String?,
        edits: [(start: UInt, deleteCount: UInt, data: [UInt32]?)]
    ) -> SemanticTokensDelta {
        let editDicts: [[String: Any]] = edits.map { edit in
            var dict: [String: Any] = [
                "start": Int(edit.start),
                "deleteCount": Int(edit.deleteCount)
            ]
            if let data = edit.data {
                dict["data"] = data
            }
            return dict
        }
        var root: [String: Any] = ["edits": editDicts]
        if let resultId {
            root["resultId"] = resultId
        }
        let json = try! JSONSerialization.data(withJSONObject: root)
        return try! JSONDecoder().decode(SemanticTokensDelta.self, from: json)
    }

    func testStorageAppliesInsertionDelta() {
        let storage = SemanticTokenStorage()
        XCTAssertFalse(storage.hasReceivedData)
        XCTAssertNil(storage.lastResultId)
        XCTAssertTrue(storage.tokens.isEmpty)

        // One token: line 0, char 0, length 3, type 0, modifiers 0
        storage.setData(SemanticTokens(resultId: "r1", data: [0, 0, 3, 0, 0]))
        XCTAssertTrue(storage.hasReceivedData)
        XCTAssertEqual(storage.lastResultId, "r1")
        XCTAssertEqual(storage.tokens.count, 1)

        // Append a second token after the first.
        let delta = makeDelta(
            resultId: "r2",
            edits: [(start: 5, deleteCount: 0, data: [0, 5, 2, 0, 0])]
        )
        _ = storage.applyDelta(delta)
        XCTAssertEqual(storage.lastResultId, "r2")
        XCTAssertEqual(storage.tokens.count, 2)
    }

    func testStorageAppliesDeletionDelta() {
        let storage = SemanticTokenStorage()
        storage.setData(
            SemanticTokens(
                resultId: "r1",
                data: [0, 0, 3, 0, 0, 0, 5, 2, 0, 0]
            )
        )
        XCTAssertEqual(storage.tokens.count, 2)

        let delta = makeDelta(
            resultId: "r2",
            edits: [(start: 5, deleteCount: 5, data: nil)]
        )
        _ = storage.applyDelta(delta)
        XCTAssertEqual(storage.tokens.count, 1)
    }

    func testStorageIgnoresDeltaBeforeAnyData() {
        let storage = SemanticTokenStorage()
        let delta = makeDelta(
            resultId: "r1",
            edits: [(start: 0, deleteCount: 0, data: [0, 0, 1, 0, 0])]
        )
        XCTAssertTrue(storage.applyDelta(delta).isEmpty)
        XCTAssertFalse(storage.hasReceivedData)
    }

    func testStorageRejectsOutOfRangeDelta() {
        let storage = SemanticTokenStorage()
        storage.setData(SemanticTokens(resultId: "r1", data: [0, 0, 3, 0, 0]))
        let delta = makeDelta(
            resultId: "r2",
            edits: [(start: 99, deleteCount: 1, data: nil)]
        )
        XCTAssertTrue(storage.applyDelta(delta).isEmpty)
        // State is not advanced by a rejected delta.
        XCTAssertEqual(storage.lastResultId, "r1")
    }

    func testStorageReportsInvalidatedRanges() {
        let storage = SemanticTokenStorage()
        storage.setData(
            SemanticTokens(
                resultId: "r1",
                data: [0, 0, 3, 0, 0, 0, 5, 2, 0, 0]
            )
        )
        let delta = makeDelta(
            resultId: "r2",
            edits: [(start: 5, deleteCount: 5, data: [0, 9, 1, 0, 0])]
        )
        let invalidated = storage.applyDelta(delta)
        XCTAssertFalse(invalidated.isEmpty)
    }

    func testStorageAppliesMultipleEditsInDescendingOrder() {
        let storage = SemanticTokenStorage()
        storage.setData(
            SemanticTokens(resultId: "r1", data: [0, 0, 3, 0, 0, 0, 5, 2, 0, 0])
        )
        // Two independent insertions; the store applies them from the highest start.
        let delta = makeDelta(
            resultId: "r2",
            edits: [
                (start: 0, deleteCount: 0, data: [0, 100, 1, 0, 0]),
                (start: 10, deleteCount: 0, data: [0, 200, 1, 0, 0])
            ]
        )
        _ = storage.applyDelta(delta)
        XCTAssertEqual(storage.tokens.count, 4)
        XCTAssertEqual(storage.lastResultId, "r2")
    }

    // MARK: - CompletionProvider mapping

    func testCompletionKindStringCoversAllKinds() {
        let kinds: [CompletionItemKind] = [
            .text, .method, .function, .constructor, .field, .variable, .class, .interface,
            .module, .property, .unit, .value, .enum, .keyword, .snippet, .color, .file,
            .reference, .folder, .enumMember, .constant, .struct, .event, .operator, .typeParameter
        ]
        for kind in kinds {
            XCTAssertNotEqual(
                CompletionProvider.completionKindString(kind),
                "Unknown",
                "kind \(kind) should map to a named string"
            )
        }
        XCTAssertEqual(CompletionProvider.completionKindString(nil), "Unknown")
    }

    func testCompletionKindStringReturnsDeclaredValues() {
        XCTAssertEqual(CompletionProvider.completionKindString(.method), "Method")
        XCTAssertEqual(CompletionProvider.completionKindString(.typeParameter), "TypeParameter")
        XCTAssertEqual(CompletionProvider.completionKindString(.enumMember), "EnumMember")
    }

    func testCompletionIconCoversAllKinds() {
        let kinds: [CompletionItemKind] = [
            .text, .method, .function, .constructor, .field, .variable, .class, .interface,
            .module, .property, .unit, .value, .enum, .keyword, .snippet, .color, .file,
            .reference, .folder, .enumMember, .constant, .struct, .event, .operator, .typeParameter
        ]
        for kind in kinds {
            XCTAssertFalse(CompletionProvider.completionIcon(kind).isEmpty)
        }
        XCTAssertEqual(CompletionProvider.completionIcon(nil), "text.bubble")
        XCTAssertEqual(CompletionProvider.completionIcon(.function), "function")
        XCTAssertEqual(CompletionProvider.completionIcon(.module), "cube.box")
    }

    // MARK: - DiagnosticsManager

    private func makeDiagnostic(
        severity: DiagnosticSeverity,
        startLine: Int,
        startChar: Int,
        endLine: Int,
        endChar: Int
    ) -> Diagnostic {
        Diagnostic(
            range: LSPRange(
                start: Position(line: startLine, character: startChar),
                end: Position(line: endLine, character: endChar)
            ),
            severity: severity,
            message: "msg"
        )
    }

    func testDiagnosticsManagerCountsSeverities() {
        let service = LSPService()
        let manager = DiagnosticsManager(lspService: service)
        service.currentDiagnostics = [
            makeDiagnostic(severity: .error, startLine: 0, startChar: 0, endLine: 0, endChar: 3),
            makeDiagnostic(severity: .warning, startLine: 1, startChar: 0, endLine: 1, endChar: 3),
            makeDiagnostic(severity: .warning, startLine: 2, startChar: 0, endLine: 2, endChar: 3),
            makeDiagnostic(severity: .information, startLine: 3, startChar: 0, endLine: 3, endChar: 3)
        ]
        XCTAssertEqual(manager.errorCount, 1)
        XCTAssertEqual(manager.warningCount, 2)
        XCTAssertEqual(manager.diagnostics.count, 4)
    }

    func testDiagnosticsManagerFiltersByLine() {
        let service = LSPService()
        let manager = DiagnosticsManager(lspService: service)
        service.currentDiagnostics = [
            makeDiagnostic(severity: .error, startLine: 0, startChar: 0, endLine: 2, endChar: 5),
            makeDiagnostic(severity: .warning, startLine: 5, startChar: 0, endLine: 5, endChar: 1)
        ]
        XCTAssertEqual(manager.diagnosticsForLine(0).count, 1)
        XCTAssertEqual(manager.diagnosticsForLine(1).count, 1)
        XCTAssertEqual(manager.diagnosticsForLine(2).count, 1)
        XCTAssertTrue(manager.diagnosticsForLine(3).isEmpty)
        XCTAssertEqual(manager.diagnosticsForLine(5).count, 1)
    }

    func testDiagnosticsManagerHasErrorAtPosition() {
        let service = LSPService()
        let manager = DiagnosticsManager(lspService: service)
        service.currentDiagnostics = [
            makeDiagnostic(severity: .error, startLine: 1, startChar: 4, endLine: 1, endChar: 8),
            makeDiagnostic(severity: .error, startLine: 3, startChar: 0, endLine: 5, endChar: 2)
        ]

        XCTAssertFalse(manager.hasErrorAt(line: 1, character: 3))
        XCTAssertTrue(manager.hasErrorAt(line: 1, character: 4))
        XCTAssertTrue(manager.hasErrorAt(line: 1, character: 8))
        XCTAssertFalse(manager.hasErrorAt(line: 1, character: 9))
        XCTAssertTrue(manager.hasErrorAt(line: 4, character: 0))
        XCTAssertTrue(manager.hasErrorAt(line: 5, character: 2))
        XCTAssertFalse(manager.hasErrorAt(line: 5, character: 3))
        XCTAssertFalse(manager.hasErrorAt(line: 2, character: 0))
    }

    func testDiagnosticsManagerIgnoresWarningsForErrorCheck() {
        let service = LSPService()
        let manager = DiagnosticsManager(lspService: service)
        service.currentDiagnostics = [
            makeDiagnostic(severity: .warning, startLine: 0, startChar: 0, endLine: 0, endChar: 5)
        ]
        XCTAssertFalse(manager.hasErrorAt(line: 0, character: 2))
        XCTAssertEqual(manager.warningCount, 1)
        XCTAssertEqual(manager.errorCount, 0)
    }
}
#endif