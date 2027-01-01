import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/review_talk_head_test.dart'
    show talkHeadIn, talkLooksIn, talkNamesHeard;
import '../shell/review_two_cards_test.dart' show talkOnTheirs;
import '../support/app.dart' show drawingClock;
import '../support/descendant.dart';
import '../support/draft_first.dart';
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart' show talkCardIn;
import 'review_github_comment_test.dart' show openSheetOn;

// Your talk's card names its agent once in the phone's sheet too (L770), as
// test/shell/review_talk_head_test.dart holds it on the desktop.

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your question to its agent there, answered,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend(thread: talkOnTheirs));

      Future<void> open(WidgetTester tester) async {
        await openReviewOnPhone(
          tester,
          backend,
          clock: drawingClock(DateTime(2026, 11, 23, 15)),
        );
        await openSheetOn(tester, 'Lines 42–43  picker.dart');
      }

      testWidgets(
        'when its row in Threads is tapped, '
        "then your talk's head says Your talk and Here only, and the agent's face stands on its answer alone (L770).",
        (tester) async {
          await open(tester);

          expect(talkHeadIn(tester, talkCardIn(reviewSheet)), (
            says: 'Your talk | Here only',
            faces: 0,
            inCard: 1,
          ));
        },
      );

      testWidgets(
        "when your talk's head is tapped, "
        "then it's one line with the agent's face, You and Design pages, its two notes and when the last came (L770).",
        (tester) async {
          await open(tester);

          await tester.tap(
            descendant(
              of: talkCardIn(reviewSheet),
              matching: find.text(talkHead),
            ),
          );
          await letPageSettle(tester);

          expect(talkHeadIn(tester, talkCardIn(reviewSheet)), (
            says: 'You and Design pages | 2 notes · 11:02',
            faces: 1,
            inCard: 1,
          ));
        },
      );

      testWidgets("when your talk's head is tapped, and its line then, "
          'then it says Your talk and Here only again, with no face (L770).', (
        tester,
      ) async {
        await open(tester);

        await tester.tap(
          descendant(
            of: talkCardIn(reviewSheet),
            matching: find.text(talkHead),
          ),
        );
        await letPageSettle(tester);
        await tester.tap(
          descendant(
            of: talkCardIn(reviewSheet),
            matching: find.text(talkFolded),
          ),
        );
        await letPageSettle(tester);

        expect(talkHeadIn(tester, talkCardIn(reviewSheet)), (
          says: 'Your talk | Here only',
          faces: 0,
          inCard: 1,
        ));
      });

      testWidgets(
        "when your talk's head is tapped, "
        "then midway its name gives way to its line's, which stands alone by motion.md's limit (L770).",
        (tester) async {
          await open(tester);

          await tester.tap(
            descendant(
              of: talkCardIn(reviewSheet),
              matching: find.text(talkHead),
            ),
          );
          await tester.pump();
          await tester.pump(midMotion);
          final midway = talkLooksIn(tester, talkCardIn(reviewSheet));
          await tester.pump(motionLimit - midMotion);
          await tester.pump();
          final byLimit = talkLooksIn(tester, talkCardIn(reviewSheet));
          await letPageSettle(tester);

          expect(
            (
              opens: midway.open > 0 && midway.open < 1,
              folds: midway.folded > 0 && midway.folded < 1,
              byLimit: byLimit,
            ),
            (opens: true, folds: true, byLimit: (open: 0.0, folded: 1.0)),
          );
        },
      );

      testWidgets(
        'when its row in Threads is tapped and a screen reader goes through it, '
        'then it hears Your talk with Design pages, here only (L770).',
        (tester) async {
          await open(tester);

          final heard = talkNamesHeard(tester);

          expect(heard, {talkHeard});
        },
      );

      testWidgets(
        "when your talk's head is tapped and a screen reader goes through it, "
        'then it hears Your talk with Design pages, here only (L770).',
        (tester) async {
          await open(tester);

          await tester.tap(
            descendant(
              of: talkCardIn(reviewSheet),
              matching: find.text(talkHead),
            ),
          );
          await letPageSettle(tester);
          final heard = talkNamesHeard(tester);

          expect(heard, {talkHeard});
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and Design pages' own note on the picker's lines 42 to 43 with the comment it drafted for GitHub there, "
    'when its row in Threads is tapped, '
    "then your talk's head, right over the agent's words, says Your talk and Here only, and its face stands on them alone (L770).",
    (tester) async {
      await openReviewOnPhone(tester, agentNoted(drafted: true));
      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      expect(talkHeadIn(tester, talkCardIn(reviewSheet)), (
        says: 'Your talk | Here only',
        faces: 0,
        inCard: 1,
      ));
    },
  );
}
