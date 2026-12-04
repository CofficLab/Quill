#if canImport(XCTest)
import AppKit
import EditorSource
import EditorTextView
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// 覆盖 Utilities 目录下的语法/布局/读取工具。
@MainActor
final class EditorUtilitiesCoverageTests: XCTestCase {

    // MARK: - XCConfigSyntax

    func testXCConfigTokenizeProducesExpectedTokenTypes() {
        let content = """
        // comment line
        #include "Base.xcconfig"
        SWIFT_VERSION = 5.9
        OTHER_LDFLAGS = $(inherited) -ObjC
        NAME = "quoted"
        """

        let tokens = XCConfigSyntax.tokenize(content)
        XCTAssertFalse(tokens.isEmpty)

        let types = Set(tokens.map(\.type))
        XCTAssertTrue(types.contains(.comment))
        XCTAssertTrue(types.contains(.include))
        XCTAssertTrue(types.contains(.key))
        XCTAssertTrue(types.contains(.operatorSymbol))
        XCTAssertTrue(types.contains(.value))
        XCTAssertTrue(types.contains(.preprocessor))
        XCTAssertTrue(types.contains(.string))

        // tokens 按位置升序
        let locations = tokens.map(\.range.location)
        XCTAssertEqual(locations, locations.sorted())
    }

    func testXCConfigTokenizeHandlesEmptyContent() {
        XCTAssertTrue(XCConfigSyntax.tokenize("").isEmpty)
    }

    func testXCConfigIncludeDirectiveResolution() {
        let content = "#include \"Shared.xcconfig\"\nOTHER = 1\n"
        let location = (content as NSString).range(of: "Shared.xcconfig").location

        let directive = XCConfigSyntax.includeDirective(at: location, in: content)
        XCTAssertEqual(directive?.path, "Shared.xcconfig")

        XCTAssertNil(XCConfigSyntax.includeDirective(at: content.utf16.count, in: content))
    }

    func testXCConfigResolveIncludedFileURL() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("XCConfigSyntaxCoverage-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let currentFileURL = directory.appendingPathComponent("Current.xcconfig")
        try "// empty".write(to: currentFileURL, atomically: true, encoding: .utf8)
        let includedURL = directory.appendingPathComponent("Shared.xcconfig")
        try "// shared".write(to: includedURL, atomically: true, encoding: .utf8)

        let existing = XCConfigSyntax.IncludeDirective(path: "Shared.xcconfig", pathRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(
            XCConfigSyntax.resolveIncludedFileURL(for: existing, currentFileURL: currentFileURL),
            includedURL.standardizedFileURL
        )

        let missing = XCConfigSyntax.IncludeDirective(path: "Missing.xcconfig", pathRange: NSRange(location: 0, length: 0))
        XCTAssertNil(XCConfigSyntax.resolveIncludedFileURL(for: missing, currentFileURL: currentFileURL))
    }

    func testXCConfigKeyOccurrencesReportsKeysAndLines() {
        let content = """
        FIRST = 1
        SECOND = 2
        """

        let occurrences = XCConfigSyntax.keyOccurrences(in: content)
        XCTAssertEqual(occurrences.map(\.key), ["FIRST", "SECOND"])
        XCTAssertEqual(occurrences.map(\.line), [1, 2])
    }

    func testXCConfigKeyOccurrencesIsEmptyForContentWithoutAssignments() {
        XCTAssertTrue(XCConfigSyntax.keyOccurrences(in: "// only a comment\n").isEmpty)
    }

    func testXCConfigApplyHighlightingCoversEveryTokenType() {
        let content = """
        // comment
        #include "Base.xcconfig"
        KEY = $(inherited) "value"
        """

        let storage = NSTextStorage(string: content)
        XCConfigSyntax.applyHighlighting(to: storage, range: NSRange(location: 0, length: content.utf16.count))

        let nsContent = content as NSString
        let commentRange = nsContent.range(of: "// comment")
        XCTAssertNotNil(storage.attribute(.foregroundColor, at: commentRange.location, effectiveRange: nil))

        let keyRange = nsContent.range(of: "KEY")
        XCTAssertNotNil(storage.attribute(.font, at: keyRange.location, effectiveRange: nil))

        let includeRange = nsContent.range(of: "#include")
        XCTAssertNotNil(storage.attribute(.foregroundColor, at: includeRange.location, effectiveRange: nil))
    }

    func testXCConfigApplyHighlightingIgnoresTokensOutsideRange() {
        let content = "KEY = value\nOTHER = value2\n"
        let storage = NSTextStorage(string: content)

        let firstLineLength = ("KEY = value\n" as NSString).length
        XCConfigSyntax.applyHighlighting(to: storage, range: NSRange(location: 0, length: firstLineLength))

        let secondKeyLocation = ("KEY = value\n" as NSString).length
        XCTAssertNil(storage.attribute(.foregroundColor, at: secondKeyLocation, effectiveRange: nil))
    }

    // MARK: - EditorTextFileReader

    func testTextFileReaderReadsUTF8Content() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorTextFileReaderCoverage-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let url = directory.appendingPathComponent("sample.txt")
        try "hello\nworld".write(to: url, atomically: true, encoding: .utf8)

        XCTAssertEqual(try EditorTextFileReader.read(url), "hello\nworld")
    }

    func testTextFileReaderThrowsForMissingFile() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).txt")
        XCTAssertThrowsError(try EditorTextFileReader.read(url))
    }

    // MARK: - EditorThemeAdapter / EditorSyntaxPaletteAdapter

    func testThemeAdapterFallbackAndLightThemesDiffer() {
        let fallback = EditorThemeAdapter.fallbackTheme()
        let light = EditorThemeAdapter.lightTheme()

        XCTAssertNotEqual(fallback, light)
        XCTAssertNotNil(fallback.keywords.color)
        XCTAssertNotNil(light.keywords.color)
    }

    // MARK: - EditorInlayHintLayout

    func testVisibleDocumentLSPRangeReturnsNilForEmptyDocument() {
        let controller = JumpToDefinitionTestSupport.makeController(content: "")
        XCTAssertNil(EditorInlayHintLayout.visibleDocumentLSPRange(in: controller.textView))
    }

    func testVisibleDocumentLSPRangeCoversVisibleRegion() {
        let content = (0..<200).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let controller = JumpToDefinitionTestSupport.makeController(content: content)
        controller.view.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        controller.view.layoutSubtreeIfNeeded()
        controller.textView.layoutManager.layoutLines()

        guard let range = EditorInlayHintLayout.visibleDocumentLSPRange(in: controller.textView) else {
            return XCTFail("Expected a visible LSP range for a laid-out document")
        }

        XCTAssertLessThanOrEqual(range.start.line, range.end.line)
        XCTAssertGreaterThanOrEqual(range.start.line, 0)
    }
}
#endif
