// swift-tools-version:5.9
// Lets the logic be tested anywhere Swift runs: `swift test` in this folder. The app itself is built from project.yml.
import PackageDescription
let package = Package(name: "HadeedCore", platforms: [.macOS(.v14), .iOS(.v17)], targets: [.target(name: "HadeedCore", path: "Core"), .testTarget(name: "CoreTests", dependencies: ["HadeedCore"], path: "Tests")])
