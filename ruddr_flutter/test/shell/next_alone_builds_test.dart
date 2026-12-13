import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/widgets/apart.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show batchRetriesStarted, openToday;

// Next alone keeps each queue's head as its rows are kept (L387; A244's
// building only what changes): a head builds again only as what it shows
// changes, a member's name, chat and count, To land's count, so a step
// builds its own member's head and rows alone.

/// Sync v2's state with Offline banner wraps done at 18:45 and waiting in
/// the reviewer's Next.
final offlineBannerWaiting = StatePage.today.copyWith(
  units: [
    for (final unit in StatePage.today.units)
      if (unit.name == StatePage.offlineBannerUnit.name)
        StatePage.unit(
          unit.name,
          unit.title,
          kind: unit.kind,
          status: UnitStatus.review,
          place: unit.place,
          item: unit.item,
          steps: [
            ...unit.steps,
            StatePage.step(UnitStepKind.started, 18, 40, 'implementer'),
            StatePage.step(UnitStepKind.done, 18, 45, 'implementer'),
          ],
        )
      else
        unit,
  ],
);

/// [view] with Batch retries started by the implementer at 18:40.
StateView withBatchRetriesStarted(StateView view) => view.copyWith(
  units: [
    for (final unit in view.units)
      unit.name == batchRetriesStarted.name ? batchRetriesStarted : unit,
  ],
);

/// What the head of [queue]'s queue in Next alone shows, a member's name,
/// or the coordinator's for To land: all under the innermost widget its key
/// finds, the one its column glides beside.
Finder queueHead(String queue) => find
    .descendant(
      of: find.byKey(ValueKey((#head, queue))).last,
      matching: find.byType(Padding),
    )
    .first;

/// Tells the app [view] as Sync v2's state, and waits out what it moves.
Future<void> tellState(
  WidgetTester tester,
  FakeBackend backend,
  StateView view,
) async {
  backend.tellState(StatePage.syncV2.id, view);
  await deliver(tester);
  await letMotionEnd(tester);
}

void main() {
  group(
    "Given Sync v2 with Offline banner wraps done at 18:45 and waiting in the reviewer's Next, its queues open alone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: offlineBannerWaiting));

      testWidgets(
        'when Batch retries starts, '
        "then the reviewer's head builds 0 times, its avatar apart, which steps on its own while the reviewer works.",
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, nextOverColumn);

          final work = await workUnder(
            queueHead('reviewer'),
            apart: find.descendant(
              of: queueHead('reviewer'),
              matching: find.byType(Apart),
            ),
            () => tellState(
              tester,
              backend,
              withBatchRetriesStarted(offlineBannerWaiting),
            ),
          );

          expect(work.built, 0);
        },
      );

      testWidgets(
        'when Batch retries starts, '
        "then Offline banner wraps' row in the reviewer's queue builds 0 times.",
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, nextOverColumn);

          final work = await workUnder(
            nextRowOf('Offline banner wraps'),
            () => tellState(
              tester,
              backend,
              withBatchRetriesStarted(offlineBannerWaiting),
            ),
          );

          expect(work.built, 0);
        },
      );

      testWidgets(
        'when Batch retries starts, '
        "then the implementer's head counts 2, one fewer, Batch retries in hand.",
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, nextOverColumn);

          await tellState(
            tester,
            backend,
            withBatchRetriesStarted(offlineBannerWaiting),
          );

          expect(
            find
                .descendant(
                  of: queueHead('implementer'),
                  matching: find.text('2'),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );
    },
  );

  group(
    'Given Sync v2 with its land queue of seven lands, its queues open alone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.landing));

      testWidgets('when Batch retries starts, '
          "then To land's head builds 0 times.", (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, nextOverColumn);

        final work = await workUnder(
          queueHead('coordinator'),
          () => tellState(
            tester,
            backend,
            withBatchRetriesStarted(StatePage.landing),
          ),
        );

        expect(work.built, 0);
      });

      testWidgets('when Crash on an empty table lands, '
          "then To land's head counts 6.", (tester) async {
        await openToday(tester, backend);
        await tapAndLetEnd(tester, nextOverColumn);

        await tellState(
          tester,
          backend,
          StatePage.landing.copyWith(
            lands: StatePage.landing.lands.skip(1).toList(),
          ),
        );

        expect(
          find
              .descendant(
                of: queueHead('coordinator'),
                matching: find.text('6'),
              )
              .evaluate()
              .length,
          1,
        );
      });

      testWidgets(
        'when Sync badge passes at 18:50 and waits to land after the seven, '
        "then To land's head counts 8.",
        (tester) async {
          await openToday(tester, backend);
          await tapAndLetEnd(tester, nextOverColumn);
          final syncBadge = StatePage.passed('A15', 'Sync badge', place: 15);

          await tellState(
            tester,
            backend,
            StatePage.landing.copyWith(
              units: [...StatePage.landing.units, syncBadge],
              lands: [
                ...StatePage.landing.lands,
                StatePage.land([syncBadge], queued: StatePage.at(18, 50)),
              ],
            ),
          );

          expect(
            find
                .descendant(
                  of: queueHead('coordinator'),
                  matching: find.text('8'),
                )
                .evaluate()
                .length,
            1,
          );
        },
      );
    },
  );
}
