import Foundation
import XCTest // Explicitly import XCTest
@testable import App2IntelKit

final class InputValidationTests: XCTestCase {

    /// Property 1: Invalid file types are always rejected
    /// Validates: Requirements 1.4
    // No behavior change, only improves clarity for XCTestCase subclass.
    func testProperty1_invalidFileTypesAlwaysRejected() async {
        let invalidExtensions = ["txt", "pdf", "exe", "iso", "tar", "gz", "png", "mp4", "sh", "rs", "swift", "json"]
        let viewModel = ConverterViewModel()

        for ext in invalidExtensions {
            let testURL = URL(fileURLWithPath: "/tmp/sample-file.\(ext)")
            await viewModel.processInput(testURL)

            guard case .failure(let error) = viewModel.state else {
                XCTFail("Expected failure for extension '.\(ext)', got \(viewModel.state)")
                continue
            }

            guard case .inputRejected = error else {
                XCTFail("Expected inputRejected error for '.\(ext)', got \(error)")
                continue
            }
        }
    }
}
