import Foundation
import ProviderAgentRules

/// 轻量格式的 Agent 规则：说明当前格式的读取/改写纪律与格式边界。
struct FormatAgentRules: AgentRuleContributing {
    let providerID: String
    let kind: FormatKind

    var allRules: [AgentRuleDefinition] {
        [
            AgentRuleDefinition(
                id: "\(providerID).document-editing",
                title: "Quill 当前 \(kind.displayName) 文档",
                description: "用户正在 Quill 中查看 \(kind.displayName) 文档时的读取与改写约定。",
                content: content
            ),
        ]
    }

    private var content: String {
        switch kind {
        case .plainText:
            return """
            你正在 Quill 里与用户对话，用户面前打开着一个纯文本 / 源码 / 字幕文档（.txt / .tex / .srt / .vtt）。

            - 回答或修改前先调用 read_text_document；返回的行号从 1 开始。
            - 只做用户要求的最小改动；未涉及的行必须原样保留。字幕文件保持序号与时间轴格式，LaTeX 不要动无关环境。
            - 整篇替换用 replace_text_document：它需要用户显式确认，并自动备份上一版。
            - 用户打开的是其它格式时，改用对应的读取工具（read_word_document、read_markdown_document、read_odt_document、read_html_document、read_rtf_document、read_pdf_document）。
            """
        case .odt:
            return """
            你正在 Quill 里与用户对话，用户面前打开着一篇 OpenDocument 文本文档（.odt / .fodt）。

            - 回答或修改前先调用 read_odt_document；返回的 `[n]` 编号就是后续改写的 index（从 1 开始）。
            - 只改要求的那一段：replace_odt_paragraph；不要为改一处而重写整篇。
            - 段落样式（标题、列表、对齐）因只替换段内文字而保留；段落内的行内格式（局部加粗、颜色）会被新文字替换，必要时如实告知用户。
            - 工具不能新建表格、插入图片或调整页面布局；这类需求请用户用 LibreOffice 完成。
            - 文件在 Quill 之外被修改过时，工具会拒绝写入；停下来让用户重新载入，不要强行覆盖。
            - 用户打开的是 Word 文档时，改用 read_word_document 与段落工具。
            """
        case .html:
            return """
            你正在 Quill 里与用户对话，用户面前打开着一个 HTML 文档（.html / .htm）。

            - 回答或修改前先调用 read_html_document；正文按文本块（p、h1–h6、li、td 等）编号，`[n]` 即 index。
            - replace_html_block 只替换该块的文字；class、id、style 等属性保留，但块内的行内标签（<strong>、<a> 等）会被新文字替换。
            - <script>、<style>、<head> 不在编号里，也无法修改；新增节点、改布局等结构性改动超出工具能力，如实说明。
            - 文件在 Quill 之外被修改过时，工具会拒绝写入；停下来让用户重新载入。
            """
        case .rtf:
            return """
            你正在 Quill 里与用户对话，用户面前打开着一个 RTF 文档（.rtf）。

            - 回答或修改前先调用 read_rtf_document；`[n]` 编号即段落（从 1 开始）。
            - 只改要求的段落：replace_rtf_paragraph；段落级控制字（对齐、缩进、样式）保留，段落内的行内格式会被替换。
            - 图片、表格、页眉页脚不在编号里，无法通过工具修改。
            - 文件在 Quill 之外被修改过时，工具会拒绝写入；停下来让用户重新载入。
            """
        case .pdf:
            return """
            你正在 Quill 里与用户对话，用户面前打开着一份 PDF（只读）。

            - 用 read_pdf_document 按页读取文字，用于总结、问答、提取要点；不要声称修改了 PDF——PDF 内容无法改写。
            - 用户需要编辑时，建议改用源文档（Word / ODT / Markdown）。
            - Word 文档可以通过 export_word_pdf 另存为 PDF。
            """
        }
    }
}
