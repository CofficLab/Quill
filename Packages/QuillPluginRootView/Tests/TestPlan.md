# TestPlan — PluginRootView

## 包概述

PluginRootView Lumi 的根布局插件。 本包不是公共 `ProviderRootView` Provider。公共协议与默认实现来自远程 `LumiProviders` 包，本包只提供 Lumi 专属的桌面布局、视图装配和 `RootViewPlugin` 生命周期适配。

平台: macOS 14+, iOS 17+
测试文件: 5 个，用例总数: 56

核心组件（源码目录）:
- `PanelBottom/`
- `Providers/`
- `Support/`
- `Views/`

## 公开 API

包内主要类型（按声明顺序抽取，供定位被测对象）:

- `RootTrailingPaneEvent`
- `RootViewPlugin`
- `PanelBottomPlugin`
- `PanelBottomStateStore`
- `LumiRootViewProvider`
- `ContentPlaceholderView`
- `DefaultRootHostView`
- `PanelBottomView`
- `RootMainContentView`
- `RootWelcomeView`
- `WorkbenchSplitView`

## 关键行为契约（实现约定，非协议要求）

按测试模块归纳，改动对应模块时须保持既有断言成立:

- **PanelBottomSuperPlugin**（3 条）：由 `installsAndUninstallsFooterContainer`、`reusesProviderAcrossKernelRestart` 等用例锁定；改动该模块时优先跑对应测试文件。
- **综合**（24 条）：由 `rootViewPluginManagesProviderLifecycle`、`rootOverlaysRegisterAndRemoveByID`、`rootViewChangesAreObservable` 等用例锁定；改动该模块时优先跑对应测试文件。
- **PluginRootView 视图体求值**（7 条）：由 `rootMainContentBodyEvaluatesAllBranches`、`workbenchSplitViewBodyEvaluatesAllBranches`、`panelBottomItemPresentationValues` 等用例锁定；直接对视图实例求值 `body`，覆盖全部布局分支，无需窗口/屏幕。
- **PluginRootView 边界分支**（17 条）：由 `injectionGuardsCoverAllSlots`、`contentFooterHeightProfileGuards`、`railViewReplacementPreservesLastVisibility` 等用例锁定；覆盖注入守卫、叠层去重、Rail 显隐记忆、footer 高度 profile 与 `PanelBottomStateStore` 持久化。
- **PluginRootView 离屏挂载**（4 条）：由 `hostingRootViewTriggersLifecycle`、`hostingPanelBottomMountsActiveItem` 等用例锁定；用 `NSHostingView` 离屏挂载（不建窗口、不上屏）驱动 `onAppear` / `onChange` 与入口懒加载。

## 测试用例清单

