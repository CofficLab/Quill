import Darwin
import Foundation
import Testing
@testable import KitShell

/// 覆盖 `ShellExecutor` / `StreamingUTF8Decoder` / `KitShellLocalization`
/// 中尚未被既有用例触及的分支（默认回调参数、EOF flush、错误抛出路径、
/// 进程终止的宽限期升级等）。
@Suite("ShellExecutor Coverage")
struct ShellExecutorCoverageTests {

    // MARK: - Localization

    @Test("KitShellLocalization 未命中时回退到 key")
    func localizationFallsBackToKey() {
        let value = KitShellLocalization.string(
            "kitshell.coverage.missing.key",
            bundle: .main,
            locale: Locale(identifier: "en")
        )
        #expect(value == "kitshell.coverage.missing.key")

        let defaulted = KitShellLocalization.string("kitshell.coverage.another.key", bundle: .main)
        #expect(defaulted == "kitshell.coverage.another.key")
    }

    // MARK: - 默认回调参数

    @Test("命令串 executeStreaming 省略 onError/onOutputData/onErrorData 时走默认回调")
    func commandStreamingUsesDefaultCallbacks() async throws {
        let result = try await ShellExecutor.executeStreaming(
            "printf 'out'; printf 'err' >&2",
            onOutput: { _ in }
        )

        #expect(result.isSuccess)
        #expect(result.stdout == "out")
        #expect(result.stderr == "err")
    }

    @Test("显式可执行文件 executeStreaming 省略全部可选回调时走默认回调")
    func executableStreamingUsesDefaultCallbacks() async throws {
        let result = try await ShellExecutor.executeStreaming(
            executable: "/bin/sh",
            arguments: ["-c", "printf 'out'; printf 'err' >&2"],
            onOutput: { _ in }
        )

        #expect(result.isSuccess)
        #expect(result.stdout == "out")
        #expect(result.stderr == "err")
    }

    @Test("命令串后台交接省略 onError/onErrorData 时走默认回调")
    func commandHandoffUsesDefaultCallbacks() async throws {
        let outcome = try await ShellExecutor.executeStreamingWithBackgroundHandoff(
            "printf 'out'; printf 'err' >&2",
            options: .init(timeout: 10),
            onOutput: { _ in }
        )

        guard case .completed(let result) = outcome else {
            Issue.record("预算内完成应返回 .completed")
            return
        }
        #expect(result.stdout == "out")
        #expect(result.stderr == "err")
    }

    @Test("显式可执行文件后台交接省略全部回调时走默认回调")
    func executableHandoffUsesDefaultCallbacks() async throws {
        let outcome = try await ShellExecutor.executeStreamingWithBackgroundHandoff(
            executable: "/bin/sh",
            arguments: ["-c", "printf 'out'; printf 'err' >&2"],
            options: .init(timeout: 10)
        )

        guard case .completed(let result) = outcome else {
            Issue.record("预算内完成应返回 .completed")
            return
        }
        #expect(result.stdout == "out")
        #expect(result.stderr == "err")
    }

    // MARK: - EOF flush

    @Test("executeStreaming 在 EOF 时 flush 残缺的 UTF-8 尾字节")
    func streamingFlushesIncompleteTrailingBytes() async throws {
        let live = CoverageLockedText()
        let result = try await ShellExecutor.executeStreaming(
            "printf 'ok\\344'; printf 'x\\344' >&2",
            onOutput: { live.append($0) },
            onError: { live.append($0) }
        )

        #expect(result.isSuccess)
        #expect(result.stdout.contains("ok"))
        #expect(result.stderr.contains("x"))
        #expect(live.value.contains("\u{FFFD}"), "EOF 残缺字节应以替换字符收尾: \(live.value)")
    }

    @Test("后台交接在完成路径上 flush 残缺的 UTF-8 尾字节")
    func handoffFlushesIncompleteTrailingBytes() async throws {
        let live = CoverageLockedText()
        let outcome = try await ShellExecutor.executeStreamingWithBackgroundHandoff(
            "printf 'ok\\344'; printf 'x\\344' >&2",
            options: .init(timeout: 10),
            onOutput: { live.append($0) },
            onError: { live.append($0) }
        )

        guard case .completed(let result) = outcome else {
            Issue.record("预算内完成应返回 .completed")
            return
        }
        #expect(result.isSuccess)
        #expect(live.value.contains("\u{FFFD}"), "EOF 残缺字节应以替换字符收尾: \(live.value)")
    }

    // MARK: - 错误抛出路径

