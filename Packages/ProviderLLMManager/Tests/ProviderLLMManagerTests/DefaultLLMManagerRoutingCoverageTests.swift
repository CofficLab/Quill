import Foundation
import KitLLM
import Testing
@testable import ProviderLLMManager

/// `DefaultLLMManager` 的流式路由、解析失败分支、身份元数据与错误描述的补测。
@MainActor
@Suite(
    "DefaultLLMManager 流式路由与解析失败",
    .serialized,
    LLMManagerDefaultsTrait()
)
struct DefaultLLMManagerRoutingCoverageTests {

    private func makeMessage(_ content: String) -> LLMMessage {
        LLMMessage(role: .user, content: content)
    }

    // MARK: - 身份元数据

    @Test("管理器自身的供应商身份元数据稳定")
    func managerProviderInfoIsStable() {
        let manager = DefaultLLMManager()

        #expect(manager.providerInfo.id == "llm-provider-manager")
        #expect(manager.providerInfo.displayName == "LLM Manager")
        #expect(manager.providerInfo.defaultModel.isEmpty)
        #expect(manager.providerInfo.models.isEmpty)
        #expect(manager.providerInfo.isLocal)
    }

    // MARK: - 流式路由

    @Test("streamComplete 路由到实现了流式能力的供应商")
    func streamCompleteRoutesToStreamingProvider() async throws {
        let manager = DefaultLLMManager()
        let streaming = MockStreamingProvider(id: "s", models: ["s1"], defaultModel: "s1")
        try manager.register(streaming)

        let collector = StreamChunkCollector()
        let response = try await manager.streamComplete(
            LLMRequest(conversationID: UUID(), messages: [makeMessage("ping")])
        ) { chunk in
            await collector.record(chunk)
        }

        #expect(response.content == "streamed")
        #expect(response.model == "s1")
        #expect(collector.contents == ["chunk-1", "chunk-2"])
        #expect(streaming.streamedModels == ["s1"])
        #expect(streaming.completedModels.isEmpty)
    }

    @Test("streamComplete 在供应商没有流式能力时回退到 complete")
    func streamCompleteFallsBackToComplete() async throws {
        let manager = DefaultLLMManager()
        let plain = MockManagedProvider(id: "p", models: ["p1"], defaultModel: "p1", prefix: "plain")
        try manager.register(plain)

        let collector = StreamChunkCollector()
        let response = try await manager.streamComplete(
            LLMRequest(conversationID: UUID(), messages: [makeMessage("hi")])
        ) { chunk in
            await collector.record(chunk)
        }

        #expect(response.content == "plain:hi")
        #expect(response.model == "p1")
        #expect(collector.count == 0)
        #expect(plain.receivedModels == ["p1"])
    }

    @Test("streamComplete 沿用请求自带模型并尊重显式供应商")
    func streamCompleteHonoursRequestRouting() async throws {
        let manager = DefaultLLMManager()
        let streaming = MockStreamingProvider(id: "s", models: ["s1", "s2"], defaultModel: "s1")
        let other = MockStreamingProvider(id: "o", models: ["o1"], defaultModel: "o1")
        try manager.register(streaming)
        try manager.register(other)

        let collector = StreamChunkCollector()
        let response = try await manager.streamComplete(
            LLMRequest(
                conversationID: UUID(),
                providerID: "o",
                messages: [makeMessage("hi")],
                model: "o1"
            )
        ) { chunk in
            await collector.record(chunk)
        }

        #expect(response.model == "o1")
        #expect(other.streamedModels == ["o1"])
        #expect(streaming.streamedModels.isEmpty)
    }

    // MARK: - 解析失败

