# TestPlan — ProviderLLMManager

## 包概述

ProviderLLMManager Lumi 的 LLM 供应商管理实现包，负责供应商注册/注销与选中态、全局模型 ID 路由、动态模型列表、流式回退、远程刷新后的选中态重校验，以及用户自定义云端供应商的配置校验与落盘。

平台: macOS 14+, iOS 17+
测试文件: 9 个，用例总数: 84

核心组件（源码目录）:
- `ProviderLLMManager/`
- `Errors/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `DefaultLLMManager`
- `DefaultLLMManagerObserverHandle`
- `LLMProviderManagerError`
- `LLMManagerEvent`
- `ProviderChangeReason`
- `ModelSelectionReason`
- `LLMManagerObserverHandle`
- `LLMManagerUserDefaults`
- `LLMModelRoute`
- `LLMManaging`
- `UserDefinedCloudProviderStoreProviding`
- `UserDefinedCloudModel`
- `UserDefinedCloudProviderConfiguration`
- `UserDefinedCloudProviderError`
- `UserDefinedCloudProvider`
- `UserDefinedCloudProviderStore`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **DefaultLLMManagerRoutingCoverage**（8 条）：由 `managerProviderInfoIsStable`、`streamCompleteRoutesToStreamingProvider`、`streamCompleteFallsBackToComplete` 等用例锁定；锁定流式路由、无流式能力时的回退、解析失败分支与错误描述；改动该模块时优先跑对应测试文件。
- **DefaultLLMProviderManagerProviding**（22 条）：由 `registerPreservesOrderAndReplaces`、`registerEmptyIDThrows`、`unregisterFallsBackSelection` 等用例锁定；改动该模块时优先跑对应测试文件。
- **DynamicModelList**（5 条）：由 `staticProviderUnchanged`、`remoteProviderDynamicModels`、`remoteProviderRefresh` 等用例锁定；改动该模块时优先跑对应测试文件。
- **LLMManagingDefaults**（6 条）：由 `defaultObserverRegistrationReturnsNoopHandle`、`defaultSelectedModelIDDerivation`、`defaultModelIDGeneration` 等用例锁定；锁定协议扩展默认实现（选中态推导、模型 ID 生成、路由查询、按全局 ID 选择、远程刷新广播为空操作、空观察者句柄）；改动该模块时优先跑对应测试文件。
- **RemoteModelRefreshSelection**（3 条）：由 `selectionRevalidatedAfterRemoteRefresh`、`noSelectionChangeWhenSelectionStillValid`、`requestUsesRevalidatedSelection` 等用例锁定；锁定远程刷新移除选中模型后的重校验、广播与请求路由；改动该模块时优先跑对应测试文件。
- **UserDefinedCloudProviderConfiguration**（18 条）：由 `rejectsEmptyOrWhitespaceDisplayName`、`trimsDisplayName`、`rejectsEmptyIdentifier` 等用例锁定；改动该模块时优先跑对应测试文件。
- **UserDefinedCloudProviderPersistenceFailure**（2 条）：由 `upsertRollsBackWhenPersistFails`、`removeRollsBackWhenPersistFails` 等用例锁定；锁定落盘失败时不得注册 / 注销供应商、不得改写内存配置；改动该模块时优先跑对应测试文件。
- **UserDefinedCloudProviderStore**（14 条）：由 `upsertPersistsAndRegistersProvider`、`upsertReplacesConfigurationWithSameIdentifier`、`upsertRejectsInvalidConfigurationWithoutSideEffects` 等用例锁定；改动该模块时优先跑对应测试文件。
- **UtilityModelRoute**（6 条）：由 `validDeclarationReturnsUtilityRoute`、`missingDeclarationReturnsNil`、`emptyDeclarationReturnsNil` 等用例锁定；锁定轻量模型路由的声明解析与各类回退到 nil 的分支；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | DefaultLLMManagerRoutingCoverage | 管理器自身的供应商身份元数据稳定 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `managerProviderInfoIsStable` |
| 2 | DefaultLLMManagerRoutingCoverage | streamComplete 路由到实现了流式能力的供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `streamCompleteRoutesToStreamingProvider` |
| 3 | DefaultLLMManagerRoutingCoverage | streamComplete 在供应商没有流式能力时回退到 complete | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `streamCompleteFallsBackToComplete` |
| 4 | DefaultLLMManagerRoutingCoverage | streamComplete 沿用请求自带模型并尊重显式供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `streamCompleteHonoursRequestRouting` |
| 5 | DefaultLLMManagerRoutingCoverage | 请求的全局模型 ID 没有路由时抛 modelNotFound | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unknownModelIDThrowsModelNotFound` |
| 6 | DefaultLLMManagerRoutingCoverage | 请求的供应商未注册时抛 providerNotFound | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unknownProviderThrowsProviderNotFound` |
| 7 | DefaultLLMManagerRoutingCoverage | 供应商没有默认模型时回退到模型池第一项 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `providerWithoutDefaultModelFallsBackToFirstModel` |
| 8 | DefaultLLMManagerRoutingCoverage | 管理器错误提供可读描述 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `managerErrorDescriptions` |
| 9 | DefaultLLMProviderManagerProviding | 注册保持插入顺序，重复注册覆盖并保持原位置 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `registerPreservesOrderAndReplaces` |
| 10 | DefaultLLMProviderManagerProviding | 注册空 id 抛 emptyProviderID | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `registerEmptyIDThrows` |
| 11 | DefaultLLMProviderManagerProviding | 注销后不可再查到，注销选中项回退到第一个供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unregisterFallsBackSelection` |
| 12 | DefaultLLMProviderManagerProviding | 注销不存在的 id 无副作用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unregisterUnknownIsNoop` |
| 13 | DefaultLLMProviderManagerProviding | 首次注册自动选中第一个供应商并落到默认模型 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `firstRegistrationSelectsDefault` |
| 14 | DefaultLLMProviderManagerProviding | select 切换供应商与模型，并校验模型归属 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectSwitchesProviderAndModel` |
| 15 | DefaultLLMProviderManagerProviding | 重复的供应商模型名通过全局模型 ID 唯一路由 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `globalModelIDDisambiguatesDuplicateProviderModelNames` |
| 16 | DefaultLLMProviderManagerProviding | 旧版全局供应商和模型设置等所属 Provider 注册后再迁移 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `legacyGlobalSelectionWaitsForItsProvider` |
| 17 | DefaultLLMProviderManagerProviding | 选中模型不属于当前供应商时，发送回退默认模型 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `staleSelectedModelFallsBackToDefault` |
| 18 | DefaultLLMProviderManagerProviding | complete 路由到选中供应商并补充解析出的模型 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `completeRoutesToSelectedProvider` |
| 19 | DefaultLLMProviderManagerProviding | 请求显式供应商时优先于全局选中供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `completeRoutesToExplicitProvider` |
| 20 | DefaultLLMProviderManagerProviding | 请求自带模型时优先使用，不覆盖选中模型 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `completePrefersRequestModel` |
| 21 | DefaultLLMProviderManagerProviding | 请求自带模型不属于选中供应商时回退解析模型 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requestModelNotOwnedByProviderFallsBack` |
| 22 | DefaultLLMProviderManagerProviding | 无供应商时 complete 抛 noProviderConfigured | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `completeWithoutProvidersThrows` |
| 23 | DefaultLLMProviderManagerProviding | complete 不改变持久化选中态（纯读取） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `completeDoesNotMutateSelection` |
| 24 | DefaultLLMProviderManagerProviding | 管理器作为 LLMProviding 的身份标识稳定 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `managerIdentityIsStable` |
| 25 | DefaultLLMProviderManagerProviding | 注册/覆盖/注销投递 providersChanged 事件，首次注册与清空选中态均带 selectionChanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `observersReceiveProviderChanges` |
| 26 | DefaultLLMProviderManagerProviding | 注销不存在的 id 不投递 providersChanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unregisterUnknownDoesNotNotify` |
| 27 | DefaultLLMProviderManagerProviding | 首次注册自动选中并投递 selectionChanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `firstRegistrationNotifiesSelection` |
| 28 | DefaultLLMProviderManagerProviding | select 切换供应商时投递 selectionChanged，重复选中不投递 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `selectNotifiesOnlyOnChange` |
| 29 | DefaultLLMProviderManagerProviding | 恢复持久化选中后，首次注册投递 .appRestore；后续注册回退为 .providerChanged | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `restoredSelectionBroadcastsAppRestoreOnce` |
| 30 | DefaultLLMProviderManagerProviding | 无持久化选中时不广播 .appRestore | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `noRestoredSelectionDoesNotBroadcastAppRestore` |
| 31 | DynamicModelList | 静态供应商行为不变：models/modelRoute 仍走静态列表 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `staticProviderUnchanged` |
| 32 | DynamicModelList | 远程 provider：availableModels 生效于 models/modelRoute/modelID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `remoteProviderDynamicModels` |
| 33 | DynamicModelList | 远程 provider：刷新后 availableModels 变化立即反映到读取路径 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `remoteProviderRefresh` |
| 34 | DynamicModelList | notifyModelsRefreshed 广播 modelsRefreshed 事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `modelsRefreshedEvent` |
| 35 | DynamicModelList | 选中远程模型后刷新仍保持有效（模型仍在动态池） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectionSurvivesRefresh` |
| 36 | LLMManagingDefaults | 默认实现：观察者注册返回空句柄且可注销 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultObserverRegistrationReturnsNoopHandle` |
| 37 | LLMManagingDefaults | 默认实现：由选中供应商与模型推导全局模型 ID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `defaultSelectedModelIDDerivation` |
| 38 | LLMManagingDefaults | 默认实现：生成全局模型 ID 并校验模型归属 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `defaultModelIDGeneration` |
| 39 | LLMManagingDefaults | 默认实现：按全局模型 ID 路由并反查供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `defaultModelRouteLookup` |
| 40 | LLMManagingDefaults | 默认实现：按全局模型 ID 选择并忽略无效 ID | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `defaultSelectByModelID` |
| 41 | LLMManagingDefaults | 默认实现：远程刷新广播为空操作 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultNotifyModelsRefreshedIsNoop` |
| 42 | RemoteModelRefreshSelection | 刷新移除当前选中的远程模型后重校验为默认模型并广播选择变化 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `selectionRevalidatedAfterRemoteRefresh` |
| 43 | RemoteModelRefreshSelection | 刷新后选中模型仍然有效时不广播选择变化 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `noSelectionChangeWhenSelectionStillValid` |
| 44 | RemoteModelRefreshSelection | 刷新移除选中的远程模型后，请求不再静默回退到失效模型 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requestUsesRevalidatedSelection` |
| 45 | UserDefinedCloudProviderConfiguration | 名称为空或全是空白时校验失败（空串与空白串） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsEmptyOrWhitespaceDisplayName` |
| 46 | UserDefinedCloudProviderConfiguration | 校验通过后名称去掉首尾空白 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trimsDisplayName` |
| 47 | UserDefinedCloudProviderConfiguration | ID 为空时校验失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsEmptyIdentifier` |
| 48 | UserDefinedCloudProviderConfiguration | Base URL 非法时校验失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsInvalidBaseURL` |
| 49 | UserDefinedCloudProviderConfiguration | HTTP 与 HTTPS 的 Base URL 都合法 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `acceptsHTTPAndHTTPSBaseURL` |
| 50 | UserDefinedCloudProviderConfiguration | 校验通过后 Base URL 去掉首尾空白 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trimsBaseURL` |
| 51 | UserDefinedCloudProviderConfiguration | 模型列表为空时校验失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsEmptyModelList` |
| 52 | UserDefinedCloudProviderConfiguration | 模型 ID 重复时校验失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsDuplicateModelIDs` |
| 53 | UserDefinedCloudProviderConfiguration | 模型 ID 为空白时校验失败 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsBlankModelID` |
| 54 | UserDefinedCloudProviderConfiguration | 非正上下文窗口校验后被归一化为未知（回归 #1121） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `normalizesNonPositiveContextWindowToUnknown` |
| 55 | UserDefinedCloudProviderConfiguration | 默认模型不在列表中时回退到第一个模型 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `fallsBackToFirstModelWhenDefaultMissing` |
| 56 | UserDefinedCloudProviderConfiguration | 默认模型在列表中时保持不变 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `keepsDefaultModelWhenPresent` |
| 57 | UserDefinedCloudProviderConfiguration | Responses 格式关闭工具调用能力 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `responsesFormatDisablesToolSupport` |
| 58 | UserDefinedCloudProviderConfiguration | OpenAI 与 Anthropic 格式保留工具调用能力 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `otherFormatsKeepToolSupport` |
| 59 | UserDefinedCloudProviderConfiguration | 未知的 API 格式原始值回退到 OpenAI | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `unknownAPIFormatFallsBackToOpenAI` |
| 60 | UserDefinedCloudProviderConfiguration | API Key 存储键按供应商 ID 隔离 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `apiKeyStorageKeyIsScopedByProviderID` |
| 61 | UserDefinedCloudProviderConfiguration | 官网为空串时解析为 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `websiteURLIsNilWhenEmpty` |
| 62 | UserDefinedCloudProviderConfiguration | 错误描述非空且为中文提示 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `errorDescriptionsAreNotEmpty` |
| 63 | UserDefinedCloudProviderPersistenceFailure | 落盘失败时新增回滚并抛 persistenceFailed | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `upsertRollsBackWhenPersistFails` |
| 64 | UserDefinedCloudProviderPersistenceFailure | 落盘失败时删除回滚并抛 persistenceFailed，供应商保持已注册 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `removeRollsBackWhenPersistFails` |
| 65 | UserDefinedCloudProviderStore | 新增供应商后配置落盘并注册到管理器 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `upsertPersistsAndRegistersProvider` |
| 66 | UserDefinedCloudProviderStore | 同一 ID 再次新增是覆盖而不是追加 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `upsertReplacesConfigurationWithSameIdentifier` |
| 67 | UserDefinedCloudProviderStore | 配置非法时新增失败且不落盘不注册 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `upsertRejectsInvalidConfigurationWithoutSideEffects` |
| 68 | UserDefinedCloudProviderStore | 未装配管理器时新增失败并报持久化错误 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `upsertFailsWhenManagerNotAttached` |
| 69 | UserDefinedCloudProviderStore | 删除供应商会注销运行时实例并更新磁盘配置 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeUnregistersProviderAndDeletesConfiguration` |
| 70 | UserDefinedCloudProviderStore | 删除不存在的 ID 是空操作 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removeIgnoresUnknownIdentifier` |
| 71 | UserDefinedCloudProviderStore | 重启后从磁盘恢复自定义供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `restoresConfigurationsFromDisk` |
| 72 | UserDefinedCloudProviderStore | 装配时把磁盘上的供应商注册进管理器 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `attachRegistersRestoredProviders` |
| 73 | UserDefinedCloudProviderStore | 磁盘上损坏的配置在加载时被丢弃 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `dropsInvalidConfigurationsWhenLoading` |
| 74 | UserDefinedCloudProviderStore | 加载时把非正上下文窗口归一化为未知（回归 #1121） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `normalizesNonPositiveContextWindowWhenLoading` |
| 75 | UserDefinedCloudProviderStore | 磁盘文件不存在时加载为空配置 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `loadsEmptyWhenFileMissing` |
| 76 | UserDefinedCloudProviderStore | 能识别某个 ID 是否为自定义供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reportsCustomProviderMembership` |
| 77 | UserDefinedCloudProviderStore | 自定义供应商按所选 API 格式暴露对应配置 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `userDefinedProviderExposesFormatSpecificConfiguration` |
| 78 | UserDefinedCloudProviderStore | 自定义供应商在管理器中暴露为云端供应商 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `userDefinedProviderIsRegisteredAsRemoteProvider` |
| 79 | UtilityModelRoute | 有效声明返回轻量模型路由 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `validDeclarationReturnsUtilityRoute` |
| 80 | UtilityModelRoute | 未声明轻量模型时返回 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `missingDeclarationReturnsNil` |
| 81 | UtilityModelRoute | 声明为空字符串时返回 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `emptyDeclarationReturnsNil` |
| 82 | UtilityModelRoute | 声明的模型不在模型池中时返回 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `declarationOutsidePoolReturnsNil` |
| 83 | UtilityModelRoute | 远程刷新下线推荐模型后回退 nil | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `retiredRemoteUtilityModelReturnsNil` |
| 84 | UtilityModelRoute | 未注册供应商返回 nil | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `unknownProviderReturnsNil` |

> 说明：全部 **84 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 16 / 16
- P1: 已覆盖 51 / 51
- P2: 已覆盖 17 / 17
- **合计: 84 / 84**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（16 条）
- **P1**: 其余功能性用例（51 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（17 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 84 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/ProviderLLMManager
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
