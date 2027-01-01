import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkFind;

import '../support/answered.dart' show chipsOf;
import '../support/card_comes.dart' show openDesignPages;
import '../support/focus.dart' show cardLines, restOnRow;
import '../support/github_titles.dart' show runsDrawn;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_named.dart';
import 'project_code_test.dart' show workListed;

// A review says which it is wherever it stands beside others (L752): two PRs
// of two repositories, of one branch name and one title, read apart by their
// repository and number, in the chat, on its Code's rows, on the card of what
// waits on you, on the line of a close, over the box and on the review's own bar.

/// The texts of the open page's bar.
Finder _onBar(String words) =>
    find.descendant(of: find.byType(PageBar), matching: find.text(words));

/// What each row of the chat's Code says of its review under its title.
List<String> _saidInCode(WidgetTester tester) => [
  for (final row in workListed(tester))
    if (row.split(' / ') case [_, final said, ...]) said,
];

/// The line of [row]'s close, as its PR's merge at [url] tells it.
PageLine _mergedLine(AgentPage row, String url) => PageLine(
  id: 'page:${row.id.value}:close',
  at: DateTime(2026, 11, 6, 14),
  page: row.id,
  entry: PageEntry(
    kind: PageEntryKind.close,
    at: DateTime(2026, 11, 6, 14),
    words: 'merged',
    url: url,
  ),
);

