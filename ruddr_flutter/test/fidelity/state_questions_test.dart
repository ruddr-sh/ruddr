import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../shell/answer_lost_test.dart' show askAboutIt;
import '../shell/message_boxes_test.dart' show showS25;
import '../shell/state_questions_test.dart'
    show askOnPhone, round2Alone, showS25OnPhone;
import '../support/captures.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show letMotionEnd;
import '../support/system.dart';

// A question on a state's block drawn as a message (A502; quiet.md,
// *Questions on a block*): Round 2's S25 unfolded, its question answered,
// and one more on its way under them, in both windows.

/// Round 2 working alone, its server never taking the next question.
FakeBackend slowToTake() =>
    round2Alone()..questionsAfter = Completer<void>().future;

void main() {
  readsSemantics();

  testWidgets(
    "Given Round 2's state open on S25 in a desktop window, its question answered, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showS25(tester, round2Alone());

      final size = await captureWindow(tester, 'state-question.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 in a desktop window, its question answered, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showS25(tester, round2Alone());

      final size = await captureWindow(tester, 'state-question.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 in a desktop window, Why not first? on its way under its answer, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showS25(tester, slowToTake());
      await askAboutIt(tester, 'Why not first?');
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'state-question-going.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 in a desktop window, Why not first? on its way under its answer, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showS25(tester, slowToTake());
      await askAboutIt(tester, 'Why not first?');
      await letMotionEnd(tester);

      final size = await captureWindow(tester, 'state-question-going.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 on the phone, its question answered, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showS25OnPhone(tester, round2Alone());

      final size = await captureWindow(tester, 'phone-state-question.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 on the phone, its question answered, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showS25OnPhone(tester, round2Alone());

      final size = await captureWindow(tester, 'phone-state-question.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 on the phone, Why not first? on its way under its answer, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showS25OnPhone(tester, slowToTake());
      await askOnPhone(tester, 'Why not first?');
      await letMotionEnd(tester);

      final size = await captureWindow(
        tester,
        'phone-state-question-going.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Round 2's state open on S25 on the phone, Why not first? on its way under its answer, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showS25OnPhone(tester, slowToTake());
      await askOnPhone(tester, 'Why not first?');
      await letMotionEnd(tester);

      final size = await captureWindow(
        tester,
        'phone-state-question-going.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
