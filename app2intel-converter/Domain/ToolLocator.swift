// ToolLocator.swift
// app2intel-converter
//
// Locates required macOS command line tools and verifies their presence.
// Requirements: 6.1

import Foundation

/// System tools required by the conversion pipeline.
enum RequiredTool: String, CaseIterable, Sendable {
    case lipo        = "/usr/bin/lipo"
    case ditto       = "/usr/bin/ditto"
    case codesign    = "/usr/bin/codesign"
    case plistBuddy  = "/usr/libexec/PlistBuddy"
}

/// Validates that all required system tools exist at their expected paths.
struct ToolLocator: Sendable {
    /// Returns the first tool that does not exist at its expected path,
    /// or `nil` if all tools are present.
    func missingTool() -> RequiredTool? {
        let fileManager = FileManager.default
        for tool in RequiredTool.allCases {
            if !fileManager.fileExists(atPath: tool.rawValue) {
                return tool
            }
        }
        return nil
    }
}
