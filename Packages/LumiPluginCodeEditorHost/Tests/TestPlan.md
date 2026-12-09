# TestPlan — PluginCodeEditorHost

## 包概述

PluginCodeEditorHost 是 Lumi 的编辑器插件宿主实现包：实现 `ProviderEditor` 定义的编辑器能力契约并注册编辑器宿主服务，承载编辑器视图、语言运行时、内核与 LSP 之间的具体装配。包内含内部 target `EditorService`（服务门面、工作台状态、LSP 协作、扩展与贡献注册、设置/快捷键存储等）与对外插件入口 target `PluginCodeEditorHost`。可复用的编辑器层已拆分到 `KitEditorKernel` / `KitEditorSource` / `KitEditorTextView` / `KitEditorLanguageRuntime`。

平台: macOS 14+, iOS 17+
测试文件: 47 个，用例总数: 735

核心组件（源码目录）:
- `Sources/EditorService/`（内部 target，顶层含 `EditorHostEnvironment`、`EditorService`、`EditorServiceLocalization`、`LumiEditorServicing`）
- `Editor/`
- `Facade/`
- `Host/`
- `Kernel/`
- `LSP/`
- `Proto/`
- `Registries/`
- `Store/`
- `Utilities/`
- `V2/`
- `Workbench/`
- `Sources/PluginCodeEditorHost/`（插件入口：`CodeEditorHostPlugin`、`EditorSurfaceView`、`EditorCompletionSuggestionAdapter`、`EmbeddedEditorDiagnosticsCoordinator`）

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `DocumentHighlightCoordinator`
- `DocumentHighlightPrewarmScheduler`
- `EditorCoordinator`
- `CursorCoordinator`
- `ContextMenuCoordinator`
- `EditorJumpToDefinitionDelegate`
- `ScrollCoordinator`
- `SourceEditorAdapter`
- `EditorHostEnvironment`
- `EditorService`
- `EditorServiceLocalization`
- `EditorCommandService`
- `EditorEditingService`
- `EditorFileService`
- `EditorLSPService`
- `EditorNavigationService`
- `EditorPanelService`
- `EditorSessionService`
- `EditorThemeService`
- `EditorBuiltinSyntaxThemes`
- `EditorCore`
- `EditorSyntaxThemeResolver`
- `PaletteSyntaxThemeContributor`
- `EditorCodeActionOverlayStyle`
- `EditorCommandBinding`
- `EditorCommandBindings`
- `EditorGutterDecoration`
- `EditorGutterDecorationShape`
- `EditorGutterDecorationResolvedStyle`
- `EditorGutterDecorationStyle`
- `EditorHoverOverlayStyle`
- `EditorInlinePresentation`
- `EditorInlinePresentationResolvedStyle`
- `EditorInlinePresentationStyle`
- `EditorKeybindingStore`
- `EditorMultiCursorHighlightKind`
- `EditorMultiCursorHighlight`
- `EditorPanelController`
- `EditorSettingsCatalogSection`
- `EditorSettingsCatalogEntry`
- `EditorSettingsCatalog`
- `EditorToggleSettingRow`
- `EditorStepperSettingRow`
- `EditorSegmentedSettingRow`
- `EditorReadOnlySettingRow`
- `EditorShortcutCatalog`
- `EditorSurfaceHighlightStyle`
- `EditorSurfaceHighlight`
- `EditorSurfaceOverlayPalette`
- `LSPConfig`
- `LSPCoordinator`
- `DiagnosticsManager`
- `CompletionProvider`
- `SemanticTokenMap`
- `SemanticTokenDeltaGuard`
- `SemanticTokenHighlightProvider`
- `LSPDebouncer`
- `LSPProgressProvider`
- `ProgressTask`
- `LSPService`
- `LanguageServer`
- `LSPProgressIndicatorView`
- `LSPHoverTooltip`
- `LumiEditorServicing`
- `DocumentHighlightHighlightAdapter`
- `StaticHighlightProviderAdapter`
- `SignatureHelpItem`
- `SignatureParam`
- `InlayHintItem`
- `CodeActionItem`
- `WorkspaceSymbolItem`
- `SymbolLocation`
- `EditorCallHierarchyItem`
- `EditorCallHierarchyCall`
- `FoldingRangeItem`
- `SuperEditorProjectContextCapability`
- `SuperEditorLanguageIntegrationCapability`
- `SuperEditorSemanticCapability`
- `EditorContributionContext`
- `EditorContextValue`
- `EditorContextKey`
- `EditorContributionMetadata`
- `EditorCompletionContext`
- `EditorCompletionSuggestion`
- `SuperEditorCompletionContributor`
- `EditorHoverContext`
- `EditorHoverSuggestion`
- `SuperEditorHoverContributor`
- `SuperEditorHoverContentContributor`
- `EditorCodeActionContext`
- `EditorCodeActionSuggestion`
- `SuperEditorCodeActionContributor`
- `SuperEditorHighlightProviderContributor`
- `SuperEditorCommandContributor`
- `EditorContextMenuItemSuggestion`
- `SuperEditorContextMenuContributor`
- `SuperEditorDecorationContributor`
- `SuperEditorGutterDecorationContributor`
- `EditorPanelPlacement`
- `EditorPanelSuggestion`
- `SuperEditorPanelContributor`
- `EditorSettingsItemSuggestion`
- `SuperEditorSettingsContributor`
- `EditorSheetSuggestion`
- `SuperEditorSheetContributor`
- `EditorStatusItemSuggestion`
- `SuperEditorStatusItemContributor`
- `EditorQuickOpenItemSuggestion`
- `SuperEditorQuickOpenContributor`
- `EditorToolbarItemSuggestion`
- `SuperEditorToolbarContributor`
- `EditorInteractionContext`
- `SuperEditorInteractionContributor`
- `SuperEditorLSPClient`
- `SuperEditorLanguageGrammarProvider`
- `SuperEditorSignatureHelpProvider`
- `SuperEditorInlayHintProvider`
- `SuperEditorDocumentHighlightProvider`
- `SuperEditorCodeActionProvider`
- `SuperEditorWorkspaceSymbolProvider`
- `SuperEditorCallHierarchyProvider`
- `SuperEditorFoldingRangeProvider`
- `SuperEditorDocumentSymbolProvider`
- `SuperEditorSemanticTokenProvider`
- `SuperEditorLSPDiagnosticsProvider`
- `EditorLSPProviderSet`
- `SuperEditorRuntimeContext`
- `SuperEditorThemeContributor`
- `EditorExtensionRegistry`
- `EditorExtensionRegistryProtocol`
- `EditorInstalledPluginRecord`
- `EditorRailOutlineRegistration`
- `ExtensionResolver`
- `EditorPanelState`
- `EditorSettingsLifecycle`
- `EditorSettingsScopeSelection`
- `EditorSettingsState`
- `EditorState`
- `EditorInlayHintLayout`
- `EditorSyntaxPaletteAdapter`
- `EditorThemeAdapter`
- `XCConfigSyntax`
- `EditorContributionRegistry`
- `EditorFeatureHostBridge`
- `EditorSurfaceBox`
- `EditorProvidingV2Adapter`
- `EditorBreadcrumbContextBridge`
- `EditorNavigationRequest`
- `EditorOpenItemCommand`
- `EditorSession`
- `EditorSessionStore`
- `EditorSourceEditorBindingUpdate`
- `EditorSourceEditorBindingController`
- `EditorViewState`
- `CodeEditorHostPlugin`
- `CodeEditorHostLocalization`
- `EditorCompletionSuggestionAdapter`
- `EditorSurfaceView`
- `EmbeddedEditorDiagnosticsCoordinator`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **CodeEditorHostSuperPlugin**（2 条）：由 `registersEditorServices`、`removesEditorServices` 等用例锁定；改动该模块时优先跑对应测试文件。
- **DocumentHighlightCoordinator**（1 条）：由 `testActivateRestoresCachedSnapshotToTextStorage` 等用例锁定；改动该模块时优先跑对应测试文件。
- **DocumentHighlightPrewarmScheduler**（2 条）：由 `testOpenTabsAreAllScheduledIncludingInactiveOnes`、`testCloseTabDoesNotCrashScheduler` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorBuffer**（5 条）：由 `testReplaceTextUpdatesSnapshotAndVersion`、`testApplyTransactionReplacesMultipleRangesFromBackToFront`、`testApplyTransactionPreservesProvidedSelections` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorCallHierarchyItem**（2 条）：由 `testFileBadgeAcceptsUnescapedFileURL`、`testFileBadgeFallsBackForNonFileURI` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorCommandBindingsCoverage**（18 条）：由 `testCommandBindingExposesDefaultAndKernelShortcut`、`testCommandBindingKeyEquivalentLowercasesKey`、`testCommandBindingEventModifiersCoversAllModifierCases` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorConfigStore**（2 条）：由 `testSettingsDirectoryDoesNotDuplicateStorageDirectoryForDefaultRoot`、`testSettingsDirectoryUsesHostPersistenceRootWhenProvided` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorContributionModelCoverage**（11 条）：由 `testContributionContextValueForEveryKey`、`testContributionContextValueReflectsMissingFileURL`、`testEditorContextKeyRawValuesRemainStable` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorContributionRegistry**（7 条）：由 `installAndWithdraw`、`contextMenuContributionInstallAndWithdraw`、`replaceSwapsAtomically` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorDocumentControllerCoverage**（31 条）：由 `testCurrentTextAndClear`、`testCurrentTextFallsBackToTextStorageWhenBufferMissing`、`testLoadReturnsSnapshotAndSyncsTextStorage` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorDocumentEncoding**（2 条）：由 `loadTextDocumentCapturesDetectedEncoding`、`loadUTF8DocumentKeepsUTF8` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorExtensionRegistry**（2 条）：由 `testHighlightProvidersCachesResultsPerLanguage`、`testRegisterHighlightContributorViaKernelBridge` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorExtensionRegistryCoverage**（22 条）：由 `testRecordInstalledPluginsSortsByOrderThenID`、`testRailOutlineRegistration`、`testRegisterAndUnregisterCompletionContributor` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorFeatureProviderBridgeCoverage**（10 条）：由 `testNamespacedIdentifier`、`testCompletionBridgeMapsItemsAndRequest`、`testCompletionBridgeReturnsEmptyForEmptyProvider` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorFindReplaceController**（9 条）：由 `testMatchesPlainTextCaseInsensitive`、`testMatchesWholeWordSkipsSubstrings`、`testMatchesInSelectionOnlyUsesNonEmptySelections` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorFoldingControllerCoverage**（20 条）：由 `testAnnotateComputesNestingDepth`、`testAnnotateSortsSameStartLineByDescendingEndLine`、`testAnnotateReturnsEmptyForEmptyInput` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorInputRouterCoverage**（13 条）：由 `testHandleTextDidChangeToleratesReleasedState`、`testHandleTextDidChangeReconcilesContentWhenNotSuppressed`、`testHandleTextDidChangeSkipsReconciliationWhenSuppressed` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorJumpToDefinitionDelegate**（14 条）：由 `testSubstringIfValidReturnsTextForValidRange`、`testSubstringIfValidRejectsStaleRanges`、`testLSPFileURLAcceptsUnescapedFileURL` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorKernelDecorationStyleCoverage**（14 条）：由 `testGutterDecorationStyleResolvesDiagnosticLevels`、`testGutterDecorationStyleResolvesGitChangeKinds`、`testGutterDecorationStyleResolvesSymbolKinds` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorKernelPureLogic**（69 条）：由 `testEditorMinimapPolicyVisibleStateUsesUserPreference`、`testEditorMinimapPolicyLargeFileStateIsGated`、`testEditorPeekModeTitlesRemainStable` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorKeybindingStore**（4 条）：由 `testBindingsFileUsesDefaultRootWithoutForceUnwrappingApplicationSupport`、`testBindingsFileUsesHostPersistenceRootWhenProvided`、`testCorruptBindingsFileIsQuarantinedAndRecovered` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorLSPPolicyCoverage**（26 条）：由 `testDebouncerConstants`、`testDebounceReturnsOperationResult`、`testDebounceReturnsNilWhenOperationReturnsNil` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorLSPPresentationModelsCoverage**（28 条）：由 `testSignatureHelpItemKeepsProvidedValuesAndGeneratesUniqueIDs`、`testSignatureHelpItemAcceptsExplicitIdentifier`、`testInlayHintItemIdentifierIsComposedFromPositionAndText` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorNavigationHistory**（2 条）：由 `testRemoveDropsEveryEntryForClosedSession`、`testRemoveFallsBackToNearestEntryWhenCurrentSessionClosed` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorOpenItemCommand**（1 条）：由 `testCallHierarchyItemCommandAcceptsUnescapedFileURL` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorOverlayControllerCoverage**（31 条）：由 `testCurrentLineHighlightSeedsRequiresRenderedPrimaryCursor`、`testCurrentLineHighlightSeedsSpansVisibleWidth`、`testFindMatchHighlightSeedsDistinguishesCurrentMatch` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorPanelControllerCoverage**（19 条）：由 `testDefaultSnapshotIsAllHidden`、`testApplyEveryPanelCommand`、`testApplySnapshotOverwritesAllVisibilityFlags` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorProjectContextLSPRefresh**（24 条）：由 `testBuildServerPathChangeRequiresServerRestart`、`testLegacyReuseLogicIgnoredBuildServerPathChange`、`testBuildServerKindExtractsInitializationOption` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorProvidingV2AdapterCapability**（15 条）：由 `testOpenDocumentLoadsContentAndActivatesSession`、`testOpenDocumentInBackgroundDoesNotActivate`、`testDiagnosticsSnapshotMapsSeverityMessageAndDocumentURI` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorQuickOpenControllerCoverage**（19 条）：由 `testParseEmptyQueryDefaultsToFiles`、`testParseLineQueryWithoutColumn`、`testFileSuggestionsListsRecentEditorsForEmptyQuery` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSelectionSet**（11 条）：由 `testInitialSelection`、`testEmptySelectionsFallbackToInitial`、`testMultipleSelectionsAreSortedByLocation` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorServiceFacade**（13 条）：由 `testOpenFileSessionOnlySignalsPendingContentLoadForActiveSession`、`testOpenFileCreatesAndActivatesSession`、`testOpenFileReusesExistingSessionForSameURL` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSessionStoreCoverage**（35 条）：由 `testOpenOrActivateWithNilURLClearsActiveSession`、`testOpenOrActivateReusesExistingSessionForSameFile`、`testOpenSessionWithoutActivatingDoesNotChangeActiveSession` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSettingsCatalogCoverage**（16 条）：由 `testBuiltinSectionsExposeStableIdentifiers`、`testBuiltinEntriesExposeKeywordsAndSubtitles`、`testEveryBuiltinEntryContentClosureBuildsAView` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorStateLanguageActionsCoverage**（31 条）：由 `testDismissPeekAndInlineRename`、`testUpdateInlineRenameDraftInvalidatesPreview`、`testStartInlineRenameRequiresPreviewAndEditable` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorStateSaveWorkflowCoverage**（37 条）：由 `testIsAutoSaveEligibleDefaultsToTrue`、`testIsAutoSaveEligibleRejectsBinaryTruncatedAndReadOnly`、`testTriggerAutoSaveSkipsWhenModeIsOff` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorStateTheme**（2 条）：由 `testThemeObserverCancellationStopsCallbacks`、`testSameThemeNotificationRefreshesThemeAfterContributorRegistration` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorSyntaxThemeResolver**（2 条）：由 `testResolveUsesRegisteredContributorPalette`、`testRegisterOrReplaceThemeContributorOverridesFallback` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorUtilitiesCoverage**（13 条）：由 `testXCConfigTokenizeProducesExpectedTokenTypes`、`testXCConfigTokenizeHandlesEmptyContent`、`testXCConfigIncludeDirectiveResolution` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorViewportRuntime**（14 条）：由 `testViewportRenderControllerComputesBufferedRenderRange`、`testViewportRenderControllerClampsAtDocumentBounds`、`testViewportRenderControllerDebounceDecisionTracksScrollDelta` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorWorkbenchControllersCoverage**（54 条）：由 `testViewStatePrimaryWithoutPreservingSelection`、`testViewStatePrimaryWithEmptyExistingPositions`、`testViewStatePrimaryKeepsExistingEndSelection` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EmbeddedEditorDiagnosticsCoordinator**（7 条）：由 `refreshAppliesUnderlineEmphasesAndGutterMarks`、`errorWinsOverWarningOnSharedLine`、`cleanTextClearsEmphasesAndGutterMarks` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ExtensionResolverCoverage**（7 条）：由 `testResolveReturnsEmptyWhenNoContributorsRegistered`、`testRegisterDeduplicatesContributorsByID`、`testCompletionAggregationDeduplicatesAndSorts` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LSPCoordinatorJumpToDefinition**（3 条）：由 `testRequestDefinitionReturnsNilBeforeDocumentOpen`、`testRequestDefinitionForwardsURIToServiceLayer`、`testRequestDefinitionWaitsForInFlightOpenTask` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ScrollCoordinatorCoverage**（12 条）：由 `testPreparePersistsScrollOriginImmediately`、`testPrepareReturnsEarlyWithoutEnclosingScrollView`、`testPrepareTwiceReplacesObservers` 等用例锁定；改动该模块时优先跑对应测试文件。
- **SourceEditorAdapterCoverage**（28 条）：由 `testResolvedLanguageUsesDetectedLanguage`、`testResolvedLanguageFallsBackWhenUndetected`、`testActiveHighlightProvidersIncludesTreeSitterClient` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewBridgeCoverage**（25 条）：由 `testLSPPositionForPlainText`、`testLSPPositionCountsNewlines`、`testLSPPositionRejectsOutOfBoundsOffsets` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | CodeEditorHostSuperPlugin | registers the shared editor service and every host capability | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `registersEditorServices` |
| 2 | CodeEditorHostSuperPlugin | removes every editor capability during shutdown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removesEditorServices` |
| 3 | DocumentHighlightCoordinator | testActivateRestoresCachedSnapshotToTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActivateRestoresCachedSnapshotToTextStorage` |
| 4 | DocumentHighlightPrewarmScheduler | testOpenTabsAreAllScheduledIncludingInactiveOnes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenTabsAreAllScheduledIncludingInactiveOnes` |
| 5 | DocumentHighlightPrewarmScheduler | testCloseTabDoesNotCrashScheduler | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testCloseTabDoesNotCrashScheduler` |
| 6 | EditorBuffer | testReplaceTextUpdatesSnapshotAndVersion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceTextUpdatesSnapshotAndVersion` |
| 7 | EditorBuffer | testApplyTransactionReplacesMultipleRangesFromBackToFront | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTransactionReplacesMultipleRangesFromBackToFront` |
| 8 | EditorBuffer | testApplyTransactionPreservesProvidedSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTransactionPreservesProvidedSelections` |
| 9 | EditorBuffer | testApplyTransactionReturnsNilForInvalidRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testApplyTransactionReturnsNilForInvalidRange` |
| 10 | EditorBuffer | testApplyEmptyTransactionPreservesSnapshotButPassesSelectionsThrough | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplyEmptyTransactionPreservesSnapshotButPassesSelectionsThrough` |
| 11 | EditorCallHierarchyItem | testFileBadgeAcceptsUnescapedFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFileBadgeAcceptsUnescapedFileURL` |
| 12 | EditorCallHierarchyItem | testFileBadgeFallsBackForNonFileURI | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFileBadgeFallsBackForNonFileURI` |
| 13 | EditorCommandBindingsCoverage | testCommandBindingExposesDefaultAndKernelShortcut | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCommandBindingExposesDefaultAndKernelShortcut` |
| 14 | EditorCommandBindingsCoverage | testCommandBindingKeyEquivalentLowercasesKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCommandBindingKeyEquivalentLowercasesKey` |
| 15 | EditorCommandBindingsCoverage | testCommandBindingEventModifiersCoversAllModifierCases | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCommandBindingEventModifiersCoversAllModifierCases` |
| 16 | EditorCommandBindingsCoverage | testCommandBindingEventModifiersIsEmptyWithoutModifiers | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCommandBindingEventModifiersIsEmptyWithoutModifiers` |
| 17 | EditorCommandBindingsCoverage | testCommandBindingResolveKernelShortcutFallsBackToDefault | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCommandBindingResolveKernelShortcutFallsBackToDefault` |
| 18 | EditorCommandBindingsCoverage | testShortcutKeyEquivalentHandlesSpecialKeys | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutKeyEquivalentHandlesSpecialKeys` |
| 19 | EditorCommandBindingsCoverage | testShortcutKeyEquivalentFallsBackToLowercasedCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutKeyEquivalentFallsBackToLowercasedCharacter` |
| 20 | EditorCommandBindingsCoverage | testShortcutEventModifiersCoversAllModifierCases | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutEventModifiersCoversAllModifierCases` |
| 21 | EditorCommandBindingsCoverage | testBuiltinCommandBindingsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBuiltinCommandBindingsRemainStable` |
| 22 | EditorCommandBindingsCoverage | testShortcutCatalogContainsBuiltinCommands | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogContainsBuiltinCommands` |
| 23 | EditorCommandBindingsCoverage | testShortcutCatalogFilteredCommandsByCategory | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogFilteredCommandsByCategory` |
| 24 | EditorCommandBindingsCoverage | testShortcutCatalogFilteredCommandsByQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogFilteredCommandsByQuery` |
| 25 | EditorCommandBindingsCoverage | testShortcutCatalogFilteredCommandsMatchesCustomShortcutText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogFilteredCommandsMatchesCustomShortcutText` |
| 26 | EditorCommandBindingsCoverage | testShortcutCatalogEffectiveShortcutPrefersCustomBinding | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogEffectiveShortcutPrefersCustomBinding` |
| 27 | EditorCommandBindingsCoverage | testShortcutCatalogConflictsDetectsDuplicateShortcut | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogConflictsDetectsDuplicateShortcut` |
| 28 | EditorCommandBindingsCoverage | testShortcutCatalogConflictsHonoursCustomBindings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogConflictsHonoursCustomBindings` |
| 29 | EditorCommandBindingsCoverage | testShortcutCatalogConflictsIgnoresModifierOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShortcutCatalogConflictsIgnoresModifierOrder` |
| 30 | EditorCommandBindingsCoverage | testKeybindingStoreShortcutResolutionAndConflictDetection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testKeybindingStoreShortcutResolutionAndConflictDetection` |
| 31 | EditorConfigStore | testSettingsDirectoryDoesNotDuplicateStorageDirectoryForDefaultRoot | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSettingsDirectoryDoesNotDuplicateStorageDirectoryForDefaultRoot` |
| 32 | EditorConfigStore | testSettingsDirectoryUsesHostPersistenceRootWhenProvided | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSettingsDirectoryUsesHostPersistenceRootWhenProvided` |
| 33 | EditorContributionModelCoverage | testContributionContextValueForEveryKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContributionContextValueForEveryKey` |
| 34 | EditorContributionModelCoverage | testContributionContextValueReflectsMissingFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContributionContextValueReflectsMissingFileURL` |
| 35 | EditorContributionModelCoverage | testEditorContextKeyRawValuesRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditorContextKeyRawValuesRemainStable` |
| 36 | EditorContributionModelCoverage | testWhenClauseKeyRequiresBooleanValue | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWhenClauseKeyRequiresBooleanValue` |
| 37 | EditorContributionModelCoverage | testWhenClauseEqualsAndNot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWhenClauseEqualsAndNot` |
| 38 | EditorContributionModelCoverage | testWhenClauseAllAndAny | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWhenClauseAllAndAny` |
| 39 | EditorContributionModelCoverage | testContributionMetadataMatchesWithoutConstraints | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContributionMetadataMatchesWithoutConstraints` |
| 40 | EditorContributionModelCoverage | testContributionMetadataMatchesWhenClauseAndEnablement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContributionMetadataMatchesWhenClauseAndEnablement` |
| 41 | EditorContributionModelCoverage | testContributionMetadataEnablementOnly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContributionMetadataEnablementOnly` |
| 42 | EditorContributionModelCoverage | testSuggestionModelInitializers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestionModelInitializers` |
| 43 | EditorContributionModelCoverage | testContextModelInitializers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContextModelInitializers` |
| 44 | EditorContributionRegistry | 安装后语言与 grammar 生效，撤回后完全移除 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `installAndWithdraw` |
| 45 | EditorContributionRegistry | 右键菜单贡献经 Provider 契约安装，并随插件撤回 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contextMenuContributionInstallAndWithdraw` |
| 46 | EditorContributionRegistry | 替换 Bundle：旧语言撤回、新语言生效（原子 swap generation） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceSwapsAtomically` |
| 47 | EditorContributionRegistry | 校验失败不改现有状态（pluginID 伪造 / 版本不兼容 / 重复 id） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `validationFailureKeepsState` |
| 48 | EditorContributionRegistry | availability：语法能力按语言/grammar 判定，其余 Feature 如实 noProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `availabilityResolution` |
| 49 | EditorContributionRegistry | 撤回 Bundle 后贡献与 installedPlugins 同步清除 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `withdrawRemovesContributionsAndSyncsInstalledPlugins` |
| 50 | EditorContributionRegistry | Provider 经宿主桥安装为 SuperEditor 贡献者，撤回后移除 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `featureProviderBridgeInstallsAndWithdraws` |
| 51 | EditorDocumentControllerCoverage | testCurrentTextAndClear | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentTextAndClear` |
| 52 | EditorDocumentControllerCoverage | testCurrentTextFallsBackToTextStorageWhenBufferMissing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentTextFallsBackToTextStorageWhenBufferMissing` |
| 53 | EditorDocumentControllerCoverage | testLoadReturnsSnapshotAndSyncsTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLoadReturnsSnapshotAndSyncsTextStorage` |
| 54 | EditorDocumentControllerCoverage | testReplaceTextWithoutBufferCreatesOne | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceTextWithoutBufferCreatesOne` |
| 55 | EditorDocumentControllerCoverage | testReplaceTextWithExistingBufferBumpsVersion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceTextWithExistingBufferBumpsVersion` |
| 56 | EditorDocumentControllerCoverage | testReplaceTextSkipsTextStorageWriteWhenUnchanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceTextSkipsTextStorageWriteWhenUnchanged` |
| 57 | EditorDocumentControllerCoverage | testApplyTransactionRequiresBuffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTransactionRequiresBuffer` |
| 58 | EditorDocumentControllerCoverage | testApplyTransactionReturnsNilForOutOfBoundsReplacement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTransactionReturnsNilForOutOfBoundsReplacement` |
| 59 | EditorDocumentControllerCoverage | testApplyTransactionReturnsNilWhenTextUnchanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTransactionReturnsNilWhenTextUnchanged` |
| 60 | EditorDocumentControllerCoverage | testApplyTransactionUpdatesBufferAndTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTransactionUpdatesBufferAndTextStorage` |
| 61 | EditorDocumentControllerCoverage | testApplyTextEditsWithoutLoadedText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextEditsWithoutLoadedText` |
| 62 | EditorDocumentControllerCoverage | testApplyTextEditsRejectsInvalidRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testApplyTextEditsRejectsInvalidRange` |
| 63 | EditorDocumentControllerCoverage | testApplyTextEditsAppliesValidEdit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextEditsAppliesValidEdit` |
| 64 | EditorDocumentControllerCoverage | testApplyTextStorageEditRequiresBuffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextStorageEditRequiresBuffer` |
| 65 | EditorDocumentControllerCoverage | testApplyTextStorageEditRejectsOutOfBounds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testApplyTextStorageEditRejectsOutOfBounds` |
| 66 | EditorDocumentControllerCoverage | testApplyTextStorageEditReturnsNilWhenTextUnchanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextStorageEditReturnsNilWhenTextUnchanged` |
| 67 | EditorDocumentControllerCoverage | testApplyTextStorageEditMutatesExistingStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextStorageEditMutatesExistingStorage` |
| 68 | EditorDocumentControllerCoverage | testApplyTextStorageEditCreatesStorageWhenMissing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextStorageEditCreatesStorageWhenMissing` |
| 69 | EditorDocumentControllerCoverage | testSyncBufferFromTextStorageRequiresStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncBufferFromTextStorageRequiresStorage` |
| 70 | EditorDocumentControllerCoverage | testSyncBufferFromTextStorageReturnsNilWhenInSync | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncBufferFromTextStorageReturnsNilWhenInSync` |
| 71 | EditorDocumentControllerCoverage | testSyncBufferFromTextStoragePullsExternalMutation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncBufferFromTextStoragePullsExternalMutation` |
| 72 | EditorDocumentControllerCoverage | testPersistedSnapshotComparison | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPersistedSnapshotComparison` |
| 73 | EditorDocumentControllerCoverage | testLoadDocumentReadsPlainTextFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLoadDocumentReadsPlainTextFile` |
| 74 | EditorDocumentControllerCoverage | testLoadDocumentInstanceEntryMatchesStatic | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLoadDocumentInstanceEntryMatchesStatic` |
| 75 | EditorDocumentControllerCoverage | testLoadDocumentDetectsBinaryByContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLoadDocumentDetectsBinaryByContent` |
| 76 | EditorDocumentControllerCoverage | testLoadDocumentTreatsEmptyUnknownFileAsText | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLoadDocumentTreatsEmptyUnknownFileAsText` |
| 77 | EditorDocumentControllerCoverage | testLoadDocumentReadsUTF16File | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLoadDocumentReadsUTF16File` |
| 78 | EditorDocumentControllerCoverage | testLoadDocumentTruncatesLargeFileButKeepsMarkdownWhole | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLoadDocumentTruncatesLargeFileButKeepsMarkdownWhole` |
| 79 | EditorDocumentControllerCoverage | testLoadDocumentForceFullLoadSkipsTruncation | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLoadDocumentForceFullLoadSkipsTruncation` |
| 80 | EditorDocumentControllerCoverage | testLoadDocumentTruncatedPreviewFallsBackForInvalidUTF8 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLoadDocumentTruncatedPreviewFallsBackForInvalidUTF8` |
| 81 | EditorDocumentControllerCoverage | testLoadDocumentThrowsForMissingFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLoadDocumentThrowsForMissingFile` |
| 82 | EditorDocumentEncoding | 打开 UTF-16 文本时记录检测到的编码，按该编码写回字节不变 | sample.txt 以 UTF-16 写入 | 调用 `loadDocument` 后按记录编码写回 | 编码非 UTF-8，写回字节与原文件完全一致（含 BOM） | P0 | ✅ 已覆盖 | `loadTextDocumentCapturesDetectedEncoding` |
| 83 | EditorDocumentEncoding | UTF-8 文本记录的编码仍为 UTF-8 | sample.txt 以 UTF-8 写入 | 调用 `loadDocument` | 编码为 UTF-8 | P1 | ✅ 已覆盖 | `loadUTF8DocumentKeepsUTF8` |
| 84 | EditorExtensionRegistry | testHighlightProvidersCachesResultsPerLanguage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightProvidersCachesResultsPerLanguage` |
| 85 | EditorExtensionRegistry | testRegisterHighlightContributorViaKernelBridge | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterHighlightContributorViaKernelBridge` |
| 86 | EditorExtensionRegistryCoverage | testRecordInstalledPluginsSortsByOrderThenID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRecordInstalledPluginsSortsByOrderThenID` |
| 87 | EditorExtensionRegistryCoverage | testRailOutlineRegistration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRailOutlineRegistration` |
| 88 | EditorExtensionRegistryCoverage | testRegisterAndUnregisterCompletionContributor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterAndUnregisterCompletionContributor` |
| 89 | EditorExtensionRegistryCoverage | testRegisterAndUnregisterHoverContributors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterAndUnregisterHoverContributors` |
| 90 | EditorExtensionRegistryCoverage | testRegisterAndUnregisterCodeActionContributor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterAndUnregisterCodeActionContributor` |
| 91 | EditorExtensionRegistryCoverage | testCommandContributorRegistrationAndDedup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCommandContributorRegistrationAndDedup` |
| 92 | EditorExtensionRegistryCoverage | testContextMenuContributorMergesCommandsAndFiltersDisabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContextMenuContributorMergesCommandsAndFiltersDisabled` |
| 93 | EditorExtensionRegistryCoverage | testGutterDecorationContributorAggregation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationContributorAggregation` |
| 94 | EditorExtensionRegistryCoverage | testPanelAndSheetSuggestions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPanelAndSheetSuggestions` |
| 95 | EditorExtensionRegistryCoverage | testSettingsSuggestions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSettingsSuggestions` |
| 96 | EditorExtensionRegistryCoverage | testStatusItemAndToolbarSuggestions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStatusItemAndToolbarSuggestions` |
| 97 | EditorExtensionRegistryCoverage | testToolbarContributorItemsAreMerged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testToolbarContributorItemsAreMerged` |
| 98 | EditorExtensionRegistryCoverage | testQuickOpenSuggestionsRequireNonBlankQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQuickOpenSuggestionsRequireNonBlankQuery` |
| 99 | EditorExtensionRegistryCoverage | testInteractionContributorsRun | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionContributorsRun` |
| 100 | EditorExtensionRegistryCoverage | testHighlightProviderContributorRegistrationAndCacheInvalidation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHighlightProviderContributorRegistrationAndCacheInvalidation` |
| 101 | EditorExtensionRegistryCoverage | testProjectContextCapabilityBestMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testProjectContextCapabilityBestMatch` |
| 102 | EditorExtensionRegistryCoverage | testLanguageIntegrationCapabilityBestMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLanguageIntegrationCapabilityBestMatch` |
| 103 | EditorExtensionRegistryCoverage | testSemanticCapabilityBestMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSemanticCapabilityBestMatch` |
| 104 | EditorExtensionRegistryCoverage | testLSPClientRegistration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLSPClientRegistration` |
| 105 | EditorExtensionRegistryCoverage | testLSPProviderRegistrationAndQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLSPProviderRegistrationAndQuery` |
| 106 | EditorExtensionRegistryCoverage | testThemeContributorRegistrationSortingAndReplacement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThemeContributorRegistrationSortingAndReplacement` |
| 107 | EditorExtensionRegistryCoverage | testLanguageRegistryPassthrough | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLanguageRegistryPassthrough` |
| 108 | EditorFeatureProviderBridgeCoverage | testNamespacedIdentifier | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNamespacedIdentifier` |
| 109 | EditorFeatureProviderBridgeCoverage | testCompletionBridgeMapsItemsAndRequest | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionBridgeMapsItemsAndRequest` |
| 110 | EditorFeatureProviderBridgeCoverage | testCompletionBridgeReturnsEmptyForEmptyProvider | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCompletionBridgeReturnsEmptyForEmptyProvider` |
| 111 | EditorFeatureProviderBridgeCoverage | testHoverBridgeMapsSections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverBridgeMapsSections` |
| 112 | EditorFeatureProviderBridgeCoverage | testCodeActionBridgeMapsEditForm | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionBridgeMapsEditForm` |
| 113 | EditorFeatureProviderBridgeCoverage | testCodeActionBridgeMapsTextEditsForm | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionBridgeMapsTextEditsForm` |
| 114 | EditorFeatureProviderBridgeCoverage | testCodeActionBridgeMapsCommandForm | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionBridgeMapsCommandForm` |
| 115 | EditorFeatureProviderBridgeCoverage | testCodeActionBridgeReturnsEmptyForEmptyProvider | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCodeActionBridgeReturnsEmptyForEmptyProvider` |
| 116 | EditorFeatureProviderBridgeCoverage | testQuickOpenBridgeMapsItemsAndOpensLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQuickOpenBridgeMapsItemsAndOpensLocation` |
| 117 | EditorFeatureProviderBridgeCoverage | testQuickOpenBridgeUsesDetectedLanguageIdentifier | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQuickOpenBridgeUsesDetectedLanguageIdentifier` |
| 118 | EditorFindReplaceController | testMatchesPlainTextCaseInsensitive | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMatchesPlainTextCaseInsensitive` |
| 119 | EditorFindReplaceController | testMatchesWholeWordSkipsSubstrings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMatchesWholeWordSkipsSubstrings` |
| 120 | EditorFindReplaceController | testMatchesInSelectionOnlyUsesNonEmptySelections | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMatchesInSelectionOnlyUsesNonEmptySelections` |
| 121 | EditorFindReplaceController | testMatchesInSelectionOnlyUsesAllNonEmptySelectionsInMultiSelectionMode | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMatchesInSelectionOnlyUsesAllNonEmptySelectionsInMultiSelectionMode` |
| 122 | EditorFindReplaceController | testMatchesInSelectionOnlyFallsBackToPrimarySelectionWhenSelectionsAreEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMatchesInSelectionOnlyFallsBackToPrimarySelectionWhenSelectionsAreEmpty` |
| 123 | EditorFindReplaceController | testMatchesPreferSelectedMatchRangeWhenPresent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMatchesPreferSelectedMatchRangeWhenPresent` |
| 124 | EditorFindReplaceController | testMatchesPickContainingMatchForPrimarySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMatchesPickContainingMatchForPrimarySelection` |
| 125 | EditorFindReplaceController | testMatchesPickNextMatchAfterPrimarySelectionWhenNotInsideMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMatchesPickNextMatchAfterPrimarySelectionWhenNotInsideMatch` |
| 126 | EditorFindReplaceController | testNextAndPreviousMatchIndexWrapAround | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNextAndPreviousMatchIndexWrapAround` |
| 127 | EditorFoldingControllerCoverage | testAnnotateComputesNestingDepth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAnnotateComputesNestingDepth` |
| 128 | EditorFoldingControllerCoverage | testAnnotateSortsSameStartLineByDescendingEndLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAnnotateSortsSameStartLineByDescendingEndLine` |
| 129 | EditorFoldingControllerCoverage | testAnnotateReturnsEmptyForEmptyInput | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAnnotateReturnsEmptyForEmptyInput` |
| 130 | EditorFoldingControllerCoverage | testIsCollapsedIsFalseWithoutFoldAttachments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsCollapsedIsFalseWithoutFoldAttachments` |
| 131 | EditorFoldingControllerCoverage | testIsCollapsedIsFalseWhenStartLineIsOutsideDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsCollapsedIsFalseWhenStartLineIsOutsideDocument` |
| 132 | EditorFoldingControllerCoverage | testIsCollapsedClampsProbeRangeToDocumentEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsCollapsedClampsProbeRangeToDocumentEnd` |
| 133 | EditorFoldingControllerCoverage | testCaptureStateProducesEmptyStateWithoutCollapsedRanges | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCaptureStateProducesEmptyStateWithoutCollapsedRanges` |
| 134 | EditorFoldingControllerCoverage | testRestoreReturnsTrueForEmptyState | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRestoreReturnsTrueForEmptyState` |
| 135 | EditorFoldingControllerCoverage | testRestoreReportsFailureWhenNothingCanBeToggled | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRestoreReportsFailureWhenNothingCanBeToggled` |
| 136 | EditorFoldingControllerCoverage | testRestoreIgnoresRangesThatDoNotMatchState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRestoreIgnoresRangesThatDoNotMatchState` |
| 137 | EditorFoldingControllerCoverage | testCurrentFoldCandidatePrefersSmallestHiddenLineCount | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentFoldCandidatePrefersSmallestHiddenLineCount` |
| 138 | EditorFoldingControllerCoverage | testCurrentFoldCandidatePrefersDeeperRangeWhenHiddenLineCountMatches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentFoldCandidatePrefersDeeperRangeWhenHiddenLineCountMatches` |
| 139 | EditorFoldingControllerCoverage | testCurrentFoldCandidateReturnsNilOutsideAnyRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentFoldCandidateReturnsNilOutsideAnyRange` |
| 140 | EditorFoldingControllerCoverage | testCurrentFoldCandidateClampsCursorLineToZero | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentFoldCandidateClampsCursorLineToZero` |
| 141 | EditorFoldingControllerCoverage | testCollapseAndExpandCurrentFailWithoutCollapsibleCandidate | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testCollapseAndExpandCurrentFailWithoutCollapsibleCandidate` |
| 142 | EditorFoldingControllerCoverage | testCollapseAllAndExpandAllReportNoChangeWithoutRibbonWindow | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCollapseAllAndExpandAllReportNoChangeWithoutRibbonWindow` |
| 143 | EditorFoldingControllerCoverage | testCollapseToLevelRejectsNonPositiveLevels | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testCollapseToLevelRejectsNonPositiveLevels` |
| 144 | EditorFoldingControllerCoverage | testCollapseToLevelTogglesOnlyShallowRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCollapseToLevelTogglesOnlyShallowRanges` |
| 145 | EditorFoldingControllerCoverage | testToggleFailsWithoutEnclosingScrollView | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testToggleFailsWithoutEnclosingScrollView` |
| 146 | EditorFoldingControllerCoverage | testToggleFailsWithoutWindow | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testToggleFailsWithoutWindow` |
| 147 | EditorInputRouterCoverage | testHandleTextDidChangeToleratesReleasedState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleTextDidChangeToleratesReleasedState` |
| 148 | EditorInputRouterCoverage | testHandleTextDidChangeReconcilesContentWhenNotSuppressed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleTextDidChangeReconcilesContentWhenNotSuppressed` |
| 149 | EditorInputRouterCoverage | testHandleTextDidChangeSkipsReconciliationWhenSuppressed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleTextDidChangeSkipsReconciliationWhenSuppressed` |
| 150 | EditorInputRouterCoverage | testHandleTextDidChangeNotifiesInteractionContributors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleTextDidChangeNotifiesInteractionContributors` |
| 151 | EditorInputRouterCoverage | testHandleSelectionDidChangeWithoutCursorPositions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleSelectionDidChangeWithoutCursorPositions` |
| 152 | EditorInputRouterCoverage | testHandleSelectionDidChangeSyncsSingleCursorSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleSelectionDidChangeSyncsSingleCursorSelection` |
| 153 | EditorInputRouterCoverage | testHandleSelectionDidChangeSkipsSyncForMultiCursorSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleSelectionDidChangeSkipsSyncForMultiCursorSession` |
| 154 | EditorInputRouterCoverage | testHandleSelectionDidChangeSkipsCodeActionsWithoutFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleSelectionDidChangeSkipsCodeActionsWithoutFileURL` |
| 155 | EditorInputRouterCoverage | testHandleSelectionDidChangeRefreshesCodeActionsWithDiagnosticsFilter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleSelectionDidChangeRefreshesCodeActionsWithDiagnosticsFilter` |
| 156 | EditorInputRouterCoverage | testHandleNativeReplacementToleratesReleasedState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleNativeReplacementToleratesReleasedState` |
| 157 | EditorInputRouterCoverage | testHandleNativeReplacementAppliesEditAndRecordsUndo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleNativeReplacementAppliesEditAndRecordsUndo` |
| 158 | EditorInputRouterCoverage | testHandleNativeReplacementWithoutUndoState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleNativeReplacementWithoutUndoState` |
| 159 | EditorInputRouterCoverage | testHandleNativeReplacementFallsBackToTextViewString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleNativeReplacementFallsBackToTextViewString` |
| 160 | EditorJumpToDefinitionDelegate | testSubstringIfValidReturnsTextForValidRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSubstringIfValidReturnsTextForValidRange` |
| 161 | EditorJumpToDefinitionDelegate | testSubstringIfValidRejectsStaleRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSubstringIfValidRejectsStaleRanges` |
| 162 | EditorJumpToDefinitionDelegate | testLSPFileURLAcceptsUnescapedFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLSPFileURLAcceptsUnescapedFileURL` |
| 163 | EditorJumpToDefinitionDelegate | testSameFileComparisonNormalizesUnescapedLSPFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSameFileComparisonNormalizesUnescapedLSPFileURL` |
| 164 | EditorJumpToDefinitionDelegate | testReferencePreviewLineReadsUTF16File | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReferencePreviewLineReadsUTF16File` |
| 165 | EditorJumpToDefinitionDelegate | testASTSearchFromRootFindsEarlierSwiftDefinition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testASTSearchFromRootFindsEarlierSwiftDefinition` |
| 166 | EditorJumpToDefinitionDelegate | testASTSearchFromRootFindsLaterSwiftDefinition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testASTSearchFromRootFindsLaterSwiftDefinition` |
| 167 | EditorJumpToDefinitionDelegate | testASTSearchFromCursorSubtreeMissesEarlierDefinition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testASTSearchFromCursorSubtreeMissesEarlierDefinition` |
| 168 | EditorJumpToDefinitionDelegate | testQueryLinksPrefersLSPResultOverLocalFallback | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryLinksPrefersLSPResultOverLocalFallback` |
| 169 | EditorJumpToDefinitionDelegate | testQueryLinksReturnsCrossFileLinkFromLSP | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryLinksReturnsCrossFileLinkFromLSP` |
| 170 | EditorJumpToDefinitionDelegate | testQueryLinksUsesRegexWhenTreeSitterUnavailableEvenInStructuredProject | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryLinksUsesRegexWhenTreeSitterUnavailableEvenInStructuredProject` |
| 171 | EditorJumpToDefinitionDelegate | testQueryLinksUsesLspClientProviderWhenDirectClientMissing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryLinksUsesLspClientProviderWhenDirectClientMissing` |
| 172 | EditorJumpToDefinitionDelegate | testQueryLinksReturnsNilWhenAllStrategiesMiss | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testQueryLinksReturnsNilWhenAllStrategiesMiss` |
| 173 | EditorJumpToDefinitionDelegate | testRefreshExtensionProvidersRebindsJumpDelegateLSPClient | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRefreshExtensionProvidersRebindsJumpDelegateLSPClient` |
| 174 | EditorKernelDecorationStyleCoverage | testGutterDecorationStyleResolvesDiagnosticLevels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationStyleResolvesDiagnosticLevels` |
| 175 | EditorKernelDecorationStyleCoverage | testGutterDecorationStyleResolvesGitChangeKinds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationStyleResolvesGitChangeKinds` |
| 176 | EditorKernelDecorationStyleCoverage | testGutterDecorationStyleResolvesSymbolKinds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationStyleResolvesSymbolKinds` |
| 177 | EditorKernelDecorationStyleCoverage | testGutterDecorationStyleResolvesCustomTones | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationStyleResolvesCustomTones` |
| 178 | EditorKernelDecorationStyleCoverage | testGutterDecorationStyleStandardMetrics | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationStyleStandardMetrics` |
| 179 | EditorKernelDecorationStyleCoverage | testGutterDecorationCarriesMetadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationCarriesMetadata` |
| 180 | EditorKernelDecorationStyleCoverage | testInlinePresentationStyleResolvesAllKinds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlinePresentationStyleResolvesAllKinds` |
| 181 | EditorKernelDecorationStyleCoverage | testInlinePresentationCarriesMetadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlinePresentationCarriesMetadata` |
| 182 | EditorKernelDecorationStyleCoverage | testMultiCursorHighlightSecondaryCaretProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorHighlightSecondaryCaretProperties` |
| 183 | EditorKernelDecorationStyleCoverage | testMultiCursorHighlightSecondarySelectionProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorHighlightSecondarySelectionProperties` |
| 184 | EditorKernelDecorationStyleCoverage | testMultiCursorHighlightIdDiffersByRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorHighlightIdDiffersByRect` |
| 185 | EditorKernelDecorationStyleCoverage | testSurfaceOverlayPaletteResolvesAllKindsWithFallbackTheme | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSurfaceOverlayPaletteResolvesAllKindsWithFallbackTheme` |
| 186 | EditorKernelDecorationStyleCoverage | testSurfaceOverlayPaletteUsesProvidedTheme | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSurfaceOverlayPaletteUsesProvidedTheme` |
| 187 | EditorKernelDecorationStyleCoverage | testSurfaceHighlightIdIsDerivedFromKindAndRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSurfaceHighlightIdIsDerivedFromKindAndRect` |
| 188 | EditorKernelPureLogic | testEditorMinimapPolicyVisibleStateUsesUserPreference | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMinimapPolicyVisibleStateUsesUserPreference` |
| 189 | EditorKernelPureLogic | testEditorMinimapPolicyLargeFileStateIsGated | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMinimapPolicyLargeFileStateIsGated` |
| 190 | EditorKernelPureLogic | testEditorPeekModeTitlesRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditorPeekModeTitlesRemainStable` |
| 191 | EditorKernelPureLogic | testEditorFileStateRelativeFilePathRejectsSiblingProjectWithSharedPrefix | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditorFileStateRelativeFilePathRejectsSiblingProjectWithSharedPrefix` |
| 192 | EditorKernelPureLogic | testEditorFileStateRelativeFilePathTrimsCopiedProjectRootPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorFileStateRelativeFilePathTrimsCopiedProjectRootPath` |
| 193 | EditorKernelPureLogic | testEditorPeekControllerBuildsDefinitionPresentationFromCurrentBuffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorPeekControllerBuildsDefinitionPresentationFromCurrentBuffer` |
| 194 | EditorKernelPureLogic | testEditorPeekControllerReferencesFallBackWhenNoFileCanBeResolved | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorPeekControllerReferencesFallBackWhenNoFileCanBeResolved` |
| 195 | EditorKernelPureLogic | testTextEditApplierAppliesMultipleEditsFromBackToFront | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextEditApplierAppliesMultipleEditsFromBackToFront` |
| 196 | EditorKernelPureLogic | testTextEditApplierReturnsNilWhenEditRangeIsInvalid | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextEditApplierReturnsNilWhenEditRangeIsInvalid` |
| 197 | EditorKernelPureLogic | testTextEditTransactionBuilderMapsUnicodeLSPPositionsToEditorRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextEditTransactionBuilderMapsUnicodeLSPPositionsToEditorRanges` |
| 198 | EditorKernelPureLogic | testTextEditTransactionBuilderRejectsOutOfBoundsLines | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextEditTransactionBuilderRejectsOutOfBoundsLines` |
| 199 | EditorKernelPureLogic | testTextViewBridgeRejectsOverflowingNativeRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextViewBridgeRejectsOverflowingNativeRanges` |
| 200 | EditorKernelPureLogic | testTextViewBridgeLastCharacterKeepsComposedCharactersIntact | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewBridgeLastCharacterKeepsComposedCharactersIntact` |
| 201 | EditorKernelPureLogic | testTextViewBridgeLastCharacterRejectsInvalidLocations | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextViewBridgeLastCharacterRejectsInvalidLocations` |
| 202 | EditorKernelPureLogic | testEditorCommandSuggestionHelpersClampNonPositiveLimits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCommandSuggestionHelpersClampNonPositiveLimits` |
| 203 | EditorKernelPureLogic | testEditorStateSymbolNameForRenameKeepsComposedIdentifierCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateSymbolNameForRenameKeepsComposedIdentifierCharacters` |
| 204 | EditorKernelPureLogic | testEditorStateSymbolNameForRenameSupportsNonLatinIdentifiers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateSymbolNameForRenameSupportsNonLatinIdentifiers` |
| 205 | EditorKernelPureLogic | testEditorStateSymbolNameForRenameRejectsNonIdentifierCharacters | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditorStateSymbolNameForRenameRejectsNonIdentifierCharacters` |
| 206 | EditorKernelPureLogic | testEditorViewStateControllerIgnoresOverflowingSelectionEnds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorViewStateControllerIgnoresOverflowingSelectionEnds` |
| 207 | EditorKernelPureLogic | testEditorViewStateControllerDoesNotOverflowFallbackSelectionEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorViewStateControllerDoesNotOverflowFallbackSelectionEnd` |
| 208 | EditorKernelPureLogic | testEditorOverlayControllerRejectsInvalidSelectionEndOffsets | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditorOverlayControllerRejectsInvalidSelectionEndOffsets` |
| 209 | EditorKernelPureLogic | testFindReplaceTransactionBuilderReplaceCurrentPreservesUppercaseMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindReplaceTransactionBuilderReplaceCurrentPreservesUppercaseMatch` |
| 210 | EditorKernelPureLogic | testFindReplaceTransactionBuilderReplaceAllPreservesTitleCaseAndClearsSelections | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFindReplaceTransactionBuilderReplaceAllPreservesTitleCaseAndClearsSelections` |
| 211 | EditorKernelPureLogic | testFindReplaceTransactionBuilderReturnsNilWhenNoSelectedMatchExists | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindReplaceTransactionBuilderReturnsNilWhenNoSelectedMatchExists` |
| 212 | EditorKernelPureLogic | testFindReplaceTransactionBuilderPreviewReturnsReplacementWithoutCasePreservation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindReplaceTransactionBuilderPreviewReturnsReplacementWithoutCasePreservation` |
| 213 | EditorKernelPureLogic | testEditorConfigContextNormalizesWorkspacePathAndLanguage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorConfigContextNormalizesWorkspacePathAndLanguage` |
| 214 | EditorKernelPureLogic | testEditorConfigOverrideScopeUsesNormalizedKeys | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorConfigOverrideScopeUsesNormalizedKeys` |
| 215 | EditorKernelPureLogic | testEditorScopedOverrideSnapshotAppliesOnlyProvidedFields | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorScopedOverrideSnapshotAppliesOnlyProvidedFields` |
| 216 | EditorKernelPureLogic | testEditorScopedOverrideSnapshotDictionaryRoundTrips | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorScopedOverrideSnapshotDictionaryRoundTrips` |
| 217 | EditorKernelPureLogic | testEditorQuickOpenControllerParsesScopedQueries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorQuickOpenControllerParsesScopedQueries` |
| 218 | EditorKernelPureLogic | testEditorQuickOpenControllerDefaultsToFileSearchForPlainQuery | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditorQuickOpenControllerDefaultsToFileSearchForPlainQuery` |
| 219 | EditorKernelPureLogic | testCursorMotionControllerMoveWordLeftSkipsWhitespaceAndOperators | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorMotionControllerMoveWordLeftSkipsWhitespaceAndOperators` |
| 220 | EditorKernelPureLogic | testCursorMotionControllerMoveWordRightStopsAtEndOfNextWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorMotionControllerMoveWordRightStopsAtEndOfNextWord` |
| 221 | EditorKernelPureLogic | testCursorMotionControllerDeleteWordLeftReturnsDeletionRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorMotionControllerDeleteWordLeftReturnsDeletionRange` |
| 222 | EditorKernelPureLogic | testCursorMotionControllerSmartHomeTogglesBetweenIndentAndLineStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorMotionControllerSmartHomeTogglesBetweenIndentAndLineStart` |
| 223 | EditorKernelPureLogic | testCursorMotionControllerMoveToEndOfLineHandlesCRLF | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorMotionControllerMoveToEndOfLineHandlesCRLF` |
| 224 | EditorKernelPureLogic | testCursorMotionControllerParagraphNavigationRespectsBlankLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorMotionControllerParagraphNavigationRespectsBlankLines` |
| 225 | EditorKernelPureLogic | testMultiCursorEditEngineInsertReplacesSelectionAndPreservesOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorEditEngineInsertReplacesSelectionAndPreservesOrder` |
| 226 | EditorKernelPureLogic | testMultiCursorEditEngineDeleteBackwardDeletesSelectedTextAndPreviousCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorEditEngineDeleteBackwardDeletesSelectedTextAndPreviousCharacter` |
| 227 | EditorKernelPureLogic | testMultiCursorEditEngineIndentExpandsCoveredSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorEditEngineIndentExpandsCoveredSelections` |
| 228 | EditorKernelPureLogic | testMultiCursorEditEngineOutdentRemovesLeadingSpacesAndShiftsSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorEditEngineOutdentRemovesLeadingSpacesAndShiftsSelections` |
| 229 | EditorKernelPureLogic | testMultiCursorStateAddSecondaryRejectsDuplicatesAndInvalidSelections | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMultiCursorStateAddSecondaryRejectsDuplicatesAndInvalidSelections` |
| 230 | EditorKernelPureLogic | testEditorMultiCursorStateControllerReplacingPrimaryPreservesSecondaryOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorStateControllerReplacingPrimaryPreservesSecondaryOrder` |
| 231 | EditorKernelPureLogic | testEditorMultiCursorMatcherNormalizedRangeClampsToTextBounds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorMatcherNormalizedRangeClampsToTextBounds` |
| 232 | EditorKernelPureLogic | testEditorMultiCursorMatcherResolvesWordSelectionFromCaret | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorMatcherResolvesWordSelectionFromCaret` |
| 233 | EditorKernelPureLogic | testEditorMultiCursorMatcherRangesUseWholeWordMatchingForIdentifiers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorMatcherRangesUseWholeWordMatchingForIdentifiers` |
| 234 | EditorKernelPureLogic | testEditorMultiCursorSearchControllerResolvedContextReusesExistingSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorSearchControllerResolvedContextReusesExistingSession` |
| 235 | EditorKernelPureLogic | testEditorMultiCursorSearchControllerNextSelectionSkipsAlreadySelectedMatches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorSearchControllerNextSelectionSkipsAlreadySelectedMatches` |
| 236 | EditorKernelPureLogic | testEditorMultiCursorControllerSummaryTextReflectsCursorCount | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorMultiCursorControllerSummaryTextReflectsCursorCount` |
| 237 | EditorKernelPureLogic | testEditorFindControllerStateUpdatesKeepPanelVisibleAndPreserveOtherFields | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorFindControllerStateUpdatesKeepPanelVisibleAndPreserveOtherFields` |
| 238 | EditorKernelPureLogic | testEditorFindControllerApplyMethodsUpdateMatchSelectionState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorFindControllerApplyMethodsUpdateMatchSelectionState` |
| 239 | EditorKernelPureLogic | testEditorFindReplaceStateControllerPreservesOptionsAndResultMetadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorFindReplaceStateControllerPreservesOptionsAndResultMetadata` |
| 240 | EditorKernelPureLogic | testMultiCursorTransactionBuilderDeleteBackwardBuildsExpectedReplacements | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiCursorTransactionBuilderDeleteBackwardBuildsExpectedReplacements` |
| 241 | EditorKernelPureLogic | testEditorTransactionControllerTransactionForInputEditRejectsInvalidRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditorTransactionControllerTransactionForInputEditRejectsInvalidRange` |
| 242 | EditorKernelPureLogic | testEditorTransactionControllerCompletionEditMovesCursorAfterAdditionalEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorTransactionControllerCompletionEditMovesCursorAfterAdditionalEdits` |
| 243 | EditorKernelPureLogic | testEditorTransactionControllerCommitPayloadMapsSelectionsIntoBothForms | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorTransactionControllerCommitPayloadMapsSelectionsIntoBothForms` |
| 244 | EditorKernelPureLogic | testCommandRouterContextMirrorsLegacyValuesAndEditorStateFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCommandRouterContextMirrorsLegacyValuesAndEditorStateFlags` |
| 245 | EditorKernelPureLogic | testCommandRouterRegistersSuggestionsAndExecutesViaRegistry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCommandRouterRegistersSuggestionsAndExecutesViaRegistry` |
| 246 | EditorKernelPureLogic | testCommandRouterFallsBackToLegacySuggestionsWhenRegistryMisses | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCommandRouterFallsBackToLegacySuggestionsWhenRegistryMisses` |
| 247 | EditorKernelPureLogic | testEditorInputCommandControllerDeleteWordLeftProducesDeletionTransaction | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorInputCommandControllerDeleteWordLeftProducesDeletionTransaction` |
| 248 | EditorKernelPureLogic | testEditorInputCommandControllerSmartHomeSelectExpandsSelectionFromAnchor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorInputCommandControllerSmartHomeSelectExpandsSelectionFromAnchor` |
| 249 | EditorKernelPureLogic | testEditorSnippetParserSeedsRepeatedPlaceholdersAndTracksExplicitExit | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditorSnippetParserSeedsRepeatedPlaceholdersAndTracksExplicitExit` |
| 250 | EditorKernelPureLogic | testEditorSnippetParserUsesImplicitExitAtEndWhenZeroPlaceholderIsMissing | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditorSnippetParserUsesImplicitExitAtEndWhenZeroPlaceholderIsMissing` |
| 251 | EditorKernelPureLogic | testEditorSnippetParserTreatsEscapedMarkersAsLiteralText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorSnippetParserTreatsEscapedMarkersAsLiteralText` |
| 252 | EditorKernelPureLogic | testEditorCommandCategoryResolveAndOrderIndexFallBackToOther | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCommandCategoryResolveAndOrderIndexFallBackToOther` |
| 253 | EditorKernelPureLogic | testEditorCommandPresentationModelBuildsRecentFrequentAndCategorizedSections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCommandPresentationModelBuildsRecentFrequentAndCategorizedSections` |
| 254 | EditorKernelPureLogic | testEditorCommandPresentationModelFiltersByQueryShortcutAndAllowedCategories | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCommandPresentationModelFiltersByQueryShortcutAndAllowedCategories` |
| 255 | EditorKernelPureLogic | testCommandSuggestionsSortByCategoryOrderThenCommandOrderThenTitle | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCommandSuggestionsSortByCategoryOrderThenCommandOrderThenTitle` |
| 256 | EditorKernelPureLogic | testEditorCommandCategoryScopeSetsRemainStable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditorCommandCategoryScopeSetsRemainStable` |
| 257 | EditorKeybindingStore | testBindingsFileUsesDefaultRootWithoutForceUnwrappingApplicationSupport | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBindingsFileUsesDefaultRootWithoutForceUnwrappingApplicationSupport` |
| 258 | EditorKeybindingStore | testBindingsFileUsesHostPersistenceRootWhenProvided | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBindingsFileUsesHostPersistenceRootWhenProvided` |
| 259 | EditorKeybindingStore | testCorruptBindingsFileIsQuarantinedAndRecovered | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testCorruptBindingsFileIsQuarantinedAndRecovered` |
| 260 | EditorKeybindingStore | testSetBindingReportsFailureWhenSettingsDirectoryIsBlocked | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetBindingReportsFailureWhenSettingsDirectoryIsBlocked` |
| 261 | EditorLSPPolicyCoverage | testDebouncerConstants | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDebouncerConstants` |
| 262 | EditorLSPPolicyCoverage | testDebounceReturnsOperationResult | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebounceReturnsOperationResult` |
| 263 | EditorLSPPolicyCoverage | testDebounceReturnsNilWhenOperationReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebounceReturnsNilWhenOperationReturnsNil` |
| 264 | EditorLSPPolicyCoverage | testDebounceCancelsPreviousRequestForSameKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebounceCancelsPreviousRequestForSameKey` |
| 265 | EditorLSPPolicyCoverage | testDebounceKeepsDifferentKeysIndependent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebounceKeepsDifferentKeysIndependent` |
| 266 | EditorLSPPolicyCoverage | testDebounceCancelKeyCancelsPendingTask | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebounceCancelKeyCancelsPendingTask` |
| 267 | EditorLSPPolicyCoverage | testDebounceCancelAllCancelsPendingTasksAndResetsThrottle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDebounceCancelAllCancelsPendingTasksAndResetsThrottle` |
| 268 | EditorLSPPolicyCoverage | testThrottleReturnsFirstResultThenSuppressesWithinInterval | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThrottleReturnsFirstResultThenSuppressesWithinInterval` |
| 269 | EditorLSPPolicyCoverage | testThrottleKeepsDifferentKeysIndependent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThrottleKeepsDifferentKeysIndependent` |
| 270 | EditorLSPPolicyCoverage | testThrottleReturnsNilWhenOperationReturnsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThrottleReturnsNilWhenOperationReturnsNil` |
| 271 | EditorLSPPolicyCoverage | testServerConfigRegistrationAndLookup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testServerConfigRegistrationAndLookup` |
| 272 | EditorLSPPolicyCoverage | testWarmUpCacheReportsAvailability | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWarmUpCacheReportsAvailability` |
| 273 | EditorLSPPolicyCoverage | testNoSuchModuleNameParsing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNoSuchModuleNameParsing` |
| 274 | EditorLSPPolicyCoverage | testFilteredDiagnosticsKeepsOnlyPublishableEntries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFilteredDiagnosticsKeepsOnlyPublishableEntries` |
| 275 | EditorLSPPolicyCoverage | testKnownModuleNamesReadsCompileDatabaseAndCaches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testKnownModuleNamesReadsCompileDatabaseAndCaches` |
| 276 | EditorLSPPolicyCoverage | testKnownModuleNamesReturnsEmptyForInvalidJSON | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testKnownModuleNamesReturnsEmptyForInvalidJSON` |
| 277 | EditorLSPPolicyCoverage | testProviderIgnoresInvalidPayloads | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testProviderIgnoresInvalidPayloads` |
| 278 | EditorLSPPolicyCoverage | testBeginReportAndEndTransitions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBeginReportAndEndTransitions` |
| 279 | EditorLSPPolicyCoverage | testBeginUsesDefaultsForMissingFields | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBeginUsesDefaultsForMissingFields` |
| 280 | EditorLSPPolicyCoverage | testReportAndEndIgnoreUnknownTokens | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReportAndEndIgnoreUnknownTokens` |
| 281 | EditorLSPPolicyCoverage | testReportPreservesPreviousValuesWhenFieldsMissing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReportPreservesPreviousValuesWhenFieldsMissing` |
| 282 | EditorLSPPolicyCoverage | testPrimaryActiveTaskPrefersHighestPercentageThenToken | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrimaryActiveTaskPrefersHighestPercentageThenToken` |
| 283 | EditorLSPPolicyCoverage | testTaskLimitPrunesCompletedTasksFirst | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTaskLimitPrunesCompletedTasksFirst` |
| 284 | EditorLSPPolicyCoverage | testStaleTasksArePrunedOnNextUpdate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStaleTasksArePrunedOnNextUpdate` |
| 285 | EditorLSPPolicyCoverage | testClearRemovesAllTasks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClearRemovesAllTasks` |
| 286 | EditorLSPPolicyCoverage | testProgressTaskIdentityAndStatePrunePriority | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testProgressTaskIdentityAndStatePrunePriority` |
| 287 | EditorLSPPresentationModelsCoverage | testSignatureHelpItemKeepsProvidedValuesAndGeneratesUniqueIDs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSignatureHelpItemKeepsProvidedValuesAndGeneratesUniqueIDs` |
| 288 | EditorLSPPresentationModelsCoverage | testSignatureHelpItemAcceptsExplicitIdentifier | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSignatureHelpItemAcceptsExplicitIdentifier` |
| 289 | EditorLSPPresentationModelsCoverage | testInlayHintItemIdentifierIsComposedFromPositionAndText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlayHintItemIdentifierIsComposedFromPositionAndText` |
| 290 | EditorLSPPresentationModelsCoverage | testInlayHintItemKindFlagsForParameterAndNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlayHintItemKindFlagsForParameterAndNil` |
| 291 | EditorLSPPresentationModelsCoverage | testCodeActionItemIconSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionItemIconSelection` |
| 292 | EditorLSPPresentationModelsCoverage | testCodeActionItemKeepsExplicitIdentifierAndPayload | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionItemKeepsExplicitIdentifierAndPayload` |
| 293 | EditorLSPPresentationModelsCoverage | testWorkspaceSymbolItemKindDisplayNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceSymbolItemKindDisplayNames` |
| 294 | EditorLSPPresentationModelsCoverage | testWorkspaceSymbolItemIconSymbols | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceSymbolItemIconSymbols` |
| 295 | EditorLSPPresentationModelsCoverage | testWorkspaceSymbolItemEqualityAndStoredFields | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceSymbolItemEqualityAndStoredFields` |
| 296 | EditorLSPPresentationModelsCoverage | testEditorCallHierarchyItemKindDisplayNamesAndIcons | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCallHierarchyItemKindDisplayNamesAndIcons` |
| 297 | EditorLSPPresentationModelsCoverage | testEditorCallHierarchyItemFromLSPItem | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCallHierarchyItemFromLSPItem` |
| 298 | EditorLSPPresentationModelsCoverage | testEditorCallHierarchyCallFromLSPItem | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorCallHierarchyCallFromLSPItem` |
| 299 | EditorLSPPresentationModelsCoverage | testFoldingRangeItemKindFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFoldingRangeItemKindFlags` |
| 300 | EditorLSPPresentationModelsCoverage | testFoldingRangeItemIsHashableByIdentity | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFoldingRangeItemIsHashableByIdentity` |
| 301 | EditorLSPPresentationModelsCoverage | testApplyViewportObservationClampsAndReturnsRenderRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyViewportObservationClampsAndReturnsRenderRange` |
| 302 | EditorLSPPresentationModelsCoverage | testApplyViewportObservationClampsOutOfBoundsInput | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyViewportObservationClampsOutOfBoundsInput` |
| 303 | EditorLSPPresentationModelsCoverage | testApplyViewportObservationClampsNegativeTotalLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyViewportObservationClampsNegativeTotalLines` |
| 304 | EditorLSPPresentationModelsCoverage | testApplyViewportObservationClearsInlayHintsWhenDisabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyViewportObservationClearsInlayHintsWhenDisabled` |
| 305 | EditorLSPPresentationModelsCoverage | testApplyViewportObservationSchedulesInlayHintsWhenEnabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyViewportObservationSchedulesInlayHintsWhenEnabled` |
| 306 | EditorLSPPresentationModelsCoverage | testResetViewportObservationClearsRangesAndCancelsPendingWork | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetViewportObservationClearsRangesAndCancelsPendingWork` |
| 307 | EditorLSPPresentationModelsCoverage | testRenderedRangeHelpersDelegateToPolicies | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRenderedRangeHelpersDelegateToPolicies` |
| 308 | EditorLSPPresentationModelsCoverage | testRenderedInlayHintsFiltersByRenderRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRenderedInlayHintsFiltersByRenderRange` |
| 309 | EditorLSPPresentationModelsCoverage | testScheduleInlayHintsRefreshGuards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScheduleInlayHintsRefreshGuards` |
| 310 | EditorLSPPresentationModelsCoverage | testScheduleInlayHintsRefreshRequestsHintsForVisibleRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScheduleInlayHintsRefreshRequestsHintsForVisibleRange` |
| 311 | EditorLSPPresentationModelsCoverage | testRequestInlayHintsForVisibleRangeGuards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRequestInlayHintsForVisibleRangeGuards` |
| 312 | EditorLSPPresentationModelsCoverage | testRequestInlayHintsForVisibleRangeRequestsHints | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRequestInlayHintsForVisibleRangeRequestsHints` |
| 313 | EditorLSPPresentationModelsCoverage | testHandleViewportRuntimeTransitionClearsOnlyWhenCursorNotRendered | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHandleViewportRuntimeTransitionClearsOnlyWhenCursorNotRendered` |
| 314 | EditorLSPPresentationModelsCoverage | testAvailabilityChangeHandlersClearOnlyWhenDisabling | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAvailabilityChangeHandlersClearOnlyWhenDisabling` |
| 315 | EditorNavigationHistory | 关闭标签时清除该 Session 的全部历史项（**回归 #982**） | A → B → A → C 形成 `[A, B, A, C]` | 调用 `remove(a.id)` | 历史变为 `[B, C]`，当前项仍为 C，后退只能到 B，历史中不再有 A | P1 | ✅ 已覆盖 | `testRemoveDropsEveryEntryForClosedSession` |
| 316 | EditorNavigationHistory | 关闭当前历史项对应的 Session 后回退到最近有效项（**回归 #982**） | 历史 `[A, B, A, C]` 且当前索引位于第二个 A | 调用 `remove(a.id)` | 历史变为 `[B, C]`，当前项落在 C，不出现已关闭的 A | P1 | ✅ 已覆盖 | `testRemoveFallsBackToNearestEntryWhenCurrentSessionClosed` |
| 317 | EditorOpenItemCommand | testCallHierarchyItemCommandAcceptsUnescapedFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCallHierarchyItemCommandAcceptsUnescapedFileURL` |
| 318 | EditorOverlayControllerCoverage | testCurrentLineHighlightSeedsRequiresRenderedPrimaryCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentLineHighlightSeedsRequiresRenderedPrimaryCursor` |
| 319 | EditorOverlayControllerCoverage | testCurrentLineHighlightSeedsSpansVisibleWidth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentLineHighlightSeedsSpansVisibleWidth` |
| 320 | EditorOverlayControllerCoverage | testFindMatchHighlightSeedsDistinguishesCurrentMatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindMatchHighlightSeedsDistinguishesCurrentMatch` |
| 321 | EditorOverlayControllerCoverage | testFindMatchHighlightSeedsRejectsInvalidAndOffscreenRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFindMatchHighlightSeedsRejectsInvalidAndOffscreenRanges` |
| 322 | EditorOverlayControllerCoverage | testBracketHighlightSeeds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBracketHighlightSeeds` |
| 323 | EditorOverlayControllerCoverage | testHoverSymbolHighlightSeedsRejectsDegenerateRects | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testHoverSymbolHighlightSeedsRejectsDegenerateRects` |
| 324 | EditorOverlayControllerCoverage | testSurfaceHighlightsSortsByZIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSurfaceHighlightsSortsByZIndex` |
| 325 | EditorOverlayControllerCoverage | testSurfaceHighlightsWithoutAnySeed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSurfaceHighlightsWithoutAnySeed` |
| 326 | EditorOverlayControllerCoverage | testShouldPresentHoverOverlayCombinations | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShouldPresentHoverOverlayCombinations` |
| 327 | EditorOverlayControllerCoverage | testHoverOverlayTextTrimsAndRespectsPresentation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverOverlayTextTrimsAndRespectsPresentation` |
| 328 | EditorOverlayControllerCoverage | testHoverOverlayOffsetPresentsAboveWhenSpaceAvailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverOverlayOffsetPresentsAboveWhenSpaceAvailable` |
| 329 | EditorOverlayControllerCoverage | testHoverOverlayOffsetFallsBackBelowAndClamps | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverOverlayOffsetFallsBackBelowAndClamps` |
| 330 | EditorOverlayControllerCoverage | testHoverOverlayOffsetClampsSmallPopoverToMinimums | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverOverlayOffsetClampsSmallPopoverToMinimums` |
| 331 | EditorOverlayControllerCoverage | testSignatureHelpOverlayGating | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSignatureHelpOverlayGating` |
| 332 | EditorOverlayControllerCoverage | testCodeActionOverlayGating | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionOverlayGating` |
| 333 | EditorOverlayControllerCoverage | testCodeActionIndicatorPlacement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionIndicatorPlacement` |
| 334 | EditorOverlayControllerCoverage | testInlinePresentationsRequiresValidCursorLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlinePresentationsRequiresValidCursorLine` |
| 335 | EditorOverlayControllerCoverage | testInlinePresentationsCombinesDiagnosticInlayAndReplace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlinePresentationsCombinesDiagnosticInlayAndReplace` |
| 336 | EditorOverlayControllerCoverage | testInlinePresentationsClampsLongTitlesAndBadges | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInlinePresentationsClampsLongTitlesAndBadges` |
| 337 | EditorOverlayControllerCoverage | testInlinePresentationsWithoutSourceDetailUsesShortCard | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlinePresentationsWithoutSourceDetailUsesShortCard` |
| 338 | EditorOverlayControllerCoverage | testInlinePresentationsSkipsEmptyReplacementAndMissingMatch | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInlinePresentationsSkipsEmptyReplacementAndMissingMatch` |
| 339 | EditorOverlayControllerCoverage | testInlinePresentationsInlayHintBadges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlinePresentationsInlayHintBadges` |
| 340 | EditorOverlayControllerCoverage | testGutterDecorationsCoalescesByLaneAndPriority | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsCoalescesByLaneAndPriority` |
| 341 | EditorOverlayControllerCoverage | testGutterDecorationsDiagnosticOutranksLowPriorityExtensionOnSameLane | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsDiagnosticOutranksLowPriorityExtensionOnSameLane` |
| 342 | EditorOverlayControllerCoverage | testGutterDecorationsReportsDiagnosticBadgeForMultipleOnSameLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsReportsDiagnosticBadgeForMultipleOnSameLine` |
| 343 | EditorOverlayControllerCoverage | testGutterDecorationsFiltersByRenderRangeAndEmitsSymbolLane | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsFiltersByRenderRangeAndEmitsSymbolLane` |
| 344 | EditorOverlayControllerCoverage | testGutterDecorationsSymbolNamesCoverAllBranches | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsSymbolNamesCoverAllBranches` |
| 345 | EditorOverlayControllerCoverage | testGutterDecorationsSelectedDiagnosticRaisesPriority | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsSelectedDiagnosticRaisesPriority` |
| 346 | EditorOverlayControllerCoverage | testGutterDecorationsDropsLinesOutsideLineTable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGutterDecorationsDropsLinesOutsideLineTable` |
| 347 | EditorOverlayControllerCoverage | testSecondaryCursorHighlights | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSecondaryCursorHighlights` |
| 348 | EditorOverlayControllerCoverage | testSecondaryCursorHighlightsClipsOutsideVisibleRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSecondaryCursorHighlightsClipsOutsideVisibleRect` |
| 349 | EditorPanelControllerCoverage | testDefaultSnapshotIsAllHidden | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDefaultSnapshotIsAllHidden` |
| 350 | EditorPanelControllerCoverage | testApplyEveryPanelCommand | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyEveryPanelCommand` |
| 351 | EditorPanelControllerCoverage | testApplySnapshotOverwritesAllVisibilityFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplySnapshotOverwritesAllVisibilityFlags` |
| 352 | EditorPanelControllerCoverage | testUpdateVisibilityOnlyTouchesProvidedFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateVisibilityOnlyTouchesProvidedFlags` |
| 353 | EditorPanelControllerCoverage | testPresentBottomPanelTogglesExclusivePanels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPresentBottomPanelTogglesExclusivePanels` |
| 354 | EditorPanelControllerCoverage | testBottomPanelKindMetadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBottomPanelKindMetadata` |
| 355 | EditorPanelControllerCoverage | testDiagnosticsAndSelectionSetters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDiagnosticsAndSelectionSetters` |
| 356 | EditorPanelControllerCoverage | testSetReferenceResultsNormalizesSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetReferenceResultsNormalizesSelection` |
| 357 | EditorPanelControllerCoverage | testUpdateSelectedProblemDiagnosticResolvesByPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateSelectedProblemDiagnosticResolvesByPosition` |
| 358 | EditorPanelControllerCoverage | testWorkspaceSearchQueryLoadingAndResults | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceSearchQueryLoadingAndResults` |
| 359 | EditorPanelControllerCoverage | testMouseHoverSetAndClear | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseHoverSetAndClear` |
| 360 | EditorPanelControllerCoverage | testMouseHoverActiveForNonZeroRectOnly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseHoverActiveForNonZeroRectOnly` |
| 361 | EditorPanelControllerCoverage | testClearDataResetsEverything | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClearDataResetsEverything` |
| 362 | EditorPanelControllerCoverage | testClearDataWithFalseCloseFlagsHidesPanels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClearDataWithFalseCloseFlagsHidesPanels` |
| 363 | EditorPanelControllerCoverage | testClearDataKeepsUnspecifiedPanelsOpen | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClearDataKeepsUnspecifiedPanelsOpen` |
| 364 | EditorPanelControllerCoverage | testSessionStateRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionStateRoundTrip` |
| 365 | EditorPanelControllerCoverage | testRestoreWithoutHoverClearsHover | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRestoreWithoutHoverClearsHover` |
| 366 | EditorPanelControllerCoverage | testResetClearsAllState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetClearsAllState` |
| 367 | EditorPanelControllerCoverage | testPanelDataPolicyHelpers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPanelDataPolicyHelpers` |
| 368 | EditorProjectContextLSPRefresh | testBuildServerPathChangeRequiresServerRestart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildServerPathChangeRequiresServerRestart` |
| 369 | EditorProjectContextLSPRefresh | testLegacyReuseLogicIgnoredBuildServerPathChange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLegacyReuseLogicIgnoredBuildServerPathChange` |
| 370 | EditorProjectContextLSPRefresh | testBuildServerKindExtractsInitializationOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildServerKindExtractsInitializationOption` |
| 371 | EditorProjectContextLSPRefresh | testBuildServerKindChangeRequiresServerRestart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildServerKindChangeRequiresServerRestart` |
| 372 | EditorProjectContextLSPRefresh | testBuildServerPathExtractsInitializationOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildServerPathExtractsInitializationOption` |
| 373 | EditorProjectContextLSPRefresh | testSameBuildServerPathCanReuseExistingServer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSameBuildServerPathCanReuseExistingServer` |
| 374 | EditorProjectContextLSPRefresh | testBuildServerPathUpdateRequiresRestartEvenWhenPreviouslyAvailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildServerPathUpdateRequiresRestartEvenWhenPreviouslyAvailable` |
| 375 | EditorProjectContextLSPRefresh | testStartTaskSignatureIncludesBuildServerPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStartTaskSignatureIncludesBuildServerPath` |
| 376 | EditorProjectContextLSPRefresh | testOpenDocumentRegressionWhenBuildServerPathBecomesAvailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenDocumentRegressionWhenBuildServerPathBecomesAvailable` |
| 377 | EditorProjectContextLSPRefresh | testOpenDocumentDoesNotRestartWhenContextUnchanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenDocumentDoesNotRestartWhenContextUnchanged` |
| 378 | EditorProjectContextLSPRefresh | testRefreshWhenBuildContextBecomesAvailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRefreshWhenBuildContextBecomesAvailable` |
| 379 | EditorProjectContextLSPRefresh | testNoRefreshWhileBuildContextStillResolving | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNoRefreshWhileBuildContextStillResolving` |
| 380 | EditorProjectContextLSPRefresh | testNoRefreshWithoutOpenFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNoRefreshWithoutOpenFile` |
| 381 | EditorProjectContextLSPRefresh | testNoRefreshForNonStructuredProject | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNoRefreshForNonStructuredProject` |
| 382 | EditorProjectContextLSPRefresh | testDefaultEditorHostNotificationDoesNotMatchBridgeContract | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDefaultEditorHostNotificationDoesNotMatchBridgeContract` |
| 383 | EditorProjectContextLSPRefresh | testSuppressesNoSuchModuleBeforeBuildContextReady | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuppressesNoSuchModuleBeforeBuildContextReady` |
| 384 | EditorProjectContextLSPRefresh | testPublishesNoSuchModuleAfterBuildContextReady | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPublishesNoSuchModuleAfterBuildContextReady` |
| 385 | EditorProjectContextLSPRefresh | testSuppressesKnownModuleDiagnosticAfterBuildContextReady | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuppressesKnownModuleDiagnosticAfterBuildContextReady` |
| 386 | EditorProjectContextLSPRefresh | testPublishesOtherDiagnosticsBeforeBuildContextReady | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPublishesOtherDiagnosticsBeforeBuildContextReady` |
| 387 | EditorProjectContextLSPRefresh | testEditorStateRefreshesLSPWhenBuildContextBecomesAvailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateRefreshesLSPWhenBuildContextBecomesAvailable` |
| 388 | EditorProjectContextLSPRefresh | testEditorStateDoesNotRefreshLSPWhileBuildContextStillResolving | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateDoesNotRefreshLSPWhileBuildContextStillResolving` |
| 389 | EditorProjectContextLSPRefresh | testEditorStateReceivesBridgeNotificationAfterRefreshExtensionProviders | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateReceivesBridgeNotificationAfterRefreshExtensionProviders` |
| 390 | EditorProjectContextLSPRefresh | testInitializationOptionsMissingUntilBuildServerIsReady | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInitializationOptionsMissingUntilBuildServerIsReady` |
| 391 | EditorProjectContextLSPRefresh | testInitializationOptionsIncludeBuildServerPathWhenReady | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInitializationOptionsIncludeBuildServerPathWhenReady` |
| 392 | EditorProvidingV2AdapterCapability | testOpenDocumentLoadsContentAndActivatesSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenDocumentLoadsContentAndActivatesSession` |
| 393 | EditorProvidingV2AdapterCapability | testOpenDocumentInBackgroundDoesNotActivate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenDocumentInBackgroundDoesNotActivate` |
| 394 | EditorProvidingV2AdapterCapability | testDiagnosticsSnapshotMapsSeverityMessageAndDocumentURI | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDiagnosticsSnapshotMapsSeverityMessageAndDocumentURI` |
| 395 | EditorProvidingV2AdapterCapability | testDiagnosticsSnapshotEmptyWhenNoServiceData | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDiagnosticsSnapshotEmptyWhenNoServiceData` |
| 396 | EditorProvidingV2AdapterCapability | testDocumentSymbolsMapTreeAndRefreshForwardsToProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDocumentSymbolsMapTreeAndRefreshForwardsToProvider` |
| 397 | EditorProvidingV2AdapterCapability | testPanelPresentAndObserveRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPanelPresentAndObserveRoundTrip` |
| 398 | EditorProvidingV2AdapterCapability | testReferencesStateMapsResultsAndSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReferencesStateMapsResultsAndSelection` |
| 399 | EditorProvidingV2AdapterCapability | testCallHierarchyPrepareAndRootMapping | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCallHierarchyPrepareAndRootMapping` |
| 400 | EditorProvidingV2AdapterCapability | testCallHierarchyFetchForRootNodeUsesRootItemFallback | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCallHierarchyFetchForRootNodeUsesRootItemFallback` |
| 401 | EditorProvidingV2AdapterCapability | testWorkspaceSearchStateMapsResultsSummaryAndError | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceSearchStateMapsResultsSummaryAndError` |
| 402 | EditorProvidingV2AdapterCapability | testDefaultExtensionsHostingIsSharedWithServiceRegistry | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDefaultExtensionsHostingIsSharedWithServiceRegistry` |
| 403 | EditorProvidingV2AdapterCapability | testComputeDiffProducesHunksWithLineKinds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testComputeDiffProducesHunksWithLineKinds` |
| 404 | EditorProvidingV2AdapterCapability | testWorkingDiffEmptyWithoutDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testWorkingDiffEmptyWithoutDocument` |
| 405 | EditorProvidingV2AdapterCapability | testWorkingDiffReflectsBufferVersusDisk | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkingDiffReflectsBufferVersusDisk` |
| 406 | EditorProvidingV2AdapterCapability | testAcceptHunksAppliesOnlyAcceptedHunks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAcceptHunksAppliesOnlyAcceptedHunks` |
| 407 | EditorQuickOpenControllerCoverage | testParseEmptyQueryDefaultsToFiles | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testParseEmptyQueryDefaultsToFiles` |
| 408 | EditorQuickOpenControllerCoverage | testParseLineQueryWithoutColumn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testParseLineQueryWithoutColumn` |
| 409 | EditorQuickOpenControllerCoverage | testFileSuggestionsListsRecentEditorsForEmptyQuery | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFileSuggestionsListsRecentEditorsForEmptyQuery` |
| 410 | EditorQuickOpenControllerCoverage | testFileSuggestionsFiltersRecentEditorsByQuery | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFileSuggestionsFiltersRecentEditorsByQuery` |
| 411 | EditorQuickOpenControllerCoverage | testFileSuggestionsUsesInjectedFileSearchAndSkipsDirectories | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFileSuggestionsUsesInjectedFileSearchAndSkipsDirectories` |
| 412 | EditorQuickOpenControllerCoverage | testFileSuggestionsFallsBackToCurrentFileDirectoryWhenProjectRootMissing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFileSuggestionsFallsBackToCurrentFileDirectoryWhenProjectRootMissing` |
| 413 | EditorQuickOpenControllerCoverage | testFileSuggestionsSkipsProjectSearchWhenQueryIsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFileSuggestionsSkipsProjectSearchWhenQueryIsEmpty` |
| 414 | EditorQuickOpenControllerCoverage | testFileSuggestionsAddsParentBadgeForDuplicateTitles | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFileSuggestionsAddsParentBadgeForDuplicateTitles` |
| 415 | EditorQuickOpenControllerCoverage | testFileSuggestionsMergesRecentEditorAndSearchResultForSamePath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFileSuggestionsMergesRecentEditorAndSearchResultForSamePath` |
| 416 | EditorQuickOpenControllerCoverage | testDocumentSymbolSuggestionsFlattensChildrenAndInvokesAction | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDocumentSymbolSuggestionsFlattensChildrenAndInvokesAction` |
| 417 | EditorQuickOpenControllerCoverage | testDocumentSymbolSuggestionsFiltersByNameIdAndDetail | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDocumentSymbolSuggestionsFiltersByNameIdAndDetail` |
| 418 | EditorQuickOpenControllerCoverage | testDocumentSymbolSuggestionsBadgeCoversSymbolKindNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDocumentSymbolSuggestionsBadgeCoversSymbolKindNames` |
| 419 | EditorQuickOpenControllerCoverage | testLineSuggestionsBuildsGoToLineEntry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineSuggestionsBuildsGoToLineEntry` |
| 420 | EditorQuickOpenControllerCoverage | testLineSuggestionsClampsColumnAndHandlesEmptyFileName | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLineSuggestionsClampsColumnAndHandlesEmptyFileName` |
| 421 | EditorQuickOpenControllerCoverage | testLineSuggestionsReturnsEmptyWithoutFileOrValidLine | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLineSuggestionsReturnsEmptyWithoutFileOrValidLine` |
| 422 | EditorQuickOpenControllerCoverage | testEmptyQueryProducesNoSuggestions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyQueryProducesNoSuggestions` |
| 423 | EditorQuickOpenControllerCoverage | testSuggestionsMatchBuiltinSettingsAndInvokeHook | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestionsMatchBuiltinSettingsAndInvokeHook` |
| 424 | EditorQuickOpenControllerCoverage | testSuggestionsAreSortedByTitle | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSuggestionsAreSortedByTitle` |
| 425 | EditorQuickOpenControllerCoverage | testSuggestionsReturnEmptyForUnknownQuery | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSuggestionsReturnEmptyForUnknownQuery` |
| 426 | EditorSelectionSet | testInitialSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInitialSelection` |
| 427 | EditorSelectionSet | testEmptySelectionsFallbackToInitial | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptySelectionsFallbackToInitial` |
| 428 | EditorSelectionSet | testMultipleSelectionsAreSortedByLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultipleSelectionsAreSortedByLocation` |
| 429 | EditorSelectionSet | testReplacingPrimaryKeepsSecondarySelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplacingPrimaryKeepsSecondarySelections` |
| 430 | EditorSelectionSet | testAddingSelectionPreservesSortedOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddingSelectionPreservesSortedOrder` |
| 431 | EditorSelectionSet | testRemovingLastSecondaryDropsTrailingSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemovingLastSecondaryDropsTrailingSelection` |
| 432 | EditorSelectionSet | testClearingSecondaryKeepsOnlyPrimary | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClearingSecondaryKeepsOnlyPrimary` |
| 433 | EditorSelectionSet | testRoundTripsMultiCursorSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRoundTripsMultiCursorSelections` |
| 434 | EditorSelectionSet | testToMultiCursorStateReflectsPrimaryAndEnabledState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testToMultiCursorStateReflectsPrimaryAndEnabledState` |
| 435 | EditorSelectionSet | testReplacingAllFallsBackToInitialForEmptySelections | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReplacingAllFallsBackToInitialForEmptySelections` |
| 436 | EditorSelectionSet | testRemovingLastSecondaryLeavesSingleSelectionUntouched | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemovingLastSecondaryLeavesSingleSelectionUntouched` |
| 437 | EditorServiceFacade | testOpenFileSessionOnlySignalsPendingContentLoadForActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenFileSessionOnlySignalsPendingContentLoadForActiveSession` |
| 438 | EditorServiceFacade | testOpenFileCreatesAndActivatesSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenFileCreatesAndActivatesSession` |
| 439 | EditorServiceFacade | testOpenFileReusesExistingSessionForSameURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenFileReusesExistingSessionForSameURL` |
| 440 | EditorServiceFacade | testCloseOtherSessionsKeepsOnlyRequestedSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseOtherSessionsKeepsOnlyRequestedSession` |
| 441 | EditorServiceFacade | testNavigationBackAndForwardSwitchesActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNavigationBackAndForwardSwitchesActiveSession` |
| 442 | EditorServiceFacade | testCloseAllSessionsClearsTabsAndActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseAllSessionsClearsTabsAndActiveSession` |
| 443 | EditorServiceFacade | testSessionLookupMapToleratesDuplicateSessionIDs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionLookupMapToleratesDuplicateSessionIDs` |
| 444 | EditorServiceFacade | testBuiltinSavePersistsDirtyBufferAndClearsDirtyState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuiltinSavePersistsDirtyBufferAndClearsDirtyState` |
| 445 | EditorServiceFacade | testReplaceCurrentDocumentTextUpdatesContentAndDirtyState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceCurrentDocumentTextUpdatesContentAndDirtyState` |
| 446 | EditorServiceFacade | testRefreshProjectContextClosesPreviousContextWhenSwitchingToNonXcodeProject | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRefreshProjectContextClosesPreviousContextWhenSwitchingToNonXcodeProject` |
| 447 | EditorServiceFacade | testClearingEditorInvalidatesPendingFileLoads | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testClearingEditorInvalidatesPendingFileLoads` |
| 448 | EditorServiceFacade | 切回已加载过的文件时异步加载完成后恢复该 Session 保存的视图状态（**回归 #980**） | A 文件 Session 保存第 20 行光标与多光标状态，切换到 B 后再切回 A，触发异步重新加载 | 调用 `open(at:)` 并等待 A 重新加载完成 | 活动 Session 仍为 A，`cursorLine == 20`、`cursorColumn == 1`，不再被当前视图状态覆盖 | P1 | ✅ 已覆盖 | `testReopeningExistingSessionRestoresSavedStateAfterAsyncLoad` |
| 449 | EditorServiceFacade | 后退加载目标文件并应用历史项快照（**回归 #981**） | A 的历史项记录第 15 行光标，打开 B 后调用 `goBack()` | 等待 A 重新加载完成 | 活动 Session 为 A、`currentFileURL` 与正文切回 A、`cursorLine == 15` | P1 | ✅ 已覆盖 | `testGoBackLoadsTargetFileAndAppliesHistorySnapshot` |
| 450 | EditorSessionStoreCoverage | testOpenOrActivateWithNilURLClearsActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenOrActivateWithNilURLClearsActiveSession` |
| 451 | EditorSessionStoreCoverage | testOpenOrActivateReusesExistingSessionForSameFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenOrActivateReusesExistingSessionForSameFile` |
| 452 | EditorSessionStoreCoverage | testOpenSessionWithoutActivatingDoesNotChangeActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenSessionWithoutActivatingDoesNotChangeActiveSession` |
| 453 | EditorSessionStoreCoverage | testSyncActiveSessionIgnoresSnapshotWithoutFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncActiveSessionIgnoresSnapshotWithoutFileURL` |
| 454 | EditorSessionStoreCoverage | testSyncActiveSessionIgnoresSnapshotForDifferentFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncActiveSessionIgnoresSnapshotForDifferentFile` |
| 455 | EditorSessionStoreCoverage | testSyncActiveSessionAppliesSnapshotForActiveFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncActiveSessionAppliesSnapshotForActiveFile` |
| 456 | EditorSessionStoreCoverage | testSyncActiveSessionCreatesSessionWhenNoneActive | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncActiveSessionCreatesSessionWhenNoneActive` |
| 457 | EditorSessionStoreCoverage | testActivateAndSessionLookup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActivateAndSessionLookup` |
| 458 | EditorSessionStoreCoverage | testRecentActivationRankReflectsHistoryOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRecentActivationRankReflectsHistoryOrder` |
| 459 | EditorSessionStoreCoverage | testTogglePinnedMovesTabToFront | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTogglePinnedMovesTabToFront` |
| 460 | EditorSessionStoreCoverage | testReorderSessionBeforeTargetAndToEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReorderSessionBeforeTargetAndToEnd` |
| 461 | EditorSessionStoreCoverage | testCloseUnknownSessionReturnsActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseUnknownSessionReturnsActiveSession` |
| 462 | EditorSessionStoreCoverage | testCloseInactiveSessionKeepsActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseInactiveSessionKeepsActiveSession` |
| 463 | EditorSessionStoreCoverage | testCloseActiveSessionFallsBackToHistory | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseActiveSessionFallsBackToHistory` |
| 464 | EditorSessionStoreCoverage | testCloseLastSessionClearsActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseLastSessionClearsActiveSession` |
| 465 | EditorSessionStoreCoverage | testCloseActiveSessionWithoutHistoryUsesNeighbourIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseActiveSessionWithoutHistoryUsesNeighbourIndex` |
| 466 | EditorSessionStoreCoverage | testCloseOthersKeepsOnlyRequestedSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseOthersKeepsOnlyRequestedSession` |
| 467 | EditorSessionStoreCoverage | testCloseTabsToLeft | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseTabsToLeft` |
| 468 | EditorSessionStoreCoverage | testCloseTabsToRightClosesActiveTab | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseTabsToRightClosesActiveTab` |
| 469 | EditorSessionStoreCoverage | testCloseTabsForUnknownSessionIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseTabsForUnknownSessionIsNoOp` |
| 470 | EditorSessionStoreCoverage | testCloseTabsWithNothingToCloseKeepsActiveSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseTabsWithNothingToCloseKeepsActiveSession` |
| 471 | EditorSessionStoreCoverage | testCloseTabsToLeftClosesEverything | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseTabsToLeftClosesEverything` |
| 472 | EditorSessionStoreCoverage | testGoBackAndForwardWithoutHistoryReturnNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGoBackAndForwardWithoutHistoryReturnNil` |
| 473 | EditorSessionStoreCoverage | testGoBackAndForwardMoveThroughHistory | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGoBackAndForwardMoveThroughHistory` |
| 474 | EditorSessionStoreCoverage | testGoBackDoesNotRecordNewHistoryEntry | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGoBackDoesNotRecordNewHistoryEntry` |
| 475 | EditorSessionStoreCoverage | testCloseAllClearsEverything | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseAllClearsEverything` |
| 476 | EditorSessionStoreCoverage | testSessionsByIDPreservingFirstKeepsFirstDuplicate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionsByIDPreservingFirstKeepsFirstDuplicate` |
| 477 | EditorSessionStoreCoverage | testHistoryReplacesCurrentForRepeatedVisit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryReplacesCurrentForRepeatedVisit` |
| 478 | EditorSessionStoreCoverage | testHistoryTruncatesForwardEntriesOnNewVisit | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testHistoryTruncatesForwardEntriesOnNewVisit` |
| 479 | EditorSessionStoreCoverage | testHistoryReplaceCurrentIsNoOpWithoutEntries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryReplaceCurrentIsNoOpWithoutEntries` |
| 480 | EditorSessionStoreCoverage | testHistoryGoBackAndForwardReturnNilAtBounds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryGoBackAndForwardReturnNilAtBounds` |
| 481 | EditorSessionStoreCoverage | testHistoryRemoveUnknownSessionIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryRemoveUnknownSessionIsNoOp` |
| 482 | EditorSessionStoreCoverage | testHistoryRemoveLastEntryClearsCurrentIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryRemoveLastEntryClearsCurrentIndex` |
| 483 | EditorSessionStoreCoverage | testHistoryTrimsToMaximumDepth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryTrimsToMaximumDepth` |
| 484 | EditorSessionStoreCoverage | testHistoryClearResetsEverything | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHistoryClearResetsEverything` |
| 485 | EditorSettingsCatalogCoverage | testBuiltinSectionsExposeStableIdentifiers | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBuiltinSectionsExposeStableIdentifiers` |
| 486 | EditorSettingsCatalogCoverage | testBuiltinEntriesExposeKeywordsAndSubtitles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuiltinEntriesExposeKeywordsAndSubtitles` |
| 487 | EditorSettingsCatalogCoverage | testEveryBuiltinEntryContentClosureBuildsAView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEveryBuiltinEntryContentClosureBuildsAView` |
| 488 | EditorSettingsCatalogCoverage | testRenderWhitespaceEntryReflectsUnsupportedBackend | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRenderWhitespaceEntryReflectsUnsupportedBackend` |
| 489 | EditorSettingsCatalogCoverage | testToggleSettingRowBuildsBody | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testToggleSettingRowBuildsBody` |
| 490 | EditorSettingsCatalogCoverage | testStepperSettingRowBuildsBody | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStepperSettingRowBuildsBody` |
| 491 | EditorSettingsCatalogCoverage | testSegmentedSettingRowBuildsBody | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSegmentedSettingRowBuildsBody` |
| 492 | EditorSettingsCatalogCoverage | testReadOnlySettingRowBuildsBody | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReadOnlySettingRowBuildsBody` |
| 493 | EditorSettingsCatalogCoverage | testScopeSelectionCasesAndTitles | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testScopeSelectionCasesAndTitles` |
| 494 | EditorSettingsCatalogCoverage | testGlobalScopeDisablesScopedOverrideEditing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGlobalScopeDisablesScopedOverrideEditing` |
| 495 | EditorSettingsCatalogCoverage | testWorkspaceScopeWithoutWorkspacePathFallsBackToHint | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceScopeWithoutWorkspacePathFallsBackToHint` |
| 496 | EditorSettingsCatalogCoverage | testWorkspaceScopeWithWorkspacePathEnablesScopedOverrides | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testWorkspaceScopeWithWorkspacePathEnablesScopedOverrides` |
| 497 | EditorSettingsCatalogCoverage | testLanguageScopeUsesSelectedLanguageID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLanguageScopeUsesSelectedLanguageID` |
| 498 | EditorSettingsCatalogCoverage | testContributedSettingsAndLanguagesAreEmptyWithoutRegistry | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testContributedSettingsAndLanguagesAreEmptyWithoutRegistry` |
| 499 | EditorSettingsCatalogCoverage | testConfigureRegistryExposesContributedSettingsAndLanguages | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigureRegistryExposesContributedSettingsAndLanguages` |
| 500 | EditorSettingsCatalogCoverage | testRestoreKeepsScopedOverrideDraftConsistent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRestoreKeepsScopedOverrideDraftConsistent` |
| 501 | EditorStateLanguageActionsCoverage | testDismissPeekAndInlineRename | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDismissPeekAndInlineRename` |
| 502 | EditorStateLanguageActionsCoverage | testUpdateInlineRenameDraftInvalidatesPreview | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateInlineRenameDraftInvalidatesPreview` |
| 503 | EditorStateLanguageActionsCoverage | testStartInlineRenameRequiresPreviewAndEditable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStartInlineRenameRequiresPreviewAndEditable` |
| 504 | EditorStateLanguageActionsCoverage | testStartInlineRenameWithoutSymbolShowsToast | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStartInlineRenameWithoutSymbolShowsToast` |
| 505 | EditorStateLanguageActionsCoverage | testStartInlineRenameSeedsStateFromSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStartInlineRenameSeedsStateFromSelection` |
| 506 | EditorStateLanguageActionsCoverage | testPromptRenameSymbolDelegatesToStartInlineRename | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPromptRenameSymbolDelegatesToStartInlineRename` |
| 507 | EditorStateLanguageActionsCoverage | testPreviewInlineRenameWithoutStateIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreviewInlineRenameWithoutStateIsNoOp` |
| 508 | EditorStateLanguageActionsCoverage | testPreviewInlineRenameRejectsBlankDraft | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPreviewInlineRenameRejectsBlankDraft` |
| 509 | EditorStateLanguageActionsCoverage | testPreviewInlineRenameRejectsUnchangedDraft | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPreviewInlineRenameRejectsUnchangedDraft` |
| 510 | EditorStateLanguageActionsCoverage | testPreviewInlineRenameReportsFailureWhenLSPReturnsNoEdit | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPreviewInlineRenameReportsFailureWhenLSPReturnsNoEdit` |
| 511 | EditorStateLanguageActionsCoverage | testApplyInlineRenameWithoutPreviewEditIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyInlineRenameWithoutPreviewEditIsNoOp` |
| 512 | EditorStateLanguageActionsCoverage | testApplyInlineRenameWithEmptyWorkspaceEdit | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testApplyInlineRenameWithEmptyWorkspaceEdit` |
| 513 | EditorStateLanguageActionsCoverage | testOpenPeekItemNavigatesAndDismisses | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenPeekItemNavigatesAndDismisses` |
| 514 | EditorStateLanguageActionsCoverage | testShowPeekDefinitionWithoutDefinition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowPeekDefinitionWithoutDefinition` |
| 515 | EditorStateLanguageActionsCoverage | testShowPeekReferencesWithoutReferences | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowPeekReferencesWithoutReferences` |
| 516 | EditorStateLanguageActionsCoverage | testShowQuickFixesGuards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowQuickFixesGuards` |
| 517 | EditorStateLanguageActionsCoverage | testShowReferencesWithoutFileIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowReferencesWithoutFileIsNoOp` |
| 518 | EditorStateLanguageActionsCoverage | testShowReferencesWithFileButNoResults | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowReferencesWithFileButNoResults` |
| 519 | EditorStateLanguageActionsCoverage | testOpenCallHierarchyWithoutRootItem | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenCallHierarchyWithoutRootItem` |
| 520 | EditorStateLanguageActionsCoverage | testJumpHelpersIgnoreNotFoundSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testJumpHelpersIgnoreNotFoundSelection` |
| 521 | EditorStateLanguageActionsCoverage | testJumpHelpersWithoutDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testJumpHelpersWithoutDelegate` |
| 522 | EditorStateLanguageActionsCoverage | testCurrentLSPPositionClampsToZero | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCurrentLSPPositionClampsToZero` |
| 523 | EditorStateLanguageActionsCoverage | testPreflightWithoutSemanticCapability | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreflightWithoutSemanticCapability` |
| 524 | EditorStateLanguageActionsCoverage | testApplyTextEditsToCurrentDocumentWithoutDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextEditsToCurrentDocumentWithoutDocument` |
| 525 | EditorStateLanguageActionsCoverage | testApplyTextEditsToCurrentDocumentWithInvalidEdit | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testApplyTextEditsToCurrentDocumentWithInvalidEdit` |
| 526 | EditorStateLanguageActionsCoverage | testApplyTextEditsToCurrentDocumentAppliesEdit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextEditsToCurrentDocumentAppliesEdit` |
| 527 | EditorStateLanguageActionsCoverage | testApplyTextEditsToFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyTextEditsToFile` |
| 528 | EditorStateLanguageActionsCoverage | testApplyCodeActionWorkspaceEditWithoutChanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyCodeActionWorkspaceEditWithoutChanges` |
| 529 | EditorStateLanguageActionsCoverage | testApplyCodeActionWorkspaceEditAppliesCurrentDocumentEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyCodeActionWorkspaceEditAppliesCurrentDocumentEdits` |
| 530 | EditorStateLanguageActionsCoverage | testShowStatusToastDoesNotCrash | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testShowStatusToastDoesNotCrash` |
| 531 | EditorStateLanguageActionsCoverage | testResyncProjectContextWithoutCapability | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResyncProjectContextWithoutCapability` |
| 532 | EditorStateSaveWorkflowCoverage | testIsAutoSaveEligibleDefaultsToTrue | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testIsAutoSaveEligibleDefaultsToTrue` |
| 533 | EditorStateSaveWorkflowCoverage | testIsAutoSaveEligibleRejectsBinaryTruncatedAndReadOnly | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testIsAutoSaveEligibleRejectsBinaryTruncatedAndReadOnly` |
| 534 | EditorStateSaveWorkflowCoverage | testTriggerAutoSaveSkipsWhenModeIsOff | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerAutoSaveSkipsWhenModeIsOff` |
| 535 | EditorStateSaveWorkflowCoverage | testTriggerAutoSaveSkipsWhenExternalConflictExists | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerAutoSaveSkipsWhenExternalConflictExists` |
| 536 | EditorStateSaveWorkflowCoverage | testTriggerAutoSaveSkipsWithoutFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerAutoSaveSkipsWithoutFileURL` |
| 537 | EditorStateSaveWorkflowCoverage | testTriggerAutoSaveSkipsIneligibleFiles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerAutoSaveSkipsIneligibleFiles` |
| 538 | EditorStateSaveWorkflowCoverage | testTriggerAutoSaveSkipsProjectPbxproj | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerAutoSaveSkipsProjectPbxproj` |
| 539 | EditorStateSaveWorkflowCoverage | testTriggerAutoSaveRunsWhenDirtyAndEligible | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTriggerAutoSaveRunsWhenDirtyAndEligible` |
| 540 | EditorStateSaveWorkflowCoverage | testSaveNowIsNoOpWhileAlreadySaving | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaveNowIsNoOpWhileAlreadySaving` |
| 541 | EditorStateSaveWorkflowCoverage | testSaveNowIfNeededSkipsCleanDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaveNowIfNeededSkipsCleanDocument` |
| 542 | EditorStateSaveWorkflowCoverage | testSaveNowIfNeededRunsForDirtyDocumentWithoutFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaveNowIfNeededRunsForDirtyDocumentWithoutFile` |
| 543 | EditorStateSaveWorkflowCoverage | testPerformSaveWithNilURLIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformSaveWithNilURLIsNoOp` |
| 544 | EditorStateSaveWorkflowCoverage | testPerformSaveReportsMissingFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformSaveReportsMissingFile` |
| 545 | EditorStateSaveWorkflowCoverage | testPerformSaveWritesFileAndClearsDirtyFlag | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformSaveWritesFileAndClearsDirtyFlag` |
| 546 | EditorStateSaveWorkflowCoverage | testPerformSaveReportsEncodingFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPerformSaveReportsEncodingFailure` |
| 547 | EditorStateSaveWorkflowCoverage | testPrepareSaveFormattingReturnsNilWhenServerReturnsNoEdits | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareSaveFormattingReturnsNilWhenServerReturnsNoEdits` |
| 548 | EditorStateSaveWorkflowCoverage | testApplyPreparedSaveTextReplacesWholeDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyPreparedSaveTextReplacesWholeDocument` |
| 549 | EditorStateSaveWorkflowCoverage | testPrepareAndSaveNowWithoutFileURLIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareAndSaveNowWithoutFileURLIsNoOp` |
| 550 | EditorStateSaveWorkflowCoverage | testPrepareAndSaveNowWithoutContentIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareAndSaveNowWithoutContentIsNoOp` |
| 551 | EditorStateSaveWorkflowCoverage | testPrepareAndSaveNowSyncsFocusedTextViewIntoBuffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareAndSaveNowSyncsFocusedTextViewIntoBuffer` |
| 552 | EditorStateSaveWorkflowCoverage | testPrepareAndSaveNowAppliesParticipantsAndWritesFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareAndSaveNowAppliesParticipantsAndWritesFile` |
| 553 | EditorStateSaveWorkflowCoverage | testScheduleSuccessClearDoesNotClearSynchronously | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScheduleSuccessClearDoesNotClearSynchronously` |
| 554 | EditorStateSaveWorkflowCoverage | testSetupAndCleanupFileWatcher | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetupAndCleanupFileWatcher` |
| 555 | EditorStateSaveWorkflowCoverage | testCleanupFileWatcherWithoutSetupIsSafe | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCleanupFileWatcherWithoutSetupIsSafe` |
| 556 | EditorStateSaveWorkflowCoverage | testPollFileChangeWithoutContentIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPollFileChangeWithoutContentIsNoOp` |
| 557 | EditorStateSaveWorkflowCoverage | testPollFileChangeAppliesExternalContentWhenClean | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPollFileChangeAppliesExternalContentWhenClean` |
| 558 | EditorStateSaveWorkflowCoverage | testPollFileChangeRegistersConflictWhenDirty | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPollFileChangeRegistersConflictWhenDirty` |
| 559 | EditorStateSaveWorkflowCoverage | testPollFileChangeIgnoresUnchangedContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPollFileChangeIgnoresUnchangedContent` |
| 560 | EditorStateSaveWorkflowCoverage | testPollFileChangeHandlesMissingFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPollFileChangeHandlesMissingFile` |
| 561 | EditorStateSaveWorkflowCoverage | testRegisterExternalFileConflictDeduplicates | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterExternalFileConflictDeduplicates` |
| 562 | EditorStateSaveWorkflowCoverage | testClearExternalFileConflict | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClearExternalFileConflict` |
| 563 | EditorStateSaveWorkflowCoverage | testReloadExternalFileConflictAppliesContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReloadExternalFileConflictAppliesContent` |
| 564 | EditorStateSaveWorkflowCoverage | testReloadExternalFileConflictWithoutConflictIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReloadExternalFileConflictWithoutConflictIsNoOp` |
| 565 | EditorStateSaveWorkflowCoverage | testKeepEditorVersionForConflictWhenDirty | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testKeepEditorVersionForConflictWhenDirty` |
| 566 | EditorStateSaveWorkflowCoverage | testKeepEditorVersionForConflictWhenClean | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testKeepEditorVersionForConflictWhenClean` |
| 567 | EditorStateSaveWorkflowCoverage | testKeepEditorVersionWithoutConflictIsNoOp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testKeepEditorVersionWithoutConflictIsNoOp` |
| 568 | EditorStateSaveWorkflowCoverage | testApplyExternalContentReplacesDocumentAndResetsDirtyState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyExternalContentReplacesDocumentAndResetsDirtyState` |
| 569 | EditorStateTheme | testThemeObserverCancellationStopsCallbacks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThemeObserverCancellationStopsCallbacks` |
| 570 | EditorStateTheme | testSameThemeNotificationRefreshesThemeAfterContributorRegistration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSameThemeNotificationRefreshesThemeAfterContributorRegistration` |
| 571 | EditorSyntaxThemeResolver | testResolveUsesRegisteredContributorPalette | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolveUsesRegisteredContributorPalette` |
| 572 | EditorSyntaxThemeResolver | testRegisterOrReplaceThemeContributorOverridesFallback | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterOrReplaceThemeContributorOverridesFallback` |
| 573 | EditorUtilitiesCoverage | testXCConfigTokenizeProducesExpectedTokenTypes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testXCConfigTokenizeProducesExpectedTokenTypes` |
| 574 | EditorUtilitiesCoverage | testXCConfigTokenizeHandlesEmptyContent | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testXCConfigTokenizeHandlesEmptyContent` |
| 575 | EditorUtilitiesCoverage | testXCConfigIncludeDirectiveResolution | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testXCConfigIncludeDirectiveResolution` |
| 576 | EditorUtilitiesCoverage | testXCConfigResolveIncludedFileURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testXCConfigResolveIncludedFileURL` |
| 577 | EditorUtilitiesCoverage | testXCConfigKeyOccurrencesReportsKeysAndLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testXCConfigKeyOccurrencesReportsKeysAndLines` |
| 578 | EditorUtilitiesCoverage | testXCConfigKeyOccurrencesIsEmptyForContentWithoutAssignments | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testXCConfigKeyOccurrencesIsEmptyForContentWithoutAssignments` |
| 579 | EditorUtilitiesCoverage | testXCConfigApplyHighlightingCoversEveryTokenType | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testXCConfigApplyHighlightingCoversEveryTokenType` |
| 580 | EditorUtilitiesCoverage | testXCConfigApplyHighlightingIgnoresTokensOutsideRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testXCConfigApplyHighlightingIgnoresTokensOutsideRange` |
| 581 | EditorUtilitiesCoverage | testTextFileReaderReadsUTF8Content | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextFileReaderReadsUTF8Content` |
| 582 | EditorUtilitiesCoverage | testTextFileReaderThrowsForMissingFile | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextFileReaderThrowsForMissingFile` |
| 583 | EditorUtilitiesCoverage | testThemeAdapterFallbackAndLightThemesDiffer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testThemeAdapterFallbackAndLightThemesDiffer` |
| 584 | EditorUtilitiesCoverage | testVisibleDocumentLSPRangeReturnsNilForEmptyDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleDocumentLSPRangeReturnsNilForEmptyDocument` |
| 585 | EditorUtilitiesCoverage | testVisibleDocumentLSPRangeCoversVisibleRegion | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleDocumentLSPRangeCoversVisibleRegion` |
| 586 | EditorViewportRuntime | testViewportRenderControllerComputesBufferedRenderRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewportRenderControllerComputesBufferedRenderRange` |
| 587 | EditorViewportRuntime | testViewportRenderControllerClampsAtDocumentBounds | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewportRenderControllerClampsAtDocumentBounds` |
| 588 | EditorViewportRuntime | testViewportRenderControllerDebounceDecisionTracksScrollDelta | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewportRenderControllerDebounceDecisionTracksScrollDelta` |
| 589 | EditorViewportRuntime | testEditorRuntimeModeControllerViewportFeatureRules | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorRuntimeModeControllerViewportFeatureRules` |
| 590 | EditorViewportRuntime | testEditorRuntimeModeControllerDisablesSyntaxFeaturesWhenLongLineProtectionApplies | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorRuntimeModeControllerDisablesSyntaxFeaturesWhenLongLineProtectionApplies` |
| 591 | EditorViewportRuntime | testEditorStateApplyViewportObservationUpdatesMirroredRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateApplyViewportObservationUpdatesMirroredRanges` |
| 592 | EditorViewportRuntime | testEditorStateRenderedRangeHelpersUseViewportRenderRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateRenderedRangeHelpersUseViewportRenderRange` |
| 593 | EditorViewportRuntime | testEditorStateRenderedRangeHelpersFilterOutOfViewportContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateRenderedRangeHelpersFilterOutOfViewportContent` |
| 594 | EditorViewportRuntime | testEditorStateResetViewportObservationClearsRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateResetViewportObservationClearsRanges` |
| 595 | EditorViewportRuntime | testEditorStateStaticViewportHelpersMirrorRuntimeModeController | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateStaticViewportHelpersMirrorRuntimeModeController` |
| 596 | EditorViewportRuntime | testEditorStatePresentsSignatureHelpOverlayWhenCursorIsRendered | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStatePresentsSignatureHelpOverlayWhenCursorIsRendered` |
| 597 | EditorViewportRuntime | testEditorStateHidesOverlaysWhenPrimaryCursorFallsOutsideRenderedViewport | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateHidesOverlaysWhenPrimaryCursorFallsOutsideRenderedViewport` |
| 598 | EditorViewportRuntime | testEditorStateHandleViewportRuntimeTransitionClearsTransientProviders | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateHandleViewportRuntimeTransitionClearsTransientProviders` |
| 599 | EditorViewportRuntime | testEditorStateAvailabilityChangeHandlersClearOnlyWhenDisabling | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditorStateAvailabilityChangeHandlersClearOnlyWhenDisabling` |
| 600 | EditorWorkbenchControllersCoverage | testViewStatePrimaryWithoutPreservingSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewStatePrimaryWithoutPreservingSelection` |
| 601 | EditorWorkbenchControllersCoverage | testViewStatePrimaryWithEmptyExistingPositions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testViewStatePrimaryWithEmptyExistingPositions` |
| 602 | EditorWorkbenchControllersCoverage | testViewStatePrimaryKeepsExistingEndSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewStatePrimaryKeepsExistingEndSelection` |
| 603 | EditorWorkbenchControllersCoverage | testViewStateFromPositionsUsesFirstPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewStateFromPositionsUsesFirstPosition` |
| 604 | EditorWorkbenchControllersCoverage | testViewStateFromEmptyPositionsUsesFallback | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testViewStateFromEmptyPositionsUsesFallback` |
| 605 | EditorWorkbenchControllersCoverage | testPositionsFromSelectionsReturnsFallbackForEmptyText | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPositionsFromSelectionsReturnsFallbackForEmptyText` |
| 606 | EditorWorkbenchControllersCoverage | testPositionsFromSelectionsResolvesCaretAndRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPositionsFromSelectionsResolvesCaretAndRange` |
| 607 | EditorWorkbenchControllersCoverage | testPositionsFromSelectionsDropsUnresolvableEntries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPositionsFromSelectionsDropsUnresolvableEntries` |
| 608 | EditorWorkbenchControllersCoverage | testPositionsFromSelectionsFallsBackWhenAllUnresolvable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPositionsFromSelectionsFallsBackWhenAllUnresolvable` |
| 609 | EditorWorkbenchControllersCoverage | testPositionsFromSelectionsFallsBackForEmptySelectionList | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPositionsFromSelectionsFallsBackForEmptySelectionList` |
| 610 | EditorWorkbenchControllersCoverage | testPositionsFallbackEndPositionIsNilForCaretSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPositionsFallbackEndPositionIsNilForCaretSelection` |
| 611 | EditorWorkbenchControllersCoverage | testBridgeStateForObservedAndExplicitPositions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateForObservedAndExplicitPositions` |
| 612 | EditorWorkbenchControllersCoverage | testBridgeStateForPrimaryUpdate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateForPrimaryUpdate` |
| 613 | EditorWorkbenchControllersCoverage | testBridgeStateForViewStateCarriesFindReplaceState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateForViewStateCarriesFindReplaceState` |
| 614 | EditorWorkbenchControllersCoverage | testBridgeStateFromRestoreResultSynthesizesCursorPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateFromRestoreResultSynthesizesCursorPosition` |
| 615 | EditorWorkbenchControllersCoverage | testBridgeStateFromRestoreResultKeepsProvidedPositions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateFromRestoreResultKeepsProvidedPositions` |
| 616 | EditorWorkbenchControllersCoverage | testBridgeStateFromSourceEditorStatePreservesExistingOptions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateFromSourceEditorStatePreservesExistingOptions` |
| 617 | EditorWorkbenchControllersCoverage | testBridgeStateFromSourceEditorStateUsesFallbackWhenPositionsMissing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateFromSourceEditorStateUsesFallbackWhenPositionsMissing` |
| 618 | EditorWorkbenchControllersCoverage | testBridgeStateFromCursorPositionsAndPrimaryLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBridgeStateFromCursorPositionsAndPrimaryLine` |
| 619 | EditorWorkbenchControllersCoverage | testInteractionUpdateForSourceEditorBindingWithExplicitViewState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionUpdateForSourceEditorBindingWithExplicitViewState` |
| 620 | EditorWorkbenchControllersCoverage | testInteractionUpdateForSourceEditorBindingFallsBackToCurrentViewState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionUpdateForSourceEditorBindingFallsBackToCurrentViewState` |
| 621 | EditorWorkbenchControllersCoverage | testInteractionUpdateForFindReplaceAndScroll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionUpdateForFindReplaceAndScroll` |
| 622 | EditorWorkbenchControllersCoverage | testInteractionUpdateForCursorAndExplicitCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionUpdateForCursorAndExplicitCursor` |
| 623 | EditorWorkbenchControllersCoverage | testInteractionUpdateForSessionRestore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionUpdateForSessionRestore` |
| 624 | EditorWorkbenchControllersCoverage | testSourceEditorBindingSuppressesViewStateForMultiCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSourceEditorBindingSuppressesViewStateForMultiCursor` |
| 625 | EditorWorkbenchControllersCoverage | testSourceEditorBindingProducesViewStateForSingleCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSourceEditorBindingProducesViewStateForSingleCursor` |
| 626 | EditorWorkbenchControllersCoverage | testFindReplaceStateAppliesOntoSourceEditorState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindReplaceStateAppliesOntoSourceEditorState` |
| 627 | EditorWorkbenchControllersCoverage | testSessionRestoreUsesFallbackPositionsWhenSessionHasNone | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionRestoreUsesFallbackPositionsWhenSessionHasNone` |
| 628 | EditorWorkbenchControllersCoverage | testSessionRestoreUsesSessionPositionsWhenPresent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionRestoreUsesSessionPositionsWhenPresent` |
| 629 | EditorWorkbenchControllersCoverage | testSessionRestoreFallsBackToSessionViewStateWhenNoPositionsAtAll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionRestoreFallsBackToSessionViewStateWhenNoPositionsAtAll` |
| 630 | EditorWorkbenchControllersCoverage | testSessionSnapshotFromViewState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionSnapshotFromViewState` |
| 631 | EditorWorkbenchControllersCoverage | testSessionSnapshotFromBridgeStateUsesDefaultFindReplaceState | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSessionSnapshotFromBridgeStateUsesDefaultFindReplaceState` |
| 632 | EditorWorkbenchControllersCoverage | testSessionSnapshotFromBridgeStateKeepsFindReplaceState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionSnapshotFromBridgeStateKeepsFindReplaceState` |
| 633 | EditorWorkbenchControllersCoverage | testSessionSnapshotConvenienceInitAndApplySnapshot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionSnapshotConvenienceInitAndApplySnapshot` |
| 634 | EditorWorkbenchControllersCoverage | testSessionResetClearsEverything | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionResetClearsEverything` |
| 635 | EditorWorkbenchControllersCoverage | testSessionPanelStateAccessorsMirrorStoredPanelState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSessionPanelStateAccessorsMirrorStoredPanelState` |
| 636 | EditorWorkbenchControllersCoverage | testPanelSessionStateInitFromSession | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPanelSessionStateInitFromSession` |
| 637 | EditorWorkbenchControllersCoverage | testNavigationRequestKernelValueRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNavigationRequestKernelValueRoundTrip` |
| 638 | EditorWorkbenchControllersCoverage | testCursorPositionKernelValueRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorPositionKernelValueRoundTrip` |
| 639 | EditorWorkbenchControllersCoverage | testNavigationControllerResolvesEveryRequestKind | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNavigationControllerResolvesEveryRequestKind` |
| 640 | EditorWorkbenchControllersCoverage | testNavigationControllerCursorPositionsForDiagnostic | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNavigationControllerCursorPositionsForDiagnostic` |
| 641 | EditorWorkbenchControllersCoverage | testResolvedDefinitionTargetWithoutHighlight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvedDefinitionTargetWithoutHighlight` |
| 642 | EditorWorkbenchControllersCoverage | testResolvedDefinitionTargetWithoutContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvedDefinitionTargetWithoutContent` |
| 643 | EditorWorkbenchControllersCoverage | testResolvedDefinitionTargetExpandsWholeLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvedDefinitionTargetExpandsWholeLine` |
| 644 | EditorWorkbenchControllersCoverage | testResolvedDefinitionTargetClampsOutOfRangeLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvedDefinitionTargetClampsOutOfRangeLine` |
| 645 | EditorWorkbenchControllersCoverage | testOpenItemCommandKernelValues | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandKernelValues` |
| 646 | EditorWorkbenchControllersCoverage | testOpenItemCommandReturnsNilForUnparseableCallHierarchyURI | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandReturnsNilForUnparseableCallHierarchyURI` |
| 647 | EditorWorkbenchControllersCoverage | testOpenItemCommandControllerResolvesProblem | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandControllerResolvesProblem` |
| 648 | EditorWorkbenchControllersCoverage | testOpenItemCommandControllerResolvesReference | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandControllerResolvesReference` |
| 649 | EditorWorkbenchControllersCoverage | testOpenItemCommandControllerResolvesWorkspaceSymbol | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandControllerResolvesWorkspaceSymbol` |
| 650 | EditorWorkbenchControllersCoverage | testOpenItemCommandControllerReturnsNilForInvalidWorkspaceSymbolURI | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOpenItemCommandControllerReturnsNilForInvalidWorkspaceSymbolURI` |
| 651 | EditorWorkbenchControllersCoverage | testOpenItemCommandControllerResolvesCallHierarchyItem | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandControllerResolvesCallHierarchyItem` |
| 652 | EditorWorkbenchControllersCoverage | testOpenItemCommandControllerResolvesDocumentSymbol | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenItemCommandControllerResolvesDocumentSymbol` |
| 653 | EditorWorkbenchControllersCoverage | testBreadcrumbContextBridgeUpdate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBreadcrumbContextBridgeUpdate` |
| 654 | EmbeddedEditorDiagnosticsCoordinator | refreshAppliesUnderlineEmphasesAndGutterMarks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `refreshAppliesUnderlineEmphasesAndGutterMarks` |
| 655 | EmbeddedEditorDiagnosticsCoordinator | errorWinsOverWarningOnSharedLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `errorWinsOverWarningOnSharedLine` |
| 656 | EmbeddedEditorDiagnosticsCoordinator | cleanTextClearsEmphasesAndGutterMarks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cleanTextClearsEmphasesAndGutterMarks` |
| 657 | EmbeddedEditorDiagnosticsCoordinator | focusMovesEditorSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `focusMovesEditorSelection` |
| 658 | EmbeddedEditorDiagnosticsCoordinator | focusIgnoresOutOfRangeAndNotFound | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `focusIgnoresOutOfRangeAndNotFound` |
| 659 | EmbeddedEditorDiagnosticsCoordinator | destroyClearsAllMarks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `destroyClearsAllMarks` |
| 660 | EmbeddedEditorDiagnosticsCoordinator | unchangedTextSkipsRescanButReappliesGutterMarks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unchangedTextSkipsRescanButReappliesGutterMarks` |
| 661 | ExtensionResolverCoverage | testResolveReturnsEmptyWhenNoContributorsRegistered | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testResolveReturnsEmptyWhenNoContributorsRegistered` |
| 662 | ExtensionResolverCoverage | testRegisterDeduplicatesContributorsByID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRegisterDeduplicatesContributorsByID` |
| 663 | ExtensionResolverCoverage | testCompletionAggregationDeduplicatesAndSorts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCompletionAggregationDeduplicatesAndSorts` |
| 664 | ExtensionResolverCoverage | testHoverAggregationDeduplicatesTrimsAndSorts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverAggregationDeduplicatesTrimsAndSorts` |
| 665 | ExtensionResolverCoverage | testHoverContentContributorIsIncluded | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHoverContentContributorIsIncluded` |
| 666 | ExtensionResolverCoverage | testCodeActionAggregationDeduplicatesAndSorts | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCodeActionAggregationDeduplicatesAndSorts` |
| 667 | ExtensionResolverCoverage | testResetClearsAllContributors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetClearsAllContributors` |
| 668 | LSPCoordinatorJumpToDefinition | testRequestDefinitionReturnsNilBeforeDocumentOpen | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRequestDefinitionReturnsNilBeforeDocumentOpen` |
| 669 | LSPCoordinatorJumpToDefinition | testRequestDefinitionForwardsURIToServiceLayer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRequestDefinitionForwardsURIToServiceLayer` |
| 670 | LSPCoordinatorJumpToDefinition | testRequestDefinitionWaitsForInFlightOpenTask | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRequestDefinitionWaitsForInFlightOpenTask` |
| 671 | ScrollCoordinatorCoverage | testPreparePersistsScrollOriginImmediately | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreparePersistsScrollOriginImmediately` |
| 672 | ScrollCoordinatorCoverage | testPrepareReturnsEarlyWithoutEnclosingScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareReturnsEarlyWithoutEnclosingScrollView` |
| 673 | ScrollCoordinatorCoverage | testPrepareTwiceReplacesObservers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareTwiceReplacesObservers` |
| 674 | ScrollCoordinatorCoverage | testViewportObservationIsPublishedOnPrepare | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewportObservationIsPublishedOnPrepare` |
| 675 | ScrollCoordinatorCoverage | testViewportObservationResetsForEmptyDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testViewportObservationResetsForEmptyDocument` |
| 676 | ScrollCoordinatorCoverage | testRepeatedScrollEventsDoNotReapplyIdenticalObservation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRepeatedScrollEventsDoNotReapplyIdenticalObservation` |
| 677 | ScrollCoordinatorCoverage | testScrollPersistenceIsDebouncedAndApplied | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollPersistenceIsDebouncedAndApplied` |
| 678 | ScrollCoordinatorCoverage | testScrollPersistenceIgnoresSubToleranceMovement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollPersistenceIgnoresSubToleranceMovement` |
| 679 | ScrollCoordinatorCoverage | testFrameChangeNotificationAlsoTriggersPersistence | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFrameChangeNotificationAlsoTriggersPersistence` |
| 680 | ScrollCoordinatorCoverage | testDestroyStopsObservingAndCancelsPendingPersistence | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDestroyStopsObservingAndCancelsPendingPersistence` |
| 681 | ScrollCoordinatorCoverage | testDestroyIsIdempotent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDestroyIsIdempotent` |
| 682 | ScrollCoordinatorCoverage | testDestroyWithoutPrepareIsSafe | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDestroyWithoutPrepareIsSafe` |
| 683 | SourceEditorAdapterCoverage | testResolvedLanguageUsesDetectedLanguage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvedLanguageUsesDetectedLanguage` |
| 684 | SourceEditorAdapterCoverage | testResolvedLanguageFallsBackWhenUndetected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvedLanguageFallsBackWhenUndetected` |
| 685 | SourceEditorAdapterCoverage | testActiveHighlightProvidersIncludesTreeSitterClient | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersIncludesTreeSitterClient` |
| 686 | SourceEditorAdapterCoverage | testActiveHighlightProvidersInsertsSemanticProviderFirst | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersInsertsSemanticProviderFirst` |
| 687 | SourceEditorAdapterCoverage | testActiveHighlightProvidersAppendsDocumentHighlightProvider | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersAppendsDocumentHighlightProvider` |
| 688 | SourceEditorAdapterCoverage | testActiveHighlightProvidersSkipsNilOptionalProviders | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersSkipsNilOptionalProviders` |
| 689 | SourceEditorAdapterCoverage | testActiveHighlightProvidersAppendsPluginProvidersForDetectedLanguage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersAppendsPluginProvidersForDetectedLanguage` |
| 690 | SourceEditorAdapterCoverage | testActiveHighlightProvidersSkipsPluginProvidersForUnsupportedLanguage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersSkipsPluginProvidersForUnsupportedLanguage` |
| 691 | SourceEditorAdapterCoverage | testActiveHighlightProvidersUsesSwiftLanguageIDWhenUndetected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveHighlightProvidersUsesSwiftLanguageIDWhenUndetected` |
| 692 | SourceEditorAdapterCoverage | testActiveCoordinatorsIsEmptyWhenAllCoordinatorsAreNil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testActiveCoordinatorsIsEmptyWhenAllCoordinatorsAreNil` |
| 693 | SourceEditorAdapterCoverage | testActiveCoordinatorsPreservesDeclaredOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveCoordinatorsPreservesDeclaredOrder` |
| 694 | SourceEditorAdapterCoverage | testActiveCoordinatorsSkipsNilEntries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveCoordinatorsSkipsNilEntries` |
| 695 | SourceEditorAdapterCoverage | testConfigurationUsesMonospacedFallbackFontWhenFontNameIsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationUsesMonospacedFallbackFontWhenFontNameIsNil` |
| 696 | SourceEditorAdapterCoverage | testConfigurationUsesCustomFontWhenFontNameResolves | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationUsesCustomFontWhenFontNameResolves` |
| 697 | SourceEditorAdapterCoverage | testConfigurationFallsBackWhenFontNameIsInvalid | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testConfigurationFallsBackWhenFontNameIsInvalid` |
| 698 | SourceEditorAdapterCoverage | testConfigurationMapsSpacesIndentOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationMapsSpacesIndentOption` |
| 699 | SourceEditorAdapterCoverage | testConfigurationMapsTabIndentOption | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationMapsTabIndentOption` |
| 700 | SourceEditorAdapterCoverage | testConfigurationReflectsEditableAndWrapFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationReflectsEditableAndWrapFlags` |
| 701 | SourceEditorAdapterCoverage | testConfigurationPeripheralsReflectStateFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationPeripheralsReflectStateFlags` |
| 702 | SourceEditorAdapterCoverage | testConfigurationForwardsCompletionTriggerCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConfigurationForwardsCompletionTriggerCharacters` |
| 703 | SourceEditorAdapterCoverage | testConfigurationUsesFixedAppearanceAndLayoutConstants | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testConfigurationUsesFixedAppearanceAndLayoutConstants` |
| 704 | SourceEditorAdapterCoverage | testVisibleSurfaceHighlightsReturnsEmptyWithoutTextView | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleSurfaceHighlightsReturnsEmptyWithoutTextView` |
| 705 | SourceEditorAdapterCoverage | testVisibleSurfaceHighlightsReturnsEmptyWithoutLineTable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleSurfaceHighlightsReturnsEmptyWithoutLineTable` |
| 706 | SourceEditorAdapterCoverage | testVisibleSurfaceHighlightsMatchesStateRendering | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleSurfaceHighlightsMatchesStateRendering` |
| 707 | SourceEditorAdapterCoverage | testVisibleGutterDecorationsReturnsEmptyWithoutTextView | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleGutterDecorationsReturnsEmptyWithoutTextView` |
| 708 | SourceEditorAdapterCoverage | testVisibleGutterDecorationsReturnsEmptyWithoutLineTable | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleGutterDecorationsReturnsEmptyWithoutLineTable` |
| 709 | SourceEditorAdapterCoverage | testVisibleGutterDecorationsMatchesStateRendering | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleGutterDecorationsMatchesStateRendering` |
| 710 | SourceEditorAdapterCoverage | testVisibleGutterDecorationsIsEmptyWhenGutterHidden | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleGutterDecorationsIsEmptyWhenGutterHidden` |
| 711 | TextViewBridgeCoverage | testLSPPositionForPlainText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLSPPositionForPlainText` |
| 712 | TextViewBridgeCoverage | testLSPPositionCountsNewlines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLSPPositionCountsNewlines` |
| 713 | TextViewBridgeCoverage | testLSPPositionRejectsOutOfBoundsOffsets | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLSPPositionRejectsOutOfBoundsOffsets` |
| 714 | TextViewBridgeCoverage | testLSPRangeForValidRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLSPRangeForValidRange` |
| 715 | TextViewBridgeCoverage | testLSPRangeRejectsOutOfBoundsRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLSPRangeRejectsOutOfBoundsRanges` |
| 716 | TextViewBridgeCoverage | testLSPRangeRejectsOverflowingLength | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLSPRangeRejectsOverflowingLength` |
| 717 | TextViewBridgeCoverage | testLSPRangeAcceptsEmptyRangeAtEnd | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLSPRangeAcceptsEmptyRangeAtEnd` |
| 718 | TextViewBridgeCoverage | testLastCharacterBeforeLocation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLastCharacterBeforeLocation` |
| 719 | TextViewBridgeCoverage | testLastCharacterHandlesComposedCharacterSequences | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLastCharacterHandlesComposedCharacterSequences` |
| 720 | TextViewBridgeCoverage | testLastCharacterRejectsInvalidLocations | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLastCharacterRejectsInvalidLocations` |
| 721 | TextViewBridgeCoverage | testBeginAndConsumeNativeReplacement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBeginAndConsumeNativeReplacement` |
| 722 | TextViewBridgeCoverage | testBeginNativeReplacementRejectsInvalidRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBeginNativeReplacementRejectsInvalidRange` |
| 723 | TextViewBridgeCoverage | testConsumeNativeReplacementWithoutPendingEdit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConsumeNativeReplacementWithoutPendingEdit` |
| 724 | TextViewBridgeCoverage | testAttachFocusesTextViewAndRegistersObserver | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachFocusesTextViewAndRegistersObserver` |
| 725 | TextViewBridgeCoverage | testAttachReplacesExistingObserver | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachReplacesExistingObserver` |
| 726 | TextViewBridgeCoverage | testAttachToleratesNilState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachToleratesNilState` |
| 727 | TextViewBridgeCoverage | testDetachClearsPendingNativeEditAndSuppression | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetachClearsPendingNativeEditAndSuppression` |
| 728 | TextViewBridgeCoverage | testTeardownNilsOutReferences | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTeardownNilsOutReferences` |
| 729 | TextViewBridgeCoverage | testEndEditingNotificationDoesNotAutoSaveWhenModeIsOff | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEndEditingNotificationDoesNotAutoSaveWhenModeIsOff` |
| 730 | TextViewBridgeCoverage | testSyncSelectionsAppliesViewSelectionToState | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncSelectionsAppliesViewSelectionToState` |
| 731 | TextViewBridgeCoverage | testSyncSelectionsWithMultipleViewSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSyncSelectionsWithMultipleViewSelections` |
| 732 | TextViewBridgeCoverage | testInteractionContextUsesViewSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionContextUsesViewSelection` |
| 733 | TextViewBridgeCoverage | testInteractionContextWithoutTypedCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInteractionContextWithoutTypedCharacter` |
| 734 | TextViewBridgeCoverage | testLastTypedCharacterReadsCharacterBeforeCaret | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLastTypedCharacterReadsCharacterBeforeCaret` |
| 735 | TextViewBridgeCoverage | testLastTypedCharacterAtDocumentStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLastTypedCharacterAtDocumentStart` |

> 说明：全部 **735 条场景**已在本包 `swift test` 中实跑通过：717 个 XCTest 用例（其中 3 个因环境前置条件 `XCTSkip` 跳过）+ 18 个 swift-testing 用例，0 失败。
> 用例名与描述取自 `Tests/` 下的真实 `func testXxx()` / `@Test` 声明，改动测试时须同步本表。
> `Tests/EditorServiceTests/JumpToDefinitionTestSupport.swift` 为支撑文件（只含夹具与桩实现，无测试用例），不计入测试文件数。

## 覆盖率统计

- P0: 已覆盖 45 / 45
- P1: 已覆盖 623 / 623
- P2: 已覆盖 67 / 67
- **合计: 735 / 735**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（45 条）
- **P1**: 其余功能性用例（623 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（67 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 735 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiPluginCodeEditorHost
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
