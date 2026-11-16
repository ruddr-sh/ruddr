import 'dart:io';

/// Why Dart's language server can't run here, as a test's `skip`: no
/// `dart` on PATH, or one that fails; null where it can.
String? noDart() {
  try {
    return Process.runSync('dart', ['--version']).exitCode == 0
        ? null
        : '`dart --version` fails here';
  } on ProcessException {
    return 'no dart on PATH';
  }
}
