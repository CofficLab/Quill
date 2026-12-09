import Testing
import Foundation
@testable import EditorKernel

/// 覆盖 `BracketAndIndent.swift` 中尚未触及的分支。
@Suite("Bracket and indent coverage")
struct BracketAndIndentBranchCoverageTests {

    // MARK: - BracketPair / BracketPairsConfig

    @Test("BracketPair recognises open and close characters")
    func bracketPairMatching() {
        let pair = BracketPair(open: "(", close: ")")
        #expect(pair.matchesOpen("("))
        #expect(!pair.matchesOpen(")"))
        #expect(pair.matchesClose(")"))
        #expect(!pair.matchesClose("("))
    }

    @Test("defaultForLanguage covers css family and bracket predicates")
    func defaultConfigs() {
        for languageId in ["css", "scss", "sass", "less"] {
            let config = BracketPairsConfig.defaultForLanguage(languageId)
            #expect(config.pairs.contains { $0.open == "\"" })
            #expect(config.autoClosingPairs.contains { $0.open == "'" })
        }

        let swiftConfig = BracketPairsConfig.defaultForLanguage("swift")
        #expect(swiftConfig.isOpenBracket("{"))
        #expect(!swiftConfig.isOpenBracket("}"))
        #expect(swiftConfig.isCloseBracket("}"))
        #expect(!swiftConfig.isCloseBracket("{"))
        #expect(swiftConfig.matchingClose(for: "[") == "]")
        #expect(swiftConfig.matchingOpen(for: "]") == "[")
        #expect(swiftConfig.matchingClose(for: "x") == nil)
        #expect(swiftConfig.matchingOpen(for: "x") == nil)
    }

    // MARK: - findMatchingBracket

    @Test("findMatchingBracket handles nesting and unmatched brackets")
    func findMatchingBracketBranches() {
        let config = BracketPairsConfig.defaultForLanguage("swift")

        // 嵌套：depth 递增
        let nested = BracketMatcher.findMatchingBracket(in: "((a))", at: 1, config: config)
        #expect(nested?.openPosition == 0)
        #expect(nested?.closePosition == 4)

        // 向后找不到匹配
        #expect(BracketMatcher.findMatchingBracket(in: "(abc", at: 1, config: config) == nil)

        // 向前扫描时遇到多余的右括号
        #expect(BracketMatcher.findMatchingBracket(in: "))(", at: 2, config: config) == nil)

        // 光标越界
        #expect(BracketMatcher.findMatchingBracket(in: "()", at: 99, config: config) == nil)
        #expect(BracketMatcher.findMatchingBracket(in: "()", at: -1, config: config) == nil)
    }

    // MARK: - shouldAutoClose contexts

