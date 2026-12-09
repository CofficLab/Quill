import Foundation
import KitAgentTool

/// Agent 可见的图像操作工具集：读状态 → 应用调整 → 抠图 → 撤销/还原 → 导出。
/// 全部走 `ImageStudioModel`，与界面上的按钮共享同一条编辑栈。

struct StudioToolError: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}

// MARK: - get_image_state

struct GetImageStateTool: SuperAgentTool, @unchecked Sendable {
    let name = "get_image_state"

    private let model: ImageStudioModel

    init(model: ImageStudioModel) {
        self.model = model
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            读取用户在 Quill 里当前打开的图片状态：文件名、尺寸、已应用的编辑栈、平均颜色。

            修图之前先调用本工具确认现状，不要凭对话臆测图片内容。
            """
        case .english:
            return """
            Read the image the user currently has open in Quill: file name, dimensions, applied edit stack, and average color.

            Call this before editing so you know the current state.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [String: Any](),
            "required": [String](),
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "查看当前图片状态"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .safe
    }

    var executionCapability: ToolExecutionCapability { .parallelReadOnly }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        await MainActor.run {
            model.stateSummary()
        }
    }
}

// MARK: - edit_image

struct EditImageTool: SuperAgentTool, @unchecked Sendable {
    let name = "edit_image"

    private let model: ImageStudioModel

    init(model: ImageStudioModel) {
        self.model = model
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return """
            对当前图片应用一组非破坏性调整，按顺序执行并立即显示预览。

            operations 是对象数组，每项包含：
            - operation：brightness | contrast | saturation | vibrance | exposure | temperature | rotate_clockwise | square_crop | monochrome | sepia | invert
            - amount：可选强度。brightness/contrast/saturation/vibrance/temperature 取 -1…1（缺省 0.1–0.3 的温和值）；exposure 以 EV 计（约 -3…3）；sepia 取 0…1。

            多个操作可一次传入。常见意图：“亮一点”用 brightness 0.15；“暖一点”用 temperature 0.3；“黑白”用 monochrome；“转正”用 rotate_clockwise。
            """
        case .english:
            return """
            Apply a list of non-destructive adjustments to the current image, in order, refreshing the preview.

            Each item in `operations` has:
            - operation: brightness | contrast | saturation | vibrance | exposure | temperature | rotate_clockwise | square_crop | monochrome | sepia | invert
            - amount: optional strength. brightness/contrast/saturation/vibrance/temperature range -1…1 (gentle defaults around 0.1–0.3); exposure is in EV (-3…3); sepia ranges 0…1.

            Multiple operations can be sent at once. Typical intents: "brighter" → brightness 0.15; "warmer" → temperature 0.3; "black and white" → monochrome; "straighten" → rotate_clockwise.
            """
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        let operationDescription: String
        let amountDescription: String
        switch language {
        case .chinese:
            operationDescription = "调整类型"
            amountDescription = "可选强度，含义见工具说明"
        case .english:
            operationDescription = "Adjustment kind"
            amountDescription = "Optional strength; see the tool description"
        }

        return [
            "type": "object",
            "properties": [
                "operations": [
                    "type": "array",
                    "description": operationDescription,
                    "items": [
                        "type": "object",
                        "properties": [
                            "operation": [
                                "type": "string",
                                "enum": [
                                    "brightness", "contrast", "saturation", "vibrance",
                                    "exposure", "temperature", "rotate_clockwise",
                                    "square_crop", "monochrome", "sepia", "invert",
                                ],
                                "description": operationDescription,
                            ],
                            "amount": [
                                "type": "number",
                                "description": amountDescription,
                            ],
                        ],
                        "required": ["operation"],
                    ],
                ],
            ],
            "required": ["operations"],
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        let raw = arguments["operations"]?.value
        let count = (raw as? [[String: Any]])?.count ?? 0
        return count > 0 ? "调整图片（\(count) 项操作）" : "调整图片"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .low
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        let parsed = try Self.parse(arguments["operations"]?.value)
        return try await MainActor.run { () -> String in
            try model.apply(parsed)
        }
    }

    static func parse(_ raw: Any?) throws -> [ImageEdit] {
        guard let raw else {
            throw StudioToolError("缺少 operations 参数。")
        }
        guard let items = raw as? [[String: Any]] else {
            throw StudioToolError("operations 必须是对象数组。")
        }
        guard !items.isEmpty else {
            throw StudioToolError("operations 不能为空。")
        }

        var edits: [ImageEdit] = []
        for item in items {
            guard let kind = item["operation"] as? String else {
                throw StudioToolError("每一项都需要 operation 字段。")
            }
            let amount = number(item["amount"])

            switch kind {
            case "brightness":
                edits.append(.brightness(clamp(amount ?? 0.15)))
            case "contrast":
                edits.append(.contrast(clamp(amount ?? 0.15)))
            case "saturation":
                edits.append(.saturation(clamp(amount ?? 0.2)))
            case "vibrance":
                edits.append(.vibrance(clamp(amount ?? 0.15)))
            case "exposure":
                edits.append(.exposure(min(max(amount ?? 0.25, -3), 3)))
            case "temperature":
                edits.append(.temperature(clamp(amount ?? 0.3)))
            case "sepia":
                edits.append(.sepia(min(max(amount ?? 0.8, 0), 1)))
            case "rotate_clockwise":
                edits.append(.rotateClockwise)
            case "square_crop":
                edits.append(.squareCrop)
            case "monochrome":
                edits.append(.monochrome)
            case "invert":
                edits.append(.invert)
            default:
                throw StudioToolError("不支持的 operation：\(kind)")
            }
        }
        return edits
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, -1), 1)
    }

    private static func number(_ raw: Any?) -> Double? {
        switch raw {
        case let value as Double: return value
        case let value as Int: return Double(value)
        case let value as NSNumber: return value.doubleValue
        case let value as String: return Double(value)
        default: return nil
        }
    }
}

