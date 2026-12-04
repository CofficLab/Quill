import Foundation
import Testing
@testable import ProviderEditor

// MARK: - 调用层级模型

@Test func callHierarchyNodesExposeLocationAndEdgeIdentity() {
    let uri = URL(fileURLWithPath: "/workspace/a.swift")
    let node = EditorCallHierarchyNode(
        name: "foo()",
        kind: .function,
        uri: uri,
        range: EditorRange(start: .zero, end: EditorPosition(line: 5, character: 0)),
        selectionRange: EditorRange(
            start: EditorPosition(line: 2, character: 3),
            end: EditorPosition(line: 2, character: 8)
        )
    )
    #expect(node.name == "foo()")
    #expect(node.kind == .function)
    #expect(node.uri == uri)
    #expect(node.location.uri == uri)
    #expect(node.location.range == node.selectionRange)
    #expect(node.range.end == EditorPosition(line: 5, character: 0))

    let edge = EditorCallHierarchyEdge(node: node, callRanges: [
        EditorRange(at: EditorPosition(line: 1, character: 2)),
        EditorRange(at: EditorPosition(line: 3, character: 4)),
    ])
    #expect(edge.id == "\(node.id.uuidString)#1-2,3-4")
    #expect(edge.node == node)
    #expect(edge.callRanges.count == 2)

    let emptyEdge = EditorCallHierarchyEdge(node: node, callRanges: [])
    #expect(emptyEdge.id == "\(node.id.uuidString)#")

    let state = EditorCallHierarchyState(root: node, incoming: [edge], outgoing: [emptyEdge], isLoading: true)
    #expect(state.root == node)
    #expect(state.incoming.count == 1)
    #expect(state.outgoing.count == 1)
    #expect(state.isLoading)

    #expect(EditorCallHierarchyState.empty.root == nil)
    #expect(EditorCallHierarchyState.empty.incoming.isEmpty)
    #expect(EditorCallHierarchyState.empty.outgoing.isEmpty)
    #expect(!EditorCallHierarchyState.empty.isLoading)
}

// MARK: - 命令模型

@Test func commandArgumentsCoverEveryPayloadCase() {
    let documentID = EditorDocumentID.makeUnique()
    let sessionID = EditorSessionID.makeUnique()
    let uri = URL(fileURLWithPath: "/workspace/a.swift")

    let arguments: [EditorCommandArgument] = [
        .none,
        .bool(true),
        .int(3),
        .string("payload"),
        .position(.zero),
        .range(EditorRange(at: .zero)),
        .documentID(documentID),
        .sessionID(sessionID),
        .uri(uri),
    ]
    #expect(arguments.count == 9)
    #expect(arguments[0] == .none)
    #expect(arguments[1] == .bool(true))
    #expect(arguments[2] == .int(3))
    #expect(arguments[3] == .string("payload"))
    #expect(arguments[4] == .position(.zero))
    #expect(arguments[5] == .range(EditorRange(at: .zero)))
    #expect(arguments[6] == .documentID(documentID))
    #expect(arguments[7] == .sessionID(sessionID))
    #expect(arguments[8] == .uri(uri))
    #expect(arguments[3] != .string("other"))
    #expect(arguments[2] != .int(4))
}

@Test func commandContextCarriesDocumentLargeFileAndTrustState() {
    let summary = EditorDocumentSummary(
        id: .makeUnique(),
        uri: URL(fileURLWithPath: "/workspace/a.swift"),
        languageID: "swift",
        revision: 4,
        isDirty: true,
        isReadOnly: false,
        largeFileMode: .degraded
    )
    let context = EditorCommandContext(document: summary, largeFileMode: true, workspaceTrusted: false)
    #expect(context.document == summary)
    #expect(context.largeFileMode)
    #expect(!context.workspaceTrusted)

    let bare = EditorCommandContext(document: nil)
    #expect(bare.document == nil)
    #expect(!bare.largeFileMode)
    #expect(bare.workspaceTrusted)

    let alias: EditorV2CommandContext = bare
    #expect(alias == bare)
}

