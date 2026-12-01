import Foundation
import ProviderPromptSuggestion

/// Quill 聊天空态里的示例提示。
///
/// 点击后直接发送到当前会话（没有会话时自动新建）。提示只描述意图，
/// 不绑定具体工具名：Word 走 read_word_document + 段落级编辑，
/// Markdown 走 read_markdown_document + replace_markdown_document，由模型按工具描述选择。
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
                prompt: "先读取当前打开的文档，逐段检查错别字、标点和明显的语病；只改写有问题的部分，其余内容保持原样。",
                order: 10,
                systemImage: "text.badge.checkmark"
            ),
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.condense",
                title: "精简冗余",
                prompt: "先读取当前打开的文档，把重复、啰嗦的表述压缩掉，保留全部事实与结论；逐段改写并写回原位置。",
                order: 20,
                systemImage: "scissors"
            ),
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.summary",
                title: "开头加摘要",
                prompt: "先读取当前打开的文档，用两三句话概括全文，然后紧跟在标题之后插入这段摘要，不要改动其他内容。",
                order: 30,
                systemImage: "text.append"
            ),
            PromptSuggestion(
                id: "com.coffic.quill.suggestion.formal",
                title: "语气更正式",
                prompt: "先读取当前打开的文档，把口语化、随意的表达改成正式书面语，事实与结构不变；逐段改写后写回。",
                order: 40,
                systemImage: "character.book.closed"
            ),
        ]
    }
}
