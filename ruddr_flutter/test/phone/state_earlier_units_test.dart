import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/app.dart' show deliver;
import '../support/earlier_units.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show openTodayOnPhone;

// The week's older units on the phone, which its state leaves out (S924;
// A697): read as its panel opens, as the desktop's are.

void main() {
  group(
    'Given Sync v2 on the phone, whose state left out Older sync, landed two days ago, and whose server is slow to read it, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = olderBackend(leavesOutOlder(), older: [olderUnit]));

      /// Opens its state, the reading of Older sync held until what this
      /// gives completes.
      Future<Completer<void>> openHeld(WidgetTester tester) async {
        final held = holdOlder(backend);
        await openTodayOnPhone(tester, backend);
        return held;
      }

      testWidgets('when you swipe the day back as far as it goes, '
          'then still bars stand where its older units will (S924).', (
        tester,
      ) async {
        await openHeld(tester);

        await swipeToTheOldest(tester);

        expect(find.byKey(TodayAndNext.olderBars), paints..rrect());
      });

      testWidgets(
        'when you swipe the day back as far as it goes, and Older sync comes, '
        'then its bar stands there, and no still bar (S924).',
        (tester) async {
          final held = await openHeld(tester);
          await swipeToTheOldest(tester);

          held.complete();
          await deliver(tester);
          await letMotionEnd(tester);

          expect(
            (
              older: barOf('Older sync', TodayWork.build).evaluate().length,
              still: find.byKey(TodayAndNext.olderBars).evaluate().length,
            ),
            (older: 1, still: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's state open on the phone, Quick sync alone left out of it, landed in 6 minutes a day ago, and not read, "
    'when you swipe the day back as far as it goes, and tap the words for it, '
    'then Quick sync stands there (S924).',
    (tester) async {
      final backend = olderBackend(
        leavesOutOlder(since: quickUnit.steps.first.at),
        older: [quickUnit],
      );
      final held = holdOlder(backend);
      await openTodayOnPhone(tester, backend);
      await failOlder(tester, held);
      await swipeToTheOldest(tester);

      backend.earlierUnitsHeld = null;
      await tapAndLetEnd(tester, olderFailedWords);

      expect(barOf('Quick sync', TodayWork.build), findsOneWidget);
    },
  );
}