    @Test("请求的全局模型 ID 没有路由时抛 modelNotFound")
    func unknownModelIDThrowsModelNotFound() async throws {
        let manager = DefaultLLMManager()
        try manager.register(MockManagedProvider(id: "a", models: ["a1"], defaultModel: "a1"))
        let unknown = try #require(LLMModelID(providerID: "a", modelID: "not-exist"))

        await #expect(throws: LLMProviderManagerError.modelNotFound(unknown.rawValue)) {
            _ = try await manager.complete(
                LLMRequest(conversationID: UUID(), modelID: unknown, messages: [makeMessage("hi")])
            )
        }
        await #expect(throws: LLMProviderManagerError.modelNotFound(unknown.rawValue)) {
            _ = try await manager.streamComplete(
                LLMRequest(conversationID: UUID(), modelID: unknown, messages: [makeMessage("hi")])
            ) { _ in }
        }
    }

    @Test("请求的供应商未注册时抛 providerNotFound")
    func unknownProviderThrowsProviderNotFound() async throws {
        let manager = DefaultLLMManager()
        try manager.register(MockManagedProvider(id: "a", models: ["a1"], defaultModel: "a1"))

        await #expect(throws: LLMProviderManagerError.providerNotFound("missing")) {
            _ = try await manager.complete(
                LLMRequest(
                    conversationID: UUID(),
                    providerID: "missing",
                    messages: [makeMessage("hi")]
                )
            )
        }
        await #expect(throws: LLMProviderManagerError.providerNotFound("missing")) {
            _ = try await manager.streamComplete(
                LLMRequest(
                    conversationID: UUID(),
                    providerID: "missing",
                    messages: [makeMessage("hi")]
                )
            ) { _ in }
        }
    }

    @Test("供应商没有默认模型时回退到模型池第一项")
    func providerWithoutDefaultModelFallsBackToFirstModel() async throws {
        let manager = DefaultLLMManager()
        let provider = MockManagedProvider(id: "n", models: ["n1", "n2"], defaultModel: "")
        try manager.register(provider)

        // 显式指定供应商：跳过「选中模型」分支，回退到模型池第一项。
        let response = try await manager.complete(
            LLMRequest(
                conversationID: UUID(),
                providerID: "n",
                messages: [makeMessage("hi")]
            )
        )

        #expect(response.model == "n1")
        #expect(provider.receivedModels == ["n1"])
    }

    // MARK: - 错误描述

    @Test("管理器错误提供可读描述")
    func managerErrorDescriptions() {
        #expect(
            LLMProviderManagerError.emptyProviderID.errorDescription
                == "LLM provider 声明的 id 为空"
        )
        #expect(
            LLMProviderManagerError.providerNotFound("acme").errorDescription
                == "LLM provider 未注册: acme"
        )
        #expect(
            LLMProviderManagerError.modelNotFound("lumi-model-v1:a:m").errorDescription
                == "LLM model ID 未注册: lumi-model-v1:a:m"
        )
        #expect(
            LLMProviderManagerError.noProviderConfigured.errorDescription
                == "没有已注册的 LLM provider"
        )
    }
}

// MARK: - 流式供应商替身

/// 收集流式分片：`onChunk` 是 `@Sendable`，不能直接捕获可变局部变量。
@MainActor
final class StreamChunkCollector {
    private(set) var contents: [String] = []
    private(set) var count = 0

    func record(_ chunk: LLMStreamChunk) {
        count += 1
        if let content = chunk.content { contents.append(content) }
    }
}

/// 同时实现 `LLMStreamingProviding` 的最小供应商：记录流式与非流式各收到的模型。
@MainActor
final class MockStreamingProvider: ManagedLLMProvider, LLMStreamingProviding {
    let providerInfo: LLMProviderInfo
    private(set) var streamedModels: [String] = []
    private(set) var completedModels: [String] = []

    var providerID: String { providerInfo.id }

    init(id: String, models: [String], defaultModel: String) {
        self.providerInfo = LLMProviderInfo(
            id: id,
            displayName: id,
            defaultModel: defaultModel,
            models: models.map { LLMModelInfo(id: $0) }
        )
    }

    func complete(_ request: LLMRequest) async throws -> LLMResponse {
        completedModels.append(request.model ?? "")
        return LLMResponse(content: "complete", model: request.model)
    }

    func streamComplete(
        _ request: LLMRequest,
        onChunk: @escaping @Sendable (LLMStreamChunk) async -> Void
    ) async throws -> LLMResponse {
        streamedModels.append(request.model ?? "")
        await onChunk(LLMStreamChunk(content: "chunk-1"))
        await onChunk(LLMStreamChunk(content: "chunk-2", isDone: true))
        return LLMResponse(content: "streamed", model: request.model)
    }
}