    @Test("executeStreaming 超时抛 ShellError.timeout")
    func streamingTimeoutThrows() async throws {
        do {
            _ = try await ShellExecutor.executeStreaming(
                "sleep 10",
                options: .init(timeout: 0.3),
                onOutput: { _ in }
            )
            Issue.record("应抛出超时错误")
        } catch let error as ShellError {
            guard case .timeout(let command, let seconds) = error else {
                Issue.record("错误类型不对: \(error)")
                return
            }
            #expect(command.contains("sleep 10"))
            #expect(seconds == 0.3)
        }
    }

    @Test("executeStreaming 启动前取消抛 ShellError.cancelled")
    func streamingCancellationThrows() async throws {
        let task = Task {
            try await ShellExecutor.executeStreaming(
                "sleep 5",
                options: .init(terminationGracePeriod: 0.1),
                onOutput: { _ in }
            )
        }
        task.cancel()

        do {
            _ = try await task.value
            Issue.record("应抛出取消错误")
        } catch let error as ShellError {
            guard case .cancelled = error else {
                Issue.record("错误类型不对: \(error)")
                return
            }
        }
    }

    @Test("executeStreaming 非零退出码抛 ShellError.commandFailed")
    func streamingCommandFailureThrows() async throws {
        do {
            _ = try await ShellExecutor.executeStreaming(
                "printf 'oops' >&2; exit 3",
                onOutput: { _ in }
            )
            Issue.record("应抛出 commandFailed")
        } catch let error as ShellError {
            guard case .commandFailed(let exitCode, let stdout, let stderr) = error else {
                Issue.record("错误类型不对: \(error)")
                return
            }
            #expect(exitCode == 3)
            #expect(stdout.isEmpty)
            #expect(stderr == "oops")
        }
    }

    @Test("后台交接在完成路径上非零退出码抛 ShellError.commandFailed")
    func handoffCommandFailureThrows() async throws {
        do {
            _ = try await ShellExecutor.executeStreamingWithBackgroundHandoff(
                "printf 'bad' >&2; exit 5",
                options: .init(timeout: 10)
            )
            Issue.record("应抛出 commandFailed")
        } catch let error as ShellError {
            guard case .commandFailed(let exitCode, _, let stderr) = error else {
                Issue.record("错误类型不对: \(error)")
                return
            }
            #expect(exitCode == 5)
            #expect(stderr == "bad")
        }
    }

    @Test("findCommand 在底层执行被取消时返回 nil")
    func findCommandReturnsNilWhenExecutionIsCancelled() async {
        let value = await Task { () -> String? in
            withUnsafeCurrentTask { $0?.cancel() }
            return await ShellExecutor.findCommand("sh")
        }.value

        #expect(value == nil)
    }

    // MARK: - 进程生命周期边界

    @Test("terminatesProcessTree=false 时不创建进程组")
    func disablingProcessTreeSkipsProcessGroup() async throws {
        let result = try await ShellExecutor.execute(
            "echo plain",
            options: .init(terminatesProcessTree: false)
        )
        #expect(result.isSuccess)
        #expect(result.stdout == "plain")
    }

    @Test("显式后台模式已经交接后，前台预算到期不再重复交接")
    func secondHandoffAfterImmediateHandoffReturnsNil() async throws {
        let outcome = try await ShellExecutor.executeStreamingWithBackgroundHandoff(
            "sleep 1",
            options: .init(timeout: 0.2, throwsOnError: false, handsOffImmediately: true)
        )

        guard case .backgrounded(let handle) = outcome else {
            Issue.record("显式后台模式应返回 .backgrounded")
            return
        }
        // 等待 0.2s 的前台预算到期：此时 state.timeout 会再次尝试交接，
        // 但因为已经 backgrounded/finished 而直接返回 nil。
        try await Task.sleep(nanoseconds: 500_000_000)
        handle.terminate()
        _ = await handle.waitForExit()
    }

    @Test("非交接 API 上显式后台模式交接后，预算到期不再终止进程")
    func timeoutAfterHandoffOnNonHandoffAPIIsIgnored() async throws {
        do {
            _ = try await ShellExecutor.executeStreaming(
                "sleep 1",
                options: .init(timeout: 0.2, throwsOnError: false, handsOffImmediately: true),
                onOutput: { _ in }
            )
            Issue.record("交接后 timedOut 应抛超时错误")
        } catch let error as ShellError {
            guard case .timeout = error else {
                Issue.record("错误类型不对: \(error)")
                return
            }
        }
        // 让被交接的 sleep 1 自然退出，避免残留进程。
        try await Task.sleep(nanoseconds: 1_500_000_000)
    }

