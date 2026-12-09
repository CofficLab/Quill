# TestPlan — PluginDocxEditor

## 包概述

PluginDocxEditor 是 Quill 的 Word 文档编辑插件：基于 KitDocx 提供文档模型（打开 / 当前文档 / 最近打开）、对外的「当前文档」读写入口、四个段落级 Agent 工具（读 / 替换 / 插入 / 删除）、导出 PDF 工具、`.doc` 旧格式转换、贡献给 Agent 的编辑规则，以及插件注册与编辑区主内容视图。

平台: macOS 14+
测试文件: 10 个，用例总数: 81

核心组件（源码目录）:
- `PluginDocxEditor/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `DocxDocumentAccess`（internal：`Snapshot`、`AccessError`、`snapshot()` / `mutate(_:)`）
- `DocxReadDocumentTool` / `DocxReplaceParagraphTool` / `DocxInsertParagraphTool` / `DocxDeleteParagraphTool`（internal，`SuperAgentTool`）
- `DocxEditorAgentRules`（internal，`AgentRuleContributing`）
- `DocxEditorModel`（public final class：`Document`、打开 / 激活 / 关闭 / 重载 / 最近列表）
- `DocxEditorPlugin`（public final class，`SuperPlugin`）
- `DocxExportPdfTool`（internal，`SuperAgentTool`）
- `DocxLegacyConverter`（internal）
- `DocxLegacyConverter.ConversionError`（internal）
- `DocxWorkspaceView`（public SwiftUI `View`）
- `DocxFilePicker`（internal）
- `WordPdfExporter`（internal，CoreText 分页绘制）
- `WordPdfExporter.ExportError`（internal）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **DocxDocumentAccessCoverage**（11 条）：由 `testAccessErrorDescriptions`、`testSnapshotIsNilWithoutDocument`、`testSnapshotMirrorsActiveDocument` 等用例锁定；覆盖访问错误文案、无文档与有文档的快照、mutate 的外部改动 / 重载失败 / 保存失败 / 操作错误透传，以及写回重载、备份裁剪到 15 份与同名覆盖。
- **DocxDocumentTool**（6 条）：由 `testReplaceHitsRequestedParagraphAndKeepsFormatting`、`testDeleteUsesOneBasedIndex`、`testInsertAfterZeroInsertsAtBeginning` 等用例锁定；覆盖替换命中目标段落并保留格式、从 1 开始的删除序号、零位置插入到开头、越界拒绝、每次编辑都留下备份，以及带编号的段落列表读取。
- **DocxDocumentToolsCoverage**（18 条）：由 `testReadToolMetadata`、`testReadToolRendersEveryParagraphTag`、`testReadToolPaginatesAndTruncates` 等用例锁定；覆盖四个工具的元数据、段落标签渲染、分页与截断、预算耗尽、修订与转换副本徽标、磁盘修改时间格式化，以及非法参数 / 越界 / 无文档的拒绝与删除消息。
- **DocxEditorAgentRulesCoverage**（6 条）：由 `testProviderIDAndRuleIdentity`、`testRuleContentMentionsEveryToolAndDiscipline`、`testConversionErrorDescription` 等用例锁定；覆盖规则身份与命名空间、规则正文提及全部工具与纪律、转换错误文案、转换副本 URL 的稳定性，以及转换建目录与源缺失失败。
- **DocxEditorModelCoverage**（17 条）：由 `testSupportedExtensionsAndModificationDate`、`testDocumentDerivedProperties`、`testOpenRejectsUnsupportedAndAcceptsUppercaseExtensions` 等用例锁定；覆盖扩展名与修改时间、文档派生属性、打开 / 重开 / 激活 / 关闭 / 重载的状态迁移、`.doc` 转换与转换失败，以及最近列表的落盘、过滤、去重、损坏忽略、上限 12 条与纯内存模式。
- **DocxEditorPluginLifecycle**（5 条）：由 `testPluginMetadata`、`testBootRegistersToolsRulesAndEntry`、`testActivationAndDeactivationCycle` 等用例锁定；覆盖插件元数据、启动注册工具 / 规则 / 入口、激活与停用循环、外部文件打开与最近列表，以及缺少 Provider 时仍可启动。
- **DocxExportPdfToolCoverage**（2 条）：由 `testMetadata`、`testExecuteThrowsWithoutDocument` 等用例锁定；覆盖导出工具元数据与无文档时的拒绝。
- **DocxWorkspaceViewCoverage**（7 条）：由 `testEmptyStateRenders`、`testRendersPlainDocumentWithoutErrorBanner`、`testRendersRichDocumentCoveringEveryParagraphRowVariant` 等用例锁定；覆盖空态、普通文档、覆盖全部段落行变体的富文档、错误横幅、转换副本与修订徽标、多标签与无段落文档的渲染。
- **WordPdfExporter**（2 条）：由 `testWritesPaginatedPDF`、`testEmptyDocumentIsRejected` 等用例锁定；覆盖长内容分页写出与空文档拒绝。
- **WordPdfExporterCoverage**（7 条）：由 `testExportErrorDescriptions`、`testAttributedDocumentReadsGenuineDocx`、`testAttributedDocumentRejectsNonDocx` 等用例锁定；覆盖导出错误文案、真实 docx 的富文本读取、非 docx 与缺失文件拒绝、空富文本拒绝、目标目录不可创建与长内容分页。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | DocxDocumentAccessCoverage | testAccessErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAccessErrorDescriptions` |
| 2 | DocxDocumentAccessCoverage | testSnapshotIsNilWithoutDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSnapshotIsNilWithoutDocument` |
| 3 | DocxDocumentAccessCoverage | testSnapshotMirrorsActiveDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSnapshotMirrorsActiveDocument` |
| 4 | DocxDocumentAccessCoverage | testMutateThrowsWithoutDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateThrowsWithoutDocument` |
| 5 | DocxDocumentAccessCoverage | testMutateRejectsExternalChange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateRejectsExternalChange` |
| 6 | DocxDocumentAccessCoverage | testMutateReportsReloadFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateReportsReloadFailure` |
| 7 | DocxDocumentAccessCoverage | testMutateReportsSaveFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateReportsSaveFailure` |
| 8 | DocxDocumentAccessCoverage | testMutateWritesBackAndReloadsModel | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateWritesBackAndReloadsModel` |
| 9 | DocxDocumentAccessCoverage | testMutatePropagatesOperationError | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutatePropagatesOperationError` |
| 10 | DocxDocumentAccessCoverage | testBackupsArePrunedToFifteen | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBackupsArePrunedToFifteen` |
| 11 | DocxDocumentAccessCoverage | testBackupOverwritesSameNamedDestination | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBackupOverwritesSameNamedDestination` |
| 12 | DocxDocumentTool | testReplaceHitsRequestedParagraphAndKeepsFormatting | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceHitsRequestedParagraphAndKeepsFormatting` |
| 13 | DocxDocumentTool | testDeleteUsesOneBasedIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteUsesOneBasedIndex` |
| 14 | DocxDocumentTool | testInsertAfterZeroInsertsAtBeginning | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertAfterZeroInsertsAtBeginning` |
| 15 | DocxDocumentTool | testReplaceOutOfRangeThrows | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceOutOfRangeThrows` |
| 16 | DocxDocumentTool | testEveryEditLeavesBackup | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEveryEditLeavesBackup` |
| 17 | DocxDocumentTool | testReadDocumentListsNumberedParagraphs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReadDocumentListsNumberedParagraphs` |
| 18 | DocxDocumentToolsCoverage | testReadToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReadToolMetadata` |
| 19 | DocxDocumentToolsCoverage | testReadToolRendersEveryParagraphTag | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReadToolRendersEveryParagraphTag` |
| 20 | DocxDocumentToolsCoverage | testReadToolPaginatesAndTruncates | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReadToolPaginatesAndTruncates` |
| 21 | DocxDocumentToolsCoverage | testReadToolStopsWhenBudgetExhausted | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReadToolStopsWhenBudgetExhausted` |
| 22 | DocxDocumentToolsCoverage | testReadToolReportsTrackChangesAndConvertedCopy | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReadToolReportsTrackChangesAndConvertedCopy` |
| 23 | DocxDocumentToolsCoverage | testReadToolShowsZeroWhenDocumentHasNoParagraphs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReadToolShowsZeroWhenDocumentHasNoParagraphs` |
| 24 | DocxDocumentToolsCoverage | testReadToolFormatsDiskModifiedDate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReadToolFormatsDiskModifiedDate` |
| 25 | DocxDocumentToolsCoverage | testReadToolThrowsWithoutDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReadToolThrowsWithoutDocument` |
| 26 | DocxDocumentToolsCoverage | testReplaceToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReplaceToolMetadata` |
| 27 | DocxDocumentToolsCoverage | testReplaceToolClearsParagraphWithEmptyString | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReplaceToolClearsParagraphWithEmptyString` |
| 28 | DocxDocumentToolsCoverage | testReplaceToolRejectsInvalidArgumentsAndRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceToolRejectsInvalidArgumentsAndRange` |
| 29 | DocxDocumentToolsCoverage | testInsertToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInsertToolMetadata` |
| 30 | DocxDocumentToolsCoverage | testInsertToolInsertsAfterParagraphAndAppliesStyle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertToolInsertsAfterParagraphAndAppliesStyle` |
| 31 | DocxDocumentToolsCoverage | testInsertToolIgnoresBlankStyleID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertToolIgnoresBlankStyleID` |
| 32 | DocxDocumentToolsCoverage | testInsertToolRejectsInvalidArgumentsAndRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInsertToolRejectsInvalidArgumentsAndRange` |
| 33 | DocxDocumentToolsCoverage | testDeleteToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDeleteToolMetadata` |
| 34 | DocxDocumentToolsCoverage | testDeleteToolRejectsInvalidArgumentsAndRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDeleteToolRejectsInvalidArgumentsAndRange` |
| 35 | DocxDocumentToolsCoverage | testDeleteToolMessageAndBackup | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDeleteToolMessageAndBackup` |
| 36 | DocxEditorAgentRulesCoverage | testProviderIDAndRuleIdentity | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testProviderIDAndRuleIdentity` |
| 37 | DocxEditorAgentRulesCoverage | testRuleContentMentionsEveryToolAndDiscipline | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRuleContentMentionsEveryToolAndDiscipline` |
| 38 | DocxEditorAgentRulesCoverage | testConversionErrorDescription | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testConversionErrorDescription` |
| 39 | DocxEditorAgentRulesCoverage | testConvertedURLIsStableAndPathSpecific | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testConvertedURLIsStableAndPathSpecific` |
| 40 | DocxEditorAgentRulesCoverage | testConvertCreatesDirectoryAndProducesDocx | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testConvertCreatesDirectoryAndProducesDocx` |
| 41 | DocxEditorAgentRulesCoverage | testConvertFailsForMissingSource | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testConvertFailsForMissingSource` |
| 42 | DocxEditorModelCoverage | testSupportedExtensionsAndModificationDate | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSupportedExtensionsAndModificationDate` |
| 43 | DocxEditorModelCoverage | testDocumentDerivedProperties | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDocumentDerivedProperties` |
| 44 | DocxEditorModelCoverage | testOpenRejectsUnsupportedAndAcceptsUppercaseExtensions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenRejectsUnsupportedAndAcceptsUppercaseExtensions` |
| 45 | DocxEditorModelCoverage | testOpenReportsUnreadableFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOpenReportsUnreadableFile` |
| 46 | DocxEditorModelCoverage | testOpenConvertsLegacyDocAndMarksConvertedCopy | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenConvertsLegacyDocAndMarksConvertedCopy` |
| 47 | DocxEditorModelCoverage | testOpenReportsLegacyConversionFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOpenReportsLegacyConversionFailure` |
| 48 | DocxEditorModelCoverage | testReopeningSameFileUpdatesInPlace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReopeningSameFileUpdatesInPlace` |
| 49 | DocxEditorModelCoverage | testActivateSwitchesOrOpens | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActivateSwitchesOrOpens` |
| 50 | DocxEditorModelCoverage | testActiveDocumentFallsBackWhenIDIsStale | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveDocumentFallsBackWhenIDIsStale` |
| 51 | DocxEditorModelCoverage | testClosePicksSuccessorOrLastDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClosePicksSuccessorOrLastDocument` |
| 52 | DocxEditorModelCoverage | testClosingLastDocumentFallsBackToPrevious | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testClosingLastDocumentFallsBackToPrevious` |
| 53 | DocxEditorModelCoverage | testReloadUpdatesParagraphsAndReportsFailures | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReloadUpdatesParagraphsAndReportsFailures` |
| 54 | DocxEditorModelCoverage | testReloadActiveDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReloadActiveDocument` |
| 55 | DocxEditorModelCoverage | testRecentsPersistFilterAndDedupe | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsPersistFilterAndDedupe` |
| 56 | DocxEditorModelCoverage | testRecentsIgnoreCorruptJSON | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsIgnoreCorruptJSON` |
| 57 | DocxEditorModelCoverage | testRecentsAreCappedAtTwelve | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsAreCappedAtTwelve` |
| 58 | DocxEditorModelCoverage | testRecentsStayInMemoryWithoutRecentsFileURL | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsStayInMemoryWithoutRecentsFileURL` |
| 59 | DocxEditorPluginLifecycle | testPluginMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPluginMetadata` |
| 60 | DocxEditorPluginLifecycle | testBootRegistersToolsRulesAndEntry | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBootRegistersToolsRulesAndEntry` |
| 61 | DocxEditorPluginLifecycle | testActivationAndDeactivationCycle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActivationAndDeactivationCycle` |
| 62 | DocxEditorPluginLifecycle | testExternalFileOpeningAndRecents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExternalFileOpeningAndRecents` |
| 63 | DocxEditorPluginLifecycle | testBootWithoutProvidersStillSucceeds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBootWithoutProvidersStillSucceeds` |
| 64 | DocxExportPdfToolCoverage | testMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testMetadata` |
| 65 | DocxExportPdfToolCoverage | testExecuteThrowsWithoutDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExecuteThrowsWithoutDocument` |
| 66 | DocxWorkspaceViewCoverage | testEmptyStateRenders | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyStateRenders` |
| 67 | DocxWorkspaceViewCoverage | testRendersPlainDocumentWithoutErrorBanner | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersPlainDocumentWithoutErrorBanner` |
| 68 | DocxWorkspaceViewCoverage | testRendersRichDocumentCoveringEveryParagraphRowVariant | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersRichDocumentCoveringEveryParagraphRowVariant` |
| 69 | DocxWorkspaceViewCoverage | testRendersErrorBanner | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersErrorBanner` |
| 70 | DocxWorkspaceViewCoverage | testRendersConvertedCopyAndTrackChangesBadges | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersConvertedCopyAndTrackChangesBadges` |
| 71 | DocxWorkspaceViewCoverage | testRendersMultipleTabs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersMultipleTabs` |
| 72 | DocxWorkspaceViewCoverage | testRendersDocumentWithNoParagraphs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRendersDocumentWithNoParagraphs` |
| 73 | WordPdfExporter | testWritesPaginatedPDF | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWritesPaginatedPDF` |
| 74 | WordPdfExporter | testEmptyDocumentIsRejected | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEmptyDocumentIsRejected` |
| 75 | WordPdfExporterCoverage | testExportErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testExportErrorDescriptions` |
| 76 | WordPdfExporterCoverage | testAttributedDocumentReadsGenuineDocx | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testAttributedDocumentReadsGenuineDocx` |
| 77 | WordPdfExporterCoverage | testAttributedDocumentRejectsNonDocx | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAttributedDocumentRejectsNonDocx` |
| 78 | WordPdfExporterCoverage | testAttributedDocumentRejectsMissingFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testAttributedDocumentRejectsMissingFile` |
| 79 | WordPdfExporterCoverage | testWriteRejectsEmptyAttributedString | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWriteRejectsEmptyAttributedString` |
| 80 | WordPdfExporterCoverage | testWriteReportsUncreatableDestination | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWriteReportsUncreatableDestination` |
| 81 | WordPdfExporterCoverage | testWritePaginatesLongContent | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWritePaginatesLongContent` |

> 说明：全部 **81 条场景**对应 `Tests/` 下的真实测试声明（`DocxTestSupport.swift` 为测试支撑文件，不计入测试文件数），改动测试时须同步本表。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（35 条）
- **P1**: 其余功能性用例（20 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（26 条）

## 跨平台说明

- Package 声明: macOS 14+
- 81 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiPluginDocxEditor
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
