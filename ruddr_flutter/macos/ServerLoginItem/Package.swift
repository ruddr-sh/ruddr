// swift-tools-version:5.9
// The Mac app's registration of the server it carries as a login item
// (S308; ServerLoginItem): a package of its own beside the runner, so its
// tests run with `swift test` in this folder, on a Mac.
import PackageDescription

let package = Package(
  name: "ServerLoginItem",
  platforms: [.macOS(.v13)],
  products: [
    .library(name: "ServerLoginItem", targets: ["ServerLoginItem"])
  ],
  targets: [
    .target(name: "ServerLoginItem"),
    .testTarget(
      name: "ServerLoginItemTests",
      dependencies: ["ServerLoginItem"]
    ),
  ]
)
