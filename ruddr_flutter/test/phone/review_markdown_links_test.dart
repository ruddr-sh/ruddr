import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/chat_menu.dart' show inMenuToast;
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/selection.dart' show longPressAt;
import '../support/semantics.dart';
import 'review_note_card_test.dart' show inSheetNote;

// The links of a Markdown file's page in a review on the phone (A706; review.md,
// *A Markdown file reads as its page*). What's the same on both devices is in
// test/shell/review_markdown_links_test.dart.

const _address = './restore.md#before-you-start';

void main() {
  readsSemantics();

  group(
    "Given kestrel's review open on the phone at docs/backups.md, which links docs/restore.md's heading Before you start, far down that file, which the review changes too,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(
          (
            path: BackupsPage.path,
            from: null,
            was: '# Backups\n',
            now: '# Backups\n\nRead [the guide]($_address) first.\n',
          ),
          others: [
            (
              path: 'docs/restore.md',
              from: null,
              was: null,
              now: '${copiesText(40)}\n## Before you start\n',
            ),
          ],
        ),
      );

      testWidgets('when the link is tapped, '
          'then the code stands at that heading.', (tester) async {
        backend.reviewLinksGiven[(BackupsPage.path, _address)] = (
          path: 'docs/restore.md',
          heading: 'before-you-start',
          text: '${copiesText(40)}\n## Before you start\n',
        );
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'backups.md');

        await tapOnPage(tester, 'the guide');
        await letPageSettle(tester);

        expect(
          pageBlock('Before you start').hitTestable().evaluate().length,
          1,
        );
      });

      testWidgets(
        'when the repository has no such file any more and the link is tapped, '
        "then the toast says restore.md isn't in this repository.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          await tapOnPage(tester, 'the guide');

          expect(
            inMenuToast(
              find.text("restore.md isn't in this repository"),
            ).evaluate().length,
            1,
          );
        },
      );

      testWidgets(
        'when the link is held until a note begins, and let go, '
        'then a new note on its line opens on the sheet, nothing asked of the link.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'backups.md');

          final finger = await longPressAt(
            tester,
            tester.getCenter(pageBlock('Read the guide first.')),
          );
          await finger.up();
          await letPageSettle(tester);

          expect(
            (
              note: inSheetNote(
                find.text('On “backups.md 3”'),
              ).evaluate().length,
              asked: backend.reviewLinksAsked.join('\n'),
            ),
            (note: 1, asked: ''),
          );
        },
      );
    },
  );
}
