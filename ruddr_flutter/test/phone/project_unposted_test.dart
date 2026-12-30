import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/project_issues.dart' show IssuesBarFind;
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart' show startOnIssuesPhone;
import '../support/post_cards.dart' show commentOn, isPicked, postLine;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show postSheet;
import '../support/review_fixtures.dart';
import '../support/reviews.dart' show inReviewSheet;
import '../support/semantics.dart';
import '../support/unposted.dart';

// What you haven't posted on GitHub, under Unposted in a project's PRs and
// Issues on the phone (A398, A473; github.md, *What you haven't posted*; design page 122):
// the desktop's tab and rows, in lines, a long press holding what a hover
// does there.

/// Whether any of the tabs' words is cut short.
bool tabsCut(WidgetTester tester) => tester
    .renderObjectList<RenderParagraph>(
      find.descendant(of: viewTabs, matching: find.byType(RichText)),
    )
    .any((words) => words.didExceedMaxLines);

/// Presses [number]'s row until its menu's sheet stands.
Future<void> pressUnpostedLong(WidgetTester tester, int number) async {
  await tester.longPress(unpostedRow(number));
  await waitOutMotion(tester);
}

/// The items of the menu in its sheet, by their words.
List<String> menuRead(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(of: rowMenu, matching: find.byType(MenuItem)),
  ))
    item.label,
];

