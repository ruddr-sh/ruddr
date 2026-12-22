# ruddr_flutter

The app's Flutter client, for Windows, macOS, Android and iOS; Linux is for
local runs. Its screens are the design pages' drawings (`design/<area>/index.html`)
and the rules in `docs/features/`. The theme mirrors `design/shell/app.css`, and every
transition moves as `docs/features/motion.md` says.

## Server

The app talks to the server a build names, else to this machine's, which
Windows reaches through WSL's localhost (SPEC §14). A desktop build finds
it as it starts (`lib/src/backend/server_address.dart`): at the port the
server wrote in its data folder on Linux and macOS, else on the first of
8740, 8741 and 8742 that answers as Ruddr's (`ruddr.identify`), else at
8740, where it waits for it. Each stream to it that is lost looks again, so
a server that comes up later on another of its ports is reached with no
restart. The phone names the server on the tailnet, over plain HTTP for now
(SPEC §13, D10):

```sh
flutter build apk --dart-define=RUDDR_SERVER=http://<host>.ts.net:8740/
```

On Android the server is `https`, or `http` to a `*.ts.net` host, or in a
debug build `http://10.0.2.2`, the emulator's way to Windows' localhost: a
debug build that names none talks to `http://10.0.2.2:8740/`. A build that
names another server stops at start with an error that names
`RUDDR_SERVER`; a profile or release build that names none has none built
in, and the phone goes to the PC it paired with on the Wi-Fi (A314). An
iPhone's build takes the same rule, but for the emulator's address: none
names a server unless `RUDDR_SERVER` does, its debug build included.

Before the rename to Ruddr (2026-11-08) the app was Windows' `command.exe`
and Android's `io.github.marcelomendoncasoares.command`, built with
`COMMAND_SERVER`. The renamed app is a new one on the phone, installed beside
the old: uninstall the old one once it runs. The server talks to both alike,
since the wire never names the package.

## Windows

