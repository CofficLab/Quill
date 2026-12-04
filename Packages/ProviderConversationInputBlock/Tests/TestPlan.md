# TestPlan — ProviderConversationInputBlock

## 包概述

ProviderConversationInputBlock 跨插件递交「折叠内容块」的 Provider 契约实现包，负责块的提交、早期提交重放、观察者注册与取消，以及折叠阈值判定。

平台: macOS 14+, iOS 17+
测试文件: 2 个，用例总数: 13

核心组件（源码目录）:
- `ProviderConversationInputBlock/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `ConversationInputBlock`
- `ConversationInputBlockProvidingEvent`
- `ConversationInputBlockObserverHandle`
- `NoopConversationInputBlockObserverHandle`
- `ConversationInputBlockProviding`
- `DefaultConversationInputBlockProvider`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **ConversationInputBlockCoverage**（6 条）：由 `noopObserverHandleIsUsable`、`cancelledHandleIsIdempotent`、`releasedHandleIsDropped` 等用例锁定；锁定空句柄可用性、取消幂等、句柄释放清理、块字段保留、空白文本不折叠与事件按负载比较；改动该模块时优先跑对应测试文件。
- **ConversationInputBlockProviding**（7 条）：由 `submittedBlocksReachObserver`、`blocksSubmittedEarlyAreReplayed`、`cancelledObserverStopsReceiving` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | ConversationInputBlockCoverage | 空观察者句柄可构造且取消安全 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `noopObserverHandleIsUsable` |
| 2 | ConversationInputBlockCoverage | 取消后的句柄重复取消与再次触发都被忽略 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cancelledHandleIsIdempotent` |
| 3 | ConversationInputBlockCoverage | 句柄释放后由弱引用包装自动清理 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `releasedHandleIsDropped` |
| 4 | ConversationInputBlockCoverage | 块保留显式 id 与 systemImage，默认值可用 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `blockKeepsExplicitFields` |
| 5 | ConversationInputBlockCoverage | 空白文本不折叠 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `whitespaceOnlyTextDoesNotCollapse` |
| 6 | ConversationInputBlockCoverage | 事件枚举按负载比较 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `eventEquality` |
| 7 | ConversationInputBlockProviding | submitted blocks reach the observer | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `submittedBlocksReachObserver` |
| 8 | ConversationInputBlockProviding | blocks submitted before any observer are replayed on registration | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `blocksSubmittedEarlyAreReplayed` |
| 9 | ConversationInputBlockProviding | a cancelled observer stops receiving blocks | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `cancelledObserverStopsReceiving` |
| 10 | ConversationInputBlockProviding | empty text and empty titles are rejected | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsEmptyBlocks` |
| 11 | ConversationInputBlockProviding | collapse threshold decides whether a block folds into a chip | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `collapseThresholdDecidesFolding` |
| 12 | ConversationInputBlockProviding | an empty threshold collapses any non-empty text | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `zeroThresholdCollapsesEverything` |
| 13 | ConversationInputBlockProviding | negative thresholds are clamped to zero | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `negativeThresholdIsClamped` |

> 说明：全部 **13 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 1 / 1
- P1: 已覆盖 9 / 9
- P2: 已覆盖 3 / 3
- **合计: 13 / 13**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（1 条）
- **P1**: 其余功能性用例（9 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（3 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 13 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/ProviderConversationInputBlock
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
