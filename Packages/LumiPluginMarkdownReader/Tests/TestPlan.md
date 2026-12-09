# TestPlan — PluginMarkdownReader

## 包概述

PluginMarkdownReader 是 Quill（macOS 应用）里的 Markdown 阅读器插件包：提供文档模型（打开 / 当前文档 / 最近打开）、对外的「当前文档」读写入口、两个 Agent 工具（`read_markdown_document` / `replace_markdown_document`）、贡献给 Agent 的编辑规则，以及插件注册与阅读器主内容区视图。

平台: macOS 14+
测试文件: 6 个，用例总数: 97

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `MarkdownDocumentAccess`（internal：`Snapshot`、`AccessError`、`snapshot()`、`replaceDocument(with:)`）
- `ReadDocumentTool`（internal，`SuperAgentTool`）
- `ReplaceDocumentTool`（internal，`SuperAgentTool`）
- `MarkdownReaderAgentRules`（internal，`AgentRuleContributing`）
- `MarkdownReaderModel`（public：`Document`、`supportedExtensions`、`open` / `activate` / `close` / `reloadActiveDocument` / `removeRecent`）
- `MarkdownReaderPlugin`（public：`id` / `order` / `metadata` / `activityBarItemID` / `supportedFileExtensions` / `onBoot` / `onReady` / `onShutdown`）
- `MarkdownReaderWorkspaceView`（public SwiftUI `View`）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **MarkdownReaderModel**（31 条）：由 `supportedExtensionsAreFixed`、`freshModelIsEmpty`、`openRejectsUnsupportedExtension`、`openAcceptsUppercaseExtension` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MarkdownDocumentAccess**（17 条）：由 `snapshotIsNilWithoutDocument`、`snapshotMirrorsActiveDocument`、`snapshotLineCountIsZeroForEmptyText`、`snapshotKeepsNilModificationDate` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MarkdownDocumentTools**（22 条）：由 `readToolMetadata`、`readToolDescriptionsPerLanguage`、`readToolInputSchemaPerLanguage`、`readToolDisplayDescription` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MarkdownReaderAgentRules**（5 条）：由 `contributesSingleRule`、`ruleIDIsNamespaced`、`ruleContentCoversEditingDiscipline`、`rulesAggregateThroughRegistry` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MarkdownReaderPlugin**（17 条）：由 `pluginMetadataIsStable`、`bootRegistersActivityBarEntry`、`bootRegistersAgentTools`、`bootRegistersAgentRules` 等用例锁定；改动该模块时优先跑对应测试文件。
- **MarkdownReaderWorkspaceView**（5 条）：由 `bodyBuildsEmptyState`、`bodyBuildsDocumentBody`、`bodyBuildsTabStripForEveryDocument`、`bodyFallsBackToEmptyStateAfterClosing` 等用例锁定；改动该模块时优先跑对应测试文件。

补充约定：

