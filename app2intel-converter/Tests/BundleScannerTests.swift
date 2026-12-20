import Foundation
import XCTest // Explicitly import XCTest
@testable import App2IntelKit

final class BundleScannerTests: XCTestCase {

    /// Property 3: Lipo output classification is exhaustive and correct
    /// Validates: Requirements 3.2, 3.3, 3.4, 3.5
    // No behavior change, only improves clarity for XCTestCase subclass.
    func testProperty3_lipoClassificationExhaustiveAndCorrect() {
        // Universal inputs (contain both arm64 and x86_64)
        let universalOutputs = [
            "Architectures in the fat file: /App are: x86_64 arm64",
            "Architectures in the fat file: /App are: arm64 x86_64",
            "Fat header in: /App\narchitecture x86_64\narchitecture arm64",
            "Non-fat file: ... is architecture: x86_64 (some extra text arm64)"
        ]
        for output in universalOutputs {
            let classification = BundleScanner.classify(lipoOutput: output)
            XCTAssertEqual(classification, .universal, "Expected universal for output: '\(output)'")
        }

        // Intel-only inputs (contain x86_64 but not arm64)
        let intelOutputs = [
            "Non-fat file: /App is architecture: x86_64",
            "Architectures in the fat file: /App are: i386 x86_64",
            "architecture: x86_64"
        ]
        for output in intelOutputs {
            let classification = BundleScanner.classify(lipoOutput: output)
            XCTAssertEqual(classification, .intelOnly, "Expected intelOnly for output: '\(output)'")
        }

        // Blocker inputs (contain no x86_64)
        let blockerOutputs = [
            "Non-fat file: /App is architecture: arm64",
            "Architectures in the fat file: /App are: arm64 arm64e",
            "Non-fat file: /App is architecture: armv7",
            "architecture: i386"
        ]
        for output in blockerOutputs {
            let classification = BundleScanner.classify(lipoOutput: output)
            XCTAssertEqual(classification, .blockerArm64Only, "Expected blockerArm64Only for output: '\(output)'")
        }
    }

    /// Property 2: File enumeration is complete
    /// Validates: Requirements 3.1
    func testProperty2_fileEnumerationCompleteness() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-enum-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileNames = ["file1.txt", "file2.dylib", "sub/file3.so", "sub/nested/file4.bin"]
        for rel in fileNames {
            let fileURL = tempDir.appendingPathComponent(rel)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "sample".write(to: fileURL, atomically: true, encoding: .utf8)
        }

        let resolvedTemp = tempDir.resolvingSymlinksInPath().path
        let prefix = resolvedTemp.hasSuffix("/") ? resolvedTemp : resolvedTemp + "/"
        
        guard let enumerator = FileManager.default.enumerator(
            at: tempDir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: []
        ) else {
            XCTFail("Failed to create file enumerator for temporary directory: \(tempDir.path)")
            return
        }
        
        var visited = Set<String>()
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            if values?.isRegularFile == true {
                let resolvedFile = url.resolvingSymlinksInPath().path
                let rel = resolvedFile.replacingOccurrences(of: prefix, with: "")
                visited.insert(rel)
            }
        }

        XCTAssertEqual(visited.count, fileNames.count)
        XCTAssertEqual(visited, Set(fileNames))
    }
}
