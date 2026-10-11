# Implementation Plan: arm64-to-intel App Converter

## Overview

Build a native macOS SwiftUI app (macOS 13+) that converts Universal Binary `.app` bundles to Intel-only (x86_64). The implementation follows a bottom-up approach: process invocation layer first, then domain components, then the view model, and finally the UI layer. Each step wires into the previous so there is no orphaned code.

## Tasks

- [x] 1. Create Xcode project and directory structure
  - Create a new macOS App Xcode project named `app2intel-converter` targeting macOS 13+
  - Set Swift language version to 5.9+
  - Create the directory groups: `App/`, `ViewModel/`, `Domain/`, `Models/`, `Views/`, `Tests/`
  - Add `Info.plist` entries to declare `NSDocumentsFolderUsageDescription` and enable `com.apple.security.temporary-exception.files.absolute-path.read-only` for sandbox access to system tools
  - _Requirements: 7.1_

- [x] 2. Implement data models
  - [x] 2.1 Create `Models/AppError.swift`
    - Define `AppError: LocalizedError` enum with all cases: `missingTool`, `inputRejected`, `noBinariesFound`, `blockerBinaries`, `alreadyIntelOnly`, `noAppFoundInPackage`, `hdiutilFailed`, `dittoFailed`, `copyFailed`, `lipoFailed`, `unknown`
    - Implement `errorDescription` for each case with user-facing messages referencing specific tool names and paths
    - _Requirements: 6.1, 6.2, 6.3, 6.4_

  - [x] 2.2 Create `Models/ScannedBinary.swift` and `Models/ScanResult.swift`
    - Define `BinaryClassification` enum: `.universal`, `.intelOnly`, `.blockerArm64Only`
    - Define `ScannedBinary` struct with `url: URL`, `relativePath: String`, `classification: BinaryClassification`
    - Define `ScanResult` struct with `universalBinaries`, `intelOnlyBinaries`, `blockerBinaries` arrays; computed properties `canConvert`, `alreadyIntelOnly`, `totalBinaryCount`
    - _Requirements: 3.3, 3.4, 3.5, 3.8, 3.9_

  - [x] 2.3 Create `Models/ConversionWarning.swift`
    - Define `ConversionWarning` enum with `.codesignFailed(stderr: String)`
    - _Requirements: 4.6_

  - [x] 2.4 Write property tests for `ScanResult.canConvert` and `ScanResult.alreadyIntelOnly`
    - **Property 4: Blocker files block conversion and are fully listed** — generate random `ScanResult` values with non-empty blocker arrays; assert `canConvert == false`
    - **Property 5: Clean scan enables conversion** — generate `ScanResult` with empty blockers and non-empty universals; assert `canConvert == true`
    - **Validates: Requirements 3.7, 3.8**

- [x] 3. Implement `ProcessRunner`
  - [x] 3.1 Create `Domain/ProcessRunner.swift`
    - Define `ProcessResult` struct with `exitCode: Int32`, `stdout: String`, `stderr: String`
    - Implement `actor ProcessRunner` with `func run(executable:arguments:environment:) async -> ProcessResult`
    - Use `Pipe` for both stdout and stderr; launch and await termination via `withCheckedContinuation`; decode UTF-8 with lossy fallback
    - Implement `func toolExists(at path: String) -> Bool` using `FileManager.default.fileExists`
    - _Requirements: 7.1, 7.2, 7.3, 7.4_

  - [x] 3.2 Write property test for `ProcessRunner` stdout/stderr capture
    - **Property 9: ProcessResult always captures both stdout and stderr** — invoke `/bin/echo` with known text and `/usr/bin/true` (no output); assert both `stdout` and `stderr` are non-nil strings
    - **Validates: Requirements 7.3**

- [x] 4. Implement `ToolLocator`
  - [x] 4.1 Create `Domain/ToolLocator.swift`
    - Define `RequiredTool: String, CaseIterable` enum with `.lipo`, `.ditto`, `.codesign`, `.plistBuddy` mapped to their absolute paths
    - Implement `struct ToolLocator` with `func missingTool() -> RequiredTool?` iterating `allCases` and checking each path via `FileManager`
    - _Requirements: 6.1_

  - [x] 4.2 Write property test for `ToolLocator`
    - **Property 8: Missing tool errors name the specific tool** — for each `RequiredTool`, verify `missingTool()` returns that tool when the path is absent; verify the `AppError.missingTool` description includes the tool's raw path
    - **Validates: Requirements 6.1**

