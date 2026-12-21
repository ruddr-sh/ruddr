// swift-tools-version:5.9

// What an iPhone's Notification Service Extension shows of a call's push
// (S551; SPEC §24): the note the server sealed to the phone's note key,
// opened with libsodium's sealed box, as the app's PushNote opens it
// (ruddr_client/lib/push_note.dart), into the notification's words. A
// package of its own, apart from the extension, so that its tests run on
// the Mac itself: `swift test` here.

import PackageDescription

let package = Package(
  name: "PushNote",
  platforms: [.iOS(.v15), .macOS(.v12)],
  products: [.library(name: "PushNote", targets: ["PushNote"])],
  dependencies: [
    // libsodium's own Swift package (ISC), for its Clibsodium.
    .package(url: "https://github.com/jedisct1/swift-sodium.git", exact: "0.9.1")
  ],
  targets: [
    .target(
      name: "PushNote",
      dependencies: [.product(name: "Clibsodium", package: "swift-sodium")]
    ),
    .testTarget(
      name: "PushNoteTests",
      dependencies: ["PushNote"],
      resources: [.copy("notes.json")]
    ),
  ]
)
