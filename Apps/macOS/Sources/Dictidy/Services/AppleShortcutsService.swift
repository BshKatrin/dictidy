import AppKit
import Foundation
import DictidyCore

/// Runs user-configured macOS Shortcuts via `/usr/bin/shortcuts` for text rewriting.
enum AppleShortcutsService {
    private static let executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")

    @MainActor
    static func openShortcutsApp() {
        let appURL = URL(fileURLWithPath: "/System/Applications/Shortcuts.app")
        if FileManager.default.fileExists(atPath: appURL.path) {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        } else if let url = URL(string: "shortcuts://") {
            NSWorkspace.shared.open(url)
        }
    }

    static func listInstalledShortcuts() async throws -> [String] {
        try await AppleShortcutsClient.listInstalled {
            let result = try await runProcess(arguments: ["list"], timeoutSeconds: 15)
            guard result.exitCode == 0 else {
                let detail = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                throw AppleShortcutsError.failed(detail.isEmpty ? "Couldn't read Shortcuts list." : detail)
            }
            return result.stdout
        }
    }

    static func run(shortcutName: String, prompt: String, timeoutSeconds: TimeInterval = 120) async throws -> String {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        // A `.txt` extension ensures Shortcuts treats the input file as plain UTF-8 text.
        let inputURL = dir.appendingPathComponent("input.txt")
        let outputURL = dir.appendingPathComponent("output.txt")
        try Data(prompt.utf8).write(to: inputURL, options: .atomic)

        let arguments = [
            "run", shortcutName,
            "--input-path", inputURL.path,
            "--output-path", outputURL.path,
            "--output-type", "public.utf8-plain-text"
        ]
        let result = try await runProcess(arguments: arguments, timeoutSeconds: timeoutSeconds)
        try Task.checkCancellation()

        guard result.exitCode == 0 else {
            throw AppleShortcutsClient.failureError(
                shortcutName: shortcutName,
                exitCode: result.exitCode,
                stderr: result.stderr
            )
        }

        let fileOutput = (try? String(contentsOf: outputURL, encoding: .utf8)) ?? ""
        let raw = fileOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? result.stdout : fileOutput
        return try AppleShortcutsClient.validateOutput(raw)
    }

    // MARK: - Subprocess execution

    private struct ProcessResult: Sendable {
        let exitCode: Int32
        let stdout: String
        let stderr: String
    }

    private final class ProcessBox: @unchecked Sendable {
        private let lock = NSLock()
        private var process: Process?
        private var terminatedByCancelOrTimeout = false

        func set(_ process: Process) {
            lock.lock()
            let alreadyCancelled = terminatedByCancelOrTimeout
            self.process = process
            lock.unlock()
            if alreadyCancelled, process.isRunning { process.terminate() }
        }

        func terminate() {
            lock.lock()
            terminatedByCancelOrTimeout = true
            let p = process
            lock.unlock()
            if let p, p.isRunning { p.terminate() }
        }
    }

    private static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("dictidy-shortcuts-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        return dir
    }

    private static func runProcess(arguments: [String], timeoutSeconds: TimeInterval) async throws -> ProcessResult {
        try Task.checkCancellation()
        guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
            throw AppleShortcutsError.failed("The macOS Shortcuts command-line tool (/usr/bin/shortcuts) is unavailable.")
        }

        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let stdoutURL = dir.appendingPathComponent("stdout.txt")
        let stderrURL = dir.appendingPathComponent("stderr.txt")
        FileManager.default.createFile(atPath: stdoutURL.path, contents: nil, attributes: [.posixPermissions: 0o600])
        FileManager.default.createFile(atPath: stderrURL.path, contents: nil, attributes: [.posixPermissions: 0o600])

        let stdoutHandle = try FileHandle(forWritingTo: stdoutURL)
        let stderrHandle = try FileHandle(forWritingTo: stderrURL)
        defer {
            try? stdoutHandle.close()
            try? stderrHandle.close()
        }

        let box = ProcessBox()
        let timedOut = TimedOutFlag()

        let exitCode: Int32 = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let process = Process()
                process.executableURL = executableURL
                process.arguments = arguments
                process.standardInput = FileHandle.nullDevice
                process.standardOutput = stdoutHandle
                process.standardError = stderrHandle

                let timeoutItem = DispatchWorkItem {
                    timedOut.mark()
                    box.terminate()
                }

                process.terminationHandler = { finished in
                    timeoutItem.cancel()
                    continuation.resume(returning: finished.terminationStatus)
                }

                do {
                    try process.run()
                    box.set(process)
                    DispatchQueue.global(qos: .utility).asyncAfter(
                        deadline: .now() + timeoutSeconds,
                        execute: timeoutItem
                    )
                } catch {
                    timeoutItem.cancel()
                    continuation.resume(throwing: AppleShortcutsError.failed(error.localizedDescription))
                }
            }
        } onCancel: {
            box.terminate()
        }

        try Task.checkCancellation()
        if timedOut.isSet {
            throw AppleShortcutsError.failed("Timed out after \(Int(timeoutSeconds)) seconds.")
        }

        let stdout = (try? String(contentsOf: stdoutURL, encoding: .utf8)) ?? ""
        let stderr = (try? String(contentsOf: stderrURL, encoding: .utf8)) ?? ""
        return ProcessResult(exitCode: exitCode, stdout: stdout, stderr: stderr)
    }

    private final class TimedOutFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var flag = false
        func mark() { lock.lock(); flag = true; lock.unlock() }
        var isSet: Bool { lock.lock(); defer { lock.unlock() }; return flag }
    }
}
