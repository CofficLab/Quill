# TestPlan — PluginChatEmptyState

## 包概述

PluginChatEmptyState 是 Quill 的聊天空态插件：未选中会话、或当前会话尚无消息时接管聊天正文区域，与消息列表共用 `message-list` 互斥槽位；空态展示来自宿主 `PromptSuggestionProviding` 的示例提示，点击后交给 `PromptSuggestionExecuting` 直接发送。

平台: macOS 14+
测试文件: 3 个，用例总数: 18

核心组件（源码目录）:
- `PluginChatEmptyState/`
- `Support/`
- `Views/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `ChatEmptyStatePlugin`（public final class，`SuperPlugin`：`pluginID` / `id` / `order` / `metadata` / `onBoot(kernel:)` / `onShutdown(kernel:)`；内部 `makeContentView()`）
- `ChatEmptyStateSuggestions`（internal：`visible(from:contextID:)`）
- `pluginLocalization`（public let，绑定本模块资源 bundle）
- `ChatEmptyStateView`（internal SwiftUI `View`：`suggestions` / `onSelect`）

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **ChatEmptyStatePlugin**（3 条）：由 `showsWithoutSelectedConversation`、`hidesWhenConversationHasMessages`、`filtersSuggestions` 等用例锁定；覆盖空态条目的互斥槽位与占满高度、有消息时让位给消息列表、示例提示按上下文过滤。
- **ChatEmptyStatePluginEdge**（9 条）：由 `bootsWithoutChatProvider`、`bootsWithoutMessageProvider`、`bootsWithoutConversationProvider` 等用例锁定；覆盖缺少 Chat / Message / Conversation Provider 时仍能启动、重复卸载的幂等性，以及建议 / 上下文 / 消息 / 选中项四类变化对聊天条目的刷新。
- **ChatEmptyStateViewLayout**（6 条）：由 `bodyEvaluatesWithoutSuggestions`、`bodyEvaluatesWithSuggestions`、`onSelectClosureIsInvocable` 等用例锁定；覆盖空态视图在无建议、有建议与离屏宿主三种条件下的构建与渲染，以及点击回调可调用。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | ChatEmptyStatePlugin | showsWithoutSelectedConversation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `showsWithoutSelectedConversation` |
| 2 | ChatEmptyStatePlugin | hidesWhenConversationHasMessages | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `hidesWhenConversationHasMessages` |
| 3 | ChatEmptyStatePlugin | filtersSuggestions | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `filtersSuggestions` |
| 4 | ChatEmptyStatePluginEdge | bootsWithoutChatProvider | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `bootsWithoutChatProvider` |
| 5 | ChatEmptyStatePluginEdge | bootsWithoutMessageProvider | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `bootsWithoutMessageProvider` |
| 6 | ChatEmptyStatePluginEdge | bootsWithoutConversationProvider | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `bootsWithoutConversationProvider` |
| 7 | ChatEmptyStatePluginEdge | shutdownIsIdempotent | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `shutdownIsIdempotent` |
| 8 | ChatEmptyStatePluginEdge | contentViewUsesRegisteredSuggestionsAndActiveContext | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contentViewUsesRegisteredSuggestionsAndActiveContext` |
| 9 | ChatEmptyStatePluginEdge | suggestionObserverRefreshesChatItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `suggestionObserverRefreshesChatItems` |
| 10 | ChatEmptyStatePluginEdge | activeContextChangeRefreshesChatItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `activeContextChangeRefreshesChatItems` |
| 11 | ChatEmptyStatePluginEdge | messageChangesOnlyRefreshSelectedConversation | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `messageChangesOnlyRefreshSelectedConversation` |
| 12 | ChatEmptyStatePluginEdge | selectionChangeRefreshesChatItems | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectionChangeRefreshesChatItems` |
| 13 | ChatEmptyStateViewLayout | bodyEvaluatesWithoutSuggestions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bodyEvaluatesWithoutSuggestions` |
| 14 | ChatEmptyStateViewLayout | bodyEvaluatesWithSuggestions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `bodyEvaluatesWithSuggestions` |
| 15 | ChatEmptyStateViewLayout | onSelectClosureIsInvocable | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `onSelectClosureIsInvocable` |
| 16 | ChatEmptyStateViewLayout | offscreenHostingRendersWithoutSuggestions | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `offscreenHostingRendersWithoutSuggestions` |
| 17 | ChatEmptyStateViewLayout | offscreenHostingRendersSuggestionRows | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `offscreenHostingRendersSuggestionRows` |
| 18 | ChatEmptyStateViewLayout | offscreenHostingRendersSingleSuggestion | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `offscreenHostingRendersSingleSuggestion` |

> 说明：全部 **18 条场景**对应 `Tests/` 下的真实测试声明，改动测试时须同步本表。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（3 条）
- **P1**: 其余功能性用例（10 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（5 条）

## 跨平台说明

- Package 声明: macOS 14+
- 18 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiPluginChatEmptyState
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