@Test func commandPresentationAndKeybindingExposeDisplayLabel() {
    let full = EditorCommandPresentation(
        id: EditorCommandID(rawValue: "editor.file.save"),
        title: "Save",
        category: "File",
        isEnabled: false,
        keybindingLabel: "⌘S"
    )
    #expect(full.id.rawValue == "editor.file.save")
    #expect(full.title == "Save")
    #expect(full.category == "File")
    #expect(!full.isEnabled)
    #expect(full.keybindingLabel == "⌘S")

    let minimal = EditorCommandPresentation(id: EditorCommandID(rawValue: "x"), title: "X")
    #expect(minimal.category.isEmpty)
    #expect(minimal.isEnabled)
    #expect(minimal.keybindingLabel == nil)
    #expect(minimal != full)

    let single = EditorKeybinding("⌘S")
    #expect(single.chords == ["⌘S"])
    #expect(single.displayLabel == "⌘S")

    let chorded = EditorKeybinding(chords: ["⌃⇧P", "⌘P"])
    #expect(chorded.chords.count == 2)
    #expect(chorded.displayLabel == "⌃⇧P ⌘P")
    #expect(chorded == EditorKeybinding(chords: ["⌃⇧P", "⌘P"]))
    #expect(chorded != single)

    let empty = EditorKeybinding(chords: [])
    #expect(empty.displayLabel.isEmpty)
}

// MARK: - 配置模型

@Test func configurationSnapshotResolvesByScopePrecedence() {
    let tabSize = EditorSettingKey(rawValue: "editor.tabSize")
    let other = EditorSettingKey(rawValue: "editor.other")
    #expect(tabSize.rawValue == "editor.tabSize")
    #expect(tabSize == EditorSettingKey(rawValue: "editor.tabSize"))
    #expect(tabSize != other)

    let scopes: [EditorSettingScope] = [.defaults, .user, .workspace, .languageOverride("swift")]
    #expect(scopes.count == 4)
    #expect(scopes[3] == .languageOverride("swift"))
    #expect(scopes[3] != .languageOverride("rust"))
    #expect(scopes[0] != scopes[1])

    let values: [EditorSettingValue] = [
        .bool(true), .int(2), .double(1.5), .string("s"), .stringArray(["a", "b"]),
    ]
    #expect(values.count == 5)
    #expect(values[0] == .bool(true))
    #expect(values[1] == .int(2))
    #expect(values[2] == .double(1.5))
    #expect(values[3] == .string("s"))
    #expect(values[4] == .stringArray(["a", "b"]))
    #expect(values[0] != .bool(false))

    #expect(EditorConfigurationContext().languageID == nil)
    #expect(EditorConfigurationContext(languageID: "swift").languageID == "swift")

    let snapshot = EditorConfigurationSnapshot(
        userValues: [tabSize: .int(2), other: .bool(true)],
        workspaceValues: [tabSize: .int(4)],
        languageOverrides: ["swift": [tabSize: .int(8)]]
    )
    #expect(snapshot.userValues.count == 2)
    #expect(snapshot.workspaceValues.count == 1)
    #expect(snapshot.languageOverrides.count == 1)
    // 语言覆盖 > 工作区 > 用户。
    #expect(snapshot.rawValue(for: tabSize, context: EditorConfigurationContext(languageID: "swift")) == .int(8))
    #expect(snapshot.rawValue(for: tabSize, context: EditorConfigurationContext(languageID: "rust")) == .int(4))
    #expect(snapshot.rawValue(for: tabSize, context: EditorConfigurationContext()) == .int(4))
    #expect(snapshot.rawValue(for: other, context: EditorConfigurationContext(languageID: "swift")) == .bool(true))
    #expect(snapshot.rawValue(for: EditorSettingKey(rawValue: "missing"), context: EditorConfigurationContext()) == nil)

    let empty = EditorConfigurationSnapshot()
    #expect(empty.userValues.isEmpty)
    #expect(empty.workspaceValues.isEmpty)
    #expect(empty.languageOverrides.isEmpty)
    #expect(empty.rawValue(for: tabSize, context: EditorConfigurationContext(languageID: "swift")) == nil)
}

// MARK: - 契约错误

