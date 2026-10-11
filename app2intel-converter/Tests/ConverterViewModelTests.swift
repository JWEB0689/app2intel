import Foundation
#if canImport(XCTest)
import XCTest
#endif
@testable import App2IntelKit

final class ConverterViewModelTests: XCTestCase {

    /// Property 7: UI always returns to interactive state after job completion
    /// Validates: Requirements 5.4
    func testProperty7_uiReturnsToInteractiveState() {
        let viewModel = ConverterViewModel()

        // 1. Initial idle state
        XCTAssertEqual(viewModel.state, .idle)
        XCTAssertTrue(viewModel.acceptsDrops)
        XCTAssertFalse(viewModel.isRunning)

        // 2. Failure state
        viewModel.state = .failure(.alreadyIntelOnly)
        XCTAssertTrue(viewModel.acceptsDrops)
        XCTAssertFalse(viewModel.isRunning)

        // 3. Clear transitions back to idle
        viewModel.handleClear()
        XCTAssertEqual(viewModel.state, .idle)
        XCTAssertTrue(viewModel.acceptsDrops)
        XCTAssertFalse(viewModel.isRunning)

        // 4. Success state
        let dummyURL = URL(fileURLWithPath: "/tmp/App-Intel.app")
        viewModel.state = .success(outputURL: dummyURL, warnings: [])
        XCTAssertTrue(viewModel.acceptsDrops)
        XCTAssertFalse(viewModel.isRunning)

        // 5. Running states correctly disable interactions
        viewModel.state = .resolving
        XCTAssertFalse(viewModel.acceptsDrops)
        XCTAssertTrue(viewModel.isRunning)

        viewModel.state = .converting(progress: ConversionProgress(completedCount: 1, totalCount: 2, currentFile: "bin"))
        XCTAssertFalse(viewModel.acceptsDrops)
        XCTAssertTrue(viewModel.isRunning)
    }
}
