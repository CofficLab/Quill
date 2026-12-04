import Testing
import Foundation
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖语法解析 / 搜索 / 查找替换 / 编辑原语等剩余未覆盖分支。
@Suite("Syntax, search, find-replace and editing primitives coverage")
struct SyntaxSearchAndEditingCoverageTests {

    // MARK: - PackageManifestSyntax

    @Test("依赖版本要求摘要覆盖全部 kind")
    func packageManifestRequirementSummaries() {
        let cases: [(PackageManifestSyntax.DependencyRequirement.Kind, String, String)] = [
            (.from, "1.0.0", "Version requirement: `from 1.0.0`"),
            (.exact, "1.2.3", "Version requirement: `exact 1.2.3`"),
            (.upToNextMajor, "1.0.0", "Version requirement: `upToNextMajor(from: 1.0.0)`"),
            (.upToNextMinor, "1.0.0", "Version requirement: `upToNextMinor(from: 1.0.0)`"),
            (.branch, "main", "Version requirement: `branch(main)`"),
            (.revision, "abc123", "Version requirement: `revision(abc123)`"),
            (.path, "../local", "Local package path: `../local`")
        ]

        for (kind, value, expected) in cases {
            let requirement = PackageManifestSyntax.DependencyRequirement(
                kind: kind,
                value: value,
                range: NSRange(location: 0, length: 1)
            )
            #expect(requirement.summary == expected)
        }
    }

    @Test("hover markdown 覆盖有/无版本要求与失败分支")
    func packageManifestHoverBranches() {
        let withRequirement = #".package(url: "https://example.com/a.git", from: "1.0.0")"#
        let markdown = PackageManifestSyntax.hoverMarkdown(line: 0, character: 20, in: withRequirement)
        #expect(markdown?.contains("### Swift Package Dependency") == true)
        #expect(markdown?.contains("- Repository: `a`") == true)
        #expect(markdown?.contains("Version requirement: `from 1.0.0`") == true)

        let withoutRequirement = #".package(url: "https://example.com/b.git")"#
        let markdownWithout = PackageManifestSyntax.hoverMarkdown(line: 0, character: 20, in: withoutRequirement)
        #expect(markdownWithout?.contains("- Version requirement: not explicitly declared") == true)

        // 行/列指向内容末尾：utf16Offset 走循环之外的收尾分支，dependency 找不到。
        let atEnd = PackageManifestSyntax.hoverMarkdown(
            line: 0,
            character: withoutRequirement.utf16.count,
            in: withoutRequirement
        )
        #expect(atEnd == nil)

        // 行号越界
        #expect(PackageManifestSyntax.hoverMarkdown(line: 5, character: 0, in: withoutRequirement) == nil)
        // 负数参数
        #expect(PackageManifestSyntax.hoverMarkdown(line: -1, character: 0, in: withoutRequirement) == nil)
        #expect(PackageManifestSyntax.hoverMarkdown(line: 0, character: -1, in: withoutRequirement) == nil)
        // 文本中不存在 .package(
        #expect(PackageManifestSyntax.hoverMarkdown(line: 0, character: 0, in: "let x = 1") == nil)
    }

    @Test("调用扫描覆盖转义、反斜杠、括号不配对与缺少 url 的分支")
    func packageManifestInvocationScanning() {
        // 字符串内的转义引号 + 字符串外的反斜杠
        let escaped = #".package(url: "a\"b", \ from: "1.0.0")"#
        let escapedDependency = PackageManifestSyntax.dependency(at: 16, in: escaped)
        #expect(escapedDependency?.invocationRange.length == escaped.utf16.count)
        #expect(escapedDependency?.requirement?.kind == .from)
        #expect(escapedDependency?.requirement?.value == "1.0.0")

        // 括号不配对 → balancedInvocationRange 返回 nil
        let unbalanced = #".package(url: "https://example.com/a.git""#
        #expect(PackageManifestSyntax.dependency(at: 0, in: unbalanced) == nil)

        // 调用里没有 url: → dependency(in:invocationRange:) 返回 nil
        let noURL = #".package(path: "../local")"#
        #expect(PackageManifestSyntax.dependency(at: 12, in: noURL) == nil)

        // offset 不在任何调用内
        let plain = "let x = 1\n"
        #expect(PackageManifestSyntax.dependency(at: 0, in: plain) == nil)

        // dependencyLink 映射
        let withRequirement = #".package(url: "https://example.com/a.git", from: "1.0.0")"#
        let link = PackageManifestSyntax.dependencyLink(at: 16, in: withRequirement)
        #expect(link?.rawURL == "https://example.com/a.git")
        #expect(link?.range.location == 15)
        #expect(PackageManifestSyntax.dependencyLink(at: 0, in: plain) == nil)
    }

