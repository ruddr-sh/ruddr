import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart'
    show TodayAndNext, TodayWork;

import 'app.dart' show deliver, turnWheel;
import 'state_page_fixtures.dart';
import 'state_strip.dart';

// The week's older units, which a coordinator's state leaves out and its panel
// reads as it opens (S924; A697), as the tests of both devices have them.

/// Unit A0, titled Older sync, built and landed on 12 November, two days
/// before the page's day, the first its team added.
final olderUnit = _landed('A0', 'Older sync', from: _at(12, 14), turn: 0);

/// Unit A00, titled Newer sync, built as [olderUnit] was done, the second.
final newerUnit = _landed('A00', 'Newer sync', from: _at(12, 15), turn: 1);

/// Unit A01, titled Night sync, built from 20:00 on 13 November, in the
/// evening before the page's, so that it's within its last day.
final nightUnit = _landed('A01', 'Night sync', from: _at(13, 20), turn: 1);

/// Unit A02, titled Quick sync, built and landed in the 6 minutes from 18:44
/// on 13 November, a day and a minute before the page's 18:51.
final quickUnit = _landed(
  'A02',
  'Quick sync',
  from: _at(13, 18, 44),
  each: const Duration(minutes: 2),
  turn: 0,
);

DateTime _at(int day, int hour, [int minute = 0]) =>
    DateTime(2026, 11, day, hour, minute);

/// A unit added and started at [from], done, passed and landed [each] after
/// the step before.
StateUnit _landed(
  String name,
  String title, {
  required DateTime from,
  Duration each = const Duration(hours: 1),
  required int turn,
}) {
  UnitStep step(UnitStepKind kind, int after, String by) =>
      UnitStep(at: from.add(each * after), kind: kind, by: by);
  return StateUnit(
    name: name,
    title: title,
    kind: StateKind.feature,
    member: 'implementer',
    reviewer: 'reviewer',
    status: UnitStatus.landed,
    place: 0,
    turn: turn,
    item: 'older-item',
    steps: [
      step(UnitStepKind.added, 0, 'coordinator'),
      step(UnitStepKind.started, 0, 'implementer'),
      step(UnitStepKind.done, 1, 'implementer'),
      step(UnitStepKind.passed, 2, 'reviewer'),
      step(UnitStepKind.landed, 3, 'ruddr'),
    ],
  );
}

/// [unit] with its [turn] among those its team added.
StateUnit _withTurn(StateUnit unit, int turn) => StateUnit(
  name: unit.name,
  title: unit.title,
  kind: unit.kind,
  member: unit.member,
  reviewer: unit.reviewer,
  status: unit.status,
  place: unit.place,
  turn: turn,
  item: unit.item,
  steps: unit.steps,
);

/// Sync v2's state as [StatePage.today] has it, its units added after
/// [newerUnit], with [more] before them, saying that it left out what its
/// team did since [since], or 12 November at 13:00, as [mark] marks it.
StateView leavesOutOlder({
  List<StateUnit> more = const [],
  String mark = 'one',
  DateTime? since,
}) => StateView(
  blocks: StatePage.today.blocks,
  units: [
    ...more,
    for (final (at, unit) in StatePage.today.units.indexed)
      _withTurn(unit, 2 + at),
  ],
  seenAt: StatePage.today.seenAt,
  closedAt: StatePage.today.closedAt,
  earlier: EarlierUnits(
    mark: mark,
    since: since ?? _at(12, 13),
    items: {'older-item'},
  ),
);

/// A server with Sync v2's [state], which holds [older], the week's units
/// it left out.
FakeBackend olderBackend(StateView state, {required List<StateUnit> older}) =>
    StatePage.backend(state: state)
      ..earlierUnitsOf[StatePage.syncV2.id] = older;

/// Holds each reading of [backend]'s older units on its way, for as long as
/// the test runs or until it completes, as a slow server does, failed where
/// it fails: made in the test's own zone, where its frames run.
Completer<void> holdOlder(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.earlierUnitsHeld = held.future;
  return held;
}

/// Swipes Sync v2's day on the phone back to its oldest hour, by the
/// implementer's lane, and lets it stand there. A finger takes the day no
/// further than across itself, less than the 4 hours it shows, so its two
/// days and more take a swipe after another.
Future<void> swipeToTheOldest(WidgetTester tester) async {
  final day = tester.getRect(find.byKey(TodayAndNext.dayOf('implementer')));
  for (var swipe = 0; swipe < 24; swipe++) {
    await tester.dragFrom(
      day.centerLeft + const Offset(1, 0),
      Offset(day.width, 0),
    );
    await tester.pump();
  }
  await letMotionEnd(tester);
}

/// Turns the wheel over Sync v2's day, as far back as it goes, and lets the
/// day glide there.
Future<void> turnToTheOldest(WidgetTester tester) async {
  await turnWheel(
    tester,
    tester.getCenter(barOf('Batch uploads', TodayWork.wait)),
    -24000,
  );
  await letMotionEnd(tester);
}

/// The words that say why the older units couldn't be read, and read them
/// again.
final olderFailedWords = inToday(
  find.textContaining("Couldn't read the older units", findRichText: true),
);

/// Fails the reading of the older units that [held] holds, as the server
/// refuses it.
Future<void> failOlder(WidgetTester tester, Completer<void> held) async {
  held.completeError(
    const Refused("The week's units couldn't be read.", passes: true),
  );
  await deliver(tester);
  await letMotionEnd(tester);
}
