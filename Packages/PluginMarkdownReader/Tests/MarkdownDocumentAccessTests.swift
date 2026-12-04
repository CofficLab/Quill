import Foundation
import Testing
@testable import PluginMarkdownReader

@Suite("MarkdownDocumentAccess")
@MainActor
struct MarkdownDocumentAccessTests {

    // MARK: - Helpers

    private struct Fixture {
        let workspace: TemporaryWorkspace
        let model: MarkdownReaderModel
        let access: MarkdownDocumentAccess
        let backupDirectory: URL
    }

    private func makeFixture(recents: String? = nil) throws -> Fixture {
        let workspace = try TemporaryWorkspace()
        let model = MarkdownReaderModel(recentsFileURL: recents.map { workspace.url($0) })
        let backupDirectory = workspace.url("backups")
        let access = MarkdownDocumentAccess(model: model, backupDirectory: backupDirectory)
        return Fixture(
            workspace: workspace,
            model: model,
            access: access,
            backupDirectory: backupDirectory
        )
    }

    @discardableResult
    private func openDocument(
        _ fixture: Fixture,
        text: String = "alpha\nbeta",
        name: String = "doc.md"
    ) throws -> URL {
        let url = try fixture.workspace.write(text, to: name)
        #expect(fixture.model.open(url))
        return url
    }

    private func expectAccessError(
        _ expectedDescription: String,
        _ operation: () throws -> Void
    ) {
        do {
            try operation()
            Issue.record("期望抛出 AccessError(\(expectedDescription))，但没有抛出错误")
        } catch let error as MarkdownDocumentAccess.AccessError {
            #expect(error.errorDescription == expectedDescription)
        } catch {
            Issue.record("期望 AccessError，实际为 \(error)")
        }
    }

    // MARK: - 快照

