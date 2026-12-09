import Foundation
import ProviderAgentRules
import Testing
@testable import PluginMarkdownReader

@Suite("MarkdownReaderAgentRules")
@MainActor
struct MarkdownReaderAgentRulesTests {

    @Test("只贡献一条文档编辑规则")
    func contributesSingleRule() {
        let rules = MarkdownReaderAgentRules(providerID: "com.example.plugin")

        #expect(rules.providerID == "com.example.plugin")
        #expect(rules.allRules.count == 1)

        let rule = rules.allRules[0]
        #expect(rule.id == "com.example.plugin.document-editing")
        #expect(rule.title == "Quill 当前 Markdown 文档")
        #expect(rule.description == "用户在 Quill 中阅读 Markdown 文档时的读取与改写约定。")
        #expect(rule.version == "1.0.0")
    }

    @Test("规则 ID 以 providerID 为命名空间")
    func ruleIDIsNamespaced() {
        let first = MarkdownReaderAgentRules(providerID: "a").allRules[0]
        let second = MarkdownReaderAgentRules(providerID: "b").allRules[0]

        #expect(first.id == "a.document-editing")
        #expect(second.id == "b.document-editing")
        #expect(first.id != second.id)
        #expect(first.content == second.content)
    }

    @Test("规则正文覆盖读取、改写、保留原样与外部改动四条纪律")
    func ruleContentCoversEditingDiscipline() {
        let content = MarkdownReaderAgentRules(providerID: "p").allRules[0].content

        #expect(content.contains("当前打开的那一个 Markdown 文件"))
        #expect(content.contains("read_markdown_document"))
        #expect(content.contains("replace_markdown_document"))
        #expect(content.contains("front matter"))
        #expect(content.contains("宿主会强制要求用户确认"))
        #expect(content.contains("在阅读器之外被修改过"))
        #expect(content.contains("read_word_document"))
    }

    @Test("规则可以注册进默认规则表并按贡献者聚合")
    func rulesAggregateThroughRegistry() {
        let registry = DefaultAgentRuleProvider()
        let contributor = MarkdownReaderAgentRules(providerID: "com.coffic.quill.plugin.markdown-reader")

        #expect(registry.isProviderRegistered(providerID: contributor.providerID) == false)
        registry.addProvider(contributor)

        #expect(registry.isProviderRegistered(providerID: contributor.providerID))
        #expect(registry.contributors.count == 1)
        #expect(registry.allRules().map(\.id) == ["com.coffic.quill.plugin.markdown-reader.document-editing"])

        let grouped = registry.rulesGroupedByContributor()
        #expect(grouped.count == 1)
        #expect(grouped[0].providerID == contributor.providerID)
        #expect(grouped[0].rules.count == 1)

        registry.removeProvider(providerID: contributor.providerID)
        #expect(registry.isProviderRegistered(providerID: contributor.providerID) == false)
        #expect(registry.allRules().isEmpty)
    }

    @Test("同一贡献者重复注册不会产生重复规则")
    func duplicateRegistrationIsIgnored() {
        let registry = DefaultAgentRuleProvider()
        let contributor = MarkdownReaderAgentRules(providerID: "dup")

        registry.addProvider(contributor)
        registry.addProvider(contributor)

        #expect(registry.contributors.count == 1)
        #expect(registry.allRules().count == 1)
    }
}
