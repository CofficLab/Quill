# TestPlan — ProviderAgentLoop

## 包概述

ProviderAgentLoop 的实现包，包含 13 个主要类型；当前测试覆盖 52 条用例。

平台: macOS 14+, iOS 17+
测试文件: 7 个，用例总数: 52

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `AgentLoopFailure`
- `AgentLoopEvent`
- `AgentLoopOutcome`
- `AgentLoopProviding`
- `AgentLoopRetryLifecycleEvent`
- `AgentLoopRetryLifecycleObserverHandle`
- `AgentLoopRetryLifecycleProviding`
- `AgentLoopState`
- `AgentLoopSuspension`
- `AgentTurnResumeRequest`
- `DefaultAgentLoopObserverHandle`
- `DefaultAgentLoopProvider`
- `SubagentToolPolicy`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **AgentLoopFullLoop**（6 条）：由 `usesStreamingPath`、`emptyResponseKeepsReasoningOnErrorMessage`、`toolCallLoop` 等用例锁定；改动该模块时优先跑对应测试文件。
- **综合**（13 条）：由 `networkFailureIsRetryable`、`systemTLSFailureIsRetryable`、`classifiesHTTPFailures` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ThinkingDeltaStage**（1 条）：由 `thinkingDeltaDoesNotFlipStreamingStageEndToEnd` 锁定；改动流式阶段分派时优先跑对应测试文件。
- **DefaultAgentLoopToolCapability**（2 条）：由 `requestOmitsToolsWhenModelDoesNotSupportThem`、`requestKeepsToolsWhenModelSupportsThem` 锁定；改动请求组装的工具过滤时优先跑对应测试文件。
- **SubagentToolPolicy**（3 条）：由 `childToolsExcludeDelegationToolItself`、`childToolsKeepOnlyParallelReadOnlyInOrder`、`childToolsOfEmptyRegistryIsEmpty` 锁定；改动子会话工具过滤契约时优先跑对应测试文件。
- **AgentLoopContract**（13 条）：由 `outcomeTerminality`、`askUserSuspensionDetection`、`defaultRetryTurn` 等用例锁定；改动终态判定、挂起点判别、失败归类或协议默认实现时优先跑对应测试文件。
- **DefaultAgentLoopProviderCoverage**（14 条）：由 `cancelTurnClearsSuspension`、`secondRunTurnWhileRunningFails`、`nonVisionModelStripsImages` 等用例锁定；改动取消/并发保护/生命周期钩子/模型能力过滤/批次续跑时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | AgentLoopFullLoop | 流式 Provider 优先走 streamComplete 并写入流式 store | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `usesStreamingPath` |
| 2 | AgentLoopFullLoop | 空响应失败时思考内容随错误消息落库 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `emptyResponseKeepsReasoningOnErrorMessage` |
| 3 | AgentLoopFullLoop | 工具调用循环：assistant 带工具 → 执行 → 结果回传 → 最终回复 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toolCallLoop` |
| 4 | AgentLoopFullLoop | build 模式高风险工具挂起等待用户响应，响应后执行并完成 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `highRiskSuspensionAndResume` |
| 5 | AgentLoopFullLoop | chat 模式拒绝执行工具 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `chatModeBlocksTools` |
| 6 | AgentLoopFullLoop | 缓存 token 用量随 assistant 消息落库 | Provider 返回 cached=80 / cacheWrite=7 / cacheTotal=100 | `runTurn` 后读取 assistant 消息 | 三个缓存字段与响应一致 | P1 | ✅ 已覆盖 | `persistsCacheTokenUsage` |
| 7 | 综合 | 结构化失败将网络错误标记为可重试 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `networkFailureIsRetryable` |
| 8 | 综合 | 系统 TLS 错误会归类为可重试网络失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `systemTLSFailureIsRetryable` |
| 9 | 综合 | 结构化失败区分限流、服务端和鉴权错误 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `classifiesHTTPFailures` |
| 10 | 综合 | 529 过载失败保留服务端给出的退避建议 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `overloadedFailureCarriesRetryAfter` |
| 11 | 综合 | 没有服务端建议时退避时长为空 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `failureWithoutRetryAfterHasNoDelay` |
| 12 | 综合 | 鉴权、配置和上下文错误默认不可自动重试 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `nonRetryableFailuresRemainNonRetryable` |
| 13 | 综合 | 空响应归类为可重试失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `emptyResponseIsRetryable` |
| 14 | 综合 | 用户文本文件附件会转换为 LLM 用户正文 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `messageToLLMMessagePreservesUserFile` |
| 15 | 综合 | 工具结果图片关联到 tool 消息而不是 assistant | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toolResultImageIsAttachedToToolMessage` |
| 16 | 综合 | Loop 通过 LLM Provider 生成 assistant 消息并更新状态 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `runsTurn` |
| 17 | 综合 | Loop 通过 LLM Provider 生成 assistant 消息 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `runsWithLLMProvider` |
| 18 | 综合 | 创建 Loop 时依赖全部注入，直接可用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `constructorInjection` |
| 19 | 综合 | resumeTurn 无挂起点时抛出 invalidResumeRequest | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `resumeTurnWithoutSuspensionThrows` |
| 20 | ThinkingDeltaStage | 端到端：思考增量不会让流式阶段翻成 generating | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `thinkingDeltaDoesNotFlipStreamingStageEndToEnd` |
| 21 | DefaultAgentLoopToolCapability | 模型声明不支持工具时请求不得带工具 Schema | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `requestOmitsToolsWhenModelDoesNotSupportThem` |
| 22 | DefaultAgentLoopToolCapability | 模型声明支持工具时请求仍带工具 Schema | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requestKeepsToolsWhenModelSupportsThem` |
| 23 | SubagentToolPolicy | 子会话工具表不得包含委托工具自身 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `childToolsExcludeDelegationToolItself` |
| 24 | SubagentToolPolicy | 子会话工具表只保留只读并发工具且保持注册顺序 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `childToolsKeepOnlyParallelReadOnlyInOrder` |
| 25 | SubagentToolPolicy | 空工具表过滤后仍为空 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `childToolsOfEmptyRegistryIsEmpty` |
| 26 | AgentLoopContract | 回合终态判定：完成 / 失败 / 取消是终态，挂起不是 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `outcomeTerminality` |
| 27 | AgentLoopContract | ask_user 提问判别：前缀、载荷结构、toolCallId 与 question 都要成立 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `askUserSuspensionDetection` |
| 28 | AgentLoopContract | 授权挂起判别：载荷带 kind 字段即为授权请求 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `authorizationSuspensionDetection` |
| 29 | AgentLoopContract | 挂起点默认 toolCallID 为空且支持等值比较 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `suspensionDefaultsAndEquality` |
| 30 | AgentLoopContract | 流中断、解码失败与未知错误归类 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `classifiesRemainingVendorErrors` |
| 31 | AgentLoopContract | 读取 Key 失败归类为鉴权失败且不可自动重试 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `apiKeyAccessFailureIsAuthentication` |
| 32 | AgentLoopContract | 超时与兜底分类：系统超时、408/504、425/403、未分类状态码与超时文案 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `classifiesTimeoutsAndFallbacks` |
| 33 | AgentLoopContract | 上下文超限文案识别覆盖全部关键词 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contextLimitSummaries` |
| 34 | AgentLoopContract | AgentLoopFailure 编解码往返保留全部字段 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `failureCodableRoundTrip` |
| 35 | AgentLoopContract | AgentLoopError 提供可读描述 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `agentLoopErrorDescriptions` |
| 36 | AgentLoopContract | 工具批次终态判定：全部调用都有结果才算终态 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `terminalToolBatchDetection` |
| 37 | AgentLoopContract | 协议默认实现：空观察者句柄、无失败快照、自动回复默认不抑制 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `protocolDefaultImplementations` |
| 38 | AgentLoopContract | 默认 retryTurn：仅失败态可重试，其余抛 invalidRetryRequest | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `defaultRetryTurn` |
| 39 | DefaultAgentLoopProviderCoverage | 用户图片附件转换为 LLM 图片块，非法 base64 被跳过 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `userImageAttachmentsBecomeLLMImages` |
| 40 | DefaultAgentLoopProviderCoverage | 插入用户消息会自动触发回合 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `insertingUserMessageAutoRunsTurn` |
| 41 | DefaultAgentLoopProviderCoverage | 生命周期钩子在回合各节点触发并可改写请求消息 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `lifecycleHooksFireAroundTurn` |
| 42 | DefaultAgentLoopProviderCoverage | 回合开始钩子里取消会让本回合以取消收场 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `turnStartedHookCancelEndsTurnCancelled` |
| 43 | DefaultAgentLoopProviderCoverage | 取消挂起的回合会清空挂起点并通知观察者 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `cancelTurnClearsSuspension` |
| 44 | DefaultAgentLoopProviderCoverage | 空闲会话取消后状态为已取消且挂起点为空 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `cancelIdleTurn` |
| 45 | DefaultAgentLoopProviderCoverage | 回合进行中再次 runTurn 直接返回 already running | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `secondRunTurnWhileRunningFails` |
| 46 | DefaultAgentLoopProviderCoverage | 恢复挂起后继续执行同批次剩余的工具调用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resumeExecutesRemainingToolCalls` |
| 47 | DefaultAgentLoopProviderCoverage | 挂起点对应的 assistant 消息缺失时恢复被拒绝 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `resumeWithoutAssistantMessageThrows` |
| 48 | DefaultAgentLoopProviderCoverage | 声明不支持视觉的模型不会收到图片块 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `nonVisionModelStripsImages` |
| 49 | DefaultAgentLoopProviderCoverage | LLM 请求失败会落库错误消息并让回合失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `llmFailureAppendsErrorMessage` |
| 50 | DefaultAgentLoopProviderCoverage | 已执行结果携带 awaitingUserResponse 时由结果内容构造挂起点 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `executedResultAwaitingUserResponseCreatesSuspension` |
| 51 | DefaultAgentLoopProviderCoverage | 工具结果的图片附件与交互状态会映射到消息层 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `toolResultImagesAndInteractionStateAreConverted` |
| 52 | DefaultAgentLoopProviderCoverage | 会话绑定的模型路由优先于全局选中项 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `conversationBoundModelRouteIsUsed` |

> 说明：全部 **52 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 20 / 20
- P1: 已覆盖 26 / 26
- P2: 已覆盖 6 / 6
- **合计: 52 / 52**（仅表示清单场景，非源码覆盖率）

源码行覆盖率（`swift test --enable-code-coverage`，仅本包 `Sources/`）: **81.2%**（1112 行 / 209 行未覆盖）。
未覆盖部分为 `Self.verbose` 关闭时的日志分支、`@available(*, unavailable)` 的 legacy 回合路径，以及只被 legacy 路径调用的私有方法（`executeToolCall` / `incompleteToolCallMessage` / `latestAssistantToolCalls` / `executePendingToolCalls` / `appendError(content:)`）。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（20 条）
- **P1**: 其余功能性用例（26 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（6 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 52 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/ProviderAgentLoop
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
