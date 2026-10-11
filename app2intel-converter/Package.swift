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
            exclude: [
                "App/App2IntelApp.swift",
                "Tests",
                "Package.swift",
                "build-app.sh",
                "app2intel-converter.app",
                "app2intel-converter-macos-x86_64.zip"
            ],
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
