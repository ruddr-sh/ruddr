import 'dart:math' show Random;

/// A word no other program would say, 128 bits of the system's own
/// randomness: by it, one run of the app knows the one it started, and a page's
/// own view from whoever else asks for the page.
String newSecretWord() {
  final random = Random.secure();
  return [
    for (var at = 0; at < 4; at++)
      random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
  ].join();
}
