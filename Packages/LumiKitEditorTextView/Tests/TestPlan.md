# TestPlan — KitEditorTextView

## 包概述

KitEditorTextView 面向代码文档的高性能文本视图（源自 CodeEditApp 的 [EditorCodeEditTextView](https://github.com/CodeEditApp/EditorCodeEditTextView)）。提供自研 `TextView`（`NSView`），用于替代部分场景下的 `NSTextView`，支持快速布局与大文档编辑。

平台: macOS 14+, iOS 17+
测试文件: 23 个，用例总数: 554

核心组件（源码目录）:
- `Cursors/`
- `EditorTextViewObjC/`
- `EmphasisManager/`
- `Extensions/`
- `InvisibleCharacters/`
- `MarkedTextManager/`
- `Support/`
- `TextLayoutManager/`
- `TextLine/`
- `TextLineStorage/`
- `TextSelectionManager/`
- `TextView/`
- `Utils/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `CodeEditTextView`
- `TextView`
- `TextViewDelegate`
- `CursorSelectionMode`
- `CursorTimer`
- `CursorView`
- `Emphasis`
- `EmphasisManager`
- `EmphasisStyle`
- `InvisibleCharacterStyle`
- `InvisibleCharactersDelegate`
- `MarkedRanges`
- `MarkedTextManager`
- `EditorTextViewLocalization`
- `LineEnding`
- `LineBreakStrategy`
- `TextLayoutRangeValidator`
- `TextLayoutManager`
- `TextLayoutManagerDelegate`
- `TextLayoutManagerRenderDelegate`
- `TextLine`
- `TextLineStorage`
- `TextSelectionManager`
- `TextSelectionManagerDelegate`
- `LineFragment`
- `LineFragmentRenderer`
- `LineFragmentView`
- `Typesetter`
- `ViewReuseQueue`
- `TextAttachment`
- `AnyTextAttachment`
- `TextAttachmentManager`
- `TextAttachmentManagerDelegate`
- `TextAttachmentAction`
- `DraggingTextRenderer`
- `KillRing`
- `CEUndoManager`
- `MultiStorageDelegate`
- `HorizontalEdgeInsets`
- `TextViewDragSelectionRange`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **EditorTextViewCore**（13 条）：由 `testNSRangeIsEmptyReflectsLength`、`testNSRangeTranslateMovesLocationOnly`、`testEmphasisStyleEqualityIncludesAssociatedValues` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewKillRing**（4 条）：由 `test_killRingYank`、`test_killRingYankAndSelect`、`test_textViewYank` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewLineEnding**（9 条）：由 `test_lineEndingCreateUnix`、`test_lineEndingCreateCRLF`、`test_lineEndingCreateMacOS` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewLineStorage**（6 条）：由 `test_insert`、`test_update`、`test_delete` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewMarkedText**（10 条）：由 `test_markedTextSingleChar`、`test_markedTextSingleCharInStrings`、`test_markedTextReplaceSelection` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewMenuLocalization**（1 条）：由 `loadsSimplifiedChineseCutCopyPaste` 用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewPureExtension**（6 条）：由 `testBoundingRect`、`testApproximateEqual`、`testGrayscale` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewSelectionManipulation**（14 条）：由 `test_updateSelectionLeft`、`test_updateSelectionRight`、`test_updateSelectionLeftWord` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewSelectionUpdate**（7 条）：由 `testPureInsertionBeforeCursorShiftsSelectionByInsertedLength`、`testPureDeletionBeforeCursorShiftsSelectionByDeletedLength`、`testAsymmetricReplacementBeforeCursorShiftsByLengthDelta` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EditorTextViewTextView**（4 条）：由 `delegateChangesText`、`sharedTextStorage`、`customUndoManagerReceivesEvents` 等用例锁定；改动该模块时优先跑对应测试文件。
- **EmphasisManagerCoverage**（21 条）：由 `testAddSingleEmphasisStoresEmphasis`、`testAddMultipleEmphasesAppendsToSameGroup`、`testGroupsAreIndependent` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LargeFilePerformance**（6 条）：由 `testNSTextStorageInitialization`、`testTextViewCompleteInitialization`、`testVeryLargeFilePerformance` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LineFragmentRendererCoverage**（24 条）：由 `testDrawTextFragmentWithoutDelegate`、`testDrawWithoutTextStorage`、`testDrawWithEmptyTriggerCharacters` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MiscCoverage**（61 条）：由 `testCGPathFallbackWithAllElementTypes`、`testCGPathFallbackForEmptyPath`、`testCGPathFallbackForRectPath` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextLayoutManagerCoverage**（46 条）：由 `testEstimatedHeightAndWidthArePositive`、`testEstimatedHeightForEmptyDocumentUsesLineHeight`、`testEstimateLineHeightIsCachedAndStable` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextLineStorageCoverage**（32 条）：由 `testBuildCreatesBalancedTree`、`testBuildWithEmptyArray`、`testBuildWithSingleItem` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextSelectionManagerCoverage**（43 条）：由 `testSetSelectedRangeReplacesSelections`、`testSetSelectedRangePostsNotification`、`testSetSelectedRangesDeduplicatesSortsAndFilters` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewAccessibilityCoverage**（31 条）：由 `testIsAccessibilityElementAndEnabled`、`testIsAccessibilityFocusedFollowsFirstResponderFlag`、`testSetAccessibilityFocusedWithoutWindowDoesNotCrash` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewDragCoverage**（25 条）：由 `testSetUpDragGestureAddsRecognizer`、`testSetUpDragGestureRespectsSelectability`、`testDraggingSessionSourceOperationMask` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewEditingCoverage**（88 条）：由 `testMoveLeftAndRight`、`testMoveLeftAndModifySelection`、`testMoveRightAndModifySelection` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewMouseCoverage**（41 条）：由 `testSingleClickSetsCursor`、`testSingleClickWithControlShiftAddsCursor`、`testSingleClickWithShiftExtendsSelection` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewPropertiesCoverage**（52 条）：由 `testStringGetAndSet`、`testTypingAttributesRoundTrip`、`testDefaultTypingAttributes` 等用例锁定；改动该模块时优先跑对应测试文件。
- **TextViewScrollCoverage**（10 条）：由 `testScrollSelectionToVisibleScrollsToCursor`、`testScrollSelectionToVisibleWithNonEmptySelection`、`testScrollSelectionToVisibleWithoutSelection` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | EditorTextViewCore | testNSRangeIsEmptyReflectsLength | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testNSRangeIsEmptyReflectsLength` |
| 2 | EditorTextViewCore | testNSRangeTranslateMovesLocationOnly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSRangeTranslateMovesLocationOnly` |
| 3 | EditorTextViewCore | testEmphasisStyleEqualityIncludesAssociatedValues | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasisStyleEqualityIncludesAssociatedValues` |
| 4 | EditorTextViewCore | testEmphasisStyleShapeRadiusMatchesStyle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasisStyleShapeRadiusMatchesStyle` |
| 5 | EditorTextViewCore | testSmoothPathSkipsConsecutiveDuplicatePoints | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathSkipsConsecutiveDuplicatePoints` |
| 6 | EditorTextViewCore | testDragSelectionRangeBuildsCharacterRangeBetweenOffsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDragSelectionRangeBuildsCharacterRangeBetweenOffsets` |
| 7 | EditorTextViewCore | testLineEndingDetectsCarriageReturnLineFeedBeforeLineFeed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineEndingDetectsCarriageReturnLineFeedBeforeLineFeed` |
| 8 | EditorTextViewCore | testDragSelectionRangeRejectsNegativeOffsets | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDragSelectionRangeRejectsNegativeOffsets` |
| 9 | EditorTextViewCore | testDragSelectionRangeEnclosesWordOrLineRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDragSelectionRangeEnclosesWordOrLineRanges` |
| 10 | EditorTextViewCore | testDragSelectionRangeRejectsOverflowingRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDragSelectionRangeRejectsOverflowingRanges` |
| 11 | EditorTextViewCore | testTextLayoutRangeValidatorClampsOverflowingDocumentRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextLayoutRangeValidatorClampsOverflowingDocumentRanges` |
| 12 | EditorTextViewCore | testTextLayoutRangeValidatorRejectsInvalidRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextLayoutRangeValidatorRejectsInvalidRanges` |
| 13 | EditorTextViewCore | testTextLayoutRangeValidatorKeepsValidEmptyRangesWhenAllowed | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testTextLayoutRangeValidatorKeepsValidEmptyRangesWhenAllowed` |
| 14 | EditorTextViewKillRing | test_killRingYank | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_killRingYank` |
| 15 | EditorTextViewKillRing | test_killRingYankAndSelect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_killRingYankAndSelect` |
| 16 | EditorTextViewKillRing | test_textViewYank | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_textViewYank` |
| 17 | EditorTextViewKillRing | test_textViewYankMultipleCursors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_textViewYankMultipleCursors` |
| 18 | EditorTextViewLineEnding | test_lineEndingCreateUnix | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_lineEndingCreateUnix` |
| 19 | EditorTextViewLineEnding | test_lineEndingCreateCRLF | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_lineEndingCreateCRLF` |
| 20 | EditorTextViewLineEnding | test_lineEndingCreateMacOS | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_lineEndingCreateMacOS` |
| 21 | EditorTextViewLineEnding | test_lineEndingRejectsTextWithoutLineEnding | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `test_lineEndingRejectsTextWithoutLineEnding` |
| 22 | EditorTextViewLineEnding | test_detectLineEndingDefault | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `test_detectLineEndingDefault` |
| 23 | EditorTextViewLineEnding | test_detectLineEndingUnix | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_detectLineEndingUnix` |
| 24 | EditorTextViewLineEnding | test_detectLineEndingCRLF | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_detectLineEndingCRLF` |
| 25 | EditorTextViewLineEnding | test_detectLineEndingMacOS | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_detectLineEndingMacOS` |
| 26 | EditorTextViewLineEnding | test_detectLineEndingTieBreaksToLineFeed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_detectLineEndingTieBreaksToLineFeed` |
| 27 | EditorTextViewLineStorage | test_insert | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_insert` |
| 28 | EditorTextViewLineStorage | test_update | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_update` |
| 29 | EditorTextViewLineStorage | test_delete | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_delete` |
| 30 | EditorTextViewLineStorage | test_getLineQueries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_getLineQueries` |
| 31 | EditorTextViewLineStorage | test_buildFromTextStorageSplitsLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_buildFromTextStorageSplitsLines` |
| 32 | EditorTextViewLineStorage | test_transplantWithExistingLeftNodes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_transplantWithExistingLeftNodes` |
| 33 | EditorTextViewMarkedText | test_markedTextSingleChar | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextSingleChar` |
| 34 | EditorTextViewMarkedText | test_markedTextSingleCharInStrings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextSingleCharInStrings` |
| 35 | EditorTextViewMarkedText | test_markedTextReplaceSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextReplaceSelection` |
| 36 | EditorTextViewMarkedText | test_markedTextMultipleSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextMultipleSelection` |
| 37 | EditorTextViewMarkedText | test_markedTextMultipleSelectionReplaceSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextMultipleSelectionReplaceSelection` |
| 38 | EditorTextViewMarkedText | test_markedTextMultipleSelectionMultipleChar | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextMultipleSelectionMultipleChar` |
| 39 | EditorTextViewMarkedText | test_cancelMarkedText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_cancelMarkedText` |
| 40 | EditorTextViewMarkedText | test_cancelMarkedTextMultipleCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_cancelMarkedTextMultipleCursor` |
| 41 | EditorTextViewMarkedText | test_markedTextManagerUpdateForNewSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextManagerUpdateForNewSelections` |
| 42 | EditorTextViewMarkedText | test_markedTextManagerMarkedRangesInLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_markedTextManagerMarkedRangesInLine` |
| 43 | EditorTextViewMenuLocalization | loads simplified Chinese cut copy paste strings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `loadsSimplifiedChineseCutCopyPaste` |
| 44 | EditorTextViewPureExtension | testBoundingRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBoundingRect` |
| 45 | EditorTextViewPureExtension | testApproximateEqual | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApproximateEqual` |
| 46 | EditorTextViewPureExtension | testGrayscale | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGrayscale` |
| 47 | EditorTextViewPureExtension | testNSColorHexInit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSColorHexInit` |
| 48 | EditorTextViewPureExtension | testPixelAligned | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPixelAligned` |
| 49 | EditorTextViewPureExtension | testEmphasisDefaults | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmphasisDefaults` |
| 50 | EditorTextViewSelectionManipulation | test_updateSelectionLeft | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionLeft` |
| 51 | EditorTextViewSelectionManipulation | test_updateSelectionRight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionRight` |
| 52 | EditorTextViewSelectionManipulation | test_updateSelectionLeftWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionLeftWord` |
| 53 | EditorTextViewSelectionManipulation | test_updateSelectionRightWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionRightWord` |
| 54 | EditorTextViewSelectionManipulation | test_updateSelectionLeftLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionLeftLine` |
| 55 | EditorTextViewSelectionManipulation | test_updateSelectionRightLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionRightLine` |
| 56 | EditorTextViewSelectionManipulation | test_updateSelectionUpDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionUpDocument` |
| 57 | EditorTextViewSelectionManipulation | test_updateSelectionDownDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_updateSelectionDownDocument` |
| 58 | EditorTextViewSelectionManipulation | test_selectionEndOfDocumentHasXPos | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_selectionEndOfDocumentHasXPos` |
| 59 | EditorTextViewSelectionManipulation | test_moveSelectionsCharacterForwardAndBackward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_moveSelectionsCharacterForwardAndBackward` |
| 60 | EditorTextViewSelectionManipulation | test_moveSelectionsCollapsesSelectionInDirection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_moveSelectionsCollapsesSelectionInDirection` |
| 61 | EditorTextViewSelectionManipulation | test_moveSelectionsToDocumentBoundaries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_moveSelectionsToDocumentBoundaries` |
| 62 | EditorTextViewSelectionManipulation | test_moveSelectionsByWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_moveSelectionsByWord` |
| 63 | EditorTextViewSelectionManipulation | test_moveSelectionsByLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test_moveSelectionsByLine` |
| 64 | EditorTextViewSelectionUpdate | testPureInsertionBeforeCursorShiftsSelectionByInsertedLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPureInsertionBeforeCursorShiftsSelectionByInsertedLength` |
| 65 | EditorTextViewSelectionUpdate | testPureDeletionBeforeCursorShiftsSelectionByDeletedLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPureDeletionBeforeCursorShiftsSelectionByDeletedLength` |
| 66 | EditorTextViewSelectionUpdate | testAsymmetricReplacementBeforeCursorShiftsByLengthDelta | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAsymmetricReplacementBeforeCursorShiftsByLengthDelta` |
| 67 | EditorTextViewSelectionUpdate | testShrinkingReplacementBeforeCursorShiftsBackwards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShrinkingReplacementBeforeCursorShiftsBackwards` |
| 68 | EditorTextViewSelectionUpdate | testCursorIntersectingReplacedRangeLandsAfterReplacement | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorIntersectingReplacedRangeLandsAfterReplacement` |
| 69 | EditorTextViewSelectionUpdate | testCursorAtRangeMaxIsTreatedAsIntersecting | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorAtRangeMaxIsTreatedAsIntersecting` |
| 70 | EditorTextViewSelectionUpdate | testDuplicateSelectionsAreRemovedAfterEdit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDuplicateSelectionsAreRemovedAfterEdit` |
| 71 | EditorTextViewTextView | delegateChangesText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `delegateChangesText` |
| 72 | EditorTextViewTextView | sharedTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sharedTextStorage` |
| 73 | EditorTextViewTextView | Custom UndoManager class receives events | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `customUndoManagerReceivesEvents` |
| 74 | EditorTextViewTextView | Asymmetric replacement keeps later cursor position correct | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `asymmetricReplacementUpdatesLaterCursors` |
| 75 | EmphasisManagerCoverage | testAddSingleEmphasisStoresEmphasis | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddSingleEmphasisStoresEmphasis` |
| 76 | EmphasisManagerCoverage | testAddMultipleEmphasesAppendsToSameGroup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddMultipleEmphasesAppendsToSameGroup` |
| 77 | EmphasisManagerCoverage | testGroupsAreIndependent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGroupsAreIndependent` |
| 78 | EmphasisManagerCoverage | testReplaceEmphasesSwapsGroupContents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceEmphasesSwapsGroupContents` |
| 79 | EmphasisManagerCoverage | testUpdateEmphasesTransformsExistingContents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateEmphasesTransformsExistingContents` |
| 80 | EmphasisManagerCoverage | testUpdateEmphasesOnUnknownGroupStartsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUpdateEmphasesOnUnknownGroupStartsEmpty` |
| 81 | EmphasisManagerCoverage | testRemoveEmphasesClearsOnlyThatGroup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveEmphasesClearsOnlyThatGroup` |
| 82 | EmphasisManagerCoverage | testRemoveEmphasesForUnknownGroupIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRemoveEmphasesForUnknownGroupIsNoOp` |
| 83 | EmphasisManagerCoverage | testRemoveAllEmphasesClearsEveryGroupAndRestoresSelectionColor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveAllEmphasesClearsEveryGroupAndRestoresSelectionColor` |
| 84 | EmphasisManagerCoverage | testAllStylesCreateLayers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAllStylesCreateLayers` |
| 85 | EmphasisManagerCoverage | testInactiveStandardEmphasisIsStored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInactiveStandardEmphasisIsStored` |
| 86 | EmphasisManagerCoverage | testOutOfBoundsEmphasisStillStored | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOutOfBoundsEmphasisStillStored` |
| 87 | EmphasisManagerCoverage | testEmptyDocumentRangeEmphasisIsStoredWithoutCrash | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEmptyDocumentRangeEmphasisIsStoredWithoutCrash` |
| 88 | EmphasisManagerCoverage | testMultiLineEmphasisSpansFragments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiLineEmphasisSpansFragments` |
| 89 | EmphasisManagerCoverage | testSelectInDocumentUpdatesSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectInDocumentUpdatesSelection` |
| 90 | EmphasisManagerCoverage | testSelectInDocumentWithMultipleRangesSetsAll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectInDocumentWithMultipleRangesSetsAll` |
| 91 | EmphasisManagerCoverage | testEmphasisWithoutSelectInDocumentLeavesSelectionUntouched | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasisWithoutSelectInDocumentLeavesSelectionUntouched` |
| 92 | EmphasisManagerCoverage | testFlashingEmphasisIsRemovedAfterAnimation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFlashingEmphasisIsRemovedAfterAnimation` |
| 93 | EmphasisManagerCoverage | testFlashingEmphasisWithTextLayerIsRemoved | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFlashingEmphasisWithTextLayerIsRemoved` |
| 94 | EmphasisManagerCoverage | testEmphasisLayersAreInsertedIntoTextViewLayer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasisLayersAreInsertedIntoTextViewLayer` |
| 95 | EmphasisManagerCoverage | testInactiveTextColorDependsOnAppearance | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInactiveTextColorDependsOnAppearance` |
| 96 | LargeFilePerformance | testNSTextStorageInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNSTextStorageInitialization` |
| 97 | LargeFilePerformance | testTextViewCompleteInitialization | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewCompleteInitialization` |
| 98 | LargeFilePerformance | testVeryLargeFilePerformance | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVeryLargeFilePerformance` |
| 99 | LargeFilePerformance | test1KLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test1KLines` |
| 100 | LargeFilePerformance | test5KLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test5KLines` |
| 101 | LargeFilePerformance | test10KLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `test10KLines` |
| 102 | LineFragmentRendererCoverage | testDrawTextFragmentWithoutDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawTextFragmentWithoutDelegate` |
| 103 | LineFragmentRendererCoverage | testDrawWithoutTextStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawWithoutTextStorage` |
| 104 | LineFragmentRendererCoverage | testDrawWithEmptyTriggerCharacters | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDrawWithEmptyTriggerCharacters` |
| 105 | LineFragmentRendererCoverage | testDrawReplacementCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawReplacementCharacters` |
| 106 | LineFragmentRendererCoverage | testDrawEmphasizedInvisibles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawEmphasizedInvisibles` |
| 107 | LineFragmentRendererCoverage | testDrawInvisiblesWithNilStyle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawInvisiblesWithNilStyle` |
| 108 | LineFragmentRendererCoverage | testDrawInvisiblesClearsCache | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawInvisiblesClearsCache` |
| 109 | LineFragmentRendererCoverage | testDrawInvisiblesForMultipleMatchingCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawInvisiblesForMultipleMatchingCharacters` |
| 110 | LineFragmentRendererCoverage | testDrawInvisiblesOnSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawInvisiblesOnSecondLine` |
| 111 | LineFragmentRendererCoverage | testDrawZeroWidthInvisibleCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawZeroWidthInvisibleCharacter` |
| 112 | LineFragmentRendererCoverage | testDrawFragmentWithAttachment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawFragmentWithAttachment` |
| 113 | LineFragmentRendererCoverage | testDrawFragmentWithAttachmentAndInvisibles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawFragmentWithAttachmentAndInvisibles` |
| 114 | LineFragmentRendererCoverage | testLineFragmentHeightDifference | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentHeightDifference` |
| 115 | LineFragmentRendererCoverage | testLineFragmentEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentEquality` |
| 116 | LineFragmentRendererCoverage | testLineFragmentFindContentAtOffset | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentFindContentAtOffset` |
| 117 | LineFragmentRendererCoverage | testLineFragmentFindContentAtX | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentFindContentAtX` |
| 118 | LineFragmentRendererCoverage | testLineFragmentXPos | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentXPos` |
| 119 | LineFragmentRendererCoverage | testLineFragmentContentLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentContentLength` |
| 120 | LineFragmentRendererCoverage | testLineFragmentAttachmentContentLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentAttachmentContentLength` |
| 121 | LineFragmentRendererCoverage | testLineFragmentViewDefaults | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLineFragmentViewDefaults` |
| 122 | LineFragmentRendererCoverage | testLineFragmentViewSetLineFragment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentViewSetLineFragment` |
| 123 | LineFragmentRendererCoverage | testLineFragmentViewDrawWithoutFragment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentViewDrawWithoutFragment` |
| 124 | LineFragmentRendererCoverage | testLineFragmentViewDrawWithFragment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentViewDrawWithFragment` |
| 125 | LineFragmentRendererCoverage | testLineFragmentViewPrepareForReuse | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineFragmentViewPrepareForReuse` |
| 126 | MiscCoverage | testCGPathFallbackWithAllElementTypes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCGPathFallbackWithAllElementTypes` |
| 127 | MiscCoverage | testCGPathFallbackForEmptyPath | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCGPathFallbackForEmptyPath` |
| 128 | MiscCoverage | testCGPathFallbackForRectPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCGPathFallbackForRectPath` |
| 129 | MiscCoverage | testSmoothPathOpenPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathOpenPath` |
| 130 | MiscCoverage | testSmoothPathClosedPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathClosedPath` |
| 131 | MiscCoverage | testSmoothPathWithTooFewPoints | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathWithTooFewPoints` |
| 132 | MiscCoverage | testSmoothPathWithDuplicatePoints | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathWithDuplicatePoints` |
| 133 | MiscCoverage | testSmoothPathWithZeroLengthSegment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathWithZeroLengthSegment` |
| 134 | MiscCoverage | testSmoothPathWithDegenerateClosedPath | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSmoothPathWithDegenerateClosedPath` |
| 135 | MiscCoverage | testViewReuseQueueCreatesAndReusesViews | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewReuseQueueCreatesAndReusesViews` |
| 136 | MiscCoverage | testViewReuseQueueEnqueueForUnknownKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewReuseQueueEnqueueForUnknownKey` |
| 137 | MiscCoverage | testViewReuseQueueEnqueueViewsInSet | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewReuseQueueEnqueueViewsInSet` |
| 138 | MiscCoverage | testViewReuseQueueEnqueueViewsNotInSet | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewReuseQueueEnqueueViewsNotInSet` |
| 139 | MiscCoverage | testViewReuseQueueDiscardsWhenQueueIsFull | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewReuseQueueDiscardsWhenQueueIsFull` |
| 140 | MiscCoverage | testCursorTimerResetWithNilDurationHidesCursors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorTimerResetWithNilDurationHidesCursors` |
| 141 | MiscCoverage | testCursorTimerFiresAndToggles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorTimerFiresAndToggles` |
| 142 | MiscCoverage | testCursorTimerStopWithoutTimer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCursorTimerStopWithoutTimer` |
| 143 | MiscCoverage | testSuggestLineBreakCharacterStrategy | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakCharacterStrategy` |
| 144 | MiscCoverage | testSuggestLineBreakCharacterStrategyAtEndOfString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakCharacterStrategyAtEndOfString` |
| 145 | MiscCoverage | testSuggestLineBreakCharacterStrategyWithCRLF | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakCharacterStrategyWithCRLF` |
| 146 | MiscCoverage | testSuggestLineBreakWordStrategy | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakWordStrategy` |
| 147 | MiscCoverage | testSuggestLineBreakWordStrategyAtEndOfString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakWordStrategyAtEndOfString` |
| 148 | MiscCoverage | testSuggestLineBreakWordStrategyWalksBackwards | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakWordStrategyWalksBackwards` |
| 149 | MiscCoverage | testSuggestLineBreakWordStrategyWithCRLF | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSuggestLineBreakWordStrategyWithCRLF` |
| 150 | MiscCoverage | testUndoManagerCountsAndFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUndoManagerCountsAndFlags` |
| 151 | MiscCoverage | testUndoManagerRegisterUndoIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUndoManagerRegisterUndoIsNoOp` |
| 152 | MiscCoverage | testUndoManagerWithoutTextViewIgnoresUndo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUndoManagerWithoutTextViewIgnoresUndo` |
| 153 | MiscCoverage | testUndoManagerRegistersMutationsFromTextView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUndoManagerRegistersMutationsFromTextView` |
| 154 | MiscCoverage | testUndoManagerGroupingAndDisable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUndoManagerGroupingAndDisable` |
| 155 | MiscCoverage | testUndoManagerBreaksGroupBetweenInsertAndDelete | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUndoManagerBreaksGroupBetweenInsertAndDelete` |
| 156 | MiscCoverage | testRenderDelegateDefaultImplementations | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRenderDelegateDefaultImplementations` |
| 157 | MiscCoverage | testRenderDelegateDefaultCharacterXPosition | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRenderDelegateDefaultCharacterXPosition` |
| 158 | MiscCoverage | testTypesetterWithMarkedRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTypesetterWithMarkedRanges` |
| 159 | MiscCoverage | testTypesetterWithEmptyString | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testTypesetterWithEmptyString` |
| 160 | MiscCoverage | testTypesetterWithTinyWidthPopsFragments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTypesetterWithTinyWidthPopsFragments` |
| 161 | MiscCoverage | testAttachmentManagerRemoveMissingAttachment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerRemoveMissingAttachment` |
| 162 | MiscCoverage | testAttachmentManagerAddRemoveAndDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerAddRemoveAndDelegate` |
| 163 | MiscCoverage | testAttachmentManagerGetAttachmentsStartingIn | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerGetAttachmentsStartingIn` |
| 164 | MiscCoverage | testAttachmentManagerGetAttachmentsOverlapping | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerGetAttachmentsOverlapping` |
| 165 | MiscCoverage | testAttachmentManagerTextUpdated | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerTextUpdated` |
| 166 | MiscCoverage | testAttachmentManagerSelectionListenerReplacesObserver | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerSelectionListenerReplacesObserver` |
| 167 | MiscCoverage | testAttachmentManagerIgnoresUnrelatedNotification | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttachmentManagerIgnoresUnrelatedNotification` |
| 168 | MiscCoverage | testTextViewDrawsSelectionsAndEmphasis | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewDrawsSelectionsAndEmphasis` |
| 169 | MiscCoverage | testTextViewDrawsWithoutSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextViewDrawsWithoutSelection` |
| 170 | MiscCoverage | testUpdatedViewportLaysOutLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdatedViewportLaysOutLines` |
| 171 | MiscCoverage | testUpdatedViewportAfterFrameChange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testUpdatedViewportAfterFrameChange` |
| 172 | MiscCoverage | testScrollListenersTriggerUpdatedViewport | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollListenersTriggerUpdatedViewport` |
| 173 | MiscCoverage | testKeyWindowSelectors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testKeyWindowSelectors` |
| 174 | MiscCoverage | testResignFirstResponderWhenEditableTurnsOff | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResignFirstResponderWhenEditableTurnsOff` |
| 175 | MiscCoverage | testMarkedTextAttributesGetter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMarkedTextAttributesGetter` |
| 176 | MiscCoverage | testUseSystemCursorRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUseSystemCursorRoundTrip` |
| 177 | MiscCoverage | testFindOffsetAtPointOutsideFragment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindOffsetAtPointOutsideFragment` |
| 178 | MiscCoverage | testRectForOffsetOnEmptyLineStorage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRectForOffsetOnEmptyLineStorage` |
| 179 | MiscCoverage | testDetermineVisiblePositionWithSpanningAttachment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetermineVisiblePositionWithSpanningAttachment` |
| 180 | MiscCoverage | testDetermineVisiblePositionWithAttachmentEndingAtLineEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetermineVisiblePositionWithAttachmentEndingAtLineEnd` |
| 181 | MiscCoverage | testVisibleLinesIteratorOnEmptyLayoutManager | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testVisibleLinesIteratorOnEmptyLayoutManager` |
| 182 | MiscCoverage | testGetFillRectsWithNoVisibleRangeIntersection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetFillRectsWithNoVisibleRangeIntersection` |
| 183 | MiscCoverage | testGetFillRectsWithWrappingLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetFillRectsWithWrappingLines` |
| 184 | MiscCoverage | testInsertTextConvertsCarriageReturnForCRLFDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextConvertsCarriageReturnForCRLFDocument` |
| 185 | MiscCoverage | testFirstRectForCharacterRangeAdjustsActualRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFirstRectForCharacterRangeAdjustsActualRange` |
| 186 | MiscCoverage | testDraggingTextRendererDrawsRangeOutsideFragments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererDrawsRangeOutsideFragments` |
| 187 | TextLayoutManagerCoverage | testEstimatedHeightAndWidthArePositive | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEstimatedHeightAndWidthArePositive` |
| 188 | TextLayoutManagerCoverage | testEstimatedHeightForEmptyDocumentUsesLineHeight | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEstimatedHeightForEmptyDocumentUsesLineHeight` |
| 189 | TextLayoutManagerCoverage | testEstimateLineHeightIsCachedAndStable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEstimateLineHeightIsCachedAndStable` |
| 190 | TextLayoutManagerCoverage | testEstimateLineHeightUsesRenderDelegateWhenAvailable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEstimateLineHeightUsesRenderDelegateWhenAvailable` |
| 191 | TextLayoutManagerCoverage | testTextLineForPosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextLineForPosition` |
| 192 | TextLayoutManagerCoverage | testTextLineForOffsetAtDocumentEndReturnsLastLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextLineForOffsetAtDocumentEndReturnsLastLine` |
| 193 | TextLayoutManagerCoverage | testTextLineForOffsetOutOfBoundsReturnsNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextLineForOffsetOutOfBoundsReturnsNil` |
| 194 | TextLayoutManagerCoverage | testTextLineForIndexOutOfBoundsReturnsNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testTextLineForIndexOutOfBoundsReturnsNil` |
| 195 | TextLayoutManagerCoverage | testTextLineForOffsetInsideLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextLineForOffsetInsideLine` |
| 196 | TextLayoutManagerCoverage | testTextOffsetAtPointBeyondDocumentReturnsLength | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextOffsetAtPointBeyondDocumentReturnsLength` |
| 197 | TextLayoutManagerCoverage | testTextOffsetAtPointAtLineStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextOffsetAtPointAtLineStart` |
| 198 | TextLayoutManagerCoverage | testTextOffsetAtPointPastEndOfFragment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextOffsetAtPointPastEndOfFragment` |
| 199 | TextLayoutManagerCoverage | testTextOffsetAtPointInMiddleOfLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextOffsetAtPointInMiddleOfLine` |
| 200 | TextLayoutManagerCoverage | testTextOffsetAtPointOnEmptyLine | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testTextOffsetAtPointOnEmptyLine` |
| 201 | TextLayoutManagerCoverage | testTextOffsetAtPointOnWrappedFragmentBoundaries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextOffsetAtPointOnWrappedFragmentBoundaries` |
| 202 | TextLayoutManagerCoverage | testTextOffsetAtPointWithAttachment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextOffsetAtPointWithAttachment` |
| 203 | TextLayoutManagerCoverage | testRectForOffsetWithinDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRectForOffsetWithinDocument` |
| 204 | TextLayoutManagerCoverage | testRectForOffsetAtDocumentEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRectForOffsetAtDocumentEnd` |
| 205 | TextLayoutManagerCoverage | testRectForOffsetOnEmptyDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRectForOffsetOnEmptyDocument` |
| 206 | TextLayoutManagerCoverage | testRectForOffsetForComposedCharacterSequence | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRectForOffsetForComposedCharacterSequence` |
| 207 | TextLayoutManagerCoverage | testRectForOffsetOnEmptyTrailingLine | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRectForOffsetOnEmptyTrailingLine` |
| 208 | TextLayoutManagerCoverage | testRectsForRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRectsForRange` |
| 209 | TextLayoutManagerCoverage | testRectsForInvalidRangeReturnsEmpty | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRectsForInvalidRangeReturnsEmpty` |
| 210 | TextLayoutManagerCoverage | testRectsForRangeSpanningLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRectsForRangeSpanningLines` |
| 211 | TextLayoutManagerCoverage | testRectsForRangeStartingOnSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRectsForRangeStartingOnSecondLine` |
| 212 | TextLayoutManagerCoverage | testRoundedPathForValidRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRoundedPathForValidRange` |
| 213 | TextLayoutManagerCoverage | testRoundedPathForInvalidRangeReturnsNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRoundedPathForInvalidRangeReturnsNil` |
| 214 | TextLayoutManagerCoverage | testRoundedPathForEmptyRangeUsesEndOffsetRect | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRoundedPathForEmptyRangeUsesEndOffsetRect` |
| 215 | TextLayoutManagerCoverage | testRoundedPathForMultiLineRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRoundedPathForMultiLineRange` |
| 216 | TextLayoutManagerCoverage | testCharacterXPositionAndRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCharacterXPositionAndRect` |
| 217 | TextLayoutManagerCoverage | testCharacterXPositionUsesRenderDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCharacterXPositionUsesRenderDelegate` |
| 218 | TextLayoutManagerCoverage | testContentRunForTextAndAttachment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContentRunForTextAndAttachment` |
| 219 | TextLayoutManagerCoverage | testVisibleLinesIteratorCoversWholeDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleLinesIteratorCoversWholeDocument` |
| 220 | TextLayoutManagerCoverage | testVisibleLinesIteratorWithNoDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleLinesIteratorWithNoDelegate` |
| 221 | TextLayoutManagerCoverage | testLinesStartingAtIterator | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinesStartingAtIterator` |
| 222 | TextLayoutManagerCoverage | testLinesInRangeIterator | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinesInRangeIterator` |
| 223 | TextLayoutManagerCoverage | testDetermineVisiblePositionWithoutAttachments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetermineVisiblePositionWithoutAttachments` |
| 224 | TextLayoutManagerCoverage | testDetermineVisiblePositionMergesAttachmentSpannedLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetermineVisiblePositionMergesAttachmentSpannedLines` |
| 225 | TextLayoutManagerCoverage | testInvalidateLayoutForRectAndRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateLayoutForRectAndRange` |
| 226 | TextLayoutManagerCoverage | testInvalidateLayoutForRangeAtEndOfDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidateLayoutForRangeAtEndOfDocument` |
| 227 | TextLayoutManagerCoverage | testLayoutLinesWithoutRectUsesDelegateVisibleRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLayoutLinesWithoutRectUsesDelegateVisibleRect` |
| 228 | TextLayoutManagerCoverage | testLayoutLinesWhileInTransactionReturnsEmpty | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLayoutLinesWhileInTransactionReturnsEmpty` |
| 229 | TextLayoutManagerCoverage | testResetRebuildsLineStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetRebuildsLineStorage` |
| 230 | TextLayoutManagerCoverage | testEdgeInsetsAndWrappingProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEdgeInsetsAndWrappingProperties` |
| 231 | TextLayoutManagerCoverage | testInvisibleCharacterDelegateIsForwardedToRenderer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInvisibleCharacterDelegateIsForwardedToRenderer` |
| 232 | TextLayoutManagerCoverage | testRenderDelegateAssignmentRebuildsLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRenderDelegateAssignmentRebuildsLines` |
| 233 | TextLineStorageCoverage | testBuildCreatesBalancedTree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildCreatesBalancedTree` |
| 234 | TextLineStorageCoverage | testBuildWithEmptyArray | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBuildWithEmptyArray` |
| 235 | TextLineStorageCoverage | testBuildWithSingleItem | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildWithSingleItem` |
| 236 | TextLineStorageCoverage | testRemoveAll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveAll` |
| 237 | TextLineStorageCoverage | testDeleteLastRemainingLineRemovesAll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteLastRemainingLineRemovesAll` |
| 238 | TextLineStorageCoverage | testInsertIntoEmptyStorage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInsertIntoEmptyStorage` |
| 239 | TextLineStorageCoverage | testInsertAtStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertAtStart` |
| 240 | TextLineStorageCoverage | testInsertAtEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertAtEnd` |
| 241 | TextLineStorageCoverage | testInsertInMiddle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertInMiddle` |
| 242 | TextLineStorageCoverage | testSequentialInsertsAtEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSequentialInsertsAtEnd` |
| 243 | TextLineStorageCoverage | testSequentialInsertsAtStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSequentialInsertsAtStart` |
| 244 | TextLineStorageCoverage | testUpdateLineLengthAndHeight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateLineLengthAndHeight` |
| 245 | TextLineStorageCoverage | testUpdateAtEndOfDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateAtEndOfDocument` |
| 246 | TextLineStorageCoverage | testGetLineAtOffsetTraversesWholeTree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetLineAtOffsetTraversesWholeTree` |
| 247 | TextLineStorageCoverage | testGetLineAtIndexTraversesWholeTree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetLineAtIndexTraversesWholeTree` |
| 248 | TextLineStorageCoverage | testGetLineAtPositionTraversesWholeTree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetLineAtPositionTraversesWholeTree` |
| 249 | TextLineStorageCoverage | testGetLineAtPositionOnEmptyStorage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testGetLineAtPositionOnEmptyStorage` |
| 250 | TextLineStorageCoverage | testSequenceIteratorVisitsEveryLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSequenceIteratorVisitsEveryLine` |
| 251 | TextLineStorageCoverage | testSequenceIteratorOnEmptyStorage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSequenceIteratorOnEmptyStorage` |
| 252 | TextLineStorageCoverage | testLinesStartingAtIterator | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinesStartingAtIterator` |
| 253 | TextLineStorageCoverage | testLinesStartingAtIteratorBeyondEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinesStartingAtIteratorBeyondEnd` |
| 254 | TextLineStorageCoverage | testLinesInRangeIterator | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinesInRangeIterator` |
| 255 | TextLineStorageCoverage | testLinesInRangeIteratorWithNegativeOffset | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLinesInRangeIteratorWithNegativeOffset` |
| 256 | TextLineStorageCoverage | testNodeSiblingMinimumMaximumAndSuccessor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNodeSiblingMinimumMaximumAndSuccessor` |
| 257 | TextLineStorageCoverage | testNodeSiblingForRootAndChildren | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNodeSiblingForRootAndChildren` |
| 258 | TextLineStorageCoverage | testIsLeftAndRightChild | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsLeftAndRightChild` |
| 259 | TextLineStorageCoverage | testNodeSubtreeMetadataZeroAndAddition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNodeSubtreeMetadataZeroAndAddition` |
| 260 | TextLineStorageCoverage | testTextLinePositionFromNodePosition | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextLinePositionFromNodePosition` |
| 261 | TextLineStorageCoverage | testRandomizedInsertAndDeleteKeepsTreeValid | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRandomizedInsertAndDeleteKeepsTreeValid` |
| 262 | TextLineStorageCoverage | testRandomizedDeleteFromBuiltTree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRandomizedDeleteFromBuiltTree` |
| 263 | TextLineStorageCoverage | testRandomizedInsertAndUpdate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRandomizedInsertAndUpdate` |
| 264 | TextLineStorageCoverage | testRandomizedLookupsOnLargeTree | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRandomizedLookupsOnLargeTree` |
| 265 | TextSelectionManagerCoverage | testSetSelectedRangeReplacesSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetSelectedRangeReplacesSelections` |
| 266 | TextSelectionManagerCoverage | testSetSelectedRangePostsNotification | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetSelectedRangePostsNotification` |
| 267 | TextSelectionManagerCoverage | testSetSelectedRangesDeduplicatesSortsAndFilters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetSelectedRangesDeduplicatesSortsAndFilters` |
| 268 | TextSelectionManagerCoverage | testSetSelectedRangesKeepsNegativeLengthRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetSelectedRangesKeepsNegativeLengthRange` |
| 269 | TextSelectionManagerCoverage | testSetSelectedRangesDoesNotPostWhenUnchanged | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSetSelectedRangesDoesNotPostWhenUnchanged` |
| 270 | TextSelectionManagerCoverage | testAddSelectedRangeAppendsDisjointRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddSelectedRangeAppendsDisjointRange` |
| 271 | TextSelectionManagerCoverage | testAddSelectedRangeIgnoresDuplicate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddSelectedRangeIgnoresDuplicate` |
| 272 | TextSelectionManagerCoverage | testAddSelectedRangeMergesIntersectingRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddSelectedRangeMergesIntersectingRange` |
| 273 | TextSelectionManagerCoverage | testAddSelectedRangeMergesAdjacentRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddSelectedRangeMergesAdjacentRange` |
| 274 | TextSelectionManagerCoverage | testAddSelectedRangeDoesNotMergeAdjacentCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddSelectedRangeDoesNotMergeAdjacentCursor` |
| 275 | TextSelectionManagerCoverage | testUpdateSelectionViewsDoesNothingWithoutFirstResponder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateSelectionViewsDoesNothingWithoutFirstResponder` |
| 276 | TextSelectionManagerCoverage | testUpdateSelectionViewsCreatesCursorView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateSelectionViewsCreatesCursorView` |
| 277 | TextSelectionManagerCoverage | testUpdateSelectionViewsCreatesSystemCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateSelectionViewsCreatesSystemCursor` |
| 278 | TextSelectionManagerCoverage | testUpdateSelectionViewsRemovesViewForNonEmptySelection | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUpdateSelectionViewsRemovesViewForNonEmptySelection` |
| 279 | TextSelectionManagerCoverage | testUpdateSelectionViewsRepositionsExistingCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateSelectionViewsRepositionsExistingCursor` |
| 280 | TextSelectionManagerCoverage | testRemoveCursorsStopsTimerAndRemovesViews | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveCursorsStopsTimerAndRemovesViews` |
| 281 | TextSelectionManagerCoverage | testInsertionPointColorUpdatesExistingCursorViews | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertionPointColorUpdatesExistingCursorViews` |
| 282 | TextSelectionManagerCoverage | testEdgeInsetsNotifiesDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEdgeInsetsNotifiesDelegate` |
| 283 | TextSelectionManagerCoverage | testNotifyAfterEditForcesViewUpdate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNotifyAfterEditForcesViewUpdate` |
| 284 | TextSelectionManagerCoverage | testSelectionIsCursorAndEquality | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectionIsCursorAndEquality` |
| 285 | TextSelectionManagerCoverage | testGetFillRectsForSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetFillRectsForSelection` |
| 286 | TextSelectionManagerCoverage | testGetFillRectsForMultiLineSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetFillRectsForMultiLineSelection` |
| 287 | TextSelectionManagerCoverage | testGetFillRectsReturnsEmptyWhenNotIntersectingVisibleRange | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testGetFillRectsReturnsEmptyWhenNotIntersectingVisibleRange` |
| 288 | TextSelectionManagerCoverage | testGetFillRectsForSelectionToEndOfDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGetFillRectsForSelectionToEndOfDocument` |
| 289 | TextSelectionManagerCoverage | testDrawSelectionsForCursorHighlightsLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawSelectionsForCursorHighlightsLine` |
| 290 | TextSelectionManagerCoverage | testDrawSelectionsForRangeFillsRects | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawSelectionsForRangeFillsRects` |
| 291 | TextSelectionManagerCoverage | testDrawSelectionsWithoutGraphicsContextIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDrawSelectionsWithoutGraphicsContextIsNoOp` |
| 292 | TextSelectionManagerCoverage | testDrawSelectionsDeduplicatesHighlightedLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDrawSelectionsDeduplicatesHighlightedLines` |
| 293 | TextSelectionManagerCoverage | testVerticalSelectionUpAndDownCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionUpAndDownCharacter` |
| 294 | TextSelectionManagerCoverage | testVerticalSelectionUpOnFirstLineJumpsToDocumentStart | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionUpOnFirstLineJumpsToDocumentStart` |
| 295 | TextSelectionManagerCoverage | testVerticalSelectionDownOnLastLineJumpsToDocumentEnd | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionDownOnLastLineJumpsToDocumentEnd` |
| 296 | TextSelectionManagerCoverage | testVerticalSelectionByLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionByLine` |
| 297 | TextSelectionManagerCoverage | testVerticalSelectionByWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionByWord` |
| 298 | TextSelectionManagerCoverage | testVerticalSelectionByVisualLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionByVisualLine` |
| 299 | TextSelectionManagerCoverage | testVerticalSelectionByDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionByDocument` |
| 300 | TextSelectionManagerCoverage | testVerticalSelectionByPage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionByPage` |
| 301 | TextSelectionManagerCoverage | testVerticalSelectionCharacterUsesSuggestedXPos | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVerticalSelectionCharacterUsesSuggestedXPos` |
| 302 | TextSelectionManagerCoverage | testRangeOfSelectionExtendsOverAttachments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRangeOfSelectionExtendsOverAttachments` |
| 303 | TextSelectionManagerCoverage | testMoveSelectionsUpDownKeepsSuggestedXPos | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveSelectionsUpDownKeepsSuggestedXPos` |
| 304 | TextSelectionManagerCoverage | testMoveSelectionsModifySelectionSetsPivot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveSelectionsModifySelectionSetsPivot` |
| 305 | TextSelectionManagerCoverage | testMoveSelectionsModifySelectionBackwardsAcrossPivot | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveSelectionsModifySelectionBackwardsAcrossPivot` |
| 306 | TextSelectionManagerCoverage | testMoveSelectionsByLineUpAndDown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveSelectionsByLineUpAndDown` |
| 307 | TextSelectionManagerCoverage | testMoveSelectionsByPage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveSelectionsByPage` |
| 308 | TextViewAccessibilityCoverage | testIsAccessibilityElementAndEnabled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsAccessibilityElementAndEnabled` |
| 309 | TextViewAccessibilityCoverage | testIsAccessibilityFocusedFollowsFirstResponderFlag | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsAccessibilityFocusedFollowsFirstResponderFlag` |
| 310 | TextViewAccessibilityCoverage | testSetAccessibilityFocusedWithoutWindowDoesNotCrash | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSetAccessibilityFocusedWithoutWindowDoesNotCrash` |
| 311 | TextViewAccessibilityCoverage | testSetAccessibilityFocusedIsIgnoredWhenAlreadyFirstResponder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetAccessibilityFocusedIsIgnoredWhenAlreadyFirstResponder` |
| 312 | TextViewAccessibilityCoverage | testAccessibilityLabelAndRole | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAccessibilityLabelAndRole` |
| 313 | TextViewAccessibilityCoverage | testAccessibilityValueReadsString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityValueReadsString` |
| 314 | TextViewAccessibilityCoverage | testSetAccessibilityValueReplacesString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetAccessibilityValueReplacesString` |
| 315 | TextViewAccessibilityCoverage | testSetAccessibilityValueIgnoresNonString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetAccessibilityValueIgnoresNonString` |
| 316 | TextViewAccessibilityCoverage | testAccessibilityStringForRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityStringForRange` |
| 317 | TextViewAccessibilityCoverage | testAccessibilityStringForOutOfBoundsRangeIsNil | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAccessibilityStringForOutOfBoundsRangeIsNil` |
| 318 | TextViewAccessibilityCoverage | testAccessibilityNumberOfCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityNumberOfCharacters` |
| 319 | TextViewAccessibilityCoverage | testAccessibilityVisibleCharacterRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityVisibleCharacterRange` |
| 320 | TextViewAccessibilityCoverage | testAccessibilitySelectedTextRangeWithNoSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilitySelectedTextRangeWithNoSelections` |
| 321 | TextViewAccessibilityCoverage | testAccessibilitySelectedTextRangeWithEmptySelection | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAccessibilitySelectedTextRangeWithEmptySelection` |
| 322 | TextViewAccessibilityCoverage | testAccessibilitySelectedTextRangeWithNonEmptySelection | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAccessibilitySelectedTextRangeWithNonEmptySelection` |
| 323 | TextViewAccessibilityCoverage | testAccessibilitySelectedTextRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilitySelectedTextRanges` |
| 324 | TextViewAccessibilityCoverage | testAccessibilityInsertionPointLineNumber | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityInsertionPointLineNumber` |
| 325 | TextViewAccessibilityCoverage | testAccessibilityInsertionPointLineNumberWithoutSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityInsertionPointLineNumberWithoutSelection` |
| 326 | TextViewAccessibilityCoverage | testSetAccessibilitySelectedTextRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetAccessibilitySelectedTextRange` |
| 327 | TextViewAccessibilityCoverage | testSetAccessibilitySelectedTextRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetAccessibilitySelectedTextRanges` |
| 328 | TextViewAccessibilityCoverage | testAccessibilityRangeForLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityRangeForLine` |
| 329 | TextViewAccessibilityCoverage | testAccessibilityRangeForInvalidLine | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAccessibilityRangeForInvalidLine` |
| 330 | TextViewAccessibilityCoverage | testAccessibilityRangeForPoint | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityRangeForPoint` |
| 331 | TextViewAccessibilityCoverage | testAccessibilityRangeForPointOutsideDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityRangeForPointOutsideDocument` |
| 332 | TextViewAccessibilityCoverage | testAccessibilityRangeForIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityRangeForIndex` |
| 333 | TextViewAccessibilityCoverage | testAccessibilityRangeForOutOfBoundsIndex | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAccessibilityRangeForOutOfBoundsIndex` |
| 334 | TextViewAccessibilityCoverage | testAccessibilityLineForIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityLineForIndex` |
| 335 | TextViewAccessibilityCoverage | testAccessibilityLineForOutOfBoundsIndex | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAccessibilityLineForOutOfBoundsIndex` |
| 336 | TextViewAccessibilityCoverage | testAccessibilityFrameForRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAccessibilityFrameForRange` |
| 337 | TextViewAccessibilityCoverage | testAccessibilityFrameForEmptyRange | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAccessibilityFrameForEmptyRange` |
| 338 | TextViewAccessibilityCoverage | testAccessibilityFrameForOutOfBoundsRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAccessibilityFrameForOutOfBoundsRange` |
| 339 | TextViewDragCoverage | testSetUpDragGestureAddsRecognizer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetUpDragGestureAddsRecognizer` |
| 340 | TextViewDragCoverage | testSetUpDragGestureRespectsSelectability | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetUpDragGestureRespectsSelectability` |
| 341 | TextViewDragCoverage | testDraggingSessionSourceOperationMask | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingSessionSourceOperationMask` |
| 342 | TextViewDragCoverage | testDraggingSessionWillBeginAt | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingSessionWillBeginAt` |
| 343 | TextViewDragCoverage | testDraggingSessionWillBeginAtWithoutExistingCursorView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingSessionWillBeginAtWithoutExistingCursorView` |
| 344 | TextViewDragCoverage | testDraggingSessionMovedToWithoutWindowReturnsEarly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingSessionMovedToWithoutWindowReturnsEarly` |
| 345 | TextViewDragCoverage | testDraggingSessionEndedAt | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingSessionEndedAt` |
| 346 | TextViewDragCoverage | testDraggingSessionEndedAtWithoutCursorView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingSessionEndedAtWithoutCursorView` |
| 347 | TextViewDragCoverage | testDraggingEnteredAndUpdatedWithUnreadablePasteboard | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingEnteredAndUpdatedWithUnreadablePasteboard` |
| 348 | TextViewDragCoverage | testDraggingEnteredAndUpdatedWithReadablePasteboard | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingEnteredAndUpdatedWithReadablePasteboard` |
| 349 | TextViewDragCoverage | testDraggingEnteredWithURLPasteboard | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingEnteredWithURLPasteboard` |
| 350 | TextViewDragCoverage | testPerformDragOperationWithEmptyPasteboard | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPerformDragOperationWithEmptyPasteboard` |
| 351 | TextViewDragCoverage | testPerformDragOperationWithoutDraggingCursorView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformDragOperationWithoutDraggingCursorView` |
| 352 | TextViewDragCoverage | testPerformDragOperationInsertsText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformDragOperationInsertsText` |
| 353 | TextViewDragCoverage | testPerformDragOperationWithURLInsertsAbsoluteString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformDragOperationWithURLInsertsAbsoluteString` |
| 354 | TextViewDragCoverage | testPerformDragOperationCutsSourceSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformDragOperationCutsSourceSelection` |
| 355 | TextViewDragCoverage | testPerformDragOperationWithSelectionAfterInsertionOffset | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformDragOperationWithSelectionAfterInsertionOffset` |
| 356 | TextViewDragCoverage | testPerformDragOperationWithSelectionSpanningInsertionOffset | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformDragOperationWithSelectionSpanningInsertionOffset` |
| 357 | TextViewDragCoverage | testDraggingTextRendererFrameAndFlags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererFrameAndFlags` |
| 358 | TextViewDragCoverage | testDraggingTextRendererSpansMultipleLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererSpansMultipleLines` |
| 359 | TextViewDragCoverage | testDraggingTextRendererStartsOnSecondLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererStartsOnSecondLine` |
| 360 | TextViewDragCoverage | testDraggingTextRendererDraws | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererDraws` |
| 361 | TextViewDragCoverage | testDraggingTextRendererDrawsMultipleRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererDrawsMultipleRanges` |
| 362 | TextViewDragCoverage | testDraggingTextRendererDrawsRangeEndingInsideFragment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererDrawsRangeEndingInsideFragment` |
| 363 | TextViewDragCoverage | testDraggingTextRendererDrawsRangeSpanningLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDraggingTextRendererDrawsRangeSpanningLines` |
| 364 | TextViewEditingCoverage | testMoveLeftAndRight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLeftAndRight` |
| 365 | TextViewEditingCoverage | testMoveLeftAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveLeftAndModifySelection` |
| 366 | TextViewEditingCoverage | testMoveRightAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveRightAndModifySelection` |
| 367 | TextViewEditingCoverage | testMoveUpAndDown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveUpAndDown` |
| 368 | TextViewEditingCoverage | testMoveUpAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveUpAndModifySelection` |
| 369 | TextViewEditingCoverage | testMoveDownAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveDownAndModifySelection` |
| 370 | TextViewEditingCoverage | testMoveWordLeftAndRight | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveWordLeftAndRight` |
| 371 | TextViewEditingCoverage | testMoveWordLeftAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveWordLeftAndModifySelection` |
| 372 | TextViewEditingCoverage | testMoveWordRightAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveWordRightAndModifySelection` |
| 373 | TextViewEditingCoverage | testMoveToLeftEndOfLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToLeftEndOfLine` |
| 374 | TextViewEditingCoverage | testMoveToLeftEndOfLineAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToLeftEndOfLineAndModifySelection` |
| 375 | TextViewEditingCoverage | testMoveToRightEndOfLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToRightEndOfLine` |
| 376 | TextViewEditingCoverage | testMoveToRightEndOfLineAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToRightEndOfLineAndModifySelection` |
| 377 | TextViewEditingCoverage | testMoveToBeginningOfParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToBeginningOfParagraph` |
| 378 | TextViewEditingCoverage | testMoveToBeginningOfParagraphAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToBeginningOfParagraphAndModifySelection` |
| 379 | TextViewEditingCoverage | testMoveToEndOfParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToEndOfParagraph` |
| 380 | TextViewEditingCoverage | testMoveToEndOfParagraphAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToEndOfParagraphAndModifySelection` |
| 381 | TextViewEditingCoverage | testMoveToBeginningOfDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToBeginningOfDocument` |
| 382 | TextViewEditingCoverage | testMoveToBeginningOfDocumentAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToBeginningOfDocumentAndModifySelection` |
| 383 | TextViewEditingCoverage | testMoveToEndOfDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToEndOfDocument` |
| 384 | TextViewEditingCoverage | testMoveToEndOfDocumentAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMoveToEndOfDocumentAndModifySelection` |
| 385 | TextViewEditingCoverage | testPageUpAndDownWithoutScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPageUpAndDownWithoutScrollView` |
| 386 | TextViewEditingCoverage | testPageUpAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPageUpAndModifySelection` |
| 387 | TextViewEditingCoverage | testPageDownAndModifySelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPageDownAndModifySelection` |
| 388 | TextViewEditingCoverage | testSelectAll | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectAll` |
| 389 | TextViewEditingCoverage | testSelectLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectLine` |
| 390 | TextViewEditingCoverage | testSelectWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectWord` |
| 391 | TextViewEditingCoverage | testSelectWordIgnoresNonEmptySelections | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSelectWordIgnoresNonEmptySelections` |
| 392 | TextViewEditingCoverage | testFindWordBoundaryForIdentifier | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindWordBoundaryForIdentifier` |
| 393 | TextViewEditingCoverage | testFindWordBoundaryForWhitespace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindWordBoundaryForWhitespace` |
| 394 | TextViewEditingCoverage | testFindWordBoundaryForNewline | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindWordBoundaryForNewline` |
| 395 | TextViewEditingCoverage | testFindWordBoundaryForPunctuation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindWordBoundaryForPunctuation` |
| 396 | TextViewEditingCoverage | testFindWordBoundaryForUnknownCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindWordBoundaryForUnknownCharacter` |
| 397 | TextViewEditingCoverage | testFindWordBoundaryOutOfBounds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFindWordBoundaryOutOfBounds` |
| 398 | TextViewEditingCoverage | testFindLineBoundary | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindLineBoundary` |
| 399 | TextViewEditingCoverage | testFindLineBoundaryOutOfBounds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFindLineBoundaryOutOfBounds` |
| 400 | TextViewEditingCoverage | testSelectColumnsProducesRangesOnEachLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectColumnsProducesRangesOnEachLine` |
| 401 | TextViewEditingCoverage | testSelectColumnsWithReversedPointsMatchesForwardPoints | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectColumnsWithReversedPointsMatchesForwardPoints` |
| 402 | TextViewEditingCoverage | testSelectColumnsWithZeroWidthProducesCursors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectColumnsWithZeroWidthProducesCursors` |
| 403 | TextViewEditingCoverage | testInsertNewline | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertNewline` |
| 404 | TextViewEditingCoverage | testInsertNewlineWithAttachmentSelectionTriggersAction | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertNewlineWithAttachmentSelectionTriggersAction` |
| 405 | TextViewEditingCoverage | testInsertTab | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTab` |
| 406 | TextViewEditingCoverage | testYankInsertsKillRingContents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testYankInsertsKillRingContents` |
| 407 | TextViewEditingCoverage | testYankAndSelectInsertsKillRingContents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testYankAndSelectInsertsKillRingContents` |
| 408 | TextViewEditingCoverage | testYankWithMultipleCursorsJoinsRemainingStrings | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testYankWithMultipleCursorsJoinsRemainingStrings` |
| 409 | TextViewEditingCoverage | testYankWithNoSelectionsDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testYankWithNoSelectionsDoesNothing` |
| 410 | TextViewEditingCoverage | testDeleteBackward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteBackward` |
| 411 | TextViewEditingCoverage | testDeleteBackwardByDecomposingPreviousCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteBackwardByDecomposingPreviousCharacter` |
| 412 | TextViewEditingCoverage | testDeleteForward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteForward` |
| 413 | TextViewEditingCoverage | testDeleteWordBackward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWordBackward` |
| 414 | TextViewEditingCoverage | testDeleteWordForward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteWordForward` |
| 415 | TextViewEditingCoverage | testDeleteToBeginningOfLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteToBeginningOfLine` |
| 416 | TextViewEditingCoverage | testDeleteToEndOfLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteToEndOfLine` |
| 417 | TextViewEditingCoverage | testDeleteToBeginningOfParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteToBeginningOfParagraph` |
| 418 | TextViewEditingCoverage | testDeleteToEndOfParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteToEndOfParagraph` |
| 419 | TextViewEditingCoverage | testDeleteSkipsNonEmptySelections | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDeleteSkipsNonEmptySelections` |
| 420 | TextViewEditingCoverage | testDeleteAtDocumentStartDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteAtDocumentStartDoesNothing` |
| 421 | TextViewEditingCoverage | testInsertTextWithString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextWithString` |
| 422 | TextViewEditingCoverage | testInsertTextWithNSString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextWithNSString` |
| 423 | TextViewEditingCoverage | testInsertTextWithAttributedString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextWithAttributedString` |
| 424 | TextViewEditingCoverage | testInsertTextWithExplicitReplacementRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextWithExplicitReplacementRange` |
| 425 | TextViewEditingCoverage | testInsertTextIsIgnoredWhenNotEditable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextIsIgnoredWhenNotEditable` |
| 426 | TextViewEditingCoverage | testInsertTextWithoutReplacementRangeUsesSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertTextWithoutReplacementRangeUsesSelections` |
| 427 | TextViewEditingCoverage | testMarkedTextLifecycle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMarkedTextLifecycle` |
| 428 | TextViewEditingCoverage | testSetMarkedTextIsIgnoredWhenNotEditable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetMarkedTextIsIgnoredWhenNotEditable` |
| 429 | TextViewEditingCoverage | testUnmarkTextWithNoMarkedTextIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUnmarkTextWithNoMarkedTextIsNoOp` |
| 430 | TextViewEditingCoverage | testUnmarkTextIfNeededRemovesMarkedTextWhenSelectionLeaves | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUnmarkTextIfNeededRemovesMarkedTextWhenSelectionLeaves` |
| 431 | TextViewEditingCoverage | testUnmarkTextIfNeededWithoutMarkedText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUnmarkTextIfNeededWithoutMarkedText` |
| 432 | TextViewEditingCoverage | testSelectedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectedRange` |
| 433 | TextViewEditingCoverage | testSelectedRangeWithNoSelections | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSelectedRangeWithNoSelections` |
| 434 | TextViewEditingCoverage | testValidAttributesForMarkedText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testValidAttributesForMarkedText` |
| 435 | TextViewEditingCoverage | testAttributedSubstringForProposedRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttributedSubstringForProposedRange` |
| 436 | TextViewEditingCoverage | testAttributedSubstringClampsOutOfBoundsRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAttributedSubstringClampsOutOfBoundsRange` |
| 437 | TextViewEditingCoverage | testAttributedString | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttributedString` |
| 438 | TextViewEditingCoverage | testFirstRectForCharacterRangeWithoutWindow | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFirstRectForCharacterRangeWithoutWindow` |
| 439 | TextViewEditingCoverage | testCharacterIndexForPointWithoutWindow | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCharacterIndexForPointWithoutWindow` |
| 440 | TextViewEditingCoverage | testFractionOfDistanceThroughGlyph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFractionOfDistanceThroughGlyph` |
| 441 | TextViewEditingCoverage | testFractionOfDistanceThroughGlyphOutsideDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFractionOfDistanceThroughGlyphOutsideDocument` |
| 442 | TextViewEditingCoverage | testBaselineDeltaForCharacter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBaselineDeltaForCharacter` |
| 443 | TextViewEditingCoverage | testBaselineDeltaForOutOfBoundsCharacter | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBaselineDeltaForOutOfBoundsCharacter` |
| 444 | TextViewEditingCoverage | testPerformKeyEquivalentIsIgnoredWhenNotEditable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformKeyEquivalentIsIgnoredWhenNotEditable` |
| 445 | TextViewEditingCoverage | testPerformKeyEquivalentPageUp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformKeyEquivalentPageUp` |
| 446 | TextViewEditingCoverage | testPerformKeyEquivalentPageDown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformKeyEquivalentPageDown` |
| 447 | TextViewEditingCoverage | testPerformKeyEquivalentPageUpWithShift | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformKeyEquivalentPageUpWithShift` |
| 448 | TextViewEditingCoverage | testPerformKeyEquivalentPageDownWithShift | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformKeyEquivalentPageDownWithShift` |
| 449 | TextViewEditingCoverage | testPerformKeyEquivalentOtherKey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformKeyEquivalentOtherKey` |
| 450 | TextViewEditingCoverage | testFlagsChangedTogglesOptionPressed | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFlagsChangedTogglesOptionPressed` |
| 451 | TextViewEditingCoverage | testFlagsChangedWithoutChangeDoesNotResetCursorRects | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFlagsChangedWithoutChangeDoesNotResetCursorRects` |
| 452 | TextViewMouseCoverage | testSingleClickSetsCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleClickSetsCursor` |
| 453 | TextViewMouseCoverage | testSingleClickWithControlShiftAddsCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleClickWithControlShiftAddsCursor` |
| 454 | TextViewMouseCoverage | testSingleClickWithShiftExtendsSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleClickWithShiftExtendsSelection` |
| 455 | TextViewMouseCoverage | testShiftClickTrimsSelectionFromNearestEdge | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShiftClickTrimsSelectionFromNearestEdge` |
| 456 | TextViewMouseCoverage | testShiftClickTrimsSelectionFromFarEdge | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShiftClickTrimsSelectionFromFarEdge` |
| 457 | TextViewMouseCoverage | testShiftClickWithNoSelectionsDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShiftClickWithNoSelectionsDoesNothing` |
| 458 | TextViewMouseCoverage | testSingleClickWhenNotEditableFallsBackToSuper | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleClickWhenNotEditableFallsBackToSuper` |
| 459 | TextViewMouseCoverage | testDoubleClickSelectsWord | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDoubleClickSelectsWord` |
| 460 | TextViewMouseCoverage | testDoubleClickWithShiftFallsBackToSuper | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDoubleClickWithShiftFallsBackToSuper` |
| 461 | TextViewMouseCoverage | testTripleClickSelectsLine | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTripleClickSelectsLine` |
| 462 | TextViewMouseCoverage | testTripleClickWithShiftFallsBackToSuper | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTripleClickWithShiftFallsBackToSuper` |
| 463 | TextViewMouseCoverage | testMouseDownWithMoreThanThreeClicksDoesNothing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDownWithMoreThanThreeClicksDoesNothing` |
| 464 | TextViewMouseCoverage | testMouseDownWithNonLeftButtonFallsBackToSuper | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDownWithNonLeftButtonFallsBackToSuper` |
| 465 | TextViewMouseCoverage | testMouseDownWhenNotSelectableFallsBackToSuper | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDownWhenNotSelectableFallsBackToSuper` |
| 466 | TextViewMouseCoverage | testMouseDownOutsideDocumentFallsBackToSuper | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDownOutsideDocumentFallsBackToSuper` |
| 467 | TextViewMouseCoverage | testMouseDownStartsAutoscrollTimer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDownStartsAutoscrollTimer` |
| 468 | TextViewMouseCoverage | testSingleClickOnAttachmentSelectsIt | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSingleClickOnAttachmentSelectsIt` |
| 469 | TextViewMouseCoverage | testDoubleClickOnAttachmentPerformsAction | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDoubleClickOnAttachmentPerformsAction` |
| 470 | TextViewMouseCoverage | testTripleClickOnAttachmentFallsThroughToLineSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTripleClickOnAttachmentFallsThroughToLineSelection` |
| 471 | TextViewMouseCoverage | testPerformAttachmentActionNone | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformAttachmentActionNone` |
| 472 | TextViewMouseCoverage | testPerformAttachmentActionDiscard | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformAttachmentActionDiscard` |
| 473 | TextViewMouseCoverage | testPerformAttachmentActionReplace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPerformAttachmentActionReplace` |
| 474 | TextViewMouseCoverage | testMouseUpClearsDragAnchorAndTimer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseUpClearsDragAnchorAndTimer` |
| 475 | TextViewMouseCoverage | testMouseDraggedFirstEventOnlyRecordsAnchor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedFirstEventOnlyRecordsAnchor` |
| 476 | TextViewMouseCoverage | testMouseDraggedExtendsCharacterSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedExtendsCharacterSelection` |
| 477 | TextViewMouseCoverage | testMouseDraggedExtendsWordSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedExtendsWordSelection` |
| 478 | TextViewMouseCoverage | testMouseDraggedExtendsLineSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedExtendsLineSelection` |
| 479 | TextViewMouseCoverage | testMouseDraggedWithOptionPerformsColumnSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedWithOptionPerformsColumnSelection` |
| 480 | TextViewMouseCoverage | testMouseDraggedIsIgnoredWhileDragging | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedIsIgnoredWhileDragging` |
| 481 | TextViewMouseCoverage | testMouseDraggedIsIgnoredWhenNotSelectable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedIsIgnoredWhenNotSelectable` |
| 482 | TextViewMouseCoverage | testMouseDraggedWithUnresolvableAnchorReturnsEarly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMouseDraggedWithUnresolvableAnchorReturnsEarly` |
| 483 | TextViewMouseCoverage | testAutoscrollTimerIsReplacedOnRepeatedSetup | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAutoscrollTimerIsReplacedOnRepeatedSetup` |
| 484 | TextViewMouseCoverage | testDisableMouseAutoscrollTimerIsIdempotent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDisableMouseAutoscrollTimerIsIdempotent` |
| 485 | TextViewMouseCoverage | testBetweenOffsetsForward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBetweenOffsetsForward` |
| 486 | TextViewMouseCoverage | testBetweenOffsetsBackward | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBetweenOffsetsBackward` |
| 487 | TextViewMouseCoverage | testBetweenOffsetsEqual | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBetweenOffsetsEqual` |
| 488 | TextViewMouseCoverage | testBetweenOffsetsRejectsNegatives | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBetweenOffsetsRejectsNegatives` |
| 489 | TextViewMouseCoverage | testEnclosingRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEnclosingRanges` |
| 490 | TextViewMouseCoverage | testEnclosingRangesWithReversedInput | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEnclosingRangesWithReversedInput` |
| 491 | TextViewMouseCoverage | testEnclosingRejectsNegativeRanges | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEnclosingRejectsNegativeRanges` |
| 492 | TextViewMouseCoverage | testEnclosingRejectsOverflowingUpperBound | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEnclosingRejectsOverflowingUpperBound` |
| 493 | TextViewPropertiesCoverage | testStringGetAndSet | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testStringGetAndSet` |
| 494 | TextViewPropertiesCoverage | testTypingAttributesRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTypingAttributesRoundTrip` |
| 495 | TextViewPropertiesCoverage | testDefaultTypingAttributes | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDefaultTypingAttributes` |
| 496 | TextViewPropertiesCoverage | testLetterSpacingUpdatesKern | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLetterSpacingUpdatesKern` |
| 497 | TextViewPropertiesCoverage | testLineHeightAndWrapLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineHeightAndWrapLines` |
| 498 | TextViewPropertiesCoverage | testOverscrollAmountClampsNegativeValues | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOverscrollAmountClampsNegativeValues` |
| 499 | TextViewPropertiesCoverage | testEdgeInsetsAndTextInsets | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEdgeInsetsAndTextInsets` |
| 500 | TextViewPropertiesCoverage | testLineBreakStrategy | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLineBreakStrategy` |
| 501 | TextViewPropertiesCoverage | testUseSystemCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUseSystemCursor` |
| 502 | TextViewPropertiesCoverage | testMarkedTextAttributes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMarkedTextAttributes` |
| 503 | TextViewPropertiesCoverage | testIsEditableToggles | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsEditableToggles` |
| 504 | TextViewPropertiesCoverage | testIsSelectableTogglesRemovesCursors | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsSelectableTogglesRemovesCursors` |
| 505 | TextViewPropertiesCoverage | testDocumentRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDocumentRange` |
| 506 | TextViewPropertiesCoverage | testHitTestReturnsSelfInsideVisibleRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHitTestReturnsSelfInsideVisibleRect` |
| 507 | TextViewPropertiesCoverage | testHitTestFallsBackToSuperOutsideVisibleRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHitTestFallsBackToSuperOutsideVisibleRect` |
| 508 | TextViewPropertiesCoverage | testScrollViewIsNilWhenDetached | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollViewIsNilWhenDetached` |
| 509 | TextViewPropertiesCoverage | testAllowsUndo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAllowsUndo` |
| 510 | TextViewPropertiesCoverage | testSetUndoManagerReplacesManager | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetUndoManagerReplacesManager` |
| 511 | TextViewPropertiesCoverage | testRedoAfterUndo | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRedoAfterUndo` |
| 512 | TextViewPropertiesCoverage | testSetTextReplacesStorage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetTextReplacesStorage` |
| 513 | TextViewPropertiesCoverage | testSetTextStorageWithExistingDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSetTextStorageWithExistingDelegate` |
| 514 | TextViewPropertiesCoverage | testReplaceCharactersSkipsWhenNotEditable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceCharactersSkipsWhenNotEditable` |
| 515 | TextViewPropertiesCoverage | testReplaceCharactersWithEmptyRangeAndEmptyStringIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReplaceCharactersWithEmptyRangeAndEmptyStringIsNoOp` |
| 516 | TextViewPropertiesCoverage | testReplaceCharactersSkipUpdateSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceCharactersSkipUpdateSelection` |
| 517 | TextViewPropertiesCoverage | testReplaceCharactersWithMultipleRanges | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceCharactersWithMultipleRanges` |
| 518 | TextViewPropertiesCoverage | testEditSelectionsIteratesInReverse | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditSelectionsIteratesInReverse` |
| 519 | TextViewPropertiesCoverage | testAddAndRemoveStorageDelegate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAddAndRemoveStorageDelegate` |
| 520 | TextViewPropertiesCoverage | testMultiStorageDelegateForwardsCallbacks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiStorageDelegateForwardsCallbacks` |
| 521 | TextViewPropertiesCoverage | testLayoutManagerDelegateCallbacks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLayoutManagerDelegateCallbacks` |
| 522 | TextViewPropertiesCoverage | testTextSelectionManagerDelegateCallbacks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextSelectionManagerDelegateCallbacks` |
| 523 | TextViewPropertiesCoverage | testUpdatedViewportLaysOutLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdatedViewportLaysOutLines` |
| 524 | TextViewPropertiesCoverage | testUpdateFrameIfNeededAdjustsFrame | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUpdateFrameIfNeededAdjustsFrame` |
| 525 | TextViewPropertiesCoverage | testVisibleTextRange | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVisibleTextRange` |
| 526 | TextViewPropertiesCoverage | testIsFlippedAndResponsiveScrolling | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIsFlippedAndResponsiveScrolling` |
| 527 | TextViewPropertiesCoverage | testLayoutLaysOutLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testLayoutLaysOutLines` |
| 528 | TextViewPropertiesCoverage | testPrepareContentMarksNeedsLayout | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPrepareContentMarksNeedsLayout` |
| 529 | TextViewPropertiesCoverage | testBecomeAndResignFirstResponder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBecomeAndResignFirstResponder` |
| 530 | TextViewPropertiesCoverage | testFirstResponderProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFirstResponderProperties` |
| 531 | TextViewPropertiesCoverage | testCanBecomeKeyView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCanBecomeKeyView` |
| 532 | TextViewPropertiesCoverage | testResetCursorRects | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetCursorRects` |
| 533 | TextViewPropertiesCoverage | testMenuForRightMouseDown | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMenuForRightMouseDown` |
| 534 | TextViewPropertiesCoverage | testMenuForNonRightMouseDownIsNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMenuForNonRightMouseDownIsNil` |
| 535 | TextViewPropertiesCoverage | testScrollViewListenersAndVisibleRect | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollViewListenersAndVisibleRect` |
| 536 | TextViewPropertiesCoverage | testViewWillMoveToWindowLaysOutLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewWillMoveToWindowLaysOutLines` |
| 537 | TextViewPropertiesCoverage | testViewWillMoveToSuperviewWithoutScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewWillMoveToSuperviewWithoutScrollView` |
| 538 | TextViewPropertiesCoverage | testViewDidEndLiveResize | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testViewDidEndLiveResize` |
| 539 | TextViewPropertiesCoverage | testScrollSelectionToVisibleWithoutScrollViewIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testScrollSelectionToVisibleWithoutScrollViewIsNoOp` |
| 540 | TextViewPropertiesCoverage | testScrollToRangeWithoutScrollViewIsNoOp | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testScrollToRangeWithoutScrollViewIsNoOp` |
| 541 | TextViewPropertiesCoverage | testScrollSelectionToVisibleWithScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollSelectionToVisibleWithScrollView` |
| 542 | TextViewPropertiesCoverage | testScrollToRangeWithScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeWithScrollView` |
| 543 | TextViewPropertiesCoverage | testScrollToRangeAlreadyVisible | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeAlreadyVisible` |
| 544 | TextViewPropertiesCoverage | testEmphasisManagerIsCreated | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEmphasisManagerIsCreated` |
| 545 | TextViewScrollCoverage | testScrollSelectionToVisibleScrollsToCursor | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollSelectionToVisibleScrollsToCursor` |
| 546 | TextViewScrollCoverage | testScrollSelectionToVisibleWithNonEmptySelection | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testScrollSelectionToVisibleWithNonEmptySelection` |
| 547 | TextViewScrollCoverage | testScrollSelectionToVisibleWithoutSelection | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollSelectionToVisibleWithoutSelection` |
| 548 | TextViewScrollCoverage | testScrollToRangeOutsideVisibleRectCenters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeOutsideVisibleRectCenters` |
| 549 | TextViewScrollCoverage | testScrollToRangeOutsideVisibleRectAlignsTopLeft | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeOutsideVisibleRectAlignsTopLeft` |
| 550 | TextViewScrollCoverage | testScrollToRangeAlreadyVisibleReturnsEarly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeAlreadyVisibleReturnsEarly` |
| 551 | TextViewScrollCoverage | testScrollToRangeWithUnresolvableOffset | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeWithUnresolvableOffset` |
| 552 | TextViewScrollCoverage | testScrollToRangeWithoutScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollToRangeWithoutScrollView` |
| 553 | TextViewScrollCoverage | testScrollSelectionToVisibleWithoutScrollView | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollSelectionToVisibleWithoutScrollView` |
| 554 | TextViewScrollCoverage | testScrollSelectionToVisibleWithWrappingLines | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testScrollSelectionToVisibleWithWrappingLines` |

> 说明：全部 **554 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 29 / 29
- P1: 已覆盖 484 / 484
- P2: 已覆盖 41 / 41
- **合计: 554 / 554**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（29 条）
- **P1**: 其余功能性用例（484 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（41 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 554 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiKitEditorTextView
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
