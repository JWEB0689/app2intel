# Design Document

## arm64-to-intel-app-converter

### Overview

A native macOS SwiftUI application targeting macOS 13+ that converts Universal Binary `.app` bundles to Intel-only (x86_64). The app provides a drag-and-drop interface, scanning the bundle before conversion and invoking `lipo`, `ditto`, `codesign`, and `PlistBuddy` via `Foundation.Process` on a background actor. All UI state is driven by an `@Observable` view model.

---

## Architecture

The app follows a layered architecture with clear separation between the UI layer, the view model (business logic and state), the conversion domain layer, and the process invocation layer.

```
┌─────────────────────────────────────────────────┐
│                   UI Layer                      │
│  ContentView · DropTargetView · ProgressView    │
│  ErrorView · ScanResultView · SuccessView       │
└─────────────────┬───────────────────────────────┘
                  │ @Observable binding
┌─────────────────▼───────────────────────────────┐
│              ConverterViewModel                 │
│  Owns app state machine · drives UI updates     │
└──────┬─────────────────────────┬────────────────┘
       │                         │
┌──────▼──────────┐   ┌──────────▼──────────────┐
│  InputResolver  │   │   ConversionEngine      │
│ .zip/.dmg/.app  │   │  scan · thin · sign     │
│ extraction      │   │                         │
└──────┬──────────┘   └──────────┬──────────────┘
       │                         │
       └────────────┬────────────┘
                    │
┌───────────────────▼─────────────────────────────┐
│              ProcessRunner                      │
│  Foundation.Process wrapper · captures          │
│  stdout+stderr · async/await                    │
└─────────────────────────────────────────────────┘
```

---

## Components

### 1. ProcessRunner

Thin async wrapper around `Foundation.Process`. All tool invocations flow through this single component.

```swift
struct ProcessResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String
}

actor ProcessRunner {
    /// Runs an executable with the given arguments.
    /// Captures stdout and stderr independently.
    /// Never throws on non-zero exit — callers inspect exitCode.
    func run(
        executable: String,
        arguments: [String],
        environment: [String: String]? = nil
    ) async -> ProcessResult

    /// Convenience: returns the output of `which <tool>` to locate tools.
    func toolExists(at path: String) -> Bool
}
```

Implementation notes:
- Uses `Pipe` for both stdout and stderr.
- Launches the process and awaits termination via `withCheckedContinuation`.
- Decodes pipe data as UTF-8, falling back to lossy conversion.
- Never blocks the main thread (actor isolation on a background executor).

---

### 2. ToolLocator

Validates that each required system tool is available before a conversion job starts.

```swift
enum RequiredTool: String, CaseIterable {
    case lipo        = "/usr/bin/lipo"
    case ditto       = "/usr/bin/ditto"
    case codesign    = "/usr/bin/codesign"
    case plistBuddy  = "/usr/libexec/PlistBuddy"
}

struct ToolLocator {
    /// Returns the first tool that does not exist at its expected path,
    /// or nil if all tools are present.
    func missingTool() -> RequiredTool?
}
```

---

### 3. InputResolver

Resolves any of the three accepted input types to a `.app` directory in a temporary location.

```swift
enum InputType {
    case appDirectory(URL)
    case zipArchive(URL)
    case diskImage(URL)
}

struct ResolvedInput {
    let appURL: URL         // Path to the .app directory
    let tempDirectory: URL? // Non-nil if we own a temp dir to clean up
}

actor InputResolver {
    func resolve(_ url: URL) async throws -> ResolvedInput
}
```

Resolution logic:
- `.app`: returned directly; no temp directory.
- `.zip`: runs `ditto -x -k <zip> <tempDir>`, then searches up to depth 4 for a `.app`.
- `.dmg`: runs `hdiutil attach -nobrowse -quiet -mountpoint <tempMount>`, finds the first `.app` at depth ≤ 2, copies via `ditto <src.app> <tempDir/appName.app>`, then detaches with `hdiutil detach`. Uses `defer` to always run detach even on error.

Error types thrown:
- `InputResolverError.noAppFound(package: URL)` — extraction succeeded but no `.app` at expected depth.
- `InputResolverError.hdiutilFailed(stderr: String)` — `hdiutil attach` exited non-zero.
- `InputResolverError.dittoFailed(stderr: String)` — `ditto` extract exited non-zero.

