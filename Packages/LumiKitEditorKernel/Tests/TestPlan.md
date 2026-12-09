# TestPlan — KitEditorKernel

## 包概述

KitEditorKernel 可复用的编辑器内核纯逻辑模块（SwiftPM 包），尽量与 UI 解耦。 ## 全局技术架构 Lumi 代码编辑器采用分层 + 插件扩展架构。完整说明见 [docs/plans/2026-06-13-editor-architecture.md](../../../docs/plans/2026-06-13-editor-architecture.md)。 ```text 应用装配层 (LumiApp) ↓ 插件扩展层 (Packages/Plugin*) ↓ Host 内部服务 target (EditorService) ↓ ↓ 视图层 (EditorSource) 内核逻辑层 (EditorKernel) ← 本 Package ↓ 渲染基础层 (EditorTextView, EditorLanguages, EditorSymbols) ``` ## 本 Package 的位置 | 属性 | 值 | |------|-----| | **层级** | 内核逻辑层 | | **职责** | 无 UI 依赖的编辑域纯逻辑：选择集、多光标、查找替换、折叠、导航、保存工作流、LSP 请求模型与策略 | | **上游依赖** | `LanguageServerProtocol` | | **下游消费者** | `EditorService`（桥接为 App 侧控制器）、`EditorService/Proto`（扩展点协议引用内核模型） | | **不得依赖** | 任何 Plugin、`EditorSource`、`EditorTextView`、SwiftUI/AppKit 视图 |

