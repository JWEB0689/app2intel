// BundleScanner.swift
// app2intel-converter
//
// Scans a .app bundle and classifies all Mach-O binaries by architecture.
// Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6

import Foundation

/// Recursively scans a `.app` bundle, invokes `lipo -info` on candidate files,
/// and returns a classified `ScanResult`.
actor BundleScanner {
    private let processRunner: ProcessRunner

    init(processRunner: ProcessRunner = ProcessRunner()) {
        self.processRunner = processRunner
    }

    /// Classifies `lipo -info` stdout into a `BinaryClassification`.
    ///
    /// - Parameter lipoOutput: The stdout string from `lipo -info`.
    /// - Returns: `.universal`, `.intelOnly`, or `.blockerArm64Only`.
    static func classify(lipoOutput: String) -> BinaryClassification {
        let hasX86 = lipoOutput.contains("x86_64")
        let hasArm = lipoOutput.contains("arm64")

        if hasX86 && hasArm {
            return .universal
        } else if hasX86 {
            return .intelOnly
        } else {
            return .blockerArm64Only
        }
    }

    /// Scans `bundle` for Mach-O binaries and classifies each one.
    ///
    /// - Parameter bundle: The `.app` directory URL.
    /// - Returns: A `ScanResult` partitioning binaries into universal, intelOnly, and blocker arrays.
    /// - Throws: `AppError.noBinariesFound` if no Mach-O binaries are found.
    func scan(bundle: URL) async throws -> ScanResult {
        let fileManager = FileManager.default
        let prefix = bundle.path.hasSuffix("/") ? bundle.path : bundle.path + "/"

        guard let enumerator = fileManager.enumerator(
            at: bundle,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: []
        ) else {
            throw AppError.noBinariesFound
        }

        var candidateURLs: [URL] = []
        while let fileURL = enumerator.nextObject() as? URL {
            guard let resourceValues = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]),
                  resourceValues.isRegularFile == true else {
                continue
            }

            let ext = fileURL.pathExtension.lowercased()
            let isDylibOrSo = (ext == "dylib" || ext == "so")
            let isExecutable = fileManager.isExecutableFile(atPath: fileURL.path)

            if isDylibOrSo || isExecutable {
                candidateURLs.append(fileURL)
            }
        }

        var universals: [ScannedBinary] = []
        var intelOnlys: [ScannedBinary] = []
        var blockers: [ScannedBinary] = []

        for fileURL in candidateURLs {
            let lipoResult = await processRunner.run(
                executable: "/usr/bin/lipo",
                arguments: ["-info", fileURL.path]
            )

            // If lipo -info exited non-zero, this is not a Mach-O binary. Skip it.
            guard lipoResult.exitCode == 0 else { continue }

            let relPath = fileURL.path.hasPrefix(prefix)
                ? String(fileURL.path.dropFirst(prefix.count))
                : fileURL.lastPathComponent

            let classification = Self.classify(lipoOutput: lipoResult.stdout)
            let binary = ScannedBinary(
                url: fileURL,
                relativePath: relPath,
                classification: classification
            )

            switch classification {
            case .universal:
                universals.append(binary)
            case .intelOnly:
                intelOnlys.append(binary)
            case .blockerArm64Only:
                blockers.append(binary)
            }
        }

        let total = universals.count + intelOnlys.count + blockers.count
        guard total > 0 else {
            throw AppError.noBinariesFound
        }

        return ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: intelOnlys,
            blockerBinaries: blockers
        )
    }
}
