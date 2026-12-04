import Foundation
import KernelCore
import XCTest

@testable import PluginImageStudio

import ProviderActivityBar
import ProviderExternalFile
import ProviderStorage
import ProviderToolManager

/// 覆盖 `ImageStudioPlugin.swift` 的生命周期：装配 Provider → onBoot → 入口激活/失活
/// → 外部文件分发 → onShutdown。
///
/// 全部使用各 Provider 的默认实现，数据根目录指向临时目录；
/// 不注册 ContentView / ChatSection / RootView / RailView，激活路径全部走可选链，
/// 不会创建任何窗口或面板。
@MainActor
final class ImageStudioPluginLifecycleTests: XCTestCase {

    private struct Harness {
        let kernel: KernelCoreContainer
        let root: URL
        let activityBar: DefaultActivityBarProviding
        let toolManager: DefaultToolManagerProviding
        let recents: DefaultRecentDocumentsProviding
        let externalFiles: DefaultExternalFileOpening
    }

    private func makeHarness() throws -> Harness {
        let root = try ImageStudioTestSupport.makeDirectory("StudioPluginLifecycle")
        let kernel = KernelCoreContainer()
        let storage = DefaultStorageProvider(dataRootDirectory: root)
        let activityBar = DefaultActivityBarProviding()
        let toolManager = DefaultToolManagerProviding()
        let recents = DefaultRecentDocumentsProviding()
        let externalFiles = DefaultExternalFileOpening()

        try kernel.registerProvider((any StorageProviding).self, storage)
        try kernel.registerProvider((any ActivityBarProviding).self, activityBar)
        try kernel.registerProvider((any ToolManagerProviding).self, toolManager)
        try kernel.registerProvider((any RecentDocumentsProviding).self, recents)
        try kernel.registerProvider((any ExternalFileOpening).self, externalFiles)

        return Harness(
            kernel: kernel,
            root: root,
            activityBar: activityBar,
            toolManager: toolManager,
            recents: recents,
            externalFiles: externalFiles
        )
    }

    func testPluginMetadata() {
        let plugin = ImageStudioPlugin()
        XCTAssertEqual(plugin.id, "com.coffic.quill.plugin.image-studio")
        XCTAssertEqual(plugin.order, 120)
        XCTAssertEqual(plugin.metadata.id, plugin.id)
        XCTAssertEqual(plugin.metadata.name, "Image Studio")
        XCTAssertEqual(plugin.metadata.version, "1.0.0")
        XCTAssertFalse(plugin.metadata.description.isEmpty)
        XCTAssertEqual(
            ImageStudioPlugin.activityBarItemID,
            "com.coffic.quill.plugin.image-studio.entry"
        )
        XCTAssertFalse(ImageStudioPlugin.supportedFileExtensions.isEmpty)
        XCTAssertTrue(ImageStudioPlugin.supportedFileExtensions.contains("png"))
    }

    func testBootRegistersSixToolsAndEntry() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = ImageStudioPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        XCTAssertEqual(
            harness.toolManager.allTools().map(\.name).sorted(),
            [
                "edit_image", "export_image", "get_image_state",
                "remove_background", "reset_image", "undo_edit",
            ]
        )
        XCTAssertTrue(
            harness.activityBar.items.contains { $0.id == ImageStudioPlugin.activityBarItemID }
        )

        try plugin.onReady(kernel: harness.kernel)
        try plugin.onShutdown(kernel: harness.kernel)

        XCTAssertTrue(harness.toolManager.allTools().isEmpty)
        XCTAssertTrue(harness.activityBar.items.isEmpty)
        XCTAssertTrue(harness.recents.items.isEmpty)
    }

    func testActivationAndDeactivationCycle() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let plugin = ImageStudioPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        harness.activityBar.activateItem(id: nil)
        XCTAssertNil(harness.activityBar.activeItemID)
        harness.activityBar.activateItem(id: ImageStudioPlugin.activityBarItemID)
        XCTAssertEqual(harness.activityBar.activeItemID, ImageStudioPlugin.activityBarItemID)

        try plugin.onShutdown(kernel: harness.kernel)
    }

    func testExternalFileOpeningAcceptsImagesAndRejectsOthers() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.root) }

        let image = try ImageStudioTestSupport.writePNG(in: harness.root, name: "note.png")
        let text = harness.root.appendingPathComponent("note.txt")
        try Data("nope".utf8).write(to: text)
        let unknownExtension = harness.root.appendingPathComponent("note.qqq")
        try Data("nope".utf8).write(to: unknownExtension)

        let plugin = ImageStudioPlugin()
        try plugin.onBoot(kernel: harness.kernel)

        XCTAssertTrue(harness.externalFiles.open(image))
        XCTAssertEqual(harness.recents.items.count, 1)
        XCTAssertEqual(harness.recents.items.first?.url.lastPathComponent, "note.png")
        XCTAssertEqual(harness.activityBar.activeItemID, ImageStudioPlugin.activityBarItemID)

        XCTAssertFalse(harness.externalFiles.open(text))
        XCTAssertFalse(harness.externalFiles.open(unknownExtension))

        try plugin.onShutdown(kernel: harness.kernel)
        XCTAssertTrue(harness.recents.items.isEmpty)
        XCTAssertFalse(harness.externalFiles.open(image), "onShutdown 后处理器应注销")
    }

    func testBootWithoutProvidersStillSucceeds() throws {
        let root = try ImageStudioTestSupport.makeDirectory("StudioPluginBare")
        defer { try? FileManager.default.removeItem(at: root) }
        let kernel = KernelCoreContainer()

        let plugin = ImageStudioPlugin()
        try plugin.onBoot(kernel: kernel)
        try plugin.onReady(kernel: kernel)
        try plugin.onShutdown(kernel: kernel)
    }
}
