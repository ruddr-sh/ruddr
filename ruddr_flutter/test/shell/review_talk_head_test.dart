import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show CardHead, NoteFace;

import '../support/app.dart' show drawingClock;
import '../support/descendant.dart';
import '../support/draft_first.dart';
import '../support/motion.dart' show midMotion, motionLimit, opacityOf;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'review_github_threads_test.dart' show inTalkCard, talkCard;
import 'review_two_cards_test.dart' show talkOnTheirs;

// Your talk's card under GitHub's names its agent once (L770; review.md,
// *GitHub's thread and your talk stand as two cards*): open, its head says Your
// talk, the agent's face and name on its own words; folded, its line has them.
// The phone's is in test/phone/review_talk_head_test.dart.

/// How [card]'s head, your talk's, stands: what it says, in its order, and how
/// many faces it has; and how many the whole card has.
({String says, int faces, int inCard}) talkHeadIn(
  WidgetTester tester,
  Finder card,
) {
  final head = descendant(of: card, matching: find.byType(CardHead));
  return (
    says: [
      for (final text in tester.widgetList<Text>(
        descendant(of: head, matching: find.byType(Text)),
      ))
        text.data,
    ].join(' | '),
    faces: descendant(
      of: head,
      matching: find.byType(NoteFace),
    ).evaluate().length,
    inCard: descendant(
      of: card,
      matching: find.byType(NoteFace),
    ).evaluate().length,
  );
}

/// Each line a screen reader hears that names your talk with the agent.
Set<String> talkNamesHeard(WidgetTester tester) => {
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    for (final line in node.label.split('\n'))
      if (line.contains('talk') || line.contains('You and')) line,
};

/// How far each of your talk's head's two looks shows in [card], open and
/// folded, from 0 to 1; 0 for one that isn't there.
({double open, double folded}) talkLooksIn(WidgetTester tester, Finder card) {
  double shown(String name) {
    final its = descendant(of: card, matching: find.text(name));
    return its.evaluate().isEmpty ? 0 : opacityOf(tester, its);
  }

  return (open: shown(talkHead), folded: shown(talkFolded));
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your question to its agent there, answered,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend(thread: talkOnTheirs));

      Future<void> open(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          clock: drawingClock(DateTime(2026, 11, 23, 15)),
        );
        await openReviewOnFile(tester, 'picker.dart');
      }

      testWidgets(
        'when picker.dart is opened, '
        "then your talk's head says Your talk and Here only, and the agent's face stands on its answer alone (L770).",
        (tester) async {
          await open(tester);

          expect(talkHeadIn(tester, talkCard), (
            says: 'Your talk | Here only',
            faces: 0,
            inCard: 1,
          ));
        },
      );

      testWidgets(
        "when your talk's head is clicked, "
        "then it's one line with the agent's face, You and Design pages, its two notes and when the last came (L770).",
        (tester) async {
          await open(tester);

          await tester.tap(
            descendant(of: talkCard, matching: find.text(talkHead)),
          );
          await letPageSettle(tester);

          expect(talkHeadIn(tester, talkCard), (
            says: 'You and Design pages | 2 notes · 11:02',
            faces: 1,
            inCard: 1,
          ));
        },
      );

      testWidgets("when your talk's head is clicked, and its line then, "
          'then it says Your talk and Here only again, with no face (L770).', (
        tester,
      ) async {
        await open(tester);

        await tester.tap(
          descendant(of: talkCard, matching: find.text(talkHead)),
        );
        await letPageSettle(tester);
        await tester.tap(
          descendant(of: talkCard, matching: find.text(talkFolded)),
        );
        await letPageSettle(tester);

        expect(talkHeadIn(tester, talkCard), (
          says: 'Your talk | Here only',
          faces: 0,
          inCard: 1,
        ));
      });

      testWidgets(
        "when your talk's head is clicked, "
        "then midway its name gives way to its line's, which stands alone by motion.md's limit (L770).",
        (tester) async {
          await open(tester);

          await tester.tap(
            descendant(of: talkCard, matching: find.text(talkHead)),
          );
          await tester.pump();
          await tester.pump(midMotion);
          final midway = talkLooksIn(tester, talkCard);
          await tester.pump(motionLimit - midMotion);
          await tester.pump();
          final byLimit = talkLooksIn(tester, talkCard);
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
        'when picker.dart is opened and a screen reader goes through it, '
        'then it hears Your talk with Design pages, here only (L770).',
        (tester) async {
          await open(tester);

          final heard = talkNamesHeard(tester);

          expect(heard, {talkHeard});
        },
      );

      testWidgets(
        "when your talk's head is clicked and a screen reader goes through it, "
        'then it hears Your talk with Design pages, here only (L770).',
        (tester) async {
          await open(tester);

          await tester.tap(
            descendant(of: talkCard, matching: find.text(talkHead)),
          );
          await letPageSettle(tester);
          final heard = talkNamesHeard(tester);

          expect(heard, {talkHeard});
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and Design pages' own note on the picker's lines 42 to 43 with the comment it drafted for GitHub there, "
    'when picker.dart is opened, '
    "then your talk's head, right over the agent's words, says Your talk and Here only, and its face stands on them alone (L770).",
    (tester) async {
      await startWithReview(tester, agentNoted(drafted: true));
      await openReviewOnFile(tester, 'picker.dart');

      expect(talkHeadIn(tester, talkCard), (
        says: 'Your talk | Here only',
        faces: 0,
        inCard: 1,
      ));
    },
  );

  testWidgets(
    "Given reduced motion, PR #212's review given the window, and your talk in tvaldez's thread on GitHub open under GitHub's card, "
    "when its head is clicked, "
    "then its line stands alone in one frame (L770).",
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, PullReview.backend(thread: talkOnTheirs));
      await openReviewOnFile(tester, 'picker.dart');

      await tester.tap(inTalkCard(find.text(talkHead)));
      await tester.pump();
      final first = talkLooksIn(tester, talkCard);
      await letPageSettle(tester);

      expect(first, (open: 0.0, folded: 1.0));
    },
  );
}
