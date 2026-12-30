import 'dart:async';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart' show setUp;
import 'package:ruddr_flutter/src/model/code_grammar.dart' show CodeGrammar;

import 'support/fonts.dart';
import 'support/motion.dart';

/// Every test sets its text in the app's own fonts, so layouts and captures
/// measure what the app shows rather than the test font's square glyphs,
/// and runs on the binding that tells what moves ([MotionBinding]). The app's
/// runner, which no test has, answers that nobody copied a picture, unless
/// the test puts one on the clipboard (`putOnClipboard`): a box's menu waits
/// for that answer. Its hours are 24, as the drawings', unless it asks for 12
/// (`setHours`). A short text's colours are read on the test's own thread,
/// since its clock never hears another's.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = MotionBinding.ensureInitialized();
  await loadAppFonts();
  CodeGrammar.shared.readsHere = true;
  setUp(() {
    binding.platformDispatcher.alwaysUse24HourFormatTestValue = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('ruddr/clipboard'),
      (_) async => false,
    );
  });
  await testMain();
}
