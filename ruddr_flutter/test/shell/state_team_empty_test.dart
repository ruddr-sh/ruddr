import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';

// Where things stand in a chat with a team (state.md, *A chat with a team:
// Today and Next, then its foot*; state-r3/p1 A; design page 47; A288):
// a coordinator's chat draws Today and Next whether its team has units or
// not, each saying in a muted line that it has none, which fades away as
// the first unit comes, and its foot holds Installed alone, the fact the
// install scripts write. A member's chat, and a chat with no team, draw as
// they did.

void main() {
  group(
    'Given Sync v2 coordinating its team with no units yet, its state its headline, Conflict resolution, Installed, a fact titled Installed by hand under an id of its own, Released and CI on main,',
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
          await showStatePage(tester, backend, StatePage.syncV2.id);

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

      testWidgets(
        'when its state opens, '
        "then the day's line stands across the day and Next's in Next, level with it (A288).",
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);

          await openState(tester);

          final dayLine = tester.getRect(
            inToday(find.text('Nothing landed today')),
          );
          final nextLine = tester.getRect(
            inToday(find.text('No units queued')),
          );
          final day = tester.getRect(
            find.byKey(TodayAndNext.dayOf('coordinator')),
          );
          final next = tester.getRect(
            find.byKey(TodayAndNext.nextOf('coordinator')),
          );
          expect(
            (
              dayInDay: dayLine.left > day.left && dayLine.right < day.right,
              dayCentred: near(dayLine.center.dx, day.center.dx),
              nextInNext:
                  nextLine.left > next.left && nextLine.right <= next.right,
              level: near(dayLine.center.dy, nextLine.center.dy),
            ),
            (dayInDay: true, dayCentred: true, nextInNext: true, level: true),
          );
        },
      );

      testWidgets(
        'when its state opens, '
        'then Conflict resolution is no row of a list, and nothing says how many are new (state-r3/p1 A).',
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);

          await openState(tester);

          expect(
            [
              blockRow('Conflict resolution').evaluate().length,
              inState(find.text('Mark all read')).evaluate().length,
            ],
            [0, 0],
          );
        },
      );

      testWidgets(
        'when its state opens, '
        "then its foot holds the install scripts' Installed alone, the one by hand, Released and CI on main out of it (A288; state-r3/p1 A).",
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);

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

      testWidgets(
        'when Next is chosen on the selector, '
        'then Next alone says "No units queued", the day and its line gone (A288).',
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);
          await openState(tester);

          await tapAndLetEnd(tester, zoomTab('Next'));

          expect(
            (
              queued: inToday(find.text('No units queued')).evaluate().length,
              day: find
                  .byKey(TodayAndNext.dayOf('coordinator'))
                  .evaluate()
                  .length,
              landed: inToday(
                find.text('Nothing landed today'),
              ).evaluate().length,
            ),
            (queued: 1, day: 0, landed: 0),
          );
        },
      );
    },
  );

  group(
    'Given Sync v2 coordinating its team with no units yet, its state its headline and Installed, its state open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = StatePage.backend(
          state: StateView(blocks: [StatePage.headline, StatePage.installed]),
        );
      });

      testWidgets(
        'when Batch retries comes, its first unit, queued for the implementer, and half a short motion passes, '
        'then the two empty lines are fading where they stand (A288; motion.md).',
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);
          await openState(tester);

          backend.tellState(
            StatePage.syncV2.id,
            StateView(
              blocks: [StatePage.headline, StatePage.installed],
              units: [StatePage.batchRetriesUnit],
            ),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            [
              opacityOf(tester, inToday(find.text('Nothing landed today'))),
              opacityOf(tester, inToday(find.text('No units queued'))),
            ],
            [inExclusiveRange(0, 1), inExclusiveRange(0, 1)],
          );
        },
      );

      testWidgets(
        "when Batch retries comes, its first unit, queued for the implementer, and motion.md's limit passes, "
        'then the two empty lines are faded out, Batch retries in Next (A288).',
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);
          await openState(tester);

          backend.tellState(
            StatePage.syncV2.id,
            StateView(
              blocks: [StatePage.headline, StatePage.installed],
              units: [StatePage.batchRetriesUnit],
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            (
              landed: opacityOf(
                tester,
                inToday(find.text('Nothing landed today')),
              ),
              queued: opacityOf(tester, inToday(find.text('No units queued'))),
              next: nextBlockOf('Batch retries').evaluate().length,
            ),
            (landed: 0, queued: 0, next: 1),
          );
        },
      );
    },
  );

  group(
    "Given the reviewer, a member of Sync v2's team, its state its headline, Installed and Released,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = StatePage.backend(
          others: {
            StatePage.reviewer.id: StateView(
              blocks: [
                StatePage.headline,
                StatePage.installed,
                StatePage.released,
              ],
            ),
          },
        );
      });

      testWidgets('when its state opens, '
          'then it draws no Today and Next, as before (A288).', (tester) async {
        await showStatePage(tester, backend, StatePage.reviewer.id);

        await openState(tester);

        expect(
          (
            open: inState(
              find.text('Installed server b382eea · phone b382eea'),
            ).evaluate().length,
            today: find.byType(TodayAndNext).evaluate().length,
          ),
          (open: 1, today: 0),
        );
      });

      testWidgets(
        'when its state opens, '
        'then its foot holds Installed alone, Released out of it (A288; state-r3/p1 A).',
        (tester) async {
          await showStatePage(tester, backend, StatePage.reviewer.id);

          await openState(tester);

          expect(
            [
              'Installed server b382eea · phone b382eea',
              'Released 0.9.2 on pub.dev',
            ].map((pill) => inState(find.text(pill)).evaluate().length),
            [1, 0],
          );
        },
      );
    },
  );

  group(
    'Given Sync v2 working alone, with no team, its state its headline, Conflict resolution, Installed, Released and CI on main,',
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
          await showStatePage(tester, backend, StatePage.syncV2.id);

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
        await showStatePage(tester, backend, StatePage.syncV2.id);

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

/// Whether [a] and [b] are the same place, within a pixel.
bool near(double a, double b) => (a - b).abs() < 1;
