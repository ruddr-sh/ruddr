import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/earlier_units.dart';
import '../support/motion.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';

// A coordinator's state comes with its team's units open or over in the last
// day alone, and the week's older ones as its panel opens (S924; A697;
// state.md, *Today and Next*): their part of the day stands as still bars
// until they come, nothing in sight moves as they do, and each unit keeps its
// colour.

/// Opens Sync v2's state on [backend], in a window that draws its day.
Future<void> _open(WidgetTester tester, FakeBackend backend) async {
  await showStatePage(
    tester,
    backend,
    StatePage.syncV2.id,
    window: const Size(1280, 800),
  );
  await openState(tester);
}

/// The still bars where the older units will stand.
final _stillBars = find.byKey(TodayAndNext.olderBars);

void main() {
  group(
    'Given Sync v2, whose state left out Older sync, landed two days ago, and whose server is slow to read it, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = olderBackend(leavesOutOlder(), older: [olderUnit]));

      /// Opens its state, the reading of Older sync held until what this
      /// gives completes.
      Future<Completer<void>> openHeld(WidgetTester tester) async {
        final held = holdOlder(backend);
        await _open(tester, backend);
        return held;
      }

      testWidgets('when the wheel turns the day back as far as it goes, '
          'then still bars stand where its older units will (S924).', (
        tester,
      ) async {
        await openHeld(tester);

        await turnToTheOldest(tester);

        expect(_stillBars, paints..rrect());
      });

      testWidgets('when the day stands at now, '
          'then no still bar stands on it (S924).', (tester) async {
        await openHeld(tester);

        expect(_stillBars, paintsNothing);
      });

      testWidgets(
        'when the wheel turns the day back as far as it goes, and Older sync comes, '
        'then midway its bar stands over the still bars, which are fading out (S924).',
        (tester) async {
          final held = await openHeld(tester);
          await turnToTheOldest(tester);

          held.complete();
          await deliver(tester);
          await tester.pump(Motion.full.short ~/ 2);

          expect(
            (
              bar: barOf('Older sync', TodayWork.build).evaluate().length,
              fading: switch (drawnOpacityOf(tester, _stillBars)) {
                > 0 && < 1 => true,
                _ => false,
              },
            ),
            (bar: 1, fading: true),
          );
        },
      );

      testWidgets(
        'when Older sync comes as the day stands at now, '
        'then the bar of Batch uploads stays where it is, in its colour (S924).',
        (tester) async {
          final held = await openHeld(tester);
          ({Rect at, Color colour}) uploads() {
            final bar = barOf('Batch uploads', TodayWork.build).last;
            return (
              at: tester.getRect(bar),
              colour: tester.widget<TodayBar>(bar).colour,
            );
          }

          final before = uploads();
          held.complete();
          await deliver(tester);
          await letMotionEnd(tester);

          expect(uploads(), before);
        },
      );

      testWidgets(
        'when Older sync comes later in the minute the day last moved on in, '
        'then the bar of Batch uploads stays where it is (S924).',
        (tester) async {
          final held = await openHeld(tester);
          await tester.pump(const Duration(minutes: 1));
          final uploads = barOf('Batch uploads', TodayWork.build).last;
          final before = tester.getRect(uploads);

          await tester.pump(const Duration(seconds: 30));
          held.complete();
          await deliver(tester);
          await letMotionEnd(tester);

          expect(tester.getRect(uploads), before);
        },
      );

      testWidgets(
        'when its reading fails as the day stands at its oldest, and Today is clicked, '
        'then the bar of Batch uploads takes a click there, with no word of the older units (S924).',
        (tester) async {
          final held = await openHeld(tester);
          await turnToTheOldest(tester);
          await failOlder(tester, held);

          await tapAndLetEnd(tester, inToday(find.text('Today')));

          expect(
            (
              uploads: barOf(
                'Batch uploads',
                TodayWork.build,
              ).hitTestable().evaluate().length,
              words: olderFailedWords.evaluate().length,
            ),
            (uploads: 1, words: 0),
          );
        },
      );

      testWidgets(
        "when its reading fails as the day stands at its oldest, and the server's words for it are clicked, "
        'then it is read again, and Older sync stands there (S924).',
        (tester) async {
          final held = await openHeld(tester);
          await turnToTheOldest(tester);
          await failOlder(tester, held);

          backend.earlierUnitsHeld = null;
          await tapAndLetEnd(tester, olderFailedWords);

          expect(barOf('Older sync', TodayWork.build), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given Sync v2, whose state left out Older sync, landed two days ago,',
    () {
      late FakeBackend backend;

      setUp(() => backend = olderBackend(leavesOutOlder(), older: [olderUnit]));

      testWidgets('when its state stays closed, '
          'then its older units are not asked for (S924).', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        expect(backend.earlierUnitsRead, isEmpty);
      });

      testWidgets(
        'when its state opens, closes and opens again, and the wheel turns the day back as far as it goes, '
        'then Older sync stands there, asked for once (S924).',
        (tester) async {
          await _open(tester, backend);
          await tapAndLetEnd(tester, stateStrip);
          await openState(tester);

          await turnToTheOldest(tester);

          expect(
            (
              bars: barOf('Older sync', TodayWork.build).evaluate().length,
              asked: backend.earlierUnitsRead.length,
            ),
            (bars: 1, asked: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Sync v2, with Night sync built in the evening before, its state open, its older units not read, '
    'when the wheel turns the day back to where that evening and its older units both show, '
    'then the words for them stand before the bar of Night sync (S924).',
    (tester) async {
      final backend = olderBackend(
        leavesOutOlder(more: [nightUnit]),
        older: [olderUnit],
      );
      final held = holdOlder(backend);
      await _open(tester, backend);
      await failOlder(tester, held);

      // The last 4 hours, 22 hours back.
      await turnWheel(
        tester,
        tester.getCenter(barOf('Batch uploads', TodayWork.wait)),
        -tester.getSize(find.byKey(TodayAndNext.dayOf('implementer'))).width *
            22 /
            4,
      );
      await letMotionEnd(tester);

      expect(
        tester.getRect(olderFailedWords).right,
        lessThan(tester.getRect(barOf('Night sync', TodayWork.build)).left),
      );
    },
  );

  testWidgets(
    "Given Sync v2's state open, Quick sync alone left out of it, landed in 6 minutes a day ago, and not read, "
    'when the wheel turns the day back as far as it goes, and the words for it are clicked, '
    'then Quick sync stands there (S924).',
    (tester) async {
      final backend = olderBackend(
        leavesOutOlder(since: quickUnit.steps.first.at),
        older: [quickUnit],
      );
      final held = holdOlder(backend);
      await _open(tester, backend);
      await failOlder(tester, held);
      await turnToTheOldest(tester);

      backend.earlierUnitsHeld = null;
      await tapAndLetEnd(tester, olderFailedWords);

      expect(barOf('Quick sync', TodayWork.build), findsOneWidget);
    },
  );

  group(
    "Given Sync v2's state open as it was kept, Newer sync over within its day, and its server slow to read its older units,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = olderBackend(
          leavesOutOlder(more: [newerUnit]),
          older: [olderUnit],
        ),
      );

      /// Opens its state, the reading of its older units held until what
      /// this gives completes.
      Future<Completer<void>> openHeld(WidgetTester tester) async {
        final first = holdOlder(backend);
        await _open(tester, backend);
        return first;
      }

      /// The state comes whole, Newer sync's day past, the units it leaves
      /// out now not read yet.
      Future<void> comeWithoutNewerSync(WidgetTester tester) async {
        holdOlder(backend);
        backend.tellState(StatePage.syncV2.id, leavesOutOlder(mark: 'two'));
        await deliver(tester);
      }

      testWidgets('when its state comes without Newer sync, its day past, '
          'then Newer sync stays on the day (S924).', (tester) async {
        await openHeld(tester);

        await comeWithoutNewerSync(tester);
        await turnToTheOldest(tester);

        expect(barOf('Newer sync', TodayWork.build), findsOneWidget);
      });

      testWidgets(
        'when its state comes without Newer sync, its day past, and then the answer asked for before, '
        'then Newer sync stays on the day, over still bars (S924).',
        (tester) async {
          final first = await openHeld(tester);

          await comeWithoutNewerSync(tester);
          first.complete();
          await deliver(tester);
          await turnToTheOldest(tester);

          expect(
            (
              newer: barOf('Newer sync', TodayWork.build).evaluate().length,
              still: _stillBars.evaluate().length,
            ),
            (newer: 1, still: 1),
          );
        },
      );

      testWidgets(
        'when it is closed, its state comes without Newer sync, its day past, and then the answer asked for before, and it is opened again, '
        'then Newer sync stays on the day (S924).',
        (tester) async {
          final first = await openHeld(tester);
          await tapAndLetEnd(tester, stateStrip);

          await comeWithoutNewerSync(tester);
          first.complete();
          await deliver(tester);
          await openState(tester);
          await turnToTheOldest(tester);

          expect(barOf('Newer sync', TodayWork.build), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Sync v2's state open at its oldest, Older sync read, and Newer sync added and landed while its server was away,",
    () {
      late FakeBackend backend;

      setUp(() => backend = olderBackend(leavesOutOlder(), older: [olderUnit]));

      /// Opens it, and has its state come whole, leaving Newer sync out too,
      /// their reading held until what this gives completes.
      Future<Completer<void>> openAndComeBack(WidgetTester tester) async {
        await _open(tester, backend);
        await turnToTheOldest(tester);
        final again = holdOlder(backend);
        backend
          ..earlierUnitsOf[StatePage.syncV2.id] = [olderUnit, newerUnit]
          ..tellState(StatePage.syncV2.id, leavesOutOlder(mark: 'two'));
        await deliver(tester);
        return again;
      }

      testWidgets(
        "when its older units can't be read again, "
        'then Older sync stays, over still bars and the words that say so (S924).',
        (tester) async {
          final again = await openAndComeBack(tester);

          await failOlder(tester, again);

          expect(
            (
              older: barOf('Older sync', TodayWork.build).evaluate().length,
              still: _stillBars.evaluate().length,
              words: olderFailedWords.evaluate().length,
            ),
            (older: 1, still: 1, words: 1),
          );
        },
      );

      testWidgets(
        "when its older units can't be read again, and the words that say so are clicked, "
        'then Newer sync stands there, and no still bar (S924).',
        (tester) async {
          final again = await openAndComeBack(tester);
          await failOlder(tester, again);

          backend.earlierUnitsHeld = null;
          await tapAndLetEnd(tester, olderFailedWords);

          expect(
            (
              newer: barOf('Newer sync', TodayWork.build).evaluate().length,
              still: _stillBars.evaluate().length,
            ),
            (newer: 1, still: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's state open, its older units read, Newer sync over within the day, "
    "when its state comes whole again without Newer sync, its day past, and the server hasn't read them again yet, "
    'then Newer sync stays on the day (S924).',
    (tester) async {
      final backend = olderBackend(
        leavesOutOlder(more: [newerUnit]),
        older: [olderUnit],
      );
      await _open(tester, backend);
      holdOlder(backend);
      backend.tellState(StatePage.syncV2.id, leavesOutOlder(mark: 'two'));
      await deliver(tester);

      await turnToTheOldest(tester);

      expect(
        (
          bars: barOf('Newer sync', TodayWork.build).evaluate().length,
          asked: backend.earlierUnitsRead.length,
        ),
        (bars: 1, asked: 2),
      );
    },
  );

  testWidgets("Given Sync v2's state open, its older units read, "
      'when its state comes whole again, its older units as they were, '
      'then they are not read again (S924).', (tester) async {
    final backend = olderBackend(leavesOutOlder(), older: [olderUnit]);
    await _open(tester, backend);

    backend.tellState(StatePage.syncV2.id, leavesOutOlder(more: [newerUnit]));
    await deliver(tester);
    await letMotionEnd(tester);

    expect(backend.earlierUnitsRead, [StatePage.syncV2.id]);
  });

  testWidgets('Given Sync v2 on a server from before it left any unit out, '
      'when its state opens, '
      'then nothing more is asked for, and no still bar stands (S924).', (
    tester,
  ) async {
    final backend = StatePage.backend(state: StatePage.today);

    await _open(tester, backend);

    expect(
      (
        asked: backend.earlierUnitsRead.length,
        bars: _stillBars.evaluate().length,
      ),
      (asked: 0, bars: 0),
    );
  });

  test('Given Newer sync, the second unit its team added, '
      'when the first, Older sync, comes beside it, '
      'then Newer sync keeps its colour (S924).', () {
    final recent = leavesOutOlder(more: [newerUnit]);
    final alone = TodayTeam.of(recent).colourOf(newerUnit, Palette.light);

    final beside = TodayTeam.of(
      recent.withEarlier([olderUnit]),
    ).colourOf(newerUnit, Palette.light);

    expect(beside, alone);
  });

  test(
    "Given a state with Newer sync landed, and its older units read a moment before, Newer sync's land not in them yet, "
    'when both are drawn as one, '
    'then Newer sync is there once, landed (S924).',
    () {
      final before = StateUnit(
        name: newerUnit.name,
        title: newerUnit.title,
        kind: newerUnit.kind,
        member: newerUnit.member,
        status: UnitStatus.passed,
        place: 0,
        turn: newerUnit.turn,
      );

      final week = leavesOutOlder(
        more: [newerUnit],
      ).withEarlier([olderUnit, before]);

      expect(
        [
          for (final unit in week.units)
            if (unit.item == 'older-item' || unit.name == newerUnit.name)
              '${unit.name} ${unit.status.name}',
        ],
        ['A0 landed', 'A00 landed'],
      );
    },
  );
}
