# TestPlan — ProviderPanelBottom

## 包概述

ProviderPanelBottom Lumi 底部面板（PanelBottom / content footer）Provider 实现包，负责入口的注册排序、激活回退、选择持久化与事件观察。

平台: macOS 14+, iOS 17+
测试文件: 2 个，用例总数: 12

核心组件（源码目录）:
- `ProviderPanelBottom/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `PanelBottomItem`
- `PanelBottomProvider`
- `PanelBottomEvent`
- `PanelBottomObserverHandle`
- `PanelBottomProviding`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **PanelBottomCoverage**（6 条）：由 `makeViewInvokesFactory`、`defaultSystemImageIsNil`、`emptyAddAndNilSelectionAreNoops` 等用例锁定；锁定视图工厂调用、默认 systemImage、空操作边界、协议扩展默认成员、同权重排序与失效持久化选择的回退；改动该模块时优先跑对应测试文件。
- **PanelBottomProvider**（6 条）：由 `addItemsSortsAndUpserts`、`hasVisibleItemsReflectsContents`、`removeItemsByOwnerFallsBackActiveItem` 等用例锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | PanelBottomCoverage | makeView 每次调用都会执行视图工厂 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `makeViewInvokesFactory` |
| 2 | PanelBottomCoverage | 未传 systemImage 时为 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultSystemImageIsNil` |
| 3 | PanelBottomCoverage | 空数组与 nil 选择都是安全的空操作 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `emptyAddAndNilSelectionAreNoops` |
| 4 | PanelBottomCoverage | 协议扩展提供默认的空观察者句柄与空 selectItem | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultExtensionMembers` |
| 5 | PanelBottomCoverage | 同权重入口按 id 升序 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sortsEqualOrderByID` |
| 6 | PanelBottomCoverage | 持久化的历史选择失效时回退到首个入口 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fallsBackToFirstItemWhenPersistedChoiceMissing` |
| 7 | PanelBottomProvider | addItems 按 order 排序，同 id 覆盖更新 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `addItemsSortsAndUpserts` |
| 8 | PanelBottomProvider | 无入口时 hasVisibleItems 为 false，注册后为 true | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `hasVisibleItemsReflectsContents` |
| 9 | PanelBottomProvider | 首个入口注册时激活它；removeItems 只撤回指定插件并回退激活入口 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeItemsByOwnerFallsBackActiveItem` |
| 10 | PanelBottomProvider | 激活入口优先回退到持久化的历史选择 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeItemFallsBackToPersistedChoice` |
| 11 | PanelBottomProvider | selectItem 切换并持久化，未知 id 忽略 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectItemPersistsChoice` |
| 12 | PanelBottomProvider | 观察者在状态更新完成后收到 itemsChanged 与 activeItemChanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `observersReceiveEventsAfterMutation` |

> 说明：全部 **12 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 0 / 0
- P1: 已覆盖 9 / 9
- P2: 已覆盖 3 / 3
- **合计: 12 / 12**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（0 条）
- **P1**: 其余功能性用例（9 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（3 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 12 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiProviderPanelBottom
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
