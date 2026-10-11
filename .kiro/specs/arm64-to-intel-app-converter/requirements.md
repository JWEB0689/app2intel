# Requirements Document

## Introduction

A native macOS SwiftUI application (macOS 13+) that converts a Universal Binary (arm64 + x86_64) `.app` bundle into an Intel-only (x86_64) `.app` bundle. The app provides a minimal drag-and-drop interface: the user drops an `.app`, `.zip`, or `.dmg` onto a drop target, clicks Convert, and receives the converted bundle. Conversion is performed by invoking the same system tools used by the existing `app2intel.sh` script (`lipo`, `ditto`, `codesign`, and `PlistBuddy`), orchestrated from Swift via `Process`. The app is self-contained and independent of the existing bash script and GitHub Actions workflow.

## Glossary

- **Converter**: The native macOS SwiftUI application described in this document.
- **Source Bundle**: The `.app` directory supplied by the user for conversion.
- **Input Package**: The file dropped by the user — either a `.app` directory, a `.zip` archive containing a `.app`, or a `.dmg` disk image containing a `.app`.
- **Output Bundle**: The resulting Intel-only (x86_64) `.app` directory produced after conversion.
- **Universal Binary**: A Mach-O binary file containing both `arm64` and `x86_64` architecture slices.
- **Intel-only Binary**: A Mach-O binary file containing only the `x86_64` architecture slice.
- **ARM64-only Binary**: A Mach-O binary file containing only the `arm64` slice, which cannot be converted.
- **Thinning**: The process of removing all architecture slices from a Universal Binary except x86_64, performed via `lipo -thin x86_64`.
- **Ad-hoc Signing**: Re-signing a bundle with a local identity (`-`) using `codesign`, replacing any developer or notarization signature.
- **Drop Target**: The UI area in the Converter where the user drags an Input Package.
- **Conversion Job**: A single end-to-end conversion operation initiated by the user.
- **Blocker File**: A binary within the Source Bundle that contains no x86_64 slice and therefore prevents conversion.

## Requirements

### Requirement 1 — Input Acceptance

**User Story:** As a user, I want to supply a `.app`, `.zip`, or `.dmg` as the input, so that I can convert apps regardless of how they were downloaded.

#### Acceptance Criteria

1. WHEN the user drags a `.app` directory onto the Drop Target, THE Converter SHALL accept the item as a valid Input Package.
2. WHEN the user drags a `.zip` file onto the Drop Target, THE Converter SHALL accept the item as a valid Input Package.
3. WHEN the user drags a `.dmg` file onto the Drop Target, THE Converter SHALL accept the item as a valid Input Package.
4. WHEN the user drags a file that is not a `.app`, `.zip`, or `.dmg` onto the Drop Target, THE Converter SHALL reject the item and display an error message stating the accepted file types.
5. THE Converter SHALL allow the user to clear the current Input Package selection and supply a new one without restarting the application.

### Requirement 2 — Input Extraction

**User Story:** As a user, I want the app to automatically extract my `.zip` or `.dmg`, so that I do not have to manually unpack the file before converting.

#### Acceptance Criteria

1. WHEN the Input Package is a `.zip` file, THE Converter SHALL extract the archive using `ditto -x -k` to a temporary directory before scanning for a `.app` bundle.
2. WHEN the Input Package is a `.dmg` file, THE Converter SHALL mount the disk image using `hdiutil attach`, locate the first `.app` bundle at a search depth of two directories, copy it to a temporary directory using `ditto`, and then detach the disk image.
3. WHEN extraction of a `.zip` or `.dmg` yields no `.app` bundle at a search depth of four directories, THE Converter SHALL display an error message stating that no `.app` was found inside the package.
4. IF the `hdiutil attach` command fails, THEN THE Converter SHALL display an error message containing the standard error output of the failed command and SHALL NOT leave a mounted disk image.

### Requirement 3 — Pre-Conversion Scanning

**User Story:** As a user, I want the app to scan the bundle before converting, so that I know immediately whether conversion is possible.

#### Acceptance Criteria

