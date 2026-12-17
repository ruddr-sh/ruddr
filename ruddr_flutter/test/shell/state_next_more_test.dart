import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/quiet_fixtures.dart' show toldOf;
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Resting on Next's +N lists the units it stands for (L136), in their
// queue's order, a click on one opening it as its block's click does, and
// its unit's card, as a click on a row of Next does (L427).

/// The implementer's +N, after the blocks its Next fits.
Finder get implementerMore => inToday(find.text('+3'));

/// Finds what [finder] finds in the list a rest on +N shows.
Finder inMoreList(Finder finder) =>
    find.descendant(of: find.byType(MenuPanel), matching: finder);

/// The units the list a rest on +N shows, from its top.
List<String> moreListed(WidgetTester tester) {
  final rows = tester.widgetList<MenuItem>(inMoreList(find.byType(MenuItem)));
  final tops = {
    for (final row in rows) row.label: tester.getTopLeft(find.byWidget(row)).dy,
  };
  return tops.keys.toList()..sort((a, b) => tops[a]!.compareTo(tops[b]!));
}

/// A window where the implementer's Next fits Batch retries and says +3,
/// with room for a second block.
const fitsOne = Size(1130, 800);

/// Opens Sync v2's state on [backend] in [window].
Future<void> openToday(
  WidgetTester tester,
  FakeBackend backend, {
  required Size window,
}) async {
  await showStatePage(tester, backend, StatePage.syncV2.id, window: window);
  await openState(tester);
}

