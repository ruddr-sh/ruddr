import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show drawingClock;
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/pages.dart' show pagesTime;
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_head_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/unreached_head.dart';
import 'compaction_test.dart' as chat;

// Captures of the phone out of reach beside design page 124's states (L610):
// a chat (`#phone-a`), a decision (`#phone-a2`) and a review.

/// How long the next try is away as the server goes, a little of which passes
/// before the capture.
const nextTry = Duration(seconds: 4);

/// Conflict resolution v2 on the phone, its server lost.
Future<void> showChatOut(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors);
  await chat.openOnPhone(
    tester,
    backend,
    now: PhoneHead.drawnAt,
    row: PhoneHead.row,
  );
  await serverGoes(tester, backend, after: nextTry);
}

/// P8 on the phone, its server lost.
Future<void> showDecisionOut(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = DecisionsPage.backend(
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
  await serverGoes(tester, backend, after: nextTry);
}

/// The review on the phone, its server lost.
Future<void> showReviewOut(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = ReviewPage.backend(clock: drawingClock(pagesTime));
  await openReviewOnPhone(tester, backend);
  await serverGoes(tester, backend, after: nextTry);
}

void main() {
  testWidgets('Given a chat on the phone, its server lost, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showChatOut(tester, Brightness.light);

    final size = await captureWindow(tester, 'out-of-reach-chat.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a chat on the phone, its server lost, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showChatOut(tester, Brightness.dark);

    final size = await captureWindow(tester, 'out-of-reach-chat.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given a decision on the phone, its server lost, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showDecisionOut(tester, Brightness.light);

      final size = await captureWindow(tester, 'out-of-reach-decision.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a decision on the phone, its server lost, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showDecisionOut(tester, Brightness.dark);

      final size = await captureWindow(tester, 'out-of-reach-decision.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review on the phone, its server lost, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showReviewOut(tester, Brightness.light);

      final size = await captureWindow(tester, 'out-of-reach-review.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review on the phone, its server lost, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showReviewOut(tester, Brightness.dark);

      final size = await captureWindow(tester, 'out-of-reach-review.dark');

      expect(size, phoneDrawing);
    },
  );
}