- **写入安全**：`replaceDocument` 必须依次校验「有文档 → 内容有变化 → 不超过 2 MB → 磁盘 mtime 未被外部改动（容差 1 秒）」，再备份、原子写入、重新载入模型；备份目录只保留最新 15 份。
- **只读工具**：`read_markdown_document` 固定 `.safe` + `.parallelReadOnly`；`replace_markdown_document` 固定 `.high` + `requiresExplicitApproval == true` + `.serialSideEffect`。
- **Agent 规则**：只贡献一条规则，ID 为 `<providerID>.document-editing`。
- **最近列表**：最多保留 12 条、最新的在前、落盘后能被新模型读回，读取时丢弃磁盘上已不存在的路径。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | MarkdownReaderModel | supportedExtensionsAreFixed | 支持的扩展名集合固定为五种 Markdown 变体 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `supportedExtensionsAreFixed` |
| 2 | MarkdownReaderModel | freshModelIsEmpty | 新建模型没有任何文档、最近记录与错误 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `freshModelIsEmpty` |
| 3 | MarkdownReaderModel | openRejectsUnsupportedExtension | 不受支持的扩展名直接拒绝且不产生错误文案 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openRejectsUnsupportedExtension` |
| 4 | MarkdownReaderModel | openAcceptsUppercaseExtension | 扩展名匹配忽略大小写 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openAcceptsUppercaseExtension` |
| 5 | MarkdownReaderModel | openReportsUnreadableFile | 读取失败时记录错误文案并返回 false | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openReportsUnreadableFile` |
| 6 | MarkdownReaderModel | openLoadsTextAndMetadata | 打开成功后载入正文、标题、父目录与修改时间 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openLoadsTextAndMetadata` |
| 7 | MarkdownReaderModel | openTwiceRefreshesWithoutDuplicating | 重复打开同一文件只刷新内容，不产生重复条目 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openTwiceRefreshesWithoutDuplicating` |
| 8 | MarkdownReaderModel | openClearsPreviousError | 成功打开会清除上一次的错误文案 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openClearsPreviousError` |
| 9 | MarkdownReaderModel | openFallsBackToNonUTF8Encoding | 非 UTF-8 文本回退到系统编码识别而不是判为读取失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `openFallsBackToNonUTF8Encoding` |
| 10 | MarkdownReaderModel | openFailsForGB18030WithoutBOM | 无 BOM 的 GB18030 文本仍然读取失败（当前行为） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `openFailsForGB18030WithoutBOM` |
| 11 | MarkdownReaderModel | modificationDateIsNilForMissingFile | 不存在的路径没有修改时间 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `modificationDateIsNilForMissingFile` |
| 12 | MarkdownReaderModel | activeDocumentFallsBackToFirstDocument | 未选中或选中未知文档时回退到第一个文档 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeDocumentFallsBackToFirstDocument` |
| 13 | MarkdownReaderModel | activateSelectsOpenDocument | 激活已打开文档会切换选中项并刷新最近列表 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activateSelectsOpenDocument` |
| 14 | MarkdownReaderModel | activateUnknownURLOpensIt | 激活未打开的 URL 会走打开流程 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activateUnknownURLOpensIt` |
| 15 | MarkdownReaderModel | closeActiveDocumentSelectsNext | 关闭当前文档后选中项落到后一个文档 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `closeActiveDocumentSelectsNext` |
| 16 | MarkdownReaderModel | closeTrailingActiveDocumentFallsBackToLast | 关闭末尾的当前文档回退到最后一个文档 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `closeTrailingActiveDocumentFallsBackToLast` |
| 17 | MarkdownReaderModel | closeLastDocumentClearsSelection | 关闭最后一个文档后选中项清空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `closeLastDocumentClearsSelection` |
| 18 | MarkdownReaderModel | closeNonActiveDocumentKeepsSelection | 关闭非当前文档不影响选中项 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `closeNonActiveDocumentKeepsSelection` |
| 19 | MarkdownReaderModel | closeUnknownURLIsNoOp | 关闭未打开的 URL 是空操作 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `closeUnknownURLIsNoOp` |
| 20 | MarkdownReaderModel | reloadActiveDocumentPicksUpDiskChanges | 重新载入当前文档会读取磁盘上的最新内容 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reloadActiveDocumentPicksUpDiskChanges` |
| 21 | MarkdownReaderModel | reloadWithoutSelectionIsNoOp | 没有选中项时重新载入是空操作 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reloadWithoutSelectionIsNoOp` |
| 22 | MarkdownReaderModel | reloadWithUnknownSelectionIsNoOp | 选中项指向未知文档时重新载入是空操作 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reloadWithUnknownSelectionIsNoOp` |
| 23 | MarkdownReaderModel | recentsPersistAcrossModels | 最近列表落盘后可以被新模型读回 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `recentsPersistAcrossModels` |
| 24 | MarkdownReaderModel | recentsAreLimitedToTwelve | 最近列表最多保留 12 条，最新的排在最前 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `recentsAreLimitedToTwelve` |
| 25 | MarkdownReaderModel | removeRecentDropsEntryAndPersists | 移除单条最近记录会同时更新落盘内容 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeRecentDropsEntryAndPersists` |
| 26 | MarkdownReaderModel | removeUnknownRecentIsNoOp | 移除不存在的最近记录是空操作 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeUnknownRecentIsNoOp` |
| 27 | MarkdownReaderModel | loadRecentsDropsMissingFiles | 读取最近列表时丢弃磁盘上已不存在的路径 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `loadRecentsDropsMissingFiles` |
| 28 | MarkdownReaderModel | loadRecentsIgnoresCorruptFile | 最近列表文件损坏时保持空列表 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `loadRecentsIgnoresCorruptFile` |
| 29 | MarkdownReaderModel | loadRecentsIgnoresMissingFile | 最近列表文件不存在时保持空列表 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `loadRecentsIgnoresMissingFile` |
| 30 | MarkdownReaderModel | recentsStayInMemoryWithoutFileURL | 没有落盘位置时最近列表只保留在内存 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `recentsStayInMemoryWithoutFileURL` |
| 31 | MarkdownReaderModel | saveRecentsCreatesIntermediateDirectories | 落盘时会按需创建中间目录 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `saveRecentsCreatesIntermediateDirectories` |
| 32 | MarkdownDocumentAccess | snapshotIsNilWithoutDocument | 没有打开文档时快照为空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `snapshotIsNilWithoutDocument` |
| 33 | MarkdownDocumentAccess | snapshotMirrorsActiveDocument | 快照镜像当前文档的路径、正文与修改时间 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `snapshotMirrorsActiveDocument` |
| 34 | MarkdownDocumentAccess | snapshotLineCountIsZeroForEmptyText | 空正文的行数为 0 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snapshotLineCountIsZeroForEmptyText` |
| 35 | MarkdownDocumentAccess | snapshotKeepsNilModificationDate | 没有修改时间时快照的修改时间为空 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `snapshotKeepsNilModificationDate` |
| 36 | MarkdownDocumentAccess | errorDescriptionsCoverEveryCase | 每种访问错误都有面向用户的文案 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `errorDescriptionsCoverEveryCase` |
| 37 | MarkdownDocumentAccess | replaceThrowsWhenNoDocumentIsOpen | 没有打开文档时拒绝替换 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceThrowsWhenNoDocumentIsOpen` |
| 38 | MarkdownDocumentAccess | replaceRejectsIdenticalContent | 内容与当前文档一致时拒绝写入 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceRejectsIdenticalContent` |
| 39 | MarkdownDocumentAccess | replaceRejectsOversizedContent | 超过 2 MB 的内容被拒绝 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replaceRejectsOversizedContent` |
| 40 | MarkdownDocumentAccess | replaceAcceptsContentAtTheLimit | 恰好 2 MB 的内容可以通过大小校验 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceAcceptsContentAtTheLimit` |
| 41 | MarkdownDocumentAccess | replaceRejectsExternallyModifiedFile | 文件在阅读器之外被修改时拒绝写入 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replaceRejectsExternallyModifiedFile` |
| 42 | MarkdownDocumentAccess | replaceWritesBacksUpAndReloads | 写入成功时落盘、备份并刷新模型 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replaceWritesBacksUpAndReloads` |
| 43 | MarkdownDocumentAccess | replaceReportsZeroLinesForEmptyContent | 空正文写入后的行数为 0 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceReportsZeroLinesForEmptyContent` |
| 44 | MarkdownDocumentAccess | replaceReportsBackupFailureWhenSourceVanishes | 源文件消失时备份失败并报写入失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replaceReportsBackupFailureWhenSourceVanishes` |
| 45 | MarkdownDocumentAccess | replaceReportsWriteFailureForReadOnlyDirectory | 目标目录只读时写入失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replaceReportsWriteFailureForReadOnlyDirectory` |
| 46 | MarkdownDocumentAccess | replacesExistingBackupWithSameName | 同名备份会被原文覆盖而不是报错 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replacesExistingBackupWithSameName` |
| 47 | MarkdownDocumentAccess | pruneKeepsNewestFifteenBackups | 备份目录只保留最新的 15 份 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `pruneKeepsNewestFifteenBackups` |
| 48 | MarkdownDocumentAccess | backupDirectoryBlockedByFile | 备份目录被同名文件占用时报写入失败 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `backupDirectoryBlockedByFile` |
| 49 | MarkdownDocumentTools | readToolMetadata | 读取工具的名称、风险等级与并发能力固定 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `readToolMetadata` |
| 50 | MarkdownDocumentTools | readToolDescriptionsPerLanguage | 读取工具的中英文描述都说明行号参数 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `readToolDescriptionsPerLanguage` |
| 51 | MarkdownDocumentTools | readToolInputSchemaPerLanguage | 读取工具的输入 schema 在两种语言下结构一致 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `readToolInputSchemaPerLanguage` |
| 52 | MarkdownDocumentTools | readToolDisplayDescription | 读取工具的操作描述随起始行变化 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `readToolDisplayDescription` |
| 53 | MarkdownDocumentTools | readToolThrowsWithoutDocument | 没有打开文档时读取工具抛错 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readToolThrowsWithoutDocument` |
| 54 | MarkdownDocumentTools | readToolReturnsNumberedBody | 读取工具返回带行号的完整正文与头部信息 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readToolReturnsNumberedBody` |
| 55 | MarkdownDocumentTools | readToolSlicesByStartLineAndMaxLines | 读取工具按 start_line 与 max_lines 切片 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readToolSlicesByStartLineAndMaxLines` |
| 56 | MarkdownDocumentTools | readToolReportsTruncation | 读取工具在截断时给出剩余行数与续读位置 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `readToolReportsTruncation` |
| 57 | MarkdownDocumentTools | readToolClampsMaxLinesToUpperBound | max_lines 超过 2000 时被夹到上限 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `readToolClampsMaxLinesToUpperBound` |
| 58 | MarkdownDocumentTools | readToolClampsStartLineToLowerBound | start_line 小于 1 时被夹到 1 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `readToolClampsStartLineToLowerBound` |
| 59 | MarkdownDocumentTools | readToolClampsMaxLinesToLowerBound | max_lines 小于 1 时被夹到 1 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `readToolClampsMaxLinesToLowerBound` |
| 60 | MarkdownDocumentTools | readToolHandlesStartLineBeyondEnd | start_line 超出末尾时返回空正文（当前行为） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readToolHandlesStartLineBeyondEnd` |
| 61 | MarkdownDocumentTools | readToolIgnoresNonIntegerArguments | 非整数参数回退到默认值 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readToolIgnoresNonIntegerArguments` |
| 62 | MarkdownDocumentTools | readToolFollowsActiveDocument | 读取工具作用于当前选中的文档 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readToolFollowsActiveDocument` |
| 63 | MarkdownDocumentTools | replaceToolMetadata | 改写工具的名称、风险等级与串行能力固定 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `replaceToolMetadata` |
| 64 | MarkdownDocumentTools | replaceToolDescriptionsPerLanguage | 改写工具的中英文描述都强调先读后写 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `replaceToolDescriptionsPerLanguage` |
| 65 | MarkdownDocumentTools | replaceToolInputSchemaRequiresContent | 改写工具的输入 schema 强制要求 content | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `replaceToolInputSchemaRequiresContent` |
| 66 | MarkdownDocumentTools | replaceToolDisplayDescriptionCountsCharacters | 改写工具的操作描述统计提交字符数 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `replaceToolDisplayDescriptionCountsCharacters` |
| 67 | MarkdownDocumentTools | replaceToolRequiresContentArgument | 缺少 content 参数时抛错 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceToolRequiresContentArgument` |
| 68 | MarkdownDocumentTools | replaceToolThrowsWithoutDocument | 没有打开文档时改写工具抛错 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceToolThrowsWithoutDocument` |
| 69 | MarkdownDocumentTools | replaceToolWritesThroughAccess | 改写工具通过访问层落盘并备份 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `replaceToolWritesThroughAccess` |
| 70 | MarkdownDocumentTools | replaceToolRejectsIdenticalContent | 改写工具在内容未变化时抛错 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceToolRejectsIdenticalContent` |
| 71 | MarkdownReaderAgentRules | contributesSingleRule | 只贡献一条文档编辑规则 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `contributesSingleRule` |
| 72 | MarkdownReaderAgentRules | ruleIDIsNamespaced | 规则 ID 以 providerID 为命名空间 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `ruleIDIsNamespaced` |
| 73 | MarkdownReaderAgentRules | ruleContentCoversEditingDiscipline | 规则正文覆盖读取、改写、保留原样与外部改动四条纪律 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `ruleContentCoversEditingDiscipline` |
| 74 | MarkdownReaderAgentRules | rulesAggregateThroughRegistry | 规则可以注册进默认规则表并按贡献者聚合 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rulesAggregateThroughRegistry` |
| 75 | MarkdownReaderAgentRules | duplicateRegistrationIsIgnored | 同一贡献者重复注册不会产生重复规则 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `duplicateRegistrationIsIgnored` |
| 76 | MarkdownReaderPlugin | pluginMetadataIsStable | 插件标识、顺序与元数据固定 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `pluginMetadataIsStable` |
| 77 | MarkdownReaderPlugin | bootRegistersActivityBarEntry | 启动后注册 ActivityBar 入口 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bootRegistersActivityBarEntry` |
| 78 | MarkdownReaderPlugin | bootRegistersAgentTools | 启动后注册只读与改写两个 Agent 工具 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bootRegistersAgentTools` |
| 79 | MarkdownReaderPlugin | bootRegistersAgentRules | 启动后注册文档编辑规则 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bootRegistersAgentRules` |
| 80 | MarkdownReaderPlugin | bootPublishesRecentsToHostCatalog | 启动后把最近列表上报到宿主目录 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bootPublishesRecentsToHostCatalog` |
| 81 | MarkdownReaderPlugin | bootStoresRecentsInPluginDataDirectory | 最近列表落盘到插件数据目录 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bootStoresRecentsInPluginDataDirectory` |
| 82 | MarkdownReaderPlugin | bootWithoutProvidersIsSafe | 没有任何 Provider 时启动也不会崩溃 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `bootWithoutProvidersIsSafe` |
| 83 | MarkdownReaderPlugin | onReadyKeepsContributions | onReady 不改变任何已注册贡献 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `onReadyKeepsContributions` |
| 84 | MarkdownReaderPlugin | externalFileHandlerOpensMarkdown | 外部打开 Markdown 文件会被接管并激活入口 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileHandlerOpensMarkdown` |
| 85 | MarkdownReaderPlugin | externalFileHandlerDeclinesUnsupportedFile | 外部打开非 Markdown 文件被拒绝 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileHandlerDeclinesUnsupportedFile` |
| 86 | MarkdownReaderPlugin | externalFileHandlerDeclinesMissingFile | 外部打开不存在的 Markdown 文件被拒绝 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externalFileHandlerDeclinesMissingFile` |
| 87 | MarkdownReaderPlugin | activationTakesOverContentView | 入口激活时接管主内容区并隐藏内容头部 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activationTakesOverContentView` |
| 88 | MarkdownReaderPlugin | deactivationRestoresHostChrome | 入口退出时把内容区与可见性交还给宿主 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `deactivationRestoresHostChrome` |
| 89 | MarkdownReaderPlugin | activityBarSwitchTriggersActivation | 通过 ActivityBar 切换入口同样触发激活与退出 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activityBarSwitchTriggersActivation` |
| 90 | MarkdownReaderPlugin | shutdownWithdrawsEveryContribution | 卸载时撤回入口、工具、规则、文件处理器与最近记录 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `shutdownWithdrawsEveryContribution` |
| 91 | MarkdownReaderPlugin | rebootAfterShutdownRestoresContributions | 卸载后再次启动可以重新注册全部贡献 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rebootAfterShutdownRestoresContributions` |
| 92 | MarkdownReaderPlugin | shutdownWithoutProvidersIsSafe | 没有任何 Provider 时卸载也不会崩溃 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shutdownWithoutProvidersIsSafe` |
| 93 | MarkdownReaderWorkspaceView | bodyBuildsEmptyState | 没有文档时可以构建空态正文 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bodyBuildsEmptyState` |
| 94 | MarkdownReaderWorkspaceView | bodyBuildsDocumentBody | 有文档时可以构建渲染正文 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bodyBuildsDocumentBody` |
| 95 | MarkdownReaderWorkspaceView | bodyBuildsTabStripForEveryDocument | 标签条随打开的文档数量变化 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bodyBuildsTabStripForEveryDocument` |
| 96 | MarkdownReaderWorkspaceView | bodyFallsBackToEmptyStateAfterClosing | 关闭全部文档后重新回到空态 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bodyFallsBackToEmptyStateAfterClosing` |
| 97 | MarkdownReaderWorkspaceView | viewSharesTheModelInstance | 视图持有同一个模型实例并响应其变化 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `viewSharesTheModelInstance` |

> 说明：全部 **97 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 16 / 16
- P1: 已覆盖 57 / 57
- P2: 已覆盖 24 / 24
- **合计: 97 / 97**（仅表示清单场景，非源码覆盖率）

### 源码行覆盖率（`swift test --enable-code-coverage`，仅统计本包 `Sources/`）

| 文件 | 区域数 | 未覆盖区域 | 区域覆盖率 |
|------|--------|-----------|--------|
| MarkdownDocumentAccess.swift | 49 | 4 | 91.84% |
| MarkdownDocumentTools.swift | 47 | 1 | 97.87% |
| MarkdownReaderAgentRules.swift | 1 | 0 | 100.00% |
| MarkdownReaderModel.swift | 60 | 1 | 98.33% |
| MarkdownReaderPlugin.swift | 30 | 4 | 86.67% |
| MarkdownReaderWorkspaceView.swift | 38 | 24 | 36.84% |
| **合计** | **225** | **34** | **84.89%** |

`xcrun llvm-cov report` 汇总：**行覆盖 88.0%（860 行 / 未覆盖 103）**，函数覆盖 82.7%。
未覆盖的 103 行里，真实从未执行过的源码行只有 55 行（其余来自 SwiftUI 视图体的多份泛型实例化映射）：

- `MarkdownDocumentAccess.swift:114` — `catch let error as AccessError` 里的 `throw error`；`do` 块内只有 `FileManager` 调用，不会抛出 `AccessError`，属于不可达分支。
- `MarkdownReaderWorkspaceView.swift:34-40` — `ForEach` 里构造 `TabChip` 的闭包，只有真正渲染视图层级时才会执行。
- `MarkdownReaderWorkspaceView.swift:46-49 / 90-94` — 两个「打开文件」按钮的 action，会拉起 `NSOpenPanel`，按「不依赖真实窗口/屏幕」的约束不覆盖。
- `MarkdownReaderWorkspaceView.swift:111-137` — 私有 `TabChip.body`，只有渲染时才执行。
- `MarkdownReaderWorkspaceView.swift:143-153` — `MarkdownFilePicker.presentOpenPanel`，会拉起系统打开面板，不覆盖。

补充前基线：本包此前没有测试目标，自身源码覆盖率为 0。

### 疑似缺陷（未修改生产代码，仅记录）

- `MarkdownReaderModel.readText` 的注释声称「兼容 GB18030 等非 UTF-8 文本」，但 `NSString(contentsOf:usedEncoding:)` 只能识别带 BOM 的编码（UTF-16 等）；无 BOM 的 GB18030 / Shift-JIS / Latin-1 文件仍会走 `return nil` 并被判为读取失败。用例 `openFailsForGB18030WithoutBOM` 锁定了这一当前行为。
- `ReadDocumentTool.execute` 在 `start_line` 超出末尾时会输出 `- Showing: N+1–N` 这样的倒序区间（`readToolHandlesStartLineBeyondEnd` 锁定当前行为），对模型而言语义含糊。
- `MarkdownDocumentAccess.backup` 里的 `catch let error as AccessError` 分支不可达（见上），属于死代码。

## 优先级说明

- **P0**: 涉及写入安全、备份、截断、外部改动、编码回退等失效类信号的用例（16 条）
- **P1**: 其余功能性用例（57 条）
- **P2**: 稳定常量、文案、schema、空集合与视图构建等边界用例（24 条）

## 跨平台说明

- Package 声明: macOS 14+（`platforms: [.macOS("14.0")]`）
- 97 条用例位于 `Tests/`，需在 macOS 上执行 `swift test`；测试只使用 `FileManager.default.temporaryDirectory` 下的 UUID 临时目录，不触碰真实用户目录、网络或系统窗口。

## 测试执行

```bash
cd Packages/LumiPluginMarkdownReader
swift test
swift test --enable-code-coverage
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
6. **新增测试文件** → 只放在 `Tests/` 下；本包的 `.testTarget` 使用 `path: "Tests"`
