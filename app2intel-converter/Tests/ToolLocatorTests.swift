import Foundation
#if canImport(XCTest)
import XCTest
#endif
@testable import App2IntelKit

final class ToolLocatorTests: XCTestCase {

    /// Property 8: Missing tool errors name the specific tool
    /// Validates: Requirements 6.1
    func testProperty8_missingToolErrorNamesSpecificTool() {
        for tool in RequiredTool.allCases {
            let error = AppError.missingTool(tool)
            let desc = error.localizedDescription

            XCTAssertTrue(desc.contains(tool.rawValue), "Error description must contain the missing tool path '\(tool.rawValue)': \(desc)")
            XCTAssertTrue(desc.contains("xcode-select --install"), "Error description must guide user to install command line tools: \(desc)")
        }
    }

    func testSystemToolsExistOnCurrentMac() {
        let locator = ToolLocator()
        let missing = locator.missingTool()
        XCTAssertNil(missing, "All required tools should exist on a macOS system with Command Line Tools installed")
    }
}
