import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/routine.dart';

import 'fixtures.dart' show MadeUp;

// Routines of the made-up projects' chats, and a team's, for what goes with
// a chat as it's deleted (L620; routines.md, *When its chat goes*).

abstract final class TideRoutines {
  /// Ship 2.1's.
  static final report = Routine(
    id: const RoutineId(71),
    chat: MadeUp.ship.id,
    name: 'Tide report',
    instructions: 'Say when the tide turns today.',
    runs: 'Every day at 06:00',
    nextAt: DateTime(2026, 11, 7, 6),
  );

  /// Ship 2.1's other one, off.
  static final gaugesOff = Routine(
    id: const RoutineId(72),
    chat: MadeUp.ship.id,
    name: 'Gauge check',
    instructions: 'Read the gauges against the tables.',
    runs: 'Fridays at 18:00',
    active: false,
  );

  /// The tester's, a member of [coordinating]'s team.
  static final buoys = Routine(
    id: const RoutineId(73),
    chat: tester.id,
    name: 'Buoy count',
    instructions: 'Count the buoys the chart names.',
    runs: 'Mondays at 09:00',
    nextAt: DateTime(2026, 11, 9, 9),
  );

  /// Ship 2.1's of a name as long as the server takes, 80 characters, whose
  /// sentence takes lines more of Delete's question on both devices.
  static final longNamed = Routine(
    id: const RoutineId(77),
    chat: MadeUp.ship.id,
    name:
        'What moved in the tide tables and the harbor lights since the last '
        'release of it',
    instructions: 'Read the tables, and say what moved.',
    runs: 'Mondays at 08:00',
    nextAt: DateTime(2026, 11, 9, 8),
  );

  /// A chat's of the same project, on its own.
  static final lamps = Routine(
    id: const RoutineId(74),
    chat: lights.id,
    name: 'Lamp round',
    instructions: 'Say which lamps are out.',
    runs: 'Every day at 20:00',
    nextAt: DateTime(2026, 11, 6, 20),
  );

  /// Ship 2.1, archived this morning, its routines stopped with it.
  static final archivedShip = MadeUp.ship.copyWith(
    archivedAt: DateTime(2026, 11, 6, 9),
  );

  /// Ship 2.1 as the coordinator of a team of one, [tester].
  static final coordinating = MadeUp.ship.copyWith(
    members: [Member(chat: tester.id, name: 'tester')],
  );

  static final tester = Chat(
    id: const ChatId(75),
    name: 'Test 2.1',
    memberName: 'tester',
    coordinator: MadeUp.ship.id,
    project: MadeUp.tide.name,
    projectId: MadeUp.tide.id,
    palette: MadeUp.tide.palette,
    folder: MadeUp.tide.folder,
    latest: 'Every test passes.',
    latestAt: DateTime(2026, 11, 6, 14, 5),
    seed: 'ab78',
  );

  static final lights = Chat(
    id: const ChatId(76),
    name: 'Harbor lights',
    project: MadeUp.tide.name,
    projectId: MadeUp.tide.id,
    palette: MadeUp.tide.palette,
    folder: MadeUp.tide.folder,
    latest: 'Two lamps are out.',
    latestAt: DateTime(2026, 11, 6, 14),
    seed: 'ab90',
  );
}
