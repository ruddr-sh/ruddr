# ruddr_flutter

Ruddr's app, in Flutter, for Windows, macOS, Linux, Android and iPhone.
[The server](../ruddr_server/README.md) keeps your chats, decisions, pages and
reviews, and the app shows them. On a desktop, it talks to the server on the
same machine. A phone pairs with that desktop.

## Build it from source

Set up [the server](../ruddr_server/README.md) first: without one, the app has
nothing to show. Then, with Flutter at
[the version our checks run](../.github/actions/setup/action.yml), from this
folder:

| For | On | With | Run |
|---|---|---|---|
| Windows | Windows, beside WSL | Visual Studio's C++ tools | [its own steps](#windows) |
| macOS | a Mac | Xcode and CocoaPods | `flutter build macos --debug` |
| Linux | Linux | clang, CMake, Ninja, and GTK's and libsecret's headers | `flutter build linux` |
| Android | any of them | the Android SDK, its NDK and cargo | `flutter build apk` |
| the iPhone's simulator | a Mac | Xcode and CocoaPods | `FLUTTER_XCODE_ARCHS=arm64 flutter build ios --simulator` |

- **On a Mac,** the app lands in `build/macos/Build/Products/Debug/Ruddr.app`.
  A debug build needs no Apple account.
- **On Linux,** a build from a clean checkout carries no WebKit, so its pages
  open in your browser. `linux/webkit/stage.sh` says how to give it one.
- **For Android,** it lands in `build/app/outputs/flutter-apk/app-release.apk`,
  signed with your upload key where you've made one (`android/upload_key.sh`),
  else with Android's debug key. The first build is a long one: it compiles
  iroh, in Rust, for each kind of phone.
