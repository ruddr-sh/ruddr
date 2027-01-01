import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/work.dart';

import '../support/captures.dart';
import '../support/focus.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'review_waits_test.dart' show focusPartOf, startOnChats;

// Captures of a review that waits on you on its chat's row (A188; review.md,
// *A review that waits on you*), for the coordinator to hold to design page
// 42's rows and card (needs-you/p2 E): Brief's review of its branch
// "projects", its agent having answered your notes at 15:41, counted in
// Brief's ring, listed in the card a rest shows, and under Focus's Not
// blocking.

/// Kestrel's chats, Brief's review waiting on you for its answers since 15:41.
FakeBackend _answered() => CodeWork.backend(
  work: [CodeWork.briefAnswered],
  pages: [
    CodeWork.briefRow.copyWith(
      title: 'projects',
      waitsOnYou: () => WorkWaits.answer,
      waitsOnYouSince: () => DateTime(2026, 11, 19, 15, 41),
    ),
  ],
);

void main() {
  testWidgets(
    "Given Brief's review waiting on you for its answers, in the light theme, "
    "when the mouse rests on Brief's row and the window is captured, "
    "then the capture holds the card's entry of the review, Answered your note.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnChats(tester, _answered());
      await restOnRow(tester, 'Brief');

      await captureWindow(tester, 'review-waits-card.light');

      expect(inRowsCard(find.text('Answered your note')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Brief's review waiting on you for its answers, in the dark theme, "
    "when the mouse rests on Brief's row and the window is captured, "
    "then the capture holds the card's entry of the review, Answered your note.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnChats(tester, _answered());
      await restOnRow(tester, 'Brief');

      await captureWindow(tester, 'review-waits-card.dark');

      expect(inRowsCard(find.text('Answered your note')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Brief's review waiting on you for its answers, in the light theme, "
    'when the desktop lists Focus and the window is captured, '
    'then the capture holds Brief alone under Not blocking.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnChats(tester, _answered());
      await lookThrough(tester, 'Focus');

      await captureWindow(tester, 'review-waits-focus.light');

      expect(focusPartOf(tester, 'Not blocking'), ['Brief']);
    },
  );
}
