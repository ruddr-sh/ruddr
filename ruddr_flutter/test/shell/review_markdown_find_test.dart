import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/go_to.dart';
import '../support/keys.dart' show pressKey;
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// Find in a review looks in what a Markdown file's page draws, and goes to its
// block (A706; review.md, *A Markdown file reads as its page*). The phone's is in
// test/phone/review_markdown_find_test.dart.

/// A paragraph on two lines of its file, a bold word and a link in it.
const _paragraph = (
  path: BackupsPage.path,
  from: null,
  was: '# Backups\n',
  now:
      '# Backups\n\n**Kestrel** keeps a copy\nevery hour on [its machine](./machine.md).\n',
);

void main() {
  readsSemantics();

  group(
    "Given kestrel's review given the window, docs/backups.md with a paragraph on its lines 3 and 4, a bold word and a link to machine.md in it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview(_paragraph, folder: ReviewPage.folder),
      );

      testWidgets(
        'when Ctrl K is pressed and #kestrel keeps a copy every hour typed, '
        'then the paragraph is listed once, on its first line, as its page reads.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, '#kestrel keeps a copy every hour');

          expect(goToShown(tester), [
            'IN FILES',
            '> [Kestrel keeps a copy every hour] on its machine. | backups.md · 3',
          ]);
        },
      );

      testWidgets(
        "when Ctrl K is pressed and #machine.md typed, which the link's address alone holds, "
        'then nothing is listed.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, '#machine.md');

          expect(goToShown(tester), isEmpty);
        },
      );

      testWidgets(
        'when Markdown is picked in its head, Ctrl K pressed and #machine.md typed, '
        'then its line 4 is listed as written.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(readsAsTab('Markdown'));
          await letPageSettle(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, '#machine.md');

          expect(goToShown(tester), [
            'IN FILES',
            '> every hour on [its machine](./[machine.md]). | backups.md · 4',
          ]);
        },
      );

      testWidgets(
        "when the server can't give the file's text, Ctrl K is pressed and #keeps typed, "
        'then its line 3 is listed as written.',
        (tester) async {
          backend.reviewTextsFail = true;
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, '#keeps');

          expect(goToShown(tester), [
            'IN FILES',
            '> **Kestrel** [keeps] a copy | backups.md · 3',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's review given the window, docs/backups.md with a sentence that ends in a link, its period past the link's address, "
    "when Ctrl K is pressed and the link's word typed after #, its period with it, "
    'then the sentence is listed as its page reads.',
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n',
          now: '# Backups\n\nSee its [manual](./guide.md).\n',
        ), folder: ReviewPage.folder),
        size: wideWindow,
      );
      await openReviewExpanded(tester);

      await pressCtrlK(tester);
      await typeInGoTo(tester, '#manual.');

      expect(goToShown(tester), [
        'IN FILES',
        '> See its [manual.] | backups.md · 3',
      ]);
    },
  );

  group(
    "Given kestrel's review given the window, docs/backups.md with one of GitHub's warnings on its lines 3 and 4,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownReview((
          path: BackupsPage.path,
          from: null,
          was: '# Backups\n',
          now:
              '# Backups\n\n> [!WARNING]\n> Restart the service first.\n\nAsk us.\n',
        ), folder: ReviewPage.folder),
      );

      testWidgets('when Ctrl K is pressed and #warning typed, '
          'then the warning is listed by its name, its words after it.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await pressCtrlK(tester);
        await typeInGoTo(tester, '#warning');

        expect(goToShown(tester), [
          'IN FILES',
          '> [Warning] Restart the service first. | backups.md · 4',
        ]);
      });

      testWidgets('when Ctrl K is pressed, #warning typed and Enter pressed, '
          'then the page stands at the warning.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await pressCtrlK(tester);
        await typeInGoTo(tester, '#warning');

        await pressKey(tester, LogicalKeyboardKey.enter);
        await letPageSettle(tester);

        expect(
          (
            goTo: goTo.evaluate().length,
            inSight: pageBlock(
              'Restart the service first.',
            ).hitTestable().evaluate().length,
          ),
          (goTo: 0, inSight: 1),
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's review given the window, the second of 60 paragraphs of docs/backups.md changed, those far from it folded, "
    'when Ctrl K is pressed, #copy 45 stays typed and Enter pressed, '
    "then the page stands at the 45th, unfolded.",
    (tester) async {
      await startWithReview(
        tester,
        markdownReview((
          path: BackupsPage.path,
          from: null,
          was: copiesText(60, stayed: {2}),
          now: copiesText(60),
        ), folder: ReviewPage.folder),
        size: wideWindow,
      );
      await openReviewExpanded(tester);
      await pressCtrlK(tester);
      await typeInGoTo(tester, '#copy 45 stays');

      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);
      // Its fold opens, then the code goes to it.
      await letPageSettle(tester);

      expect(pageBlock(copyStays(45)).hitTestable().evaluate().length, 1);
    },
  );
}
