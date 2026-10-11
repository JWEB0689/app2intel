import Foundation
#if canImport(XCTest)
import XCTest
#endif
@testable import App2IntelKit

// MARK: - Helpers

/// Returns a dummy `ScannedBinary` with the given classification.
private func makeBinary(
    named name: String = "binary",
    classification: BinaryClassification
) -> ScannedBinary {
    ScannedBinary(
        url: URL(fileURLWithPath: "/tmp/App.app/Contents/MacOS/\(name)"),
        relativePath: "Contents/MacOS/\(name)",
        classification: classification
    )
}

// MARK: - ScanResultTests

/// Tests for the computed properties of `ScanResult`:
/// `canConvert`, `alreadyIntelOnly`, and `totalBinaryCount`.
///
/// **Property 4** — Blocker files block conversion.
///   Validates: Requirements 3.7
///
/// **Property 5** — Clean scan enables conversion.
///   Validates: Requirements 3.8
final class ScanResultTests: XCTestCase {

    // MARK: - Property 4: Blocker files block conversion
    //
    // For any ScanResult containing one or more blocker binaries,
    // canConvert SHALL be false regardless of what else is present.
    //
    // Validates: Requirements 3.7

    /// A single blocker binary with no other binaries present.
    func testProperty4_singleBlocker_canConvertIsFalse() {
        // Validates: Requirements 3.7
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: [],
            blockerBinaries: [makeBinary(named: "blocker1", classification: .blockerArm64Only)]
        )
        XCTAssertFalse(result.canConvert,
            "canConvert must be false when blockerBinaries is non-empty")
    }

    /// Multiple blocker binaries with no universals or intel-only.
    func testProperty4_multipleBlockers_noOthers_canConvertIsFalse() {
        // Validates: Requirements 3.7
        let blockers = (1...5).map { makeBinary(named: "b\($0)", classification: .blockerArm64Only) }
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: [],
            blockerBinaries: blockers
        )
        XCTAssertFalse(result.canConvert,
            "canConvert must be false for any non-empty blockerBinaries array")
    }

    /// Blocker present alongside universal binaries — blockers still win.
    func testProperty4_blockerPlusUniversals_canConvertIsFalse() {
        // Validates: Requirements 3.7
        let universals = (1...3).map { makeBinary(named: "u\($0)", classification: .universal) }
        let blockers = [makeBinary(named: "arm64only", classification: .blockerArm64Only)]
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: [],
            blockerBinaries: blockers
        )
        XCTAssertFalse(result.canConvert,
            "canConvert must be false even when universalBinaries is non-empty if blockers are present")
    }

    /// Blocker present alongside intel-only binaries.
    func testProperty4_blockerPlusIntelOnly_canConvertIsFalse() {
        // Validates: Requirements 3.7
        let intelOnly = (1...4).map { makeBinary(named: "i\($0)", classification: .intelOnly) }
        let blockers = [makeBinary(named: "arm64only", classification: .blockerArm64Only)]
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: intelOnly,
            blockerBinaries: blockers
        )
        XCTAssertFalse(result.canConvert,
            "canConvert must be false when blockers exist even alongside intel-only binaries")
    }

    /// Blocker present alongside both universals and intel-only binaries.
    func testProperty4_blockerPlusUniversalsPlusIntelOnly_canConvertIsFalse() {
        // Validates: Requirements 3.7
        let universals = (1...2).map { makeBinary(named: "u\($0)", classification: .universal) }
        let intelOnly = (1...3).map { makeBinary(named: "i\($0)", classification: .intelOnly) }
        let blockers = (1...2).map { makeBinary(named: "b\($0)", classification: .blockerArm64Only) }
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: intelOnly,
            blockerBinaries: blockers
        )
        XCTAssertFalse(result.canConvert,
            "canConvert must be false whenever blockerBinaries is non-empty")
    }

    /// Exhaustive sweep over varying blocker counts (1..10).
    func testProperty4_varyingBlockerCounts_canConvertAlwaysFalse() {
        // Validates: Requirements 3.7
        for blockerCount in 1...10 {
            let blockers = (1...blockerCount).map {
                makeBinary(named: "blk\($0)", classification: .blockerArm64Only)
            }
            // Pair each sweep with differing universal counts to stress the property.
            let universalCount = blockerCount % 4  // 0, 1, 2, 3
            let universals = universalCount > 0
                ? (1...universalCount).map { makeBinary(named: "u\($0)", classification: .universal) }
                : []
            let result = ScanResult(
                universalBinaries: universals,
                intelOnlyBinaries: [],
                blockerBinaries: blockers
            )
            XCTAssertFalse(result.canConvert,
                "canConvert must be false for \(blockerCount) blocker(s) and \(universalCount) universal(s)")
        }
    }

    // MARK: - Property 5: Clean scan enables conversion
    //
    // For any ScanResult where blockerBinaries is empty and universalBinaries
    // is non-empty, canConvert SHALL be true.
    //
    // Validates: Requirements 3.8

    /// Simplest clean scan: one universal, nothing else.
    func testProperty5_singleUniversal_noBlockers_canConvertIsTrue() {
        // Validates: Requirements 3.8
        let result = ScanResult(
            universalBinaries: [makeBinary(named: "app", classification: .universal)],
            intelOnlyBinaries: [],
            blockerBinaries: []
        )
        XCTAssertTrue(result.canConvert,
            "canConvert must be true when blockerBinaries is empty and universalBinaries is non-empty")
    }

    /// Multiple universals, no blockers, no intel-only.
    func testProperty5_multipleUniversals_noBlockers_canConvertIsTrue() {
        // Validates: Requirements 3.8
        let universals = (1...5).map { makeBinary(named: "u\($0)", classification: .universal) }
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: [],
            blockerBinaries: []
        )
        XCTAssertTrue(result.canConvert,
            "canConvert must be true for any non-empty universalBinaries with no blockers")
    }

    /// Universals plus intel-only, no blockers — conversion is still possible.
    func testProperty5_universalsPlusIntelOnly_noBlockers_canConvertIsTrue() {
        // Validates: Requirements 3.8
        let universals = (1...3).map { makeBinary(named: "u\($0)", classification: .universal) }
        let intelOnly = (1...2).map { makeBinary(named: "i\($0)", classification: .intelOnly) }
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: intelOnly,
            blockerBinaries: []
        )
        XCTAssertTrue(result.canConvert,
            "canConvert must be true when universalBinaries is non-empty and blockerBinaries is empty")
    }

    /// Exhaustive sweep over varying universal counts (1..10), no blockers.
    func testProperty5_varyingUniversalCounts_canConvertAlwaysTrue() {
        // Validates: Requirements 3.8
        for universalCount in 1...10 {
            let universals = (1...universalCount).map {
                makeBinary(named: "u\($0)", classification: .universal)
            }
            // Pair with varying intel-only counts to stress the property.
            let intelCount = (universalCount - 1) % 5  // 0..4
            let intelOnly = intelCount > 0
                ? (1...intelCount).map { makeBinary(named: "i\($0)", classification: .intelOnly) }
                : []
            let result = ScanResult(
                universalBinaries: universals,
                intelOnlyBinaries: intelOnly,
                blockerBinaries: []
            )
            XCTAssertTrue(result.canConvert,
                "canConvert must be true for \(universalCount) universal(s) and 0 blockers")
        }
    }

    // MARK: - Edge cases: alreadyIntelOnly

    /// `alreadyIntelOnly` is true only when blockers empty, universals empty, intel-only non-empty.
    func testAlreadyIntelOnly_trueWhenOnlyIntelOnlyBinaries() {
        let intelOnly = (1...3).map { makeBinary(named: "i\($0)", classification: .intelOnly) }
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: intelOnly,
            blockerBinaries: []
        )
        XCTAssertTrue(result.alreadyIntelOnly,
            "alreadyIntelOnly must be true when only intel-only binaries exist")
        XCTAssertFalse(result.canConvert,
            "canConvert must be false when there are no universal binaries")
    }

    /// `alreadyIntelOnly` is false when universals are present.
    func testAlreadyIntelOnly_falseWhenUniversalsPresent() {
        let universals = [makeBinary(named: "u1", classification: .universal)]
        let intelOnly = [makeBinary(named: "i1", classification: .intelOnly)]
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: intelOnly,
            blockerBinaries: []
        )
        XCTAssertFalse(result.alreadyIntelOnly,
            "alreadyIntelOnly must be false when universalBinaries is non-empty")
    }

    /// `alreadyIntelOnly` is false when blockers are present.
    func testAlreadyIntelOnly_falseWhenBlockersPresent() {
        let intelOnly = [makeBinary(named: "i1", classification: .intelOnly)]
        let blockers = [makeBinary(named: "b1", classification: .blockerArm64Only)]
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: intelOnly,
            blockerBinaries: blockers
        )
        XCTAssertFalse(result.alreadyIntelOnly,
            "alreadyIntelOnly must be false when blockerBinaries is non-empty")
    }

    /// `alreadyIntelOnly` is false when all arrays are empty.
    func testAlreadyIntelOnly_falseWhenAllArraysEmpty() {
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: [],
            blockerBinaries: []
        )
        XCTAssertFalse(result.alreadyIntelOnly,
            "alreadyIntelOnly must be false when intelOnlyBinaries is also empty")
        XCTAssertFalse(result.canConvert,
            "canConvert must be false when all arrays are empty")
    }

    // MARK: - Edge cases: totalBinaryCount

    /// `totalBinaryCount` equals the sum of all three array counts.
    func testTotalBinaryCount_equalsSumOfAllThreeArrays() {
        let universals = (1...3).map { makeBinary(named: "u\($0)", classification: .universal) }
        let intelOnly = (1...4).map { makeBinary(named: "i\($0)", classification: .intelOnly) }
        let blockers = (1...2).map { makeBinary(named: "b\($0)", classification: .blockerArm64Only) }
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: intelOnly,
            blockerBinaries: blockers
        )
        XCTAssertEqual(result.totalBinaryCount, 9,
            "totalBinaryCount must equal universals(3) + intelOnly(4) + blockers(2)")
    }

    /// `totalBinaryCount` is zero when all arrays are empty.
    func testTotalBinaryCount_zeroWhenAllEmpty() {
        let result = ScanResult(
            universalBinaries: [],
            intelOnlyBinaries: [],
            blockerBinaries: []
        )
        XCTAssertEqual(result.totalBinaryCount, 0,
            "totalBinaryCount must be zero when all arrays are empty")
    }

    /// `totalBinaryCount` reflects each array independently.
    func testTotalBinaryCount_onlyUniversals() {
        let universals = (1...7).map { makeBinary(named: "u\($0)", classification: .universal) }
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: [],
            blockerBinaries: []
        )
        XCTAssertEqual(result.totalBinaryCount, 7)
    }
}
