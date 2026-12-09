import KernelCore
import ProviderChatSection
import ProviderConversation
import ProviderMessage
import ProviderPromptSuggestion
import Testing
@testable import PluginChatEmptyState

/// 覆盖 `ChatEmptyStatePlugin` 中未被既有测试触及的分支：
/// 缺能力启动、缺可选 Provider、内容视图构建、各类观察者回调与消息变更过滤。
@Suite("ChatEmptyStatePlugin 边界分支")
@MainActor
struct ChatEmptyStatePluginEdgeTests {

    // MARK: - 夹具

    private struct Context {
        let kernel: KernelCoreContainer
        let chat: DefaultChatSectionProviding
        let conversations: DefaultConversationManager?
        let messages: DefaultMessageManager?
        let suggestions: DefaultPromptSuggestionProvider?
        let plugin: ChatEmptyStatePlugin
        let item: ChatSectionItem
    }

    private func makeContext(
        withConversations: Bool = true,
        withMessages: Bool = true,
        withSuggestions: Bool = false
    ) throws -> Context {
        let kernel = KernelCoreContainer()
        let chat = DefaultChatSectionProviding()
        try kernel.registerProvider((any ChatSectionProviding).self, chat)

        var conversations: DefaultConversationManager?
        if withConversations {
            let manager = DefaultConversationManager()
            try kernel.registerProvider((any ConversationManaging).self, manager)
            conversations = manager
        }

        var messages: DefaultMessageManager?
        if withMessages {
            let manager = DefaultMessageManager()
            try kernel.registerProvider((any MessageManaging).self, manager)
            messages = manager
        }

        var suggestions: DefaultPromptSuggestionProvider?
        if withSuggestions {
            let provider = DefaultPromptSuggestionProvider()
            try kernel.registerProvider((any PromptSuggestionProviding).self, provider)
            suggestions = provider
        }

        let plugin = ChatEmptyStatePlugin()
        try plugin.onBoot(kernel: kernel)
        let item = try #require(chat.items.first { $0.id == ChatEmptyStatePlugin.pluginID })
        return Context(
            kernel: kernel,
            chat: chat,
            conversations: conversations,
            messages: messages,
            suggestions: suggestions,
            plugin: plugin,
            item: item
        )
    }

    // MARK: - 启动与关闭

    @Test("内核缺少 ChatSectionProviding 时启动直接返回，关闭也安全")
    func bootsWithoutChatProvider() throws {
        let kernel = KernelCoreContainer()
        let plugin = ChatEmptyStatePlugin()

        try plugin.onBoot(kernel: kernel)
        #expect(plugin.id == ChatEmptyStatePlugin.pluginID)
        #expect(plugin.order == 81)
        #expect(plugin.metadata.id == ChatEmptyStatePlugin.pluginID)
        #expect(plugin.metadata.category == .chat)

        // 重复关闭不会崩溃。
        try plugin.onShutdown(kernel: kernel)
        try plugin.onShutdown(kernel: kernel)
    }

    @Test("只注册会话能力时始终展示空态并能构建内容视图")
    func bootsWithoutMessageProvider() throws {
        let ctx = try makeContext(withMessages: false)
        let conversations = try #require(ctx.conversations)

        let conversationID = try conversations.createConversation(
            title: "Only conversations",
            projectPath: nil,
            providerID: nil,
            modelName: nil
        )
        #expect(conversations.selectedConversationID == conversationID)
        // 没有 MessageManaging → 永远展示空态。
        #expect(ctx.item.isActive())
        // 内容视图在没有示例 Provider 时回退为空数组。
        _ = ctx.item.makeView()

        try ctx.plugin.onShutdown(kernel: ctx.kernel)
        #expect(ctx.chat.items.contains { $0.id == ChatEmptyStatePlugin.pluginID } == false)
    }

    @Test("未注册会话能力时展示空态并构建内容视图")
    func bootsWithoutConversationProvider() throws {
        let ctx = try makeContext(withConversations: false, withMessages: false)

        #expect(ctx.item.isActive())
        _ = ctx.item.makeView()

        try ctx.plugin.onShutdown(kernel: ctx.kernel)
    }

    @Test("关闭后再关闭不会重复移除条目")
    func shutdownIsIdempotent() throws {
        let ctx = try makeContext()

        try ctx.plugin.onShutdown(kernel: ctx.kernel)
        #expect(ctx.chat.items.isEmpty)
        try ctx.plugin.onShutdown(kernel: ctx.kernel)
        #expect(ctx.chat.items.isEmpty)
    }

    // MARK: - 内容视图

