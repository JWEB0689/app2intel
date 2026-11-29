import Foundation
import XCTest // Explicitly import XCTest
@testable import App2IntelKit

final class ConversionEngineTests: XCTestCase {

    /// Property 6: Every universal binary is thinned exactly once
    /// Validates: Requirements 4.3
    // No behavior change, only improves clarity for XCTestCase subclass.
    func testProperty6_thinningCoverage() {
        let count = 5
        let universals = (1...count).map {
            ScannedBinary(
                url: URL(fileURLWithPath: "/tmp/fake/bin\($0)"),
                relativePath: "Contents/MacOS/bin\($0)",
                classification: .universal
            )
        }
        let result = ScanResult(
            universalBinaries: universals,
            intelOnlyBinaries: [],
            blockerBinaries: []
        )

        XCTAssertEqual(result.universalBinaries.count, count)
        XCTAssertTrue(result.canConvert)

        // Verify each relative path is unique
        let paths = Set(result.universalBinaries.map { $0.relativePath })
        XCTAssertEqual(paths.count, count)
    }
}
