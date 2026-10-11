// ConversionEngine.swift
// app2intel-converter
//
// Thinning, plist cleansing, and ad-hoc re-signing engine.
// Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 6.2, 6.3

import Foundation

/// Progress information reported during a conversion job.
struct ConversionProgress: Sendable, Equatable {
    /// Number of binaries thinned so far.
    let completedCount: Int
    /// Total number of universal binaries to thin.
    let totalCount: Int
    /// Name or relative path of the file currently being processed.
    let currentFile: String
}

/// Executes the end-to-end conversion process for a verified `ScanResult`.
actor ConversionEngine {
    private let processRunner: ProcessRunner

    init(processRunner: ProcessRunner = ProcessRunner()) {
        self.processRunner = processRunner
    }

    /// Converts `sourceBundle` into an Intel-only bundle at `outputURL`.
    ///
    /// - Parameters:
    ///   - sourceBundle: The original `.app` bundle URL.
    ///   - scanResult: The pre-conversion scan results.
    ///   - outputURL: The destination URL where the thinned `.app` will be created.
    ///   - progress: Callback invoked as each binary is thinned.
    /// - Returns: A tuple of the final output URL and any non-fatal warnings (e.g. codesign failures).
    /// - Throws: `AppError.copyFailed` or `AppError.lipoFailed` on failure.
    func convert(
        sourceBundle: URL,
        scanResult: ScanResult,
        outputURL: URL,
        progress: @Sendable (ConversionProgress) -> Void
    ) async throws -> (outputURL: URL, warnings: [ConversionWarning]) {
        let fileManager = FileManager.default

        // Step 1: Copy the source bundle to destination using ditto.
        let copyResult = await processRunner.run(
            executable: "/usr/bin/ditto",
            arguments: [sourceBundle.path, outputURL.path]
        )

        guard copyResult.exitCode == 0 else {
            throw AppError.copyFailed(stderr: copyResult.stderr)
        }

        var committed = false
        defer {
            if !committed {
                try? fileManager.removeItem(at: outputURL)
            }
        }

        // Step 2: Thin every universal binary to x86_64.
        let total = scanResult.universalBinaries.count
        for (index, binary) in scanResult.universalBinaries.enumerated() {
            let targetBinaryURL = outputURL.appendingPathComponent(binary.relativePath)

            let lipoResult = await processRunner.run(
                executable: "/usr/bin/lipo",
                arguments: [targetBinaryURL.path, "-thin", "x86_64", "-output", targetBinaryURL.path]
            )

            guard lipoResult.exitCode == 0 else {
                throw AppError.lipoFailed(relativePath: binary.relativePath, stderr: lipoResult.stderr)
            }

            let fileName = (binary.relativePath as NSString).lastPathComponent
            progress(ConversionProgress(
                completedCount: index + 1,
                totalCount: total,
                currentFile: fileName
            ))
        }

        // Step 3: Remove LSArchitecturePriority from Info.plist if present.
        let plistURL = outputURL.appendingPathComponent("Contents/Info.plist")
        if fileManager.fileExists(atPath: plistURL.path) {
            let checkPlist = await processRunner.run(
                executable: "/usr/libexec/PlistBuddy",
                arguments: ["-c", "Print :LSArchitecturePriority", plistURL.path]
            )

            if checkPlist.exitCode == 0 {
                _ = await processRunner.run(
                    executable: "/usr/libexec/PlistBuddy",
                    arguments: ["-c", "Delete :LSArchitecturePriority", plistURL.path]
                )
            }
        }

        // Once codesign starts, output is committed and will not be deleted on signing warning.
        committed = true

        // Step 4: Ad-hoc code signing.
        var warnings: [ConversionWarning] = []
        let signResult = await processRunner.run(
            executable: "/usr/bin/codesign",
            arguments: ["--force", "--deep", "--sign", "-", outputURL.path]
        )

        if signResult.exitCode != 0 {
            warnings.append(.codesignFailed(stderr: signResult.stderr))
        }

        return (outputURL: outputURL, warnings: warnings)
    }
}