    @Test("没有打开文档时快照为空")
    func snapshotIsNilWithoutDocument() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        #expect(fixture.access.snapshot() == nil)
    }

    @Test("快照镜像当前文档的路径、正文与修改时间")
    func snapshotMirrorsActiveDocument() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try openDocument(fixture, text: "alpha\nbeta")
        let snapshot = try #require(fixture.access.snapshot())

        #expect(snapshot.url == standardizedURL(url))
        #expect(snapshot.text == "alpha\nbeta")
        #expect(snapshot.modifiedAt == fixture.model.activeDocument?.diskModifiedAt)
        #expect(snapshot.lineCount == 2)
    }

    @Test("空正文的行数为 0")
    func snapshotLineCountIsZeroForEmptyText() {
        let snapshot = MarkdownDocumentAccess.Snapshot(
            url: URL(fileURLWithPath: "/tmp/empty.md"),
            text: "",
            modifiedAt: nil
        )
        #expect(snapshot.lineCount == 0)
    }

    @Test("没有修改时间时快照的修改时间为空")
    func snapshotKeepsNilModificationDate() {
        let snapshot = MarkdownDocumentAccess.Snapshot(
            url: URL(fileURLWithPath: "/tmp/nil.md"),
            text: "x",
            modifiedAt: nil
        )
        #expect(snapshot.modifiedAt == nil)
        #expect(snapshot.lineCount == 1)
    }

    // MARK: - 错误文案

    @Test("每种访问错误都有面向用户的文案")
    func errorDescriptionsCoverEveryCase() {
        #expect(
            MarkdownDocumentAccess.AccessError.noDocument.errorDescription
                == "当前没有打开的 Markdown 文档。请先在 Quill 中打开一个 Markdown 文件。"
        )
        #expect(
            MarkdownDocumentAccess.AccessError.unchanged.errorDescription
                == "新内容与当前文档完全一致，未写入。"
        )
        #expect(
            MarkdownDocumentAccess.AccessError.tooLarge(limit: 2 * 1024 * 1024).errorDescription
                == "文档超过 2048 KB 的写入上限，拒绝整体替换。"
        )
        #expect(
            MarkdownDocumentAccess.AccessError.externalChange(modifiedAt: nil).errorDescription
                == "文件在阅读器之外被修改过，已拒绝写入以免覆盖外部改动。请提示用户重新加载后再试。"
        )
        #expect(
            MarkdownDocumentAccess.AccessError.writeFailed("磁盘已满").errorDescription
                == "写入失败：磁盘已满"
        )
    }

    // MARK: - 整体替换

    @Test("没有打开文档时拒绝替换")
    func replaceThrowsWhenNoDocumentIsOpen() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        expectAccessError("当前没有打开的 Markdown 文档。请先在 Quill 中打开一个 Markdown 文件。") {
            _ = try fixture.access.replaceDocument(with: "new")
        }
    }

    @Test("内容与当前文档一致时拒绝写入")
    func replaceRejectsIdenticalContent() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try openDocument(fixture, text: "same")
        expectAccessError("新内容与当前文档完全一致，未写入。") {
            _ = try fixture.access.replaceDocument(with: "same")
        }
    }

    @Test("超过 2 MB 的内容被拒绝")
    func replaceRejectsOversizedContent() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try openDocument(fixture, text: "small")
        let oversized = String(repeating: "a", count: 2 * 1024 * 1024 + 1)

        expectAccessError("文档超过 2048 KB 的写入上限，拒绝整体替换。") {
            _ = try fixture.access.replaceDocument(with: oversized)
        }
        #expect(fixture.model.activeDocument?.text == "small")
    }

    @Test("恰好 2 MB 的内容可以通过大小校验")
    func replaceAcceptsContentAtTheLimit() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try openDocument(fixture, text: "small")
        let atLimit = String(repeating: "a", count: 2 * 1024 * 1024)

        let message = try fixture.access.replaceDocument(with: atLimit)
        #expect(message.contains("已写入 doc.md"))
    }

    @Test("文件在阅读器之外被修改时拒绝写入")
    func replaceRejectsExternallyModifiedFile() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try openDocument(fixture, text: "alpha")
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: 3600)],
            ofItemAtPath: url.path
        )

        do {
            _ = try fixture.access.replaceDocument(with: "beta")
            Issue.record("期望抛出 externalChange")
        } catch let error as MarkdownDocumentAccess.AccessError {
            guard case .externalChange(let modifiedAt) = error else {
                Issue.record("期望 externalChange，实际为 \(error)")
                return
            }
            #expect(modifiedAt != nil)
        }
        let onDisk = try String(contentsOf: url, encoding: .utf8)
        #expect(onDisk == "alpha")
    }

    @Test("写入成功时落盘、备份并刷新模型")
    func replaceWritesBacksUpAndReloads() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try openDocument(fixture, text: "alpha\nbeta")
        let message = try fixture.access.replaceDocument(with: "one\ntwo\nthree")

        #expect(message.hasPrefix("已写入 doc.md：3 行 / 13 字符。原文已备份为 "))
        #expect(message.hasSuffix("。"))

        let onDisk = try String(contentsOf: url, encoding: .utf8)
        #expect(onDisk == "one\ntwo\nthree")
        #expect(fixture.model.activeDocument?.text == "one\ntwo\nthree")

        let backups = try FileManager.default.contentsOfDirectory(
            at: fixture.backupDirectory,
            includingPropertiesForKeys: nil
        )
        #expect(backups.count == 1)
        let backup = try #require(backups.first)
        #expect(backup.lastPathComponent.hasSuffix("-doc.md.bak"))
        let backupText = try String(contentsOf: backup, encoding: .utf8)
        #expect(backupText == "alpha\nbeta")
    }

    @Test("空正文写入后的行数为 0")
    func replaceReportsZeroLinesForEmptyContent() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try openDocument(fixture, text: "alpha")
        let message = try fixture.access.replaceDocument(with: "")
        #expect(message.hasPrefix("已写入 doc.md：0 行 / 0 字符。"))
    }

    @Test("源文件消失时备份失败并报写入失败")
    func replaceReportsBackupFailureWhenSourceVanishes() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try openDocument(fixture, text: "alpha")
        try FileManager.default.removeItem(at: url)

        do {
            _ = try fixture.access.replaceDocument(with: "beta")
            Issue.record("期望抛出 writeFailed")
        } catch let error as MarkdownDocumentAccess.AccessError {
            guard case .writeFailed(let reason) = error else {
                Issue.record("期望 writeFailed，实际为 \(error)")
                return
            }
            #expect(reason.contains("备份失败"))
        }
    }

    @Test("目标目录只读时写入失败")
    func replaceReportsWriteFailureForReadOnlyDirectory() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let directory = fixture.workspace.url("readonly")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = try fixture.workspace.write("alpha", to: "readonly/doc.md")
        #expect(fixture.model.open(url))

        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: directory.path
            )
        }

        do {
            _ = try fixture.access.replaceDocument(with: "beta")
            Issue.record("期望抛出 writeFailed")
        } catch let error as MarkdownDocumentAccess.AccessError {
            guard case .writeFailed(let reason) = error else {
                Issue.record("期望 writeFailed，实际为 \(error)")
                return
            }
            #expect(reason.isEmpty == false)
        }
        #expect(fixture.model.activeDocument?.text == "alpha")
    }

    // MARK: - 备份

    @Test("同名备份会被原文覆盖而不是报错")
    func replacesExistingBackupWithSameName() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        let url = try openDocument(fixture, text: "v0")
        try FileManager.default.createDirectory(
            at: fixture.backupDirectory,
            withIntermediateDirectories: true
        )

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"

        var expected = "v0"
        var hit = false
        for _ in 0..<20 {
            let stamp = formatter.string(from: Date())
            let destination = fixture.backupDirectory
                .appendingPathComponent("\(stamp)-\(url.lastPathComponent).bak")
            try? FileManager.default.removeItem(at: destination)
            try Data("stale".utf8).write(to: destination)

            let next = expected + "\nnext"
            _ = try fixture.access.replaceDocument(with: next)

            let content = try String(contentsOf: destination, encoding: .utf8)
            if content == expected {
                hit = true
                break
            }
            expected = next
        }

        #expect(hit)
    }

    @Test("备份目录只保留最新的 15 份")
    func pruneKeepsNewestFifteenBackups() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try openDocument(fixture, text: "alpha")
        try FileManager.default.createDirectory(
            at: fixture.backupDirectory,
            withIntermediateDirectories: true
        )

        let base = Date(timeIntervalSinceNow: -3600)
        for index in 0..<20 {
            let stale = fixture.backupDirectory
                .appendingPathComponent(String(format: "old-%02d.bak", index))
            try Data("stale".utf8).write(to: stale)
            try FileManager.default.setAttributes(
                [.modificationDate: base.addingTimeInterval(Double(index) * 60)],
                ofItemAtPath: stale.path
            )
        }

        _ = try fixture.access.replaceDocument(with: "beta")

        let entries = try FileManager.default.contentsOfDirectory(
            at: fixture.backupDirectory,
            includingPropertiesForKeys: nil
        )
        let names = Set(entries.map(\.lastPathComponent))
        #expect(names.count == 15)
        #expect(names.contains("old-00.bak") == false)
        #expect(names.contains("old-05.bak") == false)
        #expect(names.contains("old-06.bak"))
        #expect(names.contains("old-19.bak"))
    }

    @Test("备份目录被同名文件占用时报写入失败")
    func backupDirectoryBlockedByFile() throws {
        let fixture = try makeFixture()
        defer { fixture.workspace.destroy() }

        _ = try openDocument(fixture, text: "alpha")
        try Data("not a directory".utf8).write(to: fixture.backupDirectory)

        do {
            _ = try fixture.access.replaceDocument(with: "beta")
            Issue.record("期望抛出 writeFailed")
        } catch let error as MarkdownDocumentAccess.AccessError {
            guard case .writeFailed(let reason) = error else {
                Issue.record("期望 writeFailed，实际为 \(error)")
                return
            }
            #expect(reason.contains("备份失败"))
        }
    }
}