| ID | 类别 | 描述 | 前置条件 | 操作步骤 | 预期结果 | 优先级 | 状态 | 测试方法 |
|----|------|------|----------|----------|----------|------|------|----------|
| 1 | PanelBottomSuperPlugin | 注册 PanelBottomProviding 并按入口安装/撤回 footer 容器 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `installsAndUninstallsFooterContainer` |
| 2 | PanelBottomSuperPlugin | 内核重启复用 provider 实例并恢复容器 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `reusesProviderAcrossKernelRestart` |
| 3 | 综合 | RootViewPlugin 在生命周期中注册并撤销 RootViewProviding | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rootViewPluginManagesProviderLifecycle` |
| 4 | 综合 | 根叠层按顺序注册且可独立撤回 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rootOverlaysRegisterAndRemoveByID` |
| 5 | 综合 | 根视图状态变化会发布类型化观察事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rootViewChangesAreObservable` |
| 6 | 综合 | DefaultRootViewProvider 无工具栏时返回根视图 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultProviderReturnsRootViewWithoutToolbar` |
| 7 | 综合 | ChatSection 可见性同步到 trailing pane | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trailingPaneFollowsChatSectionVisibility` |
| 8 | 综合 | Trailing pane 状态变化会发布类型化观察事件 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trailingPaneChangesAreObservable` |
| 9 | 综合 | 重新绑定 ChatSection 显隐时取消旧观察者 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rebindingTrailingPaneVisibilityCancelsPreviousObserver` |
| 10 | 综合 | ChatSection 宽度绑定到 trailing pane 并转发用户拖拽 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `trailingPaneFollowsChatSectionWidthAndForwardsResize` |
| 11 | 综合 | 重新绑定 ChatSection 宽度时取消旧观察者 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rebindingTrailingPaneWidthCancelsPreviousObserver` |
| 12 | 综合 | Rail 可见性绑定到根布局 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `railVisibilityFollowsProvider` |
| 13 | 综合 | 重新绑定 Rail 显隐时取消旧观察者 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `rebindingRailVisibilityCancelsPreviousObserver` |
| 14 | 综合 | Rail 宽度绑定并转发用户拖拽回调 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `railWidthFollowsProviderAndForwardsResize` |
| 15 | 综合 | Content Footer 高度 profile 支持恢复约束并保存拖拽结果 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contentFooterHeightProfileRestoresAndSaves` |
| 16 | 综合 | 没有容器时可通过 trailing pane 渲染 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `visibleTrailingPaneCountsAsActiveContentWithoutContainer` |
| 17 | 综合 | 注入工具栏后返回根视图 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultProviderReturnsRootViewWithToolbar` |
| 18 | 综合 | 注入 ActivityBar 后返回根视图 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultProviderReturnsRootViewWithActivityBar` |
| 19 | 综合 | 同时注入工具栏与 ActivityBar 后返回根视图 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultProviderReturnsRootViewWithToolbarAndActivityBar` |
| 20 | 综合 | 同时注入工具栏、ActivityBar、Rail 与内容后返回根视图 | — | 执行该用例 | 断言成立 | P2 | ✅ 已覆盖 | `defaultProviderReturnsRootViewWithAllInjections` |
| 21 | 综合 | RootViewProviding 可作为 any RootViewProviding 使用 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `providerAccessibleThroughProtocol` |
| 22 | 综合 | 自定义实现可被协议访问 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `customProviderWorks` |
| 23 | 综合 | Footer 注入后被视为主内容并返回根视图 | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `contentFooterCountsAsActiveContent` |
| 24 | 综合 | 重复注入相同类型视图时跳过赋值（不发布类型化事件） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `repeatedSameTypeInjectionSkipsPublish` |
| 25 | 综合 | 注入状态变化（nil ↔ 非 nil）时正常更新（发布类型化事件） | — | 执行该用例 | 断言成立 | P1 | ✅ 已覆盖 | `valueTransitionStillPublishes` |
| 26 | 综合 | 重复注入 nil 时跳过赋值（不发布类型化事件） | — | 执行该用例 | 断言成立 | P0 | ✅ 已覆盖 | `repeatedNilInjectionSkipsPublish` |
| 27 | 综合 | Rail 面板挂载条件跟随 Rail 标签内容 | 未绑定 Rail Provider | 绑定 Rail Provider 后动态注册标签 | 未绑定时可挂载；绑定空标签时不可挂载；注册标签后重新可挂载 | P1 | ✅ 已覆盖 | `railContentFlagFollowsRailTabs` |
| 28 | PanelBottomSuperPlugin | 仅激活的底部面板入口接收输入并位于最上层（**回归 #1017**） | 已挂载 Preview 与 Terminal，当前激活 Preview | 分别计算两个入口的呈现状态 | Preview 不透明、可命中且 zIndex 更高；order 更高的 Terminal 透明、不可命中且 zIndex 更低 | P0 | ✅ 已覆盖 | `onlyActivePanelReceivesHitTesting` |
| 29 | 视图体求值 | ContentPlaceholderView 视图体可求值 | — | 构造视图并求值 `body` | 视图体正常构造，无窗口依赖 | P2 | ✅ 已覆盖 | `contentPlaceholderBodyEvaluates` |
| 30 | 视图体求值 | RootWelcomeView 视图体可求值 | — | 构造视图并求值 `body` | 视图体正常构造（含主题取色） | P2 | ✅ 已覆盖 | `rootWelcomeBodyEvaluates` |
| 31 | 视图体求值 | RootMainContentView 覆盖全部布局分支 | — | 构造 9 组插槽/显隐/trailing pane 组合并求值 `body` | 内容隐藏、pane 独占、header/footer 分支均被求值 | P1 | ✅ 已覆盖 | `rootMainContentBodyEvaluatesAllBranches` |
| 32 | 视图体求值 | WorkbenchSplitView 覆盖 Rail / 欢迎 / 主内容分支 | — | 依次注入 Rail 与内容、切换显隐并求值 `body` | Rail 存在/缺失 × 有无活跃内容四象限均被求值 | P1 | ✅ 已覆盖 | `workbenchSplitViewBodyEvaluatesAllBranches` |
| 33 | 视图体求值 | DefaultRootHostView 视图体可求值 | — | 空 provider 与注入工具栏/ActivityBar 后分别求值 `body` | 视图体正常构造 | P2 | ✅ 已覆盖 | `defaultRootHostViewBodyEvaluates` |
| 34 | 视图体求值 | PanelBottomView 视图体可求值 | — | 无入口与有两个入口时分别求值 `body` | tabBar 与 content 均正常构造 | P2 | ✅ 已覆盖 | `panelBottomViewBodyEvaluates` |
| 35 | 视图体求值 | PanelBottomItemPresentation 激活与隐藏入口的呈现参数 | — | 分别构造激活、隐藏与无激活 id 的呈现状态 | 激活项 opacity 1 / 可命中 / zIndex 1；隐藏项 opacity 0 / 不可命中 / zIndex 0 | P1 | ✅ 已覆盖 | `panelBottomItemPresentationValues` |
| 36 | 边界分支 | PanelBottomStateStore 读写往返 | 临时目录已创建 | 保存 → 读取 → 覆盖保存 → 读取 → 保存 nil → 读取 | 依次读回对应 id；保存 nil 后文件被删除、读取为 nil | P1 | ✅ 已覆盖 | `stateStoreRoundTripsActiveItemID` |
| 37 | 边界分支 | PanelBottomStateStore 遇到损坏文件时回退为 nil | 临时目录内写入非 JSON 内容 | 调用 `loadActiveItemID()` | 返回 nil，不崩溃 | P1 | ✅ 已覆盖 | `stateStoreReturnsNilForCorruptedPayload` |
| 38 | 边界分支 | PanelBottomStateStore 目录不存在时静默失败 | 指向不存在的目录 | 保存 id 后读取 | 保存不崩溃，读取回退为 nil | P2 | ✅ 已覆盖 | `stateStoreToleratesMissingDirectory` |
| 39 | 边界分支 | RootViewPlugin 默认构造器、元数据与覆盖注册 | 内核中已注册另一个 RootViewProviding | 用默认构造器创建插件并 `onBoot` | 元数据/id/order 正确；预注册实现被覆盖；重复 boot 不抛错 | P1 | ✅ 已覆盖 | `rootViewPluginDefaultInitAndMetadata` |
| 40 | 边界分支 | PanelBottomPlugin 元数据与重复 boot 复用 provider | 内核已注册 RootViewProviding | `onBoot` 两次并比较两次解析到的 provider | 元数据正确；第二次复用同一 provider（入口仍在） | P1 | ✅ 已覆盖 | `panelBottomPluginMetadataAndIdempotentBoot` |
| 41 | 边界分支 | PanelBottomPlugin 入口未变化时不重复安装容器 | 插件已 boot | 同 id 覆盖更新入口、撤回不存在的 owner、最后撤回全部 | 容器保持安装；全部撤回后容器被卸载 | P1 | ✅ 已覆盖 | `panelBottomPluginDoesNotReinstallContainer` |
| 42 | 边界分支 | PanelBottomPlugin 重复 boot 后 shutdown 仍残留旧观察者 | 插件已连续 `onBoot` 两次 | `onShutdown` 后向 provider 增删入口 | 旧观察者仍触发 `syncFooterContainer`，`guard let provider` 早退；footer 容器不被安装 | P0 | ✅ 已覆盖 | `panelBottomPluginStaleObserverAfterDoubleBoot` |
| 43 | 边界分支 | PanelBottomPlugin 无 RootViewProviding 时仍可启动与关闭 | 内核未注册 RootViewProviding | `onBoot` → 增删入口 → `onShutdown` | 全流程不崩溃，provider 正常注册 | P2 | ✅ 已覆盖 | `panelBottomPluginBootsWithoutRootView` |
| 44 | 边界分支 | 叠层增删在数量不变时不发布事件 | 已订阅 overlaysChanged | 空数组追加、同 id 追加、移除不存在的 id、移除存在的 id | 前三种不发布事件；只有数量变化时发布 | P1 | ✅ 已覆盖 | `overlayMutationsWithoutCountChangeSkipEvents` |
| 45 | 边界分支 | Rail 视图撤回与恢复时保留最近一次显隐 | — | 设置显隐 → 注入 → 撤回 → 再注入 → 重复设置相同显隐 | 撤回时立即隐藏；重新注入时恢复记忆值；相同值不发布事件 | P1 | ✅ 已覆盖 | `railViewReplacementPreservesLastVisibility` |
| 46 | 边界分支 | Rail 区块注册后的 hasRailContent 现状（sections 变更不发类型化事件） | 已绑定空 Rail Provider | 注册 sections → 注册 tabs → 移除 tabs → 移除 sections | sections 变更后 `hasRailContent` 滞后为 false；tabs 变更后重新求值；移除 sections 后保持陈旧 true | P1 | ✅ 已覆盖 | `railSectionsDoNotRefreshHasRailContent` |
| 47 | 边界分支 | Rail 宽度事件异步转发到根视图事件 | 已绑定 Rail 宽度 | 激活宽度 profile → 等待异步任务 → 调用 `saveRailViewWidth` | provider 宽度更新并发布 `railWidthChanged`；拖拽回调收到新宽度；非宽度事件被忽略 | P1 | ✅ 已覆盖 | `railWidthChangedEventIsForwarded` |
| 48 | 边界分支 | Content Footer 高度 profile 的空 owner 与停用分支 | — | 空 owner 激活 → 无 profile 保存 → 正常激活 → 重复激活 → 保存相同/不同高度 → owner 不匹配停用 → 匹配停用 → 重复停用 | 各守卫按预期早退，事件计数与高度值符合断言 | P1 | ✅ 已覆盖 | `contentFooterHeightProfileGuards` |
| 49 | 边界分支 | 内容区与 Header 显隐守卫 | — | 对 content / header / footer 各重复设置同一显隐值再还原 | 只有值真正变化时发布一次事件 | P1 | ✅ 已覆盖 | `contentAndHeaderVisibilityGuards` |
| 50 | 边界分支 | 视图注入守卫覆盖全部插槽 | — | 对六个插槽各注入两次非 nil，再全部置 nil | 首次注入各发一次事件、重复注入被跳过；清空后各发一次；`hasActiveContent` 为 false | P1 | ✅ 已覆盖 | `injectionGuardsCoverAllSlots` |
| 51 | 边界分支 | Trailing pane 注入守卫与活跃内容判定 | — | 注入 pane → 重复注入同一实例 → 置 nil → 注入 header | 重复注入不发布事件；pane 可见时算活跃内容；置 nil 后不算；仅 header 注入仍算 | P1 | ✅ 已覆盖 | `trailingPaneGuardAndActiveContent` |
| 52 | 边界分支 | makeRootView 组合叠层并返回 AnyView | 已注册一个叠层 | 调用 `makeRootView()` | 返回 `AnyView`；叠层包装延迟到宿主视图求值时执行 | P2 | ✅ 已覆盖 | `makeRootViewWrapsOverlays` |
| 53 | 离屏挂载 | 根视图离屏挂载触发 onAppear 与叠层包装 | 已注入全部插槽并注册叠层 | 用 `NSHostingView` 离屏挂载后继续注入/撤回视图与叠层 | 叠层包装被执行；`onAppear` 注册的观察者回调被触发 | P1 | ✅ 已覆盖 | `hostingRootViewTriggersLifecycle` |
| 54 | 离屏挂载 | 无活跃内容时离屏挂载欢迎占位（含径向渐变背景） | 仅注入 Rail | 离屏挂载 `makeRootView()` | 欢迎占位与 `GeometryReader` 背景闭包被求值 | P2 | ✅ 已覆盖 | `hostingWelcomePlaceholder` |
| 55 | 离屏挂载 | 离屏挂载底部面板触发入口懒加载与切换 | provider 已有两个入口 | 离屏挂载 `PanelBottomView` 后切换激活入口两次，再撤回全部入口 | `onAppear` / `onChange` 驱动 `mountActiveItem`；已挂载入口幂等返回；撤回后 activeItemID 为 nil | P1 | ✅ 已覆盖 | `hostingPanelBottomMountsActiveItem` |
| 56 | 离屏挂载 | 离屏挂载无入口的底部面板 | provider 无入口 | 离屏挂载 `PanelBottomView` | `mountActiveItem` 在 activeItemID 为 nil 时早退 | P2 | ✅ 已覆盖 | `hostingEmptyPanelBottom` |