    // MARK: - XCConfigSyntaxCore

    @Test("include 指令定位与被包含文件解析")
    func xcConfigIncludeResolution() throws {
        let content = "#include \"other.xcconfig\"\nKEY = value\n"

        // 不在任何 include 上
        #expect(XCConfigSyntaxCore.includeDirective(at: 40, in: content) == nil)

        let directive = try #require(XCConfigSyntaxCore.includeDirective(at: 12, in: content))
        #expect(directive.path == "other.xcconfig")

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("quill-xcconfig-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let currentFile = root.appendingPathComponent("base.xcconfig")
        try "".write(to: currentFile, atomically: true, encoding: .utf8)

        // 目标文件不存在
        #expect(XCConfigSyntaxCore.resolveIncludedFileURL(for: directive, currentFileURL: currentFile) == nil)

        // 目标文件存在
        let included = root.appendingPathComponent("other.xcconfig")
        try "A = 1\n".write(to: included, atomically: true, encoding: .utf8)
        let resolved = XCConfigSyntaxCore.resolveIncludedFileURL(for: directive, currentFileURL: currentFile)
        #expect(resolved?.lastPathComponent == "other.xcconfig")
    }

    // MARK: - Workspace search

    @Test("工作区搜索进程失败时抛出错误")
    @MainActor
    func workspaceSearchProcessFailure() async {
        let controller = EditorWorkspaceSearchController()
        let missingPath = NSTemporaryDirectory() + "quill-missing-\(UUID().uuidString)"

        await #expect(throws: (any Error).self) {
            try await controller.search(query: "needle", projectRootPath: missingPath)
        }

        #expect(WorkspaceSearchError.processFailed("boom").errorDescription == "boom")
    }

    @Test("工作区搜索结果模型访问器")
    func workspaceSearchFileResultAccessors() {
        let result = EditorWorkspaceSearchFileResult(
            url: URL(fileURLWithPath: "/tmp/a.txt"),
            path: "a.txt",
            matches: []
        )
        #expect(result.id == "a.txt")
        #expect(result.matchCount == 0)

        let match = EditorWorkspaceSearchMatch(
            url: URL(fileURLWithPath: "/tmp/a.txt"),
            line: 1,
            column: 2,
            path: "a.txt",
            preview: "hello"
        )
        #expect(match.id == "a.txt:1:2:hello")
    }

    // MARK: - Viewport / large file policies

    @Test("viewport 特性策略覆盖 maxLine == .max")
    func viewportFeaturePolicyUnboundedMaxLine() {
        #expect(EditorViewportFeaturePolicy.isViewportFeatureEnabled(viewportRange: 0..<10, maxLine: .max))
        #expect(EditorViewportFeaturePolicy.isViewportFeatureEnabled(viewportRange: 0..<0, maxLine: 5))
        #expect(EditorViewportFeaturePolicy.isViewportFeatureEnabled(viewportRange: 0..<10, maxLine: 5))
        #expect(EditorViewportFeaturePolicy.isViewportFeatureEnabled(viewportRange: 10..<20, maxLine: 5) == false)
    }

    @Test("大文件模式折叠开关与超长行检测")
    func largeFileModeFoldingAndLongLineDetection() {
        #expect(LargeFileMode.normal.isFoldingDisabled == false)
        #expect(LargeFileMode.medium.isFoldingDisabled == false)
        #expect(LargeFileMode.large.isFoldingDisabled)
        #expect(LargeFileMode.mega.isFoldingDisabled)

        // 达到阈值的行以换行结尾 → 提前返回
        let detected = LongLineDetector.findLongestLine(in: "aaa\nbbb", limit: 3)
        #expect(detected == LongestDetectedLine(line: 0, length: 3))

        // 没有换行的超长行 → 循环外收尾
        let tailDetected = LongLineDetector.findLongestLine(in: "aaaa", limit: 3)
        #expect(tailDetected == LongestDetectedLine(line: 0, length: 4))

        #expect(LongLineDetector.findLongestLine(in: "ab", limit: 3) == nil)
    }

    // MARK: - Find / replace

