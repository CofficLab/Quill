import Foundation
import KernelCore
import LumiLocalizationKit
import ProviderActivityBar
import ProviderPluginControl
import ProviderPromptSuggestion
import ProviderPromptSuggestionExecutor
import ProviderRailView
import ProviderSettingView
import ProviderToast
import SwiftUI
import Testing

/// 覆盖 `DefaultPromptSuggestionExecutor` 的内核缺失短路、`attach` 绑定、
/// 需要先启用插件的分支，以及 action 为 `nil` 时的直通发送路径。
@Suite("PromptSuggestionExecutorEnableFlow")
@MainActor
struct PromptSuggestionExecutorEnableFlowTests {

    // MARK: - 测试替身

    @MainActor
    private final class FakePluginControlling: PluginControlling {
        var enableResult = true
        private(set) var enabledIDs: [String] = []
        private(set) var disabledIDs: [String] = []

        var lastErrorDescription: String? { nil }

        func enablePlugin(id: String) async -> Bool {
            enabledIDs.append(id)
            return enableResult
        }

        func disablePlugin(id: String) async -> Bool {
            disabledIDs.append(id)
            return false
        }

        func isEnabled(id: String) -> Bool { enableResult }
    }

    @MainActor
    private final class RecordingToastProviding: ToastProviding {
        private(set) var toasts: [LumiToast] = []
        private(set) var errorNotices: [String] = []

        @discardableResult
        func addObserver(
            _ callback: @escaping (ToastProvidingEvent) -> Void
        ) -> any ToastProvidingObserverHandle {
            NoopToastProvidingObserverHandle()
        }

        func show(_ toast: LumiToast) {
            toasts.append(toast)
        }

        func presentError(title: String, message: String, sourceWindowID: String?) {
            errorNotices.append(message)
        }

        func dismissError() {}
    }

    /// 注册两个 tab：`registerTabs` 会把首个可见 tab 设为当前激活项，
    /// 因此默认激活 `chat`，执行器是否调用 `activateTab` 才能被观测到。
    private func makeRailView() -> DefaultRailViewProviding {
        let railView = DefaultRailViewProviding()
        railView.registerTabs([
            RailTabItem(
                id: "chat",
                category: .project,
                title: "Chat",
                systemImage: "bubble"
            ) {
                EmptyView()
            },
            RailTabItem(
                id: "plugin.documents",
                category: .project,
                title: "Documents",
                systemImage: "doc"
            ) {
                EmptyView()
            },
        ])
        return railView
    }

    // MARK: - 内核绑定

    @Test("未绑定内核时直接短路，不触发任何回调")
    func returnsEarlyWithoutKernel() async {
        let executor = DefaultPromptSuggestionExecutor()
        var didPickFolder = false
        var suggestion = PromptSuggestion(
            id: "pick-folder",
            title: "选择项目",
            action: .pickProjectFolder
        )
        suggestion.requiresEnable = true
        suggestion.pluginID = "demo"

        await executor.execute(suggestion) { didPickFolder = true }

        #expect(!didPickFolder)
    }

    @Test("attach 绑定内核后与构造注入等效")
    func attachBindsKernel() async throws {
        let kernel = KernelCoreContainer()
        let executor = DefaultPromptSuggestionExecutor()
        executor.attach(kernel: kernel)

        var didPickFolder = false
        let suggestion = PromptSuggestion(
            id: "pick-folder",
            title: "选择项目",
            action: .pickProjectFolder
        )

        await executor.execute(suggestion) { didPickFolder = true }

        #expect(didPickFolder)
    }

    // MARK: - 需要先启用插件

