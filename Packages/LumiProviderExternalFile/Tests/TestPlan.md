# TestPlan — ProviderExternalFile

## 包概述

ProviderExternalFile Lumi 外部文件能力实现包，提供外部文件打开的插件分发链（按注册顺序派发、命中即停）以及最近文档的多来源合并、裁剪与观察通知。

平台: macOS 14+, iOS 17+
测试文件: 3 个，用例总数: 21

核心组件（源码目录）:
- `ProviderExternalFile/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `ExternalFileOpening`
- `DefaultExternalFileOpening`
- `RecentDocumentItem`
- `RecentDocumentsObserverHandle`
- `RecentDocumentsProviding`
- `DefaultRecentDocumentsProviding`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **ExternalFileOpening**（10 条）：由 `dispatchesInOrder`、`unregistersPlugin`、`openReturnsFalseWithNoHandlers` 等用例锁定；改动该模块时优先跑对应测试文件。
- **RecentDocumentsCoverage**（5 条）：由 `itemDerivedProperties`、`keepsNewerExistingTimestamp`、`trimsBeyondLimit` 等用例锁定；锁定条目派生属性、时间戳保留、上限裁剪与观察者句柄生命周期；改动该模块时优先跑对应测试文件。
- **RecentDocuments**（6 条）：由 `mergesByRecency`、`keepsPerSourceOrder`、`replaceDropsStaleOfSameSource` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | ExternalFileOpening | dispatches in registration order and stops after handling | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `dispatchesInOrder` |
| 2 | ExternalFileOpening | unregistering a plugin removes every handler | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unregistersPlugin` |
| 3 | ExternalFileOpening | open returns false when no handler is registered | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openReturnsFalseWithNoHandlers` |
| 4 | ExternalFileOpening | open returns false when every handler declines the file | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `openReturnsFalseWhenAllHandlersDecline` |
| 5 | ExternalFileOpening | a plugin with multiple handlers tries them in registration order | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `multipleHandlersPerPluginAreTriedInOrder` |
| 6 | ExternalFileOpening | within a plugin, a handling handler stops further dispatch | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `handlingHandlerStopsWithinPlugin` |
| 7 | ExternalFileOpening | unregistering an unknown plugin is a no-op | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unregisterUnknownPluginIsNoOp` |
| 8 | ExternalFileOpening | re-registering after unregister moves the plugin to the end of dispatch order | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reregisterAfterUnregisterGoesLast` |
| 9 | ExternalFileOpening | handlers receive the standardized, symlink-resolved URL | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `handlersReceiveStandardizedURL` |
| 10 | ExternalFileOpening | handlers can inspect the URL they were given | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `handlersReceiveRequestedURL` |
| 11 | RecentDocumentsCoverage | 条目派生属性：id / name / 父目录路径 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `itemDerivedProperties` |
| 12 | RecentDocumentsCoverage | 同一条目在后续上报中靠后时保留已有的更新时间 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `keepsNewerExistingTimestamp` |
| 13 | RecentDocumentsCoverage | 超出上限时裁剪最旧的条目 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trimsBeyondLimit` |
| 14 | RecentDocumentsCoverage | 移除不存在的来源不触发通知，重复取消句柄安全 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `removingUnknownSourceDoesNotNotify` |
| 15 | RecentDocumentsCoverage | 观察者句柄释放后被弱引用包装自动清理 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `releasedObserverIsDropped` |
| 16 | RecentDocuments | merges sources by publish recency | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `mergesByRecency` |
| 17 | RecentDocuments | keeps the per-source ordering | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `keepsPerSourceOrder` |
| 18 | RecentDocuments | replace drops stale entries of the same source only | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replaceDropsStaleOfSameSource` |
| 19 | RecentDocuments | remove clears a single source | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeClearsSource` |
| 20 | RecentDocuments | observer fires on replace and remove | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `observerFires` |
| 21 | RecentDocuments | duplicate urls across sources collapse into one item | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `duplicateUrlsCollapse` |

> 说明：全部 **21 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 0 / 0
- P1: 已覆盖 19 / 19
- P2: 已覆盖 2 / 2
- **合计: 21 / 21**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（0 条）
- **P1**: 其余功能性用例（19 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（2 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 21 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiProviderExternalFile
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