    @Test("查找空文本与非法正则直接返回空结果")
    func findReplaceGuards() {
        let empty = EditorFindReplaceController.matches(
            in: "abc",
            state: EditorFindReplaceState(findText: ""),
            selections: [],
            primarySelection: nil
        )
        #expect(empty.matches.isEmpty)
        #expect(empty.selectedMatchIndex == nil)
        #expect(empty.selectedMatchRange == nil)

        let invalidRegex = EditorFindReplaceController.matches(
            in: "abc",
            state: EditorFindReplaceState(
                findText: "[",
                options: EditorFindReplaceOptions(isRegexEnabled: true)
            ),
            selections: [],
            primarySelection: nil
        )
        #expect(invalidRegex.matches.isEmpty)
        #expect(invalidRegex.selectedMatchIndex == nil)
    }

    @Test("仅在选区内查找覆盖主选区兜底、越界选区与区间合并")
    func findReplaceInSelectionScopes() {
        let text = "foo bar foo"
        let inSelection = EditorFindReplaceOptions(inSelectionOnly: true)

        // selections 为空但主选区非空 → 走主选区兜底
        let viaPrimary = EditorFindReplaceController.matches(
            in: text,
            state: EditorFindReplaceState(findText: "foo", options: inSelection),
            selections: [],
            primarySelection: EditorSelection(range: EditorRange(location: 0, length: 3))
        )
        #expect(viaPrimary.matches.count == 1)

        // 没有任何非空选区 → 回退到全文
        let fullText = EditorFindReplaceController.matches(
            in: text,
            state: EditorFindReplaceState(findText: "foo", options: inSelection),
            selections: [],
            primarySelection: nil
        )
        #expect(fullText.matches.count == 2)

        // 选区越界 → normalizedSearchScopes 丢弃
        let outOfBounds = EditorFindReplaceController.matches(
            in: text,
            state: EditorFindReplaceState(findText: "foo", options: inSelection),
            selections: [EditorSelection(range: EditorRange(location: 100, length: 2))],
            primarySelection: nil
        )
        #expect(outOfBounds.matches.isEmpty)

        // 同起点不同长度（排序第二关键字）+ 不重叠区间（合并时 append）
        let merged = EditorFindReplaceController.matches(
            in: text,
            state: EditorFindReplaceState(findText: "o", options: inSelection),
            selections: [
                EditorSelection(range: EditorRange(location: 0, length: 3)),
                EditorSelection(range: EditorRange(location: 0, length: 1)),
                EditorSelection(range: EditorRange(location: 5, length: 1))
            ],
            primarySelection: nil
        )
        #expect(merged.matches.count == 2)
    }

    @Test("保留大小写替换在混合大小写时原样返回")
    func findReplacePreservedCaseMixed() {
        let match = EditorFindMatch(range: EditorRange(location: 0, length: 2), matchedText: "aB")
        let state = EditorFindReplaceState(
            findText: "aB",
            replaceText: "xyz",
            options: EditorFindReplaceOptions(preservesCase: true)
        )
        #expect(EditorFindReplaceTransactionBuilder.previewReplacementText(for: match, state: state) == "xyz")

        let upperMatch = EditorFindMatch(range: EditorRange(location: 0, length: 2), matchedText: "AB")
        #expect(EditorFindReplaceTransactionBuilder.previewReplacementText(for: upperMatch, state: state) == "XYZ")

        let lowerMatch = EditorFindMatch(range: EditorRange(location: 0, length: 2), matchedText: "ab")
        #expect(EditorFindReplaceTransactionBuilder.previewReplacementText(for: lowerMatch, state: state) == "xyz")

        let capitalizedMatch = EditorFindMatch(range: EditorRange(location: 0, length: 2), matchedText: "Ab")
        #expect(EditorFindReplaceTransactionBuilder.previewReplacementText(for: capitalizedMatch, state: state) == "Xyz")
    }

    // MARK: - Text edit applier / buffer

    @Test("文本编辑应用器覆盖同起点排序分支")
    func textEditApplierSameStartSorting() {
        let edits = [
            TextEdit(
                range: LSPRange(
                    start: Position(line: 0, character: 0),
                    end: Position(line: 0, character: 1)
                ),
                newText: "X"
            ),
            TextEdit(
                range: LSPRange(
                    start: Position(line: 0, character: 0),
                    end: Position(line: 0, character: 3)
                ),
                newText: "YYY"
            ),
            TextEdit(
                range: LSPRange(
                    start: Position(line: 0, character: 2),
                    end: Position(line: 0, character: 3)
                ),
                newText: "Z"
            )
        ]
        // 排序为「起点降序、同起点终点降序」：(0,2)→(0,0)-(0,3)→(0,0)-(0,1)
        // "abcdef" → "abZdef" → "YYYdef" → "XYYdef"
        #expect(TextEditApplier.apply(edits: edits, to: "abcdef") == "XYYdef")
    }

