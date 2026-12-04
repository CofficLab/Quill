# TestPlan — ProviderMessageSender

## 包概述

ProviderMessageSender Lumi 编辑器 Provider。

平台: macOS 14+, iOS 17+
测试文件: 5 个，用例总数: 44

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `DefaultMessageSender`
- `DefaultMessageSenderObserverHandle`
- `MessageSenderEvent`
- `SendingStateObserverHandle`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **综合**（9 条）：由 `commitsUserMessageBeforeStartingTurn`、`preservesQueueBeforeDeferredTurnStart`、`sendsMessageThroughLoop` 等用例锁定；改动该模块时优先跑对应测试文件。

- **DefaultMessageSender 回合中再发送的守门**（9 条）：由 `suspendedTurnQueuesNextMessage`、`externallyDrivenTurnQueuesNextMessage` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ProviderMessageSender**（4 条）：由 `commitsCollapsedBlocksIntoMetadata`、`rebasesCollapsedBlocksAfterTrim` 等用例锁定；改动该模块时优先跑对应测试文件。
- **DefaultMessageSender 观察者与取消分支**（14 条）：由 `sendingStateObserverReceivesChanges`、`cancellingPendingMessageUpdatesQueue`、`cancelCurrentRequestWithSenderWorkSynthesizesCancelledEvent` 等用例锁定发送状态观察者生命周期、附件挂起池移除、待发队列取消、回合取消与 AgentLoop 事件映射。
- **MessageSendingProviding 默认实现**（4 条）：由 `defaultAttachmentReadGateIsNoop`、`defaultObserverRegistrationReturnsNoopHandle`、`defaultCollapsedBlockCommitsForwardToLegacyOverloads` 等用例锁定协议扩展默认实现（附件读取门禁为空、空观察者句柄、折叠块提交退化为旧重载）。
- **DefaultMessageSender 附件读取门禁**（3 条）：由 `attachmentReadCountTracksBeginAndEnd`、`waitResumesWhenLastReadEnds`、`waitReturnsImmediatelyWhenIdle` 锁定；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | 综合 | 用户消息提交完成后即可读取，回合执行可随后启动 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commitsUserMessageBeforeStartingTurn` |
| 2 | 综合 | 提交后回合尚未调度时，连续发送仍进入队列 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `preservesQueueBeforeDeferredTurnStart` |
| 3 | 综合 | 发送消息会创建会话、落用户消息并运行 Agent Loop | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sendsMessageThroughLoop` |
| 4 | 综合 | 发送回合通过观察者发出 started 和 completed | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sendsTurnEvents` |
| 5 | 综合 | 附件挂起池随消息送出并编码进 metadata | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sendsAttachments` |
| 6 | 综合 | 仅附件也可以发送，且正文保持为空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `sendsAttachmentOnlyMessage` |
| 7 | 综合 | 同一会话发送中时新消息进入 pending 队列，回合结束后依次发出 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `queuesWhileSending` |
| 8 | 综合 | resumeTurn 转发到 AgentLoop（无匹配挂起点时抛出明确错误） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resumesTurn` |
| 9 | 综合 | 并发带附件发送按触发顺序落库 | 第一条编码慢、第二条编码快 | 先后触发两次 `commitUserMessageInBackground` | 时间线先出现第一条，第二条进入待发队列（顺序不反转） | P0 | ✅ 已覆盖 | `concurrentAttachmentSendsKeepCallOrder` |
| 10 | DefaultMessageSender 回合中再发送的守门 | 回合挂起期间再次发送应进入待发队列 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `suspendedTurnQueuesNextMessage` |
| 11 | DefaultMessageSender 回合中再发送的守门 | 外部拉起的回合期间再次发送应进入待发队列 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `externallyDrivenTurnQueuesNextMessage` |
| 12 | DefaultMessageSender 回合中再发送的守门 | ask_user 挂起期间的新消息直接落库，不入队 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `askUserSuspensionLetsNewMessageLandImmediately` |
| 13 | DefaultMessageSender 回合中再发送的守门 | 授权挂起期间的新消息进入待发队列 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `authorizationSuspensionQueuesNewMessage` |
| 14 | DefaultMessageSender 回合中再发送的守门 | 回合到达终态后队列排空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `terminalOutcomeDrainsQueue` |
| 15 | DefaultMessageSender 回合中再发送的守门 | 回合挂起时队列不排空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `suspendedOutcomeDoesNotDrainQueue` |
| 16 | DefaultMessageSender 回合中再发送的守门 | resumeTurn 完成后队列排空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `resumeTurnDrainsQueueOnTerminalOutcome` |
| 17 | DefaultMessageSender 回合中再发送的守门 | 会话空闲时发送仍然直接落库 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `idleConversationSendsImmediately` |
| 18 | ProviderMessageSender | 折叠块随用户消息落库，区间落在正文范围内 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `commitsCollapsedBlocksIntoMetadata` |
| 19 | ProviderMessageSender | 正文被 trim 后折叠块区间同步平移 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rebasesCollapsedBlocksAfterTrim` |
| 20 | ProviderMessageSender | 不携带折叠块时 metadata 里没有折叠块 key | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `omitsCollapsedBlocksKeyWhenAbsent` |
| 21 | ProviderMessageSender | 排队中的消息在回放时保留折叠块 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `preservesCollapsedBlocksThroughQueue` |
| 22 | ProviderMessageSender | 折叠块覆盖的首尾空白被 trim 时只裁短区间，不丢弃整块 | 正文首尾带换行，块覆盖全文 | 提交用户消息 | 正文 trim 后仍保留同一个 chip 区间 | P0 | ✅ 已覆盖 | `clipsCollapsedBlockWhenTrimRemovesSurroundingWhitespace` |
| 23 | DefaultMessageSender 回合中再发送的守门 | ask_user 挂起但队列非空时，新消息排在已有消息之后 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `askUserSuspensionDoesNotBypassQueuedMessages` |
| 24 | DefaultMessageSender 附件读取门禁 | 附件读取计数随 begin / end 增减，多余的 end 不会变负 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `attachmentReadCountTracksBeginAndEnd` |
| 25 | DefaultMessageSender 附件读取门禁 | 最后一个附件读取结束时唤醒等待中的发送入口 | 一次在途读取 + 等待任务 | `endAttachmentRead()` 后等待任务恢复 | 结束前未恢复，结束后恢复 | P0 | ✅ 已覆盖 | `waitResumesWhenLastReadEnds` |
| 26 | DefaultMessageSender 附件读取门禁 | 没有在途读取时等待立即返回 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `waitReturnsImmediatelyWhenIdle` |
| 27 | DefaultMessageSender 观察者与取消分支 | 发送状态观察者收到 isSending 变化 | 已注册发送状态观察者 | 执行 resumeTurn（isSending 先 true 后 false） | 观察者依次收到 true、false | P1 | ✅ 已覆盖 | `sendingStateObserverReceivesChanges` |
| 28 | DefaultMessageSender 观察者与取消分支 | 注销后的发送状态观察者不再收到通知，且重复注销无副作用 | 已注册并注销观察者（连续 cancel 两次） | 执行 resumeTurn | 不再收到任何通知，且不崩溃 | P1 | ✅ 已覆盖 | `cancelledSendingStateObserverStopsReceiving` |
| 29 | DefaultMessageSender 观察者与取消分支 | 通知过程中被注销的观察者不会被调用 | 先注册的观察者在回调里注销后注册的观察者 | 执行 resumeTurn | 后注册观察者收到 0 次通知 | P1 | ✅ 已覆盖 | `observerCancelledDuringNotificationIsSkipped` |
| 30 | DefaultMessageSender 观察者与取消分支 | 令牌释放后自动停止接收 | 观察者令牌被置为 nil（仅弱引用残留） | 执行 resumeTurn | 不再收到通知，弱引用条目被清理 | P1 | ✅ 已覆盖 | `releasedSendingStateObserverIsDropped` |
| 31 | DefaultMessageSender 观察者与取消分支 | 移除图片附件仅在命中时发出变更通知 | 挂起池内有一条图片附件 | 移除该附件，再移除一个不存在的 id | 附件清空；attachmentsChanged 共 2 次（新增 + 命中移除），未命中不通知 | P1 | ✅ 已覆盖 | `removingImageAttachmentNotifiesOnlyWhenRemoved` |
| 32 | DefaultMessageSender 观察者与取消分支 | 移除文件附件仅在命中时发出变更通知 | 挂起池内有一条文件附件 | 移除该附件，再移除一个不存在的 id | 附件清空；attachmentsChanged 共 2 次，未命中不通知 | P1 | ✅ 已覆盖 | `removingFileAttachmentNotifiesOnlyWhenRemoved` |
| 33 | DefaultMessageSender 观察者与取消分支 | 取消待发消息会更新队列并发出通知 | 回合运行中，队列里有两条待发消息 | 对未知会话取消；再依次取消队首与队尾 | 未知会话不通知；取消队首后剩余一条；取消队尾后队列条目整体删除；每次取消都通知 | P1 | ✅ 已覆盖 | `cancellingPendingMessageUpdatesQueue` |
| 34 | DefaultMessageSender 观察者与取消分支 | 排空队列时保留尚未发出的条目 | 回合运行中，队列里有两条待发消息 | 回合到达终态触发排空 | 第一条落库，队列保留第二条 | P1 | ✅ 已覆盖 | `drainingQueueKeepsRemainingEntries` |
| 35 | DefaultMessageSender 观察者与取消分支 | 显式指定其他会话时提交会切换选中会话 | 已创建两个会话，当前选中第二个 | 显式指定第一个会话提交消息 | 选中会话切换为第一个，消息落进第一个会话 | P1 | ✅ 已覆盖 | `explicitConversationBecomesSelection` |
| 36 | DefaultMessageSender 观察者与取消分支 | AgentLoop 事件映射到发送器观察者事件 | 已注册发送器观察者 | 依次投递 started/toolCallsReceived/llmResponseReceived/cancelled/failed | 过程事件不产生通知；cancelled 映射为 turnCompleted(.cancelled)，failed 映射为 turnFailed(reason) | P1 | ✅ 已覆盖 | `agentLoopEventsNotifySenderObservers` |
| 37 | DefaultMessageSender 观察者与取消分支 | 没有选中会话时取消是无操作 | 会话管理器没有选中会话 | 调用 cancelCurrentRequest | 直接返回，isSending 保持 false | P1 | ✅ 已覆盖 | `cancelCurrentRequestWithoutSelectionIsNoop` |
| 38 | DefaultMessageSender 观察者与取消分支 | 会话空闲且没有在途回合时取消是无操作 | 有选中会话但没有任何在途回合 | 调用 cancelCurrentRequest | 不产生任何事件，isSending 保持 false | P1 | ✅ 已覆盖 | `cancelCurrentRequestWithIdleSessionIsNoop` |
| 39 | DefaultMessageSender 观察者与取消分支 | 外部拉起的回合期间取消不合成事件，队列保持不动 | AgentLoop 处于 running，发送器没有账本条目，队列有一条消息 | 调用 cancelCurrentRequest | 不合成 cancelled 事件，待发队列原样保留 | P1 | ✅ 已覆盖 | `cancelCurrentRequestWithExternalAgentTurnKeepsQueue` |
| 40 | DefaultMessageSender 观察者与取消分支 | 发送器有在途回合时取消会合成 cancelled 事件并清空账本 | 消息已提交但回合跟踪任务尚未调度 | 调用 cancelCurrentRequest | 发出 turnCompleted(.cancelled)，isSending 归位，队列按终态排空 | P1 | ✅ 已覆盖 | `cancelCurrentRequestWithSenderWorkSynthesizesCancelledEvent` |
| 41 | MessageSendingProviding 默认实现 | 默认实现：不跟踪附件读取 | 只实现协议必需成员的最小发送器 | 调用 pendingAttachmentReadCount / begin / end / waitForAttachmentReads | 计数恒为 0，等待立即返回 | P2 | ✅ 已覆盖 | `defaultAttachmentReadGateIsNoop` |
| 42 | MessageSendingProviding 默认实现 | 默认实现：观察者注册返回空句柄且可注销 | 只实现协议必需成员的最小发送器 | 注册观察者并连续 cancel 两次 | 回调永不触发，重复 cancel 无副作用 | P2 | ✅ 已覆盖 | `defaultObserverRegistrationReturnsNoopHandle` |
| 43 | MessageSendingProviding 默认实现 | 默认实现：携带折叠块的提交退化为无折叠块提交 | 只实现协议必需成员的最小发送器 | 调用带 collapsedBlocks 的同步与后台提交重载 | 转发到不带折叠块的重载，内容被记录且返回有效提交结果 | P1 | ✅ 已覆盖 | `defaultCollapsedBlockCommitsForwardToLegacyOverloads` |
| 44 | MessageSendingProviding 默认实现 | 提交结果与待发消息条目的取值 | — | 读取 wasQueued 与 PendingChatMessage 各字段 | userMessageID 为 nil 时 wasQueued 为 true；待发条目默认附件与折叠块为空 | P2 | ✅ 已覆盖 | `commitAndPendingMessageValues` |

> 说明：全部 **44 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 3 / 3
- P1: 已覆盖 38 / 38
- P2: 已覆盖 3 / 3
- **合计: 44 / 44**（仅表示清单场景，非源码覆盖率）
- 源码行覆盖率：`swift test --enable-code-coverage` 实测 `Sources/ProviderMessageSender` 共 697 行，未覆盖 50 行，行覆盖率 92.8%（函数覆盖率 77.8%）。剩余未覆盖行全部是 `Self.verbose == false` 的日志正文，运行时不可达。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（3 条）
- **P1**: 其余功能性用例（38 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（3 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 44 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/ProviderMessageSender
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
