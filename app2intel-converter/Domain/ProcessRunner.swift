// ProcessRunner.swift
// app2intel-converter
//
// Thin async wrapper around Foundation.Process.
// All tool invocations in the conversion pipeline flow through this component.
// Requirements: 7.1, 7.2, 7.3, 7.4

import Foundation

// MARK: - ProcessResult

/// The captured output of a subprocess invocation.
///
/// Exit codes are surfaced directly to callers; this type never throws on
/// non-zero exit so that each call site can decide how to handle failures.
struct ProcessResult {
    /// The exit status returned by the process.
    let exitCode: Int32
    /// The full contents of the process's standard output, decoded as UTF-8.
    let stdout: String
    /// The full contents of the process's standard error, decoded as UTF-8.
    let stderr: String
}

// MARK: - ProcessRunner

/// An actor that spawns subprocesses and captures their output asynchronously.
///
/// Actor isolation ensures no two `run` invocations race on shared state, and
/// the async interface prevents blocking the main thread while a child process runs.
actor ProcessRunner {

    // MARK: Running processes

    /// Launches `executable` with `arguments`, optionally overriding the environment,
    /// and returns a `ProcessResult` containing the exit code and captured output.
    ///
    /// - Parameters:
    ///   - executable: The absolute path to the executable (e.g. `/usr/bin/lipo`).
    ///   - arguments: The command-line arguments to pass.
    ///   - environment: An optional dictionary of environment variables. When `nil`
    ///     the process inherits the current environment.
    /// - Returns: A `ProcessResult` with `exitCode`, `stdout`, and `stderr`.
    ///   Non-zero exit codes are not treated as errors here; inspect `exitCode` at the
    ///   call site.
    func run(
        executable: String,
        arguments: [String],
        environment: [String: String]? = nil
    ) async -> ProcessResult {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments

            if let environment {
                process.environment = environment
            }

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            do {
                try process.run()
            } catch {
                // If the process cannot even be launched, return a synthetic failure.
                continuation.resume(returning: ProcessResult(
                    exitCode: -1,
                    stdout: "",
                    stderr: "Failed to launch \(executable): \(error.localizedDescription)"
                ))
                return
            }

            process.waitUntilExit()

            let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

            let stdout = String(decoding: stdoutData, as: UTF8.self)
            let stderr = String(decoding: stderrData, as: UTF8.self)

            continuation.resume(returning: ProcessResult(
                exitCode: process.terminationStatus,
                stdout: stdout,
                stderr: stderr
            ))
        }
    }

    // MARK: Tool availability

    /// Returns `true` when a file (or directory) exists at `path`.
    ///
    /// Uses `FileManager.default` so the check reflects the real filesystem without
    /// spawning a subprocess.
    nonisolated func toolExists(at path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }
}
