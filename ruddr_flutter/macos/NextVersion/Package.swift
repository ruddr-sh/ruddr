// swift-tools-version:5.9
// The Mac app's next versions, which Sparkle finds, downloads, checks and
// puts in (A409; NextVersion): a package of its own beside the runner, as
// ServerLoginItem is, so its tests run with `swift test` in this folder, on
// a Mac. Sparkle leaves CocoaPods out since 2.10, so it comes from here.
import PackageDescription

let package = Package(
  name: "NextVersion",
  platforms: [.macOS(.v13)],
  products: [
    .library(name: "NextVersion", targets: ["NextVersion"])
  ],
  dependencies: [
    .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1")
  ],
  targets: [
    .target(
      name: "NextVersion",
      dependencies: [.product(name: "Sparkle", package: "Sparkle")]
    ),
    .testTarget(name: "NextVersionTests", dependencies: ["NextVersion"]),
  ]
)
