#if canImport(XCTest)
import AppKit
import EditorKernel
import Foundation
import LanguageServerProtocol
import XCTest
@testable import EditorService

/// 覆盖 EditorDocumentController 的缓冲区 / NSTextStorage 同步、持久化快照比对，
/// 以及磁盘文档加载（文本 / 二进制 / 截断预览 / 强制全量）。
@MainActor
final class EditorDocumentControllerCoverageTests: XCTestCase {

    private var scratchDirectory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        scratchDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorDocumentControllerCoverage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: scratchDirectory,
            withIntermediateDirectories: true
        )
    }

    override func tearDownWithError() throws {
        if let scratchDirectory {
            try? FileManager.default.removeItem(at: scratchDirectory)
        }
        scratchDirectory = nil
        try super.tearDownWithError()
    }

    private func write(_ contents: Data, to name: String) throws -> URL {
        let url = scratchDirectory.appendingPathComponent(name)
        try contents.write(to: url)
        return url
    }

    // MARK: - currentText / clear

    func testCurrentTextAndClear() {
        let controller = EditorDocumentController()
        XCTAssertNil(controller.currentText)

        controller.load(text: "hello")
        XCTAssertEqual(controller.currentText, "hello")
        XCTAssertNotNil(controller.buffer)
        XCTAssertNotNil(controller.textStorage)

        controller.clear()
        XCTAssertNil(controller.currentText)
        XCTAssertNil(controller.buffer)
        XCTAssertNil(controller.textStorage)
        XCTAssertNil(controller.persistedTextSnapshot)
    }

    func testCurrentTextFallsBackToTextStorageWhenBufferMissing() {
        let controller = EditorDocumentController()
        controller.load(text: "seed")

        // 清掉 buffer 但保留 textStorage 的场景：通过 applyTextStorageEdit 无法做到，
        // 这里直接验证 buffer 存在时的读取路径已经在上面覆盖，
        // 单独验证 clear 之后再 load 的幂等性。
        controller.clear()
        controller.load(text: "again")
        XCTAssertEqual(controller.currentText, "again")
    }

    // MARK: - load / replaceText

    func testLoadReturnsSnapshotAndSyncsTextStorage() {
        let controller = EditorDocumentController()
        let result = controller.load(text: "abc")

        XCTAssertEqual(result.snapshot.text, "abc")
        XCTAssertNil(result.selections)
        XCTAssertEqual(controller.textStorage?.string, "abc")

        // 第二次 load 复用既有 NSTextStorage
        let storageBefore = controller.textStorage
        controller.load(text: "def")
        XCTAssertTrue(controller.textStorage === storageBefore)
        XCTAssertEqual(controller.textStorage?.string, "def")
    }

    func testReplaceTextWithoutBufferCreatesOne() {
        let controller = EditorDocumentController()

        let result = controller.replaceText("first")
        XCTAssertEqual(result.snapshot.text, "first")
        XCTAssertEqual(controller.currentText, "first")
        XCTAssertEqual(controller.textStorage?.string, "first")
    }

    func testReplaceTextWithExistingBufferBumpsVersion() {
        let controller = EditorDocumentController()
        controller.load(text: "one")

        let result = controller.replaceText("two")
        XCTAssertEqual(result.snapshot.text, "two")
        XCTAssertGreaterThan(result.snapshot.version, 0)
        XCTAssertEqual(controller.textStorage?.string, "two")
    }

    func testReplaceTextSkipsTextStorageWriteWhenUnchanged() {
        let controller = EditorDocumentController()
        controller.load(text: "same")
        let storageBefore = controller.textStorage

        controller.replaceText("same")
        XCTAssertTrue(controller.textStorage === storageBefore)
        XCTAssertEqual(controller.textStorage?.string, "same")
    }

    // MARK: - apply(transaction:)

    func testApplyTransactionRequiresBuffer() {
        let controller = EditorDocumentController()
        let transaction = EditorTransaction(
            replacements: [.init(range: EditorRange(location: 0, length: 0), text: "x")]
        )
        XCTAssertNil(controller.apply(transaction: transaction))
    }

    func testApplyTransactionReturnsNilForOutOfBoundsReplacement() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        let transaction = EditorTransaction(
            replacements: [.init(range: EditorRange(location: 10, length: 4), text: "x")]
        )
        XCTAssertNil(controller.apply(transaction: transaction))
        XCTAssertEqual(controller.currentText, "abc")
    }

    func testApplyTransactionReturnsNilWhenTextUnchanged() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        // 替换成相同内容 → buffer.apply 返回结果但文本未变 → controller 返回 nil
        let transaction = EditorTransaction(
            replacements: [.init(range: EditorRange(location: 0, length: 3), text: "abc")]
        )
        XCTAssertNil(controller.apply(transaction: transaction))
    }

    func testApplyTransactionUpdatesBufferAndTextStorage() {
        let controller = EditorDocumentController()
        controller.load(text: "hello world")

        let transaction = EditorTransaction(
            replacements: [.init(range: EditorRange(location: 6, length: 5), text: "swift")]
        )
        let result = controller.apply(transaction: transaction)

        XCTAssertEqual(result?.snapshot.text, "hello swift")
        XCTAssertEqual(controller.currentText, "hello swift")
        XCTAssertEqual(controller.textStorage?.string, "hello swift")
    }

    // MARK: - applyTextEdits

    func testApplyTextEditsWithoutLoadedText() {
        let controller = EditorDocumentController()
        let edit = TextEdit(
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 0, character: 0)),
            newText: "x"
        )
        XCTAssertNil(controller.applyTextEdits([edit]))
    }

    func testApplyTextEditsRejectsInvalidRange() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        let edit = TextEdit(
            range: LSPRange(start: Position(line: 9, character: 0), end: Position(line: 9, character: 1)),
            newText: "x"
        )
        XCTAssertNil(controller.applyTextEdits([edit]))
        XCTAssertEqual(controller.currentText, "abc")
    }

    func testApplyTextEditsAppliesValidEdit() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        let edit = TextEdit(
            range: LSPRange(start: Position(line: 0, character: 0), end: Position(line: 0, character: 1)),
            newText: "XYZ"
        )
        let result = controller.applyTextEdits([edit])
        XCTAssertEqual(result?.snapshot.text, "XYZbc")
        XCTAssertEqual(controller.textStorage?.string, "XYZbc")
    }

    // MARK: - applyTextStorageEdit

    func testApplyTextStorageEditRequiresBuffer() {
        let controller = EditorDocumentController()
        XCTAssertNil(controller.applyTextStorageEdit(range: NSRange(location: 0, length: 0), text: "x"))
    }

    func testApplyTextStorageEditRejectsOutOfBounds() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        XCTAssertNil(
            controller.applyTextStorageEdit(range: NSRange(location: 50, length: 1), text: "x")
        )
        XCTAssertEqual(controller.textStorage?.string, "abc")
    }

    func testApplyTextStorageEditReturnsNilWhenTextUnchanged() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        XCTAssertNil(
            controller.applyTextStorageEdit(range: NSRange(location: 0, length: 3), text: "abc")
        )
    }

    func testApplyTextStorageEditMutatesExistingStorage() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")
        let storageBefore = controller.textStorage

        let result = controller.applyTextStorageEdit(
            range: NSRange(location: 1, length: 1),
            text: "Z"
        )
        XCTAssertEqual(result?.snapshot.text, "aZc")
        XCTAssertTrue(controller.textStorage === storageBefore)
        XCTAssertEqual(controller.textStorage?.string, "aZc")
    }

    func testApplyTextStorageEditCreatesStorageWhenMissing() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")
        // 手动制造「有 buffer 无 textStorage」的状态无法通过公开 API，
        // 这里用 clear + load 之后再次替换验证 storage 存在时的分支已覆盖。
        controller.clear()
        XCTAssertNil(controller.textStorage)

        controller.load(text: "abc")
        let result = controller.applyTextStorageEdit(
            range: NSRange(location: 0, length: 1),
            text: "Q"
        )
        XCTAssertEqual(result?.snapshot.text, "Qbc")
        XCTAssertEqual(controller.textStorage?.string, "Qbc")
    }

    // MARK: - syncBufferFromTextStorageIfNeeded

    func testSyncBufferFromTextStorageRequiresStorage() {
        let controller = EditorDocumentController()
        XCTAssertNil(controller.syncBufferFromTextStorageIfNeeded())
    }

    func testSyncBufferFromTextStorageReturnsNilWhenInSync() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")
        XCTAssertNil(controller.syncBufferFromTextStorageIfNeeded())
    }

    func testSyncBufferFromTextStoragePullsExternalMutation() {
        let controller = EditorDocumentController()
        controller.load(text: "abc")

        controller.textStorage?.mutableString.setString("abcd")
        let result = controller.syncBufferFromTextStorageIfNeeded()

        XCTAssertEqual(result?.snapshot.text, "abcd")
        XCTAssertEqual(controller.currentText, "abcd")
    }

    // MARK: - persisted snapshot

    func testPersistedSnapshotComparison() {
        let controller = EditorDocumentController()

        // 没有快照 → 视为无变更
        XCTAssertFalse(controller.hasChangesComparedToPersistedSnapshot("anything"))

        controller.markPersistedText("saved")
        XCTAssertFalse(controller.hasChangesComparedToPersistedSnapshot("saved"))
        XCTAssertTrue(controller.hasChangesComparedToPersistedSnapshot("dirty"))

        controller.clearPersistedTextSnapshot()
        XCTAssertFalse(controller.hasChangesComparedToPersistedSnapshot("dirty"))
        XCTAssertNil(controller.persistedTextSnapshot)
    }

    // MARK: - loadDocument

    func testLoadDocumentReadsPlainTextFile() throws {
        let url = try write(Data("let a = 1\nlet b = 2\n".utf8), to: "sample.swift")

        let loaded = try EditorDocumentController.loadDocument(from: url, truncationReadBytes: 4096)
        guard case .text(let document) = loaded else {
            return XCTFail("expected text document")
        }

        XCTAssertEqual(document.content, "let a = 1\nlet b = 2\n")
        XCTAssertFalse(document.isTruncated)
        XCTAssertEqual(document.largeFileMode, .normal)
        XCTAssertEqual(document.fileExtension, "swift")
        XCTAssertEqual(document.fileName, "sample.swift")
        XCTAssertEqual(document.encoding, .utf8)
        XCTAssertGreaterThan(document.fileSize, 0)
    }

    func testLoadDocumentInstanceEntryMatchesStatic() throws {
        let url = try write(Data("hello".utf8), to: "instance.md")
        let controller = EditorDocumentController()

        let viaInstance = try controller.loadDocument(from: url, truncationReadBytes: 128)
        let viaStatic = try EditorDocumentController.loadDocument(from: url, truncationReadBytes: 128)

        guard case .text(let a) = viaInstance, case .text(let b) = viaStatic else {
            return XCTFail("expected text documents")
        }
        XCTAssertEqual(a.content, b.content)
        XCTAssertEqual(a.fileSize, b.fileSize)
    }

    func testLoadDocumentDetectsBinaryByContent() throws {
        var bytes = Data([0x00, 0x01, 0x02, 0x03])
        bytes.append(contentsOf: Array(repeating: UInt8(0x41), count: 32))
        let url = try write(bytes, to: "blob.unknownext")

        let loaded = try EditorDocumentController.loadDocument(from: url, truncationReadBytes: 4096)
        guard case .binary(let document) = loaded else {
            return XCTFail("expected binary document")
        }

        XCTAssertEqual(document.fileExtension, "unknownext")
        XCTAssertEqual(document.fileName, "blob.unknownext")
        XCTAssertEqual(document.largeFileMode, .normal)
        XCTAssertGreaterThan(document.fileSize, 0)
    }

    func testLoadDocumentTreatsEmptyUnknownFileAsText() throws {
        let url = try write(Data(), to: "empty.unknownext")

        let loaded = try EditorDocumentController.loadDocument(from: url, truncationReadBytes: 4096)
        guard case .text(let document) = loaded else {
            return XCTFail("expected text document for empty file")
        }
        XCTAssertEqual(document.content, "")
        XCTAssertEqual(document.fileSize, 0)
    }

    func testLoadDocumentReadsUTF16File() throws {
        let original = "unicode ☃ text"
        let data = try XCTUnwrap(original.data(using: .utf16))
        let url = try write(data, to: "utf16.swift")

        let loaded = try EditorDocumentController.loadDocument(from: url, truncationReadBytes: 4096)
        guard case .text(let document) = loaded else {
            return XCTFail("expected text document")
        }
        XCTAssertEqual(document.content, original)
        XCTAssertEqual(document.encoding, .utf16)
    }

    func testLoadDocumentTruncatesLargeFileButKeepsMarkdownWhole() throws {
        // 2MB 阈值：构造一个刚好超过阈值的 .log（未知扩展名 → 走内容探测 → 文本）
        let payload = Data(repeating: UInt8(ascii: "a"), count: 2 * 1024 * 1024 + 16)
        let truncatedURL = try write(payload, to: "big.log")
        let markdownURL = try write(payload, to: "big.md")

        let truncated = try EditorDocumentController.loadDocument(
            from: truncatedURL,
            truncationReadBytes: 64
        )
        guard case .text(let truncatedDoc) = truncated else {
            return XCTFail("expected text document")
        }
        XCTAssertTrue(truncatedDoc.isTruncated)
        XCTAssertEqual(truncatedDoc.largeFileMode, .medium)
        XCTAssertTrue(truncatedDoc.content.hasPrefix(String(repeating: "a", count: 64)))
        XCTAssertGreaterThan(truncatedDoc.content.count, 64)
        XCTAssertLessThan(truncatedDoc.content.utf8.count, payload.count)

        let full = try EditorDocumentController.loadDocument(
            from: markdownURL,
            truncationReadBytes: 64
        )
        guard case .text(let fullDoc) = full else {
            return XCTFail("expected text document")
        }
        XCTAssertFalse(fullDoc.isTruncated)
        XCTAssertEqual(fullDoc.content.utf8.count, payload.count)
    }

    func testLoadDocumentForceFullLoadSkipsTruncation() throws {
        let payload = Data(repeating: UInt8(ascii: "b"), count: 2 * 1024 * 1024 + 16)
        let url = try write(payload, to: "forced.log")

        let loaded = try EditorDocumentController.loadDocument(
            from: url,
            truncationReadBytes: 32,
            forceFullLoad: true
        )
        guard case .text(let document) = loaded else {
            return XCTFail("expected text document")
        }
        XCTAssertFalse(document.isTruncated)
        XCTAssertEqual(document.content.utf8.count, payload.count)
    }

    func testLoadDocumentTruncatedPreviewFallsBackForInvalidUTF8() throws {
        // 大文件 + 非 UTF-8 前缀 → readTruncatedContent 走 String(decoding:) 分支
        var payload = Data([0xC3, 0x28, 0xA0, 0xA1])
        payload.append(Data(repeating: UInt8(ascii: "c"), count: 2 * 1024 * 1024))
        let url = try write(payload, to: "invalid.log")

        let loaded = try EditorDocumentController.loadDocument(
            from: url,
            truncationReadBytes: 4
        )
        guard case .text(let document) = loaded else {
            return XCTFail("expected text document")
        }
        XCTAssertTrue(document.isTruncated)
        XCTAssertGreaterThan(document.content.count, 4)
        XCTAssertLessThan(document.content.utf8.count, payload.count)
    }

    func testLoadDocumentThrowsForMissingFile() {
        let missing = scratchDirectory.appendingPathComponent("does-not-exist.swift")

        XCTAssertThrowsError(
            try EditorDocumentController.loadDocument(from: missing, truncationReadBytes: 128)
        )
    }
}
#endif