@Test func contractErrorsClassifyTransientAndUserDescription() {
    let documentID = EditorDocumentID.makeUnique()
    let sessionID = EditorSessionID.makeUnique()
    let errors: [EditorContractError] = [
        .capabilityUnavailable(feature: "hover"),
        .workspaceNotTrusted,
        .permissionDenied("fs.write"),
        .documentNotFound(documentID),
        .revisionMismatch(documentID: documentID, expected: 1, actual: 2),
        .readOnlyDocument(documentID),
        .providerFailed(providerID: "p", reason: "r"),
        .requestCancelled,
        .requestTimedOut,
        .invalidWorkspaceEdit(reason: "overlap"),
        .externalFileConflict(documentID),
        .largeFileRestriction(feature: "folding"),
        .closeRequiresConfirmation(sessionID),
    ]
    #expect(errors.count == 13)
    #expect(errors.filter(\.isTransient).count == 2)
    #expect(errors[7].isTransient)
    #expect(errors[8].isTransient)
    #expect(!errors[0].isTransient)
    #expect(!errors[12].isTransient)

    #expect(errors[0].userDescription == "Capability unavailable: hover")
    #expect(errors[1].userDescription == "This workspace is not trusted")
    #expect(errors[2].userDescription == "Permission denied: fs.write")
    #expect(errors[3].userDescription == "Document not found")
    #expect(errors[4].userDescription == "The document changed while editing")
    #expect(errors[5].userDescription == "The document is read-only")
    #expect(errors[6].userDescription == "The provider failed to complete the request")
    #expect(errors[7].userDescription == "The request was cancelled")
    #expect(errors[8].userDescription == "The request timed out")
    #expect(errors[9].userDescription == "The edit could not be applied")
    #expect(errors[10].userDescription == "The file changed on disk")
    #expect(errors[11].userDescription == "folding is disabled for large files")
    #expect(errors[12].userDescription == "The tab has unsaved changes")

    #expect(errors[0] == .capabilityUnavailable(feature: "hover"))
    #expect(errors[0] != .capabilityUnavailable(feature: "completion"))
    #expect(errors[0] != errors[1])

    let asError: Error = errors[0]
    #expect(asError is EditorContractError)
}

// MARK: - 文档符号模型

@Test func documentSymbolKindsMapLSPValuesWithFallback() {
    #expect(EditorDocumentSymbolKind.allCases.count == 26)
    #expect(EditorDocumentSymbolKind(lspRawValue: 1) == .file)
    #expect(EditorDocumentSymbolKind(lspRawValue: 13) == .variable)
    #expect(EditorDocumentSymbolKind(lspRawValue: 26) == .typeParameter)
    // 越界回退为 .variable。
    #expect(EditorDocumentSymbolKind(lspRawValue: 0) == .variable)
    #expect(EditorDocumentSymbolKind(lspRawValue: -1) == .variable)
    #expect(EditorDocumentSymbolKind(lspRawValue: 27) == .variable)

    for (index, kind) in EditorDocumentSymbolKind.allCases.enumerated() {
        #expect(kind.lspRawValue == index + 1)
        #expect(EditorDocumentSymbolKind(lspRawValue: index + 1) == kind)
    }
}

@Test func documentSymbolsExposeLineContainmentAndActivePath() {
    let child = EditorDocumentSymbol(
        id: "A/foo()",
        name: "foo()",
        detail: "func foo()",
        kind: .method,
        range: EditorRange(
            start: EditorPosition(line: 2, character: 0),
            end: EditorPosition(line: 4, character: 1)
        ),
        selectionRange: EditorRange(
            start: EditorPosition(line: 2, character: 9),
            end: EditorPosition(line: 2, character: 12)
        )
    )
    let root = EditorDocumentSymbol(
        id: "A",
        name: "A",
        kind: .class,
        range: EditorRange(
            start: EditorPosition(line: 0, character: 0),
            end: EditorPosition(line: 10, character: 1)
        ),
        selectionRange: EditorRange(
            start: EditorPosition(line: 0, character: 6),
            end: EditorPosition(line: 0, character: 7)
        ),
        children: [child]
    )

    #expect(root.detail == nil)
    #expect(root.children.count == 1)
    #expect(child.detail == "func foo()")
    #expect(root.kind == .class)
    #expect(child.kind == .method)

    #expect(root.lineNumber == 1)
    #expect(child.lineNumber == 3)

    #expect(!root.contains(line: 0))
    #expect(root.contains(line: 1))
    #expect(root.contains(line: 11))
    #expect(!root.contains(line: 12))
    #expect(child.contains(line: 3))
    #expect(child.contains(line: 5))
    #expect(!child.contains(line: 6))

    let path = root.activePath(for: 3)
    #expect(path.count == 2)
    #expect(path.first == root)
    #expect(path.last == child)
    #expect(root.activePath(for: 1).count == 1)
    #expect(root.activePath(for: 20).isEmpty)
}

