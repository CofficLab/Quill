# TestPlan — ProviderWebServer

## 包概述

ProviderWebServer Lumi 本地 Web 服务能力实现包，提供路由注册与匹配、鉴权策略、CORS、分页、请求日志以及统一的 API 信封与错误体，供插件对外暴露 HTTP 接口。

平台: macOS 14+, iOS 17+
测试文件: 4 个，用例总数: 101

核心组件（源码目录）:
- `ProviderWebServer/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `DefaultWebServerProviding`
- `HTTPMethod`
- `WebAPIVersion`
- `WebAPIError`
- `WebErrorResponse`
- `WebAPIEnvelope`
- `WebAPIDecodableEnvelope`
- `WebAuthScheme`
- `WebAuthPolicy`
- `WebCredentialStore`
- `WebCORSPolicy`
- `WebPagination`
- `WebPageResult`
- `WebRequestLog`
- `WebRequestLogSink`
- `WebInMemoryRequestLogSink`
- `WebRequestActivity`
- `WebRouteRequest`
- `WebRouteResponse`
- `WebRoute`
- `WebRouteBuilder`
- `WebServerExtendedProviding`
- `WebRouteSummary`
- `WebRouteRegistry`
- `WebServerEvent`
- `WebServerObserverHandle`
- `WebServerProviding`
- `NoopWebServerObserverHandle`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **DefaultWebServerProviding**（6 条）：由 `emitsServerEvents`、`emitsActivityAfterHandlingRoute`、`registerReplaceUnregister` 等用例锁定；改动该模块时优先跑对应测试文件。
- **ProviderWebServer**（6 条）：由 `requestActivityClassification`、`httpMethodRawValues`、`requestDecodesBody` 等用例锁定；改动该模块时优先跑对应测试文件。
- **WebAPIError**（49 条）：由 `mapsToStatusCodes`、`hasStableCodes`、`fieldOnlyOnBadRequest` 等用例锁定；覆盖错误映射、统一信封、鉴权策略、分页、请求日志、CORS、路由构建器、请求负载与路由注册表；改动该模块时优先跑对应测试文件。
- **WebServerCoverage**（40 条）：由 `versionMetadata`、`exhaustiveErrorMapping`、`errorBodyWithoutRequestID` 等用例锁定；覆盖版本与信封边界、鉴权补充、分页补充、请求活动、请求/响应工厂、路由构建器值语义、注册表与协议默认实现、默认服务器补充；改动该模块时优先跑对应测试文件。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | DefaultWebServerProviding | 运行状态和路由变化会发出语义事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `emitsServerEvents` |
| 2 | DefaultWebServerProviding | 命中路由后发出包含归属插件的活动事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `emitsActivityAfterHandlingRoute` |
| 3 | DefaultWebServerProviding | 按插件注册/替换/注销路由 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `registerReplaceUnregister` |
| 4 | DefaultWebServerProviding | 匹配 :param 占位符并区分 404/405 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `routeMatching` |
| 5 | DefaultWebServerProviding | start/stop 状态切换且可重复调用 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `startStop` |
| 6 | DefaultWebServerProviding | 可作为 any WebServerProviding 使用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `providerAsExistential` |
| 7 | ProviderWebServer | 请求活动区分写操作与成功状态 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requestActivityClassification` |
| 8 | ProviderWebServer | HTTPMethod rawValue 与 HTTP 方法一致 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `httpMethodRawValues` |
| 9 | ProviderWebServer | WebRouteRequest 可构造并解码 JSON body | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requestDecodesBody` |
| 10 | ProviderWebServer | WebRouteResponse 工厂方法 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `responseFactories` |
| 11 | ProviderWebServer | WebRoute 可创建并携带描述 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `webRouteConstruction` |
| 12 | ProviderWebServer | WebServerProviding 可注册实现并通过协议访问 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `providerAccessibleThroughProtocol` |
| 13 | WebAPIError | 每个错误映射到约定的状态码 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `mapsToStatusCodes` |
| 14 | WebAPIError | 错误码是稳定的机器可读字符串 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `hasStableCodes` |
| 15 | WebAPIError | 只有 badRequest 携带字段名 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `fieldOnlyOnBadRequest` |
| 16 | WebAPIError | 错误体编码为统一形状 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `encodesErrorBody` |
| 17 | WebAPIError | 成功信封携带 data 与版本 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `encodesEnvelope` |
| 18 | WebAPIError | 强制鉴权时缺少凭证被拒绝 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsMissingCredentials` |
| 19 | WebAPIError | 允许匿名时缺少凭证通过 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `allowsAnonymous` |
| 20 | WebAPIError | Bearer 凭证被正确提取 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `extractsBearerToken` |
| 21 | WebAPIError | 兼容不带 Bearer 前缀的裸 token | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `acceptsBareToken` |
| 22 | WebAPIError | API Key 从 X-API-Key 头提取 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `extractsAPIKey` |
| 23 | WebAPIError | 允许匿名时错误凭证仍被拒绝 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsWrongCredentialsEvenWhenAnonymousAllowed` |
| 24 | WebAPIError | 没有校验器时任何凭证都不通过 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `rejectsWithoutVerifier` |
| 25 | WebAPIError | 策略相等性只看方案与匿名标志 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `equalityIgnoresVerifier` |
| 26 | WebAPIError | 凭证存储支持多把 key 轮换 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `supportsMultipleCredentials` |
| 27 | WebAPIError | 移除凭证后立即失效 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `removesCredentials` |
| 28 | WebAPIError | API Key 方案也可用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `supportsAPIKeyScheme` |
| 29 | WebAPIError | 默认分页参数 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaults` |
| 30 | WebAPIError | 从查询参数解析 offset 与 limit | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `parsesQuery` |
| 31 | WebAPIError | 支持 page 与 pageSize 风格 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `parsesPageStyle` |
| 32 | WebAPIError | 非法参数回退到默认值而非报错 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `fallsBackOnInvalidInput` |
| 33 | WebAPIError | 超出上限的 limit 被截断 | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `clampsLimit` |
| 34 | WebAPIError | 分页返回正确切片 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `pagesItems` |
| 35 | WebAPIError | 偏移越界返回空数组 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `returnsEmptyWhenOutOfRange` |
| 36 | WebAPIError | 分页结果携带总数与是否还有下一页 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `buildsPageResult` |
| 37 | WebAPIError | 最后一页没有更多数据 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reportsNoMorePages` |
| 38 | WebAPIError | page 接近 Int.max 时偏移计算不得崩溃进程（#1161） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `overflowingPageFallsBackToDefaultOffset` |
| 39 | WebAPIError | 不溢出的最大 page 仍按原值计算偏移 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `maxNonOverflowingPageKeepsExactOffset` |
| 40 | WebAPIError | Int.max 的 offset 查询安全返回空页 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `hugeOffsetReturnsEmptyPageSafely` |
| 41 | WebAPIError | 内存日志按最新在前记录 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `recordsNewestFirst` |
| 42 | WebAPIError | 超出容量时丢弃最旧记录 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trimsOldest` |
| 43 | WebAPIError | 清空后无记录 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `clearsLogs` |
| 44 | WebAPIError | 通配来源允许任意 origin | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `allowsAnyOrigin` |
| 45 | WebAPIError | 指定来源时只回显匹配的那个 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `echoesMatchingOrigin` |
| 46 | WebAPIError | 缺少 Origin 头时不返回来源 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `requiresOriginHeader` |
| 47 | WebAPIError | 允许凭据时回显具体来源而非通配 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `echoesConcreteOriginWithCredentials` |
| 48 | WebAPIError | 构建出声明的路由 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `buildsRoutes` |
| 49 | WebAPIError | 生成的路由 id 稳定且含方法与路径 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `generatesStableIDs` |
| 50 | WebAPIError | 相同声明生成相同 id | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `isDeterministic` |
| 51 | WebAPIError | 空前缀回退到默认名 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `fallsBackToDefaultPrefix` |
| 52 | WebAPIError | 解码 JSON 请求体 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `decodesBody` |
| 53 | WebAPIError | 非法 JSON 抛出统一的 badRequest | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `throwsBadRequestOnInvalidJSON` |
| 54 | WebAPIError | 空请求体抛出 badRequest | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `throwsBadRequestOnEmptyBody` |
| 55 | WebAPIError | 缺少必需路径参数抛出 badRequest | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `throwsBadRequestOnMissingPathParameter` |
| 56 | WebAPIError | 缺少必需查询参数抛出 badRequest | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `throwsBadRequestOnMissingQueryParameter` |
| 57 | WebAPIError | 从查询参数解析分页 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `exposesPagination` |
| 58 | WebAPIError | 注册与注销路由 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `registersAndUnregisters` |
| 59 | WebAPIError | 同一插件重复注册整体替换 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `replacesOnSecondRegistration` |
| 60 | WebAPIError | 注册空数组等效于注销 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `emptyRegistrationUnregisters` |
| 61 | WebAPIError | 摘要包含归属插件与方法路径 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `buildsSummaries` |
| 62 | WebServerCoverage | 版本前缀、当前版本与编解码 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `versionMetadata` |
| 63 | WebServerCoverage | 每个错误的状态码、错误码、消息与字段 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `exhaustiveErrorMapping` |
| 64 | WebServerCoverage | 错误体可省略 requestID 并保留可选字段 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `errorBodyWithoutRequestID` |
| 65 | WebServerCoverage | 成功信封默认版本与 requestID | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `envelopeDefaults` |
| 66 | WebServerCoverage | 可解码信封可直接构造 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `decodableEnvelopeInit` |
| 67 | WebServerCoverage | 凭证提取的空值与大小写处理 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `credentialEdgeCases` |
| 68 | WebServerCoverage | 常量时间比较：长度不同与内容不同 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `constantTimeComparison` |
| 69 | WebServerCoverage | 凭证存储的空判定、整体移除与未知方案 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `storeMutations` |
| 70 | WebServerCoverage | 以映射初始化的凭证存储 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `storeInitFromMapping` |
| 71 | WebServerCoverage | 多个方案按顺序匹配，命中任一即放行 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `matchesAnyAllowedScheme` |
| 72 | WebServerCoverage | 无鉴权策略放行匿名请求 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `nonePolicyAllowsAnonymous` |
| 73 | WebServerCoverage | 策略静态便捷值与自定义相等性 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `policyStaticValues` |
| 74 | WebServerCoverage | 构造器对非法 limit 回退默认值 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `clampsConstructorArguments` |
| 75 | WebServerCoverage | 分页结果可编码为约定的 JSON 形状 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `encodesPageResult` |
| 76 | WebServerCoverage | 分页参数自身可编解码往返 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `paginationCodableRoundTrip` |
| 77 | WebServerCoverage | pageSize 单独出现时按页长解析 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `parsesPageSizeOnly` |
| 78 | WebServerCoverage | limit 优先于 pageSize | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `limitWinsOverPageSize` |
| 79 | WebServerCoverage | page 小于 1 时回退默认偏移 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `pageBelowOneFallsBack` |
| 80 | WebServerCoverage | 内存日志容量下限与请求日志元信息 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `logSinkAndRecord` |
| 81 | WebServerCoverage | 只读方法与失败状态 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `classifiesReadAndFailure` |
| 82 | WebServerCoverage | 成功读取路径参数、查询参数与可选参数 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `readsParameters` |
| 83 | WebServerCoverage | 解码失败时抛出带字段名的 badRequest | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `decodeBodyOrThrowCarriesField` |
| 84 | WebServerCoverage | 解码成功路径返回业务负载 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `decodeBodyOrThrowSucceeds` |
| 85 | WebServerCoverage | json 响应保留额外请求头 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `jsonKeepsExtraHeaders` |
| 86 | WebServerCoverage | api 响应封装统一信封 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `apiResponseWrapsEnvelope` |
| 87 | WebServerCoverage | apiPage 响应封装分页信封 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `apiPageResponseWrapsEnvelope` |
| 88 | WebServerCoverage | apiError 响应按错误状态码返回统一错误体 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `apiErrorResponse` |
| 89 | WebServerCoverage | 文本响应默认状态码与固定响应体 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `staticResponses` |
| 90 | WebServerCoverage | 无描述的路由构造器 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `routeWithoutDescription` |
| 91 | WebServerCoverage | put / patch / delete 便捷方法 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `buildsMutatingRoutes` |
| 92 | WebServerCoverage | route 通用方法与 HEAD / OPTIONS 方案 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `buildsGenericRoutes` |
| 93 | WebServerCoverage | 构建器是值语义：副本互不影响 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `builderHasValueSemantics` |
| 94 | WebServerCoverage | 扩展协议默认实现为空操作，路由计数走摘要 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `extendedDefaults` |
| 95 | WebServerCoverage | 默认观察者句柄为空实现 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultObserverHandle` |
| 96 | WebServerCoverage | 路由表支持整体清空 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `registryRemoveAll` |
| 97 | WebServerCoverage | 注销从未注册的插件是安全的 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `registryUnregisterUnknownPlugin` |
| 98 | WebServerCoverage | 观察者句柄可重复取消且取消后不再收到事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `observerHandleCancellation` |
| 99 | WebServerCoverage | 路由处理器收到完整的请求上下文 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `handlerReceivesFullRequest` |
| 100 | WebServerCoverage | 段数不同的路径不匹配 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rejectsDifferentSegmentCount` |
| 101 | WebServerCoverage | 未命中时默认端口与初始状态 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `initialState` |

> 说明：全部 **101 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 8 / 8
- P1: 已覆盖 73 / 73
- P2: 已覆盖 20 / 20
- **合计: 101 / 101**（仅表示清单场景，非源码覆盖率）

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（8 条）
- **P1**: 其余功能性用例（73 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（20 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 101 条用例位于 `Tests/`，需在目标平台执行 `swift test`

## 测试执行

```bash
cd Packages/LumiProviderWebServer
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