    @Test("忽略 SIGTERM 的进程会在宽限期后被 SIGKILL")
    func processIgnoringSigtermIsKilledAfterGracePeriod() async throws {
        let directory = try makeCoverageTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let pidFile = directory.appendingPathComponent("stubborn.pid")
        let command = "echo $$ > '\(pidFile.path)'; trap '' TERM; sleep 5"

        do {
            _ = try await ShellExecutor.execute(
                command,
                options: .init(timeout: 0.3, terminationGracePeriod: 0.2)
            )
            Issue.record("应抛出超时错误")
        } catch let error as ShellError {
            guard case .timeout = error else {
                Issue.record("错误类型不对: \(error)")
                return
            }
        }

        let pid = try readCoveragePID(from: pidFile)
        #expect(pid > 0)
        try await Task.sleep(nanoseconds: 800_000_000)
        #expect(!isCoverageProcessRunning(pid))
    }

    @Test("前台预算与显式交接同时到期时不会重复交接")
    func timeoutRacingImmediateHandoff() async throws {
        // timeout: 0 让预算到期与进程启动/交接并发；重复交接的守卫分支只在这个
        // 竞态窗口里可达。断言从宽，只保证不崩溃、不残留进程。
        for _ in 0..<20 {
            let outcome = try? await ShellExecutor.executeStreamingWithBackgroundHandoff(
                "sleep 0.2",
                options: .init(timeout: 0, throwsOnError: false, handsOffImmediately: true)
            )
            if case .backgrounded(let handle) = outcome {
                handle.terminate()
            }
        }
        try await Task.sleep(nanoseconds: 800_000_000)
    }

    @Test("非交接 API 上前台预算与显式交接竞态")
    func timeoutRacingImmediateHandoffOnNonHandoffAPI() async throws {
        for _ in 0..<20 {
            _ = try? await ShellExecutor.executeStreaming(
                "sleep 0.2",
                options: .init(timeout: 0, throwsOnError: false, handsOffImmediately: true),
                onOutput: { _ in }
            )
        }
        try await Task.sleep(nanoseconds: 800_000_000)
    }

    @Test("取消落在进程已启动但尚未登记进程组的窗口内")
    func cancellationLandingRightAfterLaunch() async throws {
        // 取消时机落在线程窗口内时会走 `state.cancel` 的启动后分支；
        // 这里只要求不崩溃、不泄漏，断言从宽。
        for iteration in 0..<24 {
            let task = Task {
                try await ShellExecutor.execute(
                    "sleep 2",
                    options: .init(terminationGracePeriod: 0.05)
                )
            }
            try? await Task.sleep(nanoseconds: UInt64(200_000 + iteration * 150_000))
            task.cancel()
            _ = try? await task.value
        }
        try await Task.sleep(nanoseconds: 2_500_000_000)
    }
}

// MARK: - StreamingUTF8Decoder 补充

@Suite("StreamingUTF8Decoder Coverage")
struct StreamingUTF8DecoderCoverageTests {

    @Test("解码两字节序列")
    func decodesTwoByteSequence() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xC3, 0xA9])) == "\u{00E9}")
        #expect(decoder.flush() == nil)
    }

    @Test("两字节序列跨 chunk 拆分时拼接")
    func joinsTwoByteSequenceSplitAcrossChunks() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xC3])) == nil)
        #expect(decoder.decode(Data([0xA9])) == "\u{00E9}")
    }

    @Test("续字节非法时输出替换字符并从下一字节重新同步")
    func invalidContinuationEmitsReplacementAndResyncs() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xE4, 0x41, 0x42])) == "\u{FFFD}AB")
        #expect(decoder.flush() == nil)
    }

    @Test("过长编码被替换")
    func overlongEncodingIsReplaced() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xC0, 0x80])) == "\u{FFFD}\u{FFFD}")
    }

    @Test("代理区码点被替换")
    func surrogateIsReplaced() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xED, 0xA0, 0x80])) == "\u{FFFD}\u{FFFD}\u{FFFD}")
    }

    @Test("超出 Unicode 范围的四字节序列被替换")
    func outOfRangeScalarIsReplaced() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xF7, 0xBF, 0xBF, 0xBF])) == "\u{FFFD}\u{FFFD}\u{FFFD}\u{FFFD}")
    }

    @Test("EOF 时残缺序列被替换而非保留")
    func flushReplacesIncompleteSequence() {
        let decoder = StreamingUTF8Decoder()
        #expect(decoder.decode(Data([0xE4, 0xB8])) == nil)
        #expect(decoder.flush() == "\u{FFFD}")
        #expect(decoder.flush() == nil)
    }
}

// MARK: - Helpers

private func makeCoverageTemporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("KitShellCoverage-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func readCoveragePID(from url: URL) throws -> Int32 {
    let raw = try String(contentsOf: url, encoding: .utf8)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    return Int32(raw) ?? -1
}

private func isCoverageProcessRunning(_ pid: Int32) -> Bool {
    guard pid > 0 else { return false }
    return kill(pid, 0) == 0
}

private final class CoverageLockedText: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = ""

    var value: String {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func append(_ text: String) {
        lock.lock()
        storage += text
        lock.unlock()
    }
}