@Test func documentSymbolTreesFlattenPreservingHierarchy() {
    let leaf = EditorDocumentSymbol(
        id: "A/B/c",
        name: "c",
        kind: .variable,
        range: EditorRange(at: .zero),
        selectionRange: EditorRange(at: .zero)
    )
    let middle = EditorDocumentSymbol(
        id: "A/B",
        name: "B",
        kind: .class,
        range: EditorRange(at: .zero),
        selectionRange: EditorRange(at: .zero),
        children: [leaf]
    )
    let top = EditorDocumentSymbol(
        id: "A",
        name: "A",
        kind: .class,
        range: EditorRange(at: .zero),
        selectionRange: EditorRange(at: .zero),
        children: [middle]
    )

    #expect([top].flattened().map(\.id) == ["A", "A/B", "A/B/c"])
    #expect([top, middle].flattened().map(\.id) == ["A", "A/B", "A/B/c", "A/B", "A/B/c"])
    #expect([EditorDocumentSymbol]().flattened().isEmpty)
}

// MARK: - 强类型标识与作用域

@Test func strongIdentifiersRoundTripRawValuesAndMakeUnique() {
    let uuid = UUID()
    #expect(EditorWindowID(rawValue: uuid).rawValue == uuid)
    #expect(EditorWorkspaceID(rawValue: uuid).rawValue == uuid)
    #expect(EditorGroupID(rawValue: uuid).rawValue == uuid)
    #expect(EditorSessionID(rawValue: uuid).rawValue == uuid)
    #expect(EditorDocumentID(rawValue: uuid).rawValue == uuid)
    #expect(EditorRequestID(rawValue: uuid).rawValue == uuid)
    #expect(EditorCommandID(rawValue: "editor.save").rawValue == "editor.save")

    #expect(EditorWindowID(rawValue: uuid) == EditorWindowID(rawValue: uuid))
    #expect(EditorWindowID(rawValue: uuid) != EditorWindowID(rawValue: UUID()))
    #expect(EditorCommandID(rawValue: "a") != EditorCommandID(rawValue: "b"))

    #expect(EditorWindowID.makeUnique() != EditorWindowID.makeUnique())
    #expect(EditorWorkspaceID.makeUnique() != EditorWorkspaceID.makeUnique())
    #expect(EditorGroupID.makeUnique() != EditorGroupID.makeUnique())
    #expect(EditorSessionID.makeUnique() != EditorSessionID.makeUnique())
    #expect(EditorDocumentID.makeUnique() != EditorDocumentID.makeUnique())
    #expect(EditorRequestID.makeUnique() != EditorRequestID.makeUnique())

    #expect(Set([EditorDocumentID(rawValue: uuid), EditorDocumentID(rawValue: uuid)]).count == 1)
}

@Test func scopeCarriesWindowAndWorkspaceIdentity() {
    let windowID = EditorWindowID.makeUnique()
    let workspaceID = EditorWorkspaceID.makeUnique()
    let scope = EditorScope(windowID: windowID, workspaceID: workspaceID)

    #expect(scope.windowID == windowID)
    #expect(scope.workspaceID == workspaceID)
    #expect(scope == EditorScope(windowID: windowID, workspaceID: workspaceID))
    #expect(scope != EditorScope(windowID: windowID, workspaceID: EditorWorkspaceID.makeUnique()))
}

// MARK: - 位置与定位

@Test func locationsExposeURIAndRangeAndCrossPackageAliases() {
    let uri = URL(fileURLWithPath: "/workspace/a.swift")
    let location = EditorLocation(uri: uri, range: EditorRange(at: .zero))
    #expect(location.uri == uri)
    #expect(location.range == EditorRange(at: .zero))

    var mutable = location
    mutable.uri = URL(fileURLWithPath: "/workspace/b.swift")
    mutable.range = EditorRange(start: .zero, end: EditorPosition(line: 1, character: 1))
    #expect(mutable != location)
    #expect(mutable.uri.lastPathComponent == "b.swift")
    #expect(mutable.range.end == EditorPosition(line: 1, character: 1))

    let aliasRange: EditorV2Range = EditorRange(at: .zero)
    #expect(aliasRange.isEmpty)
    let aliasSelection: EditorV2Selection = EditorSelection(at: .zero)
    #expect(aliasSelection.isEmpty)
}