void main() {
  readsSemantics();

  group(
    "Given your reviews of three of harbor's PRs wait for Post, on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborUnposted.backend(waits: HarborUnposted.reviews),
      );

      testWidgets(
        'when Unposted is tapped, '
        "then #5007's row says what the desktop's says, its newest words among it.",
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await chooseTab(tester, 'Unposted');

          expect(unpostedRead(tester, 5007), [
            'test: Berths no longer open as their tests are declared',
            '3 h',
            '#5007 · nielsen',
            '6 comments, 2 replies, a summary',
            '“The declare phase still opens the pool, so a file that holds none of these pays for it too.”',
          ]);
        },
      );

      testWidgets('when its PRs show on a screen 360 wide, '
          'then its three tabs stand inside it, none of their words cut.', (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend, size: const Size(360, 740));

        final tabs = tester.getRect(viewTabs);

        expect(
          (
            read: viewTabsRead(tester).join(', '),
            inside: tabs.left >= 0 && tabs.right <= 360,
            cut: tabsCut(tester),
          ),
          (
            read: 'Collaborators 27, Community 48, Unposted 3',
            inside: true,
            cut: false,
          ),
        );
      });

      testWidgets("when #5007's row is pressed long, "
          'then its sheet holds Post review… and Delete.', (tester) async {
        await startOnHarborPhone(tester, backend);
        await chooseTab(tester, 'Unposted');

        await pressUnpostedLong(tester, 5007);

        expect(menuRead(tester), ['Post review…', 'Delete']);
      });

      testWidgets("when #5603's row, whose PR merged, is pressed long, "
          'then its sheet holds Delete alone.', (tester) async {
        await startOnHarborPhone(tester, backend);
        await chooseTab(tester, 'Unposted');

        await pressUnpostedLong(tester, 5603);

        expect(menuRead(tester), ['Delete']);
      });
    },
  );

  group("Given a comment of yours on #5602's lines under Unposted, on the phone,", () {
    late FakeBackend backend;

    setUp(() async {
      backend = HarborUnposted.backend();
      backend.reviewPostSheets[HarborAsk.page] = PullReview.sheetOf(
        comments: const [PullReview.firstComment],
        replies: const [],
        summary: null,
      );
      await backend.commentOnLines(
        HarborAsk.page,
        ReviewPage.note.path!,
        ReviewPage.second,
        'Return before keeping it.',
      );
    });

    testWidgets('when its row is tapped, '
        'then its review opens on its screen.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await chooseTab(tester, 'Unposted');

      await tester.tap(unpostedRow(5602));
      await waitOutMotion(tester);

      expect(pullReview, findsOneWidget);
    });

    testWidgets('when Post review… is tapped in its long press, '
        "then Post's sheet opens in the menu's place.", (tester) async {
      await startOnHarborPhone(tester, backend);
      await chooseTab(tester, 'Unposted');
      await pressUnpostedLong(tester, 5602);

      await tapInRowMenu(tester, 'Post review…');

      expect(find.byType(PostReviewSheet), findsOneWidget);
    });

    testWidgets(
      "when Post review… is tapped in its long press, and its comment on Post's sheet, "
      'then the sheet goes, and its review opens with that thread over the code (post-review/p1 A).',
      (tester) async {
        backend.reviewPostSheets[HarborAsk.page] = PullReview.sheetOf(
          comments: [
            commentOn(
              ReviewPage.picker,
              42,
              43,
              'Return before keeping it.',
              note: 'n1',
            ),
          ],
          replies: const [],
          summary: null,
        );
        await startOnHarborPhone(tester, backend);
        await chooseTab(tester, 'Unposted');
        await pressUnpostedLong(tester, 5602);
        await tapInRowMenu(tester, 'Post review…');

        await tester.tap(postLine('Return before keeping it.'));
        await waitOutMotion(tester);

        expect(
          (
            sheets: postSheet.evaluate().length,
            review: pullReview.evaluate().length,
            thread: inReviewSheet(
              find.textContaining(
                'Return before keeping it.',
                findRichText: true,
              ),
            ).evaluate().length,
          ),
          (sheets: 0, review: 1, thread: 1),
        );
      },
    );

    testWidgets(
      "when Post review… is tapped in its long press, its comment on Post's sheet, and you go back from its thread, then from the code, "
      'then the sheet is back over Unposted, its review gone (patches/c2).',
      (tester) async {
        backend.reviewPostSheets[HarborAsk.page] = PullReview.sheetOf(
          comments: [
            commentOn(
              ReviewPage.picker,
              42,
              43,
              'Return before keeping it.',
              note: 'n1',
            ),
          ],
          replies: const [],
          summary: null,
        );
        await startOnHarborPhone(tester, backend);
        await chooseTab(tester, 'Unposted');
        await pressUnpostedLong(tester, 5602);
        await tapInRowMenu(tester, 'Post review…');
        await tester.tap(postLine('Return before keeping it.'));
        await waitOutMotion(tester);

        await tester.binding.handlePopRoute();
        await waitOutMotion(tester);
        await tester.binding.handlePopRoute();
        await waitOutMotion(tester);

        expect(
          (
            lit: isPicked(tester, 'Return before keeping it.'),
            review: pullReview.evaluate().length,
            row: unpostedRow(5602).evaluate().length,
          ),
          (lit: true, review: 0, row: 1),
        );
      },
    );

    testWidgets(
      'when Delete is tapped in its long press, '
      'then the tab goes, the lane shows again, and the toast says Review deleted.',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await chooseTab(tester, 'Unposted');
        await pressUnpostedLong(tester, 5602);

        await tapInRowMenu(tester, 'Delete');

        expect(
          (
            tabs: viewTabsRead(tester).join(', '),
            listed: unpostedList.evaluate().length,
            toast: find.text('Review deleted').evaluate().length,
          ),
          (tabs: 'Collaborators 27, Community 48', listed: 0, toast: 1),
        );
      },
    );
  });

  group(
    "Given your replies to two of harbor's issues wait for Post, on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborUnposted.backend(waits: HarborUnposted.replies),
      );

      testWidgets('when Unposted is tapped among its Issues, '
          "then #5921's row says what the desktop's says (A473).", (
        tester,
      ) async {
        await startOnIssuesPhone(tester, backend);

        await chooseTab(tester, 'Unposted');

        expect(unpostedRead(tester, 5921), [
          'Embedded test berths keep running after dart test exits and hold port 9090',
          '2 d',
          '#5921 · you',
          'Your reply',
          "“It also happens with the analyzer's own runs, once in ten.”",
        ]);
      });

      testWidgets('when its Issues show on a screen 360 wide, '
          'then its four tabs stand inside it (A473).', (tester) async {
        await startOnIssuesPhone(tester, backend, size: const Size(360, 740));

        final tabs = tester.getRect(viewTabs);

        expect(
          (
            last: viewTabsRead(tester).last,
            tabs: viewTabsRead(tester).length,
            inside: tabs.left >= 0 && tabs.right <= 360,
            overflowed: tester.takeException(),
          ),
          (last: 'Unposted 2', tabs: 4, inside: true, overflowed: null),
        );
      });

      testWidgets("when #5921's row is tapped, "
          'then the issue opens on its own screen (A473).', (tester) async {
        await startOnIssuesPhone(tester, backend);
        await chooseTab(tester, 'Unposted');

        await tester.tap(unpostedRow(5921));
        await waitOutMotion(tester);

        expect(phoneStack(tester), ['Home', 'ProjectScreen', 'IssueScreen']);
      });

      testWidgets("when #5921's row is pressed long, "
          'then its sheet holds Post reply… and Delete (A473).', (
        tester,
      ) async {
        await startOnIssuesPhone(tester, backend);
        await chooseTab(tester, 'Unposted');

        await pressUnpostedLong(tester, 5921);

        expect(menuRead(tester), ['Post reply…', 'Delete']);
      });

      testWidgets('when Find holds analyzer under Unposted, '
          'then #5921 stands alone, and Find says it found one (A473).', (
        tester,
      ) async {
        await startOnIssuesPhone(tester, backend);
        await chooseTab(tester, 'Unposted');
        await tester.tap(find.bySemanticsLabel('Find'));
        await waitOutMotion(tester);

        await tester.enterText(
          find.descendant(
            of: find.byType(IssuesBarFind),
            matching: find.byType(EditableText),
          ),
          'analyzer',
        );
        await waitOutMotion(tester);

        expect(
          (
            listed: unpostedListed(tester),
            found: tester.widget<FindField>(find.byType(FindField)).found,
          ).toString(),
          (listed: [5921], found: 1).toString(),
        );
      });
    },
  );
}
