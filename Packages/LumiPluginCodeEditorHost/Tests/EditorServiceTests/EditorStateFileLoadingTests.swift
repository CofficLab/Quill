#if canImport(XCTest)
import AppKit
import EditorKernel
import Foundation
import XCTest
@testable import EditorService

/// Covers `EditorState` file-loading branches.
@MainActor
final class EditorStateFileLoadingTests: XCTestCase {
    private var state: EditorState!
    private var workDirectory: URL!

    override func setUp() async throws {
        try await super.setUp()
        state = EditorState(editorExtensions: EditorExtensionRegistry())
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorStateLoad-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        if let workDirectory {
            try? FileManager.default.removeItem(at: workDirectory)
        }
        state = nil
        workDirectory = nil
        try await super.tearDown()
    }

    private func waitForFileLoad(timeout: TimeInterval = 2.0) async {
        let deadline = Date().addingTimeInterval(timeout)
        while state.isFileLoadInProgress && Date() < deadline {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        // Give the queued main-actor work a chance to finish.
        try? await Task.sleep(nanoseconds: 120_000_000)
    }

    private func writeFile(_ name: String, contents: String) throws -> URL {
        let url = workDirectory.appendingPathComponent(name)
        try Data(contents.utf8).write(to: url)
        return url
    }

    // MARK: - Nil and directory inputs

    func testLoadNilURLResetsState() async throws {
        let url = try writeFile("A.swift", contents: "let a = 1\n")
        state.loadFile(from: url)
        await waitForFileLoad()
        XCTAssertEqual(state.currentFileURL?.standardizedFileURL, url.standardizedFileURL)

        state.loadFile(from: nil)
        await waitForFileLoad()
        XCTAssertNil(state.currentFileURL)
        XCTAssertNil(state.content)
        XCTAssertNil(state.fileLoadErrorMessage)
    }

    func testLoadPlainDirectoryResetsState() async throws {
        let directory = workDirectory.appendingPathComponent("plain", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        state.loadFile(from: directory)
        await waitForFileLoad()

        XCTAssertNil(state.currentFileURL)
        XCTAssertNil(state.fileLoadErrorMessage)
        XCTAssertFalse(state.isFileLoadInProgress)
    }

    func testLoadXcassetsDirectoryKeepsURL() async throws {
        let assetDirectory = workDirectory.appendingPathComponent("Icons.xcassets", isDirectory: true)
        try FileManager.default.createDirectory(at: assetDirectory, withIntermediateDirectories: true)

        state.loadFile(from: assetDirectory)
        await waitForFileLoad()

        XCTAssertEqual(state.currentFileURL?.standardizedFileURL,
                       assetDirectory.standardizedFileURL)
        XCTAssertNil(state.content)
    }

    // MARK: - Regular files

    func testLoadTextFilePopulatesContent() async throws {
        let url = try writeFile("B.swift", contents: "let b = 2\nlet c = 3\n")
        state.loadFile(from: url)
        await waitForFileLoad()

        XCTAssertEqual(state.currentFileURL?.standardizedFileURL, url.standardizedFileURL)
        XCTAssertEqual(state.content?.string, "let b = 2\nlet c = 3\n")
        XCTAssertNil(state.fileLoadErrorMessage)
        XCTAssertFalse(state.isFileLoadInProgress)
    }

    func testLoadMarkdownFileIsDetected() async throws {
        let url = try writeFile("notes.md", contents: "# Title\n")
        state.loadFile(from: url)
        await waitForFileLoad()

        XCTAssertTrue(state.isMarkdownFile)
        XCTAssertEqual(state.content?.string, "# Title\n")
    }

    func testLoadMissingFileReportsError() async throws {
        let url = workDirectory.appendingPathComponent("missing-\(UUID().uuidString).swift")
        state.loadFile(from: url)
        await waitForFileLoad()

        XCTAssertNotNil(state.fileLoadErrorMessage)
        XCTAssertNil(state.content)
    }

    func testReloadingSameFileSkipsReplacingBuffer() async throws {
        let url = try writeFile("C.swift", contents: "let c = 1\n")
        state.loadFile(from: url)
        await waitForFileLoad()
        let firstRevision = state.contentRevision

        // A second load of the same file with an unchanged buffer is a no-op.
        state.loadFile(from: url)
        await waitForFileLoad()
        XCTAssertEqual(state.contentRevision, firstRevision)
        XCTAssertEqual(state.content?.string, "let c = 1\n")
    }

    func testLoadFullFileFromDiskReadsCompleteContents() async throws {
        let url = try writeFile("D.swift", contents: "let d = 4\n")
        state.loadFile(from: url)
        await waitForFileLoad()

        state.loadFullFileFromDisk()
        await waitForFileLoad()
        XCTAssertEqual(state.content?.string, "let d = 4\n")
    }

    // MARK: - Pending content load

    func testBeginPendingContentLoadMarksProgress() {
        let url = workDirectory.appendingPathComponent("E.swift")

        state.beginPendingContentLoadIfNeeded(for: url)

        XCTAssertTrue(state.isFileLoadInProgress)
        XCTAssertNil(state.fileLoadErrorMessage)
    }

    func testBeginPendingContentLoadSkipsReadyContent() async throws {
        let url = try writeFile("F.swift", contents: "let f = 6\n")
        state.loadFile(from: url)
        await waitForFileLoad()
        XCTAssertEqual(state.content?.string, "let f = 6\n")

        state.beginPendingContentLoadIfNeeded(for: url)

        // Content is already ready, so no pending-load flag is raised.
        XCTAssertFalse(state.isFileLoadInProgress)
    }

    // MARK: - Highlight helpers

    func testHighlightLanguageContextFallsBackToPlainText() {
        state.detectedLanguage = nil
        let context = state.highlightLanguageContext()
        XCTAssertFalse(context.tsName.isEmpty)
    }

    func testInstallDocumentHighlightPrewarmSchedulerIsIdempotent() {
        let store = EditorSessionStore()
        state.installDocumentHighlightPrewarmScheduler(sessionStore: store)
        state.installDocumentHighlightPrewarmScheduler(sessionStore: store)
    }
}
#endif