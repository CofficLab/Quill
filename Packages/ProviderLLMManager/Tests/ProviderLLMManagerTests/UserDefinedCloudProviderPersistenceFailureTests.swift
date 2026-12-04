import Foundation
import KitLLM
import Testing
@testable import ProviderLLMManager

/// 用户自定义云端供应商 Store 落盘失败时的回滚补测。
///
/// `persist` 失败必须回滚磁盘配置并把错误抛给调用方，不能留下半成品：
/// `upsert` 不能注册供应商，`remove` 不能注销供应商、不能删掉凭据。
@MainActor
@Suite(
    "UserDefinedCloudProviderStore 落盘失败回滚",
    .serialized,
    LLMManagerDefaultsTrait()
)
struct UserDefinedCloudProviderPersistenceFailureTests {

    private func makeConfiguration(
        id: String = "user-custom",
        displayName: String = "团队网关"
    ) -> UserDefinedCloudProviderConfiguration {
        UserDefinedCloudProviderConfiguration(
            id: id,
            displayName: displayName,
            description: "内部 OpenAI 兼容服务",
            baseURL: "https://llm.example.com/v1",
            apiFormat: .openAI,
            defaultModel: "team-model",
            models: [UserDefinedCloudModel(id: "team-model")],
            websiteURLString: "https://llm.example.com"
        )
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumi-custom-provider-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("落盘失败时新增回滚并抛 persistenceFailed")
    func upsertRollsBackWhenPersistFails() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        // 父路径被一个普通文件占位：目录创建必然失败。
        let blocker = root.appendingPathComponent("blocker")
        try Data("x".utf8).write(to: blocker)
        let fileURL = blocker
            .appendingPathComponent("nested", isDirectory: true)
            .appendingPathComponent("providers.json")

        let manager = DefaultLLMProviderManagerProviding()
        let store = UserDefinedCloudProviderStore(fileURL: fileURL)
        store.attach(manager: manager, apiService: VendorAPIService())

        #expect(throws: UserDefinedCloudProviderError.persistenceFailed) {
            try store.upsert(makeConfiguration())
        }

        #expect(store.configurations.isEmpty)
        #expect(manager.allProviders().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test("落盘失败时删除回滚并抛 persistenceFailed，供应商保持已注册")
    func removeRollsBackWhenPersistFails() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let fileURL = root.appendingPathComponent("providers.json")

        let manager = DefaultLLMProviderManagerProviding()
        let store = UserDefinedCloudProviderStore(fileURL: fileURL)
        store.attach(manager: manager, apiService: VendorAPIService())
        let configuration = makeConfiguration()
        try store.upsert(configuration)
        #expect(store.configurations.map(\.id) == [configuration.id])

        // 把配置目录替换成普通文件：后续落盘必然失败。
        try FileManager.default.removeItem(at: root)
        try Data("x".utf8).write(to: root)

        #expect(throws: UserDefinedCloudProviderError.persistenceFailed) {
            try store.remove(id: configuration.id)
        }

        #expect(store.configurations.map(\.id) == [configuration.id])
        #expect(manager.provider(id: configuration.id) != nil)
    }
}
