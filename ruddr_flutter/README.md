# ruddr_flutter

The app's Flutter client, for Windows and Android; Linux is for local runs. Its
screens are the design pages' drawings (`design/<area>/index.html`) and the
rules in `docs/features/`. The theme mirrors `design/shell/app.css`, and every
transition moves as `docs/features/motion.md` says.

## Server

The app talks to the server a build names, else to this machine's,
`http://localhost:8740/`, which Windows reaches through WSL's localhost
(SPEC §14). The phone names the server on the tailnet, over plain HTTP for
now (SPEC §13, D10):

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
