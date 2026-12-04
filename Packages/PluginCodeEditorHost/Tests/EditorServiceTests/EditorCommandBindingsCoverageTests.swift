#if canImport(XCTest)
import EditorKernel
import Foundation
import SwiftUI
import XCTest
@testable import EditorService

/// 覆盖 EditorCommandBindings / EditorShortcutCatalog / EditorKeybindingStore 纯逻辑。
@MainActor
final class EditorCommandBindingsCoverageTests: XCTestCase {

    // MARK: - EditorCommandBinding

    func testCommandBindingExposesDefaultAndKernelShortcut() {
        let binding = EditorCommandBinding(key: "s", modifiers: [.command, .shift])

        XCTAssertEqual(binding.key, "s")
        XCTAssertEqual(binding.modifiers, [.command, .shift])
        XCTAssertEqual(binding.defaultKernelShortcut, EditorCommandShortcut(key: "s", modifiers: [.command, .shift]))
        XCTAssertEqual(binding.kernelShortcut, binding.defaultKernelShortcut)
    }

    func testCommandBindingKeyEquivalentLowercasesKey() {
        let binding = EditorCommandBinding(key: "S", modifiers: [.command])
        XCTAssertEqual(binding.keyEquivalent, KeyEquivalent("s"))
    }

    func testCommandBindingEventModifiersCoversAllModifierCases() {
        let binding = EditorCommandBinding(key: "k", modifiers: [.command, .shift, .option, .control])
        let modifiers = binding.eventModifiers

        XCTAssertTrue(modifiers.contains(.command))
        XCTAssertTrue(modifiers.contains(.shift))
        XCTAssertTrue(modifiers.contains(.option))
        XCTAssertTrue(modifiers.contains(.control))
    }

    func testCommandBindingEventModifiersIsEmptyWithoutModifiers() {
        let binding = EditorCommandBinding(key: "k", modifiers: [])
        XCTAssertEqual(binding.eventModifiers, [])
    }

    func testCommandBindingResolveKernelShortcutFallsBackToDefault() {
        let binding = EditorCommandBinding(key: "q", modifiers: [.command])
        let resolved = binding.resolveKernelShortcut(for: "coverage.nonexistent.command")
        XCTAssertEqual(resolved, binding.defaultKernelShortcut)
    }

    // MARK: - EditorCommandShortcut keyEquivalent