`windows/` builds `ruddr.exe`, which can carry a server for it to set up
in WSL at its first start. Flutter builds for Windows only on Windows ("build
windows" only supported on Windows hosts), so it takes two machines in one:
- **In WSL,** this checkout, with Dart, cargo for iroh's library and npm
  for Grok's reader, as the server's bundle builds.
- **On Windows,** Flutter for Windows, with Visual Studio's "Desktop
  development with C++".

First, in WSL, stage the server the app carries:

```sh
ruddr_server/tool/build_iroh.sh       # once for each iroh version
ruddr_flutter/tool/stage_server.sh
```

It builds the server's bundle from this checkout into `ruddr_flutter/server/`,
which git doesn't list: `ruddr.tar.gz`, its `install.sh` and its
`changes.json`. `stage_server.sh --none` takes it away.

Then copy the app into a Windows folder with Windows' own robocopy, as
WSL's cp can't set a file's mode or time there. Leave out `build`,
`.dart_tool` and `ephemeral`, whose plugin links Windows can't follow: the
build makes them again. Copy each package `pubspec.yaml` reads by path with
it, in the same places beside it: `ruddr_client`,
`ruddr_cloud/ruddr_cloud_client` and `ruddr_cloud/ruddr_pass`. For each
one, from a Windows terminal:

```bat
robocopy \\wsl.localhost\<distro>\<checkout>\ruddr_flutter C:\src\ruddr\ruddr_flutter /MIR /XD build .dart_tool ephemeral
```

On Windows, in that `ruddr_flutter`:

```bat
flutter build windows
```

It lands in `build\windows\x64\runner\Release\`: `ruddr.exe`, with the
staged server beside it in `server\` (`tool/carry_server.cmake`). A Debug
build, as `flutter run` makes, carries none, and neither does a build with
nothing staged. Either takes out what an earlier build into that folder
carried. An app that carries no server sets none up, and talks to the one
already running in WSL ([Server](#server)).

The pairing's token is kept by `flutter_secure_storage`, in
`%APPDATA%\io.github.marcelomendoncasoares\Ruddr`. `path_provider` names that
folder after the `CompanyName` and `ProductName` of
`windows/runner/Runner.rc`, so `CompanyName` stays as it is: another name
would leave the pairing behind.

## Android

The phone's app is `sh.ruddr.app`, under ruddr.sh as the Mac's is (A377).
A debug or profile build, as a test or `flutter run` puts on a phone, is
`sh.ruddr.app.debug`, an app of its own beside Ruddr, never in its place
(A329). Until A377 Ruddr's id kept the `io.github` one the rename left
(above): the new id is a new app on the phone, which pairs once, and the
old one comes off once the new one runs.

A release build signs with the upload key, `~/.config/ruddr/upload.jks`,
its passwords and alias in `upload.properties` beside it, or with the
keystore `RUDDR_UPLOAD_KEY` names by its whole path, its `.properties`
beside it under its name. Make it once:

```sh
android/upload_key.sh
```

It draws the password at random into the properties, both files mode 600,
never prints it, and keeps a key that is already there. It refuses a key
named by a relative path, which the build would look for in `android/app`,
and one in a git checkout that doesn't ignore the key and its properties.
Keep a copy of both somewhere safe: Google Play takes only what that key
signs, until Google resets it. Without the key, a release APK is signed with
the debug key, and the build says so.

Google Play takes the bundle, signed with the upload key:

```sh
flutter build appbundle --build-number=<n>
```

It lands in `build/app/outputs/bundle/release/app-release.aab`, and it
refuses to build without the upload key, saying where the key goes. Each
upload takes a build number above the last one's. It names no server: the
phone goes to the PC it paired with. Play signs the copies it hands out
with its own key (Play App Signing), so a copy from Play and a build of
yours can't install over each other: a phone keeps the builds you install
on it.

A release build's push comes from your Firebase project's
`google-services.json`, `~/.config/ruddr/google-services.json` or the one
`RUDDR_GOOGLE_SERVICES` names, never committed: its client for
`sh.ruddr.app` (calls.md, *A42's answers*). A json with no client for it
builds without push, and the build says so; without a json, the build has
no push either.

The build's tests build each of these with Gradle, from a scratch upload
key and a made-up Firebase project, never yours:

```sh
flutter test --tags android --run-skipped test/android
```

## macOS

`macos/` builds `Ruddr.app` (`sh.ruddr.app`), for
macOS 13 and later on Apple silicon. A Release build is signed by the Developer ID of the
project's team, with the hardened runtime and a secure timestamp, so it
needs that identity in your login keychain; a Debug or Profile build is
signed ad hoc, for its own Mac. On a Mac, with CocoaPods on PATH for the
web view's plugin:

```sh
FLUTTER_XCODE_ARCHS=arm64 flutter build macos
FLUTTER_XCODE_ARCHS=arm64 flutter build macos --dart-define=RUDDR_SERVER=http://<host>.ts.net:8740/
```

What you hand out comes from `macos/release.sh <folder>` (S413): the
Release build, each program in it checked, notarized by Apple and stapled,
assessed as Gatekeeper assesses a download, then zipped. Its header says
what it needs once, and how to run it over SSH, through `in_session.sh`.

With no server named, it talks to the server on the same Mac; with one, to
that one, plain HTTP to a `*.ts.net` host included, as dart:io's sockets
aren't held to App Transport Security. Flutter 3.44.4 under Xcode 27 can't
build the universal app: its check of the framework's architectures runs
`lipo -verify_arch` with two, which Xcode 27's lipo refuses, so
`FLUTTER_XCODE_ARCHS=arm64` builds it for Apple silicon alone.

A Release build runs outside the App Sandbox, with the hardened runtime, as
a Developer ID app may (S413): macOS registers a sandboxed app's login item
only when the program it runs is sandboxed too, and the server it carries,
which runs your agents, your login shell and hc, can't be. So it keeps its
own files in `~/Library/Application Support/sh.ruddr.app`. A Debug or
Profile build still runs in the sandbox (`DebugProfile.entitlements`), its
home its container, `~/Library/Containers/sh.ruddr.app/Data`. Its web view,
WKWebView, loads local addresses and plain HTTP pages, as a browser does
(`NSAppTransportSecurity` in `Info.plist`); each page version is served to
it from a server of the app's on 127.0.0.1.

Every key that takes Ctrl on Windows takes ⌘ on a Mac, and every label names
it as macOS writes it: ⌘N, ⇧⌘N, ⌥←
(`lib/src/widgets/primary_key.dart`). Ctrl+C sent to an agent and the
terminal's keys stay Ctrl. Until their units come: the system's
notifications, its idle and lock state, the traffic lights, Reopen's
install and Ruddr's own icon.

## iOS

`ios/` builds Ruddr for the iPhone alone (`sh.ruddr.app`, the Mac's id, so
Apple sees one app), for iOS 15 and later, as the phone it is on Android:
the phone's layout and ways, its pages in WKWebView, Scan through the
camera, Anywhere through iroh's xcframework, the images you send through
the photo picker, and its push through Firebase. On a Mac, with CocoaPods
on PATH for the web view's plugin, a build for the simulator:

```sh
FLUTTER_XCODE_ARCHS=arm64 flutter build ios --simulator
```

Its push takes Firebase's settings from
`~/.config/ruddr/GoogleService-Info.plist`, or the file
`RUDDR_GOOGLE_SERVICE_INFO` names, read at the build and never committed,
as Android's build reads its `google-services.json`. A build without them
has no push, which its Xcode log says as a warning ("no Firebase settings
at <path>: this build has no push"); Flutter's own output drops Xcode's
warnings, so `flutter build ios -v` shows it. Like Android's network
security config, App Transport Security lets the web view load plain HTTP
only from `*.ts.net`, `127.0.0.1` and `localhost` from iOS 17 on, and the
view's own content rules hold it to them on iOS 15 and 16 too, where ATS
lets every local host through. Pair with your PC asks iOS once to reach
the Wi-Fi (`ios/Runner/LocalNetworkAsk.swift`), and waits for your answer,
as Android 17's ask does; the simulator, which iOS never asks, goes on at
once. Signing for a device or the App Store comes with
its own unit.

A call's push comes as an alert whose text is the placeholder "Ruddr" and
its note, sealed to the phone's note key. Ruddr's Notification Service
Extension (`ios/RuddrPush`, `sh.ruddr.app.push`) opens the note with the
key the app keeps in the App Group's keychain (`group.sh.ruddr.app`), and
shows the call as Android's notification does, even while the app isn't
running; a note it can't open keeps the placeholder. It opens notes
through `ios/PushNote`, a Swift package whose tests run on the Mac:

```sh
cd ios/PushNote && swift test
```

The simulator's `xcrun simctl push` never starts the extension: a real
push from APNs, to a device or to a simulator's own token, does.

## Tests

```sh
flutter test
```

Every test sets its text in the app's fonts (`test/flutter_test_config.dart`).
Captures are widget tests that paint the window at the drawings' 1280 × 800;
name a folder and they write their PNGs to it:

```sh
flutter test test/fidelity --dart-define=CAPTURES_DIR=<folder>
```
