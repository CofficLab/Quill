import DocxKit
import Foundation
import XCTest

@testable import PluginDocxEditor

/// 覆盖 `DocxEditorModel.swift`：扩展名门禁、`.doc` 转换、文档集合生命周期、
/// 最近列表持久化与 `modificationDate(of:)`。
///
/// 不调用 `exportActiveDocumentAsPDF()`（会弹 NSSavePanel）。
@MainActor
final class DocxEditorModelCoverageTests: XCTestCase {

    private func makeModel(
        in directory: URL,
        recentsFileURL: URL? = nil
    ) -> DocxEditorModel {
        DocxEditorModel(
            recentsFileURL: recentsFileURL,
            conversionDirectory: directory.appendingPathComponent("converted", isDirectory: true)
        )
    }

    // MARK: - Static surface

    func testSupportedExtensionsAndModificationDate() throws {
        XCTAssertEqual(DocxEditorModel.supportedExtensions, ["docx", "docm", "doc"])

        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertNil(
            DocxEditorModel.modificationDate(of: directory.appendingPathComponent("nope.docx"))
        )

        let url = try DocxTestSupport.writeDocx(in: directory)
        XCTAssertNotNil(DocxEditorModel.modificationDate(of: url))
    }

    // MARK: - Document derived properties

