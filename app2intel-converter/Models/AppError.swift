// AppError.swift
// app2intel-converter
//
// Defines all user-facing error cases for the conversion pipeline.
// Requirements: 6.1, 6.2, 6.3, 6.4

import Foundation

// Note: RequiredTool is declared in Domain/ToolLocator.swift.
// This file forward-references it; compilation succeeds once that file is added
// to the target.

enum AppError: LocalizedError, Equatable, Sendable {

    // MARK: - Cases

    /// A required system tool (`lipo`, `ditto`, `codesign`, or `PlistBuddy`)
    /// was not found at its expected path.
    case missingTool(RequiredTool)

    /// The dropped file's type is not accepted (not `.app`, `.zip`, or `.dmg`).
    case inputRejected(reason: String)

    /// The bundle contains no Mach-O binaries at all.
    case noBinariesFound

    /// One or more binaries inside the bundle are ARM64-only and cannot be
    /// thinned to x86_64. The associated value lists their relative paths.
    case blockerBinaries([String])

    /// Every binary in the bundle is already Intel-only; there is nothing to thin.
    case alreadyIntelOnly

    /// A `.zip` or `.dmg` was extracted/mounted successfully, but no `.app`
    /// bundle was found inside at the expected search depth.
    case noAppFoundInPackage(URL)

    /// `hdiutil attach` exited with a non-zero status.
    case hdiutilFailed(stderr: String)

    /// `ditto -x -k` (zip extraction) exited with a non-zero status.
    case dittoFailed(stderr: String)

    /// `ditto` copy of the source bundle to the output path failed.
    case copyFailed(stderr: String)

    /// `lipo -thin x86_64` failed for a specific binary.
    case lipoFailed(relativePath: String, stderr: String)

    /// An unexpected, unclassified error occurred.
    case unknown(String)

    // MARK: - LocalizedError

    var errorDescription: String? {
        switch self {
        case .missingTool(let tool):
            return """
                Required tool not found: \(tool.rawValue)
                Please install Xcode Command Line Tools by running:
                xcode-select --install
                """

        case .inputRejected(let reason):
            return reason

        case .noBinariesFound:
            return "No Mach-O binaries were found inside the bundle. Nothing to convert."

        case .blockerBinaries(let paths):
            let list = paths.map { "  • \($0)" }.joined(separator: "\n")
            return """
                Conversion is not possible because the following binaries are \
                ARM64-only and cannot be translated to x86_64:
                \(list)
                """

        case .alreadyIntelOnly:
            return "This app bundle is already Intel-only (x86_64). No conversion needed."

        case .noAppFoundInPackage(let packageURL):
            return "No .app bundle was found inside \"\(packageURL.lastPathComponent)\". Make sure the archive contains a valid macOS application."

        case .hdiutilFailed(let stderr):
            let detail = stderr.isEmpty ? "(no output)" : stderr
            return "Failed to mount the disk image.\nhdiutil output: \(detail)"

        case .dittoFailed(let stderr):
            let detail = stderr.isEmpty ? "(no output)" : stderr
            return "Failed to extract the archive.\nditto output: \(detail)"

        case .copyFailed(let stderr):
            let detail = stderr.isEmpty ? "(no output)" : stderr
            return "Failed to copy the app bundle to the output location.\nditto output: \(detail)"

        case .lipoFailed(let relativePath, let stderr):
            let detail = stderr.isEmpty ? "(no output)" : stderr
            return "Failed to thin binary \"\(relativePath)\".\nlipo output: \(detail)"

        case .unknown(let message):
            return "An unexpected error occurred: \(message)"
        }
    }
}
