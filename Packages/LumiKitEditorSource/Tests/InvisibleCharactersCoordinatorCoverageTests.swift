import AppKit
import EditorTextView
import XCTest
@testable import EditorSource

/// Coverage for ``InvisibleCharactersCoordinator`` and ``InvisibleCharactersConfiguration``.
///
/// Everything here is pure value logic: the coordinator only maps a unichar to an ``InvisibleCharacterStyle`` and
/// keeps its trigger-character set up to date. No text view, window or drawing is involved.
final class InvisibleCharactersCoordinatorCoverageTests: XCTestCase {
    private let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    private func makeTheme() -> EditorTheme {
        EditorTheme(
            text: .init(color: .textColor),
            insertionPoint: .textColor,
            invisibles: .init(color: .systemTeal),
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

    private func makeCoordinator(
        configuration: InvisibleCharactersConfiguration = .empty,
        warningCharacters: Set<UInt16> = [],
        indentOption: IndentOption = .spaces(count: 4),
        theme: EditorTheme? = nil,
        font: NSFont? = nil
    ) -> InvisibleCharactersCoordinator {
        InvisibleCharactersCoordinator(
            configuration: configuration,
            warningCharacters: warningCharacters,
            indentOption: indentOption,
            theme: theme ?? makeTheme(),
            font: font ?? self.font
        )
    }

    private func allEnabled() -> InvisibleCharactersConfiguration {
        InvisibleCharactersConfiguration(showSpaces: true, showTabs: true, showLineEndings: true)
    }

    // MARK: - InvisibleCharactersConfiguration

    func testEmptyConfigurationHasNoTriggerCharacters() {
        XCTAssertTrue(InvisibleCharactersConfiguration.empty.triggerCharacters().isEmpty)
        XCTAssertFalse(InvisibleCharactersConfiguration.empty.showSpaces)
        XCTAssertFalse(InvisibleCharactersConfiguration.empty.showTabs)
        XCTAssertFalse(InvisibleCharactersConfiguration.empty.showLineEndings)
    }

    func testDefaultReplacementCharacters() {
        let configuration = InvisibleCharactersConfiguration(showSpaces: true, showTabs: true, showLineEndings: true)

        XCTAssertEqual(configuration.spaceReplacement, "·")
        XCTAssertEqual(configuration.tabReplacement, "→")
        XCTAssertEqual(configuration.carriageReturnReplacement, "↵")
        XCTAssertEqual(configuration.lineFeedReplacement, "¬")
        XCTAssertEqual(configuration.paragraphSeparatorReplacement, "¶")
        XCTAssertEqual(configuration.lineSeparatorReplacement, "⏎")
    }

    func testTriggerCharactersPerToggle() {
        let spaces = InvisibleCharactersConfiguration(showSpaces: true, showTabs: false, showLineEndings: false)
        XCTAssertEqual(spaces.triggerCharacters(), [InvisibleCharactersConfiguration.Symbols.space])

        let tabs = InvisibleCharactersConfiguration(showSpaces: false, showTabs: true, showLineEndings: false)
        XCTAssertEqual(tabs.triggerCharacters(), [InvisibleCharactersConfiguration.Symbols.tab])

        let endings = InvisibleCharactersConfiguration(showSpaces: false, showTabs: false, showLineEndings: true)
        XCTAssertEqual(
            endings.triggerCharacters(),
            [
                InvisibleCharactersConfiguration.Symbols.lineFeed,
                InvisibleCharactersConfiguration.Symbols.carriageReturn,
                InvisibleCharactersConfiguration.Symbols.paragraphSeparator,
                InvisibleCharactersConfiguration.Symbols.lineSeparator
            ]
        )
    }

    func testSymbolConstants() {
        XCTAssertEqual(InvisibleCharactersConfiguration.Symbols.space, 0x20)
        XCTAssertEqual(InvisibleCharactersConfiguration.Symbols.tab, 0x9)
        XCTAssertEqual(InvisibleCharactersConfiguration.Symbols.lineFeed, 0xA)
        XCTAssertEqual(InvisibleCharactersConfiguration.Symbols.carriageReturn, 0xD)
        XCTAssertEqual(InvisibleCharactersConfiguration.Symbols.paragraphSeparator, 0x2029)
        XCTAssertEqual(InvisibleCharactersConfiguration.Symbols.lineSeparator, 0x2028)
    }

    // MARK: - Trigger characters

    func testTriggerCharactersUnionWarningCharacters() {
        let coordinator = makeCoordinator(
            configuration: InvisibleCharactersConfiguration(showSpaces: true, showTabs: false, showLineEndings: false),
            warningCharacters: [0x200D]
        )

        XCTAssertEqual(
            coordinator.triggerCharacters,
            [InvisibleCharactersConfiguration.Symbols.space, 0x200D]
        )
    }

    func testUpdatingConfigurationRefreshesTriggerCharacters() {
        let coordinator = makeCoordinator()
        XCTAssertTrue(coordinator.triggerCharacters.isEmpty)

        coordinator.configuration = allEnabled()

        XCTAssertEqual(coordinator.triggerCharacters.count, 6)
        XCTAssertTrue(coordinator.triggerCharacters.contains(InvisibleCharactersConfiguration.Symbols.space))
        XCTAssertTrue(coordinator.triggerCharacters.contains(InvisibleCharactersConfiguration.Symbols.lineSeparator))
    }

    func testUpdatingWarningCharactersRefreshesTriggerCharacters() {
        let coordinator = makeCoordinator()

        coordinator.warningCharacters = [0x201C, 0x200D]

        XCTAssertEqual(coordinator.triggerCharacters, [0x201C, 0x200D])

        coordinator.warningCharacters = []

        XCTAssertTrue(coordinator.triggerCharacters.isEmpty)
    }

    func testConvenienceInitReadsSourceEditorConfiguration() {
        let configuration = SourceEditorConfiguration(
            appearance: .init(
                theme: makeTheme(),
                themeIdentifier: "invisibles-coverage",
                font: font,
                wrapLines: false,
                bracketPairEmphasis: nil
            ),
            behavior: .init(indentOption: .tab),
            peripherals: .init(
                invisibleCharactersConfiguration: allEnabled(),
                warningCharacters: [0x200D]
            )
        )

        let coordinator = InvisibleCharactersCoordinator(configuration: configuration)

        XCTAssertEqual(coordinator.configuration, allEnabled())
        XCTAssertEqual(coordinator.warningCharacters, [0x200D])
        XCTAssertEqual(coordinator.indentOption, .tab)
        XCTAssertEqual(coordinator.invisibleColor, NSColor.systemTeal)
        XCTAssertEqual(coordinator.triggerCharacters.count, 7)
    }

    // MARK: - Cache invalidation

    func testCacheClearFlagIsOneShot() {
        let coordinator = makeCoordinator()

        XCTAssertFalse(coordinator.invisibleStyleShouldClearCache())

        coordinator.theme = makeTheme()

        XCTAssertTrue(coordinator.needsCacheClear)
        XCTAssertTrue(coordinator.invisibleStyleShouldClearCache())
        XCTAssertFalse(coordinator.invisibleStyleShouldClearCache(), "The flag resets after being read.")
    }

    func testThemeUpdateRefreshesInvisibleColor() {
        let coordinator = makeCoordinator()
        let newTheme = EditorTheme(
            text: .init(color: .textColor),
            insertionPoint: .textColor,
            invisibles: .init(color: .systemOrange),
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

        coordinator.theme = newTheme

        XCTAssertEqual(coordinator.invisibleColor, NSColor.systemOrange)
        XCTAssertTrue(coordinator.needsCacheClear)
    }

    func testFontUpdateRefreshesEmphasizedFont() {
        let coordinator = makeCoordinator()
        let original = coordinator.emphasizedFont
        let newFont = NSFont.monospacedSystemFont(ofSize: 20, weight: .bold)

        coordinator.font = newFont

        XCTAssertEqual(coordinator.font, newFont)
        XCTAssertNotEqual(coordinator.emphasizedFont.pointSize, original.pointSize)
        XCTAssertEqual(coordinator.emphasizedFont.pointSize, newFont.pointSize)
        XCTAssertTrue(coordinator.needsCacheClear)
    }

    func testConfigurationAndWarningUpdatesDoNotRequestCacheClear() {
        let coordinator = makeCoordinator()

        coordinator.configuration = allEnabled()
        coordinator.warningCharacters = [0x200D]

        XCTAssertFalse(coordinator.needsCacheClear)
    }

    // MARK: - Spaces

    func testSpaceStyleIsNilWhenSpacesDisabled() {
        let coordinator = makeCoordinator()

        XCTAssertNil(
            coordinator.invisibleStyle(
                for: InvisibleCharactersConfiguration.Symbols.space,
                at: NSRange(location: 0, length: 1),
                lineRange: NSRange(location: 0, length: 10)
            )
        )
    }

    func testSpaceStyleUsesEmphasizedFontOnIndentColumns() {
        let coordinator = makeCoordinator(configuration: allEnabled(), indentOption: .spaces(count: 4))
        let lineRange = NSRange(location: 0, length: 10)

        // Location 3 is the 4th column of an indent of 4 -> emphasized.
        let emphasized = coordinator.invisibleStyle(
            for: InvisibleCharactersConfiguration.Symbols.space,
            at: NSRange(location: 3, length: 1),
            lineRange: lineRange
        )
        // Location 2 is the 3rd column -> regular font.
        let regular = coordinator.invisibleStyle(
            for: InvisibleCharactersConfiguration.Symbols.space,
            at: NSRange(location: 2, length: 1),
            lineRange: lineRange
        )

        XCTAssertEqual(
            emphasized,
            .replace(
                replacementCharacter: "·",
                color: NSColor.systemTeal,
                font: coordinator.emphasizedFont
            )
        )
        XCTAssertEqual(
            regular,
            .replace(replacementCharacter: "·", color: NSColor.systemTeal, font: coordinator.font)
        )
    }

    func testSpaceStyleUsesLineRelativeLocation() {
        let coordinator = makeCoordinator(configuration: allEnabled(), indentOption: .spaces(count: 2))
        let lineRange = NSRange(location: 100, length: 10)

        // locationInLine == 1 -> 1 % 2 == 1 == charCount - 1 -> emphasized.
        let style = coordinator.invisibleStyle(
            for: InvisibleCharactersConfiguration.Symbols.space,
            at: NSRange(location: 101, length: 1),
            lineRange: lineRange
        )

        XCTAssertEqual(
            style,
            .replace(replacementCharacter: "·", color: NSColor.systemTeal, font: coordinator.emphasizedFont)
        )
    }

    func testSpaceStyleWithTabIndentEmphasizesEverySpace() {
        let coordinator = makeCoordinator(configuration: allEnabled(), indentOption: .tab)

        let style = coordinator.invisibleStyle(
            for: InvisibleCharactersConfiguration.Symbols.space,
            at: NSRange(location: 0, length: 1),
            lineRange: NSRange(location: 0, length: 10)
        )

        XCTAssertEqual(
            style,
            .replace(replacementCharacter: "·", color: NSColor.systemTeal, font: coordinator.emphasizedFont)
        )
    }

    // MARK: - Tabs and line endings

    func testTabStyleRespectsToggle() {
        let disabled = makeCoordinator(
            configuration: InvisibleCharactersConfiguration(showSpaces: true, showTabs: false, showLineEndings: true)
        )
        XCTAssertNil(disabled.invisibleStyle(
            for: InvisibleCharactersConfiguration.Symbols.tab,
            at: NSRange(location: 0, length: 1),
            lineRange: NSRange(location: 0, length: 4)
        ))

        let enabled = makeCoordinator(configuration: allEnabled())
        XCTAssertEqual(
            enabled.invisibleStyle(
                for: InvisibleCharactersConfiguration.Symbols.tab,
                at: NSRange(location: 0, length: 1),
                lineRange: NSRange(location: 0, length: 4)
            ),
            .replace(replacementCharacter: "→", color: NSColor.systemTeal, font: enabled.font)
        )
    }

    func testLineEndingStylesUseTheirOwnReplacements() {
        let coordinator = makeCoordinator(configuration: allEnabled())
        let range = NSRange(location: 0, length: 1)
        let lineRange = NSRange(location: 0, length: 4)

        XCTAssertEqual(
            coordinator.invisibleStyle(
                for: InvisibleCharactersConfiguration.Symbols.carriageReturn,
                at: range,
                lineRange: lineRange
            ),
            .replace(replacementCharacter: "↵", color: NSColor.systemTeal, font: coordinator.font)
        )
        XCTAssertEqual(
            coordinator.invisibleStyle(
                for: InvisibleCharactersConfiguration.Symbols.lineFeed,
                at: range,
                lineRange: lineRange
            ),
            .replace(replacementCharacter: "¬", color: NSColor.systemTeal, font: coordinator.font)
        )
        XCTAssertEqual(
            coordinator.invisibleStyle(
                for: InvisibleCharactersConfiguration.Symbols.paragraphSeparator,
                at: range,
                lineRange: lineRange
            ),
            .replace(replacementCharacter: "¶", color: NSColor.systemTeal, font: coordinator.font)
        )
        XCTAssertEqual(
            coordinator.invisibleStyle(
                for: InvisibleCharactersConfiguration.Symbols.lineSeparator,
                at: range,
                lineRange: lineRange
            ),
            .replace(replacementCharacter: "⏎", color: NSColor.systemTeal, font: coordinator.font)
        )
    }

    func testLineEndingStylesAreNilWhenLineEndingsDisabled() {
        let coordinator = makeCoordinator(
            configuration: InvisibleCharactersConfiguration(showSpaces: true, showTabs: true, showLineEndings: false)
        )
        let range = NSRange(location: 0, length: 1)
        let lineRange = NSRange(location: 0, length: 4)

        for character in [
            InvisibleCharactersConfiguration.Symbols.carriageReturn,
            InvisibleCharactersConfiguration.Symbols.lineFeed,
            InvisibleCharactersConfiguration.Symbols.paragraphSeparator,
            InvisibleCharactersConfiguration.Symbols.lineSeparator
        ] {
            XCTAssertNil(coordinator.invisibleStyle(for: character, at: range, lineRange: lineRange))
        }
    }

    // MARK: - Warning characters

    func testWarningCharacterIsEmphasized() {
        let coordinator = makeCoordinator(warningCharacters: [0x200D])

        let style = coordinator.invisibleStyle(
            for: 0x200D,
            at: NSRange(location: 0, length: 1),
            lineRange: NSRange(location: 0, length: 4)
        )

        XCTAssertEqual(style, .emphasize(color: NSColor.systemRed.withAlphaComponent(0.3)))
    }

    func testUnknownCharacterWithoutWarningReturnsNil() {
        let coordinator = makeCoordinator(configuration: allEnabled(), warningCharacters: [0x200D])

        XCTAssertNil(
            coordinator.invisibleStyle(
                for: 0x41, // "A"
                at: NSRange(location: 0, length: 1),
                lineRange: NSRange(location: 0, length: 4)
            )
        )
    }
}