---

### 4. BundleScanner

Recursively enumerates a `.app` bundle and classifies each Mach-O binary.

```swift
enum BinaryClassification {
    case universal          // arm64 + x86_64 — can be thinned
    case intelOnly          // x86_64 only — already done
    case blockerArm64Only   // no x86_64 slice — conversion impossible
}

struct ScannedBinary {
    let url: URL
    let relativePath: String
    let classification: BinaryClassification
}

struct ScanResult {
    let universalBinaries: [ScannedBinary]
    let intelOnlyBinaries: [ScannedBinary]
    let blockerBinaries: [ScannedBinary]

    var totalBinaryCount: Int {
        universalBinaries.count + intelOnlyBinaries.count + blockerBinaries.count
    }
    var canConvert: Bool {
        blockerBinaries.isEmpty && !universalBinaries.isEmpty
    }
    var alreadyIntelOnly: Bool {
        blockerBinaries.isEmpty && universalBinaries.isEmpty && !intelOnlyBinaries.isEmpty
    }
}

actor BundleScanner {
    /// Enumerates all regular files, runs lipo -info on each,
    /// and returns a ScanResult.
    func scan(bundle: URL) async throws -> ScanResult
}
```

Classification logic (mirrors `app2intel.sh`):
1. Enumerate with `FileManager.default.enumerator(at:includingPropertiesForKeys:)` — `isRegularFile` only.
2. Filter: include if extension is `dylib` or `so`, OR if the file is executable (`isExecutable`).
3. Run `lipo -info <file>`. Non-zero exit → skip (not a Mach-O).
4. Parse stdout:
   - Contains both `arm64` and `x86_64` → `.universal`
   - Contains `x86_64` but not `arm64` → `.intelOnly`
   - Anything else → `.blockerArm64Only`

---

### 5. ConversionEngine

Executes the conversion pipeline given a confirmed output path.

```swift
struct ConversionProgress {
    let completedCount: Int
    let totalCount: Int
    let currentFile: String
}

actor ConversionEngine {
    /// Streams progress updates via AsyncStream.
    /// Returns the output bundle URL on success.
    func convert(
        sourceBundle: URL,
        scanResult: ScanResult,
        outputURL: URL,
        progress: @Sendable (ConversionProgress) -> Void
    ) async throws -> URL
}
```

Pipeline steps (matching requirements 4.1–4.7):

```
1. ditto <source> <outputURL>          — copy the bundle
2. for each universalBinary:
     lipo <outBinary> -thin x86_64 -output <outBinary>
     progress callback with updated count + filename
3. PlistBuddy -c "Print :LSArchitecturePriority" <plist>
     if exit 0:  PlistBuddy -c "Delete :LSArchitecturePriority" <plist>
4. codesign --force --deep --sign - <outputURL>
     non-zero exit → warning, keep bundle
```

Error handling within the pipeline:
- `ditto` failure → throw `ConversionError.copyFailed(stderr:)`.
- Any `lipo -thin` failure → delete `outputURL` (cleanup), throw `ConversionError.lipoFailed(relativePath:stderr:)`.
- `codesign` failure → does **not** throw; delivers a `ConversionWarning.codesignFailed(stderr:)` alongside success.

---

### 6. ConverterViewModel

`@Observable` class that owns the full application state machine.

```swift
@Observable
final class ConverterViewModel: @unchecked Sendable {

    // MARK: - State
    enum AppState {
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

    // MARK: - Derived properties (used directly by views)
    var canConvert: Bool { ... }
    var acceptsDrops: Bool { ... }
    var isRunning: Bool { ... }

    // MARK: - Intent handlers
    func handleDrop(providers: [NSItemProvider]) async
    func handleClear()
    func startConversion()        // presents NSSavePanel then calls engine
    func revealInFinder(url: URL)
}
```

State transitions:

