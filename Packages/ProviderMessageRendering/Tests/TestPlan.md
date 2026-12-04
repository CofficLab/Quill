# TestPlan — ProviderMessageRendering

## 包概述

ProviderMessageRendering Lumi 消息渲染 Provider 包，提供消息渲染器与 ToolCall 渲染器的注册、选择与观察，hover 防抖状态，回合展示上下文的环境传递，以及 ZCode 双主题外观 token。

平台: macOS 14+, iOS 17+
测试文件: 5 个，用例总数: 37

核心组件（源码目录）:
- `ProviderMessageRendering/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `MessageHoverState`
- `MessageRendererItem`
- `MessageRenderingEvent`
- `MessageRenderingObserverHandle`
- `MessageRenderingProviding`
- `DefaultMessageRenderingProviding`
- `MessageTurnPresentationContext`
- `ToolCallRowMessageContext`
- `ToolCallRowRenderer`
- `ToolCallRenderingEvent`
- `ToolCallRenderingObserverHandle`
- `ToolCallRenderingProviding`
- `DefaultToolCallRenderingProviding`
- `ZCodeMessageAppearance`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **MessageHoverState**（6 条）：由 `startsNotHovered`、`enterDelayIs150ms`、`becomesHoveredAfterDelay` 等用例锁定；锁定 hover 进入防抖窗口、离开立即隐藏与反复进入只结算一次；改动该模块时优先跑对应测试文件。
- **MessageTurnPresentationContext**（6 条）：由 `defaultsAreNilAndNotHovered`、`environmentPassesEveryFieldLosslessly`、`unsetContextReadsBackAsNil` 等用例锁定；锁定 EnvironmentValues 传递、无损往返与按字段相等；改动该模块时优先跑对应测试文件。
- **ProviderMessageRendering**（2 条）：由 `messageRendererChangesAreObservable`、`toolCallRendererChangesAreObservable` 等用例锁定；改动该模块时优先跑对应测试文件。
- **RenderingCoverage**（14 条）：由 `picksHighestOrderRenderer`、`prefersExplicitRendererID`、`fallsBackWhenPreferredUnavailable` 等用例锁定；覆盖消息渲染器按 order 选择、preferredRendererID 优先与回退、协议扩展默认值，以及 ToolCall 渲染器按 priority 选择、同 id 替换与观察者取消；改动该模块时优先跑对应测试文件。
- **ZCodeMessageAppearance**（9 条）：由 `lightSolidTokensMatchZCode`、`lightTranslucentTokensMatchZCode`、`darkSolidTokensMatchZCode` 等用例锁定；锁定明亮/暗色两套实色与半透明 token、subtle/subtlest 派生规则与按外观解析；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | MessageHoverState | 初始状态不是 hover | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `startsNotHovered` |
| 2 | MessageHoverState | 进入延迟是 150ms | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `enterDelayIs150ms` |
| 3 | MessageHoverState | 进入后经过防抖窗口才变为 hover | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `becomesHoveredAfterDelay` |
| 4 | MessageHoverState | 离开立即隐藏，不等防抖窗口 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `leavingHidesImmediately` |
| 5 | MessageHoverState | 进入后在窗口内离开，不会变成 hover | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `leavingDuringDebounceNeverHovers` |
| 6 | MessageHoverState | 反复进入只会有一次最终 hover | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `repeatedEnteringSettlesToHovered` |
| 7 | MessageTurnPresentationContext | 环境默认值是 nil context 与 false hover | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultsAreNilAndNotHovered` |
| 8 | MessageTurnPresentationContext | 环境能无损传递 context 的全部字段 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `environmentPassesEveryFieldLosslessly` |
| 9 | MessageTurnPresentationContext | 未设置 context 时读取结果仍是 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `unsetContextReadsBackAsNil` |
| 10 | MessageTurnPresentationContext | hover 可以独立于 context 被设置 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `hoverIsIndependentFromContext` |
| 11 | MessageTurnPresentationContext | context 的相等性只由字段决定 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `equalityIsFieldBased` |
| 12 | MessageTurnPresentationContext | context 能通过 EnvironmentValues 往返而不被裁剪 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contextRoundTripsThroughEnvironmentValues` |
| 13 | ProviderMessageRendering | 消息渲染器注册、替换和移除会发布观察事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `messageRendererChangesAreObservable` |
| 14 | ProviderMessageRendering | ToolCall 渲染器注册、替换和移除会发布观察事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toolCallRendererChangesAreObservable` |
| 15 | RenderingCoverage | 按 order 降序排列，无偏好时取第一个可渲染者 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `picksHighestOrderRenderer` |
| 16 | RenderingCoverage | preferredRendererID 命中时优先使用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `prefersExplicitRendererID` |
| 17 | RenderingCoverage | preferredRendererID 未注册或不可渲染时回退到顺序匹配 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fallsBackWhenPreferredUnavailable` |
| 18 | RenderingCoverage | 没有任何渲染器时返回 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `returnsNilWithoutRenderers` |
| 19 | RenderingCoverage | 默认 canRender 对任何消息都返回 true，render 可被调用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `defaultCanRenderAndRender` |
| 20 | RenderingCoverage | 消息渲染器：取消观察后不再收到事件，重复取消安全 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `observerCancellation` |
| 21 | RenderingCoverage | 消息渲染器：协议扩展提供默认的空观察者句柄 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultObserverHandle` |
| 22 | RenderingCoverage | 行上下文保留全部字段，verbosityRawValue 默认 nil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contextFields` |
| 23 | RenderingCoverage | 协议扩展提供的默认 priority 为 0 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultPriorityIsZero` |
| 24 | RenderingCoverage | 按 priority 降序排列并选出第一个可渲染者 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `picksHighestPriorityRenderer` |
| 25 | RenderingCoverage | 同一 id 重复注册整体替换 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replacesSameID` |
| 26 | RenderingCoverage | render 可被调用并返回视图 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `renderIsCallable` |
| 27 | RenderingCoverage | ToolCall 渲染器：取消观察后不再收到事件，重复取消安全 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `observerCancellation` |
| 28 | RenderingCoverage | ToolCall 渲染器：协议扩展提供默认的空观察者句柄 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultObserverHandle` |
| 29 | ZCodeMessageAppearance | 明亮主题的实色 token 与 ZCode theme-zai-light 一致 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `lightSolidTokensMatchZCode` |
| 30 | ZCodeMessageAppearance | 明亮主题的半透明 token 与 ZCode theme-zai-light 一致 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `lightTranslucentTokensMatchZCode` |
| 31 | ZCodeMessageAppearance | 暗色主题的实色 token 与 ZCode theme-zai-dark 一致 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `darkSolidTokensMatchZCode` |
| 32 | ZCodeMessageAppearance | 暗色主题的半透明 token 与 ZCode theme-zai-dark 一致 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `darkTranslucentTokensMatchZCode` |
| 33 | ZCodeMessageAppearance | subtle 由 foreground 以 60% 派生 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `subtleIsDerivedFromForegroundAt60Percent` |
| 34 | ZCodeMessageAppearance | subtlest 在明亮主题取 40%、暗色主题取 30% | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `subtlestUsesThemeSpecificOpacity` |
| 35 | ZCodeMessageAppearance | subtle 与 subtlest 是不同层级，不会相等 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `subtleAndSubtlestDiffer` |
| 36 | ZCodeMessageAppearance | 按外观解析返回对应主题的完整 token 集 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `paletteResolvesByAppearance` |
| 37 | ZCodeMessageAppearance | inline code 的使用态是基础色 50% alpha | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `inlineCodeOverlayUsesHalfOpacity` |

> 说明：全部 **37 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 0 / 0
- P1: 已覆盖 21 / 21
- P2: 已覆盖 16 / 16
- **合计: 37 / 37**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（0 条）
- **P1**: 其余功能性用例（21 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（16 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 37 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/ProviderMessageRendering
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