- [x] 5. Implement `InputResolver`
  - [x] 5.1 Create `Domain/InputResolver.swift`
    - Define `InputType` enum: `.appDirectory`, `.zipArchive`, `.diskImage`
    - Define `ResolvedInput` struct with `appURL: URL`, `tempDirectory: URL?`
    - Implement `actor InputResolver` with `func resolve(_ url: URL) async throws -> ResolvedInput`
    - `.app` path: return directly, no temp dir
    - `.zip` path: run `ditto -x -k <zip> <tempDir>`, search depth ≤ 4 for `.app`, throw `InputResolverError.noAppFound` if missing
    - `.dmg` path: run `hdiutil attach -nobrowse -quiet -mountpoint <mount>`, find `.app` at depth ≤ 2, copy via `ditto`, always `hdiutil detach` in `defer`, throw on failures
    - Define and throw `InputResolverError` for `noAppFound`, `hdiutilFailed`, `dittoFailed`
    - _Requirements: 1.1, 1.2, 1.3, 2.1, 2.2, 2.3, 2.4_

  - [x] 5.2 Write property test for input type validation
    - **Property 1: Invalid file types are always rejected** — generate random file URL extensions not in `{app, zip, dmg}`; assert that `ConverterViewModel.handleDrop` transitions to `.failure(.inputRejected)` for each
    - **Validates: Requirements 1.4**

- [x] 6. Implement `BundleScanner`
  - [x] 6.1 Create `Domain/BundleScanner.swift`
    - Implement `actor BundleScanner` with `func scan(bundle: URL) async throws -> ScanResult`
    - Enumerate regular files using `FileManager.default.enumerator`; filter to executables and files with `dylib`/`so` extension
    - Run `lipo -info <file>` per candidate; skip on non-zero exit
    - Parse `lipo -info` stdout: classify as `.universal`, `.intelOnly`, or `.blockerArm64Only` per design rules
    - Collect results into `ScanResult`; throw `AppError.noBinariesFound` if no Mach-O binaries found
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6_

  - [x] 6.2 Write property test for lipo output classification
    - **Property 3: Lipo output classification is exhaustive and correct** — generate arbitrary `lipo -info` output strings; assert the classifier returns exactly one of the three cases and matches the arm64/x86_64 presence rules
    - **Validates: Requirements 3.2, 3.3, 3.4, 3.5**

  - [x] 6.3 Write property test for file enumeration completeness
    - **Property 2: File enumeration is complete** — create a temp directory with a known set of N regular files; assert `BundleScanner` visits exactly N files with no duplicates
    - **Validates: Requirements 3.1**

- [x] 7. Checkpoint — Domain layer complete
  - Ensure all tests pass, ask the user if questions arise.

- [x] 8. Implement `ConversionEngine`
  - [x] 8.1 Create `Domain/ConversionEngine.swift`
    - Define `ConversionProgress` struct with `completedCount: Int`, `totalCount: Int`, `currentFile: String`
    - Implement `actor ConversionEngine` with `func convert(sourceBundle:scanResult:outputURL:progress:) async throws -> URL`
    - Step 1: `ditto <source> <outputURL>`; throw `AppError.copyFailed` on failure
    - Step 2: iterate `scanResult.universalBinaries`, run `lipo <bin> -thin x86_64 -output <bin>` on the corresponding path in the output bundle; invoke progress callback after each; on any failure delete `outputURL` and throw `AppError.lipoFailed`
    - Step 3: check `PlistBuddy -c "Print :LSArchitecturePriority"` on `Contents/Info.plist`; if exit 0 run `PlistBuddy -c "Delete :LSArchitecturePriority"`
    - Step 4: run `codesign --force --deep --sign - <outputURL>`; non-zero exit returns `ConversionWarning.codesignFailed` alongside success rather than throwing
    - Use `defer`-guarded `committed` flag for cleanup-on-failure semantics
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 6.2, 6.3_

  - [x] 8.2 Write property test for thinning coverage
    - **Property 6: Every universal binary is thinned exactly once** — supply a mock `ScanResult` with N universal binaries; assert `ConversionEngine` invokes the lipo step exactly N times on distinct paths
    - **Validates: Requirements 4.3**