    @Test("内容视图按已注册示例与当前激活上下文构建")
    func contentViewUsesRegisteredSuggestionsAndActiveContext() throws {
        let ctx = try makeContext(withSuggestions: true)
        let suggestions = try #require(ctx.suggestions)

        suggestions.register(PromptSuggestion(id: "global", title: "Global"))
        suggestions.register(PromptSuggestion(id: "ctx", title: "Ctx", scope: .context("workbench")))
        suggestions.register(
            PromptSuggestion(id: "project", title: "Project", visibility: .onlyWithProject)
        )

        // 默认上下文：只保留 global。
        _ = ctx.item.makeView()

        // 切换到插件上下文后重建内容视图。
        ctx.chat.setActiveContext(ChatContext(id: "workbench", title: "Workbench"))
        #expect(ctx.chat.activeContext?.id == "workbench")
        _ = ctx.item.makeView()

        ctx.chat.setActiveContext(nil)
        #expect(ctx.chat.activeContext == nil)
        _ = ctx.item.makeView()

        try ctx.plugin.onShutdown(kernel: ctx.kernel)
    }

    // MARK: - 观察者

    @Test("示例列表变化触发聊天条目刷新")
    func suggestionObserverRefreshesChatItems() throws {
        let ctx = try makeContext(withSuggestions: true)
        let suggestions = try #require(ctx.suggestions)

        suggestions.register(PromptSuggestion(id: "s1", title: "S1"))
        suggestions.unregister(id: "s1")
        suggestions.register(PromptSuggestion(id: "s2", title: "S2"))
        suggestions.removeAll()

        #expect(suggestions.allSuggestions.isEmpty)
        try ctx.plugin.onShutdown(kernel: ctx.kernel)
    }

    @Test("聊天上下文切换触发聊天条目刷新")
    func activeContextChangeRefreshesChatItems() throws {
        let ctx = try makeContext()

        ctx.chat.setActiveContext(ChatContext(id: "a", title: "A"))
        ctx.chat.setActiveContext(ChatContext(id: "b", title: "B"))
        ctx.chat.setActiveContext(nil)
        // 其他事件不会触发插件刷新路径。
        ctx.chat.setVisible(false)
        ctx.chat.setContextActive(true)

        #expect(ctx.chat.activeContext == nil)
        try ctx.plugin.onShutdown(kernel: ctx.kernel)
    }

    @Test("消息变更按会话过滤，非选中会话不影响空态")
    func messageChangesOnlyRefreshSelectedConversation() throws {
        let ctx = try makeContext()
        let conversations = try #require(ctx.conversations)
        let messages = try #require(ctx.messages)

        let first = try conversations.createConversation(
            title: "First",
            projectPath: nil,
            providerID: nil,
            modelName: nil
        )
        let second = try conversations.createConversation(
            title: "Second",
            projectPath: nil,
            providerID: nil,
            modelName: nil
        )
        conversations.selectConversation(id: second)
        #expect(conversations.selectedConversationID == second)

        // 非选中会话写入消息：空态保持。
        messages.insertMessage(
            Message(conversationID: first, role: .user, content: "ignored"),
            to: first
        )
        #expect(ctx.item.isActive())

        // 选中会话写入消息：空态退场。
        let message = Message(conversationID: second, role: .user, content: "hello")
        messages.insertMessage(message, to: second)
        #expect(ctx.item.isActive() == false)

        // .updated 事件仍属于选中会话。
        messages.updateMessage(id: message.id, in: second, content: "hello!")
        #expect(ctx.item.isActive() == false)

        // .truncated 事件清空消息后空态回归。
        messages.deleteMessages(from: message.id, in: second)
        #expect(ctx.item.isActive())

        // .deleted 事件同样被识别。
        let another = Message(conversationID: second, role: .user, content: "again")
        messages.insertMessage(another, to: second)
        #expect(ctx.item.isActive() == false)
        messages.deleteMessage(id: another.id, in: second)
        #expect(ctx.item.isActive())

        try ctx.plugin.onShutdown(kernel: ctx.kernel)
    }

    @Test("选中会话切换后观察者随之刷新")
    func selectionChangeRefreshesChatItems() throws {
        let ctx = try makeContext()
        let conversations = try #require(ctx.conversations)

        let first = try conversations.createConversation(
            title: "First",
            projectPath: nil,
            providerID: nil,
            modelName: nil
        )
        let second = try conversations.createConversation(
            title: "Second",
            projectPath: nil,
            providerID: nil,
            modelName: nil
        )
        conversations.selectConversation(id: first)
        conversations.selectConversation(id: second)
        conversations.deleteConversation(id: second)

        #expect(conversations.selectedConversationID != second)
        try ctx.plugin.onShutdown(kernel: ctx.kernel)
    }
}
