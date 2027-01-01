import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/review_checks.dart' show CheckLine;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewList;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/fixtures.dart' show MadeUp;
import '../support/keys.dart' show pressKey;
import '../support/links.dart';
import '../support/list_find.dart' show findHasKeys;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_asks.dart'
    show HarborAsk, clickInSheet, inAskSheet, openPullFromRow;
import '../support/pull_checks.dart';
import '../support/pull_requests.dart'
    show rowMenu, startOnHarborPhone, tapInRowMenu;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_find.dart' show inReviewFind, reviewFind;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';

// A PR's checks in its review on the phone (A488, A788; review-list/p1 A; design
// page 155): the desktop's key over its list, and the desktop's checks for its
// list, whose long press holds what the desktop's shows on a rest.

/// The bar on show: its title, and what stands under it.
List<String> _barRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(PhoneAppBar), matching: find.byType(Text)),
  ))
    ?text.data,
];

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

      setUp(() => backend = MadeChecks.backend(MadeChecks.drawn));

      testWidgets(
        'when it opens, '
        'then its last key is Checks, the ring of them with the 1 that failed so far (review-list/p1 A).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(reviewKeysRead(tester), [
            'Files 2',
            'Threads 1',
            'Commits 2',
            'Checks ○ 1',
          ]);
        },
      );

      testWidgets('when Checks is tapped, '
          "then they are the review's list, under the PR's own bar.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        final own = _barRead(tester);

        await openChecks(tester);

        expect(
          (
            bar: _barRead(tester).join(' | '),
            list: find.byType(ReviewList).evaluate().length,
            lines: inReviewList(find.byType(CheckLine)).evaluate().length,
          ),
          (bar: own.join(' | '), list: 1, lines: 2),
        );
      });

      testWidgets(
        'when Checks is tapped and Ctrl+F is pressed on a keyboard attached, '
        "then the cursor is in the list's one Find, which finds a check (A658, A660; review-list/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);

          expect(findHasKeys(tester, reviewFind), isTrue);
          expect(inReviewFind(find.text('Find a check')), findsOneWidget);
        },
      );

      testWidgets(
        'when Checks is tapped, '
        'then what failed stands first over its step, then what runs, and the rest on two lines.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openChecks(tester);

          expect(checksRead(tester), [
            'Failed | 1',
            'App tests · 3 of 4',
            '✕ | 6 min 12 s',
            'failed at Run the tests',
            'Running | 1',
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
          MadeChecks.reviewOf(MadeChecks.drawn).withChecksMoved(
            ReviewChecksMove(
              head: ReviewPage.second,
              checks: 14,
              failedChecks: 1,
              failingCheck: MadeChecks.failedName,
              moved: [MadeChecks.ranOut],
            ),
          ),
        );
        await letPageSettle(tester);

        expect(checksRead(tester), [
          'Failed | 1',
          'App tests · 3 of 4',
          '✕ | 6 min 12 s',
          'failed at Run the tests',
          '12 passed',
          '1 skipped',
        ]);
      });

      testWidgets(
        'when Checks is tapped and a new commit comes with none of its checks yet, '
        'then its key goes, and the list goes to Threads (review-list/p1 A).',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          backend.tellReview(
            PullReview.atThird().withChecks(
              MadeChecks.of(const [], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              keys: checksKey.evaluate().length,
              lines: find.byType(CheckLine).evaluate().length,
              chosen: reviewKeyChosen(tester),
            ),
            (keys: 0, lines: 0, chosen: 'Threads'),
          );
        },
      );

      testWidgets(
        'when Checks is tapped and a new commit comes before its checks are read, '
        'then the ones on show stay until they are.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          backend.tellReview(PullReview.atThird().withChecks(MadeChecks.drawn));
          await letPageSettle(tester);

          expect(find.byType(CheckLine), findsNWidgets(2));
        },
      );

      testWidgets(
        'when Checks is tapped and what failed is pressed long, '
        'then a sheet named after it holds Ask an agent and Open on GitHub.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);

          await _pressLong(tester, MadeChecks.failedName);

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
          await _pressLong(tester, MadeChecks.failedName);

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
          await _pressLong(tester, MadeChecks.runningName);
          await tapInRowMenu(tester, 'Ask an agent');

          backend.tellReview(
            MadeChecks.reviewOf(
              MadeChecks.of([MadeChecks.failed, MadeChecks.ranOut]),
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
    'then its key is the ring of them, with the 1 that is left.',
    (tester) async {
      final backend = MadeChecks.backend(
        MadeChecks.of([
          MadeChecks.running,
          ...MadeChecks.passed,
          MadeChecks.skipped,
        ]),
      );

      await openReviewOnPhone(tester, backend);

      expect(checksKeyRead(tester), '○ 1');
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, 11 of its checks passed and one skipped, "
    'when it opens, '
    'then its key is a ✓, with no count.',
    (tester) async {
      final backend = MadeChecks.backend(
        MadeChecks.of([...MadeChecks.passed, MadeChecks.skipped]),
      );

      await openReviewOnPhone(tester, backend);

      expect(checksKeyRead(tester), '✓');
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its last commit with no checks, "
    'when it opens, '
    'then its list has no Checks key.',
    (tester) async {
      final backend = MadeChecks.backend(MadeChecks.of(const []));

      await openReviewOnPhone(tester, backend);

      expect(reviewKeysRead(tester), ['Files 2', 'Threads 1', 'Commits 2']);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, from a server that reads no checks, "
    'when it opens, '
    'then its list has no Checks key.',
    (tester) async {
      final backend = MadeChecks.backend(null);

      await openReviewOnPhone(tester, backend);

      expect(reviewKeysRead(tester), ['Files 2', 'Threads 1', 'Commits 2']);
    },
  );

  group(
    "Given harbor's PR #5602 on the phone, a check of it failed, its review no chat's,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborAsk.backend(
          review: HarborAsk.review.withChecks(
            MadeChecks.of([MadeChecks.failed, MadeChecks.running]),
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
          await askAbout(tester, MadeChecks.failedName);

          await clickInSheet(tester, 'Docs pass');

          expect(backend.sent.lastOrNull, (
            MadeUp.docsPass.id,
            'App tests · 3 of 4 failed on #5602: find why.\n\n'
                'https://github.com/harbor-dev/harbor/pull/5602',
          ));
        },
      );

      testWidgets(
        'when Ask an agent is tapped on the check that failed, New chat is tapped and Start chat is tapped, '
        'then a new chat with no role starts from the ask and holds the review (A806).',
        (tester) async {
          await askAbout(tester, MadeChecks.failedName);
          await clickInSheet(tester, 'New chat');

          await clickInSheet(tester, 'Start chat');

          final (page, chat) = backend.reviewersStarted.single;
          expect(
            (
              page: page,
              holds: backend.agentPages
                  .firstWhere((each) => each.id == HarborAsk.page)
                  .chat,
              ask: backend.launched.single.$3,
              role: backend.launched.single.$5,
            ),
            (
              page: HarborAsk.page,
              holds: chat,
              ask:
                  'App tests · 3 of 4 failed on #5602: find why.\n\n'
                  'https://github.com/harbor-dev/harbor/pull/5602',
              role: null,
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
      MadeChecks.backend(MadeChecks.drawn),
      overrides: [links.override],
    );
    await openChecks(tester);
    await _pressLong(tester, MadeChecks.failedName);

    await tapInRowMenu(tester, 'Open on GitHub');

    expect(links.opened, [
      (Uri.parse(MadeChecks.failedUrl), LaunchMode.externalApplication),
    ]);
  });
}
