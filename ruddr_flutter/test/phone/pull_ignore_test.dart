import 'package:flutter/widgets.dart' show DecoratedBox, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/shell/project_prs.dart'
    show MoveTag, PullRequestByline;

import '../support/app.dart' show deliver;
import '../support/chat_menu.dart' show inMenuToast, menuToast;
import '../support/fixtures.dart' show MadeUp;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk, askSheet, openPullFromRow;
import '../support/pull_requests.dart';

// Ignore on the phone (A663; github.md, *Ignore puts aside a PR you don't
// follow*; design page 138): after Pin in a row's menu, Bring back in its
// fold at the lane's foot, the same rows, words and toast as the desktop's.

/// What the toast reads: its head, the line under it, its button.
List<String> _toastRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inMenuToast(find.byType(Text))))
    text.data ?? '',
];

/// What the row's menu offers, under its title.
List<String> _menuOffers(WidgetTester tester) => [
  for (final text
      in tester
          .widgetList<Text>(
            find.descendant(of: rowMenu, matching: find.byType(Text)),
          )
          .skip(2))
    text.data ?? '',
];

/// #1, and #2 as the server tells it once your review of it is asked for
/// again.
List<PullRequest> get _askedAgain => [
  pr(1, days: 9),
  pr(
    2,
    days: 8,
    move: 'Review requested again',
    onYou: true,
    requestedAgain: true,
    ignored: false,
  ),
];

