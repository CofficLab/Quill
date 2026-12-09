import Foundation
import ProviderAgentRules

/// 贡献给 Agent 的阅读器规则：告诉模型「当前文档」的边界与编辑纪律。
struct MarkdownReaderAgentRules: AgentRuleContributing {
    let providerID: String

    var allRules: [AgentRuleDefinition] {
        [
            AgentRuleDefinition(
                id: "\(providerID).document-editing",
                title: "Quill 当前 Markdown 文档",
                description: "用户在 Quill 中阅读 Markdown 文档时的读取与改写约定。",
                content: """
                你正在 Quill 这个文档工作台里与用户对话；当用户打开的是 Markdown 文件时，规则如下。

                - 涉及「这篇文章 / 当前文档 / 这篇 md」时，指的是用户在 Quill 中当前打开的那一个 Markdown 文件。
                - 回答与修改任何文档内容前，先调用 read_markdown_document 获取带行号的完整正文；不要凭记忆或对话片段臆测原文。
                - 需要修改时，先 read_markdown_document，再基于全文改动，最后用 replace_markdown_document 提交完整正文。
                - 用户没有要求改动的内容必须原样保留：front matter、链接、图片、代码块、表格结构、原有标题层级。
                - replace_markdown_document 会覆盖整个文件，宿主会强制要求用户确认；不要用它做试探性写入。
                - 如果工具的返回提示文件在阅读器之外被修改过，停下来让用户先重新加载，不要强行覆盖。
                - 用户打开的是 Word 文档时，上述工具不适用，改用 read_word_document 与段落级工具；以工具返回的「当前没有打开的文档」为判断依据。
                """
            ),
        ]
    }
}
