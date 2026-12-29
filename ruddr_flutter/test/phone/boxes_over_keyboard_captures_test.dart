import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../support/boxes_on_phone.dart';
import '../support/captures.dart';
import '../support/phone.dart' show phoneSideways;
import '../support/semantics.dart';
import '../support/system.dart';

// Captures of ten lines written in the boxes L647 mends, on a phone on its
// side over a keyboard 200 px tall, for the coordinator to see each whole.

void main() {
  readsSemantics();

  testWidgets(
    "Given a chat's Threads, a thread's card open on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openThreadCard(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/thread-card.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a chat's Threads, a thread's card open on a phone on its side, in the dark theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final box = await openThreadCard(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/thread-card.dark');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a chat's Threads, writing in Start a thread on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openStartThread(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/start-thread.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a decision on its own screen on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openDecision(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/decision.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a decision's option on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openOption(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/option.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a page's thread in its sheet on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openPageThread(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/page-thread.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a page's thread in its sheet on a phone on its side, in the dark theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final box = await openPageThread(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/page-thread.dark');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a review's thread in its sheet on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openReviewThread(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/review-thread.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a thread from GitHub in a review's sheet on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openGitHubThread(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/github-thread.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given a new note on a review's line on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openReviewNote(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/review-note.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given Post review's sheet on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openSummary(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/post-review.light');

      expect(size, phoneSideways);
    },
  );

  testWidgets(
    "Given Ask an agent's sheet on a phone on its side, in the light theme, "
    'when you write ten lines in its box over the keyboard and the window is captured, '
    'then the capture is the size of a phone on its side.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final box = await openAsk(tester);
      await writeOverKeyboard(tester, box, size: phoneSideways, keyboard: 200);

      final size = await captureWindow(tester, 'l647/ask-an-agent.light');

      expect(size, phoneSideways);
    },
  );
}