```
idle
  └─ drop valid file ──────────────────────────▶ resolving
       resolving
         ├─ resolve ok ──────────────────────────▶ scanning
         └─ resolve fail ─────────────────────────▶ failure
       scanning
         ├─ scan ok (canConvert) ─────────────────▶ scanComplete
         ├─ scan ok (alreadyIntelOnly) ────────────▶ failure (informational)
         ├─ scan ok (blockers) ───────────────────▶ failure (lists blockers)
         └─ scan fail (no binaries) ──────────────▶ failure
       scanComplete
         └─ user clicks Convert ──────────────────▶ converting
       converting
         ├─ success ──────────────────────────────▶ success
         └─ error ────────────────────────────────▶ failure
       success / failure
         └─ user clicks Clear ────────────────────▶ idle
```

---

### 7. UI Layer

#### ContentView

Root container. Switches between views based on `viewModel.state`.

```swift
struct ContentView: View {
    @State var viewModel = ConverterViewModel()

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .inputAccepted:   DropTargetView(viewModel: viewModel)
            case .resolving, .scanning:   ScanningView(viewModel: viewModel)
            case .scanComplete:           ScanResultView(viewModel: viewModel)
            case .converting:             ProgressView(viewModel: viewModel)
            case .success:                SuccessView(viewModel: viewModel)
            case .failure:                ErrorView(viewModel: viewModel)
            }
        }
        .frame(minWidth: 480, minHeight: 320)
    }
}
```

#### DropTargetView

- Rounded rectangle drop zone with dashed border.
- Displays SF Symbol `arrow.down.app` plus instructional text.
- Uses `.onDrop(of: [.fileURL], isTargeted:)` to accept drops.
- Disabled (greyed, non-interactive) when `viewModel.isRunning`.

#### ScanResultView

- Shows counts: universal binaries, intel-only binaries.
- Shows blocker list if present (each relative path on its own line).
- "Convert…" button — enabled only when `viewModel.canConvert`.

#### ProgressView (conversion)

- Indeterminate `ProgressView` spinner.
- Text: "Thinning X of Y: `<filename>`".
- Convert button and drop target are disabled.

#### SuccessView

- Checkmark icon + "Conversion complete" heading.
- "Reveal in Finder" button → `viewModel.revealInFinder`.
- "Convert Another" button → resets to idle.
- Displays codesign warning inline if present.

#### ErrorView

- Warning icon + error description.
- "Try Again" button → resets to idle.

---

## Data Models

### AppError

```swift
enum AppError: LocalizedError {
    case missingTool(RequiredTool)
    case inputRejected(reason: String)
    case noBinariesFound
    case blockerBinaries([String])         // relative paths
    case alreadyIntelOnly
    case noAppFoundInPackage(URL)
    case hdiutilFailed(stderr: String)
    case dittoFailed(stderr: String)
    case copyFailed(stderr: String)
    case lipoFailed(relativePath: String, stderr: String)
    case unknown(Error)
}
```

### ConversionWarning

```swift
enum ConversionWarning {
    case codesignFailed(stderr: String)
}
```

---

## File / Directory Structure

```
app2intel-converter/                    (Xcode project root)
├── App/
│   ├── App2IntelApp.swift              (@main entry point)
│   └── ContentView.swift
├── ViewModel/
│   └── ConverterViewModel.swift
├── Domain/
│   ├── ProcessRunner.swift
│   ├── ToolLocator.swift
│   ├── InputResolver.swift
│   ├── BundleScanner.swift
│   └── ConversionEngine.swift
├── Models/
│   ├── AppError.swift
│   ├── ScanResult.swift
│   ├── ScannedBinary.swift
│   └── ConversionWarning.swift
├── Views/
│   ├── DropTargetView.swift
│   ├── ScanResultView.swift
│   ├── ConversionProgressView.swift
│   ├── SuccessView.swift
│   └── ErrorView.swift
└── Tests/
    ├── BundleScannerTests.swift
    ├── InputValidationTests.swift
    └── ConversionEngineTests.swift
```

---

## Key Design Decisions

### Foundation.Process over shell scripting

All tool invocations use `Foundation.Process` directly with an `[String]` arguments array. This avoids shell injection, gives fine-grained control over stdout/stderr capture, and keeps argument passing type-safe.

### Actor isolation for all I/O

`ProcessRunner`, `InputResolver`, `BundleScanner`, and `ConversionEngine` are all Swift actors. This ensures I/O work never runs on the main actor. The view model calls them with `await` and updates `@Observable` state on the main actor via `@MainActor` dispatch when needed.

