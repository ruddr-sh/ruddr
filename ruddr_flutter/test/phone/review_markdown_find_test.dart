import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_blocks.dart' show ReviewBlockRow;

import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_find.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// Find on a review's list on the phone looks in what a Markdown file's page
// draws, and goes to its block (A706; review.md, *A Markdown file reads as its
// page*). The desktop's is in test/shell/review_markdown_find_test.dart.

/// The blocks of the phone's page that are marked as a line gone to is, by their
/// first lines.
String _marked(WidgetTester tester) => [
  for (final block in tester.widgetList<ReviewBlockRow>(
    inPhoneCode(find.byType(ReviewBlockRow)),
  ))
    if (block.stoodOn) block.row.number,
].join(' ');

void main() {
  readsSemantics();

  testWidgets(
    "Given kestrel's review open on the phone, docs/backups.md with a paragraph on its lines 3 and 4, a bold word in it, "
    'when kestrel keeps a copy every hour is typed in Find, '
    'then the paragraph is listed once, as its page reads.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n',
          now: '# Backups\n\n**Kestrel** keeps a copy\nevery hour.\n',
        ), folder: ReviewPage.folder),
      );

      await typeInReviewFind(tester, 'kestrel keeps a copy every hour');

      expect(foundInReview(tester), [
        'IN FILES',
        '[Kestrel keeps a copy every hour].',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, docs/backups.md with one of GitHub's warnings on its lines 3 and 4, "
    'when warning is typed in Find and the row it lists tapped, '
    'then the warning is the one block marked.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n',
          now:
              '# Backups\n\n> [!WARNING]\n> Restart the service first.\n\nAsk us.\n',
        ), folder: ReviewPage.folder),
      );
      await typeInReviewFind(tester, 'warning');

      await tapFound(tester, 'Warning Restart the service first.');

      expect(_marked(tester), '4');
    },
  );

  testWidgets(
    "Given kestrel's review open on the phone, the second of 60 paragraphs of docs/backups.md changed, those far from it folded, "
    'when copy 45 stays is typed in Find and the 45th tapped, '
    'then the page stands at the 45th, unfolded, the one block marked.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: copiesText(60, stayed: {2}),
          now: copiesText(60),
        ), folder: ReviewPage.folder),
      );
      await typeInReviewFind(tester, 'copy 45 stays');

      // The code comes in the list's place, its fold opens there, then the code
      // goes to it.
      await tapFound(tester, copyStays(45));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        (
          inSight: pageBlock(copyStays(45)).hitTestable().evaluate().length,
          marked: _marked(tester),
        ),
        (inSight: 1, marked: '89'),
      );
    },
  );
}
