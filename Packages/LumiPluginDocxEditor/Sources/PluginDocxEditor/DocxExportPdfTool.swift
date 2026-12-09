import AppKit
import Foundation
import KitAgentTool
import UniformTypeIdentifiers

/// 把当前 Word 文档导出为 PDF。保存位置由系统保存面板选择，用户取消即中止。
struct DocxExportPdfTool: SuperAgentTool, @unchecked Sendable {
    let name = "export_word_pdf"

    private let access: DocxDocumentAccess

    init(access: DocxDocumentAccess) {
        self.access = access
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            把用户在 Quill 里当前打开的 Word 文档另存为 PDF。

            - 会弹出系统保存面板，由用户选择保存位置；用户取消时导出中止。
            - 导出使用 macOS 的排版渲染，字体与段落会保留，复杂版式（分栏、精确页边距、Word 专属对象）可能与 Word 中略有差异。
            - 只读导出，不修改原文档。
            """
        case .english:
            return """
            Export the Word document the user has open in Quill as a PDF.

            - A system save panel lets the user pick the destination; cancelling aborts the export.
            - Rendering is done by macOS: fonts and paragraphs are preserved, while complex layout may differ slightly from Word.
            - The original document is not modified.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [:],
            "required": [],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "导出当前 Word 文档为 PDF"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel { .medium }
    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let source = try await MainActor.run { () -> URL in
            guard let snapshot = access.snapshot() else {
                throw DocxDocumentAccess.AccessError.noDocument
            }
            return snapshot.url
        }

        let destination = try await MainActor.run {
            try Self.chooseDestination(
                defaultName: source.deletingPathExtension().lastPathComponent + ".pdf"
            )
        }

        try await MainActor.run {
            let attributed = try WordPdfExporter.attributedDocument(at: source)
            try WordPdfExporter.write(attributed, to: destination)
        }

        return "已导出 PDF：\(destination.path)"
    }

    @MainActor
    private static func chooseDestination(defaultName: String) throws -> URL {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = defaultName
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            throw WordPdfExporter.ExportError.cancelled
        }
        return url
    }
}
