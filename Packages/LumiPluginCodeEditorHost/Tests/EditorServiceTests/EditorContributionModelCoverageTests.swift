#if canImport(XCTest)
import Foundation
import XCTest
@testable import EditorService

/// 覆盖 Proto/SuperEditorExtensionContributors.swift 中的上下文取值、when 子句与元数据匹配逻辑。
@MainActor
final class EditorContributionModelCoverageTests: XCTestCase {

    private func makeContext(
        languageId: String = "swift",
        fileURL: URL? = URL(fileURLWithPath: "/tmp/file.swift"),
        hasSelection: Bool = false,
        line: Int = 3,
        character: Int = 7,
        isEditorActive: Bool = true,
        isLargeFileMode: Bool = false
    ) -> EditorContributionContext {
        EditorContributionContext(
            languageId: languageId,
            fileURL: fileURL,
            hasSelection: hasSelection,
            line: line,
            character: character,
            isEditorActive: isEditorActive,
            isLargeFileMode: isLargeFileMode
        )
    }

    func testContributionContextValueForEveryKey() {
        let context = makeContext()

        XCTAssertEqual(context.value(for: .languageId), .string("swift"))
        XCTAssertEqual(context.value(for: .hasFileURL), .bool(true))
        XCTAssertEqual(context.value(for: .hasSelection), .bool(false))
        XCTAssertEqual(context.value(for: .line), .int(3))
        XCTAssertEqual(context.value(for: .character), .int(7))
        XCTAssertEqual(context.value(for: .isEditorActive), .bool(true))
        XCTAssertEqual(context.value(for: .isLargeFileMode), .bool(false))
    }

    func testContributionContextValueReflectsMissingFileURL() {
        let context = makeContext(fileURL: nil, hasSelection: true, isEditorActive: false, isLargeFileMode: true)

        XCTAssertEqual(context.value(for: .hasFileURL), .bool(false))
        XCTAssertEqual(context.value(for: .hasSelection), .bool(true))
        XCTAssertEqual(context.value(for: .isEditorActive), .bool(false))
        XCTAssertEqual(context.value(for: .isLargeFileMode), .bool(true))
    }

    func testEditorContextKeyRawValuesRemainStable() {
        XCTAssertEqual(EditorContextKey.languageId.rawValue, "editor.languageId")
        XCTAssertEqual(EditorContextKey.hasFileURL.rawValue, "editor.hasFileURL")
        XCTAssertEqual(EditorContextKey.hasSelection.rawValue, "editor.hasSelection")
        XCTAssertEqual(EditorContextKey.line.rawValue, "editor.line")
        XCTAssertEqual(EditorContextKey.character.rawValue, "editor.character")
        XCTAssertEqual(EditorContextKey.isEditorActive.rawValue, "editor.isEditorActive")
        XCTAssertEqual(EditorContextKey.isLargeFileMode.rawValue, "editor.isLargeFileMode")
        XCTAssertEqual(EditorContextKey.allCases.count, 7)
    }

    func testWhenClauseKeyRequiresBooleanValue() {
        let context = makeContext()

        XCTAssertTrue(EditorWhenClause.key(.isEditorActive).evaluate(in: context))
        XCTAssertFalse(EditorWhenClause.key(.hasSelection).evaluate(in: context))
        // 非 bool 值（string/int）走 guard 返回 false
        XCTAssertFalse(EditorWhenClause.key(.languageId).evaluate(in: context))
        XCTAssertFalse(EditorWhenClause.key(.line).evaluate(in: context))
    }

    func testWhenClauseEqualsAndNot() {
        let context = makeContext()

        XCTAssertTrue(EditorWhenClause.equals(.languageId, .string("swift")).evaluate(in: context))
        XCTAssertFalse(EditorWhenClause.equals(.languageId, .string("go")).evaluate(in: context))
        XCTAssertTrue(EditorWhenClause.equals(.line, .int(3)).evaluate(in: context))

        XCTAssertTrue(EditorWhenClause.not(.key(.hasSelection)).evaluate(in: context))
        XCTAssertFalse(EditorWhenClause.not(.key(.isEditorActive)).evaluate(in: context))
    }