    @Test("缓冲区覆盖整体替换与同起点替换排序")
    func editorBufferReplaceAndApply() {
        let buffer = EditorBuffer(text: "abc")
        let replaced = buffer.replaceText("hello")
        #expect(replaced.snapshot.text == "hello")
        #expect(replaced.snapshot.version == 1)
        #expect(replaced.selections == nil)
        #expect(buffer.text == "hello")
        #expect(buffer.version == 1)
        #expect(buffer.snapshot() == EditorSnapshot(text: "hello", version: 1))

        let second = EditorBuffer(text: "abcdef")
        let transaction = EditorTransaction(
            replacements: [
                .init(range: EditorRange(location: 0, length: 1), text: "X"),
                .init(range: EditorRange(location: 0, length: 3), text: "YYY")
            ],
            updatedSelections: [EditorSelection(range: EditorRange(location: 0, length: 1))]
        )
        let applied = second.apply(transaction)
        #expect(applied?.snapshot.text == "XYYdef")
        #expect(applied?.selections?.count == 1)
    }

    @Test("行偏移表覆盖编辑范围越过末尾的守卫")
    func lineOffsetTableRejectsOversizedEdit() {
        let table = LineOffsetTable(content: "abc")
        let unchanged = table.update(editRange: NSRange(location: 0, length: 100), changeInLength: 0)
        #expect(unchanged.totalUTF16Length == table.totalUTF16Length)
        #expect(unchanged.lineCount == table.lineCount)
    }

    @Test("段落后退覆盖连续空行与空行分隔段落")
    func cursorMotionParagraphBackwardBranches() {
        // 全部是空行 → 一路向前跳到文档开头
        #expect(CursorMotionController.moveParagraphBackward(location: 3, text: "\n\n\n").location == 0)

        // 当前行是空行，前一段落前还有一个空行 → 段落起点停在空行之后
        #expect(CursorMotionController.moveParagraphBackward(location: 5, text: "\na\nb\n\nc").location == 1)
    }

    // MARK: - Selection models

    @Test("选区集合覆盖同起点排序与整体替换")
    func selectionSetSortingAndReplacing() {
        let set = EditorSelectionSet(selections: [
            EditorSelection(range: EditorRange(location: 2, length: 5)),
            EditorSelection(range: EditorRange(location: 2, length: 1))
        ])
        #expect(set.selections.map(\.range.length) == [1, 5])
        #expect(set.primary?.range.length == 1)
        #expect(set.isMultiCursor)
        #expect(set.count == 2)

        let replaced = set.replacingAll([EditorSelection(range: EditorRange(location: 9, length: 0))])
        #expect(replaced.count == 1)
        #expect(replaced.selections.first?.range.location == 9)
        #expect(replaced.isMultiCursor == false)
    }