- **To pair a phone,** click the R at the foot of the desktop app, then Pair a
  phone. A server you run by hand needs [a port for your
  Wi-Fi](../ruddr_server/README.md#run-it-by-hand) first.

The rest of this file is how each platform is built and why. The design docs
its comments name are private: the code and its tests show each screen.

## Server

The app talks to the server a build names, else to this machine's, which
Windows reaches through WSL's localhost. A desktop build finds
it as it starts (`lib/src/backend/server_address.dart`): at the port the
server wrote in its data folder on Linux and macOS, else on the first of
8740, 8741 and 8742 that answers as Ruddr's (`ruddr.identify`), else at
8740, where it waits for it. Each stream to it that is lost looks again, so
a server that comes up later on another of its ports is reached with no
restart. A phone pairs with your PC, so its build names no server. One can name
a server of your tailnet, over plain HTTP, with your host's name for `HOST`:

```sh
flutter build apk --dart-define=RUDDR_SERVER=http://HOST.ts.net:8740/
```

On Android the server is `https`, or `http` to a `*.ts.net` host, or in a
debug build `http://10.0.2.2`, the emulator's way to Windows' localhost: a
debug build that names none talks to `http://10.0.2.2:8740/`. A build that
names another server stops at start with an error that names
`RUDDR_SERVER`; a profile or release build that names none has none built
in, and the phone goes to the PC it paired with on the Wi-Fi (A314). An
iPhone's build takes the same rule, but for the emulator's address: none
names a server unless `RUDDR_SERVER` does, its debug build included.

## Windows

`windows/` builds `ruddr.exe`, which can carry a server for it to set up
in WSL at its first start. Flutter builds for Windows only on Windows ("build
windows" only supported on Windows hosts), so it takes two machines in one:
- **In WSL,** this checkout, with Dart and cargo for iroh's library, as the
  server's bundle builds.
- **On Windows,** Flutter for Windows, with Visual Studio's "Desktop
  development with C++".

On a PC with no WSL, an app that carries its server puts one in first, with an
Ubuntu, behind one permission of Windows' (`lib/src/shell/wsl_set_up.dart`):
it reads the PC before each step, so one closed midway goes on from there. It
runs `wsl.exe` only once `C:\Program Files\WSL\wsl.exe` is there, since on a
PC with none Windows answers any call of it with a window of its own.

First, in WSL, from the root of the checkout, stage the server the app carries:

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
build makes them again. Copy `ruddr_client` beside it, which its
`pubspec.yaml` reads by path. From a Windows terminal, with your distro's
name for `DISTRO` and the checkout's path in it for `CHECKOUT`:

```bat
robocopy \\wsl.localhost\DISTRO\CHECKOUT\ruddr_flutter C:\src\ruddr\ruddr_flutter /MIR /XD build .dart_tool ephemeral
robocopy \\wsl.localhost\DISTRO\CHECKOUT\ruddr_client C:\src\ruddr\ruddr_client /MIR /XD build .dart_tool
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

### Its package

`windows/package.sh` makes the package the Microsoft Store installs, from a
Release build that carries its server. It takes a whole checkout on Windows,
not the copy above, as the history numbers the build, with the staged server in
its `ruddr_flutter/server/`. In Git's bash, from the checkout's root:

```sh
ruddr_flutter/windows/package.sh <folder> 1.0.0
```

It leaves `Ruddr.msix` in `<folder>`, unsigned: the Store signs it. Partner
Center's identity comes in `RUDDR_STORE_NAME`, `RUDDR_STORE_PUBLISHER` and
`RUDDR_STORE_PUBLISHER_NAME`; without them it's a test's. The manifest and the
images are in `windows/package/`.

A release's comes from `release.yml`, which runs that script on
GitHub's Windows with the server its Linux job built
([Cutting a release](../changelog.d/README.md#cutting-a-release)). There
`RUDDR_RELEASE` names the version too, and the app carries that release's
What's new in place of every install's changes. The server's bundle and the
Linux and Mac scripts below take the same variable.

The app is one, packaged or not, and asks Windows once, as it starts
(`lib/src/shell/windows_package.dart`). In a package:
- **Its files** are in the package's own folder,
  `%LOCALAPPDATA%\Packages\<family>`, and go with it.
- **Its start at sign-in** is the package's startup task, in place of the Run
  key.
- **Its next versions** come from the Microsoft Store
  (`lib/src/shell/windows_store.dart`, `windows/runner/store_updates.h`), which
  the app asks as it starts and every 6 hours. It downloads by itself, then
  Reopen turns gold. Windows ends the app to replace it, so the view you were
  in waits in a file for the next start (`lib/src/shell/handed_view.dart`).
  The Store answers only for an app it installed.
- **Its notifications** are the package's.
- **Your phone's way in on your Wi-Fi** is the package's firewall rule, so Pair
  a phone opens on its code and nothing asks first. The rule holds on networks
  marked Private, and the app listens on those alone, since Windows would ask
  of itself on a Public one (`windows/runner/network_marks.h`).

`windows/package_look.sh` tries all of it on a GitHub runner: it installs,
starts, updates and removes the package there, and draws what it saw. It
never runs on a PC of yours.

`windows/wsl_look.sh` goes there through WSL's own install, from a PC with
none, and draws what Windows shows, says and returns at each step. It never
runs on a PC of yours either.

`windows/first_look.sh` opens the package there on a PC with no WSL, and goes
by Install WSL alone to the stop that asks which agent you use, drawing each
one it meets; then again with the app closed halfway, with WSL put in by hand
beside it, and with a restart due. It makes the package,
and the `first_look_*.sh` beside it go through a part or two each, on a machine
of their own: GitHub's newest Windows, or `windows-2022`, an older one. It never runs on a PC of yours: it takes WSL out first.

`windows/restart_look.sh` tries there what could bring WSL and the server back
after a restart that nobody signs in to, and draws how long each stays up. Nor
does it run on a PC of yours.

`windows/slow_start_look.sh` builds the app there, and signs someone in to a PC
whose Ubuntu is slow to start: the app's start at sign-in holds WSL for 10
minutes, so that its server comes. It too stays off your PC.

### Where the pairing is kept

The pairing's token is kept by `flutter_secure_storage`, in
`%APPDATA%\io.github.marcelomendoncasoares\Ruddr`. An app that runs from its
package keeps it in the package's own folder, under
`LEMON& SOFTWARE LTDA\Ruddr`. `path_provider` names that
folder after the `CompanyName` and `ProductName` of
`windows/runner/Runner.rc`, so `CompanyName` stays as it is: another name
would leave the pairing behind.

## Linux

`linux/` builds `ruddr` (`sh.ruddr.app`), for 64-bit PCs with systemd:
Ubuntu 22.04 and later, Debian 12 and 13, Fedora and Arch. One command puts
it among your apps, and the same one puts the newest version in its place:

```sh
curl -fsSL https://ruddr.sh/install.sh | sh
curl -fsSL https://ruddr.sh/install.sh | sh -s -- --remove
```

That is `linux/install.sh`, whose header says all it does. It takes the
newest release's `Ruddr-linux-x64.tar.gz`, checks it against our key with
openssl before it opens it, and puts it in `~/.local/share/ruddr-app`, with no
password. An installed app looks for its next version as it starts and every
6 hours (`lib/src/shell/next_versions.dart`), and the same script, which it
holds, brings it in: Reopen then turns gold. A version that doesn't come
down whole, that our key didn't sign, or that's older than the one there,
changes nothing.

`--remove` takes the app out. The server it put in stops a minute later, its
agents with it, and your data stays for the next time.

What you hand out comes from `linux/release.sh <folder>`, on Ubuntu 22.04 or
in a container of it, as a build runs on its own C library or a later one;
it refuses one that asks for a later one. Stage the server it carries first,
as for Windows (above); its header says what else it needs. The archive is
signed with the key that `linux/release_key.sh` makes once and never prints,
`~/.config/ruddr/release.pem`. Keep a copy of the key somewhere safe: an
installed app takes only what that key signs.

A release has four files for Linux: the archive, its `.sig`, `install.sh`,
and `latest.json`, which names the build, its `buildNumber` and its
`changes`, as a build's own `changes.json` does, and its `version`.
`../tool/release.sh` signs the archive and puts the four out with the Mac's,
as [Cutting a release](../changelog.d/README.md#cutting-a-release) says.

## Android

For a phone of yours, `flutter build apk` is enough. With no upload key, below,
it signs with Android's debug key, and says so. A debug build is for the
emulator: it looks for the server at `10.0.2.2`, the emulator's way to the
machine it runs on.

The phone's app is `sh.ruddr.app`, under ruddr.sh as the Mac's is (A377).
A debug or profile build, as a test or `flutter run` puts on a phone, is
`sh.ruddr.app.debug`, an app of its own beside Ruddr, never in its place
(A329).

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
signs, until Google resets it.

What goes to Google Play comes from `android/release.sh` (S638), on Linux or
a Mac, at the commit of a release:

```sh
android/release.sh <keys> <folder> --build-name=<version>
```

It carries that release's What's new alone, takes the number of its commit,
or a `--build-number` of yours, above your last upload's, and builds the
bundle with the upload key and the `google-services.json` in `<keys>`, a
folder only you can read. It checks the bundle's signature, version, number
and push, and that it names no server: the phone goes to the PC it paired
with. Then it leaves `Ruddr.aab` in `<folder>`, new, with its SHA-256 in
`done`. It sends nothing. A bundle never builds without the upload key. Play
signs the copies it hands out with its own key (Play App Signing), so a copy
from Play and a build of yours can't install over each other: a phone keeps
the builds you install on it.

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
flutter build macos --debug
```

A Debug build carries no server. A Release or Profile one does, so make what
the server's bundle takes first, with cargo, from the root of the checkout:

```sh
ruddr_server/tool/build_iroh.sh    # once for each iroh version
```

Then, in `ruddr_flutter`:

```sh
FLUTTER_XCODE_ARCHS=arm64 flutter build macos
```

What you hand out comes from `macos/release.sh <folder>` (S413): the
Release build, each program in it checked, in a disk image, `Ruddr.dmg`,
beside a link to Applications (A408). The app and the image are each signed,
notarized by Apple, stapled, and assessed as Gatekeeper assesses a download.
Its header says what it needs once, and how to run it over SSH, through
`in_session.sh`. How Finder shows the image is `macos/disk_image/layout.py`'s.

Opened from anywhere but an Applications folder, a build that names itself
with `RUDDR_BUILD` and `RUDDR_BUILD_NUMBER`, as a release does, registers no
server: it offers to install itself first (`lib/src/shell/mac_install.dart`).
A build of your own names neither, so it runs from where it's built.
`tool/ci/look_mac.sh` does it all in real windows on GitHub's Mac.

An installed app looks for its next version as it starts and every 6 hours,
and downloads it, as on Linux (`lib/src/shell/mac_next_version.dart`).
[Sparkle](https://sparkle-project.org) does it, with no window of its own:
`macos/NextVersion`, a package whose tests run with `swift test`, is all that
speaks to it, and Reopen turns gold once the version is down and checked.
Sparkle reads `appcast.xml` among the newest release's files, which
`../tool/appcast.sh` writes, and takes only what the key of `SUPublicEDKey`
in `Info.plist` signed, the feed and the disk image. `../tool/release.sh`
takes that key's path; keep a copy of the key somewhere safe.
`tool/ci/look_mac_next.sh` goes from one version to the next in real windows
on GitHub's Mac.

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
terminal's keys stay Ctrl.

Its window has macOS's own lights, which the runner places with an empty
toolbar (`macos/Runner/WindowHead.swift`) and the heads begin after
(`lib/src/shell/mac_window.dart`). The red one leaves Ruddr in the Dock,
awake, for its calls to come. What only a real window shows, as a drag, a
double click, full screen and the Dock, is seen by
`macos/check_window.sh <folder>`, which takes the pointer, so it runs by
hand on a Mac nobody sits at, as GitHub's runner, and nowhere else.

Its calls come as macOS's own notifications
(`lib/src/shell/mac_notifications.dart`), which macOS asks you to allow as
the first one comes, and Core Graphics tells how long since its last input
and whether it's locked (`lib/src/shell/mac_presence.dart`), with no
permission. macOS's question and a click on a banner are seen by
`macos/check_calls.sh <folder>`, by hand on such a Mac too.

## Linux

Its calls go to the desktop's own notifications over D-Bus
(`lib/src/shell/linux_notifications.dart`), a click giving the runner the
token that brings the window forward on Wayland. GNOME gives one only to an
app installed with its `.desktop` file, named after the runner's
`APPLICATION_ID`; without it, a click opens the item in a window that stays
behind. GNOME, Cinnamon and KDE on X11 tell how long since the last input,
and logind whether the screen is locked
(`lib/src/shell/linux_presence.dart`). What a desktop doesn't tell, the
app's log says once: KDE on Wayland tells its lock alone.
`linux/check_calls.sh <folder>` sends a call to a GNOME with no screen,
clicks it and has it leave, by hand on GitHub's `ubuntu-latest` and nowhere
else.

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
lets every local host through. A page's localhost link opens your PC's
page through the server's proxy, as on Android, from iOS 17 on, which
takes a proxy for a web view (`ios/Runner/LocalhostProxy.swift`): iOS
sends names alone through one, so a link to `127.0.0.1` or `[::1]` loads
at `localhost`, at its port and path; below iOS 17, it says it can't.
Pair with your PC asks iOS once to reach
the Wi-Fi (`ios/Runner/LocalNetworkAsk.swift`), and waits for your answer,
as Android 17's ask does; the simulator, which iOS never asks, goes on at
once.

What goes to the App Store comes from `ios/release.sh` (S577), on a Mac,
over SSH too:

```sh
ios/release.sh <keys> <folder> --build-name=<version>
ios/release.sh <keys> <folder> --build-name=<version> --upload
```

It carries the release's What's new alone and takes its commit's number, as
Android's does, builds the app for a real iPhone and signs it by hand, with
the distribution certificate and the two App Store profiles in `<keys>`. The
build has a home folder and a keychain of its own, which go once it's
signed, or as the run ends, however it does: your keychains and your
profiles are never read or changed. It checks what it signed, then leaves
`Ruddr.ipa` in `<folder>`, new, with its SHA-256 in `done`. With `--upload`,
it first sends the app to App Store Connect and waits for Apple's answer. It
never asks for a review, and adds no tester. Its header names each file
`<keys>` holds, a folder only you can read. Each upload takes a build number
above the last one's, as Google Play's do: `--build-number` gives one of
yours. `--dart-define` goes on to Flutter. A build of any other kind names no
profile, and Xcode signs it as it does by itself.

A call's push comes as an alert whose text is the placeholder "Ruddr" and
its note, sealed to the phone's note key. Ruddr's Notification Service
Extension (`ios/RuddrPush`, `sh.ruddr.app.push`) opens the note with the
key the app keeps in the App Group's keychain (`group.sh.ruddr.app`), and
shows the call as Android's notification does, its chat and its kind over
its title, words the server seals in the note, even while the app isn't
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

The tests that draw pages need a headless Chromium, named `chromium` on the
`PATH`.

Every test sets its text in the app's fonts (`test/flutter_test_config.dart`).
Captures are widget tests that paint the window at the drawings' 1280 × 800;
name a folder for `FOLDER` and they write their PNGs to it:

```sh
flutter test test/fidelity --dart-define=CAPTURES_DIR=FOLDER
```

## Its walks

What only a real desktop shows is walked on GitHub's machines, before each
release: a day with Ruddr on Windows, Ubuntu, Fedora and macOS, from its first
start to its uninstall, with a stand-in for the agent (`../tool/ci/day_agent.py`)
that asks nobody anything.

```sh
gh workflow run walks.yml --ref main
```

One run makes each system's package once, and takes every walk from it, on a
machine of its own. Its page says what was walked, whether it holds, and each
step in a table, a column a system (`../tool/walks.dart`): held, failed, not
shown and why, or can't read, where a person may still see it in its picture.

The walks are `windows/day_look.sh`, `linux/day_look.sh` and
`../tool/ci/day_mac.sh`, each of whose headers says what it goes through. One is
taken again by itself through `look.yml`, as `walks.yml` says. None of them ever
runs on a PC of yours.
