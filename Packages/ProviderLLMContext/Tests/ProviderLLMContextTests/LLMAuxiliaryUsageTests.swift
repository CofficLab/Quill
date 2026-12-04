import Foundation
import KitLLM
import ProviderMessage
import Testing
@testable import ProviderLLMContext

/// 覆盖 `LLMAuxiliaryUsage` 的用途枚举、用量记录构建与按用途聚合，
/// 以及 `LLMContextBudget.compactionTargetTokens` 与默认上报钩子。
@MainActor
struct LLMAuxiliaryUsageTests {

    // MARK: - 用途枚举

    @Test("用途枚举暴露两个 rawValue 并可编解码往返")
    func auxiliaryPurposeCasesAndCodable() throws {
        #expect(LLMAuxiliaryPurpose.allCases.map(\.rawValue) == ["compaction", "title"])
        #expect(LLMAuxiliaryPurpose.compaction != .title)

        let encoded = try JSONEncoder().encode(LLMAuxiliaryPurpose.title)
        #expect(try JSONDecoder().decode(LLMAuxiliaryPurpose.self, from: encoded) == .title)
    }

    // MARK: - 用量记录

    @Test("用量记录保存全部声明字段")
    func usageEntryStoresAllDeclaredFields() {
        let id = UUID()
        let conversationID = UUID()
        let sourceLastMessageID = UUID()
        let date = Date(timeIntervalSince1970: 1_000)

        let entry = LLMAuxiliaryUsageEntry(
            id: id,
            conversationID: conversationID,
            purpose: .compaction,
            providerID: "openai",
            modelName: "gpt-4o",
            inputTokenCount: 100,
            outputTokenCount: 50,
            cachedInputTokenCount: 20,
            cacheWriteInputTokenCount: 5,
            cacheTotalInputTokenCount: 25,
            isEstimated: false,
            date: date,
            sourceLastMessageID: sourceLastMessageID
        )

        #expect(entry.id == id)
        #expect(entry.conversationID == conversationID)
        #expect(entry.purpose == .compaction)
        #expect(entry.providerID == "openai")
        #expect(entry.modelName == "gpt-4o")
        #expect(entry.inputTokenCount == 100)
        #expect(entry.outputTokenCount == 50)
        #expect(entry.cachedInputTokenCount == 20)
        #expect(entry.cacheWriteInputTokenCount == 5)
        #expect(entry.cacheTotalInputTokenCount == 25)
        #expect(entry.isEstimated == false)
        #expect(entry.date == date)
        #expect(entry.sourceLastMessageID == sourceLastMessageID)
        #expect(entry.spentTokens == 150)
    }

    @Test("用量记录的可选字段默认缺省")
    func usageEntryOptionalFieldsDefaultToNil() {
        let entry = LLMAuxiliaryUsageEntry(
            conversationID: UUID(),
            purpose: .title,
            providerID: nil,
            modelName: nil,
            inputTokenCount: nil,
            outputTokenCount: nil,
            isEstimated: true
        )

        #expect(entry.providerID == nil)
        #expect(entry.modelName == nil)
        #expect(entry.cachedInputTokenCount == nil)
        #expect(entry.cacheWriteInputTokenCount == nil)
        #expect(entry.cacheTotalInputTokenCount == nil)
        #expect(entry.sourceLastMessageID == nil)
        #expect(entry.spentTokens == nil)
    }

    @Test("spentTokens 在输入输出皆缺时为 nil，单侧缺失时按零补齐")
    func spentTokensHandlesMissingCounts() {
        func entry(input: Int?, output: Int?) -> LLMAuxiliaryUsageEntry {
            LLMAuxiliaryUsageEntry(
                conversationID: UUID(),
                purpose: .title,
                providerID: nil,
                modelName: nil,
                inputTokenCount: input,
                outputTokenCount: output,
                isEstimated: false
            )
        }

        #expect(entry(input: nil, output: nil).spentTokens == nil)
        #expect(entry(input: 10, output: nil).spentTokens == 10)
        #expect(entry(input: nil, output: 7).spentTokens == 7)
        #expect(entry(input: 10, output: 7).spentTokens == 17)
    }

