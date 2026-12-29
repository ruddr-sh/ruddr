import 'dart:async';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart' show setUp;

import 'support/fonts.dart';
import 'support/motion.dart';

/// Every test sets its text in the app's own fonts, so layouts and captures
/// measure what the app shows rather than the test font's square glyphs,
/// and runs on the binding that tells what moves ([MotionBinding]). The app's
/// runner, which no test has, answers that nobody copied a picture, unless
/// the test puts one on the clipboard (`putOnClipboard`): a box's menu waits
/// for that answer.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = MotionBinding.ensureInitialized();
  await loadAppFonts();
  setUp(
    () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('ruddr/clipboard'),
      (_) async => false,
    ),
  );
  await testMain();
}