    func testWhenClauseAllAndAny() {
        let context = makeContext()

        let allTrue = EditorWhenClause.all([
            .key(.isEditorActive),
            .equals(.languageId, .string("swift")),
        ])
        XCTAssertTrue(allTrue.evaluate(in: context))

        let allFalse = EditorWhenClause.all([
            .key(.isEditorActive),
            .key(.hasSelection),
        ])
        XCTAssertFalse(allFalse.evaluate(in: context))

        let anyTrue = EditorWhenClause.any([
            .key(.hasSelection),
            .key(.isEditorActive),
        ])
        XCTAssertTrue(anyTrue.evaluate(in: context))

        let anyFalse = EditorWhenClause.any([
            .key(.hasSelection),
            .equals(.languageId, .string("go")),
        ])
        XCTAssertFalse(anyFalse.evaluate(in: context))

        XCTAssertTrue(EditorWhenClause.all([]).evaluate(in: context))
        XCTAssertFalse(EditorWhenClause.any([]).evaluate(in: context))
    }

    func testContributionMetadataMatchesWithoutConstraints() {
        let metadata = EditorContributionMetadata()
        XCTAssertTrue(metadata.matches(makeContext()))
        XCTAssertEqual(metadata.priority, 0)
        XCTAssertNil(metadata.dedupeKey)
        XCTAssertNil(metadata.whenClause)
    }

    func testContributionMetadataMatchesWhenClauseAndEnablement() {
        let metadata = EditorContributionMetadata(
            priority: 5,
            dedupeKey: "dedupe",
            whenClause: .key(.isEditorActive),
            isEnabled: { $0.line > 1 }
        )

        XCTAssertTrue(metadata.matches(makeContext(line: 3)))
        XCTAssertFalse(metadata.matches(makeContext(line: 0)))
        XCTAssertFalse(metadata.matches(makeContext(line: 3, isEditorActive: false)))
        XCTAssertEqual(metadata.priority, 5)
        XCTAssertEqual(metadata.dedupeKey, "dedupe")
    }

    func testContributionMetadataEnablementOnly() {
        let metadata = EditorContributionMetadata(isEnabled: { context in
            context.value(for: .hasFileURL) == .bool(true)
        })

        XCTAssertTrue(metadata.matches(makeContext()))
        XCTAssertFalse(metadata.matches(makeContext(fileURL: nil)))
    }

    func testSuggestionModelInitializers() {
        let completion = EditorCompletionSuggestion(label: "l", insertText: "i", detail: "d", priority: 2)
        XCTAssertEqual(completion.label, "l")
        XCTAssertEqual(completion.insertText, "i")
        XCTAssertEqual(completion.detail, "d")
        XCTAssertEqual(completion.priority, 2)

        let hover = EditorHoverSuggestion(markdown: "m", priority: 3, dedupeKey: "k")
        XCTAssertEqual(hover.markdown, "m")
        XCTAssertEqual(hover.priority, 3)
        XCTAssertEqual(hover.dedupeKey, "k")

        let codeAction = EditorCodeActionSuggestion(id: "id", title: "t", command: "c", priority: 4)
        XCTAssertEqual(codeAction.id, "id")
        XCTAssertEqual(codeAction.title, "t")
        XCTAssertEqual(codeAction.command, "c")
        XCTAssertEqual(codeAction.priority, 4)
    }

    func testContextModelInitializers() {
        let completionContext = EditorCompletionContext(
            languageId: "swift",
            line: 1,
            character: 2,
            prefix: "pr",
            isTypeContext: true
        )
        XCTAssertEqual(completionContext.languageId, "swift")
        XCTAssertEqual(completionContext.line, 1)
        XCTAssertEqual(completionContext.character, 2)
        XCTAssertEqual(completionContext.prefix, "pr")
        XCTAssertTrue(completionContext.isTypeContext)

        let hoverContext = EditorHoverContext(languageId: "go", line: 4, character: 5, symbol: "sym")
        XCTAssertEqual(hoverContext.languageId, "go")
        XCTAssertEqual(hoverContext.line, 4)
        XCTAssertEqual(hoverContext.character, 5)
        XCTAssertEqual(hoverContext.symbol, "sym")

        let codeActionContext = EditorCodeActionContext(
            languageId: "go",
            line: 6,
            character: 7,
            selectedText: "sel"
        )
        XCTAssertEqual(codeActionContext.languageId, "go")
        XCTAssertEqual(codeActionContext.line, 6)
        XCTAssertEqual(codeActionContext.character, 7)
        XCTAssertEqual(codeActionContext.selectedText, "sel")
    }
}
#endif