void main() {
  group(
    'Given Design pages holding the reviews of harbor#481 and harbor_docs#73, both of the branch docs/safari-wasm and titled "docs: `wasm` in Safari",',
    () {
      late FakeBackend backend;

      setUp(() => backend = TwinReviews.both());

      testWidgets(
        'when Design pages shows, '
        'then each card begins with its repository and number, before its head and commits, over its title.',
        (tester) async {
          await openDesignPages(tester, backend);

          expect(reviewCardsRead(tester), [
            ('harbor#481 · 74271bd · 1 commit', 'docs: wasm in Safari'),
            ('harbor_docs#73 · d97c006 · 1 commit', 'docs: wasm in Safari'),
          ]);
        },
      );

      testWidgets('when Design pages shows, '
          "then each card's title draws wasm as code, as GitHub does.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        expect(runsDrawn(tester, find.text('docs: wasm in Safari').first), [
          ('docs: ', code: false),
          ('wasm', code: true),
          (' in Safari', code: false),
        ]);
      });

      testWidgets(
        'when its Code is opened, '
        'then the row of each names it by its repository and number, before its size.',
        (tester) async {
          await openDesignPages(tester, backend);

          await goThrough(tester, PanelKind.code);

          expect(
            _saidInCode(tester),
            unorderedEquals([
              'harbor#481 · 1 file +12 −3',
              'harbor_docs#73 · 1 file +12 −3',
            ]),
          );
        },
      );

      testWidgets('when its Code is opened and Find looks for docs#73, '
          "then harbor_docs#73's row alone stays.", (tester) async {
        await openDesignPages(tester, backend);
        await goThrough(tester, PanelKind.code);

        await tester.enterText(
          find.descendant(
            of: find.byType(WorkFind),
            matching: find.byType(EditableText),
          ),
          'docs#73',
        );
        await letPageSettle(tester);

        expect(_saidInCode(tester), ['harbor_docs#73 · 1 file +12 −3']);
      });

      testWidgets("when harbor_docs#73's review opens given the window, "
          'then its bar says harbor_docs#73 before its head and commits.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await openPageExpanded(tester, id: TwinReviews.docs);

        expect(_onBar('harbor_docs#73 · d97c006 · 1 commit'), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given Design pages' reviews of harbor#481 and harbor_docs#73, titled alike, each waiting on you for its agent's answer, "
    "when the mouse rests on Design pages' row, "
    'then the card beside it names each by its repository and number.',
    (tester) async {
      await openDesignPages(
        tester,
        TwinReviews.backend({
          TwinReviews.rowOf(
            TwinReviews.harbor,
            topic: 'pr-harbor-481',
            repository: 'harbor',
            pull: 481,
            waits: true,
          ): TwinReviews.harborReview,
          TwinReviews.rowOf(
            TwinReviews.docs,
            topic: 'pr-harbor-docs-73',
            repository: 'harbor_docs',
            pull: 73,
            waits: true,
          ): TwinReviews.docsReview,
        }),
      );

      await restOnRow(tester, 'Design pages');

      expect(
        [
          for (final line in cardLines(tester))
            if (line.startsWith('Review')) line,
        ],
        unorderedEquals([
          'Review · harbor#481 · docs: wasm in Safari',
          'Review · harbor_docs#73 · docs: wasm in Safari',
        ]),
      );
    },
  );

  testWidgets(
    'Given Design pages with the lines of both reviews closing, as harbor#481 and harbor_docs#73 merged, '
    'when Design pages shows, '
    'then each line names the one that merged by its repository and number.',
    (tester) async {
      await openDesignPages(
        tester,
        TwinReviews.both(
          lines: [
            _mergedLine(TwinReviews.harborRow, TwinReviews.harborReview.url!),
            AgentMessage(
              id: 'm1',
              at: DateTime(2026, 11, 6, 14, 1),
              text: 'The docs went in after it.',
            ),
            _mergedLine(TwinReviews.docsRow, TwinReviews.docsReview.url!),
          ],
        ),
      );

      expect(
        (
          harbor: find
              .text('harbor#481 merged: its review closed')
              .evaluate()
              .length,
          docs: find
              .text('harbor_docs#73 merged: its review closed')
              .evaluate()
              .length,
        ),
        (harbor: 1, docs: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' review of harbor_docs#73, with your note on the review itself, "
    'when its agent answers it, '
    'then the bar over its box names harbor_docs#73.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: TwinReviews.rowOf(
          ReviewPage.id,
          topic: 'pr-harbor-docs-73',
          repository: 'harbor_docs',
          pull: 73,
        ).copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([ReviewPage.itselfNote]),
      );
      await openDesignPages(tester, backend);

      backend.replyInPageNote(
        ReviewPage.id,
        ReviewPage.itselfNote.id!,
        ReviewPage.itselfReply.words!,
      );
      await letPageSettle(tester);

      expect(chipsOf(tester), ['harbor_docs#73']);
    },
  );

  testWidgets(
    "Given Design pages' review of harbor_docs's branch docs/safari-wasm, which has no pull request, "
    'when Design pages shows, '
    'then its card begins with harbor_docs alone, over its branch against main.',
    (tester) async {
      await openDesignPages(
        tester,
        TwinReviews.backend({
          TwinReviews.rowOf(
            TwinReviews.docs,
            topic: 'review-docs-safari-wasm',
            repository: 'harbor_docs',
            pull: null,
            title: TwinReviews.branch,
          ): TwinReviews.reviewOf(
            TwinReviews.docs,
            head: TwinReviews.docsHead,
            url: null,
            title: null,
          ),
        }),
      );

      expect(reviewCardsRead(tester), [
        ('harbor_docs · d97c006 · 1 commit', 'docs/safari-wasm against main'),
      ]);
    },
  );

  testWidgets(
    "Given Design pages' review of a pull request from a server that says neither its repository nor its number, "
    'when Design pages shows, '
    'then its card says its head and commits alone, over its title.',
    (tester) async {
      await openDesignPages(
        tester,
        TwinReviews.backend({
          TwinReviews.rowOf(
            TwinReviews.docs,
            topic: 'pr-harbor-docs-73',
            repository: null,
            pull: null,
          ): TwinReviews.docsReview,
        }),
      );

      expect(reviewCardsRead(tester), [
        ('d97c006 · 1 commit', 'docs: wasm in Safari'),
      ]);
    },
  );

  testWidgets(
    "Given Design pages' review of its team's work, with one unit in flight, "
    'when Design pages shows, '
    'then its card says its units and files alone, over its title.',
    (tester) async {
      await openDesignPages(
        tester,
        TwinReviews.backend({
          TwinReviews.rowOf(
            TwinReviews.docs,
            topic: 'team-design-pages',
            repository: null,
            pull: null,
            title: "The team's work",
          ): Review(
            page: TwinReviews.docs,
            source: ReviewSource.team,
            title: "The team's work",
            branch: 'main',
            baseBranch: 'main',
            base: TwinReviews.harborHead,
            head: TwinReviews.docsHead,
            units: const [
              ReviewUnit(
                key: 'A110',
                name: 'A110',
                title: 'A card opens around your pointer',
                member: 'implementer',
                status: UnitStatus.working,
                round: 1,
              ),
            ],
            state: ReviewState(head: TwinReviews.docsHead),
          ),
        }),
      );

      expect(reviewCardsRead(tester), [
        ('1 unit in flight · 0 files', "The team's work"),
      ]);
    },
  );
}
