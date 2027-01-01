import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;

import '../shell/review_two_cards_captures_test.dart'
    show agentFirst, answeredThread;
import '../shell/review_two_cards_test.dart' show talkOnTheirs, theirs;
import '../support/app.dart' show drawingClock;
import '../support/captures.dart';
import '../support/draft_first.dart' show talkHead;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread;

// Captures of page 154's A on the phone (A786; thread-apart/p1 A), for the
// coordinator to hold to its phone: GitHub's thread with mira-k's answer over your
// talk with the agent in the sheet, light and dark, and with tvaldez's comment
// tapped, which shows what it takes; and your talk as its agent began it, open
// and folded (L770). The desktop's are in
// test/shell/review_two_cards_captures_test.dart.

/// Opens the thread in the review's sheet, in [theme], over your [talk].
Future<void> _show(
  WidgetTester tester,
  Brightness theme, {
  required List<PageEntry> talk,
}) async {
  setSystemBrightness(tester, theme);
  await openReviewOnPhone(
    tester,
    answeredThread(talk),
    clock: drawingClock(DateTime(2026, 11, 23, 15)),
  );
  await openSheetOn(tester, 'Lines 42–43  picker.dart');
}

void main() {
  readsSemantics();

  testWidgets(
    "Given GitHub's thread with an answer over your talk with the agent in the phone's sheet, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _show(tester, Brightness.light, talk: talkOnTheirs);

      final size = await captureWindow(tester, 'a786/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk with the agent in the phone's sheet, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _show(tester, Brightness.dark, talk: talkOnTheirs);

      final size = await captureWindow(tester, 'a786/phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread in the phone's sheet, its first comment tapped, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _show(tester, Brightness.light, talk: talkOnTheirs);
      await tester.tap(
        inSheetThread(find.textContaining(theirs, findRichText: true)),
      );
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'a786/phone-tapped.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, in the phone's sheet, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing (L770).',
    (tester) async {
      await _show(tester, Brightness.light, talk: agentFirst);

      final size = await captureWindow(tester, 'l770/phone-open.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, in the phone's sheet, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing (L770).',
    (tester) async {
      await _show(tester, Brightness.dark, talk: agentFirst);

      final size = await captureWindow(tester, 'l770/phone-open.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, in the phone's sheet, in the light theme, "
    'when your talk is folded and the window is captured, '
    'then the capture is the size of a phone drawing (L770).',
    (tester) async {
      await _show(tester, Brightness.light, talk: agentFirst);
      await tester.tap(find.text(talkHead));
      await letPageSettle(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'l770/phone-folded.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given GitHub's thread with an answer over your talk, which its agent began, in the phone's sheet, in the dark theme, "
    'when your talk is folded and the window is captured, '
    'then the capture is the size of a phone drawing (L770).',
    (tester) async {
      await _show(tester, Brightness.dark, talk: agentFirst);
      await tester.tap(find.text(talkHead));
      await letPageSettle(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'l770/phone-folded.dark');

      expect(size, phoneDrawing);
    },
  );
}