void main() {
  group(
    "Given harbor's Collaborators lane on the phone of #1, #2, Review requested of you, and the draft #3,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9),
          pr(2, days: 8, move: 'Review requested', onYou: true),
          pr(3, days: 7, draft: true),
        ]),
      );

      testWidgets(
        "when you press #2's row long and tap Ignore, "
        'then the sheet goes, and it left for a fold at the foot, after the draft (prs-open/p2 A).',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await pressRowLong(tester, 2);

          await tapInRowMenu(tester, 'Ignore');

          expect(rowMenu, findsNothing);
          expect(laneRead(tester), [
            '#1',
            '1 draft, never your move until marked ready',
            '1 ignored, until your review is asked again',
          ]);
        },
      );

      testWidgets("when you press #2's row long and tap Ignore, "
          "then the tab's count leaves it out (prs-open/p2 A).", (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 2);

        await tapInRowMenu(tester, 'Ignore');

        expect(lanesRead(tester, within: prsLane).first, 'Collaborators 2');
      });

      testWidgets("when you press #2's row long and tap Ignore, "
          'then the server is asked to put it aside.', (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 2);

        await tapInRowMenu(tester, 'Ignore');

        expect(backend.ignoresAsked, [(MadeUp.harbor.id, 2, true)]);
      });

      testWidgets(
        "when you press #2's row long and tap Ignore, "
        'then a toast says so and where it is, with Bring back (prs-open/p2 A).',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await pressRowLong(tester, 2);

          await tapInRowMenu(tester, 'Ignore');

          expect(_toastRead(tester), [
            'Ignored #2',
            "It's at the foot of the list.",
            'Bring back',
          ]);
        },
      );

      testWidgets('when you ignore #2 and tap Bring back in the toast, '
          'then it stands in its place again, with no fold and no toast.', (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 2);
        await tapInRowMenu(tester, 'Ignore');

        await tester.tap(inMenuToast(find.text('Bring back')));
        await waitOutMotion(tester);

        expect(laneRead(tester), [
          '#2',
          '#1',
          '1 draft, never your move until marked ready',
        ]);
        expect(menuToast, findsNothing);
      });

      testWidgets(
        "when you press #2's row long and tap Ignore, and the server refuses it, as closed meanwhile, "
        'then #2 is back in its place, and the toast says what you pressed and why.',
        (tester) async {
          backend.ignoreRefusal = const Refused(
            '#2 is no longer an open pull request.',
          );
          await startOnHarborPhone(tester, backend);
          await pressRowLong(tester, 2);

          await tapInRowMenu(tester, 'Ignore');
          final reported = tester.takeException();

          expect(laneRead(tester).take(2), ['#2', '#1']);
          expect(_toastRead(tester), [
            'Ignore #2',
            '#2 is no longer an open pull request.',
          ]);
          expect('$reported', 'Refused: #2 is no longer an open pull request.');
        },
      );
    },
  );

  group(
    "Given harbor's Collaborators lane on the phone of #1, and of #2, Review requested of you, ignored,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9),
          pr(2, days: 8, move: 'Review requested', onYou: true, ignored: true),
        ]),
      );

      testWidgets('when its PRs show, '
          'then the lane holds #1, and #2 in a closed fold (prs-open/p2 A).', (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);

        expect(laneRead(tester), [
          '#1',
          '1 ignored, until your review is asked again',
        ]);
      });

      testWidgets(
        "when you open the fold and press #2's row long, "
        'then its sheet offers Ask an agent, Bring back and Open on GitHub, and no Pin (prs-open/p2 A).',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await tester.tap(prFold('1 ignored'));
          await waitOutMotion(tester);

          await pressRowLong(tester, 2);

          expect(_menuOffers(tester), [
            'Ask an agent',
            'Bring back',
            'Open on GitHub',
          ]);
        },
      );

      testWidgets(
        "when you open the fold, press #2's row long and tap Bring back, "
        'then it stands first, as your move, and the fold goes.',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await tester.tap(prFold('1 ignored'));
          await waitOutMotion(tester);
          await pressRowLong(tester, 2);

          await tapInRowMenu(tester, 'Bring back');

          expect(laneRead(tester), ['#2', '#1']);
        },
      );

      testWidgets(
        'when you open the fold and the server brings #2 back, your review asked for again, '
        'then it leaves the fold, which goes, and stands first with the words it has for that (prs-open/p2 A).',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await tester.tap(prFold('1 ignored'));
          await waitOutMotion(tester);

          backend.tellPullRequests(MadeUp.harbor.id, _askedAgain);
          await deliver(tester);
          await waitOutMotion(tester);

          expect(laneRead(tester), ['#2', '#1']);
          expect(rowRead(tester, 2), contains('Review requested again'));
          expect(tagIsAmber(tester, 2), isTrue);
        },
      );

      testWidgets(
        'when the server brings #2 back, your review asked for again, '
        "then the tab's count has it again (prs-open/p2 A).",
        (tester) async {
          await startOnHarborPhone(tester, backend);
          final before = lanesRead(tester, within: prsLane).first;

          backend.tellPullRequests(MadeUp.harbor.id, _askedAgain);
          await deliver(tester);
          await waitOutMotion(tester);

          expect(
            (before: before, now: lanesRead(tester, within: prsLane).first),
            (before: 'Collaborators 1', now: 'Collaborators 2'),
          );
        },
      );

      testWidgets('when you open the fold, '
          "then #2's tag isn't amber, and starts where its number does.", (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);

        await tester.tap(prFold('1 ignored'));
        await waitOutMotion(tester);

        final tag = find.descendant(
          of: prRow(2),
          matching: find.byType(MoveTag),
        );
        final dot = find.descendant(
          of: tag,
          matching: find.byWidgetPredicate((widget) => widget is DecoratedBox),
        );
        final byline = find.descendant(
          of: prRow(2),
          matching: find.byType(PullRequestByline),
        );
        expect(tagIsAmber(tester, 2), isFalse);
        expect(
          tester.getRect(dot.last).left,
          moreOrLessEquals(tester.getRect(byline).left),
        );
      });
    },
  );

  group(
    "Given harbor's lane on the phone of #5603, and of #5602, ignored,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborAsk.backend()
          ..tellPullRequests(MadeUp.harbor.id, [
            HarborPulls.tideTables.ignoring(true),
            HarborPulls.dockId,
          ]),
      );

      testWidgets("when you open the fold and tap #5602's row, "
          'then its review opens on a screen of its own.', (tester) async {
        await startOnHarborPhone(tester, backend);
        await tester.tap(prFold('1 ignored'));
        await waitOutMotion(tester);

        await openPullFromRow(tester, 5602);

        expect(
          tester.widget<ReviewScreen>(find.byType(ReviewScreen)).review,
          HarborAsk.page,
        );
      });

      testWidgets(
        "when you open the fold, press #5602's row long and tap Ask an agent, "
        'then its sheet opens on it.',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await tester.tap(prFold('1 ignored'));
          await waitOutMotion(tester);
          await pressRowLong(tester, 5602);

          await tapInRowMenu(tester, 'Ask an agent');

          expect(askSheet, findsOneWidget);
        },
      );
    },
  );

  testWidgets("Given harbor's lane on the phone of #1 and #2, both ignored, "
      'when its PRs show, '
      'then it reads their fold, and no words that it has none.', (
    tester,
  ) async {
    await startOnHarborPhone(
      tester,
      HarborPulls.backend([
        pr(1, days: 9, ignored: true),
        pr(2, days: 8, ignored: true),
      ]),
    );

    expect(laneRead(tester), ['2 ignored, until your review is asked again']);
    expect(noPrs, findsNothing);
  });

  testWidgets("Given harbor's #1 on the phone, on a server from before Ignore, "
      "when you press #1's row long, "
      'then its sheet offers Ask an agent, Pin and Open on GitHub alone.', (
    tester,
  ) async {
    final backend = HarborPulls.backend([pr(1, days: 9)])
      ..lacks.add('pullRequests.ignore');
    await startOnHarborPhone(tester, backend);

    await pressRowLong(tester, 1);

    expect(_menuOffers(tester), ['Ask an agent', 'Pin', 'Open on GitHub']);
  });
}
