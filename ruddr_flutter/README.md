# command_flutter

The app's Flutter client, for Windows and Android; Linux is for local runs. Its
screens are the design pages' drawings (`design/<area>/index.html`) and the
rules in `docs/features/`. The theme mirrors `design/shell/app.css`, and every
transition moves as `docs/features/motion.md` says.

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