    @Test("shouldAutoClose honours string and comment contexts")
    func autoCloseContexts() {
        let quoteConfig = BracketPairsConfig(
            pairs: [BracketPair(open: "\"", close: "\"")],
            autoClosingPairs: [AutoClosingPair(open: "\"", close: "\"", notIn: [.string])]
        )
        // 转义符会把 backslashCount 置为奇数，从而跳过引号计数
        #expect(BracketMatcher.shouldAutoClose(
            in: "a\\b\"", at: 4, typedChar: "\"", config: quoteConfig
        ) == nil)
        #expect(BracketMatcher.shouldAutoClose(
            in: "ab", at: 2, typedChar: "\"", config: quoteConfig
        ) == "\"")

        let commentConfig = BracketPairsConfig(
            pairs: [BracketPair(open: "(", close: ")")],
            autoClosingPairs: [AutoClosingPair(open: "(", close: ")", notIn: [.comment])]
        )
        #expect(BracketMatcher.shouldAutoClose(
            in: "// foo(", at: 7, typedChar: "(", config: commentConfig
        ) == nil)
        #expect(BracketMatcher.shouldAutoClose(
            in: "foo(", at: 4, typedChar: "(", config: commentConfig
        ) == ")")

        // 未配置的字符
        #expect(BracketMatcher.shouldAutoClose(
            in: "abc", at: 3, typedChar: "x", config: commentConfig
        ) == nil)
    }

    // MARK: - autoClosingEdit

    @Test("autoClosingEdit surrounds selections using a close bracket")
    func autoSurroundWithCloseBracket() {
        let config = BracketPairsConfig.defaultForLanguage("swift")
        let edit = BracketMatcher.autoClosingEdit(
            in: "abc",
            selection: NSRange(location: 0, length: 3),
            typedChar: ")",
            config: config
        )
        #expect(edit?.replacementText == "(abc)")
        #expect(edit?.selectedRange == NSRange(location: 5, length: 0))
    }

    @Test("autoClosingEdit rejects invalid selections")
    func autoClosingEditInvalid() {
        let config = BracketPairsConfig.defaultForLanguage("swift")
        #expect(BracketMatcher.autoClosingEdit(
            in: "abc", selection: NSRange(location: NSNotFound, length: 0), typedChar: "(", config: config
        ) == nil)
        #expect(BracketMatcher.autoClosingEdit(
            in: "abc", selection: NSRange(location: 0, length: 99), typedChar: "(", config: config
        ) == nil)
        #expect(BracketMatcher.autoClosingEdit(
            in: "abc", selection: NSRange(location: 0, length: 0), typedChar: "x", config: config
        ) == nil)
    }

    @Test("shouldAutoSurround accepts both open and close characters")
    func shouldAutoSurround() {
        let config = BracketPairsConfig.defaultForLanguage("swift")
        #expect(BracketMatcher.shouldAutoSurround(typedChar: "{", config: config))
        #expect(BracketMatcher.shouldAutoSurround(typedChar: "}", config: config))
        #expect(!BracketMatcher.shouldAutoSurround(typedChar: "x", config: config))
    }

    // MARK: - SmartIndentHandler

    @Test("handleTab / handleBacktab reject out-of-range selections")
    func indentInvalidRanges() {
        #expect(SmartIndentHandler.handleTab(
            in: "abc", selection: NSRange(location: NSNotFound, length: 0), tabSize: 4, useSpaces: true
        ) == nil)
        #expect(SmartIndentHandler.handleTab(
            in: "abc", selection: NSRange(location: 0, length: 99), tabSize: 4, useSpaces: true
        ) == nil)
        #expect(SmartIndentHandler.handleBacktab(
            in: "abc", selection: NSRange(location: NSNotFound, length: 0), tabSize: 4, useSpaces: true
        ) == nil)
        #expect(SmartIndentHandler.handleBacktab(
            in: "abc", selection: NSRange(location: 0, length: 99), tabSize: 4, useSpaces: true
        ) == nil)
    }

    @Test("handleBacktab removes tabs and clamps leading spaces")
    func backtabTabIndentation() {
        let tabs = SmartIndentHandler.handleBacktab(
            in: "\tone\n\ttwo",
            selection: NSRange(location: 0, length: 9),
            tabSize: 4,
            useSpaces: false
        )
        #expect(tabs?.replacementText == "one\ntwo")

        // useSpaces == false 但行首是空格：最多移除一个 indentUnit 的宽度
        let spaces = SmartIndentHandler.handleBacktab(
            in: "  one",
            selection: NSRange(location: 0, length: 5),
            tabSize: 4,
            useSpaces: false
        )
        #expect(spaces?.replacementText == " one")

        // 没有可移除的缩进
        #expect(SmartIndentHandler.handleBacktab(
            in: "one", selection: NSRange(location: 0, length: 3), tabSize: 4, useSpaces: true
        ) == nil)
    }

    @Test("handleTab indents every affected line")
    func tabIndentsLines() {
        let result = SmartIndentHandler.handleTab(
            in: "one\ntwo",
            selection: NSRange(location: 0, length: 7),
            tabSize: 2,
            useSpaces: true
        )
        #expect(result?.replacementText == "  one\n  two")
        #expect(result?.selectedRange == NSRange(location: 0, length: 11))
    }

    @Test("handleTab(at:) and handleEnter fall back to defaults")
    func tabAndEnterDefaults() {
        let plain = SmartIndentHandler.handleTab(
            at: 0, hasSelection: false, selectionStart: 0, selectionEnd: 0, tabSize: 4, useSpaces: true
        )
        #expect(plain.textToInsert == "    ")
        #expect(plain.cursorOffset == 4)

        let tabIndent = SmartIndentHandler.handleTab(
            at: 0, hasSelection: false, selectionStart: 0, selectionEnd: 0, tabSize: 4, useSpaces: false
        )
        #expect(tabIndent.textToInsert == "\t")

        // 最小缩进宽度为 1
        let minimal = SmartIndentHandler.handleTab(
            at: 0, hasSelection: false, selectionStart: 0, selectionEnd: 0, tabSize: 0, useSpaces: true
        )
        #expect(minimal.textToInsert == " ")

        // 无括号上下文
        let enter = SmartIndentHandler.handleEnter(in: "abc", at: 1, tabSize: 2, useSpaces: true)
        #expect(enter.textToInsert == "\n")
        #expect(enter.cursorOffset == 1)

        // CRLF
        let crlf = SmartIndentHandler.handleEnter(in: "a\r\nb", at: 1, tabSize: 2, useSpaces: true)
        #expect(crlf.textToInsert == "\r\n")
    }
}