平台: macOS 14+, iOS 17+
测试文件: 30 个，用例总数: 545

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `CommandKey`
- `EditorCommandCategory`
- `EditorCommandShortcut`
- `EditorCommandPresentationModel`
- `EditorCommandRouterBridge`
- `EditorCommandSuggestionPolicy`
- `EditorInputCommandController`
- `EditorSettingsQuickOpenSearchItem`
- `EditorShortcutDefinition`
- `EditorFindController`
- `EditorFindMatch`
- `EditorFindReplaceController`
- `EditorFindReplaceOptions`
- `EditorFindReplaceState`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **EditorCommandCategoryLocalization**（1 条）：由 `loadsSimplifiedChineseCategoryTitles` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorDocumentSymbol**（24 条）：由 `initializationWithRequestDocumentSymbols`、`refreshSetsIsLoadingAndUpdatesSymbols`、`clearResetsState` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorKernelCoverageAdditional**（37 条）：由 `findMatchingBracketAtOpenAndClosePositions`、`findMatchingBracketRejectsInvalidCursor`、`shouldAutoCloseRespectsStringAndCommentContexts` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorKernel**（127 条）：由 `textInputControllerBuildsBracketAndIndentPlans`、`bracketAndIndentPoliciesHandleLanguageAndOutdentRules`、`inputCommandControllerBuildsLineEditAndCursorPlans` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextDiffEngine**（10 条）：由 `identicalTextsProduceEmptyDiff`、`emptyToContentIsPureAddition`、`contentToEmptyIsPureRemoval` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorLSPActionPolicy**（5 条）：由 `languageIDMapping`、`statusMessageKeyMapping`、`referenceResultSorting` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorNavigationController**（3 条）：由 `resolveReferenceRequest`、`cursorPositionsForDiagnostic`、`resolvedDefinitionTargetHighlightLine` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorOpenItemCommandController**（7 条）：由 `resolveWorkspaceSymbolCommand`、`resolveWorkspaceSymbolCommandWithUnescapedFileURL`、`resolveProblemCommand` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSemanticModels**（19 条）：由 `workspaceFolderInitialization`、`workspaceFolderEquality`、`semanticPreflightStrengthCases` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSnippetSession**（9 条）：由 `placeholderGroupInitialization`、`placeholderGroupEquality`、`snippetSessionInitialization` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorStatusMessage**（23 条）：由 `externalFileChangedOnDiskWithFileName`、`externalFileChangedOnDiskWithoutFileName`、`externalFileChangedOnDiskWithEmptyFileName` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LSPRequestCache**（9 条）：由 `cacheStoreAndRetrieve`、`cacheMissingKey`、`cacheDifferentiatesByKind` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LSPViewportScheduler**（8 条）：由 `significantViewportChange`、`kindDefaultPriority`、`kindDefaultDebounceMs` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineOffsetBugVerify**（3 条）：由 `replaceRemovingNewlineWithLongerText`、`equalLengthReplaceRemovingNewline`、`multiLineReplaceInsertingNewlines` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineOffsetTableIncremental**（20 条）：由 `initProducesCorrectLineStarts`、`initProducesCorrectLineStartsWithEmptyString`、`initSingleLineNoTrailingNewline` 等用例锁定；改动该模块时优先跑对应测试文件。
- **WorkspaceEditFileOperationsCoverage**（8 条）：由 `fileURLRejects`、`createBranches`、`renameBranches` 等用例锁定；改动该模块时优先跑对应测试文件。
- **WorkspaceEditFileOperations**（2 条）：由 `fileURLParsing`、`createDeleteOperations` 等用例锁定；改动该模块时优先跑对应测试文件。
- **XCConfigSyntaxCore**（3 条）：由 `tokenizeContent`、`includeDirectiveAtLocation`、`keyOccurrences` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSaveWorkflowController**（9 条）：由 `performSaveUsesProvidedEncoding`、`performSaveSucceeds`、`performSaveFailsWhenFileMissing` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSaveController**（6 条）：由 `buildsPipelineOptions`、`performSaveReportsMissingFile`、`performSaveReportsFailure` 等用例锁定。
- **EditorSaveStateController**（3 条）：由 `appliesSaveSuccess`、`appliesSaveFailure`、`appliesMissingFileFailure` 锁定。
- **EditorSaveWorkflowPolicy**（2 条）：由 `saveStateIcons`、`policyDecisions` 锁定。
- **BracketAndIndentCoverage**（11 条）：由 `bracketPairMatching`、`defaultConfigs`、`findMatchingBracketBranches`、`autoCloseContexts` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ConfigQuickOpenAndMiscCoverage**（16 条）：由 `configFileStoreRoundTrip`、`configFileStoreFailures`、`configFileStoreQuarantineFailure`、`configContextNormalization` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LanguageActionFacadeCoverage**（18 条）：由 `formatDocumentDelegation`、`formatDocumentNoChanges`、`prepareSaveFormatting`、`showReferencesWithoutFile` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineEditingAndCursorMotionCoverage**（39 条）：由 `deleteLineToEnd`、`deleteLineInvalidSelections`、`deleteLineMultipleSelections`、`insertLineAboveIndentation` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MultiCursorWorkflowCoverage**（21 条）：由 `clearedState`、`primarySelectionState`、`setSelectionsEmpty`、`setSelectionsCollapsesSession` 等用例锁定；改动该模块时优先跑对应测试文件。
- **PeekNavigationPanelCommandCoverage**（28 条）：由 `peekModeTitles`、`peekDefinitionNil`、`peekDefinitionFromCurrentContent`、`peekDefinitionPreviewFallbacks` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SavePipelineAndExternalFileCoverage**（8 条）：由 `saveControllerAppliesDeferredActions`、`saveControllerWithoutCodeActions`、`saveControllerWithoutCurrentText`、`saveControllerAbortsOnFileSwitch` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SchedulerCacheAndFileURICoverage**（6 条）：由 `viewportSchedulerCompletesAllKinds`、`viewportSchedulerCancelsCodeActions`、`viewportSchedulerDefaults`、`requestCacheEvictsLeastRecentlyUsed` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SyntaxSearchAndEditingCoverage**（23 条）：由 `packageManifestRequirementSummaries`、`packageManifestHoverBranches`、`packageManifestInvocationScanning`、`xcConfigIncludeResolution` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TransactionSnippetInputCoverage**（16 条）：由 `snippetParserEdgeCases`、`snippetParserPlaceholders`、`textEditTransactionInvalidRange`、`textEditTransactionWithoutSelections` 等用例锁定；改动该模块时优先跑对应测试文件。
- **WorkspaceEditFileOperationsExecutorCoverage**（20 条）：由 `fileURLFallbackBranches`、`executorCreateOperation`、`executorCreateDirectoryFailure`、`executorCreateOverwriteFailure` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | EditorCommandCategoryLocalization | loads simplified Chinese category titles from bundle | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `loadsSimplifiedChineseCategoryTitles` |
| 2 | EditorDocumentSymbol | initializationWithRequestDocumentSymbols | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initializationWithRequestDocumentSymbols` |
| 3 | EditorDocumentSymbol | refreshSetsIsLoadingAndUpdatesSymbols | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `refreshSetsIsLoadingAndUpdatesSymbols` |
| 4 | EditorDocumentSymbol | clearResetsState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `clearResetsState` |
| 5 | EditorDocumentSymbol | resetDoesNotClearSymbols | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resetDoesNotClearSymbols` |
| 6 | EditorDocumentSymbol | applySymbolsUpdatesSymbolsList | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applySymbolsUpdatesSymbolsList` |
| 7 | EditorDocumentSymbol | activeItemsReturnsCorrectItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeItemsReturnsCorrectItems` |
| 8 | EditorDocumentSymbol | activeItemsReturnsEmptyForOutOfRange | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `activeItemsReturnsEmptyForOutOfRange` |
| 9 | EditorDocumentSymbol | activePathIDsReturnsCorrectIDs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activePathIDsReturnsCorrectIDs` |
| 10 | EditorDocumentSymbol | activeAncestorIDsReturnsCorrectSet | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeAncestorIDsReturnsCorrectSet` |
| 11 | EditorDocumentSymbol | handlesNestedSymbols | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `handlesNestedSymbols` |
| 12 | EditorDocumentSymbol | initializationFromDocumentSymbol | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initializationFromDocumentSymbol` |
| 13 | EditorDocumentSymbol | initializationWithPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initializationWithPath` |
| 14 | EditorDocumentSymbol | initializationWithChildren | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initializationWithChildren` |
| 15 | EditorDocumentSymbol | lineAndColumnProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineAndColumnProperties` |
| 16 | EditorDocumentSymbol | iconSymbolForDifferentKinds | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `iconSymbolForDifferentKinds` |
| 17 | EditorDocumentSymbol | iconSymbolDefaultForUnknownKind | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `iconSymbolDefaultForUnknownKind` |
| 18 | EditorDocumentSymbol | containsLineInRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `containsLineInRange` |
| 19 | EditorDocumentSymbol | activePathForLineInRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activePathForLineInRange` |
| 20 | EditorDocumentSymbol | activePathReturnsNilForOutOfRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activePathReturnsNilForOutOfRange` |
| 21 | EditorDocumentSymbol | activePathWithChildren | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activePathWithChildren` |
| 22 | EditorDocumentSymbol | activeItemsForLineInRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeItemsForLineInRange` |
| 23 | EditorDocumentSymbol | activeItemsWithNestedChildren | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeItemsWithNestedChildren` |
| 24 | EditorDocumentSymbol | equality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `equality` |
| 25 | EditorDocumentSymbol | inequality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `inequality` |
| 26 | EditorKernelCoverageAdditional | findMatchingBracketAtOpenAndClosePositions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findMatchingBracketAtOpenAndClosePositions` |
| 27 | EditorKernelCoverageAdditional | findMatchingBracketRejectsInvalidCursor | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `findMatchingBracketRejectsInvalidCursor` |
| 28 | EditorKernelCoverageAdditional | shouldAutoCloseRespectsStringAndCommentContexts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shouldAutoCloseRespectsStringAndCommentContexts` |
| 29 | EditorKernelCoverageAdditional | shouldAutoSurroundAndAutoClosingEdit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shouldAutoSurroundAndAutoClosingEdit` |
| 30 | EditorKernelCoverageAdditional | smartIndentEnterProducesIndentedNewlines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `smartIndentEnterProducesIndentedNewlines` |
| 31 | EditorKernelCoverageAdditional | smartIndentTabAndBacktabAdjustSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `smartIndentTabAndBacktabAdjustSelections` |
| 32 | EditorKernelCoverageAdditional | verticalMotionUsesDesiredColumnAndClamps | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `verticalMotionUsesDesiredColumnAndClamps` |
| 33 | EditorKernelCoverageAdditional | lineEndHandlesCRLFAndPlainLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineEndHandlesCRLFAndPlainLines` |
| 34 | EditorKernelCoverageAdditional | smartHomeTogglesBetweenContentAndColumnZero | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `smartHomeTogglesBetweenContentAndColumnZero` |
| 35 | EditorKernelCoverageAdditional | paragraphMotionMovesBetweenBlocks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `paragraphMotionMovesBetweenBlocks` |
| 36 | EditorKernelCoverageAdditional | leftRightMotionClampBoundaries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `leftRightMotionClampBoundaries` |
| 37 | EditorKernelCoverageAdditional | minimapPolicyTitlesAndDetails | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `minimapPolicyTitlesAndDetails` |
| 38 | EditorKernelCoverageAdditional | largeFileModeThresholdsAndFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `largeFileModeThresholdsAndFlags` |
| 39 | EditorKernelCoverageAdditional | longLineDetectorFindsOnlyLinesOverLimit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `longLineDetectorFindsOnlyLinesOverLimit` |
| 40 | EditorKernelCoverageAdditional | viewportRenderControllerClampsRenderRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `viewportRenderControllerClampsRenderRange` |
| 41 | EditorKernelCoverageAdditional | textInputPlanProducesBracketAutoClosing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textInputPlanProducesBracketAutoClosing` |
| 42 | EditorKernelCoverageAdditional | textInputPlanFallsThroughForPlainCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textInputPlanFallsThroughForPlainCharacters` |
| 43 | EditorKernelCoverageAdditional | textInputPlanMultiCursorAutoClosing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textInputPlanMultiCursorAutoClosing` |
| 44 | EditorKernelCoverageAdditional | newlineAndTabPlansUseSmartIndent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `newlineAndTabPlansUseSmartIndent` |
| 45 | EditorKernelCoverageAdditional | stateTransitionsTogglePanelAndQueries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `stateTransitionsTogglePanelAndQueries` |
| 46 | EditorKernelCoverageAdditional | matchesResultAndIndexNavigation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `matchesResultAndIndexNavigation` |
| 47 | EditorKernelCoverageAdditional | replaceTransactionsUseSelectedMatchAndReplaceAll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceTransactionsUseSelectedMatchAndReplaceAll` |
| 48 | EditorKernelCoverageAdditional | stateAndRangeHelpers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `stateAndRangeHelpers` |
| 49 | EditorKernelCoverageAdditional | occurrenceSearchAndSessionFlow | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `occurrenceSearchAndSessionFlow` |
| 50 | EditorKernelCoverageAdditional | resolvedContextReusesMatchingSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolvedContextReusesMatchingSession` |
| 51 | EditorKernelCoverageAdditional | replacementAndOperationResultsBuildTransactions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replacementAndOperationResultsBuildTransactions` |
| 52 | EditorKernelCoverageAdditional | textEditTransactionRemapsCurrentSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textEditTransactionRemapsCurrentSelections` |
| 53 | EditorKernelCoverageAdditional | inputEditTransactionValidatesRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `inputEditTransactionValidatesRanges` |
| 54 | EditorKernelCoverageAdditional | completionEditCombinesAdditionalEditsAndPositionsCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `completionEditCombinesAdditionalEditsAndPositionsCursor` |
| 55 | EditorKernelCoverageAdditional | snippetEditBuildsSessionWithRemappedPlaceholderRanges | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snippetEditBuildsSessionWithRemappedPlaceholderRanges` |
| 56 | EditorKernelCoverageAdditional | commitPayloadCountsLinesAndMapsSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commitPayloadCountsLinesAndMapsSelections` |
| 57 | EditorKernelCoverageAdditional | saveNowIfNeededRunsOnlyWhenDirty | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveNowIfNeededRunsOnlyWhenDirty` |
| 58 | EditorKernelCoverageAdditional | saveNowSkipsWhileSaving | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveNowSkipsWhileSaving` |
| 59 | EditorKernelCoverageAdditional | prepareAndSaveNowWithoutContentOrURLDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `prepareAndSaveNowWithoutContentOrURLDoesNothing` |
| 60 | EditorKernelCoverageAdditional | jumpShowsStatusAndPerforms | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `jumpShowsStatusAndPerforms` |
| 61 | EditorKernelCoverageAdditional | promptRenameHonorsCancelledPromptAndEditability | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `promptRenameHonorsCancelledPromptAndEditability` |
| 62 | EditorKernelCoverageAdditional | renameReportsFailureWhenServerReturnsNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renameReportsFailureWhenServerReturnsNothing` |
| 63 | EditorKernel | textInputControllerBuildsBracketAndIndentPlans | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textInputControllerBuildsBracketAndIndentPlans` |
| 64 | EditorKernel | bracketAndIndentPoliciesHandleLanguageAndOutdentRules | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bracketAndIndentPoliciesHandleLanguageAndOutdentRules` |
| 65 | EditorKernel | inputCommandControllerBuildsLineEditAndCursorPlans | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `inputCommandControllerBuildsLineEditAndCursorPlans` |
| 66 | EditorKernel | callHierarchyControllerPreparesCoordinatesAndOpensOnlyWhenRootExists | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `callHierarchyControllerPreparesCoordinatesAndOpensOnlyWhenRootExists` |
| 67 | EditorKernel | configModelsNormalizeScopesAndApplyOverrides | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `configModelsNormalizeScopesAndApplyOverrides` |
| 68 | EditorKernel | configPersistencePolicyResolvesScopesAndEncodesOverrides | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `configPersistencePolicyResolvesScopesAndEncodesOverrides` |
| 69 | EditorKernel | referenceResultBuildsStableIdentifiersFromCanonicalPaths | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `referenceResultBuildsStableIdentifiersFromCanonicalPaths` |
| 70 | EditorKernel | editorReferenceResultBuildsStableIdentifiersFromCanonicalPaths | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `editorReferenceResultBuildsStableIdentifiersFromCanonicalPaths` |
| 71 | EditorKernel | foldingStateTracksCollapsedRangesAndEmptyState | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `foldingStateTracksCollapsedRangesAndEmptyState` |
| 72 | EditorKernel | semanticModelsPreserveSeverityReasonAndProblemProjection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticModelsPreserveSeverityReasonAndProblemProjection` |
| 73 | EditorKernel | panelSessionStateDefaultsAndSnapshotStayInSync | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `panelSessionStateDefaultsAndSnapshotStayInSync` |
| 74 | EditorKernel | projectContextModelsExposeStatusDescriptionsAndSnapshotFields | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `projectContextModelsExposeStatusDescriptionsAndSnapshotFields` |
| 75 | EditorKernel | configFileStorePersistsAndRemovesValues | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `configFileStorePersistsAndRemovesValues` |
| 76 | EditorKernel | configFileStoreQuarantinesCorruptSettingsAndRecovers | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `configFileStoreQuarantinesCorruptSettingsAndRecovers` |
| 77 | EditorKernel | saveControllerBuildsPipelineOptionsAndClearsSavedState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveControllerBuildsPipelineOptionsAndClearsSavedState` |
| 78 | EditorKernel | saveControllerStopsWhenCurrentFileChangesDuringDeferredActions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveControllerStopsWhenCurrentFileChangesDuringDeferredActions` |
| 79 | EditorKernel | formattingControllerFormatsAndPreparesSaveText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `formattingControllerFormatsAndPreparesSaveText` |
| 80 | EditorKernel | commandSuggestionPolicyDeduplicatesAndTracksRecents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandSuggestionPolicyDeduplicatesAndTracksRecents` |
| 81 | EditorKernel | commandRouterBridgeMapsRegistryCommandsAndFallsBackToLegacy | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandRouterBridgeMapsRegistryCommandsAndFallsBackToLegacy` |
| 82 | EditorKernel | commandRouterBridgeRegistersLegacySuggestionsAndMapsContext | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandRouterBridgeRegistersLegacySuggestionsAndMapsContext` |
| 83 | EditorKernel | externalFileControllerTracksConflictsAndReloadThresholds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileControllerTracksConflictsAndReloadThresholds` |
| 84 | EditorKernel | externalFileControllerLoadsAndAppliesExternalText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileControllerLoadsAndAppliesExternalText` |
| 85 | EditorKernel | cursorMotionWordAndLineBehaviorsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `cursorMotionWordAndLineBehaviorsRemainStable` |
| 86 | EditorKernel | cursorDeleteWordLeftReturnsExpectedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorDeleteWordLeftReturnsExpectedRange` |
| 87 | EditorKernel | cursorWordMotionClampsStaleLocations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorWordMotionClampsStaleLocations` |
| 88 | EditorKernel | cursorLineAndParagraphMotionClampNegativeLocations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorLineAndParagraphMotionClampNegativeLocations` |
| 89 | EditorKernel | snippetParserSeedsRepeatedPlaceholdersAndImplicitExit | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snippetParserSeedsRepeatedPlaceholdersAndImplicitExit` |
| 90 | EditorKernel | snippetParserSupportsMultiDigitShorthandPlaceholders | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snippetParserSupportsMultiDigitShorthandPlaceholders` |
| 91 | EditorKernel | multiCursorEditEngineInsertDeleteAndOutdentBehaviorsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `multiCursorEditEngineInsertDeleteAndOutdentBehaviorsRemainStable` |
| 92 | EditorKernel | multiCursorEditEngineKeepsIndentedLineSelectionsInBounds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorEditEngineKeepsIndentedLineSelectionsInBounds` |
| 93 | EditorKernel | multiCursorEditEngineClampsOverflowingSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorEditEngineClampsOverflowingSelections` |
| 94 | EditorKernel | textEditApplierHandlesMultipleEditsAndRejectsInvalidRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `textEditApplierHandlesMultipleEditsAndRejectsInvalidRanges` |
| 95 | EditorKernel | editorSelectionSetNormalizesOrderingAndSupportsMultiCursorRoundTrip | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `editorSelectionSetNormalizesOrderingAndSupportsMultiCursorRoundTrip` |
| 96 | EditorKernel | editorSelectionSetMutationHelpersRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `editorSelectionSetMutationHelpersRemainStable` |
| 97 | EditorKernel | textEditTransactionBuilderMapsUnicodeOffsetsAndRejectsInvalidLines | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `textEditTransactionBuilderMapsUnicodeOffsetsAndRejectsInvalidLines` |
| 98 | EditorKernel | multiCursorTransactionBuilderDeleteBackwardBuildsExpectedReplacements | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorTransactionBuilderDeleteBackwardBuildsExpectedReplacements` |
| 99 | EditorKernel | findReplaceTransactionBuilderPreservesCaseAndSelectionUpdate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceTransactionBuilderPreservesCaseAndSelectionUpdate` |
| 100 | EditorKernel | findReplaceTransactionBuilderReplaceAllAndPreviewRespectCurrentSemantics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceTransactionBuilderReplaceAllAndPreviewRespectCurrentSemantics` |
| 101 | EditorKernel | findReplaceControllerMatchesRespectWordBoundariesAndSelectionScopes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceControllerMatchesRespectWordBoundariesAndSelectionScopes` |
| 102 | EditorKernel | findReplaceControllerMergesOverlappingSelectionScopesInDocumentOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceControllerMergesOverlappingSelectionScopesInDocumentOrder` |
| 103 | EditorKernel | findReplaceControllerPrefersCurrentOrNextMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceControllerPrefersCurrentOrNextMatch` |
| 104 | EditorKernel | findReplaceControllerTreatsStaleSelectedIndexAsNoSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceControllerTreatsStaleSelectedIndexAsNoSelection` |
| 105 | EditorKernel | findControllerStateAndMatchUpdatesRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `findControllerStateAndMatchUpdatesRemainStable` |
| 106 | EditorKernel | findReplaceStateControllerPreservesOptionsAndResultMetadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceStateControllerPreservesOptionsAndResultMetadata` |
| 107 | EditorKernel | quickOpenFilePolicyResolvesProjectRelativePathsAndParentLabels | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `quickOpenFilePolicyResolvesProjectRelativePathsAndParentLabels` |
| 108 | EditorKernel | quickOpenFilePolicyRejectsSiblingProjectWithSharedPrefix | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `quickOpenFilePolicyRejectsSiblingProjectWithSharedPrefix` |
| 109 | EditorKernel | quickOpenFilePolicyTrimsCopiedProjectRootPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `quickOpenFilePolicyTrimsCopiedProjectRootPath` |
| 110 | EditorKernel | quickOpenFilePolicyMatchesFuzzyQueriesAndEngineeringFiles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `quickOpenFilePolicyMatchesFuzzyQueriesAndEngineeringFiles` |
| 111 | EditorKernel | quickOpenFilePolicyMergesAndOrdersCandidates | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `quickOpenFilePolicyMergesAndOrdersCandidates` |
| 112 | EditorKernel | saveParticipantControllerTrimsTrailingWhitespaceAndPreservesCRLF | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveParticipantControllerTrimsTrailingWhitespaceAndPreservesCRLF` |
| 113 | EditorKernel | savePipelineControllerAppliesFormattingAndDeferredActions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `savePipelineControllerAppliesFormattingAndDeferredActions` |
| 114 | EditorKernel | statusMessageCatalogBuildsExpectedMessages | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `statusMessageCatalogBuildsExpectedMessages` |
| 115 | EditorKernel | stateSupportTypesAndOverlayModelsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `stateSupportTypesAndOverlayModelsRemainStable` |
| 116 | EditorKernel | gutterDecorationModelsPreserveKindsAndDefaults | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `gutterDecorationModelsPreserveKindsAndDefaults` |
| 117 | EditorKernel | undoControllerAndManagerMaintainUndoRedoStacks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `undoControllerAndManagerMaintainUndoRedoStacks` |
| 118 | EditorKernel | editorBufferAppliesTransactionsAndPreservesSelectionPassThrough | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `editorBufferAppliesTransactionsAndPreservesSelectionPassThrough` |
| 119 | EditorKernel | editorBufferRejectsInvalidRangeWithoutMutatingState | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `editorBufferRejectsInvalidRangeWithoutMutatingState` |
| 120 | EditorKernel | lineEditingControllerSupportsDeleteInsertSortAndTranspose | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineEditingControllerSupportsDeleteInsertSortAndTranspose` |
| 121 | EditorKernel | lineEditingControllerPreservesCRLFLineEndings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineEditingControllerPreservesCRLFLineEndings` |
| 122 | EditorKernel | lineEditingControllerMovesLineDownWithoutAddingTrailingNewline | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineEditingControllerMovesLineDownWithoutAddingTrailingNewline` |
| 123 | EditorKernel | lineEditingControllerPreservesAdjacentMultiCursorsWhenCopyingLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineEditingControllerPreservesAdjacentMultiCursorsWhenCopyingLines` |
| 124 | EditorKernel | lineEditingControllerRejectsNonContiguousMultiCursorLineMoves | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `lineEditingControllerRejectsNonContiguousMultiCursorLineMoves` |
| 125 | EditorKernel | lineEditingControllerRejectsStaleSelectionsWithoutCrashing | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `lineEditingControllerRejectsStaleSelectionsWithoutCrashing` |
| 126 | EditorKernel | commandRegistryFiltersAndExecutesCommandsByContext | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandRegistryFiltersAndExecutesCommandsByContext` |
| 127 | EditorKernel | transactionControllerBuildsCompletionAndCommitPayloads | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `transactionControllerBuildsCompletionAndCommitPayloads` |
| 128 | EditorKernel | transactionControllerRejectsInvalidEditRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `transactionControllerRejectsInvalidEditRanges` |
| 129 | EditorKernel | editorPerformanceCollectsSummariesAndSlowEvents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `editorPerformanceCollectsSummariesAndSlowEvents` |
| 130 | EditorKernel | editorPerformanceRecentSlowEventsClampsNonPositiveLimits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `editorPerformanceRecentSlowEventsClampsNonPositiveLimits` |
| 131 | EditorKernel | externalFileReloadPolicyChoosesConflictOrApplyBasedOnDirtyState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileReloadPolicyChoosesConflictOrApplyBasedOnDirtyState` |
| 132 | EditorKernel | externalFileWorkflowControllerDelegatesPollingAndConflictRegistration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileWorkflowControllerDelegatesPollingAndConflictRegistration` |
| 133 | EditorKernel | saveWorkflowPolicyGuardsAutosaveAndDuplicateSaveRuns | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveWorkflowPolicyGuardsAutosaveAndDuplicateSaveRuns` |
| 134 | EditorKernel | editorCommandCategoryAndPresentationRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `editorCommandCategoryAndPresentationRemainStable` |
| 135 | EditorKernel | editorCommandPresentationToleratesDuplicateSuggestionIDs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `editorCommandPresentationToleratesDuplicateSuggestionIDs` |
| 136 | EditorKernel | editorCommandPresentationFiltersByShortcutAndCategoryScope | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `editorCommandPresentationFiltersByShortcutAndCategoryScope` |
| 137 | EditorKernel | quickOpenQueryParserParsesScopedQueries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `quickOpenQueryParserParsesScopedQueries` |
| 138 | EditorKernel | quickOpenQueryParserDefaultsToFileSearchForPlainQuery | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `quickOpenQueryParserDefaultsToFileSearchForPlainQuery` |
| 139 | EditorKernel | largeFileModeThresholdsAndFeatureFlagsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `largeFileModeThresholdsAndFeatureFlagsRemainStable` |
| 140 | EditorKernel | lineOffsetTableSupportsUnicodeAndBounds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineOffsetTableSupportsUnicodeAndBounds` |
| 141 | EditorKernel | longLineDetectorAndMinimapPolicyRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `longLineDetectorAndMinimapPolicyRemainStable` |
| 142 | EditorKernel | renderedRangePolicyFiltersOffsetsAndMatches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renderedRangePolicyFiltersOffsetsAndMatches` |
| 143 | EditorKernel | viewportFeaturePolicyRemainsStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `viewportFeaturePolicyRemainsStable` |
| 144 | EditorKernel | runtimeAvailabilityPolicyClampsViewportAndClearDecisions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `runtimeAvailabilityPolicyClampsViewportAndClearDecisions` |
| 145 | EditorKernel | inlineRenameStatePreviewFlagsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `inlineRenameStatePreviewFlagsRemainStable` |
| 146 | EditorKernel | renamePolicyNormalizesInputAndFormatsSummary | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renamePolicyNormalizesInputAndFormatsSummary` |
| 147 | EditorKernel | workspaceEditSummaryBuilderSummarizesCurrentAndExternalEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceEditSummaryBuilderSummarizesCurrentAndExternalEdits` |
| 148 | EditorKernel | workspaceEditSummaryRejectsSiblingProjectWithSharedPrefix | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `workspaceEditSummaryRejectsSiblingProjectWithSharedPrefix` |
| 149 | EditorKernel | workspaceEditSummaryUsesUnescapedFileURLsForLabels | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `workspaceEditSummaryUsesUnescapedFileURLsForLabels` |
| 150 | EditorKernel | workspaceEditControllerAppliesDocumentAndFileOperations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceEditControllerAppliesDocumentAndFileOperations` |
| 151 | EditorKernel | workspaceEditControllerAppliesUnescapedExternalFileURLs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceEditControllerAppliesUnescapedExternalFileURLs` |
| 152 | EditorKernel | workspaceEditControllerAppliesTextEditsToFiles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceEditControllerAppliesTextEditsToFiles` |
| 153 | EditorKernel | workspaceEditControllerAppliesTextEditsToUTF16Files | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceEditControllerAppliesTextEditsToUTF16Files` |
| 154 | EditorKernel | saveStateAndControllerRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `saveStateAndControllerRemainStable` |
| 155 | EditorKernel | appearanceAndDocumentReplaceControllersRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `appearanceAndDocumentReplaceControllersRemainStable` |
| 156 | EditorKernel | multiCursorStateAndStateControllerRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `multiCursorStateAndStateControllerRemainStable` |
| 157 | EditorKernel | multiCursorMatcherAndSearchControllerRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `multiCursorMatcherAndSearchControllerRemainStable` |
| 158 | EditorKernel | multiCursorMatcherRejectsInvalidSelectionRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `multiCursorMatcherRejectsInvalidSelectionRanges` |
| 159 | EditorKernel | multiCursorWorkflowControllerRemainsStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `multiCursorWorkflowControllerRemainsStable` |
| 160 | EditorKernel | multiCursorControllerBuildsTransactionsAndSessions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorControllerBuildsTransactionsAndSessions` |
| 161 | EditorKernel | shortcutCatalogPolicyFiltersAndDetectsConflicts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shortcutCatalogPolicyFiltersAndDetectsConflicts` |
| 162 | EditorKernel | selectionMappingPolicyNormalizesRangesAndGuardsMultiCursorLoss | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `selectionMappingPolicyNormalizesRangesAndGuardsMultiCursorLoss` |
| 163 | EditorKernel | peekControllerBuildsDefinitionPresentationFromCurrentBuffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekControllerBuildsDefinitionPresentationFromCurrentBuffer` |
| 164 | EditorKernel | peekControllerAcceptsUnescapedFileURLs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekControllerAcceptsUnescapedFileURLs` |
| 165 | EditorKernel | peekControllerReadsExternalUTF16Previews | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekControllerReadsExternalUTF16Previews` |
| 166 | EditorKernel | peekControllerRejectsSiblingProjectWithSharedPrefix | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `peekControllerRejectsSiblingProjectWithSharedPrefix` |
| 167 | EditorKernel | settingsQuickOpenPolicyFiltersAndSortsMatchingItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `settingsQuickOpenPolicyFiltersAndSortsMatchingItems` |
| 168 | EditorKernel | workspaceSearchPolicyParsesRipgrepOutputAndFormatsMarkdown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceSearchPolicyParsesRipgrepOutputAndFormatsMarkdown` |
| 169 | EditorKernel | workspaceSearchPolicyRejectsSiblingProjectWithSharedPrefix | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `workspaceSearchPolicyRejectsSiblingProjectWithSharedPrefix` |
| 170 | EditorKernel | workspaceSearchControllerHandlesEmptyQueryAndExportsMarkdown | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `workspaceSearchControllerHandlesEmptyQueryAndExportsMarkdown` |
| 171 | EditorKernel | workspaceSearchControllerHandlesLargeRipgrepOutput | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceSearchControllerHandlesLargeRipgrepOutput` |
| 172 | EditorKernel | workspaceSearchControllerSkipsBuildDirectory | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceSearchControllerSkipsBuildDirectory` |
| 173 | EditorKernel | statusToastPolicyNormalizesDurationsByLevel | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `statusToastPolicyNormalizesDurationsByLevel` |
| 174 | EditorKernel | saveWorkflowControllerRunsOnlyWhenSaveIsNeeded | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveWorkflowControllerRunsOnlyWhenSaveIsNeeded` |
| 175 | EditorKernel | documentSymbolItemBuildsTreePathsAndIcons | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `documentSymbolItemBuildsTreePathsAndIcons` |
| 176 | EditorKernel | scrollStateDefaultsAndStoresViewportOrigin | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `scrollStateDefaultsAndStoresViewportOrigin` |
| 177 | EditorKernel | lspRequestPipelineTracksGenerationCancellationAndLatestApply | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lspRequestPipelineTracksGenerationCancellationAndLatestApply` |
| 178 | EditorKernel | panelModelsAndControllerToggleExclusivePanelsAndMetadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelModelsAndControllerToggleExclusivePanelsAndMetadata` |
| 179 | EditorKernel | panelCommandControllerTogglesAndClosesRemainingPanels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelCommandControllerTogglesAndClosesRemainingPanels` |
| 180 | EditorKernel | findReplaceStateControllerWithoutExistingStateUsesDefaults | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `findReplaceStateControllerWithoutExistingStateUsesDefaults` |
| 181 | EditorKernel | panelVisibilityPolicyPresentsExclusiveBottomPanels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelVisibilityPolicyPresentsExclusiveBottomPanels` |
| 182 | EditorKernel | panelVisibilityPolicySelectsMatchingDiagnosticAcrossSingleAndMultiLineRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelVisibilityPolicySelectsMatchingDiagnosticAcrossSingleAndMultiLineRanges` |
| 183 | EditorKernel | panelDataPolicyKeepsOnlyVisibleWorkspaceSearchState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelDataPolicyKeepsOnlyVisibleWorkspaceSearchState` |
| 184 | EditorKernel | panelDataPolicyDropsReferenceSelectionWhenResultDisappears | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelDataPolicyDropsReferenceSelectionWhenResultDisappears` |
| 185 | EditorKernel | fileWatcherControllerDelegatesSetupAndCleanup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fileWatcherControllerDelegatesSetupAndCleanup` |
| 186 | EditorKernel | sessionItemModelsPreserveIDsAndDefaultTitles | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `sessionItemModelsPreserveIDsAndDefaultTitles` |
| 187 | EditorKernel | packageManifestSyntaxParsesDependenciesAndHoverMarkdown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `packageManifestSyntaxParsesDependenciesAndHoverMarkdown` |
| 188 | EditorKernel | packageManifestSyntaxIgnoresParenthesesInsideStringLiterals | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `packageManifestSyntaxIgnoresParenthesesInsideStringLiterals` |
| 189 | EditorKernel | stringPreviewLinesReturnsExpectedPrefixesAndSuffixes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `stringPreviewLinesReturnsExpectedPrefixesAndSuffixes` |
| 190 | EditorTextDiffEngine | 相同文本产生空 diff | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `identicalTextsProduceEmptyDiff` |
| 191 | EditorTextDiffEngine | 空文本到内容为纯新增 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `emptyToContentIsPureAddition` |
| 192 | EditorTextDiffEngine | 内容到空文本为纯删除 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `contentToEmptyIsPureRemoval` |
| 193 | EditorTextDiffEngine | 单行修改产生 removed + added 对 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `singleLineModification` |
| 194 | EditorTextDiffEngine | 相距较远的变更切分为多个 hunk | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `distantChangesSplitIntoHunks` |
| 195 | EditorTextDiffEngine | 相距较近的变更合并为一个 hunk | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `nearbyChangesMergeIntoOneHunk` |
| 196 | EditorTextDiffEngine | 行号映射：旧行号与新行号各自连续正确 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineNumbersMapCorrectly` |
| 197 | EditorTextDiffEngine | CRLF 与 LF 混合输入可比较（行尾 CR 归一化） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `crlfInputsNormalize` |
| 198 | EditorTextDiffEngine | 同输入必得同输出（确定性） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `deterministicOutput` |
| 199 | EditorTextDiffEngine | 尾随换行差异不产生空行 diff | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trailingNewlineHandling` |
| 200 | EditorLSPActionPolicy | language id mapping is case-insensitive | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `languageIDMapping` |
| 201 | EditorLSPActionPolicy | jump kind maps to status message key | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `statusMessageKeyMapping` |
| 202 | EditorLSPActionPolicy | reference results sort by path line column | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `referenceResultSorting` |
| 203 | EditorLSPActionPolicy | reference results accept unescaped file URLs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `referenceResultsAcceptUnescapedFileURLs` |
| 204 | EditorLSPActionPolicy | reference display paths reject sibling projects with shared prefixes | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `referenceResultDisplayPathRejectsSiblingProjectPrefix` |
| 205 | EditorNavigationController | reference request resolves to reference target | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveReferenceRequest` |
| 206 | EditorNavigationController | diagnostic cursor position includes selection range | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorPositionsForDiagnostic` |
| 207 | EditorNavigationController | highlighted definition target expands to full line | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolvedDefinitionTargetHighlightLine` |
| 208 | EditorOpenItemCommandController | workspace symbol command resolves navigation and closes symbol search | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveWorkspaceSymbolCommand` |
| 209 | EditorOpenItemCommandController | workspace symbol command accepts unescaped file URLs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveWorkspaceSymbolCommandWithUnescapedFileURL` |
| 210 | EditorOpenItemCommandController | problem command keeps diagnostic and opens problems panel | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveProblemCommand` |
| 211 | EditorOpenItemCommandController | workspace symbol command with invalid URI resolves to nil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `resolveWorkspaceSymbolCommandWithInvalidURI` |
| 212 | EditorOpenItemCommandController | reference command resolves navigation and opens references panel | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveReferenceCommand` |
| 213 | EditorOpenItemCommandController | call hierarchy command resolves navigation without bottom panel | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveCallHierarchyCommand` |
| 214 | EditorOpenItemCommandController | document symbol command resolves cursor position only | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolveDocumentSymbolCommand` |
| 215 | EditorSemanticModels | workspaceFolderInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceFolderInitialization` |
| 216 | EditorSemanticModels | workspaceFolderEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceFolderEquality` |
| 217 | EditorSemanticModels | semanticPreflightStrengthCases | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticPreflightStrengthCases` |
| 218 | EditorSemanticModels | semanticAvailabilitySeverityRawValues | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticAvailabilitySeverityRawValues` |
| 219 | EditorSemanticModels | semanticAvailabilityReasonInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticAvailabilityReasonInitialization` |
| 220 | EditorSemanticModels | semanticAvailabilityReasonWithoutSuggestion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticAvailabilityReasonWithoutSuggestion` |
| 221 | EditorSemanticModels | semanticAvailabilityReasonEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticAvailabilityReasonEquality` |
| 222 | EditorSemanticModels | semanticAvailabilityReportInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticAvailabilityReportInitialization` |
| 223 | EditorSemanticModels | semanticAvailabilityReportEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `semanticAvailabilityReportEmpty` |
| 224 | EditorSemanticModels | semanticAvailabilityReportEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticAvailabilityReportEquality` |
| 225 | EditorSemanticModels | languageFeatureErrorInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `languageFeatureErrorInitialization` |
| 226 | EditorSemanticModels | languageFeatureErrorWithoutSuggestion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `languageFeatureErrorWithoutSuggestion` |
| 227 | EditorSemanticModels | languageFeatureErrorEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `languageFeatureErrorEquality` |
| 228 | EditorSemanticModels | languageFeatureErrorLocalizedError | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `languageFeatureErrorLocalizedError` |
| 229 | EditorSemanticModels | semanticProblemInitializationDirect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticProblemInitializationDirect` |
| 230 | EditorSemanticModels | semanticProblemInitializationFromReason | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticProblemInitializationFromReason` |
| 231 | EditorSemanticModels | semanticProblemEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticProblemEquality` |
| 232 | EditorSemanticModels | semanticProblemFromReasonEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticProblemFromReasonEquality` |
| 233 | EditorSemanticModels | semanticProblemIdentifiable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `semanticProblemIdentifiable` |
| 234 | EditorSnippetSession | placeholderGroupInitialization | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `placeholderGroupInitialization` |
| 235 | EditorSnippetSession | placeholderGroupEquality | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `placeholderGroupEquality` |
| 236 | EditorSnippetSession | snippetSessionInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `snippetSessionInitialization` |
| 237 | EditorSnippetSession | currentGroupReturnsActiveGroup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `currentGroupReturnsActiveGroup` |
| 238 | EditorSnippetSession | currentGroupReturnsNilWhenIndexOutOfRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `currentGroupReturnsNilWhenIndexOutOfRange` |
| 239 | EditorSnippetSession | currentGroupReturnsNilWhenGroupsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `currentGroupReturnsNilWhenGroupsEmpty` |
| 240 | EditorSnippetSession | snippetSessionEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `snippetSessionEquality` |
| 241 | EditorSnippetSession | snippetSessionInequality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `snippetSessionInequality` |
| 242 | EditorSnippetSession | multiplePlaceholderGroups | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `multiplePlaceholderGroups` |
| 243 | EditorStatusMessage | externalFileChangedOnDiskWithFileName | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileChangedOnDiskWithFileName` |
| 244 | EditorStatusMessage | externalFileChangedOnDiskWithoutFileName | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileChangedOnDiskWithoutFileName` |
| 245 | EditorStatusMessage | externalFileChangedOnDiskWithEmptyFileName | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `externalFileChangedOnDiskWithEmptyFileName` |
| 246 | EditorStatusMessage | externalFileChangedOnDiskForProjectFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileChangedOnDiskForProjectFile` |
| 247 | EditorStatusMessage | externalFileChangedOnDiskForProjectFileWithFileName | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileChangedOnDiskForProjectFileWithFileName` |
| 248 | EditorStatusMessage | projectFileSaveConfirmation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `projectFileSaveConfirmation` |
| 249 | EditorStatusMessage | saveFailedWithDetail | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveFailedWithDetail` |
| 250 | EditorStatusMessage | saveFailedWithoutDetail | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveFailedWithoutDetail` |
| 251 | EditorStatusMessage | saveFailedWithEmptyDetail | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `saveFailedWithEmptyDetail` |
| 252 | EditorStatusMessage | fileNotFound | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fileNotFound` |
| 253 | EditorStatusMessage | formattingUnavailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `formattingUnavailable` |
| 254 | EditorStatusMessage | languageFeatureUnavailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `languageFeatureUnavailable` |
| 255 | EditorStatusMessage | idleStateIcon | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `idleStateIcon` |
| 256 | EditorStatusMessage | editingStateIcon | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `editingStateIcon` |
| 257 | EditorStatusMessage | savingStateIcon | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `savingStateIcon` |
| 258 | EditorStatusMessage | savedStateIcon | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `savedStateIcon` |
| 259 | EditorStatusMessage | conflictStateIcon | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `conflictStateIcon` |
| 260 | EditorStatusMessage | errorStateIcon | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `errorStateIcon` |
| 261 | EditorStatusMessage | stateEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `stateEquality` |
| 262 | EditorStatusMessage | stateInequality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `stateInequality` |
| 263 | EditorStatusMessage | applySaveSuccessCallsAllCallbacks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applySaveSuccessCallsAllCallbacks` |
| 264 | EditorStatusMessage | applySaveFailureSetsErrorState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applySaveFailureSetsErrorState` |
| 265 | EditorStatusMessage | applyMissingFileFailureSetsErrorState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applyMissingFileFailureSetsErrorState` |
| 266 | LSPRequestCache | cache stores and retrieves values | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheStoreAndRetrieve` |
| 267 | LSPRequestCache | cache returns nil for missing keys | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheMissingKey` |
| 268 | LSPRequestCache | cache differentiates by kind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheDifferentiatesByKind` |
| 269 | LSPRequestCache | cache differentiates by position | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheDifferentiatesByPosition` |
| 270 | LSPRequestCache | cache removes specific entry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheRemove` |
| 271 | LSPRequestCache | cache clears all entries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheClear` |
| 272 | LSPRequestCache | cache invalidates by URI | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `cacheInvalidateByURI` |
| 273 | LSPRequestCache | cache removes all entries of specific kind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cacheRemoveByKind` |
| 274 | LSPRequestCache | cache respects generation invalidation | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `cacheGenerationInvalidation` |
| 275 | LSPViewportScheduler | significant viewport change respects threshold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `significantViewportChange` |
| 276 | LSPViewportScheduler | Kind defaultPriority returns correct priority | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `kindDefaultPriority` |
| 277 | LSPViewportScheduler | Kind defaultDebounceMs returns correct values | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `kindDefaultDebounceMs` |
| 278 | LSPViewportScheduler | Priority comparison works correctly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `priorityComparison` |
| 279 | LSPViewportScheduler | cancelAll cancels all tasks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cancelAll` |
| 280 | LSPViewportScheduler | high priority task cancels lower priority tasks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `highPriorityCancelsLower` |
| 281 | LSPViewportScheduler | cancelBelow cancels tasks below specified priority | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cancelBelowPriority` |
| 282 | LSPViewportScheduler | disableCancelLowerPriority prevents cancellation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `disableCancelLowerPriority` |
| 283 | LineOffsetBugVerify | replaceRemovingNewlineWithLongerText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceRemovingNewlineWithLongerText` |
| 284 | LineOffsetBugVerify | equalLengthReplaceRemovingNewline | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `equalLengthReplaceRemovingNewline` |
| 285 | LineOffsetBugVerify | multiLineReplaceInsertingNewlines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiLineReplaceInsertingNewlines` |
| 286 | LineOffsetTableIncremental | initProducesCorrectLineStarts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initProducesCorrectLineStarts` |
| 287 | LineOffsetTableIncremental | initProducesCorrectLineStartsWithEmptyString | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `initProducesCorrectLineStartsWithEmptyString` |
| 288 | LineOffsetTableIncremental | initSingleLineNoTrailingNewline | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initSingleLineNoTrailingNewline` |
| 289 | LineOffsetTableIncremental | initUnicodeContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `initUnicodeContent` |
| 290 | LineOffsetTableIncremental | updateRejectsInvalidEditRangesWithoutChangingTable | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `updateRejectsInvalidEditRangesWithoutChangingTable` |
| 291 | LineOffsetTableIncremental | updateInsertCharacterOnFirstLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateInsertCharacterOnFirstLine` |
| 292 | LineOffsetTableIncremental | updateInsertCharacterOnSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateInsertCharacterOnSecondLine` |
| 293 | LineOffsetTableIncremental | updateDeleteCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateDeleteCharacter` |
| 294 | LineOffsetTableIncremental | updateInsertNewlineAddsLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateInsertNewlineAddsLine` |
| 295 | LineOffsetTableIncremental | updateInsertNewlineAtBeginning | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateInsertNewlineAtBeginning` |
| 296 | LineOffsetTableIncremental | updateInsertMultipleNewlines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateInsertMultipleNewlines` |
| 297 | LineOffsetTableIncremental | updateDeleteNewlineRemovesLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateDeleteNewlineRemovesLine` |
| 298 | LineOffsetTableIncremental | updateEmptyContentInsert | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `updateEmptyContentInsert` |
| 299 | LineOffsetTableIncremental | updateEmptyContentInsertWithNewline | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `updateEmptyContentInsertWithNewline` |
| 300 | LineOffsetTableIncremental | updateInsertAtEndOfDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateInsertAtEndOfDocument` |
| 301 | LineOffsetTableIncremental | lineContainingAfterInsert | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineContainingAfterInsert` |
| 302 | LineOffsetTableIncremental | lineContainingAfterDelete | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineContainingAfterDelete` |
| 303 | LineOffsetTableIncremental | utf16OffsetAfterInsert | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `utf16OffsetAfterInsert` |
| 304 | LineOffsetTableIncremental | updateMatchesFullRebuildForSimpleInsertion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateMatchesFullRebuildForSimpleInsertion` |
| 305 | LineOffsetTableIncremental | updateMatchesFullRebuildForNewlineInsertion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `updateMatchesFullRebuildForNewlineInsertion` |
| 306 | WorkspaceEditFileOperationsCoverage | fileURL rejects non-file input | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `fileURLRejects` |
| 307 | WorkspaceEditFileOperationsCoverage | create honors overwrite and ignoreIfExists | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `createBranches` |
| 308 | WorkspaceEditFileOperationsCoverage | rename moves files and honors options | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renameBranches` |
| 309 | WorkspaceEditFileOperationsCoverage | rename via URI parameters handles missing and existing targets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renameURIParameters` |
| 310 | WorkspaceEditFileOperationsCoverage | delete handles directories and ignoreIfNotExists | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `deleteBranches` |
| 311 | WorkspaceEditFileOperationsCoverage | executor applies create/rename/delete off the main thread | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `executorRoundTrip` |
| 312 | WorkspaceEditFileOperationsCoverage | policy predicates match VS Code semantics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `policyPredicates` |
| 313 | WorkspaceEditFileOperationsCoverage | display names are unique and non-empty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `displayNames` |
| 314 | WorkspaceEditFileOperations | fileURL supports file URI and absolute path | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fileURLParsing` |
| 315 | WorkspaceEditFileOperations | create and delete file operations succeed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `createDeleteOperations` |
| 316 | XCConfigSyntaxCore | tokenize captures include and keys | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `tokenizeContent` |
| 317 | XCConfigSyntaxCore | include directive resolves by cursor location | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `includeDirectiveAtLocation` |
| 318 | XCConfigSyntaxCore | key occurrences reports key and line | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `keyOccurrences` |
| 319 | EditorSaveWorkflowController | 保存按调用方传入的原编码写回，保留 UTF-16 与 BOM | 文件以 UTF-16 写入 | 以 `encoding: .utf16` 执行保存 | 保存后前两字节仍为原 BOM，按 UTF-16 解码得到新内容 | P0 | ✅ 已覆盖 | `performSaveUsesProvidedEncoding` |
| 320 | EditorSaveParticipantController | CR-only 文本已有结尾换行时不再追加，重复保存幂等 | 文本以 `\r` 结尾且开启 insertFinalNewline | 执行保存前处理两次 | 文本不变、`didInsertFinalNewline` 为 false | P0 | ✅ 已覆盖 | `saveParticipantKeepsExistingCRFinalNewline` |
| 321 | EditorSaveWorkflowController | 有未保存改动时才触发立即保存 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `savesNowOnlyWhenDirty` |
| 322 | EditorSaveWorkflowController | 非 verbose 模式不记录日志 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `quietModeSkipsLogging` |
| 323 | EditorSaveWorkflowController | 正在保存时不重复执行保存任务 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `skipsSaveTaskWhileSaving` |
| 324 | EditorSaveWorkflowController | url 为 nil 时不执行保存并记录失败日志 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `performSaveWithoutURL` |
| 325 | EditorSaveWorkflowController | 保存成功时写入文件并推进状态 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `performSaveSucceeds` |
| 326 | EditorSaveWorkflowController | 文件已不存在时报告失败并进入 error 状态 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `performSaveFailsWhenFileMissing` |
| 327 | EditorSaveWorkflowController | 写入失败时报告错误并进入 error 状态 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `performSaveFailsWhenWriteFails` |
| 328 | EditorSaveWorkflowController | prepareAndSaveNow 在内容或文件缺失时直接返回 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `prepareAndSaveNowRequiresContentAndURL` |
| 329 | EditorSaveController | pipelineOptions 透传各开关 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `buildsPipelineOptions` |
| 330 | EditorSaveController | performSave 在文件不存在时走 onMissingFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `performSaveReportsMissingFile` |
| 331 | EditorSaveController | performSave 写入抛错时触发 onFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `performSaveReportsFailure` |
| 332 | EditorSaveController | scheduleSuccessClear 在延迟后清空状态 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `schedulesSuccessClear` |
| 333 | EditorSaveController | cancelSuccessClear 取消待执行的清理 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cancelsSuccessClear` |
| 334 | EditorSaveController | performSave 写入成功后触发 onSuccess | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `performSaveSucceeds` |
| 335 | EditorSaveStateController | 保存成功后按顺序推进各副作用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `appliesSaveSuccess` |
| 336 | EditorSaveStateController | 保存失败时进入 error 状态并同步会话 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `appliesSaveFailure` |
| 337 | EditorSaveStateController | 文件缺失时进入 fileNotFound 错误状态 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `appliesMissingFileFailure` |
| 338 | EditorSaveWorkflowPolicy | 保存状态枚举暴露图标 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `saveStateIcons` |
| 339 | EditorSaveWorkflowPolicy | 策略只按未保存标记与保存中状态判断 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `policyDecisions` |
| 340 | BracketAndIndentCoverage | BracketPair recognises open and close characters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bracketPairMatching` |
| 341 | BracketAndIndentCoverage | defaultForLanguage covers css family and bracket predicates | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultConfigs` |
| 342 | BracketAndIndentCoverage | findMatchingBracket handles nesting and unmatched brackets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findMatchingBracketBranches` |
| 343 | BracketAndIndentCoverage | shouldAutoClose honours string and comment contexts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `autoCloseContexts` |
| 344 | BracketAndIndentCoverage | autoClosingEdit surrounds selections using a close bracket | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `autoSurroundWithCloseBracket` |
| 345 | BracketAndIndentCoverage | autoClosingEdit rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `autoClosingEditInvalid` |
| 346 | BracketAndIndentCoverage | shouldAutoSurround accepts both open and close characters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shouldAutoSurround` |
| 347 | BracketAndIndentCoverage | handleTab / handleBacktab reject out-of-range selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `indentInvalidRanges` |
| 348 | BracketAndIndentCoverage | handleBacktab removes tabs and clamps leading spaces | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `backtabTabIndentation` |
| 349 | BracketAndIndentCoverage | handleTab indents every affected line | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `tabIndentsLines` |
| 350 | BracketAndIndentCoverage | handleTab(at:) and handleEnter fall back to defaults | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `tabAndEnterDefaults` |
| 351 | ConfigQuickOpenAndMiscCoverage | config file store round-trips values and quarantines corrupt files | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `configFileStoreRoundTrip` |
| 352 | ConfigQuickOpenAndMiscCoverage | config file store tolerates unreadable and unwritable locations | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `configFileStoreFailures` |
| 353 | ConfigQuickOpenAndMiscCoverage | config file store swallows quarantine failures | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `configFileStoreQuarantineFailure` |
| 354 | ConfigQuickOpenAndMiscCoverage | config context normalizes paths, languages and override keys | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `configContextNormalization` |
| 355 | ConfigQuickOpenAndMiscCoverage | config persistence policy reads and updates scoped overrides | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `configPersistencePolicy` |
| 356 | ConfigQuickOpenAndMiscCoverage | quick open file policy covers path, priority and icon branches | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `quickOpenFilePolicyBranches` |
| 357 | ConfigQuickOpenAndMiscCoverage | quick open candidates order by score, recency, title then subtitle | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `quickOpenCandidateOrdering` |
| 358 | ConfigQuickOpenAndMiscCoverage | quick open query parser handles empty and scoped queries | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `quickOpenQueryParser` |
| 359 | ConfigQuickOpenAndMiscCoverage | formatting controller reports missing edits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `formattingControllerNoChanges` |
| 360 | ConfigQuickOpenAndMiscCoverage | undo controller covers restoring guard and reset | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `undoControllerBranches` |
| 361 | ConfigQuickOpenAndMiscCoverage | rendered range policy treats out-of-range offsets as rendered | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renderedRangePolicyOutOfBounds` |
| 362 | ConfigQuickOpenAndMiscCoverage | status toast policy clamps durations per level | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `statusToastPolicy` |
| 363 | ConfigQuickOpenAndMiscCoverage | diff hunk exposes change accessors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `diffHunkAccessors` |
| 364 | ConfigQuickOpenAndMiscCoverage | project context status exposes every description | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `projectContextStatus` |
| 365 | ConfigQuickOpenAndMiscCoverage | multi cursor controller exposes range, state and operation helpers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorControllerHelpers` |
| 366 | ConfigQuickOpenAndMiscCoverage | selection set exposes primary and emptiness | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectionSetAccessors` |
| 367 | LanguageActionFacadeCoverage | formatDocument delegates to the formatting controller | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `formatDocumentDelegation` |
| 368 | LanguageActionFacadeCoverage | formatDocument reports when there is nothing to format | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `formatDocumentNoChanges` |
| 369 | LanguageActionFacadeCoverage | prepareSaveFormatting returns nil without edits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `prepareSaveFormatting` |
| 370 | LanguageActionFacadeCoverage | showReferences returns early without a current file | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `showReferencesWithoutFile` |
| 371 | LanguageActionFacadeCoverage | showReferences handles an empty result set | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `showReferencesEmpty` |
| 372 | LanguageActionFacadeCoverage | showReferences bails out when the request generation is stale | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `showReferencesStaleGeneration` |
| 373 | LanguageActionFacadeCoverage | showReferences publishes sorted results | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `showReferencesSuccess` |
| 374 | LanguageActionFacadeCoverage | showReferences stops when the generation changes after mapping | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `showReferencesSecondGuard` |
| 375 | LanguageActionFacadeCoverage | jump ignores NSNotFound selections and otherwise performs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `jumpBranches` |
| 376 | LanguageActionFacadeCoverage | promptRenameSymbol guards preview/editability and cancellation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `promptRenameSymbolBranches` |
| 377 | LanguageActionFacadeCoverage | rename covers missing URI, failed request, no-op and success | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `renameBranches` |
| 378 | LanguageActionFacadeCoverage | openCallHierarchy covers missing file, missing root item and success | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openCallHierarchyBranches` |
| 379 | LanguageActionFacadeCoverage | apply handles documentChanges for the current document | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applyDocumentChanges` |
| 380 | LanguageActionFacadeCoverage | apply counts file operations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applyFileOperations` |
| 381 | LanguageActionFacadeCoverage | summarize counts locations and labels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `summarize` |
| 382 | LanguageActionFacadeCoverage | applyTextEditsToFile writes changes and reports no-ops | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applyTextEditsToFile` |
| 383 | LanguageActionFacadeCoverage | EditorInlineRenameState exposes preview/apply gating | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `inlineRenameState` |
| 384 | LanguageActionFacadeCoverage | TextEditApplier rejects out-of-range positions | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `textEditApplierFailures` |
| 385 | LineEditingAndCursorMotionCoverage | deleteLine adjusts the final range when deleting to end of document | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `deleteLineToEnd` |
| 386 | LineEditingAndCursorMotionCoverage | deleteLine rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `deleteLineInvalidSelections` |
| 387 | LineEditingAndCursorMotionCoverage | deleteLine handles non-adjacent multi selections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `deleteLineMultipleSelections` |
| 388 | LineEditingAndCursorMotionCoverage | insertLineAbove preserves indentation and line ending | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `insertLineAboveIndentation` |
| 389 | LineEditingAndCursorMotionCoverage | insertLineAbove keeps CRLF endings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `insertLineAboveCRLF` |
| 390 | LineEditingAndCursorMotionCoverage | insertLineAbove rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `insertLineAboveInvalid` |
| 391 | LineEditingAndCursorMotionCoverage | insertLineBelow rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `insertLineBelowInvalid` |
| 392 | LineEditingAndCursorMotionCoverage | sortLines supports descending order | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sortLinesDescending` |
| 393 | LineEditingAndCursorMotionCoverage | sortLines drops trailing empty component | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `sortLinesTrailingNewline` |
| 394 | LineEditingAndCursorMotionCoverage | sortLines rejects collapsed or single-line selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `sortLinesRejections` |
| 395 | LineEditingAndCursorMotionCoverage | transpose swaps adjacent characters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `transposeSwaps` |
| 396 | LineEditingAndCursorMotionCoverage | transpose rejects boundary and newline positions | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `transposeRejections` |
| 397 | LineEditingAndCursorMotionCoverage | toggleLineComment removes prefix followed by a space | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toggleCommentRemovesSpacedPrefix` |
| 398 | LineEditingAndCursorMotionCoverage | toggleLineComment removes prefix without trailing space | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toggleCommentRemovesTightPrefix` |
| 399 | LineEditingAndCursorMotionCoverage | toggleLineComment handles disjoint line selections with gaps | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toggleCommentDisjointLines` |
| 400 | LineEditingAndCursorMotionCoverage | toggleLineComment rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `toggleCommentInvalid` |
| 401 | LineEditingAndCursorMotionCoverage | copyLineDown appends a newline when the line has none | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `copyLineDownWithoutLineEnding` |
| 402 | LineEditingAndCursorMotionCoverage | copyLineUp prepends a newline when the line has none | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `copyLineUpWithoutLineEnding` |
| 403 | LineEditingAndCursorMotionCoverage | copyLine rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `copyLineInvalid` |
| 404 | LineEditingAndCursorMotionCoverage | moveLineUp swaps with the line above | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `moveLineUpSwaps` |
| 405 | LineEditingAndCursorMotionCoverage | moveLineUp returns nil at document start | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `moveLineUpAtStart` |
| 406 | LineEditingAndCursorMotionCoverage | moveLine rejects non-contiguous multi selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `moveLineNonContiguous` |
| 407 | LineEditingAndCursorMotionCoverage | moveLine rejects invalid selections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `moveLineInvalid` |
| 408 | LineEditingAndCursorMotionCoverage | mergeOverlappingRanges and contiguous helper behave as expected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rangeHelpers` |
| 409 | LineEditingAndCursorMotionCoverage | moveWordLeft handles start of document and whitespace-only prefixes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `moveWordLeftEdgeCases` |
| 410 | LineEditingAndCursorMotionCoverage | moveWordRight handles end of document and whitespace runs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `moveWordRightEdgeCases` |
| 411 | LineEditingAndCursorMotionCoverage | moveToEndOfLine handles empty documents | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `moveToEndOfLineEmpty` |
| 412 | LineEditingAndCursorMotionCoverage | smartHome cycles between line start and first non-whitespace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `smartHomeBranches` |
| 413 | LineEditingAndCursorMotionCoverage | document start/end helpers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `documentStartEnd` |
| 414 | LineEditingAndCursorMotionCoverage | moveUp and moveDown clamp columns using line content length | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `verticalMovement` |
| 415 | LineEditingAndCursorMotionCoverage | moveLeft and moveRight clamp to document bounds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `horizontalMovement` |
| 416 | LineEditingAndCursorMotionCoverage | moveParagraphBackward walks empty blocks and paragraphs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `paragraphBackward` |
| 417 | LineEditingAndCursorMotionCoverage | moveParagraphForward skips empty blocks | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `paragraphForward` |
| 418 | LineEditingAndCursorMotionCoverage | deleteWordLeft/Right expose selection ranges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `deleteWordTargets` |
| 419 | LineEditingAndCursorMotionCoverage | lineEditResult dispatches every LineEditKind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lineEditResultDispatch` |
| 420 | LineEditingAndCursorMotionCoverage | commentPrefix covers every language family | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commentPrefixFamilies` |
| 421 | LineEditingAndCursorMotionCoverage | cursorMotionPlan produces selections for every motion kind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorMotionPlanSelections` |
| 422 | LineEditingAndCursorMotionCoverage | cursorMotionPlan builds delete transactions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorMotionPlanDeleteTransactions` |
| 423 | LineEditingAndCursorMotionCoverage | cursorMotionPlan deletes zero-length ranges on empty documents | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `cursorMotionPlanDeleteEmptyDocument` |
| 424 | MultiCursorWorkflowCoverage | clearedState drops secondary selections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `clearedState` |
| 425 | MultiCursorWorkflowCoverage | primarySelectionState replaces the primary cursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `primarySelectionState` |
| 426 | MultiCursorWorkflowCoverage | setSelectionsResult returns nil for empty selections | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `setSelectionsEmpty` |
| 427 | MultiCursorWorkflowCoverage | setSelectionsResult collapses an existing session for a single selection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `setSelectionsCollapsesSession` |
| 428 | MultiCursorWorkflowCoverage | setSelectionsResult keeps session nil when it cannot collapse | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `setSelectionsWithoutCollapse` |
| 429 | MultiCursorWorkflowCoverage | addNextOccurrence warns when nothing can be resolved | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addNextOccurrenceUnresolved` |
| 430 | MultiCursorWorkflowCoverage | addNextOccurrence starts a session and appends the next match | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addNextOccurrenceAddsMatch` |
| 431 | MultiCursorWorkflowCoverage | addNextOccurrence reuses an existing session | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addNextOccurrenceReusesSession` |
| 432 | MultiCursorWorkflowCoverage | addNextOccurrence reports when every occurrence is selected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addNextOccurrenceNoMoreMatches` |
| 433 | MultiCursorWorkflowCoverage | addNextOccurrence returns early when whole-word filtering removes every match | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addNextOccurrenceNoWholeWordMatches` |
| 434 | MultiCursorWorkflowCoverage | addAllOccurrences warns without a resolvable context | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addAllOccurrencesUnresolved` |
| 435 | MultiCursorWorkflowCoverage | addAllOccurrences returns nil when whole-word filtering yields nothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addAllOccurrencesNoMatches` |
| 436 | MultiCursorWorkflowCoverage | addAllOccurrences selects every match | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addAllOccurrencesSuccess` |
| 437 | MultiCursorWorkflowCoverage | removeLastOccurrence requires an enabled state | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeLastOccurrenceDisabled` |
| 438 | MultiCursorWorkflowCoverage | removeLastOccurrence clears state without a session | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeLastOccurrenceWithoutSession` |
| 439 | MultiCursorWorkflowCoverage | removeLastOccurrence clears state when history has a single entry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeLastOccurrenceSingleHistory` |
| 440 | MultiCursorWorkflowCoverage | removeLastOccurrence drops the most recent selection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeLastOccurrenceDropsLast` |
| 441 | MultiCursorWorkflowCoverage | multi cursor matcher resolves words and rejects out-of-bounds ranges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `matcherEdgeCases` |
| 442 | MultiCursorWorkflowCoverage | search controller falls back to the first match as anchor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `searchControllerAnchorFallback` |
| 443 | MultiCursorWorkflowCoverage | search controller helpers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `searchControllerHelpers` |
| 444 | MultiCursorWorkflowCoverage | state controller and MultiCursorState mutators | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `stateControllerAndMutators` |
| 445 | PeekNavigationPanelCommandCoverage | EditorPeekMode exposes distinct titles | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `peekModeTitles` |
| 446 | PeekNavigationPanelCommandCoverage | buildDefinitionPresentation returns nil for unusable locations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekDefinitionNil` |
| 447 | PeekNavigationPanelCommandCoverage | buildDefinitionPresentation reads preview from current content | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekDefinitionFromCurrentContent` |
| 448 | PeekNavigationPanelCommandCoverage | buildDefinitionPresentation reports unavailable and blank previews | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekDefinitionPreviewFallbacks` |
| 449 | PeekNavigationPanelCommandCoverage | buildReferencesPresentation summarises results | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `peekReferences` |
| 450 | PeekNavigationPanelCommandCoverage | resolve handles every navigation request case | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `navigationResolve` |
| 451 | PeekNavigationPanelCommandCoverage | cursorPositions handles point and ranged diagnostics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorPositions` |
| 452 | PeekNavigationPanelCommandCoverage | resolvedDefinitionTarget handles missing content and out-of-range lines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resolvedDefinitionTargetBranches` |
| 453 | PeekNavigationPanelCommandCoverage | EditorBottomPanelKind exposes titles, icons and sort order | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bottomPanelKind` |
| 454 | PeekNavigationPanelCommandCoverage | EditorPanelSnapshot stores every flag | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelSnapshot` |
| 455 | PeekNavigationPanelCommandCoverage | panel command controller toggles open editors off when already presented | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelToggleOpenEditorsOff` |
| 456 | PeekNavigationPanelCommandCoverage | panel visibility policy presents each bottom panel kind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `presentingBottomPanel` |
| 457 | PeekNavigationPanelCommandCoverage | selectedDiagnostic matches single-line and multi-line diagnostics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectedDiagnostic` |
| 458 | PeekNavigationPanelCommandCoverage | panel data policy normalises selections and collapsed paths | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `panelDataPolicy` |
| 459 | PeekNavigationPanelCommandCoverage | command category exposes localized titles and ordering | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `commandCategory` |
| 460 | PeekNavigationPanelCommandCoverage | suggestions sort by category, order, title then id | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `suggestionSorting` |
| 461 | PeekNavigationPanelCommandCoverage | command section exposes id and title from its category | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `commandSection` |
| 462 | PeekNavigationPanelCommandCoverage | presentation model dedupes, filters and groups suggestions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `presentationModel` |
| 463 | PeekNavigationPanelCommandCoverage | suggestion policy dedupes and records executions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `suggestionPolicy` |
| 464 | PeekNavigationPanelCommandCoverage | router bridge returns false for unknown legacy suggestions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `routerBridgeExecuteMissing` |
| 465 | PeekNavigationPanelCommandCoverage | keybinding entries round-trip through dictionaries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `keybindingDictionary` |
| 466 | PeekNavigationPanelCommandCoverage | shortcut definition exposes search tokens | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shortcutSearchTokens` |
| 467 | PeekNavigationPanelCommandCoverage | shortcut catalog policy filters, sorts and detects conflicts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shortcutCatalogPolicy` |
| 468 | PeekNavigationPanelCommandCoverage | command context exposes typed accessors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandContextAccessors` |
| 469 | PeekNavigationPanelCommandCoverage | command enablement evaluates every case | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandEnablement` |
| 470 | PeekNavigationPanelCommandCoverage | command registry registers, lists, executes and unregisters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commandRegistry` |
| 471 | PeekNavigationPanelCommandCoverage | settings quick open matches title, subtitle, keywords and section | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `settingsQuickOpen` |
| 472 | PeekNavigationPanelCommandCoverage | shortcut modifiers expose symbols | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shortcutSymbols` |
| 473 | SavePipelineAndExternalFileCoverage | save controller applies prepared text and deferred code actions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveControllerAppliesDeferredActions` |
| 474 | SavePipelineAndExternalFileCoverage | save controller stops when no code actions are returned | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveControllerWithoutCodeActions` |
| 475 | SavePipelineAndExternalFileCoverage | save controller skips deferred actions without current text | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveControllerWithoutCurrentText` |
| 476 | SavePipelineAndExternalFileCoverage | save controller aborts when the active file changed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveControllerAbortsOnFileSwitch` |
| 477 | SavePipelineAndExternalFileCoverage | save workflow forwards non-empty content to the save controller | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `saveWorkflowForwardsContent` |
| 478 | SavePipelineAndExternalFileCoverage | external file controller manages the conflict lifecycle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileConflictLifecycle` |
| 479 | SavePipelineAndExternalFileCoverage | external file controller starts and tears down a watcher | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileWatcherLifecycle` |
| 480 | SavePipelineAndExternalFileCoverage | external file controller loads text and reports missing files | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileLoadText` |
| 481 | SchedulerCacheAndFileURICoverage | 三种请求类型完成后清空任务槽位 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `viewportSchedulerCompletesAllKinds` |
| 482 | SchedulerCacheAndFileURICoverage | 取消指定类型后任务不再执行 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `viewportSchedulerCancelsCodeActions` |
| 483 | SchedulerCacheAndFileURICoverage | 默认优先级与 debounce 常量 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `viewportSchedulerDefaults` |
| 484 | SchedulerCacheAndFileURICoverage | 缓存写满后淘汰最久未使用的条目 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requestCacheEvictsLeastRecentlyUsed` |
| 485 | SchedulerCacheAndFileURICoverage | fileURL 覆盖无法解析为 URL 的 file:// 回退分支 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fileURLFallbackBranches` |
| 486 | SchedulerCacheAndFileURICoverage | 覆盖目标文件存在但无法删除时重命名失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `renameFileFailsWhenTargetCannotBeRemoved` |
| 487 | SyntaxSearchAndEditingCoverage | 依赖版本要求摘要覆盖全部 kind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `packageManifestRequirementSummaries` |
| 488 | SyntaxSearchAndEditingCoverage | hover markdown 覆盖有/无版本要求与失败分支 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `packageManifestHoverBranches` |
| 489 | SyntaxSearchAndEditingCoverage | 调用扫描覆盖转义、反斜杠、括号不配对与缺少 url 的分支 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `packageManifestInvocationScanning` |
| 490 | SyntaxSearchAndEditingCoverage | include 指令定位与被包含文件解析 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `xcConfigIncludeResolution` |
| 491 | SyntaxSearchAndEditingCoverage | 工作区搜索进程失败时抛出错误 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `workspaceSearchProcessFailure` |
| 492 | SyntaxSearchAndEditingCoverage | 工作区搜索结果模型访问器 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `workspaceSearchFileResultAccessors` |
| 493 | SyntaxSearchAndEditingCoverage | viewport 特性策略覆盖 maxLine == .max | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `viewportFeaturePolicyUnboundedMaxLine` |
| 494 | SyntaxSearchAndEditingCoverage | 大文件模式折叠开关与超长行检测 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `largeFileModeFoldingAndLongLineDetection` |
| 495 | SyntaxSearchAndEditingCoverage | 查找空文本与非法正则直接返回空结果 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `findReplaceGuards` |
| 496 | SyntaxSearchAndEditingCoverage | 仅在选区内查找覆盖主选区兜底、越界选区与区间合并 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplaceInSelectionScopes` |
| 497 | SyntaxSearchAndEditingCoverage | 保留大小写替换在混合大小写时原样返回 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `findReplacePreservedCaseMixed` |
| 498 | SyntaxSearchAndEditingCoverage | 文本编辑应用器覆盖同起点排序分支 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textEditApplierSameStartSorting` |
| 499 | SyntaxSearchAndEditingCoverage | 缓冲区覆盖整体替换与同起点替换排序 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `editorBufferReplaceAndApply` |
| 500 | SyntaxSearchAndEditingCoverage | 行偏移表覆盖编辑范围越过末尾的守卫 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `lineOffsetTableRejectsOversizedEdit` |
| 501 | SyntaxSearchAndEditingCoverage | 段落后退覆盖连续空行与空行分隔段落 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cursorMotionParagraphBackwardBranches` |
| 502 | SyntaxSearchAndEditingCoverage | 选区集合覆盖同起点排序与整体替换 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectionSetSortingAndReplacing` |
| 503 | SyntaxSearchAndEditingCoverage | 选区映射策略覆盖单光标/多光标接受判定 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectionMappingPolicyBranches` |
| 504 | SyntaxSearchAndEditingCoverage | 多光标编辑引擎覆盖空选区、文档开头退格与 tab 反缩进 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorEditEngineBranches` |
| 505 | SyntaxSearchAndEditingCoverage | 多光标事务构造器覆盖缩进/反缩进无替换分支 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorTransactionBuilderIndent` |
| 506 | SyntaxSearchAndEditingCoverage | 保存参与者覆盖仅含 CR 的换行风格 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveParticipantCarriageReturnLineEnding` |
| 507 | SyntaxSearchAndEditingCoverage | 取消上下文在取消后抛出 CancellationError | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `cancellationContextThrows` |
| 508 | SyntaxSearchAndEditingCoverage | 引用结果排序覆盖路径/行/列三级比较 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lspActionPolicyReferenceSorting` |
| 509 | SyntaxSearchAndEditingCoverage | 命令展示模型覆盖常用命令的顺序与标题排序 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `commandPresentationFrequentOrdering` |
| 510 | TransactionSnippetInputCoverage | snippet parser handles escapes, trailing markers and malformed braces | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `snippetParserEdgeCases` |
| 511 | TransactionSnippetInputCoverage | snippet parser seeds repeated placeholders and escaped bodies | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snippetParserPlaceholders` |
| 512 | TransactionSnippetInputCoverage | text edit transaction returns nil for unusable LSP ranges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `textEditTransactionInvalidRange` |
| 513 | TransactionSnippetInputCoverage | text edit transaction falls back to raw transaction without usable selections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textEditTransactionWithoutSelections` |
| 514 | TransactionSnippetInputCoverage | text edit transaction sorts replacements and clamps selections inside edits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `textEditTransactionSorting` |
| 515 | TransactionSnippetInputCoverage | completion edit rejects unusable additional text edits | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `completionEditRejectsAdditionalEdits` |
| 516 | TransactionSnippetInputCoverage | snippet edit combines additional text edits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `snippetEditWithAdditionalEdits` |
| 517 | TransactionSnippetInputCoverage | snippet edit falls back to exit selection without placeholder ranges | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snippetEditWithoutGroups` |
| 518 | TransactionSnippetInputCoverage | snippet edit guards invalid and overflowing placeholder ranges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `snippetEditRangeGuards` |
| 519 | TransactionSnippetInputCoverage | newline / tab / backtab plans bail out without a single selection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `inputPlansRequireSingleSelection` |
| 520 | TransactionSnippetInputCoverage | tab and backtab plans indent selections and reject out-of-range ones | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `tabAndBacktabPlans` |
| 521 | TransactionSnippetInputCoverage | multi cursor auto closing bails out on unusable edits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multiCursorAutoClosingBailouts` |
| 522 | TransactionSnippetInputCoverage | performance reports empty state and cancelled spans | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `performanceEmptyState` |
| 523 | TransactionSnippetInputCoverage | performance records slow events and renders the slow section | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `performanceSlowEvents` |
| 524 | TransactionSnippetInputCoverage | performance trims the recent result buffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `performanceTrimsBuffer` |
| 525 | TransactionSnippetInputCoverage | slow thresholds exist for every perf event | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `perfThresholds` |
| 526 | WorkspaceEditFileOperationsExecutorCoverage | fileURL falls back to raw file:// parsing and percent decoding | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fileURLFallbackBranches` |
| 527 | WorkspaceEditFileOperationsExecutorCoverage | executor applyCreateFile(operation:) covers exists branches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `executorCreateOperation` |
| 528 | WorkspaceEditFileOperationsExecutorCoverage | executor applyCreateFile(uri:) fails when parent path is a file | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `executorCreateDirectoryFailure` |
| 529 | WorkspaceEditFileOperationsExecutorCoverage | executor applyCreateFile(uri:) overwrite fails in read-only directory | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `executorCreateOverwriteFailure` |
| 530 | WorkspaceEditFileOperationsExecutorCoverage | executor applyRenameFile(operation:) covers missing and existing targets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `executorRenameOperation` |
| 531 | WorkspaceEditFileOperationsExecutorCoverage | executor applyRenameFile(uri:) fails when destination is unwritable | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `executorRenameMoveFailure` |
| 532 | WorkspaceEditFileOperationsExecutorCoverage | executor applyRenameFile(uri:) rejects invalid URIs | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `executorRenameInvalidURI` |
| 533 | WorkspaceEditFileOperationsExecutorCoverage | executor applyDeleteFile(operation:) covers directory and missing branches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `executorDeleteOperation` |
| 534 | WorkspaceEditFileOperationsExecutorCoverage | executor applyDeleteFile(uri:) fails in read-only parent directory | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `executorDeleteRemoveFailure` |
| 535 | WorkspaceEditFileOperationsExecutorCoverage | applyWorkspaceEdit runs create/delete/rename operations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applyWorkspaceEditSuccess` |
| 536 | WorkspaceEditFileOperationsExecutorCoverage | applyWorkspaceEdit throws partialFailure when operations fail | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `applyWorkspaceEditPartialFailure` |
| 537 | WorkspaceEditFileOperationsExecutorCoverage | applyWorkspaceEdit returns early when documentChanges is nil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `applyWorkspaceEditWithoutDocumentChanges` |
| 538 | WorkspaceEditFileOperationsExecutorCoverage | applyWorkspaceEdit tolerates empty operation lists | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `applyWorkspaceEditEmptyDocumentChanges` |
| 539 | WorkspaceEditFileOperationsExecutorCoverage | WorkspaceEditError exposes localized descriptions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `errorDescriptions` |
| 540 | WorkspaceEditFileOperationsExecutorCoverage | static applyCreateFile returns false when removeItem throws | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `staticCreateRemoveFailure` |
| 541 | WorkspaceEditFileOperationsExecutorCoverage | static applyCreateFile returns false when createDirectory throws | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `staticCreateDirectoryFailure` |
| 542 | WorkspaceEditFileOperationsExecutorCoverage | static applyRenameFile returns false when destination removal throws | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `staticRenameDestinationRemoveFailure` |
| 543 | WorkspaceEditFileOperationsExecutorCoverage | static applyRenameFile returns false when moveItem throws | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `staticRenameMoveFailure` |
| 544 | WorkspaceEditFileOperationsExecutorCoverage | static applyDeleteFile returns false when removeItem throws | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `staticDeleteRemoveFailure` |
| 545 | WorkspaceEditFileOperationsExecutorCoverage | static operation overloads reject invalid URIs | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `staticOperationOverloadsInvalidURI` |

> 说明：全部 **545 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 68 / 68
- P1: 已覆盖 391 / 391
- P2: 已覆盖 86 / 86
- **合计: 545 / 545**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（68 条）
- **P1**: 其余功能性用例（391 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（86 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 545 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiKitEditorKernel
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
