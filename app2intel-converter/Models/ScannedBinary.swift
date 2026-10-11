import Foundation

/// Classifies a Mach-O binary found within a `.app` bundle during pre-conversion scanning.
///
/// Classification is derived from the output of `lipo -info`:
/// - `.universal`: contains both `arm64` and `x86_64` slices — eligible for thinning.
/// - `.intelOnly`: contains `x86_64` but not `arm64` — already Intel-only, no action needed.
/// - `.blockerArm64Only`: contains no `x86_64` slice — conversion is impossible for this file.
enum BinaryClassification: Equatable, Sendable {
    /// Binary contains both arm64 and x86_64 slices. Can be thinned to x86_64.
    case universal
    /// Binary contains only the x86_64 slice. Already Intel-only.
    case intelOnly
    /// Binary contains no x86_64 slice (e.g., arm64-only). Blocks conversion.
    case blockerArm64Only
}

/// Represents a single Mach-O binary discovered during a bundle scan, along with its
/// classification and location within the bundle.
struct ScannedBinary: Equatable, Sendable {
    /// The absolute URL of the binary file on disk.
    let url: URL
    /// The binary's path relative to the root of the `.app` bundle (e.g., `Contents/MacOS/MyApp`).
    let relativePath: String
    /// The classification determined by `lipo -info` output.
    let classification: BinaryClassification
}