> 说明：全部 **56 条场景**已在本包 `swift test` 中实跑通过。
> 用例名与描述取自 `Tests/` 下的真实 `@Test` 声明，改动测试时须同步本表。

## 覆盖率统计

- P0: 已覆盖 4 / 4
- P1: 已覆盖 38 / 38
- P2: 已覆盖 14 / 14
- **合计: 56 / 56**（仅表示清单场景，非源码覆盖率）

### 源码行覆盖率（`swift test --enable-code-coverage`，仅本包 `Sources/`）

| 指标 | 补测试前 | 补测试后 |
|------|----------|----------|
| 总行数 | 1176 | 1176 |
| 未覆盖行数 | 801 | 65 |
| 行覆盖率 | 31.9% | 94.5% |

> 剩余未覆盖行主要是 `Self.verbose == false` 时不可达的日志分支（`LumiRootViewProvider`、`PanelBottomPlugin`），
> 以及 `JSONEncoder().encode(String)` 永不失败的守卫分支。

## 优先级说明

- **P0**: 描述/名称含崩溃、泄漏、截断、丢失、竞态、超时、必须、不得、重试等失效类信号的用例（4 条）
- **P1**: 其余功能性用例（38 条）
- **P2**: 稳定常量、占位、文案、空集合等边界用例（14 条）

## 跨平台说明

- Package 声明: macOS 14+, iOS 17+
- 56 条用例位于 `Tests/`，需在目标平台执行 `swift test`
- 「离屏挂载」套件使用 `NSHostingView` 离屏挂载（不创建窗口、不上屏），仅 macOS 可用

## 测试执行

```bash
cd Packages/PluginRootView
swift test
```

## 维护规则

1. **新增公开 API** → 先在 TestPlan 登记测试用例，再写实现
2. **Bug 修复** → 追加回归用例，标注触发条件
3. **删除用例** → 在 commit message 说明理由
4. **状态同步** → 实现后更新 TestPlan，标记 ✅ 并填写测试方法名
5. **改名同步** → 重命名 `@Test` 函数后必须同步本表，否则 `Scripts/verify-testplan.py` 会报「登记方法在源码不存在」
