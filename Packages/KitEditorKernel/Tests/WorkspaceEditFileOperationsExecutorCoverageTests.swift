import Testing
import Foundation
import Darwin
import LanguageServerProtocol
@testable import EditorKernel

/// 覆盖 `WorkspaceEditFileOperationsExecutor`（后台 actor）以及
/// `WorkspaceEditFileOperations` 静态实现中未被已有测试触及的分支。
@Suite("WorkspaceEditFileOperations executor coverage")
struct WorkspaceEditFileOperationsExecutorCoverageTests {

    // MARK: - Helpers

    private func makeRoot() -> URL {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("editor-kernel-exec-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    private func createOptions(overwrite: Bool, ignoreIfExists: Bool) throws -> CreateFileOptions {
        try decode(CreateFileOptions.self, "{\"overwrite\": \(overwrite), \"ignoreIfExists\": \(ignoreIfExists)}")
    }

    private func deleteOptions(recursive: Bool, ignoreIfNotExists: Bool) throws -> DeleteFileOptions {
        try decode(DeleteFileOptions.self, "{\"recursive\": \(recursive), \"ignoreIfNotExists\": \(ignoreIfNotExists)}")
    }

    // MARK: - fileURL fallback branches

    @Test("fileURL falls back to raw file:// parsing and percent decoding")
    func fileURLFallbackBranches() {
        // 大写 scheme：URL(string:) 的 isFileURL 判定为 false，走原始解析兜底。
        let upper = WorkspaceEditFileOperations.fileURL(from: "FILE:///tmp/upper.swift")
        #expect(upper?.path == "/tmp/upper.swift")

        // localhost 前缀 + 百分号编码
        let encoded = WorkspaceEditFileOperations.fileURL(from: "file://localhost/tmp/a%20b.swift")
        #expect(encoded?.path == "/tmp/a b.swift")

        // 前后空白会被裁剪
        #expect(WorkspaceEditFileOperations.fileURL(from: "  /tmp/trimmed.swift  ")?.path == "/tmp/trimmed.swift")
    }

    // MARK: - Executor: create

    @Test("executor applyCreateFile(operation:) covers exists branches")
    func executorCreateOperation() async throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let executor = WorkspaceEditFileOperationsExecutor()
        let file = root.appendingPathComponent("nested/dir/created.swift")

        // options == nil：直接创建
        let plain = CreateFile(kind: "create", uri: file.absoluteString, options: nil)
        #expect(await executor.applyCreateFile(plain))
        #expect(FileManager.default.fileExists(atPath: file.path))

        // 已存在 + overwrite == true
        let overwrite = CreateFile(
            kind: "create",
            uri: file.absoluteString,
            options: try createOptions(overwrite: true, ignoreIfExists: false)
        )
        #expect(await executor.applyCreateFile(overwrite))
        #expect(FileManager.default.fileExists(atPath: file.path))

        // 已存在 + ignoreIfExists == true（幂等）
        let ignore = CreateFile(
            kind: "create",
            uri: file.absoluteString,
            options: try createOptions(overwrite: false, ignoreIfExists: true)
        )
        #expect(await executor.applyCreateFile(ignore))

        // 已存在 + 两者皆 false：失败
        let strict = CreateFile(
            kind: "create",
            uri: file.absoluteString,
            options: try createOptions(overwrite: false, ignoreIfExists: false)
        )
        #expect(await executor.applyCreateFile(strict) == false)

        // 非法 URI
        let invalid = CreateFile(kind: "create", uri: "not-a-uri", options: nil)
        #expect(await executor.applyCreateFile(invalid) == false)
    }

