# TestPlan — PluginImageStudio

## 包概述

PluginImageStudio 是 Quill 的图像工作台插件：提供非破坏性的参数化编辑栈（亮度 / 对比度 / 饱和度 / 自然饱和度 / 曝光 / 色温 / 旋转 / 方形裁剪 / 单色 / 棕褐 / 反相）、Core Image 渲染与预览缩放、平均色统计、Vision 前景抠图、文档模型（打开 / 撤销 / 重置 / 导出 / 最近打开）、六个 Agent 工具，以及插件注册与画布主内容视图。

平台: macOS 14+
测试文件: 8 个，用例总数: 74

核心组件（源码目录）:
- `PluginImageStudio/`
- `Engine/`
- `Tools/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `BackgroundRemover`（public：`removeBackground(from:)`）
- `EditPipeline`（public：`apply(_:to:)`）
- `ImageEdit`（public：`brightness` / `contrast` / `saturation` / `vibrance` / `exposure` / `temperature` / `rotateClockwise` / `squareCrop` / `monochrome` / `sepia` / `invert`，含 `summary`）
- `ImageRendering`（public：`preview(from:maxDimension:)` / `cgImage(from:)` / `writePNG(_:to:)`）
- `ImageStatistics`（public：`averageColor(of:)`）
- `ImageStudioError`（public：`noImage` / `unreadableImage` / `exportFailed`）
- `ImageStudioRecent`（public，`Codable`：`id` / `url` / `name` / `openedAt`）
- `ImageStudioModel`（public final class：`init(recentsFileURL:exportDirectory:)` / `showSampleIfNeeded()` / `open(url:)` / `apply(_:)` / `undo()` / `reset()` / `removeBackground()` / `flattenedImage()` / `export(to:)` / `makeExportURL()` / `stateSummary()`）
- `ImageStudioPlugin`（public final class，`SuperPlugin`）
- `ImageStudioWorkspaceView`（internal SwiftUI `View`）
- `CheckerboardBackground`（internal SwiftUI `View`）
- `SampleImage`（internal）
- `StudioToolError`（internal）
- `GetImageStateTool` / `EditImageTool` / `RemoveBackgroundTool` / `UndoEditTool` / `ResetImageTool` / `ExportImageTool`（internal，`SuperAgentTool`）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **EditPipeline**（7 条）：由 `testBrightnessIncreasesLuminance`、`testMonochromeEqualizesChannels`、`testRotateSwapsDimensions` 等用例锁定；覆盖亮度 / 单色 / 旋转 / 方形裁剪 / 色温五类滤镜的像素与尺寸效果、编辑栈的累积，以及空栈保持原图范围。
- **ImageStudioEngineCoverage**（16 条）：由 `testContrastChangesPixels`、`testSaturationDesaturatesTowardsGrey`、`testVibranceAndExposureChangePixels` 等用例锁定；覆盖对比度 / 饱和度 / 自然饱和度 / 曝光 / 棕褐 / 反相的像素变化、棕褐强度夹取、归一化的原点与偏移、编辑摘要、预览对无限范围与超大图的缩放、PNG 写出失败、CGImage 渲染、平均色与抠图对纯色图返回 nil。
- **ImageStudioModel**（6 条）：由 `testSampleImageLoadsOnlyWhenRequested`、`testApplyAccumulatesAndUndoRestores`、`testResetClearsEditStack` 等用例锁定；覆盖示例图按需载入、应用累积与撤销还原、重置清空编辑栈、状态摘要、导出写盘与打开不可读文件的优雅失败。
- **ImageStudioModelCoverage**（13 条）：由 `testErrorDescriptionsAndRecentIdentity`、`testApplyRejectsEmptyStackAndMissingImage`、`testUndoAndResetAndRemoveBackgroundWithoutImage` 等用例锁定；覆盖错误文案与最近项身份、空栈与无图的应用拒绝、无图时的撤销 / 重置 / 抠图、示例图在已开文档时的空操作、打开记录最近项与状态、打开失败保留旧文档、导出失败回报、导出 URL 的建目录与时间戳、历史上限 50 条，以及最近列表的落盘、去重、上限 20 条、损坏忽略与纯内存模式。
- **ImageStudioPluginLifecycle**（5 条）：由 `testPluginMetadata`、`testBootRegistersSixToolsAndEntry`、`testActivationAndDeactivationCycle` 等用例锁定；覆盖插件元数据、启动注册六个工具与活动栏入口、激活与停用循环、外部文件打开的图片白名单与拒绝，以及缺少 Provider 时仍可启动。
- **ImageStudioToolsCoverage**（17 条）：由 `testStudioToolErrorDescription`、`testGetImageStateMetadata`、`testGetImageStateReportsEmptyAndLoadedState` 等用例锁定；覆盖工具错误文案、六个工具的元数据、编辑参数的解析拒绝 / 全操作覆盖 / 数值形态与夹取、应用与回报、无图时的拒绝，以及抠图对纯色图的失败。
- **ImageStudioToolsInputSchema**（5 条）：由 `testRemoveBackgroundInputSchemaForEveryLanguage`、`testUndoEditInputSchemaForEveryLanguage`、`testResetImageInputSchemaForEveryLanguage` 等用例锁定；覆盖四个无参工具在每种语言下的输入 schema，以及无参工具 schema 的一致性。
- **ImageStudioWorkspaceViewCoverage**（5 条）：由 `testRendersEmptyState`、`testRendersWithPreview`、`testRendersWithSampleImageAndEdits` 等用例锁定；覆盖空态、带预览、带示例图与编辑栈、状态消息与文档名，以及棋盘格背景的渲染。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | EditPipeline | testBrightnessIncreasesLuminance | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBrightnessIncreasesLuminance` |
| 2 | EditPipeline | testMonochromeEqualizesChannels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMonochromeEqualizesChannels` |
| 3 | EditPipeline | testRotateSwapsDimensions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRotateSwapsDimensions` |
| 4 | EditPipeline | testSquareCropProducesSquareAtOrigin | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSquareCropProducesSquareAtOrigin` |
| 5 | EditPipeline | testEditStackAccumulates | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditStackAccumulates` |
| 6 | EditPipeline | testTemperatureShiftsWarmth | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTemperatureShiftsWarmth` |
| 7 | EditPipeline | testEmptyEditStackKeepsExtent | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyEditStackKeepsExtent` |
| 8 | ImageStudioEngineCoverage | testContrastChangesPixels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testContrastChangesPixels` |
| 9 | ImageStudioEngineCoverage | testSaturationDesaturatesTowardsGrey | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaturationDesaturatesTowardsGrey` |
| 10 | ImageStudioEngineCoverage | testVibranceAndExposureChangePixels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testVibranceAndExposureChangePixels` |
| 11 | ImageStudioEngineCoverage | testSepiaAndInvertChangePixels | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSepiaAndInvertChangePixels` |
| 12 | ImageStudioEngineCoverage | testSepiaClampsOutOfRangeIntensity | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSepiaClampsOutOfRangeIntensity` |
| 13 | ImageStudioEngineCoverage | testNormalizeKeepsOriginZeroCroppedImage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNormalizeKeepsOriginZeroCroppedImage` |
| 14 | ImageStudioEngineCoverage | testNormalizeTranslatesOffsetImage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNormalizeTranslatesOffsetImage` |
| 15 | ImageStudioEngineCoverage | testEditSummaryCoversEveryCase | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditSummaryCoversEveryCase` |
| 16 | ImageStudioEngineCoverage | testPreviewRejectsInfiniteExtent | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPreviewRejectsInfiniteExtent` |
| 17 | ImageStudioEngineCoverage | testPreviewScalesDownLargeImages | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreviewScalesDownLargeImages` |
| 18 | ImageStudioEngineCoverage | testPreviewKeepsSmallImagesUnscaled | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreviewKeepsSmallImagesUnscaled` |
| 19 | ImageStudioEngineCoverage | testWritePNGFailsForUncreatableDestination | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWritePNGFailsForUncreatableDestination` |
| 20 | ImageStudioEngineCoverage | testCGImageRendersFiniteImage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCGImageRendersFiniteImage` |
| 21 | ImageStudioEngineCoverage | testAverageColorOfSolidImage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAverageColorOfSolidImage` |
| 22 | ImageStudioEngineCoverage | testRemoveBackgroundReturnsNilForFlatImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRemoveBackgroundReturnsNilForFlatImage` |
| 23 | ImageStudioEngineCoverage | testRemoveBackgroundReturnsNilForSampleImage | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveBackgroundReturnsNilForSampleImage` |
| 24 | ImageStudioModel | testSampleImageLoadsOnlyWhenRequested | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSampleImageLoadsOnlyWhenRequested` |
| 25 | ImageStudioModel | testApplyAccumulatesAndUndoRestores | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testApplyAccumulatesAndUndoRestores` |
| 26 | ImageStudioModel | testResetClearsEditStack | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResetClearsEditStack` |
| 27 | ImageStudioModel | testStateSummaryListsAppliedEdits | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testStateSummaryListsAppliedEdits` |
| 28 | ImageStudioModel | testExportWritesPNGFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExportWritesPNGFile` |
| 29 | ImageStudioModel | testOpenUnreadableFileFailsGracefully | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOpenUnreadableFileFailsGracefully` |
| 30 | ImageStudioModelCoverage | testErrorDescriptionsAndRecentIdentity | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testErrorDescriptionsAndRecentIdentity` |
| 31 | ImageStudioModelCoverage | testApplyRejectsEmptyStackAndMissingImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testApplyRejectsEmptyStackAndMissingImage` |
| 32 | ImageStudioModelCoverage | testUndoAndResetAndRemoveBackgroundWithoutImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testUndoAndResetAndRemoveBackgroundWithoutImage` |
| 33 | ImageStudioModelCoverage | testShowSampleIsNoOpWhenDocumentIsOpen | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testShowSampleIsNoOpWhenDocumentIsOpen` |
| 34 | ImageStudioModelCoverage | testOpenRecordsRecentAndUpdatesStatus | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenRecordsRecentAndUpdatesStatus` |
| 35 | ImageStudioModelCoverage | testOpenUnreadableFileKeepsPreviousDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOpenUnreadableFileKeepsPreviousDocument` |
| 36 | ImageStudioModelCoverage | testExportFailureIsReported | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExportFailureIsReported` |
| 37 | ImageStudioModelCoverage | testMakeExportURLCreatesDirectoryAndUsesTimestamp | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMakeExportURLCreatesDirectoryAndUsesTimestamp` |
| 38 | ImageStudioModelCoverage | testStateSummaryListsEditStackAfterApply | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testStateSummaryListsEditStackAfterApply` |
| 39 | ImageStudioModelCoverage | testHistoryIsCappedAtFifty | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testHistoryIsCappedAtFifty` |
| 40 | ImageStudioModelCoverage | testRecentsPersistDedupeAndCapAtTwenty | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsPersistDedupeAndCapAtTwenty` |
| 41 | ImageStudioModelCoverage | testRecentsIgnoreCorruptJSON | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsIgnoreCorruptJSON` |
| 42 | ImageStudioModelCoverage | testRecentsStayInMemoryWithoutFileURL | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsStayInMemoryWithoutFileURL` |
| 43 | ImageStudioPluginLifecycle | testPluginMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPluginMetadata` |
| 44 | ImageStudioPluginLifecycle | testBootRegistersSixToolsAndEntry | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBootRegistersSixToolsAndEntry` |
| 45 | ImageStudioPluginLifecycle | testActivationAndDeactivationCycle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActivationAndDeactivationCycle` |
| 46 | ImageStudioPluginLifecycle | testExternalFileOpeningAcceptsImagesAndRejectsOthers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExternalFileOpeningAcceptsImagesAndRejectsOthers` |
| 47 | ImageStudioPluginLifecycle | testBootWithoutProvidersStillSucceeds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBootWithoutProvidersStillSucceeds` |
| 48 | ImageStudioToolsCoverage | testStudioToolErrorDescription | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testStudioToolErrorDescription` |
| 49 | ImageStudioToolsCoverage | testGetImageStateMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testGetImageStateMetadata` |
| 50 | ImageStudioToolsCoverage | testGetImageStateReportsEmptyAndLoadedState | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testGetImageStateReportsEmptyAndLoadedState` |
| 51 | ImageStudioToolsCoverage | testEditImageMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditImageMetadata` |
| 52 | ImageStudioToolsCoverage | testEditImageParseRejectsBadPayloads | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditImageParseRejectsBadPayloads` |
| 53 | ImageStudioToolsCoverage | testEditImageParseCoversEveryOperationAndDefault | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEditImageParseCoversEveryOperationAndDefault` |
| 54 | ImageStudioToolsCoverage | testEditImageParseAcceptsEveryNumberFlavourAndClamps | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditImageParseAcceptsEveryNumberFlavourAndClamps` |
| 55 | ImageStudioToolsCoverage | testEditImageExecuteAppliesAndReports | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEditImageExecuteAppliesAndReports` |
| 56 | ImageStudioToolsCoverage | testEditImageExecuteThrowsWithoutImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEditImageExecuteThrowsWithoutImage` |
| 57 | ImageStudioToolsCoverage | testRemoveBackgroundMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRemoveBackgroundMetadata` |
| 58 | ImageStudioToolsCoverage | testRemoveBackgroundThrowsWithoutImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRemoveBackgroundThrowsWithoutImage` |
| 59 | ImageStudioToolsCoverage | testRemoveBackgroundFailsOnFlatImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRemoveBackgroundFailsOnFlatImage` |
| 60 | ImageStudioToolsCoverage | testUndoEditMetadataAndExecute | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUndoEditMetadataAndExecute` |
| 61 | ImageStudioToolsCoverage | testResetImageMetadataAndExecute | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testResetImageMetadataAndExecute` |
| 62 | ImageStudioToolsCoverage | testResetImageThrowsWithoutImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testResetImageThrowsWithoutImage` |
| 63 | ImageStudioToolsCoverage | testExportImageMetadataAndExecute | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExportImageMetadataAndExecute` |
| 64 | ImageStudioToolsCoverage | testExportImageThrowsWithoutImage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExportImageThrowsWithoutImage` |
| 65 | ImageStudioToolsInputSchema | testRemoveBackgroundInputSchemaForEveryLanguage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRemoveBackgroundInputSchemaForEveryLanguage` |
| 66 | ImageStudioToolsInputSchema | testUndoEditInputSchemaForEveryLanguage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUndoEditInputSchemaForEveryLanguage` |
| 67 | ImageStudioToolsInputSchema | testResetImageInputSchemaForEveryLanguage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testResetImageInputSchemaForEveryLanguage` |
| 68 | ImageStudioToolsInputSchema | testExportImageInputSchemaForEveryLanguage | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExportImageInputSchemaForEveryLanguage` |
| 69 | ImageStudioToolsInputSchema | testParameterlessToolSchemasAreIdentical | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testParameterlessToolSchemasAreIdentical` |
| 70 | ImageStudioWorkspaceViewCoverage | testRendersEmptyState | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersEmptyState` |
| 71 | ImageStudioWorkspaceViewCoverage | testRendersWithPreview | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersWithPreview` |
| 72 | ImageStudioWorkspaceViewCoverage | testRendersWithSampleImageAndEdits | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersWithSampleImageAndEdits` |
| 73 | ImageStudioWorkspaceViewCoverage | testRendersStatusMessageAndDocumentName | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersStatusMessageAndDocumentName` |
| 74 | ImageStudioWorkspaceViewCoverage | testCheckerboardBackgroundRenders | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCheckerboardBackgroundRenders` |

> 说明：全部 **74 条场景**对应 `Tests/` 下的真实测试声明（`ImageStudioTestSupport.swift` 为测试支撑文件，不计入测试文件数），改动测试时须同步本表。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（22 条）
- **P1**: 其余功能性用例（25 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（27 条）

## 跨平台说明

- Package 声明: macOS 14+
- 74 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiPluginImageStudio
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