// MARK: - 引用模型

@Test func referenceItemsExposeIdentityAndClampedLocation() {
    let uri = URL(fileURLWithPath: "/workspace/Sources/a.swift")
    let item = EditorReferenceItem(
        uri: uri,
        line: 3,
        column: 5,
        path: "Sources/a.swift",
        preview: "let x = 1"
    )
    #expect(item.uri == uri)
    #expect(item.line == 3)
    #expect(item.column == 5)
    #expect(item.path == "Sources/a.swift")
    #expect(item.preview == "let x = 1")
    #expect(item.id == "\(uri.standardizedFileURL.path)#3:5:let x = 1")
    #expect(item.location.uri == uri)
    #expect(item.location.range == EditorRange(at: EditorPosition(line: 2, character: 4)))

    // 非法行列被钳制到 0。
    let clamped = EditorReferenceItem(uri: uri, line: 0, column: -2, path: "p", preview: "")
    #expect(clamped.location.range == EditorRange(at: .zero))

    let state = EditorReferencesState(results: [item, clamped], selected: item)
    #expect(state.results.count == 2)
    #expect(state.selected == item)
    #expect(EditorReferencesState.empty.results.isEmpty)
    #expect(EditorReferencesState.empty.selected == nil)
}

// MARK: - 选择模型

@Test func selectionsNormalizeRangeAndExposePrimary() {
    let forward = EditorSelection(
        anchor: EditorPosition(line: 1, character: 2),
        active: EditorPosition(line: 3, character: 4)
    )
    #expect(forward.range == EditorRange(
        start: EditorPosition(line: 1, character: 2),
        end: EditorPosition(line: 3, character: 4)
    ))
    #expect(!forward.isEmpty)

    // 反向选区规范化后与正向一致。
    let backward = EditorSelection(
        anchor: EditorPosition(line: 3, character: 4),
        active: EditorPosition(line: 1, character: 2)
    )
    #expect(backward.range == forward.range)
    #expect(backward != forward)

    let caret = EditorSelection(at: EditorPosition(line: 2, character: 2))
    #expect(caret.isEmpty)
    #expect(caret.range.isEmpty)

    let documentID = EditorDocumentID.makeUnique()
    let snapshot = EditorSelectionSnapshot(
        selections: [forward, caret],
        documentID: documentID,
        revision: 9
    )
    #expect(snapshot.selections.count == 2)
    #expect(snapshot.primary == forward)
    #expect(snapshot.documentID == documentID)
    #expect(snapshot.revision == 9)
    #expect(EditorSelectionSnapshot(selections: [], documentID: documentID, revision: 0).primary == nil)

    let policies: [EditorRevealPolicy] = [.none, .minimal, .center]
    #expect(policies.count == 3)
    #expect(policies[0] != policies[1])
    #expect(policies[1] != policies[2])
}

// MARK: - 工作区搜索模型

@Test func workspaceSearchModelsExposeIdentityCountsAndSummary() {
    let uri = URL(fileURLWithPath: "/workspace/Sources/a.swift")
    let match = EditorSearchMatch(
        uri: uri,
        line: 4,
        column: 2,
        path: "Sources/a.swift",
        preview: "let x = 1"
    )
    #expect(match.uri == uri)
    #expect(match.line == 4)
    #expect(match.column == 2)
    #expect(match.path == "Sources/a.swift")
    #expect(match.preview == "let x = 1")
    #expect(match.id == "Sources/a.swift:4:2:let x = 1")
    #expect(match.location == EditorLocation(
        uri: uri,
        range: EditorRange(at: EditorPosition(line: 3, character: 1))
    ))

    let clamped = EditorSearchMatch(uri: uri, line: 0, column: 0, path: "p", preview: "")
    #expect(clamped.location.range == EditorRange(at: .zero))

    let fileResult = EditorSearchFileResult(
        uri: uri,
        path: "Sources/a.swift",
        matches: [match, clamped]
    )
    #expect(fileResult.uri == uri)
    #expect(fileResult.id == "Sources/a.swift")
    #expect(fileResult.matchCount == 2)
    #expect(fileResult.matches.count == 2)

    let summary = EditorSearchSummary(query: "x", totalMatches: 2, totalFiles: 1)
    #expect(summary.query == "x")
    #expect(summary.totalMatches == 2)
    #expect(summary.totalFiles == 1)

    let state = EditorWorkspaceSearchState(
        results: [fileResult],
        summary: summary,
        errorMessage: "boom",
        isLoading: true
    )
    #expect(state.results.count == 1)
    #expect(state.summary == summary)
    #expect(state.errorMessage == "boom")
    #expect(state.isLoading)

    #expect(EditorWorkspaceSearchState.empty.results.isEmpty)
    #expect(EditorWorkspaceSearchState.empty.summary == nil)
    #expect(EditorWorkspaceSearchState.empty.errorMessage == nil)
    #expect(!EditorWorkspaceSearchState.empty.isLoading)
}

