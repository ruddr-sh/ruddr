import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Resting on Next's +N lists the units it stands for (L136), in their
// queue's order, a click on one opening it as its block's click does.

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