void main() {
  group(
    "Given Sync v2 coming back with its team's units, its state open, the implementer's Next fitting Batch retries,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets(
        "when the mouse rests on the implementer's +3, "
        'then it lists Schema export, Offline banner wraps and Export to CSV, in their order.',
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);

          expect(moreListed(tester), [
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3 and you click it, "
        'then it still lists Schema export, Offline banner wraps and Export to CSV (L422).',
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);
          await tester.tap(implementerMore, kind: PointerDeviceKind.mouse);
          await tester.pump();
          await letMotionEnd(tester);

          expect(moreListed(tester), [
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets("when the mouse rests on the implementer's +3, "
          "then it lists them only once a hover's wait has passed.", (
        tester,
      ) async {
        await openToday(tester, backend, window: fitsOne);

        final listing = await restMouseReading(
          tester,
          implementerMore,
          () => moreListed(tester).join(' · '),
        );

        expect(listing, (
          halfway: '',
          rested: 'Schema export · Offline banner wraps · Export to CSV',
        ));
      });

      testWidgets(
        "when the mouse rests on the implementer's +3 and you click Export to CSV there, "
        "then its item's row opens under Today and Next.",
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);
          await tapAndLetEnd(tester, inMoreList(find.text('Export to CSV')));

          expect(
            tester.getTopLeft(blockRow('Export to CSV')).dy,
            greaterThanOrEqualTo(
              tester.getBottomLeft(find.byType(TodayAndNext)).dy,
            ),
          );
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3 and you click Offline banner wraps there, "
        "then its unit's card shows, its title and a fix up next (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);
          await tapAndLetEnd(
            tester,
            inMoreList(find.text('Offline banner wraps')),
          );

          expect(
            (
              title: onCard(
                find.text('Offline banner wraps'),
              ).evaluate().length,
              says: onCard(find.text('Up next · a fix')).evaluate().length,
            ),
            (title: 1, says: 1),
          );
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3, you click Offline banner wraps there, and the coordinator holds it, "
        "then its card, still open, says it is held.",
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);
          await tapAndLetEnd(
            tester,
            inMoreList(find.text('Offline banner wraps')),
          );
          final banner = StatePage.offlineBannerUnit;
          backend.tellState(
            StatePage.syncV2.id,
            StatePage.today.copyWith(
              units: [
                for (final unit in StatePage.today.units)
                  unit.name == banner.name
                      ? StatePage.unit(
                          unit.name,
                          unit.title,
                          kind: unit.kind,
                          status: UnitStatus.held,
                          place: unit.place,
                          item: unit.item,
                          steps: [
                            ...unit.steps,
                            StatePage.step(
                              UnitStepKind.held,
                              18,
                              52,
                              'coordinator',
                            ),
                          ],
                        )
                      : unit,
              ],
            ),
          );
          await deliver(tester);
          await letMotionEnd(tester);

          expect(
            (
              upNext: onCard(find.text('Up next · a fix')).evaluate().length,
              held: onCard(find.text('Held · a fix')).evaluate().length,
            ),
            (upNext: 0, held: 1),
          );
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3 and Dark theme joins the end of its queue, "
        'then it lists Dark theme last.',
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);
          backend.tellState(
            StatePage.syncV2.id,
            StatePage.today.copyWith(
              units: [
                ...StatePage.today.units,
                StatePage.unit(
                  'A9',
                  'Dark theme',
                  status: UnitStatus.queued,
                  place: 9,
                ),
              ],
            ),
          );
          await deliver(tester);
          await letMotionEnd(tester);

          expect(moreListed(tester), [
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
            'Dark theme',
          ]);
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3 and Offline banner wraps is dropped, "
        'then it lists Schema export and Export to CSV.',
        (tester) async {
          await openToday(tester, backend, window: fitsOne);

          await restMouseOn(tester, implementerMore);
          backend.tellState(
            StatePage.syncV2.id,
            StatePage.today.copyWith(
              units: [
                for (final unit in StatePage.today.units)
                  unit.name == StatePage.offlineBannerUnit.name
                      ? StatePage.unit(
                          unit.name,
                          unit.title,
                          kind: unit.kind,
                          status: UnitStatus.dropped,
                          place: unit.place,
                          item: unit.item,
                          steps: unit.steps,
                        )
                      : unit,
              ],
            ),
          );
          await deliver(tester);
          await letMotionEnd(tester);

          expect(moreListed(tester), ['Schema export', 'Export to CSV']);
        },
      );
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, its state open, Today and Next 660 points wide, the implementer's Next fitting Batch retries alone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets(
        "when the mouse rests on the implementer's +3, "
        'then it lists Schema export, Offline banner wraps and Export to CSV, in their order.',
        (tester) async {
          await openToday(tester, backend, window: next660);

          await restMouseOn(tester, implementerMore);

          expect(moreListed(tester), [
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets(
        "when you click the implementer's +3, with no rest on it before, "
        'then it lists Schema export, Offline banner wraps and Export to CSV, in their order (L422).',
        (tester) async {
          await openToday(tester, backend, window: next660);

          final listed = await clickMouseReading(
            tester,
            implementerMore,
            () => moreListed(tester),
          );

          expect(listed, [
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3 and you click Export to CSV there, "
        "then its item's row opens under Today and Next.",
        (tester) async {
          await openToday(tester, backend, window: next660);

          await restMouseOn(tester, implementerMore);
          await tapAndLetEnd(tester, inMoreList(find.text('Export to CSV')));

          expect(
            tester.getTopLeft(blockRow('Export to CSV')).dy,
            greaterThanOrEqualTo(
              tester.getBottomLeft(find.byType(TodayAndNext)).dy,
            ),
          );
        },
      );

      testWidgets(
        "when the mouse rests on the implementer's +3 and you click Offline banner wraps there, "
        "then its unit's card shows, its title and a fix up next (state-r3/p2 A).",
        (tester) async {
          await openToday(tester, backend, window: next660);

          await restMouseOn(tester, implementerMore);
          await tapAndLetEnd(
            tester,
            inMoreList(find.text('Offline banner wraps')),
          );

          expect(
            (
              title: onCard(
                find.text('Offline banner wraps'),
              ).evaluate().length,
              says: onCard(find.text('Up next · a fix')).evaluate().length,
            ),
            (title: 1, says: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, in a window 1280 points wide, the implementer's Next fitting all but Export to CSV, "
    "when you click the implementer's +1, with no rest on it before, "
    'then it lists Export to CSV (L422).',
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: StatePage.today),
        window: const Size(1280, 800),
      );

      final listed = await clickMouseReading(
        tester,
        inToday(find.text('+1')),
        () => moreListed(tester),
      );

      expect(listed, ['Export to CSV']);
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, in a window 1280 points wide, the implementer's Next fitting all but Export to CSV, "
    "when you click the implementer's +1 and Export to CSV in its list, "
    "then Export to CSV's card shows, its title and a feature up next, and its list is gone (state-r3/p2 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: StatePage.today),
        window: const Size(1280, 800),
      );

      await tapAndLetEnd(tester, inToday(find.text('+1')));
      await tapAndLetEnd(tester, inMoreList(find.text('Export to CSV')));

      expect(
        (
          title: onCard(find.text('Export to CSV')).evaluate().length,
          says: onCard(find.text('Up next · a feature')).evaluate().length,
          list: find.byType(MenuPanel).evaluate().length,
        ),
        (title: 1, says: 1, list: 0),
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state last read at 9:00, so that Offline banner wraps' line of 9:30 is new, its state open, the implementer's Next fitting Batch retries, "
    "when the mouse rests on the implementer's +3 and you click Offline banner wraps there, "
    'then Offline banner wraps is read, as a click on its block reads it.',
    (tester) async {
      final backend = StatePage.backend(
        state: toldOf(StatePage.today.copyWith(seenAt: StatePage.at(9, 0))),
      );
      await openToday(tester, backend, window: fitsOne);

      await restMouseOn(tester, implementerMore);
      await tapAndLetEnd(tester, inMoreList(find.text('Offline banner wraps')));

      expect(
        [for (final (_, item, _) in backend.statesRead) item],
        ['offline-banner'],
      );
    },
  );

  testWidgets(
    "Given Sync v2 with six lands waiting after the one being checked, its state open, the coordinator's lane fitting that one and +6, "
    "when the mouse rests on the coordinator's +6 and you click Retry jitter there, "
    "then Retry jitter's card shows, its title and a fix passed, to land (state-r3/p2 A).",
    (tester) async {
      await openToday(
        tester,
        StatePage.backend(state: StatePage.landing),
        window: fitsOne,
      );

      await restMouseOn(tester, inToday(find.text('+6')));
      await tapAndLetEnd(tester, inMoreList(find.text('Retry jitter')));

      expect(
        (
          title: onCard(find.text('Retry jitter')).evaluate().length,
          says: onCard(find.text('Passed, to land · a fix')).evaluate().length,
        ),
        (title: 1, says: 1),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with six lands waiting after the one being checked, its state open, the coordinator's lane fitting that one and +6, "
    "when the mouse rests on the coordinator's +6, you click Retry jitter there, and Retry jitter lands, leaving the queue, "
    'then its card, still open, says it landed at 18:50, as the lane counts +4.',
    (tester) async {
      final backend = StatePage.backend(state: StatePage.landing);
      await openToday(tester, backend, window: fitsOne);

      await restMouseOn(tester, inToday(find.text('+6')));
      await tapAndLetEnd(tester, inMoreList(find.text('Retry jitter')));
      backend.tellState(StatePage.syncV2.id, StatePage.jitterLanded);
      await deliver(tester);
      await letMotionEnd(tester);

      expect(
        (
          title: onCard(find.text('Retry jitter')).evaluate().length,
          landed: onCard(
            find.text('Landed at 18:50 · a fix'),
          ).evaluate().length,
          toLand: onCard(
            find.text('Passed, to land · a fix'),
          ).evaluate().length,
          more: inToday(find.text('+4')).evaluate().length,
        ),
        (title: 1, landed: 1, toLand: 0, more: 1),
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, the mouse on the implementer's +3, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window, 1130 wide.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openToday(
        tester,
        StatePage.backend(state: StatePage.today),
        window: fitsOne,
      );
      await restMouseOn(tester, implementerMore);

      final size = await captureWindow(tester, 'l136/next-more.light');

      expect(size, fitsOne);
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, the mouse on the implementer's +3, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window, 1130 wide.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openToday(
        tester,
        StatePage.backend(state: StatePage.today),
        window: fitsOne,
      );
      await restMouseOn(tester, implementerMore);

      final size = await captureWindow(tester, 'l136/next-more.dark');

      expect(size, fitsOne);
    },
  );
}
