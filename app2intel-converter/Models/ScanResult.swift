import Foundation

/// The aggregate result of scanning all Mach-O binaries within a `.app` bundle.
///
/// Binaries are partitioned into three groups based on their `BinaryClassification`.
/// The computed properties `canConvert`, `alreadyIntelOnly`, and `totalBinaryCount`
/// encode the decision logic that drives UI state and the Convert button's enabled state.
struct ScanResult: Equatable, Sendable {
    /// Binaries containing both arm64 and x86_64 slices. These will be thinned to x86_64.
    let universalBinaries: [ScannedBinary]
    /// Binaries that are already Intel-only (x86_64 only). No action required for these.
    let intelOnlyBinaries: [ScannedBinary]
    /// Binaries with no x86_64 slice. Their presence prevents conversion entirely.
    let blockerBinaries: [ScannedBinary]

    /// The total number of Mach-O binaries found across all three categories.
    var totalBinaryCount: Int {
        universalBinaries.count + intelOnlyBinaries.count + blockerBinaries.count
    }

    /// `true` when the bundle can be converted: no blocker binaries exist and at least
    /// one universal binary is present to thin.
    ///
    /// Maps to Requirement 3.8: the Convert button is enabled only under this condition.
    var canConvert: Bool {
        blockerBinaries.isEmpty && !universalBinaries.isEmpty
    }

    /// `true` when the bundle is already fully Intel-only: no blockers, no universal
    /// binaries, and at least one Intel-only binary exists.
    ///
    /// Maps to Requirement 3.9: the app displays an informational message rather than
    /// enabling conversion.
    var alreadyIntelOnly: Bool {
        blockerBinaries.isEmpty && universalBinaries.isEmpty && !intelOnlyBinaries.isEmpty
    }
}
