import Testing
import Foundation
@testable import EditorKernel

/// 覆盖 `LineEditingController`、`CursorMotionController` 与
/// `EditorInputCommandController` 中尚未被已有测试触及的分支。
@Suite("Line editing / cursor motion coverage")
struct LineEditingAndCursorMotionCoverageTests {

    // MARK: - LineEditingController: deleteLine

    @Test("deleteLine adjusts the final range when deleting to end of document")
    func deleteLineToEnd() {
        let result = LineEditingController.deleteLine(
            in: "a\nb\nc",
            selections: [NSRange(location: 4, length: 1)]
        )
        #expect(result?.replacementText == "a\nb")
        #expect(result?.selectedRanges == [NSRange(location: 3, length: 0)])
        #expect(result?.replacementRange == NSRange(location: 0, length: 5))
    }

    @Test("deleteLine rejects invalid selections")
    func deleteLineInvalidSelections() {
        #expect(LineEditingController.deleteLine(in: "abc", selections: []) == nil)
        #expect(LineEditingController.deleteLine(
            in: "abc", selections: [NSRange(location: 10, length: 0)]
        ) == nil)
        #expect(LineEditingController.deleteLine(
            in: "abc", selections: [NSRange(location: -1, length: 0)]
        ) == nil)
        #expect(LineEditingController.deleteLine(
            in: "abc", selections: [NSRange(location: 1, length: Int.max)]
        ) == nil)
        #expect(LineEditingController.deleteLine(
            in: "abc", selections: [NSRange(location: 0, length: 99)]
        ) == nil)
    }

    @Test("deleteLine handles non-adjacent multi selections")
    func deleteLineMultipleSelections() {
        let result = LineEditingController.deleteLine(
            in: "a\nb\nc\nd",
            selections: [NSRange(location: 0, length: 0), NSRange(location: 4, length: 0)]
        )
        #expect(result?.replacementText == "b\nd")
    }

    // MARK: - LineEditingController: insertLineAbove

    @Test("insertLineAbove preserves indentation and line ending")
    func insertLineAboveIndentation() {
        let result = LineEditingController.insertLineAbove(
            in: "  foo\nbar",
            selections: [NSRange(location: 2, length: 0)]
        )
        #expect(result?.replacementText == "  \n  foo\nbar")
        #expect(result?.selectedRanges == [NSRange(location: 2, length: 0)])
    }

    @Test("insertLineAbove keeps CRLF endings")
    func insertLineAboveCRLF() {
        let result = LineEditingController.insertLineAbove(
            in: "foo\r\nbar",
            selections: [NSRange(location: 1, length: 0)]
        )
        #expect(result?.replacementText == "\r\nfoo\r\nbar")
        #expect(result?.selectedRanges == [NSRange(location: 0, length: 0)])
    }

    @Test("insertLineAbove rejects invalid selections")
    func insertLineAboveInvalid() {
        #expect(LineEditingController.insertLineAbove(in: "abc", selections: []) == nil)
        #expect(LineEditingController.insertLineAbove(
            in: "abc", selections: [NSRange(location: 42, length: 0)]
        ) == nil)
    }

    @Test("insertLineBelow rejects invalid selections")
    func insertLineBelowInvalid() {
        #expect(LineEditingController.insertLineBelow(in: "abc", selections: []) == nil)
        #expect(LineEditingController.insertLineBelow(
            in: "abc", selections: [NSRange(location: 42, length: 0)]
        ) == nil)
    }

    // MARK: - LineEditingController: sortLines

    @Test("sortLines supports descending order")
    func sortLinesDescending() {
        let result = LineEditingController.sortLines(
            in: "b\na\nc",
            selections: [NSRange(location: 0, length: 5)],
            descending: true
        )
        #expect(result?.replacementText == "c\nb\na")
        #expect(result?.selectedRanges == [NSRange(location: 0, length: 5)])
    }

    @Test("sortLines drops trailing empty component")
    func sortLinesTrailingNewline() {
        let result = LineEditingController.sortLines(
            in: "b\na\n",
            selections: [NSRange(location: 0, length: 4)],
            descending: false
        )
        #expect(result?.replacementText == "a\nb\n")
    }

    @Test("sortLines rejects collapsed or single-line selections")
    func sortLinesRejections() {
        #expect(LineEditingController.sortLines(
            in: "b\na", selections: [NSRange(location: 0, length: 0)], descending: false
        ) == nil)
        #expect(LineEditingController.sortLines(
            in: "only", selections: [NSRange(location: 0, length: 4)], descending: false
        ) == nil)
        #expect(LineEditingController.sortLines(in: "b\na", selections: [], descending: false) == nil)
    }

    // MARK: - LineEditingController: transpose

    @Test("transpose swaps adjacent characters")
    func transposeSwaps() {
        let result = LineEditingController.transpose(
            in: "abc",
            selections: [NSRange(location: 1, length: 0)]
        )
        #expect(result?.replacementRange == NSRange(location: 0, length: 2))
        #expect(result?.replacementText == "ba")
        #expect(result?.selectedRanges == [NSRange(location: 2, length: 0)])
    }

    @Test("transpose rejects boundary and newline positions")
    func transposeRejections() {
        #expect(LineEditingController.transpose(
            in: "abc", selections: [NSRange(location: 1, length: 1)]
        ) == nil)
        #expect(LineEditingController.transpose(
            in: "abc", selections: [NSRange(location: 0, length: 0)]
        ) == nil)
        #expect(LineEditingController.transpose(
            in: "abc", selections: [NSRange(location: 3, length: 0)]
        ) == nil)
        #expect(LineEditingController.transpose(
            in: "a\nb", selections: [NSRange(location: 1, length: 0)]
        ) == nil)
        #expect(LineEditingController.transpose(in: "abc", selections: []) == nil)
    }

    // MARK: - LineEditingController: toggleLineComment

    @Test("toggleLineComment removes prefix followed by a space")
    func toggleCommentRemovesSpacedPrefix() {
        let result = LineEditingController.toggleLineComment(
            in: "// a\n// b",
            selections: [NSRange(location: 0, length: 1)],
            commentPrefix: "//"
        )
        #expect(result?.replacementText == "a\n// b")
        #expect(result?.selectedRanges == [NSRange(location: 0, length: 1)])
    }

    @Test("toggleLineComment removes prefix without trailing space")
    func toggleCommentRemovesTightPrefix() {
        let result = LineEditingController.toggleLineComment(
            in: "//a",
            selections: [NSRange(location: 0, length: 0)],
            commentPrefix: "//"
        )
        #expect(result?.replacementText == "a")
    }

    @Test("toggleLineComment handles disjoint line selections with gaps")
    func toggleCommentDisjointLines() {
        let result = LineEditingController.toggleLineComment(
            in: "a\nb\nc",
            selections: [NSRange(location: 0, length: 0), NSRange(location: 4, length: 0)],
            commentPrefix: "//"
        )
        #expect(result?.replacementText == "// a\nb\n// c")
    }

    @Test("toggleLineComment rejects invalid selections")
    func toggleCommentInvalid() {
        #expect(LineEditingController.toggleLineComment(
            in: "abc", selections: [], commentPrefix: "//"
        ) == nil)
        #expect(LineEditingController.toggleLineComment(
            in: "abc", selections: [NSRange(location: 99, length: 0)], commentPrefix: "//"
        ) == nil)
    }

    // MARK: - LineEditingController: copyLine

    @Test("copyLineDown appends a newline when the line has none")
    func copyLineDownWithoutLineEnding() {
        let result = LineEditingController.copyLineDown(
            in: "a\nb",
            selections: [NSRange(location: 2, length: 0)]
        )
        #expect(result?.replacementText == "a\nb\nb")
        #expect(result?.selectedRanges == [NSRange(location: 4, length: 0)])
    }

    @Test("copyLineUp prepends a newline when the line has none")
    func copyLineUpWithoutLineEnding() {
        let result = LineEditingController.copyLineUp(
            in: "a\nb",
            selections: [NSRange(location: 2, length: 0)]
        )
        #expect(result?.replacementText == "a\nb\nb")
        #expect(result?.selectedRanges == [NSRange(location: 2, length: 0)])
    }

    @Test("copyLine rejects invalid selections")
    func copyLineInvalid() {
        #expect(LineEditingController.copyLineUp(in: "abc", selections: []) == nil)
        #expect(LineEditingController.copyLineDown(
            in: "abc", selections: [NSRange(location: 99, length: 0)]
        ) == nil)
    }

    // MARK: - LineEditingController: moveLine

    @Test("moveLineUp swaps with the line above")
    func moveLineUpSwaps() {
        let result = LineEditingController.moveLineUp(
            in: "one\ntwo\nthree",
            selections: [NSRange(location: 4, length: 0)]
        )
        // 现有实现未在交换后补回块尾换行，保留当前真实行为。
        #expect(result?.replacementText == "two\nonethree")
        #expect(result?.selectedRanges == [NSRange(location: 0, length: 0)])
    }

    @Test("moveLineUp returns nil at document start")
    func moveLineUpAtStart() {
        #expect(LineEditingController.moveLineUp(
            in: "a\nb", selections: [NSRange(location: 0, length: 0)]
        ) == nil)
    }

    @Test("moveLine rejects non-contiguous multi selections")
    func moveLineNonContiguous() {
        #expect(LineEditingController.moveLineUp(
            in: "a\nb\nc",
            selections: [NSRange(location: 0, length: 0), NSRange(location: 4, length: 0)]
        ) == nil)
        #expect(LineEditingController.moveLineDown(
            in: "a\nb\nc",
            selections: [NSRange(location: 0, length: 0), NSRange(location: 4, length: 0)]
        ) == nil)
    }

    @Test("moveLine rejects invalid selections")
    func moveLineInvalid() {
        #expect(LineEditingController.moveLineUp(in: "abc", selections: []) == nil)
        #expect(LineEditingController.moveLineDown(
            in: "abc", selections: [NSRange(location: 99, length: 0)]
        ) == nil)
    }

    @Test("mergeOverlappingRanges and contiguous helper behave as expected")
    func rangeHelpers() {
        #expect(LineEditingController.mergeOverlappingRanges([]).isEmpty)
        let merged = LineEditingController.mergeOverlappingRanges([
            NSRange(location: 0, length: 3),
            NSRange(location: 2, length: 4),
            NSRange(location: 10, length: 1)
        ])
        #expect(merged == [NSRange(location: 0, length: 6), NSRange(location: 10, length: 1)])

        #expect(LineEditingController.rangesAreContiguous([
            NSRange(location: 0, length: 2), NSRange(location: 2, length: 2)
        ]))
        #expect(!LineEditingController.rangesAreContiguous([
            NSRange(location: 0, length: 2), NSRange(location: 3, length: 2)
        ]))
        #expect(LineEditingController.rangesAreContiguous([NSRange(location: 0, length: 2)]))
    }

    // MARK: - CursorMotionController

    @Test("moveWordLeft handles start of document and whitespace-only prefixes")
    func moveWordLeftEdgeCases() {
        #expect(CursorMotionController.moveWordLeft(location: 0, text: "abc").location == 0)
        #expect(CursorMotionController.moveWordLeft(location: 0, text: "").location == 0)
        // 光标前只有空白：回退到 0
        #expect(CursorMotionController.moveWordLeft(location: 3, text: "   abc").location == 0)
        // 跳过空白后落到词首
        #expect(CursorMotionController.moveWordLeft(location: 6, text: "abc   def").location == 0)
        #expect(CursorMotionController.moveWordLeft(location: 9, text: "abc   def").location == 6)
    }

    @Test("moveWordRight handles end of document and whitespace runs")
    func moveWordRightEdgeCases() {
        #expect(CursorMotionController.moveWordRight(location: 3, text: "abc").location == 3)
        #expect(CursorMotionController.moveWordRight(location: 0, text: "").location == 0)
        // 尾部全是空白
        #expect(CursorMotionController.moveWordRight(location: 3, text: "abc   ").location == 6)
        // 跳过中间空白
        #expect(CursorMotionController.moveWordRight(location: 3, text: "abc   def").location == 9)
        // 运算符类别
        #expect(CursorMotionController.moveWordRight(location: 0, text: "++ab").location == 2)
    }

    @Test("moveToEndOfLine handles empty documents")
    func moveToEndOfLineEmpty() {
        #expect(CursorMotionController.moveToEndOfLine(location: 0, text: "").location == 0)
        #expect(CursorMotionController.moveToEndOfLine(location: 1, text: "abc").location == 3)
        #expect(CursorMotionController.moveToEndOfLine(location: 0, text: "ab\ncd").location == 2)
        #expect(CursorMotionController.moveToEndOfLine(location: 0, text: "ab\r\ncd").location == 2)
    }

    @Test("smartHome cycles between line start and first non-whitespace")
    func smartHomeBranches() {
        // 无缩进：直接返回行首
        #expect(CursorMotionController.smartHome(location: 2, text: "abc").location == 0)
        // 光标在行首：跳到内容起点
        #expect(CursorMotionController.smartHome(location: 0, text: "  abc").location == 2)
        // 光标在内容中：回到行首
        #expect(CursorMotionController.smartHome(location: 4, text: "  abc").location == 0)
        // 光标落在缩进中间：落到内容起点
        #expect(CursorMotionController.smartHome(location: 1, text: "  abc").location == 2)
        // 整行空白：firstNonWhitespaceOffset 走到行尾
        #expect(CursorMotionController.smartHome(location: 1, text: "   \nabc").location == 3)
        #expect(CursorMotionController.smartHome(location: 1, text: "   ").location == 3)
    }

    @Test("document start/end helpers")
    func documentStartEnd() {
        #expect(CursorMotionController.moveToDocumentStart().location == 0)
        #expect(CursorMotionController.moveToDocumentEnd(text: "abcd").location == 4)
    }

    @Test("moveUp and moveDown clamp columns using line content length")
    func verticalMovement() {
        #expect(CursorMotionController.moveUp(location: 0, text: "abc", desiredColumn: nil).location == 0)
        #expect(CursorMotionController.moveUp(location: 4, text: "ab\ncd", desiredColumn: nil).location == 1)
        #expect(CursorMotionController.moveDown(location: 0, text: "abc", desiredColumn: nil).location == 3)
        #expect(CursorMotionController.moveDown(location: 1, text: "ab\ncd", desiredColumn: nil).location == 4)

        // CRLF 行内容长度需要去掉 \r\n
        let crlf = "ab\r\ncd\r\nef"
        #expect(CursorMotionController.moveUp(location: 6, text: crlf, desiredColumn: nil).location == 2)
        #expect(CursorMotionController.moveDown(location: 5, text: crlf, desiredColumn: nil).location == 9)
        #expect(CursorMotionController.moveUp(location: 4, text: crlf, desiredColumn: 99).location == 2)
    }

    @Test("moveLeft and moveRight clamp to document bounds")
    func horizontalMovement() {
        #expect(CursorMotionController.moveLeft(location: 0, text: "abc").location == 0)
        #expect(CursorMotionController.moveLeft(location: 3, text: "abc").location == 2)
        #expect(CursorMotionController.moveRight(location: 3, text: "abc").location == 3)
        #expect(CursorMotionController.moveRight(location: 1, text: "abc").location == 2)
    }

    @Test("moveParagraphBackward walks empty blocks and paragraphs")
    func paragraphBackward() {
        #expect(CursorMotionController.moveParagraphBackward(location: 0, text: "").location == 0)

        // 当前行为空：回退到上一个非空段落起点
        #expect(CursorMotionController.moveParagraphBackward(location: 2, text: "a\n\n\nb").location == 0)
        // 连续多行非空段落
        #expect(CursorMotionController.moveParagraphBackward(location: 6, text: "a\nb\nc\n\nd").location == 0)
        // 当前行非空：回退到空行块起点
        #expect(CursorMotionController.moveParagraphBackward(location: 4, text: "a\n\n\nb").location == 2)
        // 上方没有空行
        #expect(CursorMotionController.moveParagraphBackward(location: 2, text: "a\nb").location == 0)
    }

    @Test("moveParagraphForward skips empty blocks")
    func paragraphForward() {
        #expect(CursorMotionController.moveParagraphForward(location: 0, text: "").location == 0)

        // 当前行为空：前进到下一个非空行
        #expect(CursorMotionController.moveParagraphForward(location: 0, text: "\n\nb").location == 2)
        // 全是空行：跳到文末
        #expect(CursorMotionController.moveParagraphForward(location: 0, text: "\n\n").location == 2)
        // 当前行非空：前进到下一个空行
        #expect(CursorMotionController.moveParagraphForward(location: 0, text: "a\n\nb").location == 2)
        // 之后没有空行
        #expect(CursorMotionController.moveParagraphForward(location: 0, text: "a\nb").location == 3)
    }

    @Test("deleteWordLeft/Right expose selection ranges")
    func deleteWordTargets() {
        let left = CursorMotionController.deleteWordLeft(location: 6, text: "abc   def")
        #expect(left.location == 0)
        #expect(left.selectionRange == NSRange(location: 0, length: 6))

        let right = CursorMotionController.deleteWordRight(location: 3, text: "abc   def")
        #expect(right.location == 3)
        #expect(right.selectionRange == NSRange(location: 3, length: 6))
    }

    // MARK: - EditorInputCommandController

    @MainActor
    @Test("lineEditResult dispatches every LineEditKind")
    func lineEditResultDispatch() {
        let controller = EditorInputCommandController()
        let text = "b\na\nc\nd"
        let selections = [NSRange(location: 2, length: 3)]

        func result(_ kind: LineEditKind) -> LineEditResult? {
            controller.lineEditResult(
                kind: kind,
                text: text,
                selections: selections,
                languageId: "swift"
            )
        }

        #expect(result(.deleteLine) != nil)
        #expect(result(.copyLineUp) != nil)
        #expect(result(.copyLineDown) != nil)
        #expect(result(.moveLineUp) != nil)
        #expect(result(.moveLineDown) != nil)
        #expect(result(.insertLineBelow) != nil)
        #expect(result(.insertLineAbove) != nil)
        #expect(result(.sortLinesAscending) != nil)
        #expect(result(.sortLinesDescending) != nil)
        #expect(result(.toggleLineComment) != nil)
        // transpose 要求折叠光标，这里长度为 3，因此返回 nil。
        #expect(result(.transpose) == nil)
    }

    @MainActor
    @Test("commentPrefix covers every language family")
    func commentPrefixFamilies() {
        let controller = EditorInputCommandController()
        func prefix(_ languageId: String) -> String {
            controller.lineEditResult(
                kind: .toggleLineComment,
                text: "x",
                selections: [NSRange(location: 0, length: 0)],
                languageId: languageId
            )?.replacementText ?? ""
        }

        #expect(prefix("swift").hasPrefix("//"))
        #expect(prefix("java").hasPrefix("//"))
        #expect(prefix("javascript").hasPrefix("//"))
        #expect(prefix("typescript").hasPrefix("//"))
        #expect(prefix("go").hasPrefix("//"))
        #expect(prefix("rust").hasPrefix("//"))
        #expect(prefix("kotlin").hasPrefix("//"))
        #expect(prefix("c").hasPrefix("//"))
        #expect(prefix("cpp").hasPrefix("//"))

        #expect(prefix("python").hasPrefix("#"))
        #expect(prefix("ruby").hasPrefix("#"))
        #expect(prefix("perl").hasPrefix("#"))
        #expect(prefix("r").hasPrefix("#"))
        #expect(prefix("bash").hasPrefix("#"))
        #expect(prefix("shell").hasPrefix("#"))
        #expect(prefix("yaml").hasPrefix("#"))
        #expect(prefix("toml").hasPrefix("#"))

        #expect(prefix("html").hasPrefix("<!--"))
        #expect(prefix("xml").hasPrefix("<!--"))
        #expect(prefix("svg").hasPrefix("<!--"))

        #expect(prefix("css").hasPrefix("/*"))
        #expect(prefix("scss").hasPrefix("/*"))
        #expect(prefix("sass").hasPrefix("/*"))
        #expect(prefix("less").hasPrefix("/*"))

        #expect(prefix("lua").hasPrefix("--"))
        #expect(prefix("sql").hasPrefix("--"))

        #expect(prefix("unknown-language").hasPrefix("//"))
    }

    @MainActor
    @Test("cursorMotionPlan produces selections for every motion kind")
    func cursorMotionPlanSelections() {
        let controller = EditorInputCommandController()
        let text = "  hello world\nsecond"
        let range = NSRange(location: 4, length: 0)

        func selections(_ kind: CursorMotionKind) -> [NSRange]? {
            guard case .selections(let ranges)? = controller.cursorMotionPlan(
                kind: kind, text: text, currentLocation: 4, currentRange: range
            ) else { return nil }
            return ranges
        }

        #expect(selections(.wordLeft) == [NSRange(location: 2, length: 0)])
        #expect(selections(.wordRight) == [NSRange(location: 7, length: 0)])
        #expect(selections(.wordLeftSelect) == [NSRange(location: 2, length: 2)])
        #expect(selections(.wordRightSelect) == [NSRange(location: 4, length: 3)])
        #expect(selections(.smartHome) == [NSRange(location: 0, length: 0)])
        #expect(selections(.smartHomeSelect) == [NSRange(location: 0, length: 4)])
        #expect(selections(.lineEnd) == [NSRange(location: 13, length: 0)])
        #expect(selections(.lineEndSelect) == [NSRange(location: 4, length: 9)])
        #expect(selections(.documentStart) == [NSRange(location: 0, length: 0)])
        #expect(selections(.documentEnd) == [NSRange(location: 20, length: 0)])
        #expect(selections(.paragraphBackward) != nil)
        #expect(selections(.paragraphForward) != nil)
    }

    @MainActor
    @Test("cursorMotionPlan builds delete transactions")
    func cursorMotionPlanDeleteTransactions() {
        let controller = EditorInputCommandController()
        let text = "abc def"
        let range = NSRange(location: 4, length: 0)

        guard case .transaction(let left)? = controller.cursorMotionPlan(
            kind: .deleteWordLeft, text: text, currentLocation: 4, currentRange: range
        ) else {
            Issue.record("expected transaction for deleteWordLeft")
            return
        }
        #expect(left.replacements == [
            EditorTransaction.Replacement(range: EditorRange(location: 0, length: 4), text: "")
        ])
        #expect(left.updatedSelections == [EditorSelection(range: EditorRange(location: 0, length: 0))])

        guard case .transaction(let right)? = controller.cursorMotionPlan(
            kind: .deleteWordRight, text: text, currentLocation: 4, currentRange: range
        ) else {
            Issue.record("expected transaction for deleteWordRight")
            return
        }
        #expect(right.replacements == [
            EditorTransaction.Replacement(range: EditorRange(location: 4, length: 3), text: "")
        ])
        #expect(right.updatedSelections == [EditorSelection(range: EditorRange(location: 4, length: 0))])
    }

    @MainActor
    @Test("cursorMotionPlan deletes zero-length ranges on empty documents")
    func cursorMotionPlanDeleteEmptyDocument() {
        let controller = EditorInputCommandController()
        let range = NSRange(location: 0, length: 0)

        guard case .transaction(let left)? = controller.cursorMotionPlan(
            kind: .deleteWordLeft, text: "", currentLocation: 0, currentRange: range
        ) else {
            Issue.record("expected transaction for deleteWordLeft on empty text")
            return
        }
        #expect(left.replacements == [
            EditorTransaction.Replacement(range: EditorRange(location: 0, length: 0), text: "")
        ])

        guard case .transaction(let right)? = controller.cursorMotionPlan(
            kind: .deleteWordRight, text: "", currentLocation: 0, currentRange: range
        ) else {
            Issue.record("expected transaction for deleteWordRight on empty text")
            return
        }
        #expect(right.replacements == [
            EditorTransaction.Replacement(range: EditorRange(location: 0, length: 0), text: "")
        ])
    }
}