    @Test("用量记录相等性覆盖全部字段")
    func usageEntryEquatable() {
        let conversationID = UUID()
        let date = Date(timeIntervalSince1970: 42)
        func entry(isEstimated: Bool) -> LLMAuxiliaryUsageEntry {
            LLMAuxiliaryUsageEntry(
                id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                conversationID: conversationID,
                purpose: .compaction,
                providerID: nil,
                modelName: nil,
                inputTokenCount: 1,
                outputTokenCount: 2,
                isEstimated: isEstimated,
                date: date
            )
        }

        #expect(entry(isEstimated: true) == entry(isEstimated: true))
        #expect(entry(isEstimated: true) != entry(isEstimated: false))
    }

    // MARK: - 从响应构建

    @Test("供应商上报用量时直接采用且不标记为估算")
    func entryFromResponsePrefersReportedUsage() {
        let conversationID = UUID()
        let sourceLastMessageID = UUID()
        let date = Date(timeIntervalSince1970: 2_000)
        let response = LLMResponse(
            content: "ok",
            inputTokenCount: 120,
            outputTokenCount: 30,
            cachedInputTokenCount: 10,
            cacheWriteInputTokenCount: 4,
            cacheTotalInputTokenCount: 14
        )

        let entry = LLMAuxiliaryUsageEntry(
            response: response,
            purpose: .compaction,
            conversationID: conversationID,
            providerID: "openai",
            modelName: "gpt-4o",
            sourceLastMessageID: sourceLastMessageID,
            estimatedInputTokens: 999,
            estimatedOutputTokens: 999,
            date: date
        )

        #expect(entry.conversationID == conversationID)
        #expect(entry.purpose == .compaction)
        #expect(entry.providerID == "openai")
        #expect(entry.modelName == "gpt-4o")
        #expect(entry.inputTokenCount == 120)
        #expect(entry.outputTokenCount == 30)
        #expect(entry.cachedInputTokenCount == 10)
        #expect(entry.cacheWriteInputTokenCount == 4)
        #expect(entry.cacheTotalInputTokenCount == 14)
        #expect(entry.isEstimated == false)
        #expect(entry.spentTokens == 150)
        #expect(entry.date == date)
        #expect(entry.sourceLastMessageID == sourceLastMessageID)
    }

    @Test("供应商未上报用量时回退到调用方估算值并标记为估算")
    func entryFromResponseFallsBackToEstimates() {
        let response = LLMResponse(content: "ok")
        let entry = LLMAuxiliaryUsageEntry(
            response: response,
            purpose: .title,
            conversationID: UUID(),
            providerID: nil,
            modelName: nil,
            estimatedInputTokens: 40,
            estimatedOutputTokens: 8
        )

        #expect(entry.isEstimated)
        #expect(entry.inputTokenCount == 40)
        #expect(entry.outputTokenCount == 8)
        #expect(entry.spentTokens == 48)
        #expect(entry.cachedInputTokenCount == nil)
        #expect(entry.cacheWriteInputTokenCount == nil)
        #expect(entry.cacheTotalInputTokenCount == nil)
        #expect(entry.sourceLastMessageID == nil)
    }

    @Test("既无上报也无估算时保留 nil，不伪造零值")
    func entryFromResponseWithoutEstimatesKeepsNil() {
        let response = LLMResponse(content: "ok")
        let entry = LLMAuxiliaryUsageEntry(
            response: response,
            purpose: .title,
            conversationID: UUID(),
            providerID: nil,
            modelName: nil
        )

        #expect(entry.isEstimated)
        #expect(entry.inputTokenCount == nil)
        #expect(entry.outputTokenCount == nil)
        #expect(entry.spentTokens == nil)
    }

