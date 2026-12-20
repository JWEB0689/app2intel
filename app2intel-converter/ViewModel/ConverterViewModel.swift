// ConverterViewModel.swift
// app2intel-converter
//
// Application state machine and business logic coordinator.
// Requirements: 1.4, 1.5, 4.1, 5.1, 5.2, 5.3, 5.4

import Foundation
import Observation
import AppKit
import UniformTypeIdentifiers

/// Coordinates UI state, input ingestion, and conversion orchestration.
@Observable
final class ConverterViewModel: @unchecked Sendable {

    // MARK: - State Machine

    enum AppState: Equatable {
        case idle
        case inputAccepted(url: URL)
        case resolving
        case scanning(url: URL)
        case scanComplete(ScanResult, sourceApp: URL)
        case converting(progress: ConversionProgress)
        case success(outputURL: URL, warnings: [ConversionWarning])
        case failure(AppError)
    }

    var state: AppState = .idle
    private var tempDirectoryToClean: URL?

    let toolLocator: ToolLocator
    let inputResolver: InputResolver
    let bundleScanner: BundleScanner
    let conversionEngine: ConversionEngine

    init(
        toolLocator: ToolLocator = ToolLocator(),
        inputResolver: InputResolver = InputResolver(),
        bundleScanner: BundleScanner = BundleScanner(),
        conversionEngine: ConversionEngine = ConversionEngine()
    ) {
        self.toolLocator = toolLocator
        self.inputResolver = inputResolver
        self.bundleScanner = bundleScanner
        self.conversionEngine = conversionEngine
    }

    deinit {
        if let temp = tempDirectoryToClean {
            try? FileManager.default.removeItem(at: temp)
        }
    }

    // MARK: - Derived Properties

    /// `true` when the app is in a valid state to perform conversion.
    var canConvert: Bool {
        if case .scanComplete(let scanResult, _) = state {
            return scanResult.canConvert
        }
        return false
    }

    /// `true` when the drop target should accept drag & drop interactions.
    var acceptsDrops: Bool {
        switch state {
        case .resolving, .scanning, .converting:
            return false
        default:
            return true
        }
    }

    /// `true` while a background job is actively running.
    var isRunning: Bool {
        switch state {
        case .resolving, .scanning, .converting:
            return true
        default:
            return false
        }
    }

    // MARK: - Drop Handling

    /// Handles drop events from SwiftUI's `.onDrop`.
    func handleDrop(providers: [NSItemProvider]) async {
        guard acceptsDrops else { return }
        guard let provider = providers.first else { return }

        guard let item = try? await provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) else {
            state = .failure(.inputRejected(reason: "Could not read dropped file."))
            return
        }

        let url: URL?
        if let data = item as? Data {
            url = URL(dataRepresentation: data, relativeTo: nil)
        } else if let droppedURL = item as? URL {
            url = droppedURL
        } else {
            url = nil
        }

        guard let targetURL = url else {
            state = .failure(.inputRejected(reason: "Invalid file dropped."))
            return
        }

        await processInput(targetURL)
    }

    /// Processes an input package URL by checking tools, resolving, and scanning.
    func processInput(_ url: URL) async {
        let ext = url.pathExtension.lowercased()
        guard ["app", "zip", "dmg"].contains(ext) else {
            state = .failure(.inputRejected(
                reason: "Unsupported file extension '.\(url.pathExtension)'. Please drop a .app, .zip, or .dmg file."
            ))
            return
        }

        if let missing = toolLocator.missingTool() {
            state = .failure(.missingTool(missing))
            return
        }

        state = .resolving

        do {
            let resolved = try await inputResolver.resolve(url)
            if let oldTemp = self.tempDirectoryToClean, oldTemp != resolved.tempDirectory {
                try? FileManager.default.removeItem(at: oldTemp)
            }
            self.tempDirectoryToClean = resolved.tempDirectory

            state = .scanning(url: resolved.appURL)
            let scanResult = try await bundleScanner.scan(bundle: resolved.appURL)

            if scanResult.canConvert {
                state = .scanComplete(scanResult, sourceApp: resolved.appURL)
            } else if scanResult.alreadyIntelOnly {
                state = .failure(.alreadyIntelOnly)
            } else if !scanResult.blockerBinaries.isEmpty {
                state = .failure(.blockerBinaries(scanResult.blockerBinaries.map { $0.relativePath }))
            } else {
                state = .failure(.noBinariesFound)
            }
        } catch let appError as AppError {
            state = .failure(appError)
        } catch {
            state = .failure(.unknown(error.localizedDescription))
        }
    }

    // MARK: - Intent Handlers

    /// Cleans up any extracted temporary directories and returns state to `.idle`.
    func handleClear() {
        if let temp = tempDirectoryToClean {
            try? FileManager.default.removeItem(at: temp)
            tempDirectoryToClean = nil
        }
        state = .idle
    }

    /// Displays a save dialog to choose destination and begins the conversion job.
    @MainActor
    func startConversion() {
        guard case .scanComplete(let scanResult, let sourceApp) = state else { return }

        let savePanel = NSSavePanel()
        savePanel.canCreateDirectories = true
        let defaultBase = sourceApp.deletingPathExtension().lastPathComponent
        savePanel.nameFieldStringValue = "\(defaultBase)-Intel.app"
        savePanel.allowedContentTypes = [UTType.application]

        let response = savePanel.runModal()
        guard response == .OK, let outputURL = savePanel.url else { return }

        state = .converting(progress: ConversionProgress(
            completedCount: 0,
            totalCount: scanResult.universalBinaries.count,
            currentFile: ""
        ))

        Task {
            do {
                let result = try await conversionEngine.convert(
                    sourceBundle: sourceApp,
                    scanResult: scanResult,
                    outputURL: outputURL
                ) { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.state = .converting(progress: progress)
                    }
                }

                self.state = .success(outputURL: result.outputURL, warnings: result.warnings)
            } catch let error as AppError {
                self.state = .failure(error)
            } catch {
                self.state = .failure(.unknown(error.localizedDescription))
            }
        }
    }

    /// Reveals the output file in macOS Finder.
    func revealInFinder(url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
