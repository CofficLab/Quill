#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import LanguageServerProtocol
import SwiftUI
import XCTest
@testable import EditorService

/// 覆盖 Kernel 下纯值类型与样式解析逻辑（gutter 装饰、内联展示、多光标高亮、表面高亮调色板）。
@MainActor
final class EditorKernelDecorationStyleCoverageTests: XCTestCase {

    // MARK: - EditorGutterDecorationStyle

    func testGutterDecorationStyleResolvesDiagnosticLevels() {
        let style = EditorGutterDecorationStyle.standard

        let error = style.resolvedStyle(for: .diagnostic(.error))
        XCTAssertEqual(error.shape, .circle)
        XCTAssertEqual(error.size, CGSize(width: style.size, height: style.size))
        XCTAssertEqual(error.cornerRadius, style.size / 2)

        let warning = style.resolvedStyle(for: .diagnostic(.warning))
        XCTAssertEqual(warning.shape, .circle)

        let info = style.resolvedStyle(for: .diagnostic(.info))
        XCTAssertEqual(info.shape, .circle)

        let success = style.resolvedStyle(for: .diagnostic(.success))
        XCTAssertEqual(success.shape, .circle)
    }

    func testGutterDecorationStyleResolvesGitChangeKinds() {
        let style = EditorGutterDecorationStyle.standard

        for change in [EditorGitDecorationChangeKind.added, .modified, .deleted] {
            let resolved = style.resolvedStyle(for: .gitChange(change))
            XCTAssertEqual(resolved.shape, .bar)
            XCTAssertEqual(resolved.size, CGSize(width: style.barWidth, height: style.size + 3))
            XCTAssertEqual(resolved.cornerRadius, style.barWidth / 2)
        }
    }

    func testGutterDecorationStyleResolvesSymbolKinds() {
        let style = EditorGutterDecorationStyle.standard

        let typeKinds: [SymbolKind] = [.class, .struct, .interface, .enum, .namespace, .module]
        for kind in typeKinds {
            let resolved = style.resolvedStyle(for: .symbol(kind))
            XCTAssertEqual(resolved.shape, .roundedRect)
            XCTAssertEqual(resolved.cornerRadius, 3)
            XCTAssertEqual(resolved.size, CGSize(width: style.size + 3, height: style.size + 3))
        }

        let callableKinds: [SymbolKind] = [.function, .method, .constructor]
        for kind in callableKinds {
            let resolved = style.resolvedStyle(for: .symbol(kind))
            XCTAssertEqual(resolved.shape, .roundedRect)
        }

        let fallbackKinds: [SymbolKind] = [.variable, .property, .field, .constant]
        for kind in fallbackKinds {
            let resolved = style.resolvedStyle(for: .symbol(kind))
            XCTAssertEqual(resolved.shape, .roundedRect)
        }
    }

    func testGutterDecorationStyleResolvesCustomTones() {
        let style = EditorGutterDecorationStyle.standard
        let tones: [EditorGutterDecorationTone] = [.neutral, .accent, .info, .success, .warning, .error]

        for tone in tones {
            let resolved = style.resolvedStyle(for: .custom(name: "custom-\(tone)", tone: tone, symbolName: "star"))
            XCTAssertEqual(resolved.shape, .roundedRect)
            XCTAssertEqual(resolved.cornerRadius, 3)
            XCTAssertEqual(resolved.size, CGSize(width: style.size + 3, height: style.size + 3))
        }
    }

    func testGutterDecorationStyleStandardMetrics() {
        let style = EditorGutterDecorationStyle.standard
        XCTAssertEqual(style.laneSpacing, 11)
        XCTAssertEqual(style.baseX, 8)
        XCTAssertEqual(style.size, 9)
        XCTAssertEqual(style.barWidth, 3)
        XCTAssertEqual(style.outerPadding, 4)
    }

    func testGutterDecorationCarriesMetadata() {
        let style = EditorGutterDecorationStyle.standard
        let decoration = EditorGutterDecoration(
            id: "decoration-1",
            line: 3,
            lane: 1,
            kind: .diagnostic(.error),
            rect: CGRect(x: 0, y: 10, width: 8, height: 8),
            style: style.resolvedStyle(for: .diagnostic(.error)),
            badgeText: "2",
            symbolName: "xmark"
        )

        XCTAssertEqual(decoration.id, "decoration-1")
        XCTAssertEqual(decoration.line, 3)
        XCTAssertEqual(decoration.lane, 1)
        XCTAssertEqual(decoration.badgeText, "2")
        XCTAssertEqual(decoration.symbolName, "xmark")
    }

    // MARK: - EditorInlinePresentationStyle

    func testInlinePresentationStyleResolvesAllKinds() {
        let style = EditorInlinePresentationStyle.standard

        XCTAssertEqual(style.cornerRadius, 8)
        XCTAssertEqual(style.borderWidth, 1)
        XCTAssertEqual(style.horizontalPadding, 8)
        XCTAssertEqual(style.verticalPadding, 5)
        XCTAssertEqual(style.lineGap, 6)
        XCTAssertEqual(style.inlineGap, 8)
        XCTAssertEqual(style.outerPadding, 8)
        XCTAssertEqual(style.maxWidth, 280)

        let kinds: [EditorInlinePresentationKind] = [
            .message(.error),
            .message(.warning),
            .message(.info),
            .value,
            .diff,
        ]
        for kind in kinds {
            let resolved = style.resolvedStyle(for: kind)
            XCTAssertFalse(resolved.backgroundColor == Color.clear)
        }
    }