1. WHEN a Source Bundle is ready for scanning, THE Converter SHALL enumerate every regular file within the bundle using a recursive directory traversal.
2. WHEN enumerating files, THE Converter SHALL classify each file as a Mach-O binary by running `lipo -info` on the file; files for which `lipo -info` returns a non-zero exit code SHALL be skipped.
3. WHEN a Mach-O binary contains both `arm64` and `x86_64` in the `lipo -info` output, THE Converter SHALL classify that binary as a Universal Binary eligible for Thinning.
4. WHEN a Mach-O binary's `lipo -info` output contains `x86_64` but not `arm64`, THE Converter SHALL classify that binary as already Intel-only.
5. WHEN a Mach-O binary's `lipo -info` output does not contain `x86_64`, THE Converter SHALL classify that binary as a Blocker File.
6. WHEN no Mach-O binaries are found in the Source Bundle, THE Converter SHALL display an error message and SHALL NOT enable the Convert button.
7. WHEN one or more Blocker Files are found, THE Converter SHALL display a message listing each Blocker File's relative path within the bundle and SHALL NOT enable the Convert button.
8. WHEN all Mach-O binaries have at least one x86_64 slice and at least one Universal Binary exists, THE Converter SHALL enable the Convert button.
9. WHEN all Mach-O binaries are already Intel-only (no Universal Binaries found), THE Converter SHALL display a message stating the app is already Intel-only and SHALL NOT enable the Convert button.

### Requirement 4 — Conversion Execution

**User Story:** As a user, I want to click a single Convert button to produce the Intel-only `.app`, so that the conversion requires minimal manual steps.

#### Acceptance Criteria

1. WHEN the user clicks the Convert button, THE Converter SHALL prompt the user to choose the output directory and confirm the output filename using a standard macOS save panel before beginning conversion.
2. WHEN the user confirms the save panel, THE Converter SHALL copy the Source Bundle to the chosen output path using `ditto`.
3. WHEN the copy is complete, THE Converter SHALL run `lipo <binary> -thin x86_64 -output <binary>` on every Universal Binary in the Output Bundle.
4. WHEN the Output Bundle's `Contents/Info.plist` contains the key `LSArchitecturePriority`, THE Converter SHALL remove that key using `PlistBuddy -c "Delete :LSArchitecturePriority"`.
5. WHEN all binaries have been thinned, THE Converter SHALL re-sign the Output Bundle ad-hoc using `codesign --force --deep --sign -`.
6. IF `codesign` exits with a non-zero status, THEN THE Converter SHALL display a warning message stating that ad-hoc signing failed and the user may need to re-sign the app manually, and SHALL NOT delete the Output Bundle.
7. WHEN conversion succeeds, THE Converter SHALL display a success message and offer a button to reveal the Output Bundle in Finder.

### Requirement 5 — Progress and Status Feedback

**User Story:** As a user, I want to see live progress during a potentially long conversion, so that I know the app has not frozen.

#### Acceptance Criteria

1. WHILE a Conversion Job is running, THE Converter SHALL display a progress indicator visible to the user.
2. WHILE a Conversion Job is running, THE Converter SHALL display the name of the file currently being thinned, updated after each `lipo` invocation completes.
3. WHILE a Conversion Job is running, THE Converter SHALL disable the Convert button and the Drop Target to prevent concurrent jobs.
4. WHEN a Conversion Job completes (either successfully or with an error), THE Converter SHALL hide the progress indicator and re-enable the Drop Target.

### Requirement 6 — Error Handling

**User Story:** As a user, I want clear error messages when something goes wrong, so that I understand what failed and what my options are.

#### Acceptance Criteria

1. IF a required system tool (`lipo`, `ditto`, `codesign`, or `PlistBuddy`) is not found at its expected path, THEN THE Converter SHALL display an error message naming the missing tool and stating that Xcode Command Line Tools must be installed.
2. IF any `lipo -thin` invocation fails, THEN THE Converter SHALL display an error message containing the relative path of the affected binary and the standard error output of the command, and SHALL delete the partially-built Output Bundle.
3. IF the `ditto` copy fails, THEN THE Converter SHALL display an error message and SHALL NOT leave a partial Output Bundle at the chosen output path.
4. WHEN Blocker Files prevent conversion, THE Converter SHALL display a message explaining that ARM64-only binaries cannot be translated to x86_64 and listing each Blocker File by its relative path within the bundle.

### Requirement 7 — Tool Invocation

**User Story:** As a developer, I want the app to call the same system tools that the existing bash script uses, so that conversion behavior is consistent with the proven script.

#### Acceptance Criteria

1. THE Converter SHALL invoke `lipo`, `ditto`, `codesign`, and `/usr/libexec/PlistBuddy` as subprocess commands via Swift's `Foundation.Process` API.
2. THE Converter SHALL run all subprocess commands asynchronously so that the main (UI) thread is never blocked.
3. THE Converter SHALL capture both standard output and standard error from each subprocess and make them available for display in error messages.
4. THE Converter SHALL NOT bundle or vendor its own copies of `lipo`, `ditto`, `codesign`, or `PlistBuddy`.
