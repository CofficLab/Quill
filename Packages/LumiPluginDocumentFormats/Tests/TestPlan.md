# TestPlan — PluginDocumentFormats

## 包概述

PluginDocumentFormats 是 Quill 的「轻量格式」插件包：统一承载纯文本、ODT、HTML、RTF、PDF 五类格式的文档模型、对外的「当前文档」读写入口、四个 Agent 工具（按行读 / 整篇改写 / 按块读 / 按块改写）、贡献给 Agent 的编辑规则、插件注册与主内容区视图；ODT / HTML / RTF 另有各自的块级解析与写回实现。

平台: macOS 14+
测试文件: 12 个，用例总数: 146

核心组件（源码目录）:
- `PluginDocumentFormats/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `FormatAgentRules`（internal，`AgentRuleContributing`）
- `DocumentBlock`（public：`index` / `text` / `level` / `tag`）
- `FormatBlocks`（internal，ODT / HTML / RTF 块读写）
- `FormatDocumentAccess`（internal：`Snapshot`、`AccessError`、`snapshot()` / `currentURL()` / `noDocumentError()` / `replaceWholeText(with:)` / `mutate(_:)`）
- `FormatDocumentStore`（public final class：`Document`、`Loaded`、打开 / 激活 / 关闭 / 重载 / 最近列表）
- `FormatKind`（public：`plainText` / `odt` / `html` / `rtf` / `pdf`，含 `displayName` / `supportedExtensions` / `entryIcon` / `emptyHint` / `blockNoun`）
- `FormatDisplayLoader`（internal，各格式的预览文本提取）
- `FormatLoadError`（internal）
- `FormatPlugin`（public final class，`SuperPlugin`）
- `FormatToolConfig`（internal，工具命名与块名词配置）
- `LineDocumentReadTool` / `WholeTextReplaceTool` / `BlockReadTool` / `BlockReplaceTool`（internal，`SuperAgentTool`）
- `FormatToolError`（internal）
- `FormatWorkspaceView`（public SwiftUI `View`）
- `FormatTabStrip`（internal SwiftUI `View`）
- `FormatFilePicker`（internal）
- `HtmlBlock` / `HtmlError` / `HtmlDocument`（public）
- `PdfReaderPlugin`（public final class，`SuperPlugin`）
- `PdfReadDocumentTool`（internal，`SuperAgentTool`）
- `PdfToolError`（internal）
- `PdfWorkspaceView`（public SwiftUI `View`）
- `RtfParagraph` / `RtfError` / `RtfDocument`（public）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **DocumentFormats**（10 条）：由 `testParsesBlocksAndSkipsScript`、`testReplaceKeepsAttributesAndOtherBlocks`、`testReplaceRejectsOutOfRange` 等用例锁定；覆盖 HTML 块解析与跳过脚本、RTF 段落解析与前缀保留式替换、非法 RTF 拒绝与转义、整篇改写的备份与重载，以及未变化内容拒绝。
- **FormatAgentRulesCoverage**（3 条）：由 `testEveryKindContributesExactlyOneRule`、`testRuleContentMentionsFormatSpecificDiscipline`、`testProviderIDIsExposed` 等用例锁定；覆盖每种格式恰好贡献一条规则、规则正文覆盖格式专属纪律与 providerID 命名空间。
- **FormatBlocksCoverage**（9 条）：由 `testOdtBlocksCarryHeadingTagAndLevel`、`testReplaceOdtWritesFileAndReportsMessage`、`testOdtBlocksPropagateOutOfRange` 等用例锁定；覆盖 ODT / HTML / RTF 三类块在工具层的标签与标题级别表示、替换时的写盘与返回消息，以及越界与底层错误的透传。
- **FormatDocumentAccessCoverage**（15 条）：由 `testAccessErrorDescriptions`、`testSnapshotAndCurrentURLWithoutDocument`、`testSnapshotAndCurrentURLWithDocument` 等用例锁定；覆盖访问错误文案、快照与当前 URL、整篇改写与 mutate 的五道写入校验（无文档 / 超限 / 外部改动 / 写入失败 / 未知日期），以及备份裁剪到 15 份与同名覆盖。
- **FormatDocumentStoreCoverage**（20 条）：由 `testDocumentDerivedProperties`、`testSupportedExtensionsComesFromKind`、`testOpenRejectsUnsupportedExtension` 等用例锁定；覆盖文档派生属性、扩展名来自格式类型、打开 / 重开 / 激活 / 关闭 / 重载的状态迁移，以及最近列表的落盘、过滤、损坏忽略、上限 12 条与无 URL 时纯内存。
- **FormatKindCoverage**（12 条）：由 `testEveryKindExposesDistinctMetadata`、`testPlainTextReadsUTF8`、`testPlainTextFallsBackToUTF16` 等用例锁定；覆盖五种格式的元数据互斥、纯文本的 UTF-8 / UTF-16 回退与超限拒绝、各格式预览文本拼接，以及 PDF 页数与非 PDF 拒绝。
- **FormatPluginLifecycle**（10 条）：由 `testFormatPluginMetadataForEveryKind`、`testFormatPluginBootRegistersToolsRulesAndEntry`、`testFormatPluginBootForEveryKindRegistersBothTools` 等用例锁定；覆盖五种格式插件的元数据、启动时注册工具 / 规则 / 活动栏入口、激活与停用循环、外部文件打开与最近列表，以及缺少 Provider 时仍可启动。
- **FormatToolsCoverage**（17 条）：由 `testLineReadToolMetadata`、`testLineReadToolExecuteDefaultsAndClamping`、`testLineReadToolShowsUnknownModifiedDateWhenFileMissing` 等用例锁定；覆盖四个工具的元数据、行号夹取与缺失修改时间、整篇改写落盘与空内容、按块读取的标签 / 截断 / 分页 / 预算耗尽、按块改写经访问层写入，以及非法参数与无文档的拒绝。
- **FormatViewsCoverage**（8 条）：由 `testWorkspaceEmptyStateForEveryKind`、`testWorkspaceRendersActiveDocument`、`testWorkspaceRendersEmptyDocumentPlaceholder` 等用例锁定；覆盖工作区空态、活动文档与空文档占位、标签条的多文档与无文档，以及 PDF 工作区的空态、文档渲染与同一文档复用视图。
- **HtmlDocumentCoverage**（14 条）：由 `testErrorDescriptions`、`testInitFromFileRejectsMissingFile`、`testInitRejectsEmptyData` 等用例锁定；覆盖错误文案、载入失败、块标签与跳过标签的收集、`<pre>` 空白裁剪、body 内跳过标签不编号、根级块不收集、嵌套容器遍历、越界拒绝、属性保留式替换与保存往返。
- **PdfReaderToolCoverage**（5 条）：由 `testToolMetadata`、`testExecuteReadsPagesAndClampsArguments`、`testExecuteReportsPagesWithoutText` 等用例锁定；覆盖读取工具元数据、页码夹取、无文本页的回报，以及无文档与非 PDF 文件的拒绝。
- **RtfDocumentCoverage**（23 条）：由 `testErrorDescriptions`、`testInitFromFileRejectsMissingFile`、`testInitFromFileFallsBackForNonUTF8Bytes` 等用例锁定；覆盖错误文案、载入失败与非 UTF-8 回退、保存往返、转义字符类、非 RTF 拒绝、空文档与无 `\par` 的段落兜底、十六进制与符号转义、控制字 / 行 / 制表 / Unicode、Unicode 跳过计数与越界码点、目标组跳过、尾随反斜杠、回车换行忽略、空段落保留与替换边界。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | DocumentFormats | testParsesBlocksAndSkipsScript | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testParsesBlocksAndSkipsScript` |
| 2 | DocumentFormats | testReplaceKeepsAttributesAndOtherBlocks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceKeepsAttributesAndOtherBlocks` |
| 3 | DocumentFormats | testReplaceRejectsOutOfRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceRejectsOutOfRange` |
| 4 | DocumentFormats | testParsesParagraphsAndSkipsFontTable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testParsesParagraphsAndSkipsFontTable` |
| 5 | DocumentFormats | testReplaceKeepsParagraphPrefixAndOtherParagraphs | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceKeepsParagraphPrefixAndOtherParagraphs` |
| 6 | DocumentFormats | testReplaceSecondParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceSecondParagraph` |
| 7 | DocumentFormats | testInvalidDocumentIsRejected | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInvalidDocumentIsRejected` |
| 8 | DocumentFormats | testEscapeHandlesSpecialCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEscapeHandlesSpecialCharacters` |
| 9 | DocumentFormats | testReplaceWholeTextWritesBackupAndReloads | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextWritesBackupAndReloads` |
| 10 | DocumentFormats | testReplaceWholeTextRejectsUnchangedContent | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextRejectsUnchangedContent` |
| 11 | FormatAgentRulesCoverage | testEveryKindContributesExactlyOneRule | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEveryKindContributesExactlyOneRule` |
| 12 | FormatAgentRulesCoverage | testRuleContentMentionsFormatSpecificDiscipline | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRuleContentMentionsFormatSpecificDiscipline` |
| 13 | FormatAgentRulesCoverage | testProviderIDIsExposed | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testProviderIDIsExposed` |
| 14 | FormatBlocksCoverage | testOdtBlocksCarryHeadingTagAndLevel | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testOdtBlocksCarryHeadingTagAndLevel` |
| 15 | FormatBlocksCoverage | testReplaceOdtWritesFileAndReportsMessage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceOdtWritesFileAndReportsMessage` |
| 16 | FormatBlocksCoverage | testOdtBlocksPropagateOutOfRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOdtBlocksPropagateOutOfRange` |
| 17 | FormatBlocksCoverage | testHtmlBlocksCarryTagAndHeadingLevel | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testHtmlBlocksCarryTagAndHeadingLevel` |
| 18 | FormatBlocksCoverage | testReplaceHtmlReportsTagAndKeepsAttributes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceHtmlReportsTagAndKeepsAttributes` |
| 19 | FormatBlocksCoverage | testReplaceHtmlUsesFallbackTagForUnknownIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceHtmlUsesFallbackTagForUnknownIndex` |
| 20 | FormatBlocksCoverage | testRtfBlocksAreAlwaysParagraphs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRtfBlocksAreAlwaysParagraphs` |
| 21 | FormatBlocksCoverage | testReplaceRtfKeepsControlWordsAndReportsMessage | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceRtfKeepsControlWordsAndReportsMessage` |
| 22 | FormatBlocksCoverage | testRtfBlocksPropagateErrors | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRtfBlocksPropagateErrors` |
| 23 | FormatDocumentAccessCoverage | testAccessErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAccessErrorDescriptions` |
| 24 | FormatDocumentAccessCoverage | testSnapshotAndCurrentURLWithoutDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSnapshotAndCurrentURLWithoutDocument` |
| 25 | FormatDocumentAccessCoverage | testSnapshotAndCurrentURLWithDocument | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSnapshotAndCurrentURLWithDocument` |
| 26 | FormatDocumentAccessCoverage | testReplaceWholeTextRejectsMissingDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextRejectsMissingDocument` |
| 27 | FormatDocumentAccessCoverage | testReplaceWholeTextRejectsOversizedContent | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextRejectsOversizedContent` |
| 28 | FormatDocumentAccessCoverage | testReplaceWholeTextRejectsExternalChange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextRejectsExternalChange` |
| 29 | FormatDocumentAccessCoverage | testReplaceWholeTextReportsWriteFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextReportsWriteFailure` |
| 30 | FormatDocumentAccessCoverage | testReplaceWholeTextCountsLinesAndBacksUp | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextCountsLinesAndBacksUp` |
| 31 | FormatDocumentAccessCoverage | testReplaceWholeTextSkipsExternalCheckWhenDatesAreUnknown | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceWholeTextSkipsExternalCheckWhenDatesAreUnknown` |
| 32 | FormatDocumentAccessCoverage | testMutateRejectsMissingDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateRejectsMissingDocument` |
| 33 | FormatDocumentAccessCoverage | testMutateRejectsExternalChangeBeforeRunningOperation | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateRejectsExternalChangeBeforeRunningOperation` |
| 34 | FormatDocumentAccessCoverage | testMutateAppliesOperationReloadsAndAppendsBackupName | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateAppliesOperationReloadsAndAppendsBackupName` |
| 35 | FormatDocumentAccessCoverage | testMutateSkipsExternalCheckWhenDiskDateDisappears | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMutateSkipsExternalCheckWhenDiskDateDisappears` |
| 36 | FormatDocumentAccessCoverage | testBackupsArePrunedToFifteen | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBackupsArePrunedToFifteen` |
| 37 | FormatDocumentAccessCoverage | testBackupOverwritesExistingDestinationWithSameName | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBackupOverwritesExistingDestinationWithSameName` |
| 38 | FormatDocumentStoreCoverage | testDocumentDerivedProperties | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testDocumentDerivedProperties` |
| 39 | FormatDocumentStoreCoverage | testSupportedExtensionsComesFromKind | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testSupportedExtensionsComesFromKind` |
| 40 | FormatDocumentStoreCoverage | testOpenRejectsUnsupportedExtension | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenRejectsUnsupportedExtension` |
| 41 | FormatDocumentStoreCoverage | testOpenAcceptsUppercaseExtension | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOpenAcceptsUppercaseExtension` |
| 42 | FormatDocumentStoreCoverage | testOpenReportsLoaderFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testOpenReportsLoaderFailure` |
| 43 | FormatDocumentStoreCoverage | testReopeningUpdatesExistingDocumentInsteadOfAppending | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReopeningUpdatesExistingDocumentInsteadOfAppending` |
| 44 | FormatDocumentStoreCoverage | testActivateOpensUnknownURLAndSwitchesKnownURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActivateOpensUnknownURLAndSwitchesKnownURL` |
| 45 | FormatDocumentStoreCoverage | testActiveDocumentFallsBackToFirstWhenIDIsStale | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testActiveDocumentFallsBackToFirstWhenIDIsStale` |
| 46 | FormatDocumentStoreCoverage | testActiveDocumentIsNilWhenNoDocuments | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testActiveDocumentIsNilWhenNoDocuments` |
| 47 | FormatDocumentStoreCoverage | testCloseSelectsNeighbourOrLast | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseSelectsNeighbourOrLast` |
| 48 | FormatDocumentStoreCoverage | testCloseLastDocumentOfManyFallsBackToPrevious | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCloseLastDocumentOfManyFallsBackToPrevious` |
| 49 | FormatDocumentStoreCoverage | testReloadRefreshesTextAndModificationDate | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReloadRefreshesTextAndModificationDate` |
| 50 | FormatDocumentStoreCoverage | testReloadIgnoresUnknownURLAndFailingLoader | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReloadIgnoresUnknownURLAndFailingLoader` |
| 51 | FormatDocumentStoreCoverage | testModificationDateOfMissingFileIsNil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testModificationDateOfMissingFileIsNil` |
| 52 | FormatDocumentStoreCoverage | testRecentsArePersistedAndFilteredOnLoad | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsArePersistedAndFilteredOnLoad` |
| 53 | FormatDocumentStoreCoverage | testCorruptRecentsFileIsIgnored | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testCorruptRecentsFileIsIgnored` |
| 54 | FormatDocumentStoreCoverage | testRecentsAreCappedAtTwelve | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRecentsAreCappedAtTwelve` |
| 55 | FormatDocumentStoreCoverage | testTouchRecentMovesEntryToFrontWithoutDuplicates | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTouchRecentMovesEntryToFrontWithoutDuplicates` |
| 56 | FormatDocumentStoreCoverage | testRemoveRecentPersists | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRemoveRecentPersists` |
| 57 | FormatDocumentStoreCoverage | testStoreWithoutRecentsURLNeverWritesFiles | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testStoreWithoutRecentsURLNeverWritesFiles` |
| 58 | FormatKindCoverage | testEveryKindExposesDistinctMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEveryKindExposesDistinctMetadata` |
| 59 | FormatKindCoverage | testPlainTextReadsUTF8 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPlainTextReadsUTF8` |
| 60 | FormatKindCoverage | testPlainTextFallsBackToUTF16 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPlainTextFallsBackToUTF16` |
| 61 | FormatKindCoverage | testPlainTextRejectsUnknownEncoding | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPlainTextRejectsUnknownEncoding` |
| 62 | FormatKindCoverage | testPlainTextRejectsMissingFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPlainTextRejectsMissingFile` |
| 63 | FormatKindCoverage | testPlainTextRejectsOversizedFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPlainTextRejectsOversizedFile` |
| 64 | FormatKindCoverage | testOdtDisplayLoaderPrefixesHeadings | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testOdtDisplayLoaderPrefixesHeadings` |
| 65 | FormatKindCoverage | testHtmlDisplayLoaderJoinsBlocks | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testHtmlDisplayLoaderJoinsBlocks` |
| 66 | FormatKindCoverage | testRtfDisplayLoaderJoinsParagraphs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testRtfDisplayLoaderJoinsParagraphs` |
| 67 | FormatKindCoverage | testPdfDisplayLoaderReportsPageCount | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPdfDisplayLoaderReportsPageCount` |
| 68 | FormatKindCoverage | testPdfDisplayLoaderRejectsNonPdf | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPdfDisplayLoaderRejectsNonPdf` |
| 69 | FormatKindCoverage | testOptionalUnwrapThrowsOnNil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOptionalUnwrapThrowsOnNil` |
| 70 | FormatPluginLifecycle | testFormatPluginMetadataForEveryKind | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFormatPluginMetadataForEveryKind` |
| 71 | FormatPluginLifecycle | testFormatPluginBootRegistersToolsRulesAndEntry | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFormatPluginBootRegistersToolsRulesAndEntry` |
| 72 | FormatPluginLifecycle | testFormatPluginBootForEveryKindRegistersBothTools | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFormatPluginBootForEveryKindRegistersBothTools` |
| 73 | FormatPluginLifecycle | testFormatPluginActivationAndDeactivationCycle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFormatPluginActivationAndDeactivationCycle` |
| 74 | FormatPluginLifecycle | testFormatPluginOpensExternalFileAndReportsRecents | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFormatPluginOpensExternalFileAndReportsRecents` |
| 75 | FormatPluginLifecycle | testFormatPluginBootWithoutProvidersStillSucceeds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testFormatPluginBootWithoutProvidersStillSucceeds` |
| 76 | FormatPluginLifecycle | testPdfReaderPluginMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPdfReaderPluginMetadata` |
| 77 | FormatPluginLifecycle | testPdfReaderPluginBootRegistersReadOnlyTool | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPdfReaderPluginBootRegistersReadOnlyTool` |
| 78 | FormatPluginLifecycle | testPdfReaderPluginOpensPdfAndRejectsOthers | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPdfReaderPluginOpensPdfAndRejectsOthers` |
| 79 | FormatPluginLifecycle | testPdfReaderPluginBootWithoutProvidersStillSucceeds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testPdfReaderPluginBootWithoutProvidersStillSucceeds` |
| 80 | FormatToolsCoverage | testLineReadToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testLineReadToolMetadata` |
| 81 | FormatToolsCoverage | testLineReadToolExecuteDefaultsAndClamping | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLineReadToolExecuteDefaultsAndClamping` |
| 82 | FormatToolsCoverage | testLineReadToolShowsUnknownModifiedDateWhenFileMissing | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLineReadToolShowsUnknownModifiedDateWhenFileMissing` |
| 83 | FormatToolsCoverage | testLineReadToolThrowsWithoutDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testLineReadToolThrowsWithoutDocument` |
| 84 | FormatToolsCoverage | testWholeTextReplaceToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testWholeTextReplaceToolMetadata` |
| 85 | FormatToolsCoverage | testWholeTextReplaceToolWritesFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWholeTextReplaceToolWritesFile` |
| 86 | FormatToolsCoverage | testWholeTextReplaceToolWritesEmptyContentAsZeroLines | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testWholeTextReplaceToolWritesEmptyContentAsZeroLines` |
| 87 | FormatToolsCoverage | testWholeTextReplaceToolRejectsMissingOrMistypedContent | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testWholeTextReplaceToolRejectsMissingOrMistypedContent` |
| 88 | FormatToolsCoverage | testBlockReadToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBlockReadToolMetadata` |
| 89 | FormatToolsCoverage | testBlockReadToolExecuteLabelsTruncatesAndPages | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBlockReadToolExecuteLabelsTruncatesAndPages` |
| 90 | FormatToolsCoverage | testBlockReadToolStopsWhenBudgetExhausted | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBlockReadToolStopsWhenBudgetExhausted` |
| 91 | FormatToolsCoverage | testBlockReadToolPropagatesLoaderErrorAndNoDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBlockReadToolPropagatesLoaderErrorAndNoDocument` |
| 92 | FormatToolsCoverage | testBlockReplaceToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testBlockReplaceToolMetadata` |
| 93 | FormatToolsCoverage | testBlockReplaceToolExecuteMutatesThroughAccess | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBlockReplaceToolExecuteMutatesThroughAccess` |
| 94 | FormatToolsCoverage | testBlockReplaceToolRejectsInvalidArguments | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBlockReplaceToolRejectsInvalidArguments` |
| 95 | FormatToolsCoverage | testBlockReplaceToolThrowsWithoutDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBlockReplaceToolThrowsWithoutDocument` |
| 96 | FormatToolsCoverage | testFormatToolErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testFormatToolErrorDescriptions` |
| 97 | FormatViewsCoverage | testWorkspaceEmptyStateForEveryKind | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testWorkspaceEmptyStateForEveryKind` |
| 98 | FormatViewsCoverage | testWorkspaceRendersActiveDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testWorkspaceRendersActiveDocument` |
| 99 | FormatViewsCoverage | testWorkspaceRendersEmptyDocumentPlaceholder | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testWorkspaceRendersEmptyDocumentPlaceholder` |
| 100 | FormatViewsCoverage | testTabStripRendersMultipleTabs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testTabStripRendersMultipleTabs` |
| 101 | FormatViewsCoverage | testTabStripRendersWithoutDocuments | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testTabStripRendersWithoutDocuments` |
| 102 | FormatViewsCoverage | testPdfWorkspaceEmptyState | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPdfWorkspaceEmptyState` |
| 103 | FormatViewsCoverage | testPdfWorkspaceRendersDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPdfWorkspaceRendersDocument` |
| 104 | FormatViewsCoverage | testPdfWorkspaceReusesViewForSameDocument | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testPdfWorkspaceReusesViewForSameDocument` |
| 105 | HtmlDocumentCoverage | testErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testErrorDescriptions` |
| 106 | HtmlDocumentCoverage | testInitFromFileRejectsMissingFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitFromFileRejectsMissingFile` |
| 107 | HtmlDocumentCoverage | testInitRejectsEmptyData | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitRejectsEmptyData` |
| 108 | HtmlDocumentCoverage | testRichDocumentCoversBlockAndSkipTags | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRichDocumentCoversBlockAndSkipTags` |
| 109 | HtmlDocumentCoverage | testPreTrimsSurroundingWhitespaceOnly | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreTrimsSurroundingWhitespaceOnly` |
| 110 | HtmlDocumentCoverage | testSkipTagsInsideBodyAreNeverNumbered | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSkipTagsInsideBodyAreNeverNumbered` |
| 111 | HtmlDocumentCoverage | testRootLevelBlockElementIsNotCollected | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRootLevelBlockElementIsNotCollected` |
| 112 | HtmlDocumentCoverage | testEmptyBodyYieldsNoBlocks | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyBodyYieldsNoBlocks` |
| 113 | HtmlDocumentCoverage | testNestedContainersAreTraversed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNestedContainersAreTraversed` |
| 114 | HtmlDocumentCoverage | testReplaceRejectsOutOfRangeIndexes | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceRejectsOutOfRangeIndexes` |
| 115 | HtmlDocumentCoverage | testReplaceUpdatesBlocksAndKeepsAttributes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceUpdatesBlocksAndKeepsAttributes` |
| 116 | HtmlDocumentCoverage | testReplaceUpdatesHeadingLevel | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceUpdatesHeadingLevel` |
| 117 | HtmlDocumentCoverage | testReplaceWithEmptyStringClearsBlock | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReplaceWithEmptyStringClearsBlock` |
| 118 | HtmlDocumentCoverage | testSaveRoundTripsAndReportsFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSaveRoundTripsAndReportsFailure` |
| 119 | PdfReaderToolCoverage | testToolMetadata | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testToolMetadata` |
| 120 | PdfReaderToolCoverage | testExecuteReadsPagesAndClampsArguments | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExecuteReadsPagesAndClampsArguments` |
| 121 | PdfReaderToolCoverage | testExecuteReportsPagesWithoutText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testExecuteReportsPagesWithoutText` |
| 122 | PdfReaderToolCoverage | testExecuteThrowsWithoutDocument | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExecuteThrowsWithoutDocument` |
| 123 | PdfReaderToolCoverage | testExecuteThrowsWhenFileIsNotAPdf | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testExecuteThrowsWhenFileIsNotAPdf` |
| 124 | RtfDocumentCoverage | testErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testErrorDescriptions` |
| 125 | RtfDocumentCoverage | testInitFromFileRejectsMissingFile | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitFromFileRejectsMissingFile` |
| 126 | RtfDocumentCoverage | testInitFromFileFallsBackForNonUTF8Bytes | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitFromFileFallsBackForNonUTF8Bytes` |
| 127 | RtfDocumentCoverage | testSaveRoundTripsAndReportsFailure | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSaveRoundTripsAndReportsFailure` |
| 128 | RtfDocumentCoverage | testEscapeCoversEveryCharacterClass | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testEscapeCoversEveryCharacterClass` |
| 129 | RtfDocumentCoverage | testRejectsNonRtfText | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsNonRtfText` |
| 130 | RtfDocumentCoverage | testEmptyDocumentStillYieldsOneParagraph | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyDocumentStillYieldsOneParagraph` |
| 131 | RtfDocumentCoverage | testTextWithoutParIsOneParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextWithoutParIsOneParagraph` |
| 132 | RtfDocumentCoverage | testHexAndSymbolEscapes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHexAndSymbolEscapes` |
| 133 | RtfDocumentCoverage | testControlWordsLineTabAndUnicode | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testControlWordsLineTabAndUnicode` |
| 134 | RtfDocumentCoverage | testUnicodeSkipCountConsumesFallbackCharacters | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUnicodeSkipCountConsumesFallbackCharacters` |
| 135 | RtfDocumentCoverage | testUnicodeSkipDefaultConsumesOneFallback | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testUnicodeSkipDefaultConsumesOneFallback` |
| 136 | RtfDocumentCoverage | testUnicodeRejectsOutOfRangeCodePoint | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testUnicodeRejectsOutOfRangeCodePoint` |
| 137 | RtfDocumentCoverage | testUnicodeWithoutParameterIsIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testUnicodeWithoutParameterIsIgnored` |
| 138 | RtfDocumentCoverage | testNegativeControlWordParameterAndTrailingSpace | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNegativeControlWordParameterAndTrailingSpace` |
| 139 | RtfDocumentCoverage | testSkipsKnownDestinationGroups | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSkipsKnownDestinationGroups` |
| 140 | RtfDocumentCoverage | testSkippedGroupHandlesNestedBracesAndEscapes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSkippedGroupHandlesNestedBracesAndEscapes` |
| 141 | RtfDocumentCoverage | testTrailingBackslashAtEndOfSource | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTrailingBackslashAtEndOfSource` |
| 142 | RtfDocumentCoverage | testCarriageReturnsAndNewlinesAreIgnored | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testCarriageReturnsAndNewlinesAreIgnored` |
| 143 | RtfDocumentCoverage | testEmptyParagraphsArePreserved | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEmptyParagraphsArePreserved` |
| 144 | RtfDocumentCoverage | testGroupBracesInsideParagraphAreIgnored | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testGroupBracesInsideParagraphAreIgnored` |
| 145 | RtfDocumentCoverage | testReplaceRejectsOutOfRangeIndexes | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceRejectsOutOfRangeIndexes` |
| 146 | RtfDocumentCoverage | testReplaceKeepsSurroundingSourceIntact | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceKeepsSurroundingSourceIntact` |

> 说明：全部 **146 条场景**对应 `Tests/` 下的真实测试声明（`FormatTestSupport.swift` 为测试支撑文件，不计入测试文件数），改动测试时须同步本表。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（59 条）
- **P1**: 其余功能性用例（45 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（42 条）

## 跨平台说明

- Package 声明: macOS 14+
- 146 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiPluginDocumentFormats
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
