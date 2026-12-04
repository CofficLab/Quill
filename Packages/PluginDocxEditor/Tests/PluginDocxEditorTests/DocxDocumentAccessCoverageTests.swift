import DocxKit
import Foundation
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `DocxDocumentAccess.swift`：`AccessError` 文案、`snapshot()`、
/// `mutate` 的外部改动 / 重载失败 / 写回失败 / 成功路径，以及备份裁剪与覆盖。
@MainActor
final class DocxDocumentAccessCoverageTests: XCTestCase {

    private func makeFixture(
        in directory: URL,
        name: String = "fixture.docx"
    ) throws -> (URL, DocxEditorModel, DocxDocumentAccess, URL) {
        let url = try DocxTestSupport.writeDocx(in: directory, name: name)
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        XCTAssertTrue(model.open(url))
        let backups = directory.appendingPathComponent("backups", isDirectory: true)
        let access = DocxDocumentAccess(model: model, backupDirectory: backups)
        return (url, model, access, backups)
    }

    // MARK: - Errors

    func testAccessErrorDescriptions() {
        XCTAssertEqual(
            DocxDocumentAccess.AccessError.noDocument.errorDescription,
            "当前没有打开的 Word 文档。请先在 Quill 中打开一个 Word 文档（.docx / .docm / .doc）。"
        )
        XCTAssertEqual(
            DocxDocumentAccess.AccessError.externalChange.errorDescription,
            "文件在编辑器之外被修改过，已拒绝写入以免覆盖外部改动。请提示用户重新载入后再试。"
        )
        XCTAssertEqual(
            DocxDocumentAccess.AccessError.invalidArgument("缺少 index").errorDescription,
            "参数无效：缺少 index"
        )
        XCTAssertEqual(
            DocxDocumentAccess.AccessError.writeFailed("磁盘满").errorDescription,
            "写入失败：磁盘满"
        )
    }

    // MARK: - Snapshot

    func testSnapshotIsNilWithoutDocument() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true)
        )
        XCTAssertNil(access.snapshot())
    }

    func testSnapshotMirrorsActiveDocument() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access, _) = try makeFixture(in: directory)

        let snapshot = try XCTUnwrap(access.snapshot())
        XCTAssertEqual(snapshot.url.lastPathComponent, "fixture.docx")
        XCTAssertEqual(snapshot.paragraphs.map(\.text), ["第一段", "第二段", "第三段"])
        XCTAssertTrue(snapshot.outline.isEmpty)
        XCTAssertNotNil(snapshot.modifiedAt)
        XCTAssertFalse(snapshot.trackChangesEnabled)
        XCTAssertFalse(snapshot.isConvertedCopy)
    }

    // MARK: - Mutate

    func testMutateThrowsWithoutDocument() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = DocxEditorModel(
            recentsFileURL: nil,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
        let access = DocxDocumentAccess(
            model: model,
            backupDirectory: directory.appendingPathComponent("backups", isDirectory: true)
        )

        XCTAssertThrowsError(try access.mutate { _ in "x" }) { error in
            guard case DocxDocumentAccess.AccessError.noDocument = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testMutateRejectsExternalChange() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access, _) = try makeFixture(in: directory)

        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(3600)],
            ofItemAtPath: url.path
        )

        XCTAssertThrowsError(try access.mutate { _ in "x" }) { error in
            guard case DocxDocumentAccess.AccessError.externalChange = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testMutateReportsReloadFailure() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access, _) = try makeFixture(in: directory)

        // 破坏磁盘内容但把修改时间拨回原值：外部改动检查放行，重载阶段失败。
        let original = try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]
        try Data("definitely not a docx".utf8).write(to: url)
        if let original {
            try FileManager.default.setAttributes(
                [.modificationDate: original],
                ofItemAtPath: url.path
            )
        }

        XCTAssertThrowsError(try access.mutate { _ in "x" }) { error in
            guard case DocxDocumentAccess.AccessError.writeFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testMutateReportsSaveFailure() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, _, access, _) = try makeFixture(in: directory)

        // 在操作里把目标路径换成目录：重载已成功，写回阶段必然失败。
        XCTAssertThrowsError(
            try access.mutate { _ in
                try FileManager.default.removeItem(at: url)
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                return "x"
            }
        ) { error in
            guard case DocxDocumentAccess.AccessError.writeFailed = error else {
                return XCTFail("实际错误：\(error)")
            }
        }
    }

    func testMutateWritesBackAndReloadsModel() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (url, model, access, backups) = try makeFixture(in: directory)

        let message = try access.mutate { document in
            try document.replaceParagraphText(at: 1, with: "改写后")
            return "已改写。"
        }

        XCTAssertTrue(message.hasPrefix("已改写。"), message)
        XCTAssertTrue(message.contains("（原文已备份为 "), message)
        XCTAssertTrue(message.hasSuffix("）"), message)

        XCTAssertEqual(model.activeDocument?.paragraphs.map(\.text), ["改写后", "第二段", "第三段"])
        XCTAssertEqual(try DocxDocument(contentsOf: url).paragraphs.map(\.text), ["改写后", "第二段", "第三段"])

        let entries = try FileManager.default.contentsOfDirectory(
            at: backups,
            includingPropertiesForKeys: nil
        )
        XCTAssertEqual(entries.count, 1)
        XCTAssertTrue(entries[0].lastPathComponent.hasSuffix("-fixture.docx.bak"))
    }

    func testMutatePropagatesOperationError() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access, _) = try makeFixture(in: directory)

        XCTAssertThrowsError(
            try access.mutate { _ -> String in
                throw DocxError.paragraphOutOfRange(index: 9, count: 3)
            }
        ) { error in
            XCTAssertEqual(error as? DocxError, .paragraphOutOfRange(index: 9, count: 3))
        }
    }

    // MARK: - Backups

    func testBackupsArePrunedToFifteen() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access, backups) = try makeFixture(in: directory)

        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        for index in 0..<20 {
            let name = String(format: "20200101-%06d-fixture.docx.bak", index)
            try Data("stale-\(index)".utf8).write(to: backups.appendingPathComponent(name))
        }

        _ = try access.mutate { document in
            try document.replaceParagraphText(at: 1, with: "裁剪")
            return "ok"
        }

        let entries = try FileManager.default.contentsOfDirectory(
            at: backups,
            includingPropertiesForKeys: nil
        )
        XCTAssertEqual(entries.count, 15)
    }

    func testBackupOverwritesSameNamedDestination() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxAccessCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let (_, _, access, backups) = try makeFixture(in: directory)

        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        // 预先放好「当前秒 ± 2 秒」范围内所有可能撞名的占位文件。
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let base = Date()
        for offset in -1...2 {
            let stamp = formatter.string(from: base.addingTimeInterval(TimeInterval(offset)))
            let name = "\(stamp)-fixture.docx.bak"
            try Data("placeholder".utf8).write(to: backups.appendingPathComponent(name))
        }

        _ = try access.mutate { document in
            try document.replaceParagraphText(at: 1, with: "覆盖")
            return "ok"
        }

        let entries = try FileManager.default.contentsOfDirectory(
            at: backups,
            includingPropertiesForKeys: nil
        )
        let zipBackups = entries.filter { url in
            (try? Data(contentsOf: url))?.starts(with: Data("PK".utf8)) ?? false
        }
        XCTAssertEqual(zipBackups.count, 1, "同名备份应被覆盖而不是追加")
    }
}
