# TestPlan — KitEditorSource

## 包概述

KitEditorSource 是 Lumi 的源码编辑器视图层包（源自 CodeEditApp 的 `CodeEditSourceEditor`），对外暴露 `EditorSource` 库。负责 `SourceEditor` SwiftUI 组件、Tree-sitter 语法高亮管线、代码折叠、查找替换面板、行号栏与 minimap、不可见字符、跳转定义、代码补全建议等编辑器 UI 与文本编辑能力，依赖 `EditorTextView`、`EditorLanguageRuntime` 与 `TextFormation`。

平台: macOS 14+, iOS 17+
测试文件: 36 个，用例总数: 571

核心组件（源码目录）:
- `EditorSource/CodeSuggestion/`
- `EditorSource/Controller/`
- `EditorSource/Enums/`
- `EditorSource/Extensions/`
- `EditorSource/Filters/`
- `EditorSource/Find/`
- `EditorSource/Gutter/`
- `EditorSource/Highlighting/`
- `EditorSource/InvisibleCharacters/`
- `EditorSource/JumpToDefinition/`
- `EditorSource/LineFolding/`
- `EditorSource/Minimap/`
- `EditorSource/RangeStore/`
- `EditorSource/ReformattingGuide/`
- `EditorSource/SourceEditor/`
- `EditorSource/SourceEditorConfiguration/`
- `EditorSource/SourceEditorState/`
- `EditorSource/SupportingViews/`
- `EditorSource/TextViewCoordinator/`
- `EditorSource/Theme/`
- `EditorSource/TreeSitter/`
- `EditorSource/Utils/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `CodeSuggestionDelegate`
- `CodeSuggestionEntry`
- `SuggestionController`
- `TextViewController`
- `BracketPairEmphasis`
- `CaptureModifier`
- `CaptureModifierSet`
- `CaptureName`
- `IndentOption`
- `GutterViewDelegate`
- `GutterView`
- `DocumentHighlightCache`
- `DocumentHighlightDigest`
- `DocumentHighlightKey`
- `DocumentHighlightPrewarmWorker`
- `DocumentHighlightSnapshot`
- `SyntaxHighlightRestorer`
- `HighlightProvidingError`
- `HighlightProviding`
- `HighlightRange`
- `LanguageTransitionPolicy`
- `InvisibleCharactersConfiguration`
- `Symbols`
- `JumpToDefinitionDelegate`
- `JumpToDefinitionLink`
- `LineFoldProviderLineInfo`
- `LineFoldProvider`
- `RangeLineFoldProvider`
- `MinimapContentView`
- `MinimapView`
- `Coordinator`
- `SourceEditor`
- `Appearance`
- `Behavior`
- `Layout`
- `Peripherals`
- `SourceEditorConfiguration`
- `SourceEditorState`
- `FlippedNSView`
- `ForwardingScrollView`
- `CombineCoordinator`
- `TextViewCoordinator`
- `EditorTheme`
- `Attribute`
- `ThemeAttributesProviding`
- `LanguageLayer`
- `NodeResult`
- `QueryResult`
- `TreeSitterClient`
- `Constants`
- `TreeSitterDocumentStore`
- `TreeSitterState`
- `CursorPosition`
- `Position`
- `EditorSourceLocalization`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **CaptureModifier**（4 条）：由 `testStringValueFromStringRoundTrip`、`testFromStringRejectsUnknownStrings`、`testModifierSetInsertAndValues` 等用例锁定；改动该模块时优先跑对应测试文件。
- **CaptureNameCoverage**（7 条）：由 `testAllCasesCount`、`testStringValueForEveryCase`、`testFromExactStringForEveryCase` 等用例锁定；改动该模块时优先跑对应测试文件。
- **CodeEditSymbols**（15 条）：由 `testAllImageStaticProperties`、`testImageInitWithSymbol`、`testImageInitWithFillVariants` 等用例锁定；改动该模块时优先跑对应测试文件。
- **DocumentHighlightCache**（4 条）：由 `testSameContentProducesSameKey`、`testEditedContentChangesDigest`、`testCacheHitMissAndLRU` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSourcePureLogic**（5 条）：由 `testBracketPairsMatching`、`testIndentOptionStringAndCount`、`testColorHexRoundTrip` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ExtensionsCoverage**（29 条）：由 `testRangeLengthAndLastIndex`、`testNSRangeIntRange`、`testTreeSitterEndLocationAndByteOffsets` 等用例锁定；改动该模块时优先跑对应测试文件。
- **FiltersCoverage**（13 条）：由 `testDeleteWhitespaceRemovesWholeIndentColumn`、`testDeleteWhitespaceRemovesPartialColumn`、`testDeleteWhitespaceIgnoresTabIndentOption` 等用例锁定；改动该模块时优先跑对应测试文件。
- **FindMethodPickerSubview**（3 条）：由 `missingSubviewsReturnNil`、`existingSubviewsAreResolved`、`nonImageViewReturnsNil` 等用例锁定；改动该模块时优先跑对应测试文件。
- **FindPanelViewModelCoverage**（28 条）：由 `testPanelHeightAndMatchCount`、`testPanelHeightInReplaceModeWithMockTarget`、`testFindContainsIsCaseInsensitiveByDefault` 等用例锁定；改动该模块时优先跑对应测试文件。
- **GutterAndMinimapCoverage**（38 条）：由 `testEdgeInsetsHorizontal`、`testIsFlipped`、`testUpdateWidthIfNeededGrowsWidth` 等用例锁定；改动该模块时优先跑对应测试文件。
- **HighlightOverlapAndInjectionCoverage**（15 条）：由 `testPrimaryLayerSupportsInjectionsWhenTheGrammarProvidesAnInjectionQuery`、`testPrimaryLayerDoesNotSupportInjectionsWithoutAnInjectionQuery`、`testUpdateInjectedLayersVisitsInjectionCapableLayersWithoutATree` 等用例锁定；改动该模块时优先跑对应测试文件。
- **HighlightProviderStateCoverage**（22 条）：由 `testInitSendsSetUpToTheProvider`、`testSetLanguageForwardsToTheProvider`、`testRestoreMarksTheSnapshotRangesAsValid` 等用例锁定；改动该模块时优先跑对应测试文件。
- **HighlighterCoverage**（26 条）：由 `testInitSetsUpEveryProvider`、`testInitWithNoProvidersDoesNotCrash`、`testInvalidateQueriesTheProviderForTheVisibleRange` 等用例锁定；改动该模块时优先跑对应测试文件。
- **InvisibleCharactersCoordinatorCoverage**（21 条）：由 `testEmptyConfigurationHasNoTriggerCharacters`、`testDefaultReplacementCharacters`、`testTriggerCharactersPerToggle` 等用例锁定；改动该模块时优先跑对应测试文件。
- **JumpToDefinitionCoverage**（17 条）：由 `testLinkComputedPropertiesForLocalLink`、`testLinkComputedPropertiesForRemoteLink`、`testModelEmphasisIdentifier` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineFoldCalculatorCrashRepro**（2 条）：由 `testBuildFoldsIgnoresOutOfBoundsFoldAndDoesNotCrash`、`testBuildFoldsIgnoresReverseRangeWhenClosingFold` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineFoldProviderCoverage**（13 条）：由 `testLineFoldProviderLineInfoAccessors`、`testIndentLevelAtLine`、`testIndentationProviderEmitsStartFold` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineFoldingCoverage**（36 条）：由 `testEmptyStorageHasNoFolds`、`testUpdateFoldsAssignsDistinctIdsAndSortsByStart`、`testUpdateFoldsReusesIdsAndCollapseState` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MarkdownHighlightOverlap**（5 条）：由 `testStyledRangeContainerWithConflictingCaptures`、`testHighlightRangeOverlapDetection`、`testMultipleOverlappingHighlights` 等用例锁定；改动该模块时优先跑对应测试文件。
- **RangeStoreCoverage**（24 条）：由 `testInitialStoreIsSingleEmptyRun`、`testZeroLengthDocumentHasNoRuns`、`testSetValueSplitsSurroundingRuns` 等用例锁定；改动该模块时优先跑对应测试文件。
- **Smoke**（1 条）：由 `testCanConstructImages` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SourceEditorCore**（13 条）：由 `testFindMethodDisplayNames`、`testFindPanelModeDisplayNames`、`testFindPanelClearsStaleCurrentMatchIndex` 等用例锁定；改动该模块时优先跑对应测试文件。
- **StyledRangeContainerCoverage**（34 条）：由 `testStyleElementIsEmpty`、`testStyleElementCombineLowerPriorityKeepsOwnCapture`、`testStyleElementCombineLowerPriorityFallsBackToOtherCapture` 等用例锁定；改动该模块时优先跑对应测试文件。
- **StyledRangeContainerExport**（6 条）：由 `testExportHighlightRangesReturnsOnlyNonEmptyCaptures`、`testExportHighlightRangesForUnknownProviderIsEmpty`、`testExportHighlightRangesAfterStorageUpdateShiftsRanges` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SuggestionModelCoverage**（27 条）：由 `testShowCompletionsWithoutAWindowReturnsEarly`、`testShowCompletionsCancelsAPendingRequestTask`、`testCursorsUpdatedWithADifferentTextViewCloses` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SyntaxHighlightRestorer**（1 条）：由 `testRestoreAppliesCaptureBeforeAsyncHighlight` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TagFilterCoverage**（12 条）：由 `testVoidTagsContainsTheDocumentedElements`、`testShouldProcessTagsOnlyMatchesMarkupGrammars`、`testNonPositiveDeltaIsIgnored` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewControllerCoverage**（49 条）：由 `testSetCursorPositionsWithRange`、`testSetCursorPositionsWithLineAndColumn`、`testSetCursorPositionsWithStartAndEnd` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ToggleCommentCoverage**（13 条）：由 `testCursorOutsideTheDocumentIsIgnored`、`testLanguageWithoutAnyCommentSupportIsIgnored`、`testSingleLineInsert` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterClientAsyncCoverage**（14 条）：由 `testAttachLogsWhenVerboseIsEnabled`、`testAttachLogsWhenVerboseIsEnabledAndTheStateComesFromTheStore`、`testApplyEditRunsAsynchronouslyForLongEdits` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterClientCoverage**（28 条）：由 `testRootNodesIsEmptyWithoutGrammar`、`testRootNodesIsEmptyBeforeSetUp`、`testNodesAtLocationIsEmptyWithoutGrammar` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterDocumentStore**（1 条）：由 `testReattachSameDocumentKeyReusesStateWithoutCancelledQuery` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterExecutorCoverage**（12 条）：由 `testPriorityIsOrdered`、`testExecSyncReturnsOperationValue`、`testExecSyncFailsWhileAnotherSyncOperationIsRunning` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterHighlight**（6 条）：由 `testQueryHighlightsWithoutStateReturnsCancelled`、`testSetUpPostsStateDidUpdateNotification`、`testQueryHighlightsAfterSyncSetUpReturnsSuccess` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterLargeFilePerformance**（5 条）：由 `testTreeSitterStateInitialization`、`testHighlightQueryPerformance`、`testIncrementalParseAfterEdit` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TreeSitterStateCoverage**（22 条）：由 `testStateHasOnePrimaryLayerWithoutGrammar`、`testStateCopyProducesDisconnectedLayers`、`testRemoveLanguageLayerAtIndex` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | CaptureModifier | testStringValueFromStringRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStringValueFromStringRoundTrip` |
| 2 | CaptureModifier | testFromStringRejectsUnknownStrings | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFromStringRejectsUnknownStrings` |
| 3 | CaptureModifier | testModifierSetInsertAndValues | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testModifierSetInsertAndValues` |
| 4 | CaptureModifier | testModifierSetValuesIgnoresGarbageBits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testModifierSetValuesIgnoresGarbageBits` |
| 5 | CaptureNameCoverage | testAllCasesCount | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAllCasesCount` |
| 6 | CaptureNameCoverage | testStringValueForEveryCase | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStringValueForEveryCase` |
| 7 | CaptureNameCoverage | testFromExactStringForEveryCase | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFromExactStringForEveryCase` |
| 8 | CaptureNameCoverage | testFromStringFallsBackToPrefixBeforeFirstDot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFromStringFallsBackToPrefixBeforeFirstDot` |
| 9 | CaptureNameCoverage | testFromStringRejectsUnknownAndNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFromStringRejectsUnknownAndNil` |
| 10 | CaptureNameCoverage | testAlternateOnlyChangesType | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAlternateOnlyChangesType` |
| 11 | CaptureNameCoverage | testDebugDescriptionMatchesStringValue | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebugDescriptionMatchesStringValue` |
| 12 | CodeEditSymbols | testAllImageStaticProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAllImageStaticProperties` |
| 13 | CodeEditSymbols | testImageInitWithSymbol | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testImageInitWithSymbol` |
| 14 | CodeEditSymbols | testImageInitWithFillVariants | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testImageInitWithFillVariants` |
| 15 | CodeEditSymbols | testImageInitWithCompoundNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testImageInitWithCompoundNames` |
| 16 | CodeEditSymbols | testImageInitWithDocVariants | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testImageInitWithDocVariants` |
| 17 | CodeEditSymbols | testImageInitWithNonexistentSymbol | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testImageInitWithNonexistentSymbol` |
| 18 | CodeEditSymbols | testNSImageStaticPropertiesCreation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSImageStaticPropertiesCreation` |
| 19 | CodeEditSymbols | testNSImageSymbolMethodExecution | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSImageSymbolMethodExecution` |
| 20 | CodeEditSymbols | testNSImageSymbolMethodWithCompoundNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSImageSymbolMethodWithCompoundNames` |
| 21 | CodeEditSymbols | testNSImageSymbolMethodWithDocVariants | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSImageSymbolMethodWithDocVariants` |
| 22 | CodeEditSymbols | testNSImageSymbolMethodWithNonexistentName | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSImageSymbolMethodWithNonexistentName` |
| 23 | CodeEditSymbols | testNSImageSymbolMethodMultipleCalls | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSImageSymbolMethodMultipleCalls` |
| 24 | CodeEditSymbols | testBundleAccess | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBundleAccess` |
| 25 | CodeEditSymbols | testMultipleBundleCandidates | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultipleBundleCandidates` |
| 26 | CodeEditSymbols | testBundleResilience | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBundleResilience` |
| 27 | DocumentHighlightCache | testSameContentProducesSameKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSameContentProducesSameKey` |
| 28 | DocumentHighlightCache | testEditedContentChangesDigest | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditedContentChangesDigest` |
| 29 | DocumentHighlightCache | testCacheHitMissAndLRU | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCacheHitMissAndLRU` |
| 30 | DocumentHighlightCache | testHighlightRevisionBumpInvalidatesEntries | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testHighlightRevisionBumpInvalidatesEntries` |
| 31 | EditorSourcePureLogic | testBracketPairsMatching | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBracketPairsMatching` |
| 32 | EditorSourcePureLogic | testIndentOptionStringAndCount | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentOptionStringAndCount` |
| 33 | EditorSourcePureLogic | testColorHexRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testColorHexRoundTrip` |
| 34 | EditorSourcePureLogic | testStringNSRangeSubscript | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStringNSRangeSubscript` |
| 35 | EditorSourcePureLogic | testStringNSRangeSubscriptWithEmoji | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStringNSRangeSubscriptWithEmoji` |
| 36 | ExtensionsCoverage | testRangeLengthAndLastIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeLengthAndLastIndex` |
| 37 | ExtensionsCoverage | testNSRangeIntRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSRangeIntRange` |
| 38 | ExtensionsCoverage | testTreeSitterEndLocationAndByteOffsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTreeSitterEndLocationAndByteOffsets` |
| 39 | ExtensionsCoverage | testTSRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTSRange` |
| 40 | ExtensionsCoverage | testIndexSetNSRangeHelpers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndexSetNSRangeHelpers` |
| 41 | ExtensionsCoverage | testStringGroupsForRegex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStringGroupsForRegex` |
| 42 | ExtensionsCoverage | testNativeUTF16Encoding | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNativeUTF16Encoding` |
| 43 | ExtensionsCoverage | testStringNSRangeSubscriptOutOfBoundsReturnsNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testStringNSRangeSubscriptOutOfBoundsReturnsNil` |
| 44 | ExtensionsCoverage | testGrammarIdTagFilter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGrammarIdTagFilter` |
| 45 | ExtensionsCoverage | testTextMutationIsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testTextMutationIsEmpty` |
| 46 | ExtensionsCoverage | testNSStringTextStoringConformance | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSStringTextStoringConformance` |
| 47 | ExtensionsCoverage | testNSRectTransform | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSRectTransform` |
| 48 | ExtensionsCoverage | testNSEdgeInsetsHelpersAndEquatable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSEdgeInsetsHelpersAndEquatable` |
| 49 | ExtensionsCoverage | testNSFontRulerFontAndCharWidth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSFontRulerFontAndCharWidth` |
| 50 | ExtensionsCoverage | testNSColorLightDark | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSColorLightDark` |
| 51 | ExtensionsCoverage | testScrollViewPercentScrolledAndMaxOrigin | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollViewPercentScrolledAndMaxOrigin` |
| 52 | ExtensionsCoverage | testBezierPathCornersOptionSet | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBezierPathCornersOptionSet` |
| 53 | ExtensionsCoverage | testBezierPathRoundedCornersEveryCombination | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBezierPathRoundedCornersEveryCombination` |
| 54 | ExtensionsCoverage | testBezierPathRoundedCornersClampsRadius | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBezierPathRoundedCornersClampsRadius` |
| 55 | ExtensionsCoverage | testBezierPathRoundingRectCapCombinations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBezierPathRoundingRectCapCombinations` |
| 56 | ExtensionsCoverage | testSwiftUIColorHexRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSwiftUIColorHexRoundTrip` |
| 57 | ExtensionsCoverage | testSwiftUIColorHexStringInit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSwiftUIColorHexStringInit` |
| 58 | ExtensionsCoverage | testSwiftUIColorHexWithAlpha | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSwiftUIColorHexWithAlpha` |
| 59 | ExtensionsCoverage | testNSColorHexRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSColorHexRoundTrip` |
| 60 | ExtensionsCoverage | testNSColorHexStringInit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSColorHexStringInit` |
| 61 | ExtensionsCoverage | testInputEditFromTextViewRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInputEditFromTextViewRange` |
| 62 | ExtensionsCoverage | testInputEditPureInsertion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInputEditPureInsertion` |
| 63 | ExtensionsCoverage | testCreateReadBlockReturnsDocumentData | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCreateReadBlockReturnsDocumentData` |
| 64 | ExtensionsCoverage | testCreateReadCallbackReturnsSubstring | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCreateReadCallbackReturnsSubstring` |
| 65 | FiltersCoverage | testDeleteWhitespaceRemovesWholeIndentColumn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceRemovesWholeIndentColumn` |
| 66 | FiltersCoverage | testDeleteWhitespaceRemovesPartialColumn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceRemovesPartialColumn` |
| 67 | FiltersCoverage | testDeleteWhitespaceIgnoresTabIndentOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceIgnoresTabIndentOption` |
| 68 | FiltersCoverage | testDeleteWhitespaceIgnoresInsertions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceIgnoresInsertions` |
| 69 | FiltersCoverage | testDeleteWhitespaceIgnoresMultiCharacterDeletes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceIgnoresMultiCharacterDeletes` |
| 70 | FiltersCoverage | testDeleteWhitespaceIgnoresDeletesOutsideLeadingWhitespace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceIgnoresDeletesOutsideLeadingWhitespace` |
| 71 | FiltersCoverage | testDeleteWhitespaceOnSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWhitespaceOnSecondLine` |
| 72 | FiltersCoverage | testTabReplacementInsertsSpaces | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTabReplacementInsertsSpaces` |
| 73 | FiltersCoverage | testTabReplacementInsertsTwoSpaces | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTabReplacementInsertsTwoSpaces` |
| 74 | FiltersCoverage | testTabReplacementIgnoredForTabIndentOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTabReplacementIgnoredForTabIndentOption` |
| 75 | FiltersCoverage | testTabReplacementIgnoredForOtherStrings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTabReplacementIgnoredForOtherStrings` |
| 76 | FiltersCoverage | testTabReplacementIgnoredForDeletions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTabReplacementIgnoredForDeletions` |
| 77 | FiltersCoverage | testShouldProcessMutationConvenience | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShouldProcessMutationConvenience` |
| 78 | FindMethodPickerSubview | 子视图数量不足时不会越界并返回 nil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `missingSubviewsReturnNil` |
| 79 | FindMethodPickerSubview | 序号在范围内时返回对应图片视图 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `existingSubviewsAreResolved` |
| 80 | FindMethodPickerSubview | 序号指向非图片视图时返回 nil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `nonImageViewReturnsNil` |
| 81 | FindPanelViewModelCoverage | testPanelHeightAndMatchCount | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPanelHeightAndMatchCount` |
| 82 | FindPanelViewModelCoverage | testPanelHeightInReplaceModeWithMockTarget | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPanelHeightInReplaceModeWithMockTarget` |
| 83 | FindPanelViewModelCoverage | testFindContainsIsCaseInsensitiveByDefault | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFindContainsIsCaseInsensitiveByDefault` |
| 84 | FindPanelViewModelCoverage | testFindRespectsMatchCase | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindRespectsMatchCase` |
| 85 | FindPanelViewModelCoverage | testFindWithEmptyTextClearsMatches | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFindWithEmptyTextClearsMatches` |
| 86 | FindPanelViewModelCoverage | testFindMatchesWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindMatchesWord` |
| 87 | FindPanelViewModelCoverage | testFindStartsWith | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindStartsWith` |
| 88 | FindPanelViewModelCoverage | testFindEndsWith | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindEndsWith` |
| 89 | FindPanelViewModelCoverage | testFindRegularExpression | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindRegularExpression` |
| 90 | FindPanelViewModelCoverage | testFindInvalidRegularExpressionClearsState | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFindInvalidRegularExpressionClearsState` |
| 91 | FindPanelViewModelCoverage | testFindFiltersOutEmptyMatches | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFindFiltersOutEmptyMatches` |
| 92 | FindPanelViewModelCoverage | testFindSelectsNearestMatchToCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindSelectsNearestMatchToCursor` |
| 93 | FindPanelViewModelCoverage | testFindSelectsExactMatchWhenCursorIsOnMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindSelectsExactMatchWhenCursorIsOnMatch` |
| 94 | FindPanelViewModelCoverage | testFindMethodChangeTriggersRefind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindMethodChangeTriggersRefind` |
| 95 | FindPanelViewModelCoverage | testFindAddsEmphasesWhenFocused | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindAddsEmphasesWhenFocused` |
| 96 | FindPanelViewModelCoverage | testMoveToNextAndPreviousMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToNextAndPreviousMatch` |
| 97 | FindPanelViewModelCoverage | testMoveFromNilIndexStartsAtZero | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveFromNilIndexStartsAtZero` |
| 98 | FindPanelViewModelCoverage | testMovePreviousFromMiddle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMovePreviousFromMiddle` |
| 99 | FindPanelViewModelCoverage | testReplaceCurrentMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceCurrentMatch` |
| 100 | FindPanelViewModelCoverage | testReplaceWithoutValidIndexDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceWithoutValidIndexDoesNothing` |
| 101 | FindPanelViewModelCoverage | testReplaceAllMatches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceAllMatches` |
| 102 | FindPanelViewModelCoverage | testReplaceAllWithoutMatchesDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceAllWithoutMatchesDoesNothing` |
| 103 | FindPanelViewModelCoverage | testReplaceLastMatchClearsIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceLastMatchClearsIndex` |
| 104 | FindPanelViewModelCoverage | testReplaceWithoutWrapAroundClampsIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceWithoutWrapAroundClampsIndex` |
| 105 | FindPanelViewModelCoverage | testUpdateMatchesAfterReplacementGuards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateMatchesAfterReplacementGuards` |
| 106 | FindPanelViewModelCoverage | testAddFlashAndClearMatchEmphases | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddFlashAndClearMatchEmphases` |
| 107 | FindPanelViewModelCoverage | testFlashCurrentMatchWithoutValidIndexIsSafe | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFlashCurrentMatchWithoutValidIndexIsSafe` |
| 108 | FindPanelViewModelCoverage | testReplaceTextDidChangePostsNotification | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceTextDidChangePostsNotification` |
| 109 | GutterAndMinimapCoverage | testEdgeInsetsHorizontal | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEdgeInsetsHorizontal` |
| 110 | GutterAndMinimapCoverage | testIsFlipped | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsFlipped` |
| 111 | GutterAndMinimapCoverage | testUpdateWidthIfNeededGrowsWidth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateWidthIfNeededGrowsWidth` |
| 112 | GutterAndMinimapCoverage | testFrameSetterPositionsFoldingRibbon | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFrameSetterPositionsFoldingRibbon` |
| 113 | GutterAndMinimapCoverage | testShowFoldingRibbonTogglesSubview | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowFoldingRibbonTogglesSubview` |
| 114 | GutterAndMinimapCoverage | testSetNeedsDisplayUpdatesWidth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetNeedsDisplayUpdatesWidth` |
| 115 | GutterAndMinimapCoverage | testDrawLineNumbersAndBackground | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawLineNumbersAndBackground` |
| 116 | GutterAndMinimapCoverage | testDrawWithDiagnosticMarksAndSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawWithDiagnosticMarksAndSelection` |
| 117 | GutterAndMinimapCoverage | testDrawWithRangeSelectionAndNoBackground | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawWithRangeSelectionAndNoBackground` |
| 118 | GutterAndMinimapCoverage | testConvenienceInitUsesConfiguration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConvenienceInitUsesConfiguration` |
| 119 | GutterAndMinimapCoverage | testDesignatedInitFallsBackToSecondaryLabelColor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDesignatedInitFallsBackToSecondaryLabelColor` |
| 120 | GutterAndMinimapCoverage | testGutterViewWidthDidUpdateUpdatesTextInsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterViewWidthDidUpdateUpdatesTextInsets` |
| 121 | GutterAndMinimapCoverage | testHitTestReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHitTestReturnsNil` |
| 122 | GutterAndMinimapCoverage | testColumnAssignmentInvalidatesDisplay | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testColumnAssignmentInvalidatesDisplay` |
| 123 | GutterAndMinimapCoverage | testThemeAssignmentInvalidatesDisplay | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testThemeAssignmentInvalidatesDisplay` |
| 124 | GutterAndMinimapCoverage | testConvenienceInitUsesConfiguration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConvenienceInitUsesConfiguration` |
| 125 | GutterAndMinimapCoverage | testDrawLightAndDark | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawLightAndDark` |
| 126 | GutterAndMinimapCoverage | testUpdatePositionInController | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdatePositionInController` |
| 127 | GutterAndMinimapCoverage | testUpdatePositionWithoutScrollViewReturnsEarly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdatePositionWithoutScrollViewReturnsEarly` |
| 128 | GutterAndMinimapCoverage | testCalculatedRatios | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCalculatedRatios` |
| 129 | GutterAndMinimapCoverage | testMaxWidthConstant | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMaxWidthConstant` |
| 130 | GutterAndMinimapCoverage | testVisibleRectOverride | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleRectOverride` |
| 131 | GutterAndMinimapCoverage | testResetCursorRects | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetCursorRects` |
| 132 | GutterAndMinimapCoverage | testLayoutUpdatesContentViewAndVisibleView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLayoutUpdatesContentViewAndVisibleView` |
| 133 | GutterAndMinimapCoverage | testHitTestWithoutSuperviewReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHitTestWithoutSuperviewReturnsNil` |
| 134 | GutterAndMinimapCoverage | testMouseEventsAreSwallowed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseEventsAreSwallowed` |
| 135 | GutterAndMinimapCoverage | testSetThemeUpdatesLayers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetThemeUpdatesLayers` |
| 136 | GutterAndMinimapCoverage | testUpdateContentViewHeight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateContentViewHeight` |
| 137 | GutterAndMinimapCoverage | testUpdateDocumentVisibleViewPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateDocumentVisibleViewPosition` |
| 138 | GutterAndMinimapCoverage | testDocumentVisibleViewDragged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDocumentVisibleViewDragged` |
| 139 | GutterAndMinimapCoverage | testLayoutManagerDelegateMethods | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLayoutManagerDelegateMethods` |
| 140 | GutterAndMinimapCoverage | testSelectionManagerDelegateMethods | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionManagerDelegateMethods` |
| 141 | GutterAndMinimapCoverage | testAttachmentManagerDelegateMethods | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerDelegateMethods` |
| 142 | GutterAndMinimapCoverage | testLineRendererBasics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineRendererBasics` |
| 143 | GutterAndMinimapCoverage | testLineRendererCharacterXPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineRendererCharacterXPosition` |
| 144 | GutterAndMinimapCoverage | testMinimapContentViewDrawAndLayout | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMinimapContentViewDrawAndLayout` |
| 145 | GutterAndMinimapCoverage | testMinimapLineFragmentViewDrawsRuns | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMinimapLineFragmentViewDrawsRuns` |
| 146 | GutterAndMinimapCoverage | testMinimapLineFragmentViewWithoutTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMinimapLineFragmentViewWithoutTextStorage` |
| 147 | HighlightOverlapAndInjectionCoverage | testPrimaryLayerSupportsInjectionsWhenTheGrammarProvidesAnInjectionQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrimaryLayerSupportsInjectionsWhenTheGrammarProvidesAnInjectionQuery` |
| 148 | HighlightOverlapAndInjectionCoverage | testPrimaryLayerDoesNotSupportInjectionsWithoutAnInjectionQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrimaryLayerDoesNotSupportInjectionsWithoutAnInjectionQuery` |
| 149 | HighlightOverlapAndInjectionCoverage | testUpdateInjectedLayersVisitsInjectionCapableLayersWithoutATree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateInjectedLayersVisitsInjectionCapableLayersWithoutATree` |
| 150 | HighlightOverlapAndInjectionCoverage | testUpdateInjectedLayersRemovesUntouchedInjectionCapableLayers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateInjectedLayersRemovesUntouchedInjectionCapableLayers` |
| 151 | HighlightOverlapAndInjectionCoverage | testAddLanguageLayerForAGrammarWithoutATreeSitterLanguageReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddLanguageLayerForAGrammarWithoutATreeSitterLanguageReturnsNil` |
| 152 | HighlightOverlapAndInjectionCoverage | testClientApplyEditRunsTheInjectionQueryPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClientApplyEditRunsTheInjectionQueryPath` |
| 153 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsWithoutAnIncludedRangeKeepsEveryHighlight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsWithoutAnIncludedRangeKeepsEveryHighlight` |
| 154 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsDropsHighlightsOutsideTheIncludedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsDropsHighlightsOutsideTheIncludedRange` |
| 155 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsDropsHighlightsThatOnlyTouchTheIncludedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsDropsHighlightsThatOnlyTouchTheIncludedRange` |
| 156 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsClipsHighlightsToTheIncludedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsClipsHighlightsToTheIncludedRange` |
| 157 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsDropsEmptyHighlights | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testResolveOverlapsDropsEmptyHighlights` |
| 158 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsOrdersEqualLengthAndPriorityByLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsOrdersEqualLengthAndPriorityByLocation` |
| 159 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsKeepsTheRemainderWhenTheBlockerHasAHigherPriorityNumber | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsKeepsTheRemainderWhenTheBlockerHasAHigherPriorityNumber` |
| 160 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsSkipsHighlightsThatAreFullyCovered | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsSkipsHighlightsThatAreFullyCovered` |
| 161 | HighlightOverlapAndInjectionCoverage | testResolveOverlapsSplitsALongHighlightAroundAShorterOne | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveOverlapsSplitsALongHighlightAroundAShorterOne` |
| 162 | HighlightProviderStateCoverage | testInitSendsSetUpToTheProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInitSendsSetUpToTheProvider` |
| 163 | HighlightProviderStateCoverage | testSetLanguageForwardsToTheProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetLanguageForwardsToTheProvider` |
| 164 | HighlightProviderStateCoverage | testRestoreMarksTheSnapshotRangesAsValid | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRestoreMarksTheSnapshotRangesAsValid` |
| 165 | HighlightProviderStateCoverage | testRestoreIgnoresNotFoundAndEmptyRuns | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRestoreIgnoresNotFoundAndEmptyRuns` |
| 166 | HighlightProviderStateCoverage | testRestoreReplacesPreviouslyValidRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRestoreReplacesPreviouslyValidRanges` |
| 167 | HighlightProviderStateCoverage | testInvalidateWithAnEmptySetIsANoOp | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateWithAnEmptySetIsANoOp` |
| 168 | HighlightProviderStateCoverage | testInvalidateQueriesTheWholeDocumentOnce | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateQueriesTheWholeDocumentOnce` |
| 169 | HighlightProviderStateCoverage | testValidRangesAreNotQueriedTwice | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testValidRangesAreNotQueriedTwice` |
| 170 | HighlightProviderStateCoverage | testInvalidateRequeriesOnlyTheInvalidatedRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateRequeriesOnlyTheInvalidatedRange` |
| 171 | HighlightProviderStateCoverage | testHighlightInvalidRangesChunksLargeRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testHighlightInvalidRangesChunksLargeRanges` |
| 172 | HighlightProviderStateCoverage | testHighlightsAreClampedToTheQueriedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightsAreClampedToTheQueriedRange` |
| 173 | HighlightProviderStateCoverage | testHighlightsOutsideTheQueriedRangeAreDropped | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightsOutsideTheQueriedRangeAreDropped` |
| 174 | HighlightProviderStateCoverage | testQueryForARangeOutsideTheDocumentIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryForARangeOutsideTheDocumentIsIgnored` |
| 175 | HighlightProviderStateCoverage | testNonCancellationFailureDoesNotApplyOrRetry | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testNonCancellationFailureDoesNotApplyOrRetry` |
| 176 | HighlightProviderStateCoverage | testCancellationFailureRetriesTheRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCancellationFailureRetriesTheRange` |
| 177 | HighlightProviderStateCoverage | testStorageWillUpdateForwardsToTheProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageWillUpdateForwardsToTheProvider` |
| 178 | HighlightProviderStateCoverage | testStorageDidUpdateForwardsTheEditToTheProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageDidUpdateForwardsTheEditToTheProvider` |
| 179 | HighlightProviderStateCoverage | testStorageDidUpdateInvalidatesTheEditedRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testStorageDidUpdateInvalidatesTheEditedRange` |
| 180 | HighlightProviderStateCoverage | testStorageDidUpdateInvalidatesTheProviderIndices | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testStorageDidUpdateInvalidatesTheProviderIndices` |
| 181 | HighlightProviderStateCoverage | testStorageDidUpdateCancellationInvalidatesTheEditedRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testStorageDidUpdateCancellationInvalidatesTheEditedRange` |
| 182 | HighlightProviderStateCoverage | testStorageDidUpdateWithAnEmptyInvalidatedRangeDoesNotQuery | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testStorageDidUpdateWithAnEmptyInvalidatedRangeDoesNotQuery` |
| 183 | HighlightProviderStateCoverage | testStorageDidUpdateFailureDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageDidUpdateFailureDoesNothing` |
| 184 | HighlighterCoverage | testInitSetsUpEveryProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInitSetsUpEveryProvider` |
| 185 | HighlighterCoverage | testInitWithNoProvidersDoesNotCrash | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitWithNoProvidersDoesNotCrash` |
| 186 | HighlighterCoverage | testInvalidateQueriesTheProviderForTheVisibleRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateQueriesTheProviderForTheVisibleRange` |
| 187 | HighlighterCoverage | testInvalidateWithIndexSetQueriesTheProvider | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateWithIndexSetQueriesTheProvider` |
| 188 | HighlighterCoverage | testInvalidateWithEmptyIndexSetDoesNotQuery | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateWithEmptyIndexSetDoesNotQuery` |
| 189 | HighlighterCoverage | testVisibleSetDidUpdateTriggersQueries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleSetDidUpdateTriggersQueries` |
| 190 | HighlighterCoverage | testSetLanguagePreservesAttributesByDefault | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSetLanguagePreservesAttributesByDefault` |
| 191 | HighlighterCoverage | testSetLanguageWithClearAllResetsAttributes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetLanguageWithClearAllResetsAttributes` |
| 192 | HighlighterCoverage | testApplyingHighlightsWritesAttributesIntoTheTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyingHighlightsWritesAttributesIntoTheTextStorage` |
| 193 | HighlighterCoverage | testStyleContainerDidUpdateForAnEmptyRangeIsHarmless | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testStyleContainerDidUpdateForAnEmptyRangeIsHarmless` |
| 194 | HighlighterCoverage | testExportSnapshotWithoutHighlightsReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExportSnapshotWithoutHighlightsReturnsNil` |
| 195 | HighlighterCoverage | testExportSnapshotAfterHighlightsReturnsRuns | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExportSnapshotAfterHighlightsReturnsRuns` |
| 196 | HighlighterCoverage | testMarkSnapshotRestoredWithMismatchedContentIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMarkSnapshotRestoredWithMismatchedContentIsANoOp` |
| 197 | HighlighterCoverage | testMarkSnapshotRestoredWithExplicitRunsDoesNotQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMarkSnapshotRestoredWithExplicitRunsDoesNotQuery` |
| 198 | HighlighterCoverage | testMarkSnapshotRestoredWithEmptyRunsIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMarkSnapshotRestoredWithEmptyRunsIsANoOp` |
| 199 | HighlighterCoverage | testMarkSnapshotRestoredWithoutRunsFallsBackToTheContainer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMarkSnapshotRestoredWithoutRunsFallsBackToTheContainer` |
| 200 | HighlighterCoverage | testSetProvidersRemovesAProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetProvidersRemovesAProvider` |
| 201 | HighlighterCoverage | testSetProvidersAddsANewProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetProvidersAddsANewProvider` |
| 202 | HighlighterCoverage | testSetProvidersReordersProviders | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetProvidersReordersProviders` |
| 203 | HighlighterCoverage | testSetProvidersToAnEmptyArrayRemovesEverything | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSetProvidersToAnEmptyArrayRemovesEverything` |
| 204 | HighlighterCoverage | testWillProcessEditingIgnoresAttributeOnlyEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWillProcessEditingIgnoresAttributeOnlyEdits` |
| 205 | HighlighterCoverage | testWillProcessEditingForwardsCharacterEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWillProcessEditingForwardsCharacterEdits` |
| 206 | HighlighterCoverage | testDidProcessEditingIgnoresAttributeOnlyEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDidProcessEditingIgnoresAttributeOnlyEdits` |
| 207 | HighlighterCoverage | testDidProcessEditingForwardsCharacterEditsAfterDebounce | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDidProcessEditingForwardsCharacterEditsAfterDebounce` |
| 208 | HighlighterCoverage | testDidProcessEditingCoalescesRapidEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDidProcessEditingCoalescesRapidEdits` |
| 209 | HighlighterCoverage | testDidProcessEditingWithDeletionsSkipsVisibleSetInsertion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDidProcessEditingWithDeletionsSkipsVisibleSetInsertion` |
| 210 | InvisibleCharactersCoordinatorCoverage | testEmptyConfigurationHasNoTriggerCharacters | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyConfigurationHasNoTriggerCharacters` |
| 211 | InvisibleCharactersCoordinatorCoverage | testDefaultReplacementCharacters | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDefaultReplacementCharacters` |
| 212 | InvisibleCharactersCoordinatorCoverage | testTriggerCharactersPerToggle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerCharactersPerToggle` |
| 213 | InvisibleCharactersCoordinatorCoverage | testSymbolConstants | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSymbolConstants` |
| 214 | InvisibleCharactersCoordinatorCoverage | testTriggerCharactersUnionWarningCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerCharactersUnionWarningCharacters` |
| 215 | InvisibleCharactersCoordinatorCoverage | testUpdatingConfigurationRefreshesTriggerCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdatingConfigurationRefreshesTriggerCharacters` |
| 216 | InvisibleCharactersCoordinatorCoverage | testUpdatingWarningCharactersRefreshesTriggerCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdatingWarningCharactersRefreshesTriggerCharacters` |
| 217 | InvisibleCharactersCoordinatorCoverage | testConvenienceInitReadsSourceEditorConfiguration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConvenienceInitReadsSourceEditorConfiguration` |
| 218 | InvisibleCharactersCoordinatorCoverage | testCacheClearFlagIsOneShot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCacheClearFlagIsOneShot` |
| 219 | InvisibleCharactersCoordinatorCoverage | testThemeUpdateRefreshesInvisibleColor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThemeUpdateRefreshesInvisibleColor` |
| 220 | InvisibleCharactersCoordinatorCoverage | testFontUpdateRefreshesEmphasizedFont | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFontUpdateRefreshesEmphasizedFont` |
| 221 | InvisibleCharactersCoordinatorCoverage | testConfigurationAndWarningUpdatesDoNotRequestCacheClear | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationAndWarningUpdatesDoNotRequestCacheClear` |
| 222 | InvisibleCharactersCoordinatorCoverage | testSpaceStyleIsNilWhenSpacesDisabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSpaceStyleIsNilWhenSpacesDisabled` |
| 223 | InvisibleCharactersCoordinatorCoverage | testSpaceStyleUsesEmphasizedFontOnIndentColumns | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSpaceStyleUsesEmphasizedFontOnIndentColumns` |
| 224 | InvisibleCharactersCoordinatorCoverage | testSpaceStyleUsesLineRelativeLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSpaceStyleUsesLineRelativeLocation` |
| 225 | InvisibleCharactersCoordinatorCoverage | testSpaceStyleWithTabIndentEmphasizesEverySpace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSpaceStyleWithTabIndentEmphasizesEverySpace` |
| 226 | InvisibleCharactersCoordinatorCoverage | testTabStyleRespectsToggle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTabStyleRespectsToggle` |
| 227 | InvisibleCharactersCoordinatorCoverage | testLineEndingStylesUseTheirOwnReplacements | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineEndingStylesUseTheirOwnReplacements` |
| 228 | InvisibleCharactersCoordinatorCoverage | testLineEndingStylesAreNilWhenLineEndingsDisabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineEndingStylesAreNilWhenLineEndingsDisabled` |
| 229 | InvisibleCharactersCoordinatorCoverage | testWarningCharacterIsEmphasized | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWarningCharacterIsEmphasized` |
| 230 | InvisibleCharactersCoordinatorCoverage | testUnknownCharacterWithoutWarningReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUnknownCharacterWithoutWarningReturnsNil` |
| 231 | JumpToDefinitionCoverage | testLinkComputedPropertiesForLocalLink | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinkComputedPropertiesForLocalLink` |
| 232 | JumpToDefinitionCoverage | testLinkComputedPropertiesForRemoteLink | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinkComputedPropertiesForRemoteLink` |
| 233 | JumpToDefinitionCoverage | testModelEmphasisIdentifier | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testModelEmphasisIdentifier` |
| 234 | JumpToDefinitionCoverage | testMouseHoverWithoutDelegateCancelsHover | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseHoverWithoutDelegateCancelsHover` |
| 235 | JumpToDefinitionCoverage | testMouseHoverWithOutOfBoundsCoordinatesCancelsHover | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMouseHoverWithOutOfBoundsCoordinatesCancelsHover` |
| 236 | JumpToDefinitionCoverage | testMouseHoverWithoutTreeSitterClientLeavesHoveredRangeNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseHoverWithoutTreeSitterClientLeavesHoveredRangeNil` |
| 237 | JumpToDefinitionCoverage | testMouseHoverWithTreeSitterClientButNoGrammarLeavesHoveredRangeNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseHoverWithTreeSitterClientButNoGrammarLeavesHoveredRangeNil` |
| 238 | JumpToDefinitionCoverage | testCancelHoverIsIdempotent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCancelHoverIsIdempotent` |
| 239 | JumpToDefinitionCoverage | testPerformJumpWithSingleLocalLinkSelectsTargetRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformJumpWithSingleLocalLinkSelectsTargetRange` |
| 240 | JumpToDefinitionCoverage | testPerformJumpWithSingleRemoteLinkOpensIt | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformJumpWithSingleRemoteLinkOpensIt` |
| 241 | JumpToDefinitionCoverage | testPerformJumpCancelsAPreviousJumpRequest | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformJumpCancelsAPreviousJumpRequest` |
| 242 | JumpToDefinitionCoverage | testCompletionSuggestionsRequestedWithoutLinksReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionSuggestionsRequestedWithoutLinksReturnsNil` |
| 243 | JumpToDefinitionCoverage | testCompletionOnCursorMoveAlwaysReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionOnCursorMoveAlwaysReturnsNil` |
| 244 | JumpToDefinitionCoverage | testCompletionWindowApplyCompletionIgnoresForeignEntries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionWindowApplyCompletionIgnoresForeignEntries` |
| 245 | JumpToDefinitionCoverage | testCompletionWindowApplyCompletionOpensRemoteLinks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionWindowApplyCompletionOpensRemoteLinks` |
| 246 | JumpToDefinitionCoverage | testCompletionWindowApplyCompletionSelectsLocalLinks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionWindowApplyCompletionSelectsLocalLinks` |
| 247 | JumpToDefinitionCoverage | testCompletionWindowApplyCompletionWithUnresolvableTargetDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionWindowApplyCompletionWithUnresolvableTargetDoesNothing` |
| 248 | LineFoldCalculatorCrashRepro | testBuildFoldsIgnoresOutOfBoundsFoldAndDoesNotCrash | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBuildFoldsIgnoresOutOfBoundsFoldAndDoesNotCrash` |
| 249 | LineFoldCalculatorCrashRepro | testBuildFoldsIgnoresReverseRangeWhenClosingFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildFoldsIgnoresReverseRangeWhenClosingFold` |
| 250 | LineFoldProviderCoverage | testLineFoldProviderLineInfoAccessors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFoldProviderLineInfoAccessors` |
| 251 | LineFoldProviderCoverage | testIndentLevelAtLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentLevelAtLine` |
| 252 | LineFoldProviderCoverage | testIndentationProviderEmitsStartFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentationProviderEmitsStartFold` |
| 253 | LineFoldProviderCoverage | testIndentationProviderEmitsEndFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentationProviderEmitsEndFold` |
| 254 | LineFoldProviderCoverage | testIndentationProviderIgnoresWhitespaceOnlyLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentationProviderIgnoresWhitespaceOnlyLine` |
| 255 | LineFoldProviderCoverage | testIndentationProviderReturnsNothingForLastLineWithoutIndent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentationProviderReturnsNothingForLastLineWithoutIndent` |
| 256 | LineFoldProviderCoverage | testIndentationProviderRespectsTabIndentOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIndentationProviderRespectsTabIndentOption` |
| 257 | LineFoldProviderCoverage | testRangeProviderEmitsStartAndEndFolds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeProviderEmitsStartAndEndFolds` |
| 258 | LineFoldProviderCoverage | testRangeProviderInteriorLineHasNoIndicators | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeProviderInteriorLineHasNoIndicators` |
| 259 | LineFoldProviderCoverage | testRangeProviderSkipsInvalidAndSingleLineRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRangeProviderSkipsInvalidAndSingleLineRanges` |
| 260 | LineFoldProviderCoverage | testRangeProviderWithoutAnyRangesProducesNoFolds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeProviderWithoutAnyRangesProducesNoFolds` |
| 261 | LineFoldProviderCoverage | testRangeProviderRebuildsCacheWhenDocumentLengthChanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeProviderRebuildsCacheWhenDocumentLengthChanges` |
| 262 | LineFoldProviderCoverage | testRangeProviderOutOfBoundsLineNumberIsSafe | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRangeProviderOutOfBoundsLineNumberIsSafe` |
| 263 | LineFoldingCoverage | testEmptyStorageHasNoFolds | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyStorageHasNoFolds` |
| 264 | LineFoldingCoverage | testUpdateFoldsAssignsDistinctIdsAndSortsByStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateFoldsAssignsDistinctIdsAndSortsByStart` |
| 265 | LineFoldingCoverage | testUpdateFoldsReusesIdsAndCollapseState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateFoldsReusesIdsAndCollapseState` |
| 266 | LineFoldingCoverage | testUpdateFoldsHonorsProvidedCollapsedRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateFoldsHonorsProvidedCollapsedRanges` |
| 267 | LineFoldingCoverage | testToggleCollapseIgnoresUnknownFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testToggleCollapseIgnoresUnknownFold` |
| 268 | LineFoldingCoverage | testStorageUpdatedKeepsStoreInSync | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedKeepsStoreInSync` |
| 269 | LineFoldingCoverage | testFoldsQueryRangeIsClampedToStoreLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFoldsQueryRangeIsClampedToStoreLength` |
| 270 | LineFoldingCoverage | testFoldRangeIsHoveringEqual | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFoldRangeIsHoveringEqual` |
| 271 | LineFoldingCoverage | testGetFoldsReadsFoldCache | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetFoldsReadsFoldCache` |
| 272 | LineFoldingCoverage | testGetCachedDepthAtLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetCachedDepthAtLine` |
| 273 | LineFoldingCoverage | testGetCachedFoldAtOutOfBoundsLineReturnsNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testGetCachedFoldAtOutOfBoundsLineReturnsNil` |
| 274 | LineFoldingCoverage | testGetCachedFoldAtPrefersCollapsedFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetCachedFoldAtPrefersCollapsedFold` |
| 275 | LineFoldingCoverage | testEmphasizeBracketsForFoldAddsAndClearsEmphasis | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeBracketsForFoldAddsAndClearsEmphasis` |
| 276 | LineFoldingCoverage | testEmphasizeBracketsForFoldRejectsDocumentEdges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEmphasizeBracketsForFoldRejectsDocumentEdges` |
| 277 | LineFoldingCoverage | testEmphasizeBracketsForFoldRejectsNonBracketCharacters | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEmphasizeBracketsForFoldRejectsNonBracketCharacters` |
| 278 | LineFoldingCoverage | testTextStorageDelegateIgnoresNonCharacterEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextStorageDelegateIgnoresNonCharacterEdits` |
| 279 | LineFoldingCoverage | testTextStorageDelegateUpdatesFoldCache | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextStorageDelegateUpdatesFoldCache` |
| 280 | LineFoldingCoverage | testPlaceholderDelegateColors | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPlaceholderDelegateColors` |
| 281 | LineFoldingCoverage | testPlaceholderDiscardedTogglesCollapse | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPlaceholderDiscardedTogglesCollapse` |
| 282 | LineFoldingCoverage | testChunkedLineIteratorProducesLineInfo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testChunkedLineIteratorProducesLineInfo` |
| 283 | LineFoldingCoverage | testCalculatorYieldsStorageForIndentedDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCalculatorYieldsStorageForIndentedDocument` |
| 284 | LineFoldingCoverage | testWidthIsFiveCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWidthIsFiveCharacters` |
| 285 | LineFoldingCoverage | testDrawWithoutDelegateDoesNotCrash | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDrawWithoutDelegateDoesNotCrash` |
| 286 | LineFoldingCoverage | testDrawUnselected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawUnselected` |
| 287 | LineFoldingCoverage | testDrawSelected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawSelected` |
| 288 | LineFoldingCoverage | testAttachmentActionNotifiesDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentActionNotifiesDelegate` |
| 289 | LineFoldingCoverage | testAttachmentActionWithoutDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentActionWithoutDelegate` |
| 290 | LineFoldingCoverage | testIsFlipped | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsFlipped` |
| 291 | LineFoldingCoverage | testHoverAnimationDetailsEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverAnimationDetailsEquality` |
| 292 | LineFoldingCoverage | testDrawWithoutModelReturnsEarly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawWithoutModelReturnsEarly` |
| 293 | LineFoldingCoverage | testDrawNestedFolds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawNestedFolds` |
| 294 | LineFoldingCoverage | testDrawCollapsedFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawCollapsedFold` |
| 295 | LineFoldingCoverage | testDrawHoveredFold | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawHoveredFold` |
| 296 | LineFoldingCoverage | testSetHoveredFoldStartsAnimationThenSkipsIt | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetHoveredFoldStartsAnimationThenSkipsIt` |
| 297 | LineFoldingCoverage | testResetCursorRectsAndTrackingAreas | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetCursorRectsAndTrackingAreas` |
| 298 | LineFoldingCoverage | testFoldCapInfo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFoldCapInfo` |
| 299 | MarkdownHighlightOverlap | testStyledRangeContainerWithConflictingCaptures | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyledRangeContainerWithConflictingCaptures` |
| 300 | MarkdownHighlightOverlap | testHighlightRangeOverlapDetection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightRangeOverlapDetection` |
| 301 | MarkdownHighlightOverlap | testMultipleOverlappingHighlights | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultipleOverlappingHighlights` |
| 302 | MarkdownHighlightOverlap | testOverlappingRangesShouldBeDeduplicated | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOverlappingRangesShouldBeDeduplicated` |
| 303 | MarkdownHighlightOverlap | testQueryHighlightsShouldNotReturnOverlappingRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsShouldNotReturnOverlappingRanges` |
| 304 | RangeStoreCoverage | testInitialStoreIsSingleEmptyRun | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInitialStoreIsSingleEmptyRun` |
| 305 | RangeStoreCoverage | testZeroLengthDocumentHasNoRuns | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testZeroLengthDocumentHasNoRuns` |
| 306 | RangeStoreCoverage | testSetValueSplitsSurroundingRuns | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetValueSplitsSurroundingRuns` |
| 307 | RangeStoreCoverage | testSetAdjacentEqualValuesCoalesces | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetAdjacentEqualValuesCoalesces` |
| 308 | RangeStoreCoverage | testSetRunsWithEmptyValuedElementCoalescesWithNil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSetRunsWithEmptyValuedElementCoalescesWithNil` |
| 309 | RangeStoreCoverage | testSetRunsBeyondDocumentExtendsStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetRunsBeyondDocumentExtendsStorage` |
| 310 | RangeStoreCoverage | testRunsInPartialRangeIsClippedToRunBoundaries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInPartialRangeIsClippedToRunBoundaries` |
| 311 | RangeStoreCoverage | testRunsInRepeatedIdenticalQueryUsesCache | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInRepeatedIdenticalQueryUsesCache` |
| 312 | RangeStoreCoverage | testFindIndexReportsOffsetInsideRun | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindIndexReportsOffsetInsideRun` |
| 313 | RangeStoreCoverage | testStorageUpdatedDeletion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedDeletion` |
| 314 | RangeStoreCoverage | testStorageUpdatedReplacementGrowsDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedReplacementGrowsDocument` |
| 315 | RangeStoreCoverage | testStorageUpdatedReplacedCharactersInsert | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedReplacedCharactersInsert` |
| 316 | RangeStoreCoverage | testStorageUpdatedReplacedCharactersRemove | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedReplacedCharactersRemove` |
| 317 | RangeStoreCoverage | testStorageUpdatedRemovesAllContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedRemovesAllContent` |
| 318 | RangeStoreCoverage | testCoalesceNearbyMergesEqualRunBefore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCoalesceNearbyMergesEqualRunBefore` |
| 319 | RangeStoreCoverage | testCoalesceNearbyMergesEqualRunAfter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCoalesceNearbyMergesEqualRunAfter` |
| 320 | RangeStoreCoverage | testCoalesceNearbyLeavesDifferentValuesAlone | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCoalesceNearbyLeavesDifferentValuesAlone` |
| 321 | RangeStoreCoverage | testOffsetMetricSizes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOffsetMetricSizes` |
| 322 | RangeStoreCoverage | testStoredRunCompareValue | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStoredRunCompareValue` |
| 323 | RangeStoreCoverage | testStoredRunRopeElementProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStoredRunRopeElementProperties` |
| 324 | RangeStoreCoverage | testStoredRunSplit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStoredRunSplit` |
| 325 | RangeStoreCoverage | testStoredRunEmptyLengthIsZeroLength | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testStoredRunEmptyLengthIsZeroLength` |
| 326 | RangeStoreCoverage | testRangeStoreRunBasics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeStoreRunBasics` |
| 327 | RangeStoreCoverage | testRangeStoreRunDebugDescription | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeStoreRunDebugDescription` |
| 328 | Smoke | testCanConstructImages | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCanConstructImages` |
| 329 | SourceEditorCore | testFindMethodDisplayNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindMethodDisplayNames` |
| 330 | SourceEditorCore | testFindPanelModeDisplayNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindPanelModeDisplayNames` |
| 331 | SourceEditorCore | testFindPanelClearsStaleCurrentMatchIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindPanelClearsStaleCurrentMatchIndex` |
| 332 | SourceEditorCore | testFindPanelKeepsValidCurrentMatchIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindPanelKeepsValidCurrentMatchIndex` |
| 333 | SourceEditorCore | testFindPanelReplacementShiftsLaterMatchesByReplacementDelta | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindPanelReplacementShiftsLaterMatchesByReplacementDelta` |
| 334 | SourceEditorCore | testInvisibleCharactersEmptyDisablesAllTriggers | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInvisibleCharactersEmptyDisablesAllTriggers` |
| 335 | SourceEditorCore | testInvisibleCharactersTriggerCharactersFollowEnabledGroups | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInvisibleCharactersTriggerCharactersFollowEnabledGroups` |
| 336 | SourceEditorCore | testInvisibleCharactersCodableRoundTripPreservesReplacements | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInvisibleCharactersCodableRoundTripPreservesReplacements` |
| 337 | SourceEditorCore | testTreeSitterByteRangeDoublesUTF16Offsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTreeSitterByteRangeDoublesUTF16Offsets` |
| 338 | SourceEditorCore | testTreeSitterByteRangeRejectsNegativeRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTreeSitterByteRangeRejectsNegativeRanges` |
| 339 | SourceEditorCore | testTreeSitterByteRangeRejectsOverflowingRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTreeSitterByteRangeRejectsOverflowingRanges` |
| 340 | SourceEditorCore | testRangeStoreIgnoresInvalidStorageEditRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRangeStoreIgnoresInvalidStorageEditRanges` |
| 341 | SourceEditorCore | testRangeStoreIgnoresOverflowingStorageEditRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeStoreIgnoresOverflowingStorageEditRanges` |
| 342 | StyledRangeContainerCoverage | testStyleElementIsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testStyleElementIsEmpty` |
| 343 | StyledRangeContainerCoverage | testStyleElementCombineLowerPriorityKeepsOwnCapture | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementCombineLowerPriorityKeepsOwnCapture` |
| 344 | StyledRangeContainerCoverage | testStyleElementCombineLowerPriorityFallsBackToOtherCapture | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementCombineLowerPriorityFallsBackToOtherCapture` |
| 345 | StyledRangeContainerCoverage | testStyleElementCombineLowerPriorityWithNilOther | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementCombineLowerPriorityWithNilOther` |
| 346 | StyledRangeContainerCoverage | testStyleElementCombineHigherPriorityPrefersOtherCapture | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementCombineHigherPriorityPrefersOtherCapture` |
| 347 | StyledRangeContainerCoverage | testStyleElementCombineHigherPriorityFallsBackToOwnCapture | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementCombineHigherPriorityFallsBackToOwnCapture` |
| 348 | StyledRangeContainerCoverage | testStyleElementCombineHigherPriorityWithNilOther | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementCombineHigherPriorityWithNilOther` |
| 349 | StyledRangeContainerCoverage | testStyleElementDebugDescription | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleElementDebugDescription` |
| 350 | StyledRangeContainerCoverage | testRunStateAccessors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunStateAccessors` |
| 351 | StyledRangeContainerCoverage | testInitCreatesAStoreForEveryProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInitCreatesAStoreForEveryProvider` |
| 352 | StyledRangeContainerCoverage | testAddProviderUsesTheGivenPriority | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddProviderUsesTheGivenPriority` |
| 353 | StyledRangeContainerCoverage | testSetPriorityUpdatesAnExistingProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetPriorityUpdatesAnExistingProvider` |
| 354 | StyledRangeContainerCoverage | testSetPriorityForUnknownProviderIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSetPriorityForUnknownProviderIsANoOp` |
| 355 | StyledRangeContainerCoverage | testRemoveProviderClearsHighlightsAndNotifiesDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveProviderClearsHighlightsAndNotifiesDelegate` |
| 356 | StyledRangeContainerCoverage | testRemoveUnknownProviderIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRemoveUnknownProviderIsANoOp` |
| 357 | StyledRangeContainerCoverage | testApplyHighlightResultFillsGapsWithEmptyRuns | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplyHighlightResultFillsGapsWithEmptyRuns` |
| 358 | StyledRangeContainerCoverage | testApplyHighlightResultSkipsOverlappingHighlights | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultSkipsOverlappingHighlights` |
| 359 | StyledRangeContainerCoverage | testApplyHighlightResultClipsHighlightsToTheRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultClipsHighlightsToTheRange` |
| 360 | StyledRangeContainerCoverage | testApplyHighlightResultDropsHighlightsOutsideTheRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultDropsHighlightsOutsideTheRange` |
| 361 | StyledRangeContainerCoverage | testApplyHighlightResultWithRangeOutsideTheDocumentDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultWithRangeOutsideTheDocumentDoesNothing` |
| 362 | StyledRangeContainerCoverage | testApplyHighlightResultWithEmptyRangeDoesNothing | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplyHighlightResultWithEmptyRangeDoesNothing` |
| 363 | StyledRangeContainerCoverage | testApplyHighlightResultClampsRangeToStorageLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultClampsRangeToStorageLength` |
| 364 | StyledRangeContainerCoverage | testApplyHighlightResultNotifiesDelegateWithTheClampedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultNotifiesDelegateWithTheClampedRange` |
| 365 | StyledRangeContainerCoverage | testApplyHighlightResultPreservesModifiers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyHighlightResultPreservesModifiers` |
| 366 | StyledRangeContainerCoverage | testRunsInPrefersTheLowerPriorityProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInPrefersTheLowerPriorityProvider` |
| 367 | StyledRangeContainerCoverage | testRunsInHonoursUpdatedPriorities | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInHonoursUpdatedPriorities` |
| 368 | StyledRangeContainerCoverage | testRunsInSlicesProvidersWithDifferentLengths | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInSlicesProvidersWithDifferentLengths` |
| 369 | StyledRangeContainerCoverage | testRunsInUnionsModifiersFromBothProviders | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInUnionsModifiersFromBothProviders` |
| 370 | StyledRangeContainerCoverage | testRunsInForASubRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRunsInForASubRange` |
| 371 | StyledRangeContainerCoverage | testStorageUpdatedShiftsEveryProviderStore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStorageUpdatedShiftsEveryProviderStore` |
| 372 | StyledRangeContainerCoverage | testUpdateStorageLengthGrowsEveryStore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateStorageLengthGrowsEveryStore` |
| 373 | StyledRangeContainerCoverage | testUpdateStorageLengthShrinksEveryStore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateStorageLengthShrinksEveryStore` |
| 374 | StyledRangeContainerCoverage | testUpdateStorageLengthToTheSameLengthIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUpdateStorageLengthToTheSameLengthIsANoOp` |
| 375 | StyledRangeContainerCoverage | testExportHighlightRangesForEmptyDocumentIsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExportHighlightRangesForEmptyDocumentIsEmpty` |
| 376 | StyledRangeContainerExport | testExportHighlightRangesReturnsOnlyNonEmptyCaptures | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExportHighlightRangesReturnsOnlyNonEmptyCaptures` |
| 377 | StyledRangeContainerExport | testExportHighlightRangesForUnknownProviderIsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExportHighlightRangesForUnknownProviderIsEmpty` |
| 378 | StyledRangeContainerExport | testExportHighlightRangesAfterStorageUpdateShiftsRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExportHighlightRangesAfterStorageUpdateShiftsRanges` |
| 379 | StyledRangeContainerExport | testThrowOrReturnSuccess | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThrowOrReturnSuccess` |
| 380 | StyledRangeContainerExport | testThrowOrReturnFailureThrows | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThrowOrReturnFailureThrows` |
| 381 | StyledRangeContainerExport | testIsSuccess | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsSuccess` |
| 382 | SuggestionModelCoverage | testShowCompletionsWithoutAWindowReturnsEarly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowCompletionsWithoutAWindowReturnsEarly` |
| 383 | SuggestionModelCoverage | testShowCompletionsCancelsAPendingRequestTask | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowCompletionsCancelsAPendingRequestTask` |
| 384 | SuggestionModelCoverage | testCursorsUpdatedWithADifferentTextViewCloses | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorsUpdatedWithADifferentTextViewCloses` |
| 385 | SuggestionModelCoverage | testCursorsUpdatedWithNilItemsCloses | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorsUpdatedWithNilItemsCloses` |
| 386 | SuggestionModelCoverage | testCursorsUpdatedWithEmptyItemsCloses | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCursorsUpdatedWithEmptyItemsCloses` |
| 387 | SuggestionModelCoverage | testCursorsUpdatedReplacesTheItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorsUpdatedReplacesTheItems` |
| 388 | SuggestionModelCoverage | testCursorsUpdatedIsIgnoredWhileARequestIsInFlight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorsUpdatedIsIgnoredWhileARequestIsInFlight` |
| 389 | SuggestionModelCoverage | testDidSelectForwardsToTheDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDidSelectForwardsToTheDelegate` |
| 390 | SuggestionModelCoverage | testDidSelectWithoutADelegateIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDidSelectWithoutADelegateIsANoOp` |
| 391 | SuggestionModelCoverage | testApplySelectedItemWithoutAnActiveTextViewIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplySelectedItemWithoutAnActiveTextViewIsANoOp` |
| 392 | SuggestionModelCoverage | testApplySelectedItemForwardsToTheDelegateAndClosesTheWindow | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplySelectedItemForwardsToTheDelegateAndClosesTheWindow` |
| 393 | SuggestionModelCoverage | testApplySelectedItemWithoutAWindowStillApplies | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplySelectedItemWithoutAWindowStillApplies` |
| 394 | SuggestionModelCoverage | testWillCloseClearsItemsAndTheActiveTextView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWillCloseClearsItemsAndTheActiveTextView` |
| 395 | SuggestionModelCoverage | testSyntaxHighlightsReturnsNilWithoutASourcePreview | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyntaxHighlightsReturnsNilWithoutASourcePreview` |
| 396 | SuggestionModelCoverage | testSyntaxHighlightsReturnsNilWithoutAnActiveTextView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyntaxHighlightsReturnsNilWithoutAnActiveTextView` |
| 397 | SuggestionModelCoverage | testSyntaxHighlightsReturnsNilWithoutARegisteredGrammar | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyntaxHighlightsReturnsNilWithoutARegisteredGrammar` |
| 398 | SuggestionModelCoverage | testTriggerCharactersIsNilWithoutAController | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerCharactersIsNilWithoutAController` |
| 399 | SuggestionModelCoverage | testTriggerCharactersReflectsTheConfiguration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerCharactersReflectsTheConfiguration` |
| 400 | SuggestionModelCoverage | testTextViewReplacementWithoutAControllerDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewReplacementWithoutAControllerDoesNothing` |
| 401 | SuggestionModelCoverage | testTextViewReplacementWithoutACompletionDelegateDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewReplacementWithoutACompletionDelegateDoesNothing` |
| 402 | SuggestionModelCoverage | testTextViewReplacementWithANegativeDeltaDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewReplacementWithANegativeDeltaDoesNothing` |
| 403 | SuggestionModelCoverage | testTextViewReplacementWithANonTriggerCharacterDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewReplacementWithANonTriggerCharacterDoesNothing` |
| 404 | SuggestionModelCoverage | testSelectionUpdatedWithoutAControllerDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionUpdatedWithoutAControllerDoesNothing` |
| 405 | SuggestionModelCoverage | testSelectionUpdatedWithoutACompletionDelegateDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionUpdatedWithoutACompletionDelegateDoesNothing` |
| 406 | SuggestionModelCoverage | testTextViewReplacementWithATriggerCharacterUpdatesTheSuggestionItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewReplacementWithATriggerCharacterUpdatesTheSuggestionItems` |
| 407 | SuggestionModelCoverage | testSelectionUpdatedForwardsANewPositionToTheSuggestionController | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionUpdatedForwardsANewPositionToTheSuggestionController` |
| 408 | SuggestionModelCoverage | testSelectionUpdatedIgnoresTheLastReplacedPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionUpdatedIgnoresTheLastReplacedPosition` |
| 409 | SyntaxHighlightRestorer | testRestoreAppliesCaptureBeforeAsyncHighlight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRestoreAppliesCaptureBeforeAsyncHighlight` |
| 410 | TagFilterCoverage | testVoidTagsContainsTheDocumentedElements | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVoidTagsContainsTheDocumentedElements` |
| 411 | TagFilterCoverage | testShouldProcessTagsOnlyMatchesMarkupGrammars | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShouldProcessTagsOnlyMatchesMarkupGrammars` |
| 412 | TagFilterCoverage | testNonPositiveDeltaIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNonPositiveDeltaIsIgnored` |
| 413 | TagFilterCoverage | testMutationAtDocumentStartIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMutationAtDocumentStartIsIgnored` |
| 414 | TagFilterCoverage | testMutationNotPrecededByClosingAngleBracketIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMutationNotPrecededByClosingAngleBracketIsIgnored` |
| 415 | TagFilterCoverage | testMutationAfterClosingAngleBracketWithoutTreeSitterStateIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMutationAfterClosingAngleBracketWithoutTreeSitterStateIsIgnored` |
| 416 | TagFilterCoverage | testMutationAfterClosingAngleBracketWithAttachedClientStillFindsNoTags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMutationAfterClosingAngleBracketWithAttachedClientStillFindsNoTags` |
| 417 | TagFilterCoverage | testFindTagPairsReturnsNilWithoutTreeSitterState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindTagPairsReturnsNilWithoutTreeSitterState` |
| 418 | TagFilterCoverage | testFindTagPairsReturnsNilWhenNoNodesExistAtTheLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindTagPairsReturnsNilWhenNoNodesExistAtTheLocation` |
| 419 | TagFilterCoverage | testTagFilterIsNotInstalledForPlainText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTagFilterIsNotInstalledForPlainText` |
| 420 | TagFilterCoverage | testTagFilterIsNotInstalledWithoutATreeSitterClient | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTagFilterIsNotInstalledWithoutATreeSitterClient` |
| 421 | TagFilterCoverage | testTagFilterIsInstalledForAnHtmlLikeLanguageWithATreeSitterClient | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTagFilterIsInstalledForAnHtmlLikeLanguageWithATreeSitterClient` |
| 422 | TextViewControllerCoverage | testSetCursorPositionsWithRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetCursorPositionsWithRange` |
| 423 | TextViewControllerCoverage | testSetCursorPositionsWithLineAndColumn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetCursorPositionsWithLineAndColumn` |
| 424 | TextViewControllerCoverage | testSetCursorPositionsWithStartAndEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetCursorPositionsWithStartAndEnd` |
| 425 | TextViewControllerCoverage | testSetCursorPositionsOnEmptyDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSetCursorPositionsOnEmptyDocument` |
| 426 | TextViewControllerCoverage | testSetCursorPositionsSkipsInvalidPositions | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSetCursorPositionsSkipsInvalidPositions` |
| 427 | TextViewControllerCoverage | testSetCursorPositionsScrollToVisible | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetCursorPositionsScrollToVisible` |
| 428 | TextViewControllerCoverage | testUpdateCursorPositionForEmptySelection | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUpdateCursorPositionForEmptySelection` |
| 429 | TextViewControllerCoverage | testUpdateCursorPositionForRangeSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateCursorPositionForRangeSelection` |
| 430 | TextViewControllerCoverage | testResolveCursorPositionFromRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveCursorPositionFromRange` |
| 431 | TextViewControllerCoverage | testResolveCursorPositionFromLineAndColumn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveCursorPositionFromLineAndColumn` |
| 432 | TextViewControllerCoverage | testResolveCursorPositionWithStartAndEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveCursorPositionWithStartAndEnd` |
| 433 | TextViewControllerCoverage | testResolveCursorPositionClampsColumn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveCursorPositionClampsColumn` |
| 434 | TextViewControllerCoverage | testResolveCursorPositionRejectsInvalidInput | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testResolveCursorPositionRejectsInvalidInput` |
| 435 | TextViewControllerCoverage | testHandleIndentAddsIndentation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleIndentAddsIndentation` |
| 436 | TextViewControllerCoverage | testHandleIndentRemovesIndentation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleIndentRemovesIndentation` |
| 437 | TextViewControllerCoverage | testHandleIndentMultipleLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleIndentMultipleLines` |
| 438 | TextViewControllerCoverage | testHandleIndentRemovesPartialLeadingSpaces | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleIndentRemovesPartialLeadingSpaces` |
| 439 | TextViewControllerCoverage | testHandleIndentWithTabIndentOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleIndentWithTabIndentOption` |
| 440 | TextViewControllerCoverage | testHandleIndentWithoutCursorPositionsDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleIndentWithoutCursorPositionsDoesNothing` |
| 441 | TextViewControllerCoverage | testCountLeadingSpacesUpTo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCountLeadingSpacesUpTo` |
| 442 | TextViewControllerCoverage | testMultipleLinesHighlighted | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultipleLinesHighlighted` |
| 443 | TextViewControllerCoverage | testGetOverlappingLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetOverlappingLines` |
| 444 | TextViewControllerCoverage | testMoveLinesUp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLinesUp` |
| 445 | TextViewControllerCoverage | testMoveLinesDown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLinesDown` |
| 446 | TextViewControllerCoverage | testMoveLinesUpAtFirstLineDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLinesUpAtFirstLineDoesNothing` |
| 447 | TextViewControllerCoverage | testMoveLinesDownAtLastLineDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLinesDownAtLastLineDoesNothing` |
| 448 | TextViewControllerCoverage | testMoveLinesWithoutCursorPositionsDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLinesWithoutCursorPositionsDoesNothing` |
| 449 | TextViewControllerCoverage | testEmphasizeSelectionPairsForwards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeSelectionPairsForwards` |
| 450 | TextViewControllerCoverage | testEmphasizeSelectionPairsBackwards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeSelectionPairsBackwards` |
| 451 | TextViewControllerCoverage | testEmphasizeSelectionPairsDisabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeSelectionPairsDisabled` |
| 452 | TextViewControllerCoverage | testEmphasizeSelectionPairsAtDocumentStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeSelectionPairsAtDocumentStart` |
| 453 | TextViewControllerCoverage | testEmphasizeSelectionPairsWithBorderedEmphasis | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeSelectionPairsWithBorderedEmphasis` |
| 454 | TextViewControllerCoverage | testEmphasizeSelectionPairsWithUnderlineEmphasis | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasizeSelectionPairsWithUnderlineEmphasis` |
| 455 | TextViewControllerCoverage | testFindClosingPairForwardsAndBackwards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindClosingPairForwardsAndBackwards` |
| 456 | TextViewControllerCoverage | testSetUpTextFormationAndShouldApplyMutation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetUpTextFormationAndShouldApplyMutation` |
| 457 | TextViewControllerCoverage | testShouldApplyMutationAllowsPlainInsertions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShouldApplyMutationAllowsPlainInsertions` |
| 458 | TextViewControllerCoverage | testShouldApplyMutationWithOpenPairFilter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShouldApplyMutationWithOpenPairFilter` |
| 459 | TextViewControllerCoverage | testShouldApplyMutationWithDeleteCloseFilter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShouldApplyMutationWithDeleteCloseFilter` |
| 460 | TextViewControllerCoverage | testHandleCommandSlashAddsLineComments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleCommandSlashAddsLineComments` |
| 461 | TextViewControllerCoverage | testHandleCommandSlashRemovesLineComments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleCommandSlashRemovesLineComments` |
| 462 | TextViewControllerCoverage | testHandleCommandSlashAcrossMultipleLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleCommandSlashAcrossMultipleLines` |
| 463 | TextViewControllerCoverage | testHandleCommandSlashWithoutCursorDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleCommandSlashWithoutCursorDoesNothing` |
| 464 | TextViewControllerCoverage | testHandleCommandSlashWithoutCommentSupportDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleCommandSlashWithoutCommentSupportDoesNothing` |
| 465 | TextViewControllerCoverage | testHandleCommandSlashWithBlockComments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleCommandSlashWithBlockComments` |
| 466 | TextViewControllerCoverage | testGenerateParagraphStyle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGenerateParagraphStyle` |
| 467 | TextViewControllerCoverage | testStyleViewsAndUpdateContentInsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStyleViewsAndUpdateContentInsets` |
| 468 | TextViewControllerCoverage | testUpdateTextInsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateTextInsets` |
| 469 | TextViewControllerCoverage | testSetTextAndGutterDiagnosticMarks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetTextAndGutterDiagnosticMarks` |
| 470 | TextViewControllerCoverage | testExportAndRestoreHighlightSnapshot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExportAndRestoreHighlightSnapshot` |
| 471 | ToggleCommentCoverage | testCursorOutsideTheDocumentIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorOutsideTheDocumentIsIgnored` |
| 472 | ToggleCommentCoverage | testLanguageWithoutAnyCommentSupportIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLanguageWithoutAnyCommentSupportIsIgnored` |
| 473 | ToggleCommentCoverage | testSingleLineInsert | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleLineInsert` |
| 474 | ToggleCommentCoverage | testSingleLineRemoval | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleLineRemoval` |
| 475 | ToggleCommentCoverage | testEmptyLineReceivesAComment | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyLineReceivesAComment` |
| 476 | ToggleCommentCoverage | testEndLineRecheckWhenTheFirstLineIsAlreadyCommented | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEndLineRecheckWhenTheFirstLineIsAlreadyCommented` |
| 477 | ToggleCommentCoverage | testFullyCommentedSelectionIsUncommented | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFullyCommentedSelectionIsUncommented` |
| 478 | ToggleCommentCoverage | testIntermediateLinesAreCommented | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIntermediateLinesAreCommented` |
| 479 | ToggleCommentCoverage | testIntermediateLinesAreUncommented | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIntermediateLinesAreUncommented` |
| 480 | ToggleCommentCoverage | testBlockCommentAcrossThreeLinesCachesIntermediateContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBlockCommentAcrossThreeLinesCachesIntermediateContent` |
| 481 | ToggleCommentCoverage | testBlockCommentWrapsTheSelectedLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBlockCommentWrapsTheSelectedLines` |
| 482 | ToggleCommentCoverage | testSelectionStartsOnTheSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionStartsOnTheSecondLine` |
| 483 | ToggleCommentCoverage | testSelectionEndingAtTheEndOfTheFirstLineIncludesTheSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionEndingAtTheEndOfTheFirstLineIncludesTheSecondLine` |
| 484 | TreeSitterClientAsyncCoverage | testAttachLogsWhenVerboseIsEnabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachLogsWhenVerboseIsEnabled` |
| 485 | TreeSitterClientAsyncCoverage | testAttachLogsWhenVerboseIsEnabledAndTheStateComesFromTheStore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachLogsWhenVerboseIsEnabledAndTheStateComesFromTheStore` |
| 486 | TreeSitterClientAsyncCoverage | testApplyEditRunsAsynchronouslyForLongEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyEditRunsAsynchronouslyForLongEdits` |
| 487 | TreeSitterClientAsyncCoverage | testApplyEditRunsAsynchronouslyForLongDocuments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyEditRunsAsynchronouslyForLongDocuments` |
| 488 | TreeSitterClientAsyncCoverage | testApplyEditFallsBackToAsyncWhenSyncIsUnavailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyEditFallsBackToAsyncWhenSyncIsUnavailable` |
| 489 | TreeSitterClientAsyncCoverage | testApplyEditCancellationQueuesTheEditAndReportsCancellation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyEditCancellationQueuesTheEditAndReportsCancellation` |
| 490 | TreeSitterClientAsyncCoverage | testQueryHighlightsForRunsAsynchronouslyForLongQueries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsForRunsAsynchronouslyForLongQueries` |
| 491 | TreeSitterClientAsyncCoverage | testQueryHighlightsForRunsAsynchronouslyForLongDocuments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsForRunsAsynchronouslyForLongDocuments` |
| 492 | TreeSitterClientAsyncCoverage | testQueryHighlightsForFallsBackToAsyncWhenSyncIsUnavailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsForFallsBackToAsyncWhenSyncIsUnavailable` |
| 493 | TreeSitterClientAsyncCoverage | testQueryHighlightsForCancellationReportsCancellation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsForCancellationReportsCancellation` |
| 494 | TreeSitterClientAsyncCoverage | testQueryHighlightsForFailsWhenTheClientHasNoState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsForFailsWhenTheClientHasNoState` |
| 495 | TreeSitterClientAsyncCoverage | testAsyncNodesAtWithInvalidRangeReturnsEmpty | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAsyncNodesAtWithInvalidRangeReturnsEmpty` |
| 496 | TreeSitterClientAsyncCoverage | testAsyncNodesAtLocationForwardsToTheRangeVariant | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAsyncNodesAtLocationForwardsToTheRangeVariant` |
| 497 | TreeSitterClientAsyncCoverage | testAsyncNodesAtWorksBeforeSetUp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAsyncNodesAtWorksBeforeSetUp` |
| 498 | TreeSitterClientCoverage | testRootNodesIsEmptyWithoutGrammar | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRootNodesIsEmptyWithoutGrammar` |
| 499 | TreeSitterClientCoverage | testRootNodesIsEmptyBeforeSetUp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRootNodesIsEmptyBeforeSetUp` |
| 500 | TreeSitterClientCoverage | testNodesAtLocationIsEmptyWithoutGrammar | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testNodesAtLocationIsEmptyWithoutGrammar` |
| 501 | TreeSitterClientCoverage | testNodesAtRangeIsEmptyWithoutGrammar | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testNodesAtRangeIsEmptyWithoutGrammar` |
| 502 | TreeSitterClientCoverage | testNodesAtInvalidRangeReturnsEmpty | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testNodesAtInvalidRangeReturnsEmpty` |
| 503 | TreeSitterClientCoverage | testNodesAtAsyncVariantsAreEmptyWithoutGrammar | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testNodesAtAsyncVariantsAreEmptyWithoutGrammar` |
| 504 | TreeSitterClientCoverage | testQueryWithoutReadCallbackReturnsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testQueryWithoutReadCallbackReturnsEmpty` |
| 505 | TreeSitterClientCoverage | testQueryHighlightsForRangeWithoutStateReturnsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testQueryHighlightsForRangeWithoutStateReturnsEmpty` |
| 506 | TreeSitterClientCoverage | testQueryHighlightsForRangeWithStateButNoTreeReturnsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testQueryHighlightsForRangeWithStateButNoTreeReturnsEmpty` |
| 507 | TreeSitterClientCoverage | testQueryLayerHighlightsWithoutTreeReturnsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testQueryLayerHighlightsWithoutTreeReturnsEmpty` |
| 508 | TreeSitterClientCoverage | testHighlightsFromCursorIsUnreachableWithoutAQueryCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightsFromCursorIsUnreachableWithoutAQueryCursor` |
| 509 | TreeSitterClientCoverage | testApplyEditWithoutStateReturnsEmptyIndexSet | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplyEditWithoutStateReturnsEmptyIndexSet` |
| 510 | TreeSitterClientCoverage | testApplyEditWithoutReadBlockReturnsEmptyIndexSet | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplyEditWithoutReadBlockReturnsEmptyIndexSet` |
| 511 | TreeSitterClientCoverage | testApplyEditWithStateReplacesStateAndClearsPendingEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyEditWithStateReplacesStateAndClearsPendingEdits` |
| 512 | TreeSitterClientCoverage | testApplyEditOnTextViewReportsInvalidatedRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testApplyEditOnTextViewReportsInvalidatedRanges` |
| 513 | TreeSitterClientCoverage | testWillApplyEditRecordsOldEndPoint | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWillApplyEditRecordsOldEndPoint` |
| 514 | TreeSitterClientCoverage | testQuickHighlightWithoutGrammarReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQuickHighlightWithoutGrammarReturnsNil` |
| 515 | TreeSitterClientCoverage | testDetachClearsStateAndAttachedKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetachClearsStateAndAttachedKey` |
| 516 | TreeSitterClientCoverage | testDetachWithoutStateIsANoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDetachWithoutStateIsANoOp` |
| 517 | TreeSitterClientCoverage | testAttachReusesStateFromDocumentStore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachReusesStateFromDocumentStore` |
| 518 | TreeSitterClientCoverage | testApplyInputEditAfterRangeLeavesRangeUntouched | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInputEditAfterRangeLeavesRangeUntouched` |
| 519 | TreeSitterClientCoverage | testApplyInputEditEntirelyBeforeRangeShiftsLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInputEditEntirelyBeforeRangeShiftsLocation` |
| 520 | TreeSitterClientCoverage | testApplyInputEditSpanningRangeStartClipsLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInputEditSpanningRangeStartClipsLength` |
| 521 | TreeSitterClientCoverage | testApplyInputEditPureInsertionAtRangeStartMovesLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInputEditPureInsertionAtRangeStartMovesLocation` |
| 522 | TreeSitterClientCoverage | testApplyInputEditInsideRangeAdjustsLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInputEditInsideRangeAdjustsLength` |
| 523 | TreeSitterClientCoverage | testApplyInputEditAtRangeEndWithoutInsertionLeavesRangeUntouched | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInputEditAtRangeEndWithoutInsertionLeavesRangeUntouched` |
| 524 | TreeSitterClientCoverage | testInputEditInitFromTextView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInputEditInitFromTextView` |
| 525 | TreeSitterClientCoverage | testInputEditInitRejectsNegativeResultingLength | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInputEditInitRejectsNegativeResultingLength` |
| 526 | TreeSitterDocumentStore | testReattachSameDocumentKeyReusesStateWithoutCancelledQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReattachSameDocumentKeyReusesStateWithoutCancelledQuery` |
| 527 | TreeSitterExecutorCoverage | testPriorityIsOrdered | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPriorityIsOrdered` |
| 528 | TreeSitterExecutorCoverage | testExecSyncReturnsOperationValue | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecSyncReturnsOperationValue` |
| 529 | TreeSitterExecutorCoverage | testExecSyncFailsWhileAnotherSyncOperationIsRunning | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecSyncFailsWhileAnotherSyncOperationIsRunning` |
| 530 | TreeSitterExecutorCoverage | testExecSyncIsAvailableAgainAfterTheQueueDrains | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecSyncIsAvailableAgainAfterTheQueueDrains` |
| 531 | TreeSitterExecutorCoverage | testExecSyncIsUnavailableWhileAnAsyncTaskHoldsTheQueue | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecSyncIsUnavailableWhileAnAsyncTaskHoldsTheQueue` |
| 532 | TreeSitterExecutorCoverage | testExecAsyncRunsTheOperation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecAsyncRunsTheOperation` |
| 533 | TreeSitterExecutorCoverage | testExecAsyncDefaultsToAccessPriorityAndSerializesNonAccessTasks | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExecAsyncDefaultsToAccessPriorityAndSerializesNonAccessTasks` |
| 534 | TreeSitterExecutorCoverage | testCancelAllBelowCancelsQueuedLowerPriorityTasks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCancelAllBelowCancelsQueuedLowerPriorityTasks` |
| 535 | TreeSitterExecutorCoverage | testCancelAllBelowKeepsTasksAtOrAboveTheGivenPriority | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCancelAllBelowKeepsTasksAtOrAboveTheGivenPriority` |
| 536 | TreeSitterExecutorCoverage | testCancelAllBelowAccessCancelsNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCancelAllBelowAccessCancelsNothing` |
| 537 | TreeSitterExecutorCoverage | testExecReturnsTheOperationValue | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecReturnsTheOperationValue` |
| 538 | TreeSitterExecutorCoverage | testExecThrowsCancellationErrorWhenCancelled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecThrowsCancellationErrorWhenCancelled` |
| 539 | TreeSitterHighlight | testQueryHighlightsWithoutStateReturnsCancelled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsWithoutStateReturnsCancelled` |
| 540 | TreeSitterHighlight | testSetUpPostsStateDidUpdateNotification | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetUpPostsStateDidUpdateNotification` |
| 541 | TreeSitterHighlight | testQueryHighlightsAfterSyncSetUpReturnsSuccess | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryHighlightsAfterSyncSetUpReturnsSuccess` |
| 542 | TreeSitterHighlight | testSetLanguageDoesNotClearExistingAttributesWhenPolicyPreserve | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetLanguageDoesNotClearExistingAttributesWhenPolicyPreserve` |
| 543 | TreeSitterHighlight | testCancelledQueryDoesNotApplyHighlightsUntilRetrySucceeds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testCancelledQueryDoesNotApplyHighlightsUntilRetrySucceeds` |
| 544 | TreeSitterHighlight | testCancelledQueryDoesNotApplyHighlightsImmediately | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCancelledQueryDoesNotApplyHighlightsImmediately` |
| 545 | TreeSitterLargeFilePerformance | testTreeSitterStateInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTreeSitterStateInitialization` |
| 546 | TreeSitterLargeFilePerformance | testHighlightQueryPerformance | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightQueryPerformance` |
| 547 | TreeSitterLargeFilePerformance | testIncrementalParseAfterEdit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIncrementalParseAfterEdit` |
| 548 | TreeSitterLargeFilePerformance | testFullFileHighlighting | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFullFileHighlighting` |
| 549 | TreeSitterLargeFilePerformance | testDifferentLanguageParsing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDifferentLanguageParsing` |
| 550 | TreeSitterStateCoverage | testStateHasOnePrimaryLayerWithoutGrammar | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStateHasOnePrimaryLayerWithoutGrammar` |
| 551 | TreeSitterStateCoverage | testStateCopyProducesDisconnectedLayers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStateCopyProducesDisconnectedLayers` |
| 552 | TreeSitterStateCoverage | testRemoveLanguageLayerAtIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveLanguageLayerAtIndex` |
| 553 | TreeSitterStateCoverage | testRemoveLanguageLayersInSet | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveLanguageLayersInSet` |
| 554 | TreeSitterStateCoverage | testRemoveLanguageLayersWithUnrelatedSetKeepsLayers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveLanguageLayersWithUnrelatedSetKeepsLayers` |
| 555 | TreeSitterStateCoverage | testAddLanguageLayerWithUnknownGrammarReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddLanguageLayerWithUnknownGrammarReturnsNil` |
| 556 | TreeSitterStateCoverage | testUpdateInjectedLayersWithoutInjectionSupportReturnsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUpdateInjectedLayersWithoutInjectionSupportReturnsEmpty` |
| 557 | TreeSitterStateCoverage | testUpdateInjectedLayersRemovesUntouchedLayers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateInjectedLayersRemovesUntouchedLayers` |
| 558 | TreeSitterStateCoverage | testLanguageLayerEqualityAndHashing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLanguageLayerEqualityAndHashing` |
| 559 | TreeSitterStateCoverage | testLanguageLayerCopyKeepsIdentityFields | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLanguageLayerCopyKeepsIdentityFields` |
| 560 | TreeSitterStateCoverage | testFindChangedByteRangesWithoutTreeOrGrammarReportsDocumentStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindChangedByteRangesWithoutTreeOrGrammarReportsDocumentStart` |
| 561 | TreeSitterStateCoverage | testCalculateNewStateWithoutTreeReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCalculateNewStateWithoutTreeReturnsNil` |
| 562 | TreeSitterStateCoverage | testChangedByteRangesWithMissingTrees | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testChangedByteRangesWithMissingTrees` |
| 563 | TreeSitterStateCoverage | testParserWithoutLanguageCannotParse | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testParserWithoutLanguageCannotParse` |
| 564 | TreeSitterStateCoverage | testStoreAndReadState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStoreAndReadState` |
| 565 | TreeSitterStateCoverage | testTakeStateRemovesTheEntry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTakeStateRemovesTheEntry` |
| 566 | TreeSitterStateCoverage | testRemoveAndInvalidateAll | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRemoveAndInvalidateAll` |
| 567 | TreeSitterStateCoverage | testStoreEvictsLeastRecentlyUsedEntry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStoreEvictsLeastRecentlyUsedEntry` |
| 568 | TreeSitterStateCoverage | testStoreClampsCapacityToAtLeastOne | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStoreClampsCapacityToAtLeastOne` |
| 569 | TreeSitterStateCoverage | testMakeStateReusesAnExistingState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMakeStateReusesAnExistingState` |
| 570 | TreeSitterStateCoverage | testMakeStateCreatesAndStoresANewState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMakeStateCreatesAndStoresANewState` |
| 571 | TreeSitterStateCoverage | testBuildSnapshotWithoutGrammarReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildSnapshotWithoutGrammarReturnsNil` |

> 说明：全部 **571 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `func testXxx()` / `@Test` 声明，改动测试时须同步本表。
> `Tests/` 下另有 2 个不含测试用例的支撑文件（`EditorCoverageSupport.swift`、`EditorHighlightTestSupport.swift`），仅提供构造与夹具辅助，不计入「测试文件」数。
> `Tests/EditorSourceTests/` 子目录下的 `CodeEditSymbolsTests.swift` 与 `SmokeTests.swift` 同属 `EditorSourceTests` 测试 target，已计入本表。

## 覆盖率统计

- P0: 已覆盖 40 / 40
- P1: 已覆盖 480 / 480
- P2: 已覆盖 51 / 51
- **合计: 571 / 571**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（40 条）
- **P1**: 其余功能性用例（480 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（51 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 571 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiKitEditorSource
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