// MARK: - 文件结果与索引

@Test func fileResultsExposeURLAndIdentityBasedEquality() {
    let id = UUID()
    let file = FileResult(
        id: id,
        name: "a.swift",
        path: "/workspace/a.swift",
        relativePath: "a.swift",
        isDirectory: false,
        score: 42
    )
    #expect(file.id == id)
    #expect(file.name == "a.swift")
    #expect(file.path == "/workspace/a.swift")
    #expect(file.relativePath == "a.swift")
    #expect(!file.isDirectory)
    #expect(file.score == 42)
    #expect(file.url == URL(fileURLWithPath: "/workspace/a.swift"))

    // 相等与哈希仅基于 id。
    let sameID = FileResult(
        id: id,
        name: "other",
        path: "/other",
        relativePath: "other",
        isDirectory: true,
        score: 0
    )
    #expect(file == sameID)
    #expect(file.hashValue == sameID.hashValue)
    #expect(Set([file, sameID]).count == 1)

    let otherID = FileResult(
        name: "a.swift",
        path: "/workspace/a.swift",
        relativePath: "a.swift",
        isDirectory: false,
        score: 42
    )
    #expect(file != otherID)
    #expect(otherID.isDirectory == false)
}

@Test func fileIndexReportsExpiryFromLastUpdated() {
    let file = FileResult(
        name: "a.swift",
        path: "/workspace/a.swift",
        relativePath: "a.swift",
        isDirectory: false,
        score: 1
    )
    // 固定纪元时间戳：必然超过 5 分钟阈值。
    let stale = FileIndex(
        projectPath: "/workspace",
        files: [file],
        lastUpdated: Date(timeIntervalSince1970: 0)
    )
    #expect(stale.projectPath == "/workspace")
    #expect(stale.files.count == 1)
    #expect(stale.isExpired)

    // 未来时间戳：必然未过期。
    let fresh = FileIndex(
        projectPath: "/workspace",
        files: [],
        lastUpdated: Date(timeIntervalSinceNow: 60)
    )
    #expect(fresh.files.isEmpty)
    #expect(!fresh.isExpired)
}

// MARK: - 诊断模型补充

@Test func semanticProblemsAndDiagnosticLineNumbersAreExposed() {
    let uri = URL(fileURLWithPath: "/workspace/a.swift")
    let problem = EditorSemanticProblem(
        id: "p1",
        severity: .warning,
        title: "Index unavailable",
        message: "项目索引不可用"
    )
    #expect(problem.id == "p1")
    #expect(problem.severity == .warning)
    #expect(problem.title == "Index unavailable")
    #expect(problem.message == "项目索引不可用")

    let severities: [EditorSemanticProblem.Severity] = [.info, .warning, .error]
    #expect(severities.map(\.rawValue) == ["info", "warning", "error"])

    let diagnostic = EditorDiagnosticItem(
        id: "d1",
        documentURI: uri,
        range: EditorRange(
            start: EditorPosition(line: 4, character: 0),
            end: EditorPosition(line: 4, character: 3)
        ),
        severity: .error,
        message: "boom",
        source: "sourcekit-lsp",
        code: "E001"
    )
    #expect(diagnostic.documentURI == uri)
    #expect(diagnostic.lineNumber == 5)
    #expect(diagnostic.message == "boom")
    #expect(diagnostic.source == "sourcekit-lsp")
    #expect(diagnostic.code == "E001")
    #expect(EditorDiagnosticSeverity.allCases.count == 4)

    let snapshot = EditorDiagnosticsSnapshot(diagnostics: [diagnostic], semanticProblems: [problem])
    #expect(snapshot.semanticProblems.count == 1)
    #expect(snapshot.errorCount == 1)
    #expect(EditorDiagnosticsSnapshot.empty.semanticProblems.isEmpty)

    let alias: EditorV2SemanticProblem = problem
    #expect(alias == problem)
}

