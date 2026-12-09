# TestPlan — LumiKitDocx

## 包概述

KitDocx 是 Quill 的 DOCX（Word OOXML）最小读写内核：自研 OPC/ZIP 容器读写、段落/大纲解析与段落级编辑（替换 / 插入 / 删除），供 Word 编辑器插件与 ODT 等其他格式包复用。写入遵循「最小触碰」原则——未改动的条目按原始压缩字节原样搬运，只有被替换的部件重新压缩。

平台: macOS 14+
测试文件: 5 个，用例总数: 65

核心组件（源码目录）:
- `KitDocx/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `CRC32`（internal，ZIP 条目校验）
- `DocxParagraph`（public：`index` / `text` / `styleID` / `styleName` / `headingLevel` / `numberingLevel` / `isInTable` / `id` / `isHeading` / `isListItem`）
- `DocxOutlineItem`（public：`level` / `paragraphIndex` / `text`）
- `DocxDocument`（public：`documentPart` / `sourceURL` / `paragraphs` / `trackChangesEnabled` / `outline` / `isEmpty` / `init(contentsOf:)` / `replaceParagraphText(at:with:)` / `insertParagraph(afterParagraph:text:styleID:)` / `deleteParagraph(at:)` / `serialized()` / `save(to:)`）
- `DocxDocument.W`（internal，WordprocessingML 命名空间常量）
- `DocxDocument.StyleDefinition`（internal：`name` / `basedOn` / `outlineLevel`）
- `DocxError`（public：`notADocx` / `corruptArchive` / `missingPart` / `unsupportedZip64` / `unsupportedCompression` / `paragraphOutOfRange` / `cannotDeleteLastParagraph` / `cannotDeleteSectionParagraph` / `serializationFailed`）
- `OpcArchive`（public：`entries` / `init(contentsOf:)` / `init(data:)` / `contains(_:)` / `entry(named:)` / `data(for:)` / `replacing(entry:with:)` / `build(entries:)`）
- `OpcArchive.Entry`（public：`name` / `method` / `crc` / `compressedSize` / `uncompressedSize`；internal `localOffset` / `rawPayload`）
- `Written`（`OpcArchive.write(entries:original:)` 内的局部条目描述）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **DocxDocument**（12 条）：由 `testReadsParagraphStructure`、`testOutline`、`testDetectsTrackedChangesSetting` 等用例锁定；覆盖段落结构与样式解析、大纲抽取、修订模式开关，以及替换 / 插入 / 删除三类编辑的往返与越界拒绝。
- **DocxDocumentCoverage**（28 条）：由 `testParagraphIdentityAndFlags`、`testIsEmptyForBlankParagraphs`、`testRejectsPackageWithoutContentTypes` 等用例锁定；覆盖样式 basedOn 链与中文标题名、编号级别、特殊文本节点、插入 / 删除 / 替换的边界与错误路径，并锁定「新建节点丢失 `w:` 前缀」的当前行为。
- **DocxErrorCoverage**（3 条）：由 `testErrorDescriptions`、`testAllCasesProduceNonEmptyLocalizedDescription`、`testEquatableConformance` 等用例锁定；覆盖九种错误的面向用户文案、非空描述与相等性语义。
- **OpcArchive**（4 条）：由 `testRoundTrip`、`testReplacingEntryKeepsOthersByteIdentical`、`testPreservesEntryOrder` 等用例锁定；覆盖读写往返、替换条目时其余条目字节原样保留、条目顺序保持与未知压缩方法拒绝。
- **OpcArchiveCoverage**（18 条）：由 `testInitFromMissingFileThrowsNotADocx`、`testRejectsContainerWithoutEndOfCentralDirectory`、`testRejectsZip64EntryCount` 等用例锁定；覆盖 EOCD 定位、ZIP64 拒绝、中央目录 / 本地头 / 条目名 / 条目数据越界与损坏、存储条目、CRC 校验、deflate 失败与写出边界。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | DocxDocument | testReadsParagraphStructure | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReadsParagraphStructure` |
| 2 | DocxDocument | testOutline | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testOutline` |
| 3 | DocxDocument | testDetectsTrackedChangesSetting | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDetectsTrackedChangesSetting` |
| 4 | DocxDocument | testReplaceParagraphKeepsFormattingAndBookmarks | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceParagraphKeepsFormattingAndBookmarks` |
| 5 | DocxDocument | testReplaceParagraphRejectsOutOfRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceParagraphRejectsOutOfRange` |
| 6 | DocxDocument | testInsertParagraphAfter | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertParagraphAfter` |
| 7 | DocxDocument | testInsertAtBeginning | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertAtBeginning` |
| 8 | DocxDocument | testDeleteParagraph | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteParagraph` |
| 9 | DocxDocument | testDeleteRefusesLastParagraphInTableCell | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDeleteRefusesLastParagraphInTableCell` |
| 10 | DocxDocument | testRejectsNonZipData | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsNonZipData` |
| 11 | DocxDocument | testRejectsZipWithoutDocumentPart | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsZipWithoutDocumentPart` |
| 12 | DocxDocument | testMultiLineTextBecomesLineBreaks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testMultiLineTextBecomesLineBreaks` |
| 13 | DocxDocumentCoverage | testParagraphIdentityAndFlags | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testParagraphIdentityAndFlags` |
| 14 | DocxDocumentCoverage | testIsEmptyForBlankParagraphs | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testIsEmptyForBlankParagraphs` |
| 15 | DocxDocumentCoverage | testRejectsPackageWithoutContentTypes | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsPackageWithoutContentTypes` |
| 16 | DocxDocumentCoverage | testRejectsUnparsableDocumentPart | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsUnparsableDocumentPart` |
| 17 | DocxDocumentCoverage | testMissingStylesPartFallsBackToStyleID | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMissingStylesPartFallsBackToStyleID` |
| 18 | DocxDocumentCoverage | testIgnoresStylesWithoutIDOrWithNonParagraphType | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testIgnoresStylesWithoutIDOrWithNonParagraphType` |
| 19 | DocxDocumentCoverage | testResolvesOutlineLevelThroughBasedOnChain | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvesOutlineLevelThroughBasedOnChain` |
| 20 | DocxDocumentCoverage | testResolvesStyleNameThroughDeepChainWithoutNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testResolvesStyleNameThroughDeepChainWithoutNames` |
| 21 | DocxDocumentCoverage | testRecognisesChineseHeadingStyleNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRecognisesChineseHeadingStyleNames` |
| 22 | DocxDocumentCoverage | testInlineOutlineLevelWins | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInlineOutlineLevelWins` |
| 23 | DocxDocumentCoverage | testNumberingLevelVariants | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testNumberingLevelVariants` |
| 24 | DocxDocumentCoverage | testCollectsSpecialTextNodes | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCollectsSpecialTextNodes` |
| 25 | DocxDocumentCoverage | testInsertParagraphRejectsOutOfRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInsertParagraphRejectsOutOfRange` |
| 26 | DocxDocumentCoverage | testInsertParagraphWithoutBodyThrows | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInsertParagraphWithoutBodyThrows` |
| 27 | DocxDocumentCoverage | testInsertParagraphAtBeginningCopiesFirstParagraphProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertParagraphAtBeginningCopiesFirstParagraphProperties` |
| 28 | DocxDocumentCoverage | testInsertParagraphReplacesInheritedStyle | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testInsertParagraphReplacesInheritedStyle` |
| 29 | DocxDocumentCoverage | testInsertEmptyParagraphAddsNoRun | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testInsertEmptyParagraphAddsNoRun` |
| 30 | DocxDocumentCoverage | testDeleteParagraphRejectsOutOfRange | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDeleteParagraphRejectsOutOfRange` |
| 31 | DocxDocumentCoverage | testDeleteRefusesOnlyParagraph | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDeleteRefusesOnlyParagraph` |
| 32 | DocxDocumentCoverage | testDeleteRefusesSectionParagraph | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDeleteRefusesSectionParagraph` |
| 33 | DocxDocumentCoverage | testDeleteKeepsOtherParagraphInTableCell | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testDeleteKeepsOtherParagraphInTableCell` |
| 34 | DocxDocumentCoverage | testReplaceParagraphWithoutRunProperties | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceParagraphWithoutRunProperties` |
| 35 | DocxDocumentCoverage | testReplaceParagraphWithEmptyTextRemovesRuns | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReplaceParagraphWithEmptyTextRemovesRuns` |
| 36 | DocxDocumentCoverage | testReplaceParagraphAddsPreserveSpaceForPadding | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceParagraphAddsPreserveSpaceForPadding` |
| 37 | DocxDocumentCoverage | testReplaceKeepsHyperlinkAndFieldAnchorsRemoved | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceKeepsHyperlinkAndFieldAnchorsRemoved` |
| 38 | DocxDocumentCoverage | testNewlyCreatedNodesLoseWordprocessingPrefix | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testNewlyCreatedNodesLoseWordprocessingPrefix` |
| 39 | DocxDocumentCoverage | testReplaceParagraphAtLastIndex | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceParagraphAtLastIndex` |
| 40 | DocxDocumentCoverage | testSaveAndReloadRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaveAndReloadRoundTrip` |
| 41 | DocxErrorCoverage | testErrorDescriptions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testErrorDescriptions` |
| 42 | DocxErrorCoverage | testAllCasesProduceNonEmptyLocalizedDescription | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testAllCasesProduceNonEmptyLocalizedDescription` |
| 43 | DocxErrorCoverage | testEquatableConformance | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEquatableConformance` |
| 44 | OpcArchive | testRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testRoundTrip` |
| 45 | OpcArchive | testReplacingEntryKeepsOthersByteIdentical | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplacingEntryKeepsOthersByteIdentical` |
| 46 | OpcArchive | testPreservesEntryOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testPreservesEntryOrder` |
| 47 | OpcArchive | testRejectsUnknownCompressionMethod | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsUnknownCompressionMethod` |
| 48 | OpcArchiveCoverage | testInitFromMissingFileThrowsNotADocx | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitFromMissingFileThrowsNotADocx` |
| 49 | OpcArchiveCoverage | testRejectsContainerWithoutEndOfCentralDirectory | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsContainerWithoutEndOfCentralDirectory` |
| 50 | OpcArchiveCoverage | testRejectsZip64EntryCount | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsZip64EntryCount` |
| 51 | OpcArchiveCoverage | testRejectsZip64DirectoryOffset | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsZip64DirectoryOffset` |
| 52 | OpcArchiveCoverage | testRejectsCorruptCentralDirectoryEntry | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsCorruptCentralDirectoryEntry` |
| 53 | OpcArchiveCoverage | testRejectsCentralDirectoryEntryWithBadLocalOffset | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsCentralDirectoryEntryWithBadLocalOffset` |
| 54 | OpcArchiveCoverage | testRejectsEntryNameOutOfBounds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsEntryNameOutOfBounds` |
| 55 | OpcArchiveCoverage | testRejectsCorruptLocalHeader | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsCorruptLocalHeader` |
| 56 | OpcArchiveCoverage | testRejectsEntryDataOutOfBounds | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsEntryDataOutOfBounds` |
| 57 | OpcArchiveCoverage | testFindsEndOfCentralDirectoryBehindComment | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testFindsEndOfCentralDirectoryBehindComment` |
| 58 | OpcArchiveCoverage | testReadsStoredEntries | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReadsStoredEntries` |
| 59 | OpcArchiveCoverage | testRejectsCrcMismatch | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsCrcMismatch` |
| 60 | OpcArchiveCoverage | testRejectsDeflateFailureOnEmptyPayload | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testRejectsDeflateFailureOnEmptyPayload` |
| 61 | OpcArchiveCoverage | testReadsEmptyDeflatedEntry | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testReadsEmptyDeflatedEntry` |
| 62 | OpcArchiveCoverage | testDataForUnknownPartThrowsMissingPart | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDataForUnknownPartThrowsMissingPart` |
| 63 | OpcArchiveCoverage | testReplacingUnknownPartThrowsMissingPart | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplacingUnknownPartThrowsMissingPart` |
| 64 | OpcArchiveCoverage | testBuildRoundTripsUnicodeEntryNames | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testBuildRoundTripsUnicodeEntryNames` |
| 65 | OpcArchiveCoverage | testBuildRejectsZip64EntryCount | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBuildRejectsZip64EntryCount` |

> 说明：全部 **65 条场景**对应 `Tests/` 下的真实测试声明（`Fixture.swift` 为测试支撑文件，不计入测试文件数），改动测试时须同步本表。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（30 条）
- **P1**: 其余功能性用例（27 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（8 条）

## 跨平台说明

- Package 声明: macOS 14+
- 65 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiKitDocx
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