    @Test("仅上报输入用量时即视为已上报，输出保留 nil")
    func entryFromResponseWithInputOnly() {
        let response = LLMResponse(content: "ok", inputTokenCount: 12)
        let entry = LLMAuxiliaryUsageEntry(
            response: response,
            purpose: .compaction,
            conversationID: UUID(),
            providerID: nil,
            modelName: nil,
            estimatedInputTokens: 500,
            estimatedOutputTokens: 500
        )

        #expect(entry.isEstimated == false)
        #expect(entry.inputTokenCount == 12)
        #expect(entry.outputTokenCount == nil)
        #expect(entry.spentTokens == 12)
    }

    @Test("仅上报输出用量时即视为已上报，输入保留 nil")
    func entryFromResponseWithOutputOnly() {
        let response = LLMResponse(content: "ok", outputTokenCount: 9)
        let entry = LLMAuxiliaryUsageEntry(
            response: response,
            purpose: .title,
            conversationID: UUID(),
            providerID: nil,
            modelName: nil,
            estimatedInputTokens: 500,
            estimatedOutputTokens: 500
        )

        #expect(entry.isEstimated == false)
        #expect(entry.inputTokenCount == nil)
        #expect(entry.outputTokenCount == 9)
        #expect(entry.spentTokens == 9)
    }

    // MARK: - 按用途聚合

    @Test("聚合按用途顺序统计调用数、已消耗 token 与估算/不可用标记")
    func overheadSummarizesByPurpose() {
        let conversationID = UUID()
        func entry(
            _ purpose: LLMAuxiliaryPurpose,
            input: Int?,
            output: Int?,
            isEstimated: Bool
        ) -> LLMAuxiliaryUsageEntry {
            LLMAuxiliaryUsageEntry(
                conversationID: conversationID,
                purpose: purpose,
                providerID: nil,
                modelName: nil,
                inputTokenCount: input,
                outputTokenCount: output,
                isEstimated: isEstimated
            )
        }

        let summary = LLMAuxiliaryOverhead.summarize([
            entry(.compaction, input: 100, output: 50, isEstimated: false),
            entry(.compaction, input: 10, output: 5, isEstimated: true),
            entry(.compaction, input: nil, output: nil, isEstimated: true),
            entry(.title, input: 20, output: 4, isEstimated: false),
        ])

        #expect(summary.count == 2)
        #expect(summary.map(\.purpose) == [.compaction, .title])

        let compaction = summary[0]
        #expect(compaction.callCount == 3)
        #expect(compaction.spentTokens == 165)
        #expect(compaction.hasEstimatedUsage)
        #expect(compaction.hasUnavailableUsage)

        let title = summary[1]
        #expect(title.callCount == 1)
        #expect(title.spentTokens == 24)
        #expect(!title.hasEstimatedUsage)
        #expect(!title.hasUnavailableUsage)
    }

    @Test("聚合跳过没有任何记录的用途，空输入返回空数组")
    func overheadSummarizeSkipsMissingPurposes() {
        let entry = LLMAuxiliaryUsageEntry(
            conversationID: UUID(),
            purpose: .title,
            providerID: nil,
            modelName: nil,
            inputTokenCount: 20,
            outputTokenCount: 4,
            isEstimated: false
        )

        #expect(LLMAuxiliaryOverhead.summarize([entry]).map(\.purpose) == [.title])
        #expect(LLMAuxiliaryOverhead.summarize([]).isEmpty)
    }

    @Test("全部用量不可用时 spentTokens 为 nil 且不标记为估算")
    func overheadSummarizeWithAllUnavailableUsage() {
        let entry = LLMAuxiliaryUsageEntry(
            conversationID: UUID(),
            purpose: .compaction,
            providerID: nil,
            modelName: nil,
            inputTokenCount: nil,
            outputTokenCount: nil,
            isEstimated: true
        )

        let summary = LLMAuxiliaryOverhead.summarize([entry])
        #expect(summary.count == 1)
        #expect(summary[0].spentTokens == nil)
        #expect(summary[0].hasUnavailableUsage)
        #expect(!summary[0].hasEstimatedUsage)
    }

