import Foundation
import XCTest // Explicitly import XCTest
@testable import App2IntelKit

final class ProcessRunnerTests: XCTestCase {

    /// Property 9: ProcessResult always captures both stdout and stderr
    /// Validates: Requirements 7.3
    // No behavior change, only improves clarity for XCTestCase subclass.
    func testProperty9_capturesStdoutAndStderr() async {
        let runner = ProcessRunner()

        // 1. /bin/echo output
        let echoResult = await runner.run(
            executable: "/bin/echo",
            arguments: ["Hello, Intel!"]
        )
        XCTAssertEqual(echoResult.exitCode, 0)
        XCTAssertEqual(echoResult.stdout.trimmingCharacters(in: .whitespacesAndNewlines), "Hello, Intel!")
        XCTAssertEqual(echoResult.stderr, "") // /bin/echo should not write to stderr

        // 2. /usr/bin/true (no output)
        let trueResult = await runner.run(
            executable: "/usr/bin/true",
            arguments: []
        )
        XCTAssertEqual(trueResult.exitCode, 0)
        XCTAssertEqual(trueResult.stdout, "")
        XCTAssertEqual(trueResult.stderr, "")

        // 3. Command writing to stderr
        let shResult = await runner.run(
            executable: "/bin/sh",
            arguments: ["-c", "echo 'Error output' >&2"]
        )
        XCTAssertEqual(shResult.exitCode, 0)
        XCTAssertEqual(shResult.stderr.trimmingCharacters(in: .whitespacesAndNewlines), "Error output")

        // 4. Non-existent executable
        let missingResult = await runner.run(
            executable: "/nonexistent/tool",
            arguments: []
        )
        XCTAssertEqual(missingResult.exitCode, -1)
        XCTAssertFalse(missingResult.stderr.isEmpty)
    }

    func testToolExists() {
        let runner = ProcessRunner()
        XCTAssertTrue(runner.toolExists(at: "/usr/bin/lipo"))
        XCTAssertTrue(runner.toolExists(at: "/usr/bin/ditto"))
        XCTAssertFalse(runner.toolExists(at: "/usr/bin/nonexistent_tool_12345"))
    }
}