// MARK: - remove_background

struct RemoveBackgroundTool: SuperAgentTool, @unchecked Sendable {
    let name = "remove_background"

    private let model: ImageStudioModel

    init(model: ImageStudioModel) {
        self.model = model
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return "识别当前图片的主体（人物、物体等）并去除背景，得到透明底的 PNG。识别不到主体时会返回失败。"
        case .english:
            return "Detect the main subject in the current image and remove the background, producing a transparent PNG. Fails when no subject is detected."
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [String: Any](),
            "required": [String](),
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "去除图片背景"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .low
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        try await MainActor.run { () -> String in
            guard model.removeBackground() else {
                throw StudioToolError(model.statusMessage)
            }
            return "已识别主体并去除背景，当前共 \(model.editCount) 步编辑。"
        }
    }
}

// MARK: - undo_edit

struct UndoEditTool: SuperAgentTool, @unchecked Sendable {
    let name = "undo_edit"

    private let model: ImageStudioModel

    init(model: ImageStudioModel) {
        self.model = model
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return "撤销上一步编辑（包括抠图）。用户说“撤销”“退回一步”时使用。"
        case .english:
            return "Undo the last edit step (including background removal). Use when the user says \"undo\" or \"go back one step\"."
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [String: Any](),
            "required": [String](),
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "撤销上一步"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .low
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        try await MainActor.run { () -> String in
            guard model.undo() else {
                throw StudioToolError(model.statusMessage)
            }
            return "已撤销上一步，当前剩 \(model.editCount) 步编辑。"
        }
    }
}

// MARK: - reset_image

struct ResetImageTool: SuperAgentTool, @unchecked Sendable {
    let name = "reset_image"

    private let model: ImageStudioModel

    init(model: ImageStudioModel) {
        self.model = model
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return "把图片还原到原图，清空所有编辑。用户说“还原”“恢复原图”时使用。"
        case .english:
            return "Restore the original image and clear all edits. Use when the user says \"reset\" or \"revert to original\"."
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [String: Any](),
            "required": [String](),
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "还原到原图"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .low
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        try await MainActor.run { () -> String in
            guard model.reset() else {
                throw StudioToolError(model.statusMessage)
            }
            return "已还原到原图，编辑栈已清空。"
        }
    }
}

// MARK: - export_image

struct ExportImageTool: SuperAgentTool, @unchecked Sendable {
    let name = "export_image"

    private let model: ImageStudioModel

    init(model: ImageStudioModel) {
        self.model = model
    }

    func description(for language: LanguagePreference) -> String {
        switch language {
        case .chinese:
            return "把当前编辑结果导出为 PNG，保存到 Quill 的导出目录，并返回完整路径。用户说“导出”“保存图片”时使用。"
        case .english:
            return "Export the current edited result as a PNG into Quill's export folder and return the full path. Use when the user says \"export\" or \"save the image\"."
        }
    }

    func inputSchema(for language: LanguagePreference) -> [String: Any] {
        [
            "type": "object",
            "properties": [String: Any](),
            "required": [String](),
        ]
    }

    func displayDescription(for arguments: [String: ToolArgument]) -> String {
        "导出当前图片"
    }

    func permissionRiskLevel(arguments: [String: ToolArgument]) -> CommandRiskLevel {
        .low
    }

    var executionCapability: ToolExecutionCapability { .serialSideEffect }

    func execute(arguments: [String: ToolArgument]) async throws -> String {
        try await MainActor.run { () -> String in
            let url = try model.makeExportURL()
            guard model.export(to: url) else {
                throw StudioToolError(model.statusMessage)
            }
            return "已导出 PNG：\(url.path)"
        }
    }
}