- [x] 9. Implement `ConverterViewModel`
  - [x] 9.1 Create `ViewModel/ConverterViewModel.swift`
    - Define `AppState` enum with all cases: `idle`, `inputAccepted`, `resolving`, `scanning`, `scanComplete`, `converting`, `success`, `failure`
    - Implement `@Observable final class ConverterViewModel` with `var state: AppState = .idle`
    - Implement computed properties: `canConvert`, `acceptsDrops`, `isRunning`
    - Implement `func handleDrop(providers: [NSItemProvider]) async` — validate extension, resolve input, scan bundle, transition state machine
    - Implement `func handleClear()` — clean up temp directories, transition to `.idle`
    - Implement `func startConversion()` — present `NSSavePanel`, then call `ConversionEngine.convert`, update state
    - Implement `func revealInFinder(url: URL)` — call `NSWorkspace.shared.activateFileViewerSelecting`
    - _Requirements: 1.4, 1.5, 4.1, 5.1, 5.2, 5.3, 5.4_

  - [x] 9.2 Write property test for UI liveness after job completion
    - **Property 7: UI always returns to interactive state after job completion** — simulate success, lipo failure, ditto failure, and codesign warning outcomes; assert `isRunning == false` and `acceptsDrops == true` after each
    - **Validates: Requirements 5.4**

- [x] 10. Checkpoint — ViewModel and domain wired together
  - Ensure all tests pass, ask the user if questions arise.

- [x] 11. Implement Views
  - [x] 11.1 Create `App/App2IntelApp.swift` and `App/ContentView.swift`
    - Write `@main App2IntelApp` struct with `WindowGroup { ContentView() }`
    - Implement `ContentView` switching over `viewModel.state` to render the correct child view
    - Set `.frame(minWidth: 480, minHeight: 320)` on the root container
    - _Requirements: 5.1, 5.3_

  - [x] 11.2 Create `Views/DropTargetView.swift`
    - Render a rounded-rectangle drop zone with dashed border and `arrow.down.app` SF Symbol
    - Wire `.onDrop(of: [.fileURL], isTargeted:)` to `viewModel.handleDrop`
    - Display the accepted Input Package filename when `state == .inputAccepted`
    - Grey out and disable interaction when `viewModel.isRunning`
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 5.3_

  - [x] 11.3 Create `Views/ScanResultView.swift`
    - Show counts of universal and intel-only binaries
    - Show blocker list (each relative path on its own line) when blockers exist
    - Enable the "Convert…" button only when `viewModel.canConvert`
    - Wire "Convert…" to `viewModel.startConversion()`
    - _Requirements: 3.6, 3.7, 3.8, 3.9, 4.1_

  - [x] 11.4 Create `Views/ConversionProgressView.swift`
    - Render an indeterminate `ProgressView` spinner
    - Display "Thinning X of Y: `<filename>`" from `ConversionProgress`
    - _Requirements: 5.1, 5.2, 5.3_

  - [x] 11.5 Create `Views/SuccessView.swift`
    - Show checkmark icon and "Conversion complete" heading
    - Show inline codesign warning if `warnings` is non-empty
    - Wire "Reveal in Finder" to `viewModel.revealInFinder`
    - Wire "Convert Another" to `viewModel.handleClear()`
    - _Requirements: 4.6, 4.7, 5.4_

  - [x] 11.6 Create `Views/ErrorView.swift`
    - Show warning icon and `error.localizedDescription`
    - Wire "Try Again" to `viewModel.handleClear()`
    - _Requirements: 2.3, 2.4, 3.6, 3.7, 6.1, 6.2, 6.3, 6.4_

- [x] 12. Wire scanning and resolving status views
  - Add a `ScanningView` (spinner + "Scanning…" label) rendered during `.resolving` and `.scanning` states
  - Ensure `ContentView` routes `.resolving` and `.scanning` to this view
  - _Requirements: 5.1_

- [x] 13. Final checkpoint — Full integration
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP
- Property tests validate universal correctness properties; unit tests validate specific examples and edge cases
- All domain actors (`ProcessRunner`, `InputResolver`, `BundleScanner`, `ConversionEngine`) must run off the main thread; the view model dispatches back to `@MainActor` for state updates
- The app sandbox requires entitlements for reading from arbitrary paths and executing system tools — review `app2intel-converter.entitlements` during task 1
- Temporary directories created by `InputResolver` must be cleaned up in `handleClear()` and on any failure transition

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["2.1", "2.2", "2.3"] },
    { "id": 1, "tasks": ["2.4", "3.1"] },
    { "id": 2, "tasks": ["3.2", "4.1"] },
    { "id": 3, "tasks": ["4.2", "5.1"] },
    { "id": 4, "tasks": ["5.2", "6.1"] },
    { "id": 5, "tasks": ["6.2", "6.3", "8.1"] },
    { "id": 6, "tasks": ["8.2", "9.1"] },
    { "id": 7, "tasks": ["9.2", "11.1"] },
    { "id": 8, "tasks": ["11.2", "11.3", "11.4", "11.5", "11.6"] },
    { "id": 9, "tasks": ["12"] }
  ]
}
```
