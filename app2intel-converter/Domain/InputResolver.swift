// InputResolver.swift
// app2intel-converter
//
// Unpacks .zip and .dmg inputs to locate the inner .app bundle.
// Requirements: 1.1, 1.2, 1.3, 2.1, 2.2, 2.3, 2.4

import Foundation

/// Describes the type of input package provided by the user.
enum InputType: Equatable, Sendable {
    case appDirectory(URL)
    case zipArchive(URL)
    case diskImage(URL)
}

/// The result of resolving an input package to a local `.app` directory.
struct ResolvedInput: Sendable {
    /// The local path to the resolved `.app` bundle.
    let appURL: URL
    /// The temporary directory created to hold extracted contents, or `nil` if the
    /// input was already an existing `.app` on disk.
    let tempDirectory: URL?
}

/// Resolves `.app`, `.zip`, or `.dmg` inputs into a usable `.app` directory.
actor InputResolver {
    private let processRunner: ProcessRunner

    init(processRunner: ProcessRunner = ProcessRunner()) {
        self.processRunner = processRunner
    }

    /// Resolves `url` to a `.app` bundle, extracting or mounting if necessary.
    ///
    /// - Parameter url: The file URL of the `.app`, `.zip`, or `.dmg`.
    /// - Returns: A `ResolvedInput` with the `.app` path and optional temp directory.
    func resolve(_ url: URL) async throws -> ResolvedInput {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "app":
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
                throw AppError.inputRejected(reason: "The selected .app is not a valid directory.")
            }
            return ResolvedInput(appURL: url, tempDirectory: nil)

        case "zip":
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("app2intel-zip-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

            let dittoResult = await processRunner.run(
                executable: "/usr/bin/ditto",
                arguments: ["-x", "-k", url.path, tempDir.path]
            )

            guard dittoResult.exitCode == 0 else {
                try? FileManager.default.removeItem(at: tempDir)
                throw AppError.dittoFailed(stderr: dittoResult.stderr)
            }

            guard let appURL = findAppBundle(in: tempDir, maxDepth: 4) else {
                try? FileManager.default.removeItem(at: tempDir)
                throw AppError.noAppFoundInPackage(url)
            }

            return ResolvedInput(appURL: appURL, tempDirectory: tempDir)

        case "dmg":
            let mountDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("app2intel-mnt-\(UUID().uuidString)", isDirectory: true)
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("app2intel-dmg-\(UUID().uuidString)", isDirectory: true)

            try FileManager.default.createDirectory(at: mountDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

            let attachResult = await processRunner.run(
                executable: "/usr/bin/hdiutil",
                arguments: ["attach", "-nobrowse", "-quiet", "-mountpoint", mountDir.path, url.path]
            )

            guard attachResult.exitCode == 0 else {
                try? FileManager.default.removeItem(at: mountDir)
                try? FileManager.default.removeItem(at: tempDir)
                throw AppError.hdiutilFailed(stderr: attachResult.stderr)
            }

            defer {
                Task {
                    _ = await processRunner.run(
                        executable: "/usr/bin/hdiutil",
                        arguments: ["detach", "-quiet", mountDir.path]
                    )
                    try? FileManager.default.removeItem(at: mountDir)
                }
            }

            guard let mountedApp = findAppBundle(in: mountDir, maxDepth: 2) else {
                try? FileManager.default.removeItem(at: tempDir)
                throw AppError.noAppFoundInPackage(url)
            }

            let copiedAppURL = tempDir.appendingPathComponent(mountedApp.lastPathComponent, isDirectory: true)
            let copyResult = await processRunner.run(
                executable: "/usr/bin/ditto",
                arguments: [mountedApp.path, copiedAppURL.path]
            )

            guard copyResult.exitCode == 0 else {
                try? FileManager.default.removeItem(at: tempDir)
                throw AppError.dittoFailed(stderr: copyResult.stderr)
            }

            return ResolvedInput(appURL: copiedAppURL, tempDirectory: tempDir)

        default:
            throw AppError.inputRejected(
                reason: "Unsupported file extension '.\(url.pathExtension)'. Please provide a .app, .zip, or .dmg file."
            )
        }
    }

    /// Recursively searches for the first `.app` directory up to `maxDepth`.
    private func findAppBundle(in root: URL, maxDepth: Int) -> URL? {
        let fileManager = FileManager.default
        var queue: [(url: URL, depth: Int)] = [(root, 0)]

        while !queue.isEmpty {
            let (currentURL, depth) = queue.removeFirst()
            if depth > 0 && currentURL.pathExtension.lowercased() == "app" {
                var isDir: ObjCBool = false
                if fileManager.fileExists(atPath: currentURL.path, isDirectory: &isDir), isDir.boolValue {
                    return currentURL
                }
            }

            if depth < maxDepth {
                guard let contents = try? fileManager.contentsOfDirectory(
                    at: currentURL,
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }

                for child in contents {
                    var isDir: ObjCBool = false
                    if fileManager.fileExists(atPath: child.path, isDirectory: &isDir), isDir.boolValue {
                        if child.pathExtension.lowercased() == "app" {
                            return child
                        }
                        queue.append((child, depth + 1))
                    }
                }
            }
        }
        return nil
    }
}