    func testInlinePresentationCarriesMetadata() {
        let style = EditorInlinePresentationStyle.standard
        let presentation = EditorInlinePresentation(
            id: "presentation-1",
            kind: .diff,
            origin: CGPoint(x: 12, y: 24),
            size: CGSize(width: 100, height: 20),
            iconName: "arrow.left",
            title: "Title",
            detail: "Detail",
            badgeText: "1",
            style: style.resolvedStyle(for: .diff)
        )

        XCTAssertEqual(presentation.id, "presentation-1")
        XCTAssertEqual(presentation.origin, CGPoint(x: 12, y: 24))
        XCTAssertEqual(presentation.size, CGSize(width: 100, height: 20))
        XCTAssertEqual(presentation.iconName, "arrow.left")
        XCTAssertEqual(presentation.title, "Title")
        XCTAssertEqual(presentation.detail, "Detail")
        XCTAssertEqual(presentation.badgeText, "1")
    }

    // MARK: - EditorMultiCursorHighlight

    func testMultiCursorHighlightSecondaryCaretProperties() {
        let highlight = EditorMultiCursorHighlight(
            kind: .secondaryCaret,
            rect: CGRect(x: 4, y: 8, width: 1, height: 16)
        )

        XCTAssertEqual(highlight.lineWidth, 0)
        XCTAssertTrue(highlight.dash.isEmpty)
        XCTAssertEqual(highlight.cornerRadius, 1)
        XCTAssertTrue(highlight.id.contains("secondaryCaret"))
    }

    func testMultiCursorHighlightSecondarySelectionProperties() {
        let highlight = EditorMultiCursorHighlight(
            kind: .secondarySelection,
            rect: CGRect(x: 4, y: 8, width: 30, height: 16)
        )

        XCTAssertEqual(highlight.lineWidth, 1)
        XCTAssertEqual(highlight.dash, [4, 3])
        XCTAssertEqual(highlight.cornerRadius, 3)
        XCTAssertTrue(highlight.id.contains("secondarySelection"))
    }

    func testMultiCursorHighlightIdDiffersByRect() {
        let first = EditorMultiCursorHighlight(
            kind: .secondarySelection,
            rect: CGRect(x: 0, y: 0, width: 10, height: 10)
        )
        let second = EditorMultiCursorHighlight(
            kind: .secondarySelection,
            rect: CGRect(x: 0, y: 20, width: 10, height: 10)
        )

        XCTAssertNotEqual(first.id, second.id)
    }

    // MARK: - EditorSurfaceOverlayPalette

    func testSurfaceOverlayPaletteResolvesAllKindsWithFallbackTheme() {
        let palette = EditorSurfaceOverlayPalette(theme: nil)
        let kinds: [EditorSurfaceHighlightKind] = [
            .currentLine,
            .findMatch,
            .currentMatch,
            .bracketMatch,
            .hoverSymbol,
        ]

        var zIndexes: [Double] = []
        for kind in kinds {
            let style = palette.style(for: kind)
            XCTAssertGreaterThanOrEqual(style.minimumHeight, 2)
            zIndexes.append(style.zIndex)
        }

        XCTAssertEqual(zIndexes, [0, 1, 2, 3, 4])
    }

    func testSurfaceOverlayPaletteUsesProvidedTheme() {
        let palette = EditorSurfaceOverlayPalette(theme: makeCoverageTheme())

        let currentLine = palette.style(for: .currentLine)
        XCTAssertEqual(currentLine.cornerRadius, 0)
        XCTAssertEqual(currentLine.lineWidth, 0)
        XCTAssertEqual(currentLine.minimumWidth, 0)
        XCTAssertEqual(currentLine.minimumHeight, 2)
        XCTAssertEqual(currentLine.zIndex, 0)

        let findMatch = palette.style(for: .findMatch)
        XCTAssertEqual(findMatch.cornerRadius, 3)
        XCTAssertEqual(findMatch.lineWidth, 0.5)

        let currentMatch = palette.style(for: .currentMatch)
        XCTAssertEqual(currentMatch.cornerRadius, 4)
        XCTAssertEqual(currentMatch.lineWidth, 1)

        let bracketMatch = palette.style(for: .bracketMatch)
        XCTAssertEqual(bracketMatch.cornerRadius, 2)
        XCTAssertEqual(bracketMatch.minimumWidth, 3)

        let hoverSymbol = palette.style(for: .hoverSymbol)
        XCTAssertEqual(hoverSymbol.cornerRadius, 3)
        XCTAssertEqual(hoverSymbol.lineWidth, 1.25)
        XCTAssertEqual(hoverSymbol.minimumWidth, 3)
    }

    func testSurfaceHighlightIdIsDerivedFromKindAndRect() {
        let style = EditorSurfaceOverlayPalette(theme: nil).style(for: .findMatch)
        let highlight = EditorSurfaceHighlight(
            kind: .findMatch,
            rect: CGRect(x: 1, y: 2, width: 3, height: 4),
            style: style
        )

        XCTAssertTrue(highlight.id.contains("findMatch"))
        XCTAssertTrue(highlight.id.contains("1.0"))
    }
}

private func makeCoverageTheme() -> EditorTheme {
    let text = EditorTheme.Attribute(color: .white)
    return EditorTheme(
        text: text,
        insertionPoint: .white,
        invisibles: text,
        background: .black,
        lineHighlight: .systemBlue,
        selection: .systemYellow,
        keywords: text,
        commands: text,
        types: text,
        attributes: text,
        variables: text,
        values: text,
        numbers: text,
        strings: text,
        characters: text,
        comments: text
    )
}
#endif
