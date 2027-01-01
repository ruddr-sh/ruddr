import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show CardFoot, PendingReply, ReviewThreadCards;

import '../support/draft_first.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// In a thread whose agent drafted a comment for GitHub, the draft stands first,
// in GitHub's card, then your talk with the agent in its own, here only, its box
// at its foot (L736; thread-apart/p1 A; page 154). What stays where it stands as
// a draft
// comes or goes is in code_stays_test.dart, and the phone's in
// test/phone/draft_first_test.dart.

Finder get card => noteCardOf('n1');
Finder inCard(Finder finder) => find.descendant(of: card, matching: finder);

/// The thread's cards, one or both.
Finder get cards => inReviewCode(find.byType(ReviewThreadCards));

/// Opens the picker in the review on [backend], given the window.
Future<void> open(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewOnFile(tester, 'picker.dart');
}

/// Writes [words] in the card's box and clicks Add note.
Future<void> addNote(WidgetTester tester, String words) async {
  await tester.enterText(inCard(find.byType(EditableText)), words);
  await letFootOpen(tester);
  await tester.tap(inCard(find.text(CardFoot.addNoteLabel)));
  await letPageSettle(tester);
}

/// Clicks Delete on the draft.
Future<void> deleteDraft(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.descendant(of: cards, matching: find.byType(PendingReply)),
      matching: find.bySemanticsLabel('Delete'),
    ),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, Design pages' own note on the picker's lines 42 to 43 and the comment it drafted there,",
    () {
      late FakeBackend backend;

      setUp(() => backend = agentNoted(drafted: true));

      testWidgets(
        'when picker.dart is opened, '
        "then the draft stands first, in GitHub's card, then your talk's head, saying it's here only, its words and its box (thread-apart/p1 A).",
        (tester) async {
          await open(tester, backend);

          expect(
            downIn(tester, cards, const [
              boxHint,
              agentWords,
              talkHead,
              draftWords,
              draftHead,
            ]),
            [draftHead, draftWords, talkHead, agentWords, boxHint],
          );
        },
      );

      testWidgets(
        'when "Can this even happen?" is written in its box and Add note clicked, '
        "then it stands under the agent's words, right over the box (L736).",
        (tester) async {
          await open(tester, backend);

          await addNote(tester, 'Can this even happen?');

          expect(
            downIn(tester, cards, const [
              boxHint,
              'Can this even happen?',
              agentWords,
              draftWords,
            ]),
            [draftWords, agentWords, 'Can this even happen?', boxHint],
          );
        },
      );

      testWidgets(
        'when picker.dart is opened and a screen reader goes through the note, '
        'then it reads the draft, then what says the rest is here only, the words and the box (L736).',
        (tester) async {
          await open(tester, backend);

          final read = tester.semantics
              .simulatedAccessibilityTraversal()
              .map((node) => '${node.label} ${node.hint}')
              .join('\n');
          final at = [
            for (final words in [draftWords, talkHeard, agentWords, boxHint])
              read.indexOf(words),
          ];

          expect(
            (found: at.every((each) => each >= 0), order: at.toString()),
            (found: true, order: ([...at]..sort()).toString()),
          );
        },
      );

      testWidgets(
        "when the draft's Delete is clicked, "
        "then the agent's words and the box are left, and nothing says they're here only (L736).",
        (tester) async {
          await open(tester, backend);

          await deleteDraft(tester);

          expect(
            downIn(tester, cards, const [
              draftWords,
              hereOnly,
              agentWords,
              boxHint,
            ]),
            [agentWords, boxHint],
          );
        },
      );

      testWidgets(
        "when the draft's Delete is clicked and a draft comes again, "
        'then the draft stands first again, and what says the rest is here only under it (L736).',
        (tester) async {
          await open(tester, backend);

          await deleteDraft(tester);
          backend.draftInPageNote(ReviewPage.id, 'n1', draftWords);
          await letPageSettle(tester);

          expect(
            downIn(tester, cards, const [
              boxHint,
              agentWords,
              hereOnly,
              draftWords,
            ]),
            [draftWords, hereOnly, agentWords, boxHint],
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and Design pages' own note on the picker's lines 42 to 43 with no draft, "
    'when picker.dart is opened, '
    "then its words stand over the box, and nothing says they're here only (L736).",
    (tester) async {
      await open(tester, agentNoted(drafted: false));

      expect(downIn(tester, cards, const [boxHint, hereOnly, agentWords]), [
        agentWords,
        boxHint,
      ]);
    },
  );
}
