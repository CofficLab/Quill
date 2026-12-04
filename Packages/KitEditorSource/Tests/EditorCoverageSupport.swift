import AppKit
import EditorLanguageRuntime
import EditorTextView
import XCTest
@testable import EditorSource

/// Shared, deterministic fixtures for the `*CoverageTests` files.
///
/// Everything here avoids windows, screens and the current time so the tests stay reproducible.
@MainActor
enum EditorCoverageSupport {
    /// A fixed monospaced font used by every coverage test.
    static let font: NSFont = .monospacedSystemFont(ofSize: 12, weight: .regular)

    /// A fully populated, deterministic theme.
    static func makeTheme() -> EditorTheme {
        EditorTheme(
            text: .init(color: .textColor),
            insertionPoint: .textColor,
            invisibles: .init(color: .secondaryLabelColor),
            background: .textBackgroundColor,
            lineHighlight: .controlBackgroundColor,
            selection: .selectedTextBackgroundColor,
            keywords: .init(color: .systemBlue),
            commands: .init(color: .systemPurple),
            types: .init(color: .systemTeal),
            attributes: .init(color: .systemOrange),
            variables: .init(color: .labelColor),
            values: .init(color: .systemGreen),
            numbers: .init(color: .systemPink),
            strings: .init(color: .systemRed),
            characters: .init(color: .systemRed),
            comments: .init(color: .secondaryLabelColor)
        )
    }

    /// The default configuration used by coverage tests.
    static func makeConfiguration(
        wrapLines: Bool = false,
        indentOption: IndentOption = .spaces(count: 4),
        bracketPairEmphasis: BracketPairEmphasis? = .flash
    ) -> SourceEditorConfiguration {
        SourceEditorConfiguration(
            appearance: .init(
                theme: makeTheme(),
                themeIdentifier: "coverage-test",
                font: font,
                wrapLines: wrapLines,
                bracketPairEmphasis: bracketPairEmphasis
            ),
            behavior: .init(indentOption: indentOption)
        )
    }

    /// A language descriptor with `//` line comments, used by the toggle-comment tests.
    static let slashCommentLanguage = EditorLanguageContext(
        descriptor: EditorLanguageDescriptor(
            languageId: "coverage-lang",
            displayName: "Coverage Lang",
            fileExtensions: ["cov"],
            lineComment: "//",
            highlightLanguageId: "plaintext"
        )
    )

    /// A language descriptor that only supports block comments.
    static let blockCommentLanguage = EditorLanguageContext(
        descriptor: EditorLanguageDescriptor(
            languageId: "coverage-block",
            displayName: "Coverage Block",
            fileExtensions: ["covb"],
            rangeCommentOpen: "/*",
            rangeCommentClose: "*/",
            highlightLanguageId: "plaintext"
        )
    )

    /// Creates a controller without triggering `loadView()` (no window / event monitors involved).
    static func makeController(
        text: String,
        cursorPositions: [CursorPosition] = [],
        wrapLines: Bool = false,
        indentOption: IndentOption = .spaces(count: 4),
        foldProvider: LineFoldProvider? = nil,
        language: EditorLanguageContext = .plainText,
        bracketPairEmphasis: BracketPairEmphasis? = .flash
    ) -> TextViewController {
        TextViewController(
            string: text,
            language: language,
            configuration: makeConfiguration(
                wrapLines: wrapLines,
                indentOption: indentOption,
                bracketPairEmphasis: bracketPairEmphasis
            ),
            cursorPositions: cursorPositions,
            highlightProviders: [],
            foldProvider: foldProvider
        )
    }

    /// Creates a controller and loads its view hierarchy (scroll view, gutter, minimap, find panel).
    ///
    /// Required for any test that mutates the text view, because `TextViewController`'s text view delegate
    /// touches the gutter/minimap views.
    static func makeLoadedController(
        text: String,
        cursorPositions: [CursorPosition] = [],
        wrapLines: Bool = false,
        indentOption: IndentOption = .spaces(count: 4),
        foldProvider: LineFoldProvider? = nil,
        language: EditorLanguageContext = .plainText,
        bracketPairEmphasis: BracketPairEmphasis? = .flash
    ) -> TextViewController {
        let controller = makeController(
            text: text,
            cursorPositions: cursorPositions,
            wrapLines: wrapLines,
            indentOption: indentOption,
            foldProvider: foldProvider,
            language: language,
            bracketPairEmphasis: bracketPairEmphasis
        )
        controller.loadView()
        layout(controller)
        return controller
    }

    /// Selects a single range in the controller's text view and refreshes `cursorPositions`.
    static func select(_ controller: TextViewController, _ range: NSRange) {
        controller.textView.selectionManager.setSelectedRanges([range])
        controller.updateCursorPosition()
    }

    /// Lays out the controller's text view so line/offset lookups work deterministically.
    static func layout(_ controller: TextViewController) {
        controller.textView.layoutManager.layoutLines()
    }

    /// Creates an offscreen bitmap graphics context for `draw(_:)` based tests.
    static func makeGraphicsContext(size: NSSize = NSSize(width: 200, height: 200)) -> NSGraphicsContext? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width),
            pixelsHigh: Int(size.height),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        return NSGraphicsContext(bitmapImageRep: rep)
    }

    /// Runs `body` with an offscreen graphics context installed as `NSGraphicsContext.current`.
    @discardableResult
    static func withGraphicsContext<T>(
        size: NSSize = NSSize(width: 200, height: 200),
        _ body: () -> T
    ) -> T? {
        guard let context = makeGraphicsContext(size: size) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }
        return body()
    }
}
