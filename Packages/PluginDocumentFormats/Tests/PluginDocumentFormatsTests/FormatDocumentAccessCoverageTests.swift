import Foundation
import XCTest

@testable import PluginDocumentFormats

/// 覆盖 `FormatDocumentAccess.swift`：快照、当前 URL、整篇替换的校验链、
/// 结构化改写入口、外部改动检测与备份轮转。
@MainActor
final class FormatDocumentAccessCoverageTests: XCTestCase {

    private func makeDirectory() throws -> URL {
        try FormatTestSupport.makeTemporaryDirectory("FormatAccessCoverage")
    }

    private func makeAccess(
        in directory: URL,
        loader: @escaping (URL) throws -> String = { url in
            try String(contentsOf: url, encoding: .utf8)
        }
    ) -> (FormatDocumentStore, FormatDocumentAccess) {
        let store = FormatDocumentStore(kind: .plainText, recentsFileURL: nil, loader: loader)
        let access = FormatDocumentAccess(
            store: store,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true),
            formatName: "纯文本"
        )
        return (store, access)
    }

    // MARK: - 错误描述

    func testAccessErrorDescriptions() {
        XCTAssertEqual(
            FormatDocumentAccess.AccessError.noDocument(format: "ODT").errorDescription,
            "当前没有打开的 ODT 文档。请先在 Quill 中打开相应文件。"
        )
        XCTAssertEqual(
            FormatDocumentAccess.AccessError.unchanged.errorDescription,
            "新内容与当前文档完全一致，未写入。"
        )
        XCTAssertEqual(
            FormatDocumentAccess.AccessError.tooLarge(limit: 3 * 1024 * 1024).errorDescription,
            "文档超过 3 MB 的写入上限，拒绝整体替换。"
        )
        XCTAssertEqual(
            FormatDocumentAccess.AccessError.externalChange.errorDescription,
            "文件在编辑器之外被修改过，已拒绝写入以免覆盖外部改动。请提示用户重新载入后再试。"
        )
        XCTAssertEqual(
            FormatDocumentAccess.AccessError.writeFailed("磁盘满").errorDescription,
            "写入失败：磁盘满"
        )
    }

    // MARK: - 快照 / 当前 URL

    func testSnapshotAndCurrentURLWithoutDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)

        XCTAssertNil(access.snapshot())
        XCTAssertThrowsError(try access.currentURL()) { error in
            guard case FormatDocumentAccess.AccessError.noDocument(let format) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(format, "纯文本")
        }
        if case FormatDocumentAccess.AccessError.noDocument(let format) = access.noDocumentError() {
            XCTAssertEqual(format, "纯文本")
        } else {
            XCTFail("noDocumentError 必须返回 noDocument")
        }
    }

    func testSnapshotAndCurrentURLWithDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("body", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        let snapshot = try XCTUnwrap(access.snapshot())
        XCTAssertEqual(snapshot.text, "body")
        XCTAssertNotNil(snapshot.modifiedAt)
        XCTAssertEqual(try access.currentURL(), file.resolvingSymlinksInPath().standardizedFileURL)
    }

    // MARK: - replaceWholeText

    func testReplaceWholeTextRejectsMissingDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)

        XCTAssertThrowsError(try access.replaceWholeText(with: "x")) { error in
            guard case FormatDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testReplaceWholeTextRejectsOversizedContent() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("small", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        let oversized = String(repeating: "a", count: 2 * 1024 * 1024 + 1)
        XCTAssertThrowsError(try access.replaceWholeText(with: oversized)) { error in
            guard case FormatDocumentAccess.AccessError.tooLarge(let limit) = error else {
                return XCTFail("实际错误：\(error)")
            }
            XCTAssertEqual(limit, 2 * 1024 * 1024)
        }
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "small")
    }

    func testReplaceWholeTextRejectsExternalChange() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1_000_000)],
            ofItemAtPath: file.path
        )
        XCTAssertThrowsError(try access.replaceWholeText(with: "new")) { error in
            guard case FormatDocumentAccess.AccessError.externalChange = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "old")
    }

    func testReplaceWholeTextReportsWriteFailure() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // 目标文件不存在（loader 不读盘）→ 备份与写入都会失败。
        let ghost = directory.appendingPathComponent("ghost.txt")
        let (store, access) = makeAccess(in: directory, loader: { _ in "ghost" })
        XCTAssertTrue(store.open(ghost))

        XCTAssertThrowsError(try access.replaceWholeText(with: "new")) { error in
            guard case FormatDocumentAccess.AccessError.writeFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testReplaceWholeTextCountsLinesAndBacksUp() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        let message = try access.replaceWholeText(with: "l1\nl2")
        XCTAssertTrue(message.contains("已写入 a.txt：2 行 / 5 字符。"), message)
        XCTAssertTrue(message.contains(".bak"), message)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "l1\nl2")
        XCTAssertEqual(store.activeDocument?.text, "l1\nl2")

        let backups = try FileManager.default.contentsOfDirectory(
            at: directory.appendingPathComponent("backups", isDirectory: true),
            includingPropertiesForKeys: nil
        )
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try String(contentsOf: backups[0], encoding: .utf8), "old")
    }

    func testReplaceWholeTextSkipsExternalCheckWhenDatesAreUnknown() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let ghost = directory.appendingPathComponent("ghost.txt")
        let (store, access) = makeAccess(in: directory, loader: { _ in "ghost" })
        XCTAssertTrue(store.open(ghost))
        XCTAssertNil(store.activeDocument?.diskModifiedAt)

        // expected 为 nil → verifyUnchanged 直接返回；随后备份失败。
        XCTAssertThrowsError(try access.replaceWholeText(with: "new")) { error in
            guard case FormatDocumentAccess.AccessError.writeFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - mutate

    func testMutateRejectsMissingDocument() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, access) = makeAccess(in: directory)

        XCTAssertThrowsError(try access.mutate { _ in "never" }) { error in
            guard case FormatDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testMutateRejectsExternalChangeBeforeRunningOperation() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1_000_000)],
            ofItemAtPath: file.path
        )
        var ran = false
        XCTAssertThrowsError(try access.mutate { _ in
            ran = true
            return "x"
        }) { error in
            guard case FormatDocumentAccess.AccessError.externalChange = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
        XCTAssertFalse(ran, "外部改动时不得执行写入操作")
    }

    func testMutateAppliesOperationReloadsAndAppendsBackupName() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        let message = try access.mutate { url in
            try FormatTestSupport.write("new", to: url)
            return "已改写。"
        }
        XCTAssertTrue(message.hasPrefix("已改写。"), message)
        XCTAssertTrue(message.contains("原文已备份为"), message)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "new")
        XCTAssertEqual(store.activeDocument?.text, "new")
    }

    func testMutateSkipsExternalCheckWhenDiskDateDisappears() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        // 文件被删除 → current modification date 为 nil → 放行，随后备份失败。
        try FileManager.default.removeItem(at: file)
        XCTAssertThrowsError(try access.mutate { _ in "x" }) { error in
            guard case FormatDocumentAccess.AccessError.writeFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    // MARK: - 备份轮转

    func testBackupsArePrunedToFifteen() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        let backups = directory.appendingPathComponent("backups", isDirectory: true)
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        for index in 0..<20 {
            let stale = backups.appendingPathComponent("stale-\(index).bak")
            try FormatTestSupport.write("stale", to: stale)
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSince1970: 1_000 + TimeInterval(index))],
                ofItemAtPath: stale.path
            )
        }

        _ = try access.replaceWholeText(with: "new")
        let remaining = try FileManager.default.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)
        XCTAssertEqual(remaining.count, 15)
        // 最新的 15 个保留：stale-19 … stale-5 加上本次新生成的备份。
        XCTAssertTrue(remaining.contains { $0.lastPathComponent.hasPrefix("stale-19") })
        XCTAssertFalse(remaining.contains { $0.lastPathComponent.hasPrefix("stale-4") })
    }

    func testBackupOverwritesExistingDestinationWithSameName() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try FormatTestSupport.write("old", to: file)
        let (store, access) = makeAccess(in: directory)
        XCTAssertTrue(store.open(file))

        let backups = directory.appendingPathComponent("backups", isDirectory: true)
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let name = "\(formatter.string(from: Date()))-a.txt.bak"
        try FormatTestSupport.write("preexisting", to: backups.appendingPathComponent(name))

        let message = try access.replaceWholeText(with: "new")
        XCTAssertTrue(message.contains(name), message)
        XCTAssertEqual(try String(contentsOf: backups.appendingPathComponent(name), encoding: .utf8), "old")
    }
}
