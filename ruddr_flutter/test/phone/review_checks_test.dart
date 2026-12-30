import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/review_checks.dart' show CheckLine;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewList;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/fixtures.dart' show MadeUp;
import '../support/keys.dart' show pressKey;
import '../support/links.dart';
import '../support/list_find.dart' show findHasKeys;
import '../support/motion.dart' show midMotion;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_asks.dart'
    show HarborAsk, clickInSheet, inAskSheet, openPullFromRow;
import '../support/pull_checks.dart';
import '../support/pull_requests.dart'
    show rowMenu, startOnHarborPhone, tapInRowMenu;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/pull_reviews.dart' show conversationRow;
import '../support/review_find.dart' show reviewFind;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';

// A PR's checks in its review on the phone (A488; design page 116's
// `#ph-open` and `#ph-checks`): the desktop's row in its list, and the
// desktop's lines on a screen of their own, whose long press holds what the
// desktop's shows on a rest.

/// The bar on show: its title, and what stands under it.
List<String> _barRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(PhoneAppBar), matching: find.byType(Text)),
  ))
    ?text.data,
];

/// ← in the bar on show.
Finder get _back => find.descendant(
  of: find.byType(PhoneAppBar),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Back',
  ),
);

/// Presses the check named [name] until its sheet stands.
Future<void> _pressLong(WidgetTester tester, String name) async {
  await tester.longPress(checkLine(name));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given PR #212's review on the phone, one of its 14 checks failed and one running,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullChecks.backend(PullChecks.drawn));

      testWidgets(
        'when it opens, '
        'then Checks stands under Conversation in its list, reading 1 of 14 failed.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(
            (
              under:
                  tester.getTopLeft(checksRow).dy >=
                  tester.getBottomLeft(conversationRow).dy,
              read: checksRowRead(tester).join(' | '),
            ),
            (under: true, read: '✕ | Checks | 1 of 14 failed'),
          );
        },
      );

      testWidgets(
        'when Checks is tapped, '
        "then they stand on a screen of their own, named Checks over how they stand and the commit they're of.",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openChecks(tester);

          expect(
            (
              bar: _barRead(tester).join(' | '),
              list: find.byType(ReviewList).evaluate().length,
            ),
            (bar: 'Checks | 1 failed, 1 running · c2c2c2c', list: 0),
          );
        },
      );

      testWidgets(
        'when Checks is tapped, and Ctrl+F is pressed on a keyboard attached, '
        "then the review's list stands over them, the cursor in its Find, its own title in the bar (A658, A660).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          final own = _barRead(tester);
          await openChecks(tester);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);

          expect(findHasKeys(tester, reviewFind), isTrue);
          expect(_barRead(tester), own);
        },
      );

      testWidgets(
        'when Checks is tapped, '
        'then what failed stands first over its step, then what runs, and the rest on two lines.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openChecks(tester);

          expect(checksRead(tester), [
            'Failed',
            'App tests · 3 of 4',
            '✕ | 6 min 12 s',
            'failed at Run the tests',
            'Running',
            '◌ | Server tests · 2 of 2 | 4 min so far',
            '11 passed',
            '1 skipped',
          ]);
        },
      );

      testWidgets('when Checks is tapped and the one that ran passes, '
          'then Running goes and 12 passed stands in place of 11.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openChecks(tester);

        backend.tellReview(
          PullChecks.reviewOf(PullChecks.drawn).withChecksMoved(
            ReviewChecksMove(
              head: ReviewPage.second,
              checks: 14,
              failedChecks: 1,
              failingCheck: PullChecks.failedName,
              moved: [PullChecks.ranOut],
            ),
          ),
        );
        await letPageSettle(tester);

        expect(checksRead(tester), [
          'Failed',
          'App tests · 3 of 4',
          '✕ | 6 min 12 s',
          'failed at Run the tests',
          '12 passed',
          '1 skipped',
        ]);
      });

      testWidgets(
        'when Checks is tapped and a new commit comes with none of its checks yet, '
        'then No checks yet stands in their place, under Checks and d3d3d3d.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          backend.tellReview(
            PullReview.atThird().withChecks(
              PullChecks.of(const [], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              bar: _barRead(tester).join(' | '),
              none: inChecks(find.text('No checks yet')).evaluate().length,
              lines: find.byType(CheckLine).evaluate().length,
            ),
            (bar: 'Checks | d3d3d3d', none: 1, lines: 0),
          );
        },
      );

      testWidgets(
        'when Checks is tapped and a new commit comes before its checks are read, '
        'then the ones on show stay, still said to be of c2c2c2c.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          backend.tellReview(PullReview.atThird().withChecks(PullChecks.drawn));
          await letPageSettle(tester);

          expect(
            (
              bar: _barRead(tester).join(' | '),
              lines: find.byType(CheckLine).evaluate().length,
            ),
            (bar: 'Checks | 1 failed, 1 running · c2c2c2c', lines: 2),
          );
        },
      );

      testWidgets(
        'when Checks is tapped, '
        'then the bar is on its way from the PR to Checks, and only Checks stays.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(checksRow);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = find.byType(PhoneAppBar).evaluate().length;
          await letPageSettle(tester);

          expect([midway, find.byType(PhoneAppBar).evaluate().length], [2, 1]);
        },
      );

      testWidgets('when Checks is tapped and then ←, '
          "then the review's list comes back.", (tester) async {
        await openReviewOnPhone(tester, backend);
        await openChecks(tester);

        await tester.tap(_back);
        await letPageSettle(tester);

        expect(
          [
            find.byType(ReviewPane).evaluate().length,
            checksRow.evaluate().length,
            checksView.evaluate().length,
          ],
          [1, 1, 0],
        );
      });

      testWidgets("when Checks is tapped and the system's Back comes, "
          "then the review's list comes back.", (tester) async {
        await openReviewOnPhone(tester, backend);
        await openChecks(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          [
            find.byType(ReviewPane).evaluate().length,
            checksRow.evaluate().length,
            checksView.evaluate().length,
          ],
          [1, 1, 0],
        );
      });

      testWidgets(
        'when Checks is tapped and what failed is pressed long, '
        'then a sheet named after it holds Ask an agent and Open on GitHub.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          await _pressLong(tester, PullChecks.failedName);

          expect(
            [
              for (final words in tester.widgetList<Text>(
                find.descendant(of: rowMenu, matching: find.byType(Text)),
              ))
                words.data ?? words.textSpan!.toPlainText(),
            ],
            [
              'App tests · 3 of 4',
              'failed at Run the tests · 6 min 12 s',
              'Ask an agent',
              'Open on GitHub',
            ],
          );
        },
      );

      testWidgets(
        'when Checks is tapped, what failed is pressed long and Ask an agent is tapped, '
        "then the ask's sheet holds App tests · 3 of 4 failed on #212: find why.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);
          await _pressLong(tester, PullChecks.failedName);

          await tapInRowMenu(tester, 'Ask an agent');

          expect(
            tester
                .widget<EditableText>(inAskSheet(find.byType(EditableText)))
                .controller
                .text,
            'App tests · 3 of 4 failed on #212: find why.',
          );
        },
      );

      testWidgets(
        'when Checks is tapped, the check that runs is pressed long, Ask an agent is tapped and the check passes, '
        "then the ask's sheet stays open on the words it had.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);
          await _pressLong(tester, PullChecks.runningName);
          await tapInRowMenu(tester, 'Ask an agent');

          backend.tellReview(
            PullChecks.reviewOf(
              PullChecks.of([PullChecks.failed, PullChecks.ranOut]),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final box in tester.widgetList<EditableText>(
                inAskSheet(find.byType(EditableText)),
              ))
                box.controller.text,
            ],
            ['Server tests · 2 of 2 still runs on #212: tell me how it ends.'],
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, one of its 13 checks running and none failed, "
    'when it opens, '
    'then Checks reads 12 of 13 done in its list, beside a ring that turns.',
    (tester) async {
      final backend = PullChecks.backend(
        PullChecks.of([
          PullChecks.running,
          ...PullChecks.passed,
          PullChecks.skipped,
        ]),
      );

      await openReviewOnPhone(tester, backend);

      expect(checksRowRead(tester), ['◌', 'Checks', '12 of 13 done']);
    },
  );

  group(
    "Given PR #212's review on the phone, 11 of its checks passed and one skipped,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullChecks.backend(
          PullChecks.of([...PullChecks.passed, PullChecks.skipped]),
        ),
      );

      testWidgets('when it opens, '
          'then Checks reads Passed in its list, beside a ✓.', (tester) async {
        await openReviewOnPhone(tester, backend);

        expect(checksRowRead(tester), ['✓', 'Checks', 'Passed']);
      });

      testWidgets('when Checks is tapped, '
          'then the bar says how they ended.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await openChecks(tester);

        expect(_barRead(tester), ['Checks', '11 passed, 1 skipped · c2c2c2c']);
      });
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its last commit with no checks, "
    'when it opens, '
    'then its list has no Checks.',
    (tester) async {
      final backend = PullChecks.backend(PullChecks.of(const []));

      await openReviewOnPhone(tester, backend);

      expect(
        [conversationRow.evaluate().length, checksRow.evaluate().length],
        [1, 0],
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, from a server that reads no checks, "
    'when it opens, '
    'then its list has no Checks.',
    (tester) async {
      final backend = PullChecks.backend(null);

      await openReviewOnPhone(tester, backend);

      expect(
        [conversationRow.evaluate().length, checksRow.evaluate().length],
        [1, 0],
      );
    },
  );

  group(
    "Given harbor's PR #5602 on the phone, a check of it failed, its review no chat's,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborAsk.backend(
          review: HarborAsk.review.withChecks(
            PullChecks.of([PullChecks.failed, PullChecks.running]),
          ),
        ),
      );

      /// Opens the review from its row, on its checks, and Ask an agent's
      /// sheet from the menu of the check named [name].
      Future<void> askAbout(WidgetTester tester, String name) async {
        await startOnHarborPhone(tester, backend);
        await openPullFromRow(tester, 5602);
        await openChecks(tester);
        await _pressLong(tester, name);
        await tapInRowMenu(tester, 'Ask an agent');
      }

      testWidgets(
        'when Ask an agent is tapped on the check that failed, and Docs pass is tapped, '
        "then Docs pass is sent the ask with the PR's address.",
        (tester) async {
          await askAbout(tester, PullChecks.failedName);

          await clickInSheet(tester, 'Docs pass');

          expect(backend.sent.lastOrNull, (
            MadeUp.docsPass.id,
            'App tests · 3 of 4 failed on #5602: find why.\n\n'
                'https://github.com/harbor-dev/harbor/pull/5602',
          ));
        },
      );

      testWidgets(
        'when Ask an agent is tapped on the check that failed, New reviewer is tapped and Start reviewer is tapped, '
        'then a new chat starts from the ask and holds the review.',
        (tester) async {
          await askAbout(tester, PullChecks.failedName);
          await clickInSheet(tester, 'New reviewer');

          await clickInSheet(tester, 'Start reviewer');

          final (page, chat) = backend.reviewersStarted.single;
          expect(
            (
              page: page,
              holds: backend.agentPages
                  .firstWhere((each) => each.id == HarborAsk.page)
                  .chat,
              ask: backend.launched.single.$3,
            ),
            (
              page: HarborAsk.page,
              holds: chat,
              ask:
                  'App tests · 3 of 4 failed on #5602: find why.\n\n'
                  'https://github.com/harbor-dev/harbor/pull/5602',
            ),
          );
        },
      );
    },
  );

  testWidgets("Given PR #212's review on the phone, on its checks, one failed, "
      'when it is pressed long and Open on GitHub is tapped, '
      'then its page opens in the browser.', (tester) async {
    final links = OpenedLinks();
    await openReviewOnPhone(
      tester,
      PullChecks.backend(PullChecks.drawn),
      overrides: [links.override],
    );
    await openChecks(tester);
    await _pressLong(tester, PullChecks.failedName);

    await tapInRowMenu(tester, 'Open on GitHub');

    expect(links.opened, [
      (Uri.parse(PullChecks.failedUrl), LaunchMode.externalApplication),
    ]);
  });
}
