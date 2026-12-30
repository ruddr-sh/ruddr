import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'motion.dart';

/// Types [word] in the Find whose field is [field] a letter at a time, each in
/// the frame after the last, lets what it finds come to rest, and gives the
/// most of [built] there were in any frame of a letter.
Future<int> typeLetters(
  WidgetTester tester,
  String word, {
  required Finder field,
  required Finder built,
}) async {
  var most = 0;
  for (var letters = 1; letters <= word.length; letters++) {
    await tester.enterText(field, word.substring(0, letters));
    await tester.pump();
    most = math.max(most, built.evaluate().length);
  }
  await settle(tester);
  return most;
}