    func testDocumentDerivedProperties() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }

        let plain = DocxEditorModel.Document(
            url: directory.appendingPathComponent("report.docx"),
            originalURL: nil,
            paragraphs: [],
            outline: [],
            diskModifiedAt: nil,
            trackChangesEnabled: false
        )
        XCTAssertEqual(plain.id, plain.url)
        XCTAssertFalse(plain.isConvertedCopy)
        XCTAssertEqual(plain.title, "report")
        XCTAssertEqual(plain.displayPath, directory.path)

        let converted = DocxEditorModel.Document(
            url: directory.appendingPathComponent("converted/legacy.docx"),
            originalURL: directory.appendingPathComponent("legacy.doc"),
            paragraphs: [],
            outline: [],
            diskModifiedAt: nil,
            trackChangesEnabled: true
        )
        XCTAssertTrue(converted.isConvertedCopy)
        XCTAssertEqual(converted.title, "legacy")
        XCTAssertEqual(converted.displayPath, directory.appendingPathComponent("converted").path)
    }

    // MARK: - Opening

    func testOpenRejectsUnsupportedAndAcceptsUppercaseExtensions() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let unsupported = directory.appendingPathComponent("note.txt")
        try Data("hello".utf8).write(to: unsupported)
        XCTAssertFalse(model.open(unsupported))
        XCTAssertTrue(model.documents.isEmpty)
        XCTAssertFalse(model.hasDocuments)

        let uppercase = try DocxTestSupport.writeDocx(in: directory, name: "SHOUT.DOCX")
        XCTAssertTrue(model.open(uppercase))
        XCTAssertEqual(model.documents.count, 1)
        XCTAssertTrue(model.hasDocuments)
    }

    func testOpenReportsUnreadableFile() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let broken = directory.appendingPathComponent("broken.docx")
        try Data("not a zip".utf8).write(to: broken)

        XCTAssertFalse(model.open(broken))
        XCTAssertEqual(model.lastErrorMessage, "无法读取 broken.docx")
        XCTAssertTrue(model.documents.isEmpty)
    }

    func testOpenConvertsLegacyDocAndMarksConvertedCopy() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let legacy = try DocxTestSupport.makeLegacyDoc(in: directory)
        XCTAssertTrue(model.open(legacy), model.lastErrorMessage ?? "")

        let document = try XCTUnwrap(model.activeDocument)
        XCTAssertTrue(document.isConvertedCopy)
        XCTAssertEqual(document.originalURL?.lastPathComponent, "legacy.doc")
        XCTAssertEqual(document.url.pathExtension, "docx")
        XCTAssertEqual(document.title, "legacy")
        XCTAssertNil(model.lastErrorMessage)
        // 最近列表记的是用户打开的那个 .doc。
        XCTAssertEqual(model.recentFiles.first?.lastPathComponent, "legacy.doc")
    }

    func testOpenReportsLegacyConversionFailure() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        // 源文件不存在 → textutil 非零退出 → ConversionError.failed。
        let missing = directory.appendingPathComponent("missing.doc")

        XCTAssertFalse(model.open(missing))
        XCTAssertNotNil(model.lastErrorMessage)
        XCTAssertTrue(model.documents.isEmpty)
    }

    func testReopeningSameFileUpdatesInPlace() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)
        let url = try DocxTestSupport.writeDocx(in: directory)

        XCTAssertTrue(model.open(url))
        XCTAssertTrue(model.open(url))
        XCTAssertEqual(model.documents.count, 1)
        XCTAssertEqual(model.recentFiles.count, 1)
    }

    // MARK: - Activation / closing

    func testActivateSwitchesOrOpens() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let first = try DocxTestSupport.writeDocx(in: directory, name: "a.docx")
        let second = try DocxTestSupport.writeDocx(in: directory, name: "b.docx")
        XCTAssertTrue(model.open(first))
        XCTAssertTrue(model.open(second))
        XCTAssertEqual(model.activeDocument?.url, second)

        model.activate(first)
        XCTAssertEqual(model.activeDocumentID, first)

        // 未打开过的 URL → 走 open 分支。
        let third = try DocxTestSupport.writeDocx(in: directory, name: "c.docx")
        model.activate(third)
        XCTAssertEqual(model.documents.count, 3)
        XCTAssertEqual(model.activeDocumentID, third)
    }

    func testActiveDocumentFallsBackWhenIDIsStale() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)
        let url = try DocxTestSupport.writeDocx(in: directory)
        XCTAssertTrue(model.open(url))

        model.activeDocumentID = directory.appendingPathComponent("ghost.docx")
        XCTAssertEqual(model.activeDocument?.url, url)
    }

    func testClosePicksSuccessorOrLastDocument() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let a = try DocxTestSupport.writeDocx(in: directory, name: "a.docx")
        let b = try DocxTestSupport.writeDocx(in: directory, name: "b.docx")
        let c = try DocxTestSupport.writeDocx(in: directory, name: "c.docx")
        for url in [a, b, c] {
            XCTAssertTrue(model.open(url))
        }

        // 未打开的 URL：什么都不做。
        model.close(directory.appendingPathComponent("ghost.docx"))
        XCTAssertEqual(model.documents.count, 3)

        // 关掉非当前文档：activeDocumentID 不变。
        model.activeDocumentID = b
        model.close(a)
        XCTAssertEqual(model.documents.count, 2)
        XCTAssertEqual(model.activeDocumentID, b)

        // 关掉当前文档且后面还有文档：后继顶上。
        model.close(b)
        XCTAssertEqual(model.activeDocumentID, c)

        // 关掉最后剩下的一个：activeDocumentID 变 nil。
        model.close(c)
        XCTAssertTrue(model.documents.isEmpty)
        XCTAssertNil(model.activeDocumentID)
        XCTAssertNil(model.activeDocument)
    }

    func testClosingLastDocumentFallsBackToPrevious() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        let a = try DocxTestSupport.writeDocx(in: directory, name: "a.docx")
        let b = try DocxTestSupport.writeDocx(in: directory, name: "b.docx")
        XCTAssertTrue(model.open(a))
        XCTAssertTrue(model.open(b))

        // 关掉集合里的最后一项且它正处于激活态 → documents[index] 越界 → 取 last。
        model.activeDocumentID = b
        model.close(b)
        XCTAssertEqual(model.activeDocumentID, a)
    }

    // MARK: - Reload

    func testReloadUpdatesParagraphsAndReportsFailures() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)
        let url = try DocxTestSupport.writeDocx(in: directory)
        XCTAssertTrue(model.open(url))

        XCTAssertFalse(model.reload(url: directory.appendingPathComponent("ghost.docx")))

        // 磁盘上换成另一份内容，再 reload。
        try DocxTestSupport.makeDocx(
            document: DocxTestSupport.plainDocumentXML
                .replacingOccurrences(of: "第一段", with: "改过的第一段")
        ).write(to: url)
        XCTAssertTrue(model.reload(url: url))
        XCTAssertEqual(model.activeDocument?.paragraphs.first?.text, "改过的第一段")
        XCTAssertNil(model.lastErrorMessage)

        // 磁盘上换成坏文件：reload 失败并留下错误信息。
        try Data("broken".utf8).write(to: url)
        XCTAssertFalse(model.reload(url: url))
        XCTAssertEqual(model.lastErrorMessage, "重新读取失败：fixture.docx")
    }

    func testReloadActiveDocument() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        XCTAssertFalse(model.reloadActiveDocument(), "没有文档时应返回 false")

        let url = try DocxTestSupport.writeDocx(in: directory)
        XCTAssertTrue(model.open(url))
        XCTAssertTrue(model.reloadActiveDocument())

        model.activeDocumentID = nil
        XCTAssertFalse(model.reloadActiveDocument())
    }

    // MARK: - Recents

    func testRecentsPersistFilterAndDedupe() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let recentsFile = directory.appendingPathComponent("state/recent-files.json")

        let first = try DocxTestSupport.writeDocx(in: directory, name: "a.docx")
        let second = try DocxTestSupport.writeDocx(in: directory, name: "b.docx")

        let model = makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertTrue(model.open(first))
        XCTAssertTrue(model.open(second))
        XCTAssertTrue(model.open(first))
        XCTAssertEqual(model.recentFiles, [first, second])

        // 重新建一个模型：读回持久化的列表。
        let reloaded = makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertEqual(reloaded.recentFiles, [first, second])

        // 删掉一个文件后再读：不存在项被过滤。
        try FileManager.default.removeItem(at: second)
        let filtered = makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertEqual(filtered.recentFiles, [first])

        // removeRecent 立刻落盘。
        filtered.removeRecent(first)
        XCTAssertTrue(filtered.recentFiles.isEmpty)
        let afterRemoval = makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertTrue(afterRemoval.recentFiles.isEmpty)
    }

    func testRecentsIgnoreCorruptJSON() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let recentsFile = directory.appendingPathComponent("recent-files.json")
        try Data("{ not json".utf8).write(to: recentsFile)

        let model = makeModel(in: directory, recentsFileURL: recentsFile)
        XCTAssertTrue(model.recentFiles.isEmpty)
    }

    func testRecentsAreCappedAtTwelve() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory)

        var urls: [URL] = []
        for index in 1...15 {
            let url = try DocxTestSupport.writeDocx(in: directory, name: "doc-\(index).docx")
            urls.append(url)
            XCTAssertTrue(model.open(url))
        }

        XCTAssertEqual(model.recentFiles.count, 12)
        XCTAssertEqual(model.recentFiles.first, urls.last)
        XCTAssertEqual(model.recentFiles.last, urls[3])
    }

    func testRecentsStayInMemoryWithoutRecentsFileURL() throws {
        let directory = try DocxTestSupport.makeDirectory("DocxModelCoverage")
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = makeModel(in: directory, recentsFileURL: nil)

        let url = try DocxTestSupport.writeDocx(in: directory)
        XCTAssertTrue(model.open(url))
        XCTAssertEqual(model.recentFiles, [url])

        model.removeRecent(url)
        XCTAssertTrue(model.recentFiles.isEmpty)
    }
}