// MARK: - 文档模型补充

@Test func documentEnumsAndStateModelsExposeDeclaredValues() {
    let uri = URL(fileURLWithPath: "/workspace/a.swift")

    #expect(EditorTextEncoding.utf8.rawValue == "utf8")
    #expect(EditorTextEncoding.utf16.rawValue == "utf16")
    #expect(EditorTextEncoding.latin1.rawValue == "latin1")
    #expect(EditorLineEnding.lf.rawValue == "\n")
    #expect(EditorLineEnding.crlf.rawValue == "\r\n")
    #expect(EditorLineEnding.cr.rawValue == "\r")
    #expect(EditorLineEnding.platformDefault == .lf)
    #expect(EditorLargeFileMode.normal.rawValue == "normal")
    #expect(EditorLargeFileMode.degraded.rawValue == "degraded")
    #expect(EditorLargeFileMode.readOnly.rawValue == "readOnly")

    let reasons: [EditorSaveReason] = [.explicit, .auto, .afterEdit, .beforeClose]
    #expect(reasons.count == 4)
    #expect(reasons[0] != reasons[1])
    #expect(reasons[2] != reasons[3])

    let snapshot = EditorDocumentSnapshot(
        id: .makeUnique(),
        uri: uri,
        languageID: "swift",
        revision: 2,
        text: "a",
        encoding: .utf16,
        lineEnding: .cr,
        isDirty: true,
        isReadOnly: true,
        largeFileMode: .degraded
    )
    #expect(snapshot.encoding == .utf16)
    #expect(snapshot.lineEnding == .cr)
    #expect(snapshot.isReadOnly)
    #expect(snapshot.largeFileMode == .degraded)
    #expect(snapshot.summary.isReadOnly)
    #expect(snapshot.summary.largeFileMode == .degraded)

    let summary = EditorDocumentSummary(
        id: snapshot.id,
        uri: uri,
        languageID: "swift",
        revision: 3,
        isDirty: true,
        isReadOnly: true,
        largeFileMode: .readOnly
    )
    #expect(summary.isReadOnly)
    #expect(summary.largeFileMode == .readOnly)

    let state = EditorDocumentState(activeDocument: summary, documents: [summary])
    #expect(state.activeDocument == summary)
    #expect(state.documents.count == 1)

    let emptyState = EditorDocumentState(activeDocument: nil, documents: [])
    #expect(emptyState.activeDocument == nil)
    #expect(emptyState.documents.isEmpty)

    #expect(EditorOpenRequest(uri: uri).kind == .activate)
    #expect(EditorOpenRequest(uri: uri, kind: .preview).kind == .preview)
    #expect(EditorOpenRequest(uri: uri, kind: .background).kind == .background)
    #expect(EditorOpenRequest(uri: uri, kind: .background).uri == uri)
}

// MARK: - 编辑模型补充

