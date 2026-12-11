# ruddr_flutter

The app's Flutter client, for Windows, macOS and Android; Linux is for local
runs. Its screens are the design pages' drawings (`design/<area>/index.html`)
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
names another server, or a profile or release build that names none, stops at
start with an error that names `RUDDR_SERVER`.

Before the rename to Ruddr (2026-11-08) the app was Windows' `command.exe`
and Android's `io.github.marcelomendoncasoares.command`, built with
`COMMAND_SERVER`. The renamed app is a new one on the phone, installed beside
the old: uninstall the old one once it runs. The server talks to both alike,
since the wire never names the package.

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
