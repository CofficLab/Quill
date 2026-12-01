import Foundation
import ProviderPromptSuggestion

/// Quill 聊天空态里的示例提示。
///
/// 点击后直接发送到当前会话（没有会话时自动新建）。提示只描述意图，
/// 读写文档由 `read_document` 与段落级编辑工具完成。
@MainActor
enum QuillChatSuggestions {

    static func register(on provider: any PromptSuggestionProviding) {
        for suggestion in all {
            provider.register(suggestion)
        }
    }

    private static var all: [PromptSuggestion] {
        [
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.proofread",
                title: "修正错别字",
                prompt: "先读取当前文档，逐段检查错别字、标点和明显的语病；只改写有问题的段落（用 replace_paragraph_text），其余段落保持原样。",
                order: 10,
                systemImage: "text.badge.checkmark"
            ),
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.condense",
                title: "精简冗余",
                prompt: "先读取当前文档，把重复、啰嗦的表述压缩掉，保留全部事实与结论；逐段改写，改完的段落用 replace_paragraph_text 写回。",
                order: 20,
                systemImage: "scissors"
            ),
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.summary",
                title: "开头加摘要",
                prompt: "先读取当前文档，用两三句话概括全文，然后在标题段落之后（insert_paragraph_after，style_id 用正文即可）插入这一段摘要。",
                order: 30,
                systemImage: "text.append"
            ),
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.formal",
                title: "语气更正式",
                prompt: "先读取当前文档，把口语化、随意的表达改成正式书面语，事实与结构不变；逐段改写后用 replace_paragraph_text 写回。",
                order: 40,
                systemImage: "character.book.closed"
            ),
        ]
    }
}
