import 'package:flutter/widgets.dart' show EditableText, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show KindEdge;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, CardFoot, PreviewToggle;
import 'package:ruddr_flutter/src/shell/review_code.dart' show LinePaint;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../shell/review_notes_test.dart' show line44;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart';
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;

// A note's card on the phone (A362; review.md, *Round 6*'s *A note's
// card*): the thread's sheet holds the same box as the desktop's card, its
// head with Preview and Note and Comment, no words under it, and a new
// note on lines its card's head and buttons. The desktop's are in
// test/shell/review_note_card_test.dart.

/// What [finder] finds in the new note on the sheet.
Finder inSheetNote(Finder finder) => find.descendant(
  of: inReviewSheet(find.bySemanticsLabel(RegExp('^A new note'))),
  matching: finder,
);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then Preview stands on the sheet's head, with no Note and Comment, and nothing says Here only (thread-apart/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          expect(
            (
              preview: inSheetThread(
                find.bySemanticsLabel(PreviewToggle.label),
              ).evaluate().length,
              tabs: inSheetThread(find.byType(BoxSwitch)).evaluate().length,
              under: inSheetThread(
                find.textContaining('Here only'),
              ).evaluate().length,
            ),
            (preview: 1, tabs: 0, under: 0),
          );
        },
      );
    },
  );

  group("Given PR #212's review open on the phone,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PullReview.backend(
        github: PullReview.githubOf(threads: const []),
      ),
    );

    testWidgets(
      'when picker.dart is opened and its line 44 long-pressed, '
      "then the new note on the sheet holds Note and Comment on its head, and Cancel and Add note in its foot.",
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');

        await tester.longPress(phoneText(line44.trimLeft()));
        await letPageSettle(tester);

        expect(
          (
            note: inSheetNote(find.text(BoxSwitch.noteLabel)).evaluate().length,
            comment: inSheetNote(
              find.text(BoxSwitch.commentLabel),
            ).evaluate().length,
            cancel: inSheetNote(find.text('Cancel')).evaluate().length,
            add: inSheetNote(find.text('Add note')).evaluate().length,
          ),
          (note: 1, comment: 1, cancel: 1, add: 1),
        );
      },
    );

    testWidgets(
      'when picker.dart is opened, its line 44 long-pressed and Comment tapped on the new note\'s head, '
      'then Cancel, Add single comment and Start a review stand whole within the sheet, on as many rows as they need.',
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        await tester.longPress(phoneText(line44.trimLeft()));
        await letPageSettle(tester);

        await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
        await letPageSettle(tester);

        final sheet = tester.getRect(reviewSheet);
        expect(
          [
            for (final label in [
              'Cancel',
              'Add single comment',
              CardFoot.startLabel,
            ])
              sheet.contains(
                tester.getRect(inSheetNote(find.text(label))).centerRight -
                    const Offset(1, 0),
              ),
          ],
          [true, true, true],
        );
      },
    );

    testWidgets(
      'when picker.dart is opened, its line 44 long-pressed and Comment tapped on the new note\'s head, '
      "then the new note's left side and line 44's gutter stand in GitHub's blue.",
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        await tester.longPress(phoneText(line44.trimLeft()));
        await letPageSettle(tester);

        await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
        await letPageSettle(tester);

        final palette = Palette.of(tester.element(reviewSheet));
        expect(
          [
            tester.widget<KindEdge>(inSheetNote(find.byType(KindEdge))).edge,
            tester
                .widget<LinePaint>(
                  find.descendant(
                    of: phoneLine(line44.trimLeft()),
                    matching: find.byType(LinePaint),
                  ),
                )
                .edge
                ?.right
                .color,
          ],
          [palette.github, palette.github],
        );
      },
    );

    testWidgets(
      'when picker.dart is opened, its line 44 long-pressed, Comment tapped, "Keep it once." written and Start a review tapped, '
      'then one comment on line 44 goes into your review, for Post review.',
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        await tester.longPress(phoneText(line44.trimLeft()));
        await letPageSettle(tester);
        await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
        await letPageSettle(tester);
        await tester.enterText(
          inSheetNote(find.byType(EditableText)),
          'Keep it once.',
        );
        await tester.pump();

        await tester.tap(inSheetNote(find.text(CardFoot.startLabel)));
        await letPageSettle(tester);

        expect(
          [
            for (final (_, path, _, words, :now) in backend.reviewLineComments)
              (path, words, now),
          ],
          [('${ReviewPage.picker}:44', 'Keep it once.', false)],
        );
      },
    );
  });

  testWidgets(
    "Given PR #212's review open on the phone, and your talk in tvaldez's thread on GitHub on the picker's lines 42 to 43 opened by Ask on the sheet, "
    'when "I will take a look." is written and Add note tapped, '
    'then the note goes, and the keyboard goes down with it, as Send took it down.',
    (tester) async {
      final backend = PullReview.backend();
      await openReviewOnPhone(tester, backend);
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await askDesignPages(tester, sheetGitHubThread);
      await writeIn(
        tester,
        talkCardIn(sheetGitHubThread),
        'I will take a look.',
      );

      await tester.tap(inSheetThread(find.text(CardFoot.addNoteLabel)));
      await letPageSettle(tester);

      expect(
        [
          [for (final (_, entry) in backend.pageNotes) entry.words],
          tester.testTextInput.isVisible,
        ],
        [
          ['I will take a look.'],
          false,
        ],
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, your note on the picker's lines 42 to 43 holding the comment its agent drafted for GitHub,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then the sheet's box says that what you write there is a note for Design pages (L729).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          expect(
            inReviewSheet(find.text('Write a note for Design pages')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when "Say why, too." is written in its box on the sheet, '
          "then the box's button says Add note (L729).", (tester) async {
        await openReviewOnPhone(tester, backend);
        await openSheetOn(tester, 'Lines 42–43  picker.dart');

        await tester.enterText(
          inReviewSheet(find.byType(EditableText)),
          'Say why, too.',
        );
        await letFootOpen(tester);

        expect(
          tester.widget<Button>(lastInFoot(reviewSheet)).label,
          'Add note',
        );
      });
    },
  );
}
