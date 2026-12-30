import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show CardFoot;

import '../support/draft_first.dart';
import '../support/motion.dart' show eachFrame, motionLimit;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show raiseKeyboard;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_comment_test.dart' show openSheetOn;

// A thread whose agent drafted a comment for GitHub stands in the phone's sheet in
// the one order the desktop's cards have (L736; thread-apart/p1 A): GitHub's card
// with the draft, then your talk's, here only, its box over the keyboard.

/// Opens the note in its sheet, in the review on [backend].
Future<void> open(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await openSheetOn(tester, 'Lines 42–43  picker.dart');
}

/// Writes [words] in the sheet's box, the keyboard up.
Future<void> write(WidgetTester tester, String words) async {
  await tester.tap(inReviewSheet(find.byType(EditableText)));
  await raiseKeyboard(tester, 300);
  await letPageSettle(tester);
  await tester.enterText(inReviewSheet(find.byType(EditableText)), words);
  await letFootOpen(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, Design pages' own note on the picker's lines 42 to 43 and the comment it drafted there,",
    () {
      late FakeBackend backend;

      setUp(() => backend = agentNoted(drafted: true));

      testWidgets(
        'when the note is opened in its sheet, '
        "then the draft stands first, in GitHub's card, then your talk's head, saying it's here only, its words and its box (thread-apart/p1 A).",
        (tester) async {
          await open(tester, backend);

          expect(
            downIn(tester, reviewSheet, const [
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
        'when "Can this even happen?" is written in its box, the keyboard up, and Add note tapped, '
        "then it stands under the agent's words, right over the box (L736).",
        (tester) async {
          await open(tester, backend);
          await write(tester, 'Can this even happen?');

          await tester.tap(inReviewSheet(find.text(CardFoot.addNoteLabel)));
          await letPageSettle(tester);

          expect(
            downIn(tester, reviewSheet, const [
              boxHint,
              'Can this even happen?',
              agentWords,
            ]),
            [agentWords, 'Can this even happen?', boxHint],
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, Design pages' own note on the picker's lines 42 to 43 in its sheet, and \"Say why, too.\" written in its box, the keyboard up, "
    'when the agent drafts your comment there, '
    'then the box and its words stand where they stood (L736).',
    (tester) async {
      final backend = agentNoted(drafted: false);
      await open(tester, backend);
      await write(tester, 'Say why, too.');
      final box = inReviewSheet(find.byType(EditableText));
      final stood = tester.getRect(box);

      backend.draftInPageNote(ReviewPage.id, 'n1', draftWords);
      // A screen's frame at a time: the sheet follows what opens in it from
      // each to the next, its foot staying on the keyboard.
      await eachFrame(tester, motionLimit, () => null);
      await letPageSettle(tester);

      expect(tester.getRect(box), rectMoreOrLessEquals(stood));
      expect(tester.widget<EditableText>(box).controller.text, 'Say why, too.');
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, Design pages' own note on the picker's lines 42 to 43 in its sheet, and \"Say why, too.\" written in its box, the keyboard up, "
    'when the agent drafts a comment there longer than the sheet holds, '
    'then the box stands where it stood (L736).',
    (tester) async {
      final backend = agentNoted(drafted: false);
      await open(tester, backend);
      await write(tester, 'Say why, too.');
      final box = inReviewSheet(find.byType(EditableText));
      final stood = tester.getRect(box);

      backend.draftInPageNote(
        ReviewPage.id,
        'n1',
        [for (var line = 1; line <= 40; line++) 'Line $line of it.'].join('\n'),
      );
      await eachFrame(tester, motionLimit, () => null);
      await letPageSettle(tester);

      expect(tester.getRect(box), rectMoreOrLessEquals(stood));
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and Design pages' own note on the picker's lines 42 to 43 with no draft, "
    'when the note is opened in its sheet, '
    "then its words stand over the box, and nothing says they're here only (L736).",
    (tester) async {
      await open(tester, agentNoted(drafted: false));

      expect(
        downIn(tester, reviewSheet, const [boxHint, hereOnly, agentWords]),
        [agentWords, boxHint],
      );
    },
  );
}