    @Test("executor applyCreateFile(uri:) fails when parent path is a file")
    func executorCreateDirectoryFailure() async {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let blocker = root.appendingPathComponent("blocker")
        FileManager.default.createFile(atPath: blocker.path, contents: Data("x".utf8))

        let executor = WorkspaceEditFileOperationsExecutor()
        let target = blocker.appendingPathComponent("child.swift")
        #expect(await executor.applyCreateFile(
            uri: target.absoluteString, overwrite: false, ignoreIfExists: false
        ) == false)
    }

    @Test("executor applyCreateFile(uri:) overwrite fails in read-only directory")
    func executorCreateOverwriteFailure() async throws {
        let root = makeRoot()
        let dir = root.appendingPathComponent("readonly")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("f.swift")
        FileManager.default.createFile(atPath: file.path, contents: nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let executor = WorkspaceEditFileOperationsExecutor()
        let result = await executor.applyCreateFile(
            uri: file.absoluteString, overwrite: true, ignoreIfExists: false
        )
        // root 用户不受权限位限制；非 root 时操作必然失败并返回 false。
        #expect(result == (getuid() == 0))
    }

    // MARK: - Executor: rename

    @Test("executor applyRenameFile(operation:) covers missing and existing targets")
    func executorRenameOperation() async throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let executor = WorkspaceEditFileOperationsExecutor()
        let old = root.appendingPathComponent("old.swift")
        let new = root.appendingPathComponent("new.swift")

        // 源文件不存在
        let missing = RenameFile(
            kind: "rename",
            oldUri: old.absoluteString,
            newUri: new.absoluteString,
            options: try createOptions(overwrite: false, ignoreIfExists: false)
        )
        #expect(await executor.applyRenameFile(missing) == false)

        let missingIgnored = RenameFile(
            kind: "rename",
            oldUri: old.absoluteString,
            newUri: new.absoluteString,
            options: try createOptions(overwrite: false, ignoreIfExists: true)
        )
        #expect(await executor.applyRenameFile(missingIgnored))

        // 源与目标都存在
        FileManager.default.createFile(atPath: old.path, contents: Data("a".utf8))
        FileManager.default.createFile(atPath: new.path, contents: Data("b".utf8))

        let blocked = RenameFile(
            kind: "rename",
            oldUri: old.absoluteString,
            newUri: new.absoluteString,
            options: try createOptions(overwrite: false, ignoreIfExists: false)
        )
        #expect(await executor.applyRenameFile(blocked) == false)

        let ignored = RenameFile(
            kind: "rename",
            oldUri: old.absoluteString,
            newUri: new.absoluteString,
            options: try createOptions(overwrite: false, ignoreIfExists: true)
        )
        #expect(await executor.applyRenameFile(ignored))

        let overwritten = RenameFile(
            kind: "rename",
            oldUri: old.absoluteString,
            newUri: new.absoluteString,
            options: try createOptions(overwrite: true, ignoreIfExists: false)
        )
        #expect(await executor.applyRenameFile(overwritten))
        #expect(FileManager.default.fileExists(atPath: new.path))
        #expect(!FileManager.default.fileExists(atPath: old.path))
    }

    @Test("executor applyRenameFile(uri:) fails when destination is unwritable")
    func executorRenameMoveFailure() async throws {
        let root = makeRoot()
        let src = root.appendingPathComponent("src.swift")
        let dstDir = root.appendingPathComponent("dst")
        try FileManager.default.createDirectory(at: dstDir, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: src.path, contents: Data("x".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dstDir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dstDir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let executor = WorkspaceEditFileOperationsExecutor()
        let result = await executor.applyRenameFile(
            oldURI: src.absoluteString,
            newURI: dstDir.appendingPathComponent("moved.swift").absoluteString,
            overwrite: false,
            ignoreIfExists: false
        )
        #expect(result == (getuid() == 0))
    }

    @Test("executor applyRenameFile(uri:) rejects invalid URIs")
    func executorRenameInvalidURI() async {
        let executor = WorkspaceEditFileOperationsExecutor()
        #expect(await executor.applyRenameFile(
            oldURI: "bogus", newURI: "bogus2", overwrite: false, ignoreIfExists: false
        ) == false)
    }

    // MARK: - Executor: delete

    @Test("executor applyDeleteFile(operation:) covers directory and missing branches")
    func executorDeleteOperation() async throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let executor = WorkspaceEditFileOperationsExecutor()

        // 不存在
        let missing = DeleteFile(
            kind: "delete",
            uri: root.appendingPathComponent("gone.swift").absoluteString,
            options: try deleteOptions(recursive: false, ignoreIfNotExists: false)
        )
        #expect(await executor.applyDeleteFile(missing) == false)

        let missingIgnored = DeleteFile(
            kind: "delete",
            uri: root.appendingPathComponent("gone.swift").absoluteString,
            options: try deleteOptions(recursive: false, ignoreIfNotExists: true)
        )
        #expect(await executor.applyDeleteFile(missingIgnored))

        // 非空目录 + 非递归：失败
        let fullDir = root.appendingPathComponent("full")
        try FileManager.default.createDirectory(
            at: fullDir.appendingPathComponent("sub"),
            withIntermediateDirectories: true
        )
        let nonRecursive = DeleteFile(
            kind: "delete",
            uri: fullDir.absoluteString,
            options: try deleteOptions(recursive: false, ignoreIfNotExists: false)
        )
        #expect(await executor.applyDeleteFile(nonRecursive) == false)

        let recursive = DeleteFile(
            kind: "delete",
            uri: fullDir.absoluteString,
            options: try deleteOptions(recursive: true, ignoreIfNotExists: false)
        )
        #expect(await executor.applyDeleteFile(recursive))
        #expect(!FileManager.default.fileExists(atPath: fullDir.path))

        // 非法 URI
        let invalid = DeleteFile(
            kind: "delete",
            uri: "not-a-uri",
            options: try deleteOptions(recursive: false, ignoreIfNotExists: false)
        )
        #expect(await executor.applyDeleteFile(invalid) == false)
    }

    @Test("executor applyDeleteFile(uri:) fails in read-only parent directory")
    func executorDeleteRemoveFailure() async throws {
        let root = makeRoot()
        let dir = root.appendingPathComponent("ro")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("f.swift")
        FileManager.default.createFile(atPath: file.path, contents: nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let executor = WorkspaceEditFileOperationsExecutor()
        let result = await executor.applyDeleteFile(
            uri: file.absoluteString, recursive: false, ignoreIfNotExists: false
        )
        #expect(result == (getuid() == 0))
    }

    // MARK: - applyWorkspaceEdit

    @Test("applyWorkspaceEdit runs create/delete/rename operations")
    func applyWorkspaceEditSuccess() async throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let executor = WorkspaceEditFileOperationsExecutor()

        let created = root.appendingPathComponent("created.swift")
        let doomed = root.appendingPathComponent("doomed.swift")
        FileManager.default.createFile(atPath: doomed.path, contents: nil)
        let renamedFrom = root.appendingPathComponent("from.swift")
        FileManager.default.createFile(atPath: renamedFrom.path, contents: nil)
        let renamedTo = root.appendingPathComponent("to.swift")

        let edit = WorkspaceEdit(
            changes: nil,
            documentChanges: [
                .createFile(CreateFile(kind: "create", uri: created.absoluteString, options: nil)),
                .deleteFile(DeleteFile(
                    kind: "delete",
                    uri: doomed.absoluteString,
                    options: try deleteOptions(recursive: false, ignoreIfNotExists: false)
                )),
                .renameFile(RenameFile(
                    kind: "rename",
                    oldUri: renamedFrom.absoluteString,
                    newUri: renamedTo.absoluteString,
                    options: try createOptions(overwrite: false, ignoreIfExists: false)
                )),
                .textDocumentEdit(TextDocumentEdit(
                    textDocument: VersionedTextDocumentIdentifier(
                        uri: created.absoluteString,
                        version: 1
                    ),
                    edits: []
                ))
            ]
        )

        try await executor.applyWorkspaceEdit(edit)
        #expect(FileManager.default.fileExists(atPath: created.path))
        #expect(!FileManager.default.fileExists(atPath: doomed.path))
        #expect(FileManager.default.fileExists(atPath: renamedTo.path))
    }

    @Test("applyWorkspaceEdit throws partialFailure when operations fail")
    func applyWorkspaceEditPartialFailure() async throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let executor = WorkspaceEditFileOperationsExecutor()

        let edit = WorkspaceEdit(
            changes: nil,
            documentChanges: [
                .createFile(CreateFile(kind: "create", uri: "not-a-uri", options: nil)),
                .deleteFile(DeleteFile(
                    kind: "delete",
                    uri: root.appendingPathComponent("absent.swift").absoluteString,
                    options: try deleteOptions(recursive: false, ignoreIfNotExists: false)
                )),
                .renameFile(RenameFile(
                    kind: "rename",
                    oldUri: root.appendingPathComponent("absent2.swift").absoluteString,
                    newUri: root.appendingPathComponent("absent3.swift").absoluteString,
                    options: try createOptions(overwrite: false, ignoreIfExists: false)
                ))
            ]
        )

        await #expect(throws: WorkspaceEditFileOperationsExecutor.WorkspaceEditError.self) {
            try await executor.applyWorkspaceEdit(edit)
        }
    }

    @Test("applyWorkspaceEdit returns early when documentChanges is nil")
    func applyWorkspaceEditWithoutDocumentChanges() async throws {
        let executor = WorkspaceEditFileOperationsExecutor()

        // documentChanges == nil，changes 非 nil
        let withChanges = WorkspaceEdit(
            changes: ["file:///tmp/x.swift": []],
            documentChanges: nil
        )
        try await executor.applyWorkspaceEdit(withChanges)

        // 两者皆 nil
        let empty = WorkspaceEdit(changes: nil, documentChanges: nil)
        try await executor.applyWorkspaceEdit(empty)
    }

    @Test("applyWorkspaceEdit tolerates empty operation lists")
    func applyWorkspaceEditEmptyDocumentChanges() async throws {
        let executor = WorkspaceEditFileOperationsExecutor()
        let edit = WorkspaceEdit(changes: nil, documentChanges: [])
        try await executor.applyWorkspaceEdit(edit)
    }

    // MARK: - Error descriptions

    @Test("WorkspaceEditError exposes localized descriptions")
    func errorDescriptions() {
        let type = WorkspaceEditFileOperationsExecutor.WorkspaceEditError.self
        #expect(type.createFailed.errorDescription == "Failed to create file")
        #expect(type.deleteFailed.errorDescription == "Failed to delete file")
        #expect(type.renameFailed.errorDescription == "Failed to rename file")
        let partial = type.partialFailure(errors: [type.createFailed, type.renameFailed])
        #expect(partial.errorDescription?.contains("2 operations failed") == true)
    }

    // MARK: - Static failure branches

    @Test("static applyCreateFile returns false when removeItem throws")
    func staticCreateRemoveFailure() throws {
        let root = makeRoot()
        let dir = root.appendingPathComponent("ro")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("f.swift")
        FileManager.default.createFile(atPath: file.path, contents: nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let result = WorkspaceEditFileOperations.applyCreateFile(
            uri: file.absoluteString, overwrite: true, ignoreIfExists: false
        )
        #expect(result == (getuid() == 0))
    }

    @Test("static applyCreateFile returns false when createDirectory throws")
    func staticCreateDirectoryFailure() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let blocker = root.appendingPathComponent("blocker")
        FileManager.default.createFile(atPath: blocker.path, contents: Data("x".utf8))
        let target = blocker.appendingPathComponent("child.swift")

        #expect(WorkspaceEditFileOperations.applyCreateFile(
            uri: target.absoluteString, overwrite: false, ignoreIfExists: false
        ) == false)
    }

    @Test("static applyRenameFile returns false when destination removal throws")
    func staticRenameDestinationRemoveFailure() throws {
        let root = makeRoot()
        let dir = root.appendingPathComponent("ro")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let old = root.appendingPathComponent("old.swift")
        let new = dir.appendingPathComponent("new.swift")
        FileManager.default.createFile(atPath: old.path, contents: Data("a".utf8))
        FileManager.default.createFile(atPath: new.path, contents: Data("b".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let result = WorkspaceEditFileOperations.applyRenameFile(
            oldURI: old.absoluteString,
            newURI: new.absoluteString,
            overwrite: true,
            ignoreIfExists: false
        )
        #expect(result == (getuid() == 0))
    }

    @Test("static applyRenameFile returns false when moveItem throws")
    func staticRenameMoveFailure() throws {
        let root = makeRoot()
        let src = root.appendingPathComponent("src.swift")
        let dstDir = root.appendingPathComponent("dst")
        try FileManager.default.createDirectory(at: dstDir, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: src.path, contents: Data("x".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dstDir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dstDir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let result = WorkspaceEditFileOperations.applyRenameFile(
            oldURI: src.absoluteString,
            newURI: dstDir.appendingPathComponent("moved.swift").absoluteString,
            overwrite: false,
            ignoreIfExists: false
        )
        #expect(result == (getuid() == 0))
    }

    @Test("static applyDeleteFile returns false when removeItem throws")
    func staticDeleteRemoveFailure() throws {
        let root = makeRoot()
        let dir = root.appendingPathComponent("ro")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("f.swift")
        FileManager.default.createFile(atPath: file.path, contents: nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path)
            try? FileManager.default.removeItem(at: root)
        }

        let result = WorkspaceEditFileOperations.applyDeleteFile(
            uri: file.absoluteString, recursive: false, ignoreIfNotExists: false
        )
        #expect(result == (getuid() == 0))
    }

    @Test("static operation overloads reject invalid URIs")
    func staticOperationOverloadsInvalidURI() throws {
        #expect(WorkspaceEditFileOperations.applyDeleteFile(
            uri: "not-a-uri", recursive: false, ignoreIfNotExists: false
        ) == false)
        #expect(WorkspaceEditFileOperations.applyRenameFile(
            oldURI: "not-a-uri", newURI: "also-not", overwrite: false, ignoreIfExists: false
        ) == false)
        #expect(WorkspaceEditFileOperations.applyCreateFile(
            CreateFile(kind: "create", uri: "not-a-uri", options: nil)
        ) == false)
        #expect(WorkspaceEditFileOperations.applyDeleteFile(
            DeleteFile(
                kind: "delete",
                uri: "not-a-uri",
                options: try deleteOptions(recursive: false, ignoreIfNotExists: false)
            )
        ) == false)
        #expect(WorkspaceEditFileOperations.applyRenameFile(
            RenameFile(
                kind: "rename",
                oldUri: "not-a-uri",
                newUri: "also-not",
                options: try createOptions(overwrite: false, ignoreIfExists: false)
            )
        ) == false)
    }
}