    func testShortcutKeyEquivalentHandlesSpecialKeys() {
        XCTAssertEqual(EditorCommandShortcut(key: "\r", modifiers: []).keyEquivalent, .return)
        XCTAssertEqual(EditorCommandShortcut(key: "return", modifiers: []).keyEquivalent, .return)
        XCTAssertEqual(EditorCommandShortcut(key: "enter", modifiers: []).keyEquivalent, .return)
        XCTAssertEqual(EditorCommandShortcut(key: "\t", modifiers: []).keyEquivalent, .tab)
        XCTAssertEqual(EditorCommandShortcut(key: "tab", modifiers: []).keyEquivalent, .tab)
        XCTAssertEqual(EditorCommandShortcut(key: "↑", modifiers: []).keyEquivalent, .upArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "uparrow", modifiers: []).keyEquivalent, .upArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "up", modifiers: []).keyEquivalent, .upArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "↓", modifiers: []).keyEquivalent, .downArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "downarrow", modifiers: []).keyEquivalent, .downArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "down", modifiers: []).keyEquivalent, .downArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "←", modifiers: []).keyEquivalent, .leftArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "leftarrow", modifiers: []).keyEquivalent, .leftArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "left", modifiers: []).keyEquivalent, .leftArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "→", modifiers: []).keyEquivalent, .rightArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "rightarrow", modifiers: []).keyEquivalent, .rightArrow)
        XCTAssertEqual(EditorCommandShortcut(key: "right", modifiers: []).keyEquivalent, .rightArrow)
        XCTAssertEqual(EditorCommandShortcut(key: " ", modifiers: []).keyEquivalent, .space)
        XCTAssertEqual(EditorCommandShortcut(key: "space", modifiers: []).keyEquivalent, .space)
        XCTAssertEqual(EditorCommandShortcut(key: "\u{1b}", modifiers: []).keyEquivalent, .escape)
        XCTAssertEqual(EditorCommandShortcut(key: "escape", modifiers: []).keyEquivalent, .escape)
        XCTAssertEqual(EditorCommandShortcut(key: "esc", modifiers: []).keyEquivalent, .escape)
        XCTAssertEqual(EditorCommandShortcut(key: "\u{8}", modifiers: []).keyEquivalent, .delete)
        XCTAssertEqual(EditorCommandShortcut(key: "\u{7f}", modifiers: []).keyEquivalent, .delete)
        XCTAssertEqual(EditorCommandShortcut(key: "delete", modifiers: []).keyEquivalent, .delete)
        XCTAssertEqual(EditorCommandShortcut(key: "backspace", modifiers: []).keyEquivalent, .delete)
    }

    func testShortcutKeyEquivalentFallsBackToLowercasedCharacter() {
        XCTAssertEqual(EditorCommandShortcut(key: "F", modifiers: []).keyEquivalent, KeyEquivalent("f"))
        XCTAssertEqual(EditorCommandShortcut(key: "/", modifiers: []).keyEquivalent, KeyEquivalent("/"))
    }

    func testShortcutEventModifiersCoversAllModifierCases() {
        let shortcut = EditorCommandShortcut(key: "k", modifiers: [.command, .shift, .option, .control])
        let modifiers = shortcut.eventModifiers

        XCTAssertTrue(modifiers.contains(.command))
        XCTAssertTrue(modifiers.contains(.shift))
        XCTAssertTrue(modifiers.contains(.option))
        XCTAssertTrue(modifiers.contains(.control))
    }

    // MARK: - EditorCommandBindings statics

    func testBuiltinCommandBindingsRemainStable() {
        XCTAssertEqual(EditorCommandBindings.undo.key, "z")
        XCTAssertEqual(EditorCommandBindings.undo.modifiers, [.command])
        XCTAssertEqual(EditorCommandBindings.redo.modifiers, [.command, .shift])
        XCTAssertEqual(EditorCommandBindings.find.key, "f")
        XCTAssertEqual(EditorCommandBindings.searchInFiles.modifiers, [.command, .shift])
        XCTAssertEqual(EditorCommandBindings.commandPalette.key, "p")
        XCTAssertEqual(EditorCommandBindings.findNext.key, "g")
        XCTAssertEqual(EditorCommandBindings.findPrevious.modifiers, [.command, .shift])
        XCTAssertEqual(EditorCommandBindings.openEditors.key, "e")
        XCTAssertEqual(EditorCommandBindings.save.key, "s")
        XCTAssertEqual(EditorCommandBindings.formatDocument.modifiers, [.command, .shift, .option])
        XCTAssertEqual(EditorCommandBindings.findReferences.modifiers, [.command, .option])
        XCTAssertEqual(EditorCommandBindings.quickFix.key, ".")
        XCTAssertEqual(EditorCommandBindings.renameSymbol.modifiers, [.command, .shift])
        XCTAssertEqual(EditorCommandBindings.workspaceSymbols.key, "o")
        XCTAssertEqual(EditorCommandBindings.callHierarchy.modifiers, [.command, .option])
        XCTAssertEqual(EditorCommandBindings.deleteLine.key, "k")
        XCTAssertEqual(EditorCommandBindings.copyLineUp.key, "↑")
        XCTAssertEqual(EditorCommandBindings.copyLineDown.key, "↓")
        XCTAssertEqual(EditorCommandBindings.moveLineUp.modifiers, [.option])
        XCTAssertEqual(EditorCommandBindings.moveLineDown.modifiers, [.option])
        XCTAssertEqual(EditorCommandBindings.insertLineBelow.key, "\r")
        XCTAssertEqual(EditorCommandBindings.insertLineAbove.modifiers, [.command, .shift])
        XCTAssertEqual(EditorCommandBindings.toggleLineComment.key, "/")
        XCTAssertEqual(EditorCommandBindings.transpose.modifiers, [.control])
    }

    // MARK: - EditorShortcutCatalog

    func testShortcutCatalogContainsBuiltinCommands() {
        XCTAssertFalse(EditorShortcutCatalog.commands.isEmpty)

        let undo = EditorShortcutCatalog.command(id: "builtin.undo")
        XCTAssertEqual(undo?.id, "builtin.undo")
        XCTAssertEqual(undo?.category, .other)
        XCTAssertEqual(undo?.defaultShortcut, EditorCommandBindings.undo.defaultKernelShortcut)

        XCTAssertNil(EditorShortcutCatalog.command(id: "builtin.does-not-exist"))
    }

    func testShortcutCatalogFilteredCommandsByCategory() {
        let navigation = EditorShortcutCatalog.filteredCommands(query: "", category: .navigation)
        XCTAssertFalse(navigation.isEmpty)
        XCTAssertTrue(navigation.allSatisfy { $0.category == .navigation })

        let everything = EditorShortcutCatalog.filteredCommands(query: "", category: nil)
        XCTAssertEqual(everything.count, EditorShortcutCatalog.commands.count)
    }

    func testShortcutCatalogFilteredCommandsByQuery() {
        let matches = EditorShortcutCatalog.filteredCommands(query: "undo", category: nil)
        XCTAssertTrue(matches.contains { $0.id == "builtin.undo" })

        let trimmed = EditorShortcutCatalog.filteredCommands(query: "   ", category: nil)
        XCTAssertEqual(trimmed.count, EditorShortcutCatalog.commands.count)

        let noMatches = EditorShortcutCatalog.filteredCommands(query: "zzz-no-such-command", category: nil)
        XCTAssertTrue(noMatches.isEmpty)
    }

    func testShortcutCatalogFilteredCommandsMatchesCustomShortcutText() {
        guard let command = EditorShortcutCatalog.command(id: "builtin.outline-panel") else {
            return XCTFail("Expected builtin.outline-panel command")
        }
        XCTAssertNil(command.defaultShortcut)

        let custom = EditorKeybindingEntry(commandID: command.id, key: "9", modifiers: [.control, .option])
        let filtered = EditorShortcutCatalogPolicy.filteredCommands(
            EditorShortcutCatalog.commands,
            query: "9",
            category: nil,
            customBindings: [command.id: custom]
        )
        XCTAssertTrue(filtered.contains { $0.id == command.id })
    }

    func testShortcutCatalogEffectiveShortcutPrefersCustomBinding() {
        guard let command = EditorShortcutCatalog.command(id: "builtin.save") else {
            return XCTFail("Expected builtin.save command")
        }

        XCTAssertEqual(
            EditorShortcutCatalog.effectiveShortcut(for: command, customBindings: [:]),
            command.defaultShortcut
        )

        let custom = EditorKeybindingEntry(commandID: command.id, key: "x", modifiers: [.control])
        XCTAssertEqual(
            EditorShortcutCatalog.effectiveShortcut(for: command, customBindings: [command.id: custom]),
            EditorCommandShortcut(key: "x", modifiers: [.control])
        )
    }

    func testShortcutCatalogConflictsDetectsDuplicateShortcut() {
        let candidate = EditorCommandShortcut(key: "s", modifiers: [.command])
        let conflicts = EditorShortcutCatalog.conflicts(
            for: "builtin.custom-command",
            candidate: candidate,
            customBindings: [:]
        )

        XCTAssertTrue(conflicts.contains { $0.id == "builtin.save" })
        XCTAssertFalse(conflicts.contains { $0.id == "builtin.custom-command" })
    }

    func testShortcutCatalogConflictsHonoursCustomBindings() {
        // builtin.outline-panel 默认没有快捷键；给 save 自定义一个独一无二的键位后不应再冲突。
        let custom = EditorKeybindingEntry(commandID: "builtin.save", key: "y", modifiers: [.control])
        let conflicts = EditorShortcutCatalog.conflicts(
            for: "builtin.custom-command",
            candidate: EditorCommandShortcut(key: "s", modifiers: [.command]),
            customBindings: ["builtin.save": custom]
        )

        XCTAssertFalse(conflicts.contains { $0.id == "builtin.save" })
    }

    func testShortcutCatalogConflictsIgnoresModifierOrder() {
        // builtin.redo 默认是 ⌘⇧Z；候选键位以相反顺序声明修饰键也应被判定为冲突。
        let conflicts = EditorShortcutCatalog.conflicts(
            for: "builtin.custom-command",
            candidate: EditorCommandShortcut(key: "z", modifiers: [.shift, .command]),
            customBindings: [:]
        )

        XCTAssertTrue(conflicts.contains { $0.id == "builtin.redo" })
    }

    // MARK: - EditorKeybindingStore instance logic

    func testKeybindingStoreShortcutResolutionAndConflictDetection() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorCommandBindingsCoverage-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let store = EditorKeybindingStore(bindingsFileURL: directory.appendingPathComponent("keybindings.json"))

        XCTAssertTrue(store.customBindings.isEmpty)
        XCTAssertEqual(store.shortcut(for: "builtin.find", default: EditorCommandBindings.find.defaultKernelShortcut),
                       EditorCommandBindings.find.defaultKernelShortcut)
        XCTAssertTrue(store.allCustomBindings().isEmpty)

        XCTAssertTrue(store.setBinding(commandID: "builtin.find", key: "f", modifiers: [.command, .shift]))
        XCTAssertEqual(store.customBindings["builtin.find"]?.key, "f")
        XCTAssertEqual(store.shortcut(for: "builtin.find", default: nil),
                       EditorCommandShortcut(key: "f", modifiers: [.command, .shift]))
        XCTAssertEqual(store.allCustomBindings().map(\.commandID), ["builtin.find"])

        XCTAssertFalse(store.isConflict(key: "f", modifiers: [.command, .shift], excluding: "builtin.find"))
        XCTAssertTrue(store.isConflict(key: "f", modifiers: [.command, .shift], excluding: "builtin.save"))

        XCTAssertTrue(store.removeBinding(commandID: "builtin.find"))
        XCTAssertTrue(store.customBindings.isEmpty)

        XCTAssertTrue(store.setBinding(commandID: "builtin.save", key: "s", modifiers: [.command]))
        XCTAssertTrue(store.resetAll())
        XCTAssertTrue(store.customBindings.isEmpty)
    }
}
#endif
