import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker/leak_tracker.dart' show forceGC;

/// Waits until nothing holds what [held] pointed to, through as many
/// collections as Dart needs of a young thing and an old one, and fails once
/// [collections] of them left it there. A widget test calls it in its
/// `runAsync`.
Future<void> untilGone(
  WeakReference<Object> held, {
  int collections = 20,
}) async {
  for (var each = 0; each < collections; each++) {
    if (held.target == null) return;
    await forceGC(timeout: const Duration(seconds: 10));
  }
  if (held.target case final left?) {
    fail('Something still holds a ${left.runtimeType} that should be gone.');
  }
}
