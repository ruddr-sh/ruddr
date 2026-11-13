import 'dart:async';

import 'support/fonts.dart';
import 'support/motion.dart';

/// Every test sets its text in the app's own fonts, so layouts and captures
/// measure what the app shows rather than the test font's square glyphs,
/// and runs on the binding that tells what moves ([MotionBinding]).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  MotionBinding.ensureInitialized();
  await loadAppFonts();
  await testMain();
}