### Cleanup on failure

`ConversionEngine.convert` uses a `defer`-guarded flag (`var committed = false`) to delete the partially-built output directory on any thrown error before the `lipo` signing step completes. After ad-hoc signing begins, deletion is suppressed even if `codesign` fails, matching requirement 4.6.

### Temporary directory lifecycle

`InputResolver` creates temp directories under `FileManager.default.temporaryDirectory`. The returned `ResolvedInput.tempDirectory` is cleaned up by `ConverterViewModel` on state transitions to `.idle` (clear) or after scan begins and the temp dir is no longer needed.

---

## Error Handling Strategy

| Failure point        | Outcome                                              | Bundle preserved? |
|----------------------|------------------------------------------------------|-------------------|
| Missing tool         | `AppError.missingTool` → ErrorView                   | N/A               |
| hdiutil attach fail  | `AppError.hdiutilFailed` → ErrorView                 | N/A               |
| No .app in package   | `AppError.noAppFoundInPackage` → ErrorView           | N/A               |
| Blocker binaries     | `AppError.blockerBinaries` → ErrorView with list     | N/A               |
| ditto copy fail      | `AppError.copyFailed` → ErrorView                    | No (never created)|
| lipo -thin fail      | `AppError.lipoFailed` → ErrorView                    | No (deleted)      |
| codesign fail        | Warning displayed alongside success                  | Yes               |

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Invalid file types are always rejected

*For any* file URL whose path extension is not in the set `{app, zip, dmg}` (case-insensitive), the input validation function SHALL return a rejection result.

**Validates: Requirements 1.4**

---

### Property 2: File enumeration is complete

*For any* directory tree containing N regular files, `BundleScanner`'s file enumeration SHALL visit exactly those N files — no file is skipped, no file is counted twice.

**Validates: Requirements 3.1**

---

### Property 3: Lipo output classification is exhaustive and correct

*For any* string that could be produced by `lipo -info`, the classification function SHALL produce exactly one of `.universal`, `.intelOnly`, or `.blockerArm64Only`, and the result SHALL match the following rules:
- Output contains both `"arm64"` and `"x86_64"` → `.universal`
- Output contains `"x86_64"` but not `"arm64"` → `.intelOnly`
- Output does not contain `"x86_64"` → `.blockerArm64Only`

**Validates: Requirements 3.2, 3.3, 3.4, 3.5**

---

### Property 4: Blocker files block conversion and are fully listed

*For any* `ScanResult` containing one or more blocker binaries, `canConvert` SHALL be `false` and the error state produced by `ConverterViewModel` SHALL include the relative path of every blocker binary — no blocker is omitted.

**Validates: Requirements 3.7, 6.4**

---

### Property 5: Clean scan enables conversion

*For any* `ScanResult` where `blockerBinaries` is empty and `universalBinaries` is non-empty, `canConvert` SHALL be `true`.

**Validates: Requirements 3.8**

---

### Property 6: Every universal binary is thinned exactly once

*For any* `ScanResult` with N universal binaries, `ConversionEngine.convert` SHALL invoke `lipo -thin x86_64` on exactly N distinct binary paths — no binary is skipped, no binary is processed more than once.

**Validates: Requirements 4.3**

---

### Property 7: UI always returns to interactive state after job completion

*For any* conversion outcome — success, lipo failure, ditto failure, or codesign warning — `ConverterViewModel.isRunning` SHALL be `false` and `acceptsDrops` SHALL be `true` after the job settles.

**Validates: Requirements 5.4**

---

### Property 8: Missing tool errors name the specific tool

*For any* required tool in `RequiredTool.allCases` that is absent from its expected path, `ToolLocator.missingTool()` SHALL return that exact tool, and the resulting `AppError.missingTool` message SHALL include the tool's raw path string.

**Validates: Requirements 6.1**

---

### Property 9: ProcessResult always captures both stdout and stderr

*For any* process invocation via `ProcessRunner.run`, the returned `ProcessResult` SHALL have non-nil `stdout` and `stderr` strings (empty string if the stream produced no output), regardless of the process exit code.

**Validates: Requirements 7.3**