    @Test("需要启用的建议先启用插件、弹出成功 Toast，再激活 Rail tab")
    func enablesPluginThenActivatesRailTab() async throws {
        let kernel = KernelCoreContainer()
        let control = FakePluginControlling()
        let toast = RecordingToastProviding()
        let railView = makeRailView()
        try kernel.registerProvider((any PluginControlling).self, control)
        try kernel.registerProvider((any ToastProviding).self, toast)
        try kernel.registerProvider((any RailViewProviding).self, railView)

        let executor = DefaultPromptSuggestionExecutor(kernel: kernel)
        var suggestion = PromptSuggestion(
            id: "plugin.rail",
            title: "打开插件",
            action: .activateRailTab(id: "plugin.documents")
        )
        suggestion.requiresEnable = true
        suggestion.pluginID = "demo"

        await executor.execute(suggestion)

        #expect(control.enabledIDs == ["demo"])
        #expect(control.disabledIDs.isEmpty)
        #expect(toast.toasts.count == 1)

        let expectedTitle = LumiLocalization.string(
            "Plugin Enabled",
            bundle: ProviderPromptSuggestionExecutorResources.bundle
        )
        let expectedDetail = LumiLocalization.string(
            "is now enabled.",
            bundle: ProviderPromptSuggestionExecutorResources.bundle
        )
        // 未注册 PluginManaging 时回退到 pluginID 作为展示名。
        #expect(toast.toasts[0].title == expectedTitle)
        #expect(toast.toasts[0].detail == "demo \(expectedDetail)")
        #expect(toast.toasts[0].style == .success)
        #expect(railView.activeTabID == "plugin.documents")
    }

    @Test("插件启用失败时提前返回，不弹 Toast 也不激活 tab")
    func stopsWhenPluginEnableFails() async throws {
        let kernel = KernelCoreContainer()
        let control = FakePluginControlling()
        control.enableResult = false
        let toast = RecordingToastProviding()
        let railView = makeRailView()
        try kernel.registerProvider((any PluginControlling).self, control)
        try kernel.registerProvider((any ToastProviding).self, toast)
        try kernel.registerProvider((any RailViewProviding).self, railView)

        let executor = DefaultPromptSuggestionExecutor(kernel: kernel)
        var suggestion = PromptSuggestion(
            id: "plugin.rail",
            title: "打开插件",
            action: .activateRailTab(id: "plugin.documents")
        )
        suggestion.requiresEnable = true
        suggestion.pluginID = "demo"

        await executor.execute(suggestion)

        #expect(control.enabledIDs == ["demo"])
        #expect(toast.toasts.isEmpty)
        #expect(railView.activeTabID == "chat")
    }

    @Test("requiresEnable 但缺少 pluginID 时跳过启用流程")
    func skipsEnableWhenPluginIDMissing() async throws {
        let kernel = KernelCoreContainer()
        let control = FakePluginControlling()
        let toast = RecordingToastProviding()
        let railView = makeRailView()
        try kernel.registerProvider((any PluginControlling).self, control)
        try kernel.registerProvider((any ToastProviding).self, toast)
        try kernel.registerProvider((any RailViewProviding).self, railView)

        let executor = DefaultPromptSuggestionExecutor(kernel: kernel)
        var suggestion = PromptSuggestion(
            id: "plugin.rail",
            title: "打开插件",
            action: .activateRailTab(id: "plugin.documents")
        )
        suggestion.requiresEnable = true
        suggestion.pluginID = nil

        await executor.execute(suggestion)

        #expect(control.enabledIDs.isEmpty)
        #expect(toast.toasts.isEmpty)
        #expect(railView.activeTabID == "plugin.documents")
    }

    // MARK: - 无动作的直通路径

    @Test("action 为 nil 时不激活任何 tab，仅走发送分支")
    func sendsPromptWhenActionIsNil() async throws {
        let kernel = KernelCoreContainer()
        let railView = makeRailView()
        try kernel.registerProvider((any RailViewProviding).self, railView)

        let executor = DefaultPromptSuggestionExecutor(kernel: kernel)
        let suggestion = PromptSuggestion(
            id: "plain",
            title: "普通建议",
            prompt: "继续写下一段"
        )

        await executor.execute(suggestion)

        #expect(suggestion.action == nil)
        #expect(suggestion.prompt == "继续写下一段")
        #expect(railView.activeTabID == "chat")
    }

    @Test("未注册任何 Provider 时执行不崩溃")
    func executesWithEmptyKernel() async {
        let kernel = KernelCoreContainer()
        let executor = DefaultPromptSuggestionExecutor(kernel: kernel)
        let suggestion = PromptSuggestion(
            id: "open-settings",
            title: "打开设置",
            action: .openSettingsTab("settings")
        )

        await executor.execute(suggestion)

        #expect(suggestion.action == .openSettingsTab("settings"))
    }
}