    @Test("选区映射策略覆盖单光标/多光标接受判定")
    @MainActor
    func selectionMappingPolicyBranches() {
        let single = EditorSelectionSet(selections: [
            EditorSelection(range: EditorRange(location: 0, length: 0))
        ])
        let multi = EditorSelectionSet(selections: [
            EditorSelection(range: EditorRange(location: 0, length: 0)),
            EditorSelection(range: EditorRange(location: 4, length: 0))
        ])

        #expect(EditorSelectionMappingPolicy.shouldAcceptCanonicalUpdate(
            viewSelections: single,
            currentState: single
        ))
        #expect(EditorSelectionMappingPolicy.shouldAcceptCanonicalUpdate(
            viewSelections: single,
            currentState: multi
        ) == false)
        #expect(EditorSelectionMappingPolicy.shouldAcceptCanonicalUpdate(
            viewSelections: multi,
            currentState: multi
        ))
        #expect(EditorSelectionMappingPolicy.shouldAcceptCanonicalUpdate(
            viewSelections: multi,
            currentState: single
        ))
    }

    // MARK: - Multi cursor engine

    @Test("多光标编辑引擎覆盖空选区、文档开头退格与 tab 反缩进")
    func multiCursorEditEngineBranches() {
        let empty = MultiCursorEditEngine.apply(text: "abc", selections: [], operation: .insert("x"))
        #expect(empty.text == "abc")
        #expect(empty.selections.isEmpty)

        let noop = MultiCursorEditEngine.apply(
            text: "abc",
            selections: [MultiCursorSelection(location: 0, length: 0)],
            operation: .deleteBackward
        )
        #expect(noop.text == "abc")
        #expect(noop.selections == [MultiCursorSelection(location: 0, length: 0)])

        let outdent = MultiCursorEditEngine.apply(
            text: "\tabc",
            selections: [MultiCursorSelection(location: 1, length: 0)],
            operation: .outdent(tabSize: 4, useSpaces: false)
        )
        #expect(outdent.text == "abc")
        #expect(outdent.selections == [MultiCursorSelection(location: 0, length: 0)])
    }

    @Test("多光标事务构造器覆盖缩进/反缩进无替换分支")
    func multiCursorTransactionBuilderIndent() {
        let transaction = MultiCursorTransactionBuilder.makeTransaction(
            operation: .indent("  "),
            selections: [MultiCursorSelection(location: 0, length: 0)],
            updatedSelections: [MultiCursorSelection(location: 2, length: 0)]
        )
        #expect(transaction.replacements.isEmpty)
        #expect(transaction.updatedSelections?.count == 1)

        let outdent = MultiCursorTransactionBuilder.makeTransaction(
            operation: .outdent(tabSize: 4, useSpaces: true),
            selections: [MultiCursorSelection(location: 0, length: 0)],
            updatedSelections: []
        )
        #expect(outdent.replacements.isEmpty)
        #expect(outdent.updatedSelections?.isEmpty == true)
    }

    // MARK: - Save participant / request pipeline

    @Test("保存参与者覆盖仅含 CR 的换行风格")
    func saveParticipantCarriageReturnLineEnding() {
        let result = EditorSaveParticipantController.prepare(text: "a\rb")
        #expect(result.text == "a\rb\r")
        #expect(result.didInsertFinalNewline)
        #expect(result.didTrimTrailingWhitespace == false)
        #expect(result.changed)
    }

    @Test("取消上下文在取消后抛出 CancellationError")
    func cancellationContextThrows() {
        let context = CancellationContext()
        #expect(context.isCancelled == false)
        #expect(throws: Never.self) { try context.checkCancellation() }

        context.cancel()
        #expect(context.isCancelled)
        #expect(throws: CancellationError.self) { try context.checkCancellation() }
    }

    // MARK: - LSP action policy

    @Test("引用结果排序覆盖路径/行/列三级比较")
    @MainActor
    func lspActionPolicyReferenceSorting() {
        let currentURL = URL(fileURLWithPath: "/project/a.swift")
        let locations = [
            Location(
                uri: "file:///project/a.swift",
                range: LSPRange(
                    start: Position(line: 2, character: 5),
                    end: Position(line: 2, character: 9)
                )
            ),
            Location(
                uri: "file:///project/a.swift",
                range: LSPRange(
                    start: Position(line: 1, character: 9),
                    end: Position(line: 1, character: 12)
                )
            ),
            Location(
                uri: "file:///project/a.swift",
                range: LSPRange(
                    start: Position(line: 1, character: 2),
                    end: Position(line: 1, character: 4)
                )
            ),
            Location(
                uri: "not-a-file-uri",
                range: LSPRange(
                    start: Position(line: 0, character: 0),
                    end: Position(line: 0, character: 1)
                )
            )
        ]

        let results = EditorLSPActionPolicy.referenceResults(
            from: locations,
            currentFileURL: currentURL,
            relativeFilePath: "a.swift",
            projectRootPath: "/project",
            previewLine: { _, _ in nil }
        )

        #expect(results.count == 3)
        #expect(results.map(\.line) == [2, 2, 3])
        #expect(results.map(\.column) == [3, 10, 6])
        #expect(results.allSatisfy { $0.path == "a.swift" })
        #expect(results.allSatisfy { $0.preview.isEmpty })
    }

    // MARK: - Command presentation

    @Test("命令展示模型覆盖常用命令的顺序与标题排序")
    @MainActor
    func commandPresentationFrequentOrdering() {
        let suggestions = [
            EditorCommandSuggestion(
                id: "a",
                title: "Alpha",
                systemImage: "a",
                category: "edit",
                order: 1,
                isEnabled: true,
                action: {}
            ),
            EditorCommandSuggestion(
                id: "b",
                title: "Beta",
                systemImage: "b",
                category: "edit",
                order: 2,
                isEnabled: true,
                action: {}
            ),
            EditorCommandSuggestion(
                id: "c",
                title: "Gamma",
                systemImage: "c",
                category: "edit",
                order: 2,
                isEnabled: true,
                action: {}
            )
        ]

        let model = EditorCommandPresentationModel.build(
            from: suggestions,
            recentCommandIDs: [],
            commandUsageCounts: ["a": 5, "b": 5, "c": 5]
        )

        #expect(model.frequentCommands.map(\.id) == ["a", "b", "c"])
        #expect(model.recentCommands.isEmpty)
        #expect(model.sections.isEmpty)
    }
}