@Test func fileOperationsAndEditOptionsExposeDeclaredValues() {
    let uri = URL(fileURLWithPath: "/workspace/a.swift")
    let target = URL(fileURLWithPath: "/workspace/b.swift")

    let create = EditorFileOperation(uri: uri, kind: .create)
    let rename = EditorFileOperation(uri: uri, kind: .rename(to: target))
    let remove = EditorFileOperation(uri: uri, kind: .delete)
    #expect(create.uri == uri)
    #expect(create.kind == .create)
    #expect(rename.kind == .rename(to: target))
    #expect(remove.kind == .delete)
    #expect(create != remove)
    #expect(rename != remove)

    let defaults = EditorEditOptions()
    #expect(defaults.undoStopBefore)
    #expect(defaults.undoStopAfter)
    #expect(!defaults.saveAfterApplying)
    #expect(defaults.label.isEmpty)

    let options = EditorEditOptions(
        undoStopBefore: false,
        undoStopAfter: false,
        saveAfterApplying: true,
        label: "Rename"
    )
    #expect(!options.undoStopBefore)
    #expect(!options.undoStopAfter)
    #expect(options.saveAfterApplying)
    #expect(options.label == "Rename")
    #expect(options != defaults)

    // 空编辑 + 文件操作 → 非空事务；无重叠。
    let workspace = EditorWorkspaceEdit(
        documentEdits: [EditorDocumentEdit(documentID: .makeUnique(), edits: [])],
        fileOperations: [create, remove]
    )
    #expect(!workspace.isEmpty)
    #expect(!workspace.hasOverlappingEdits)
    #expect(workspace.fileOperations.count == 2)

    let empty = EditorWorkspaceEdit()
    #expect(empty.isEmpty)
    #expect(!empty.hasOverlappingEdits)
    #expect(empty.documentEdits.isEmpty)
    #expect(empty.fileOperations.isEmpty)
}

// MARK: - 能力与信任

@Test func featureTrustAndAvailabilityStatesExposeDeclaredValues() {
    let trusts: [EditorWorkspaceTrustRequirement] = [.none, .trusted]
    #expect(trusts.count == 2)
    #expect(trusts[0] != trusts[1])

    #expect(EditorFeature.allCases.contains(.callHierarchy))
    #expect(EditorFeature.allCases.contains(.semanticTokens))
    #expect(EditorFeature.syntax.rawValue == "syntax")
    #expect(EditorFeature(rawValue: "signatureHelp") == .signatureHelp)
    #expect(EditorFeature(rawValue: "unknown") == nil)

    let available = EditorFeatureAvailability(.available)
    #expect(available.isAvailable)
    #expect(available.state == .available)

    let states: [EditorFeatureAvailability.State] = [
        .temporarilyUnavailable(reason: "starting"),
        .noProvider,
        .disabledByTrust,
        .disabledByLargeFileMode,
        .providerDisabled(pluginID: "p"),
    ]
    #expect(states.count == 5)
    #expect(states[0] == .temporarilyUnavailable(reason: "starting"))
    #expect(states[0] != .temporarilyUnavailable(reason: "other"))
    #expect(states[4] == .providerDisabled(pluginID: "p"))
    #expect(states[4] != .providerDisabled(pluginID: "q"))
    for state in states {
        #expect(!EditorFeatureAvailability(state).isAvailable)
    }
}

// MARK: - 选择器与重叠判定的补充分支

@Test func selectorRejectsMismatchedExtensionAndLiteralGlob() {
    let document = EditorDocumentSummary(
        id: .makeUnique(),
        uri: URL(fileURLWithPath: "/workspace/Sources/Editor.swift"),
        languageID: "swift",
        revision: 1,
        isDirty: false,
        isReadOnly: false,
        largeFileMode: .normal
    )
    // 扩展名不匹配（大小写不敏感比较）。
    #expect(!EditorDocumentSelector(fileExtension: "rs").matches(document))
    #expect(EditorDocumentSelector(fileExtension: "SWIFT").matches(document))

    // 无通配符的字面量模式失配时直接返回 false。
    #expect(!EditorDocumentSelector.globPattern("Editor.swift", matches: "Editor.swf"))
    #expect(!EditorDocumentSelector.globPattern("", matches: "Editor.swift"))
    #expect(EditorDocumentSelector.globPattern("Editor.swift", matches: "Editor.swift"))
    #expect(!EditorDocumentSelector(filenameGlob: "Editor.swf").matches(document))
}

@Test func interiorInsertionOrderedBeforeEarlierRangeStillOverlaps() {
    let replacement = EditorTextEdit(
        range: EditorRange(EditorPosition(line: 0, character: 2), EditorPosition(line: 0, character: 6)),
        newText: "value"
    )
    let insertInside = EditorTextEdit(
        range: EditorRange(at: EditorPosition(line: 0, character: 4)),
        newText: "!"
    )
    // 插入点排在前面、被覆盖范围排在后面时，同样判定为重叠。
    let edit = EditorDocumentEdit(documentID: .makeUnique(), edits: [insertInside, replacement])
    #expect(edit.hasOverlappingEdits)
    #expect(EditorWorkspaceEdit(documentEdits: [edit]).hasOverlappingEdits)
}
