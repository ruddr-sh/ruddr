import 'package:ruddr_server/src/chats/limit_rules.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscription_room.dart';
import 'package:test/test.dart';

/// The rules of a chat a usage limit holds (S219; subscriptions.md, The
/// switch, at the limit; the limits page's `#rules`): X is where it runs,
/// Y the first other subscription that takes it, in the order its rooms
/// come, the one whose week resets first first (limits/p2 A). Main has no
/// five-hour window, as the owner's account reads; Second has both, as on
/// 2026-11-27.
void main() {
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final weekBack = DateTime.utc(2026, 11, 30, 14);
  final secondWeekBack = DateTime.utc(2026, 11, 29, 4);

  test(
    'Given Second, its five hours out and its week with room, and Main with room and no five-hour window, '
    'when a chat on Second meets its five hours, '
    'then it moves to Main now (rule 3).',
    () {
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: false),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: fiveHoursBack,
        rooms: rooms,
      );

      expect(hold, MovesNow(rooms.first));
    },
  );

  test(
    'Given Second, its five hours out and its week with room, and Main with room and a five-hour window of its own, '
    'when a chat on Second meets its five hours, '
    'then it waits for Second\'s five hours (rule 1).',
    () {
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: true),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: fiveHoursBack,
        rooms: rooms,
      );

      expect(
        hold,
        WaitsForItsReset(fiveHoursBack, UsageWindowKind.fiveHours),
      );
    },
  );

  test(
    'Given Second, its five hours out and its week with room, Main with a five-hour window, and Third, added after, with room and none, '
    'when a chat on Second meets its five hours, '
    'then it moves to Third, Main skipped for its five-hour window.',
    () {
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: true),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
        const Room(id: 3, name: 'Third', fiveHourWindow: false),
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: fiveHoursBack,
        rooms: rooms,
      );

      expect(hold, MovesNow(rooms.last));
    },
  );

  test(
    'Given Second, its five hours out and its week with room, and Main with no five-hour window but its week out, '
    'when a chat on Second meets its five hours, '
    'then it waits for Second\'s five hours, moving onto no week that is out (06:26).',
    () {
      final rooms = [
        Room(
          id: null,
          name: 'Main',
          weekOutUntil: weekBack,
          fiveHourWindow: false,
        ),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: fiveHoursBack,
        rooms: rooms,
      );

      expect(
        hold,
        WaitsForItsReset(fiveHoursBack, UsageWindowKind.fiveHours),
      );
    },
  );

  test(
    'Given Main, its week out, and Second with room, '
    'when a chat on Main meets its week, '
    'then it moves to Second now (rule 2).',
    () {
      final rooms = [
        Room(id: null, name: 'Main', weekOutUntil: weekBack),
        const Room(id: 2, name: 'Second', fiveHourWindow: true),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: rooms,
      );

      expect(hold, MovesNow(rooms.last));
    },
  );

  test(
    'Given Main, its week out, and Second with its week and its five hours out, '
    'when a chat on Main meets its week, '
    'then it moves to Second as Second\'s five hours reset (rule 2).',
    () {
      final rooms = [
        Room(id: null, name: 'Main', weekOutUntil: weekBack),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: rooms,
      );

      expect(hold, MovesAt(rooms.last, fiveHoursBack));
    },
  );

  test(
    'Given Main, its week out, Second, its week out, and Third, added after, with room, '
    'when a chat on Main meets its week, '
    'then it moves to Third, in Providers\' order.',
    () {
      final rooms = [
        Room(id: null, name: 'Main', weekOutUntil: weekBack),
        Room(id: 2, name: 'Second', weekOutUntil: secondWeekBack),
        const Room(id: 3, name: 'Third', fiveHourWindow: true),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: rooms,
      );

      expect(hold, MovesNow(rooms.last));
    },
  );

  test(
    'Given Main, its week out until Nov 30, and Second, its week out until Nov 29 at 04:00, '
    'when a chat on Main meets its week, '
    'then it waits for room until the first week known to reset, Second\'s (rule 4).',
    () {
      final rooms = [
        Room(id: null, name: 'Main', weekOutUntil: weekBack),
        Room(id: 2, name: 'Second', weekOutUntil: secondWeekBack),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: rooms,
      );

      expect(hold, WaitsForRoom(secondWeekBack));
    },
  );

  test(
    'Given Main, whose week ran out and has room again, and Second, its week out, '
    'when a chat on Main whose week ran out is decided again, '
    'then it goes on where it runs, moving nowhere (rule 7).',
    () {
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: false),
        Room(id: 2, name: 'Second', weekOutUntil: secondWeekBack),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: rooms,
      );

      expect(hold, const GoesOnHere());
    },
  );

  test(
    'Given Second, its five hours read out until 14:00, and Main with a five-hour window of its own, '
    'when a chat on Second meets its five hours, its limit naming 13:00, '
    'then it waits until 14:00, as Second\'s reading keeps them out past the reset its limit named.',
    () {
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: true),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: DateTime.utc(2026, 11, 27, 13),
        rooms: rooms,
      );

      expect(
        hold,
        WaitsForItsReset(fiveHoursBack, UsageWindowKind.fiveHours),
      );
    },
  );

  test(
    'Given Main, whose week ran out and is back, its five hours out until 14:00, and Second, its week out, '
    'when a chat on Main whose week ran out is decided again, '
    'then it waits for Main\'s five hours, as a five-hour limit of its own would.',
    () {
      final rooms = [
        Room(
          id: null,
          name: 'Main',
          fiveHoursOutUntil: fiveHoursBack,
          fiveHourWindow: true,
        ),
        Room(id: 2, name: 'Second', weekOutUntil: secondWeekBack),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: DateTime.utc(2026, 11, 27, 10),
        rooms: rooms,
      );

      expect(
        hold,
        WaitsForItsReset(fiveHoursBack, UsageWindowKind.fiveHours),
      );
    },
  );

  test(
    'Given Second, held out until 09:15 by a limit naming no window and no reset, and Main with room and no five-hour window, '
    'when a chat on Second meets it, '
    'then it waits where it runs until 09:15: a move waits for its window to be known.',
    () {
      final heldUntil = DateTime.utc(2026, 11, 27, 9, 15);
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: false),
        Room(id: 2, name: 'Second', outUntil: heldUntil, fiveHourWindow: true),
      ];

      final hold = decideLimit(on: 2, window: null, reset: null, rooms: rooms);

      expect(hold, WaitsForItsReset(heldUntil));
    },
  );

  group('Given a subscription whose windows read no reset a limit names,', () {
    test(
      'when its limit names no window, its reset 3 hours ahead, '
      'then its window is its five hours, by its reset\'s distance.',
      () {
        final window = limitWindow(
          labelled: null,
          room: _NoReadings(),
          on: 2,
          reset: DateTime.utc(2026, 11, 27, 14),
          at: DateTime.utc(2026, 11, 27, 11),
        );

        expect(window, UsageWindowKind.fiveHours);
      },
    );

    test(
      'when its limit names no window, its reset 3 days ahead, '
      'then its window is its week, by its reset\'s distance.',
      () {
        final window = limitWindow(
          labelled: null,
          room: _NoReadings(),
          on: 2,
          reset: DateTime.utc(2026, 11, 30, 14),
          at: DateTime.utc(2026, 11, 27, 11),
        );

        expect(window, UsageWindowKind.week);
      },
    );

    test(
      'when its limit labels its week, its reset 3 hours ahead, '
      'then its window is its week, as its line labels it.',
      () {
        final window = limitWindow(
          labelled: UsageWindowKind.week,
          room: _NoReadings(),
          on: 2,
          reset: DateTime.utc(2026, 11, 27, 14),
          at: DateTime.utc(2026, 11, 27, 11),
        );

        expect(window, UsageWindowKind.week);
      },
    );
  });

  test(
    'Given Second, its five hours out until 14:00 and its week out until Nov 29 at 04:00, and Main with room and no five-hour window, '
    'when a chat pinned to Second meets its five hours, '
    'then it waits where it runs until Nov 29 at 04:00, for Second\'s week, which holds it out longest.',
    () {
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: false),
        Room(
          id: 2,
          name: 'Second',
          fiveHoursOutUntil: fiveHoursBack,
          weekOutUntil: secondWeekBack,
          fiveHourWindow: true,
        ),
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: fiveHoursBack,
        rooms: rooms,
        pinned: true,
      );

      expect(hold, WaitsForItsReset(secondWeekBack, UsageWindowKind.week));
    },
  );

  test(
    'Given Second, its week out, Main with room, and Third with room, picked for the chat, '
    'when a chat on Second meets its week, '
    'then it moves to Third now, as picked, not to Main, which its rules would take.',
    () {
      const third = Room(id: 3, name: 'Third', fiveHourWindow: true);
      final rooms = [
        const Room(id: null, name: 'Main', fiveHourWindow: false),
        Room(
          id: 2,
          name: 'Second',
          weekOutUntil: secondWeekBack,
          fiveHourWindow: true,
        ),
        third,
      ];

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.week,
        reset: secondWeekBack,
        rooms: rooms,
        picked: third,
      );

      expect(hold, MovesNow(third));
    },
  );

  test(
    'Given Main, its week out until Nov 30, and Second with room, its token not confirmed yet, '
    'when a chat on Main meets its week, '
    'then it waits for room until Main\'s reset, never moved to Second (S779).',
    () {
      final rooms = [
        Room(id: null, name: 'Main', weekOutUntil: weekBack),
        const Room(id: 2, name: 'Second', confirmed: false),
      ];

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: rooms,
      );

      expect(hold, WaitsForRoom(weekBack));
    },
  );

  test(
    'Given Main, its week out until Nov 30, and Second with room, its token not confirmed yet, which you picked for the chat, '
    'when a chat on Main meets its week, '
    'then it moves to Second now, as you picked (S779).',
    () {
      const second = Room(id: 2, name: 'Second', confirmed: false);

      final hold = decideLimit(
        on: null,
        window: UsageWindowKind.week,
        reset: weekBack,
        rooms: [
          Room(id: null, name: 'Main', weekOutUntil: weekBack),
          second,
        ],
        picked: second,
      );

      expect(hold, const MovesNow(second));
    },
  );

  test(
    'Given Main with room and a five-hour window of its own, and Second removed since, '
    'when a chat whose process runs on Second meets its five hours, '
    'then it moves to Main now, never waiting for Second\'s (S779).',
    () {
      const main = Room(id: null, name: 'Main', fiveHourWindow: true);

      final hold = decideLimit(
        on: 2,
        window: UsageWindowKind.fiveHours,
        reset: fiveHoursBack,
        rooms: [main],
      );

      expect(hold, const MovesNow(main));
    },
  );

  test(
    'Given Main with room, and Second removed since, '
    'when a chat whose process runs on Second meets a limit naming neither its window nor its reset, '
    'then it moves to Main now (S779).',
    () {
      const main = Room(id: null, name: 'Main');

      final hold = decideLimit(
        on: 2,
        window: null,
        reset: null,
        rooms: [main],
      );

      expect(hold, const MovesNow(main));
    },
  );
}

/// A subscription's room whose windows read no reset: none matches a
/// limit's.
final class _NoReadings implements SubscriptionRoom {
  @override
  UsageWindowKind? windowOf(int? id, DateTime? resetsAt, {String? model}) =>
      null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
