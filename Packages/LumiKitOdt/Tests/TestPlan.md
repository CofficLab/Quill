# TestPlan — LumiKitOdt

## 包概述

KitOdt 是 Quill 的 ODT（OpenDocument Text）读写内核：基于 KitDocx 的 OPC 容器读取 `content.xml`，把 `text:p` / `text:h` 解析为带编号的段落模型，并提供段落级文本替换与整包写回；同时支持不打包的扁平 XML 文件。段落编号从 1 开始，与 Word 引擎保持一致，方便模型跨格式复用经验。

平台: macOS 14+
测试文件: 2 个，用例总数: 24

核心组件（源码目录）:
- `KitOdt/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `OdtParagraph`（public：`index` / `text` / `styleName` / `headingLevel` / `id` / `isHeading` / `init(index:text:styleName:headingLevel:)`）
- `OdtDocument`（public：`sourceURL` / `isFlat` / `paragraphs` / `init(contentsOf:)` / `init(data:sourceURL:)` / `replaceParagraphText(at:with:)` / `serialized()` / `save(to:)`）
- `OdtError`（public：`unreadable` / `missingContent` / `malformedXML` / `noTextBody` / `paragraphOutOfRange` / `saveFailed`）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **OdtDocument**（6 条）：由 `testParsesZipParagraphsInDocumentOrder`、`testParsesFlatXml`、`testReplaceKeepsStyleAndUpdatesText` 等用例锁定；覆盖 ZIP 打包与扁平 XML 两种载入路径的段落顺序、样式保留式替换、越界拒绝，以及写回时其余条目保持不变。
- **OdtDocumentCoverage**（18 条）：由 `testEveryErrorDescription`、`testParagraphPublicInitAndDerivedProperties`、`testInitFromMissingFileThrowsUnreadable` 等用例锁定；覆盖全部错误文案、段落公开构造与派生属性、八条载入失败分支、嵌套段落与外来元素跳过、标题级别边界、文本收集的空白/制表/换行/注释处理，以及替换与保存的失败路径。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | OdtDocument | testParsesZipParagraphsInDocumentOrder | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testParsesZipParagraphsInDocumentOrder` |
| 2 | OdtDocument | testParsesFlatXml | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testParsesFlatXml` |
| 3 | OdtDocument | testReplaceKeepsStyleAndUpdatesText | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testReplaceKeepsStyleAndUpdatesText` |
| 4 | OdtDocument | testReplaceRejectsOutOfRangeIndex | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceRejectsOutOfRangeIndex` |
| 5 | OdtDocument | testSaveRewritesContentAndKeepsOtherEntries | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSaveRewritesContentAndKeepsOtherEntries` |
| 6 | OdtDocument | testSaveFlatFileRoundTrip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaveFlatFileRoundTrip` |
| 7 | OdtDocumentCoverage | testEveryErrorDescription | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testEveryErrorDescription` |
| 8 | OdtDocumentCoverage | testParagraphPublicInitAndDerivedProperties | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `testParagraphPublicInitAndDerivedProperties` |
| 9 | OdtDocumentCoverage | testInitFromMissingFileThrowsUnreadable | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testInitFromMissingFileThrowsUnreadable` |
| 10 | OdtDocumentCoverage | testZipPrefixWithoutValidArchiveThrowsUnreadable | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testZipPrefixWithoutValidArchiveThrowsUnreadable` |
| 11 | OdtDocumentCoverage | testArchiveWithoutContentEntryThrowsMissingContent | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testArchiveWithoutContentEntryThrowsMissingContent` |
| 12 | OdtDocumentCoverage | testMalformedXMLThrows | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMalformedXMLThrows` |
| 13 | OdtDocumentCoverage | testEmptyDataThrowsMalformedXML | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testEmptyDataThrowsMalformedXML` |
| 14 | OdtDocumentCoverage | testMissingBodyThrowsNoTextBody | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testMissingBodyThrowsNoTextBody` |
| 15 | OdtDocumentCoverage | testBodyWithoutTextThrowsNoTextBody | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testBodyWithoutTextThrowsNoTextBody` |
| 16 | OdtDocumentCoverage | testDocumentWithoutRootElementThrowsNoTextBody | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testDocumentWithoutRootElementThrowsNoTextBody` |
| 17 | OdtDocumentCoverage | testCollectsNestedParagraphsAndSkipsForeignElements | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testCollectsNestedParagraphsAndSkipsForeignElements` |
| 18 | OdtDocumentCoverage | testHeadingLevelParsingEdgeCases | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testHeadingLevelParsingEdgeCases` |
| 19 | OdtDocumentCoverage | testTextCollectionHandlesSpacesTabsBreaksAndComments | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextCollectionHandlesSpacesTabsBreaksAndComments` |
| 20 | OdtDocumentCoverage | testTextCollectionSkipsNonTextNamespaceSpacing | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testTextCollectionSkipsNonTextNamespaceSpacing` |
| 21 | OdtDocumentCoverage | testReplaceRejectsZeroAndNegativeIndex | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testReplaceRejectsZeroAndNegativeIndex` |
| 22 | OdtDocumentCoverage | testSerializedKeepsFlatXMLAndReportsSourceURL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSerializedKeepsFlatXMLAndReportsSourceURL` |
| 23 | OdtDocumentCoverage | testSaveToUnwritableDestinationThrowsSaveFailed | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `testSaveToUnwritableDestinationThrowsSaveFailed` |
| 24 | OdtDocumentCoverage | testSaveZipKeepsSourceURLAndRewritesContent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `testSaveZipKeepsSourceURLAndRewritesContent` |

> 说明：全部 **24 条场景**对应 `Tests/` 下的真实测试声明，改动测试时须同步本表。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（12 条）
- **P1**: 其余功能性用例（10 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（2 条）

## 跨平台说明

- Package 声明: macOS 14+
- 24 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiKitOdt
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
