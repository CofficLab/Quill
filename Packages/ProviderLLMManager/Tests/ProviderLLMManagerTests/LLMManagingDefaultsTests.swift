import Foundation
import KitLLM
import Testing
@testable import ProviderLLMManager

/// `LLMManaging` 协议扩展默认实现的补测。
///
/// 默认实现让第三方 / 测试替身无需实现选中态推导、模型 ID 生成、路由查询、
/// 按全局 ID 选择与远程刷新广播。这里用一个只实现必需成员的最小管理器跑一遍。
@MainActor
struct LLMManagingDefaultsTests {

    @Test("默认实现：观察者注册返回空句柄且可注销")
    func defaultObserverRegistrationReturnsNoopHandle() {
        let manager = MinimalLLMManager()

        let handle = manager.addObserver { _ in
            Issue.record("默认实现不应转发事件")
        }
        handle.cancel()
        handle.cancel()
    }

    @Test("默认实现：由选中供应商与模型推导全局模型 ID")
    func defaultSelectedModelIDDerivation() throws {
        let manager = MinimalLLMManager()
        #expect(manager.selectedModelID == nil)

        try manager.register(MockManagedProvider(id: "a", models: ["a1", "a2"], defaultModel: "a1"))
        manager.select(providerID: "a", model: "a2", reason: .userSelected)

        #expect(manager.selectedModelID == LLMModelID(providerID: "a", modelID: "a2"))
    }

    @Test("默认实现：生成全局模型 ID 并校验模型归属")
    func defaultModelIDGeneration() throws {
        let manager = MinimalLLMManager()
        try manager.register(MockManagedProvider(id: "a", models: ["a1", "a2"], defaultModel: "a1"))

        #expect(manager.modelID(providerID: "missing", model: nil) == nil)
        #expect(manager.modelID(providerID: "a", model: "not-exist") == nil)
        #expect(manager.modelID(providerID: "a", model: nil)?.modelID == "a1")
        #expect(manager.modelID(providerID: "a", model: "a2")?.modelID == "a2")
    }

    @Test("默认实现：按全局模型 ID 路由并反查供应商")
    func defaultModelRouteLookup() throws {
        let manager = MinimalLLMManager()
        try manager.register(MockManagedProvider(id: "a", models: ["a1", "a2"], defaultModel: "a1"))

        let a2 = try #require(LLMModelID(providerID: "a", modelID: "a2"))
        let route = try #require(manager.modelRoute(for: a2))
        #expect(route.modelID == a2)
        #expect(route.providerID == "a")
        #expect(route.modelName == "a2")
        #expect(route.modelInfo.id == "a2")
        #expect(manager.provider(for: a2)?.providerInfo.id == "a")

        let unknownModel = try #require(LLMModelID(providerID: "a", modelID: "not-exist"))
        #expect(manager.modelRoute(for: unknownModel) == nil)
        #expect(manager.provider(for: unknownModel) == nil)

        let unknownProvider = try #require(LLMModelID(providerID: "missing", modelID: "x"))
        #expect(manager.modelRoute(for: unknownProvider) == nil)
        #expect(manager.provider(for: unknownProvider) == nil)
    }

    @Test("默认实现：按全局模型 ID 选择并忽略无效 ID")
    func defaultSelectByModelID() throws {
        let manager = MinimalLLMManager()
        try manager.register(MockManagedProvider(id: "a", models: ["a1", "a2"], defaultModel: "a1"))

        let a2 = try #require(LLMModelID(providerID: "a", modelID: "a2"))
        manager.select(modelID: a2, reason: .userSelected)
        #expect(manager.selectedProviderID == "a")
        #expect(manager.selectedModel == "a2")

        // 未注册 / 不存在的模型 ID 被静默忽略。
        let unknown = try #require(LLMModelID(providerID: "a", modelID: "not-exist"))
        manager.select(modelID: unknown, reason: .userSelected)
        #expect(manager.selectedModel == "a2")

        let unknownProvider = try #require(LLMModelID(providerID: "missing", modelID: "x"))
        manager.select(modelID: unknownProvider, reason: .userSelected)
        #expect(manager.selectedProviderID == "a")
    }

    @Test("默认实现：远程刷新广播为空操作")
    func defaultNotifyModelsRefreshedIsNoop() {
        let manager = MinimalLLMManager()
        manager.notifyModelsRefreshed(providerID: "anything")
        #expect(manager.providerCount == 0)
    }
}

// MARK: - 最小管理器

/// 只实现协议必需成员的 LLM 管理器；其余成员全部走 `LLMManaging` 扩展默认实现。
@MainActor
private final class MinimalLLMManager: LLMManaging {
    private var providers: [String: any SuperLLMProvider] = [:]
    private var providerOrder: [String] = []

    var selectedProviderID: String?
    var selectedModel: String?

    var providerCount: Int { providers.count }

    var providerID: String { "minimal-llm-manager" }

    var providerInfo: LLMProviderInfo {
        LLMProviderInfo(
            id: providerID,
            displayName: "Minimal LLM Manager",
            defaultModel: "",
            models: [],
            isLocal: true
        )
    }

    func allProviders() -> [any SuperLLMProvider] {
        providerOrder.compactMap { providers[$0] }
    }

    func provider(id: String) -> (any SuperLLMProvider)? {
        providers[id]
    }

    func register(_ provider: any SuperLLMProvider) throws {
        let id = provider.providerInfo.id
        guard !id.isEmpty else { throw LLMProviderManagerError.emptyProviderID }
        if providers[id] == nil { providerOrder.append(id) }
        providers[id] = provider
    }

    func unregister(id: String) {
        guard providers.removeValue(forKey: id) != nil else { return }
        providerOrder.removeAll { $0 == id }
    }

    func models(for providerID: String) -> [String] {
        guard let provider = providers[providerID] else { return [] }
        return modelIDs(of: provider)
    }

    func select(providerID: String, model: String?, reason: ModelSelectionReason) {
        guard let modelID = modelID(providerID: providerID, model: model) else { return }
        selectedProviderID = modelID.providerID
        selectedModel = modelID.modelID
    }

    func complete(_ request: LLMRequest) async throws -> LLMResponse {
        LLMResponse(content: "minimal", model: request.model)
    }
}
