// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "app2intel-converter",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "app2intel-converter", targets: ["app2intel-converter"]),
        .executable(name: "app2intel-tests", targets: ["app2intel-tests"]),
        .library(name: "App2IntelKit", targets: ["App2IntelKit"])
    ],
    targets: [
        .target(
            name: "App2IntelKit",
            path: ".",
            // When 'sources' is explicitly defined, files/directories not listed
            // in 'sources' are implicitly excluded. Thus, the 'exclude' array
            // is redundant here as all listed items are outside the 'sources' paths.
            // This is a deletion of dead configuration.
            sources: [
                "Models",
                "Domain",
                "ViewModel",
                "Views",
                "App/ContentView.swift"
            ]
        ),
        .executableTarget(
            name: "app2intel-converter",
            dependencies: ["App2IntelKit"],
            path: "App",
            exclude: ["ContentView.swift"],
            sources: ["App2IntelApp.swift"]
        ),
        .executableTarget(
            name: "app2intel-tests",
            dependencies: ["App2IntelKit"],
            path: "Tests"
        )
    ]
)
