import Foundation
@testable import App2IntelKit

@main
struct TestRunner {
    static func main() async {
        print("=========================================")
        print(" Running app2intel-converter Test Suite")
        print("=========================================\n")

        var totalPassed = 0

        func runTest(_ name: String, block: () async throws -> Void) async {
            do {
                try await block()
                print("  ✓ \(name)")
                totalPassed += 1
            } catch {
                print("  ✗ \(name) FAILED: \(error)")
                exit(1)
            }
        }

        print("[ScanResultTests]")
        let scanTests = ScanResultTests()
        await runTest("testProperty4_singleBlocker_canConvertIsFalse") { scanTests.testProperty4_singleBlocker_canConvertIsFalse() }
        await runTest("testProperty4_multipleBlockers_noOthers_canConvertIsFalse") { scanTests.testProperty4_multipleBlockers_noOthers_canConvertIsFalse() }
        await runTest("testProperty4_blockerPlusUniversals_canConvertIsFalse") { scanTests.testProperty4_blockerPlusUniversals_canConvertIsFalse() }
        await runTest("testProperty4_blockerPlusIntelOnly_canConvertIsFalse") { scanTests.testProperty4_blockerPlusIntelOnly_canConvertIsFalse() }
        await runTest("testProperty4_blockerPlusUniversalsPlusIntelOnly_canConvertIsFalse") { scanTests.testProperty4_blockerPlusUniversalsPlusIntelOnly_canConvertIsFalse() }
        await runTest("testProperty4_varyingBlockerCounts_canConvertAlwaysFalse") { scanTests.testProperty4_varyingBlockerCounts_canConvertAlwaysFalse() }
        await runTest("testProperty5_singleUniversal_noBlockers_canConvertIsTrue") { scanTests.testProperty5_singleUniversal_noBlockers_canConvertIsTrue() }
        await runTest("testProperty5_multipleUniversals_noBlockers_canConvertIsTrue") { scanTests.testProperty5_multipleUniversals_noBlockers_canConvertIsTrue() }
        await runTest("testProperty5_universalsPlusIntelOnly_noBlockers_canConvertIsTrue") { scanTests.testProperty5_universalsPlusIntelOnly_noBlockers_canConvertIsTrue() }
        await runTest("testProperty5_varyingUniversalCounts_canConvertAlwaysTrue") { scanTests.testProperty5_varyingUniversalCounts_canConvertAlwaysTrue() }
        await runTest("testAlreadyIntelOnly_trueWhenOnlyIntelOnlyBinaries") { scanTests.testAlreadyIntelOnly_trueWhenOnlyIntelOnlyBinaries() }
        await runTest("testAlreadyIntelOnly_falseWhenUniversalsPresent") { scanTests.testAlreadyIntelOnly_falseWhenUniversalsPresent() }
        await runTest("testAlreadyIntelOnly_falseWhenBlockersPresent") { scanTests.testAlreadyIntelOnly_falseWhenBlockersPresent() }
        await runTest("testAlreadyIntelOnly_falseWhenAllArraysEmpty") { scanTests.testAlreadyIntelOnly_falseWhenAllArraysEmpty() }
        await runTest("testTotalBinaryCount_equalsSumOfAllThreeArrays") { scanTests.testTotalBinaryCount_equalsSumOfAllThreeArrays() }
        await runTest("testTotalBinaryCount_zeroWhenAllEmpty") { scanTests.testTotalBinaryCount_zeroWhenAllEmpty() }
        await runTest("testTotalBinaryCount_onlyUniversals") { scanTests.testTotalBinaryCount_onlyUniversals() }

        print("\n[ProcessRunnerTests]")
        let procTests = ProcessRunnerTests()
        await runTest("testProperty9_capturesStdoutAndStderr") { await procTests.testProperty9_capturesStdoutAndStderr() }
        await runTest("testToolExists") { procTests.testToolExists() }

        print("\n[ToolLocatorTests]")
        let toolTests = ToolLocatorTests()
        await runTest("testProperty8_missingToolErrorNamesSpecificTool") { toolTests.testProperty8_missingToolErrorNamesSpecificTool() }
        await runTest("testSystemToolsExistOnCurrentMac") { toolTests.testSystemToolsExistOnCurrentMac() }

        print("\n[InputValidationTests]")
        let inputTests = InputValidationTests()
        await runTest("testProperty1_invalidFileTypesAlwaysRejected") { await inputTests.testProperty1_invalidFileTypesAlwaysRejected() }

        print("\n[BundleScannerTests]")
        let bundleTests = BundleScannerTests()
        await runTest("testProperty3_lipoClassificationExhaustiveAndCorrect") { bundleTests.testProperty3_lipoClassificationExhaustiveAndCorrect() }
        await runTest("testProperty2_fileEnumerationCompleteness") { try bundleTests.testProperty2_fileEnumerationCompleteness() }

        print("\n[ConversionEngineTests]")
        let engineTests = ConversionEngineTests()
        await runTest("testProperty6_thinningCoverage") { engineTests.testProperty6_thinningCoverage() }

        print("\n[ConverterViewModelTests]")
        let vmTests = ConverterViewModelTests()
        await runTest("testProperty7_uiReturnsToInteractiveState") { vmTests.testProperty7_uiReturnsToInteractiveState() }

        print("\n=========================================")
        print(" PASS: All \(totalPassed) tests passed successfully!")
        print("=========================================\n")
    }
}
