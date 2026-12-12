import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/motion.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';

// Where things stand in a team's chat with no units yet, on the phone
// (state.md, *A chat with a team: Today and Next, then its foot*;
// state-r3/p1 A; A288): Today and Next, upright, says so in its day and in
// Next, with no list, and its foot holds Installed alone, while a chat with
// no team keeps its list and every fact.

void main() {
  group(
    'Given Sync v2 coordinating its team with no units yet, its state its headline, Conflict resolution, Installed, a fact titled Installed by hand under an id of its own, Released and CI on main, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = StatePage.backend(
          state: StateView(
            blocks: [
              StatePage.headline,
              StatePage.conflicts,
              StatePage.installed,
              StatePage.installedByHand,
              StatePage.released,
              StatePage.ci,
            ],
          ),
        );
      });

      testWidgets(
        'when its state opens, '
        'then Today and Next says "Nothing landed today" and "No units queued", both drawn whole (A288).',
        (tester) async {
          await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

          await openState(tester);

          expect(
            [
              opacityOf(tester, inToday(find.text('Nothing landed today'))),
              opacityOf(tester, inToday(find.text('No units queued'))),
            ],
            [1, 1],
          );
        },
      );

      testWidgets('when its state opens, '
          'then Conflict resolution is no row of a list (state-r3/p1 A).', (
        tester,
      ) async {
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await openState(tester);

        expect(blockRow('Conflict resolution'), findsNothing);
      });

      testWidgets(
        'when its state opens, '
        "then its foot holds the install scripts' Installed alone, the one by hand, Released and CI on main out of it (A288; state-r3/p1 A).",
        (tester) async {
          await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

          await openState(tester);

          expect(
            [
              'Installed server b382eea · phone b382eea',
              'Installed server 0c1d2e3',
              'Released 0.9.2 on pub.dev',
              'CI on main passing',
            ].map((pill) => inState(find.text(pill)).evaluate().length),
            [1, 0, 0, 0],
          );
        },
      );
    },
  );

  group(
    'Given Sync v2 working alone, with no team, its state its headline, Conflict resolution, Installed, Released and CI on main, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = StatePage.backend(
          chats: StatePage.alone,
          state: StateView(
            blocks: [
              StatePage.headline,
              StatePage.conflicts,
              StatePage.installed,
              StatePage.released,
              StatePage.ci,
            ],
          ),
        );
      });

      testWidgets(
        'when its state opens, '
        'then Conflict resolution is a row of its list, with no Today and Next (A288; state-r3/p1 A).',
        (tester) async {
          await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

          await openState(tester);

          expect(
            (
              row: blockRow('Conflict resolution').evaluate().length,
              today: find.byType(TodayAndNext).evaluate().length,
            ),
            (row: 1, today: 0),
          );
        },
      );

      testWidgets('when its state opens, '
          'then each of its facts is a pill at its foot (A288; state/p5 A).', (
        tester,
      ) async {
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await openState(tester);

        expect(
          [
            'Installed server b382eea · phone b382eea',
            'Released 0.9.2 on pub.dev',
            'CI on main passing',
          ].map((pill) => inState(find.text(pill)).evaluate().length),
          [1, 1, 1],
        );
      });
    },
  );
}