    @Test("聚合结果保存全部声明字段并可比较")
    func overheadStoresDeclaredFields() {
        let overhead = LLMAuxiliaryOverhead(
            purpose: .title,
            callCount: 2,
            spentTokens: 10,
            hasEstimatedUsage: true,
            hasUnavailableUsage: false
        )

        #expect(overhead.purpose == .title)
        #expect(overhead.callCount == 2)
        #expect(overhead.spentTokens == 10)
        #expect(overhead.hasEstimatedUsage)
        #expect(!overhead.hasUnavailableUsage)
        #expect(overhead == LLMAuxiliaryOverhead(
            purpose: .title,
            callCount: 2,
            spentTokens: 10,
            hasEstimatedUsage: true,
            hasUnavailableUsage: false
        ))
        #expect(overhead != LLMAuxiliaryOverhead(
            purpose: .compaction,
            callCount: 2,
            spentTokens: 10,
            hasEstimatedUsage: true,
            hasUnavailableUsage: false
        ))
    }

    // MARK: - 压缩目标水位与默认上报钩子

    @Test("压缩目标水位按比例计算并有下限")
    func compactionTargetTokensUsesRatioAndFloor() {
        let budget = LLMContextBudget(
            contextWindowTokens: 32_000,
            reservedOutputTokens: 8_000,
            toolSchemaTokens: 2_000,
            safetyMarginTokens: 1_000,
            compactionTargetRatio: 0.6
        )
        #expect(budget.inputTokenLimit == 21_000)
        #expect(budget.compactionTargetTokens == 12_600)

        // 输入限额已到下限：目标水位同样被抬到 1024。
        let floored = LLMContextBudget(
            contextWindowTokens: 4_096,
            reservedOutputTokens: 80_000,
            compactionTargetRatio: 0.1
        )
        #expect(floored.inputTokenLimit == 1_024)
        #expect(floored.compactionTargetTokens == 1_024)

        // 比例被钳到 [0.1, 1.0]。
        let full = LLMContextBudget(
            contextWindowTokens: 32_000,
            reservedOutputTokens: 8_000,
            toolSchemaTokens: 2_000,
            safetyMarginTokens: 1_000,
            compactionTargetRatio: 5
        )
        #expect(full.compactionTargetRatio == 1.0)
        #expect(full.compactionTargetTokens == 21_000)

        let tiny = LLMContextBudget(
            contextWindowTokens: 32_000,
            reservedOutputTokens: 8_000,
            toolSchemaTokens: 2_000,
            safetyMarginTokens: 1_000,
            compactionTargetRatio: 0.01
        )
        #expect(tiny.compactionTargetRatio == 0.1)
        #expect(tiny.compactionTargetTokens == 2_100)

        // 保守预算同样暴露目标水位。
        let conservative = LLMContextBudget.conservative(
            contextWindowTokens: 100_000,
            compactionTargetRatio: 0.5
        )
        #expect(conservative.compactionTargetRatio == 0.5)
        #expect(conservative.compactionTargetTokens == 37_500)
    }

    @Test("默认上报钩子为空实现，不影响后续上下文准备")
    func defaultReportHooksAreNoops() async {
        let messages = DefaultMessageManager()
        let provider = PassthroughLLMContextProvider(messages: messages)
        let conversationID = UUID()
        let request = LLMContextPreparationRequest(
            conversationID: conversationID,
            budget: LLMContextBudget(contextWindowTokens: 32_000)
        )

        provider.reportInputUsage(100, for: request, estimatedInputTokens: 120)
        provider.reportContextLimitExceeded(for: request)

        let result = await provider.prepareContext(for: request)
        #expect(result.messages.isEmpty)
        #expect(result.estimatedInputTokens == 0)
    }
}
