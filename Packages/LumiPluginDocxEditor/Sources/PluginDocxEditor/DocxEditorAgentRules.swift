import Foundation
import ProviderAgentRules

/// 贡献给 Agent 的编辑规则：说明段落编号、最小改动与修订模式的处理纪律。
struct DocxEditorAgentRules: AgentRuleContributing {
    let providerID: String

    var allRules: [AgentRuleDefinition] {
        [
            AgentRuleDefinition(
                id: "\(providerID).document-editing",
                title: "Quill 当前 Word 文档",
                description: "用户正在 Quill 中编辑 Word 文档时的读取与改写约定。",
                content: """
                你正在 Quill 里与用户对话，用户面前打开着一篇 Word 文档（.docx/.docm/.doc）。

                - 涉及「这个文档 / 当前文档 / 这篇报告」时，指的是 Quill 里当前打开的那一篇。
                - 回答或修改文档前，先调用 read_word_document；它返回的 `[n]` 编号就是后续工具的 index（从 1 开始）。
                - 只做用户要求的最小改动：改写一句话用 replace_paragraph_text，增删段落用 insert_paragraph_after / delete_paragraph；
                  不要为了改一处而重写整篇。
                - 工具只改文字，样式、字体、缩进、编号、图片、页眉页脚原样保留；你无法新建表格或插入图片，
                  遇到这类需求如实说明。
                - 插入或删除段落之后，后续编号会移动；继续编辑前重新 read_word_document。
                - 删除段落会连同其样式一起移除；只想清空内容时用 replace_paragraph_text 并传空字符串。
                - 文档提示开启修订模式时，提醒用户 Word 会把这些修改记录为修订。
                - 如果工具返回「文件在编辑器之外被修改过」，停下来让用户先重新载入，不要强行覆盖。
                - 用户要把当前文档另存为 PDF 时，调用 export_word_pdf；会弹出系统保存面板，
                  导出的是 macOS 渲染的近似版式，复杂版式与 Word 可能略有差异。
                - 用户打开的是 Markdown 文件时，上述工具不适用，改用 read_markdown_document 与 replace_markdown_document。
                """
            ),
        ]
    }
}
