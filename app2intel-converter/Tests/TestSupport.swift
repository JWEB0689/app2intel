import Foundation

#if canImport(XCTest)
import XCTest
#else
open class XCTestCase {
    public init() {}
    open func setUp() {}
    open func tearDown() {}
}

public func XCTAssert(_ condition: @autoclosure () -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    if !condition() {
        fatalError("Assertion failed: \(message())", file: file, line: line)
    }
}

public func XCTAssertTrue(_ condition: @autoclosure () -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssert(condition(), message(), file: file, line: line)
}

public func XCTAssertFalse(_ condition: @autoclosure () -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTAssert(!condition(), message(), file: file, line: line)
}

public func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () -> T, _ b: @autoclosure () -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    let v1 = a(), v2 = b()
    if v1 != v2 {
        fatalError("Assertion failed: '\(v1)' != '\(v2)' — \(message())", file: file, line: line)
    }
}

public func XCTAssertNil(_ a: @autoclosure () -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    if a() != nil {
        fatalError("Assertion failed: expected nil — \(message())", file: file, line: line)
    }
}

public func XCTAssertNotNil(_ a: @autoclosure () -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    if a() == nil {
        fatalError("Assertion failed: expected non-nil — \(message())", file: file, line: line)
    }
}

public func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    fatalError("Test failed: \(message)", file: file, line: line)
}
#endif
