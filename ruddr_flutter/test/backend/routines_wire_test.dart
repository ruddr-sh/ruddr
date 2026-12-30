import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/wire_fixtures.dart' show retryFixRow;
import 'server_backend_test.dart' show backendOver;

// A chat's routines on the wire (S682; A477): a project's, whole, then each
// that changes or goes; the switch, Delete and Undo; and their lines in the
// thread.

/// harbor's id on the server.
const harbor = 3;

/// Ship 2.1's chat's id on the server.
const ship = 7;

/// [routines], each its name, its words and whether it's on.
List<(String, String, bool)> told(List<Routine> routines) => [
  for (final routine in routines) (routine.name, routine.runs, routine.active),
];

void main() {
  group("Given the server telling harbor's routines, The slow tests alone,", () {
    late FakeApi api;
    late Heard<List<Routine>> routines;

    setUp(() async {
      api = FakeApi();
      routines = Heard(backendOver(api).watchRoutines(const ProjectId(harbor)));
      await pumpEventQueue();
      api.routineStreams[harbor]!.last.add(
        wire.RoutinesEvent(
          kind: wire.RoutinesEventKind.snapshot,
          routines: [
            wire.Routine(
              id: 1,
              chatId: 7,
              name: 'The slow tests',
              instructions: 'Run the slow tests, and say what fails.',
              runs: 'Every day at 02:00',
              nextAt: DateTime.utc(2026, 11, 7, 5),
              active: true,
            ),
          ],
        ),
      );
      await pumpEventQueue();
    });

    test(
      'when they come, '
      "then the app has it with its chat, its instructions, its words and its next run.",
      () {
        expect(routines.said.single, [
          Routine(
            id: const RoutineId(1),
            chat: const ChatId(7),
            name: 'The slow tests',
            instructions: 'Run the slow tests, and say what fails.',
            runs: 'Every day at 02:00',
            nextAt: DateTime.utc(2026, 11, 7, 5),
          ),
        ]);
      },
    );

    test('when one with no words for its times comes, '
        'then it goes after the first, with none.', () async {
      api.routineStreams[harbor]!.last.add(
        wire.RoutinesEvent(
          kind: wire.RoutinesEventKind.changed,
          routine: wire.Routine(
            id: 2,
            chatId: 7,
            name: "The relays' night",
            instructions: 'Read what failed.',
            nextAt: DateTime.utc(2026, 11, 7, 11),
            active: true,
          ),
        ),
      );
      await pumpEventQueue();

      expect(told(routines.said.last), [
        ('The slow tests', 'Every day at 02:00', true),
        ("The relays' night", '', true),
      ]);
    });

    test('when one comes with its days and its times apart, '
        'then the app has them so, beside its words.', () async {
      api.routineStreams[harbor]!.last.add(
        wire.RoutinesEvent(
          kind: wire.RoutinesEventKind.changed,
          routine: wire.Routine(
            id: 1,
            chatId: 7,
            name: 'The slow tests',
            instructions: 'Run the slow tests, and say what fails.',
            runs: 'Every day at 02:00 and 14:30',
            days: 'Every day',
            times: [120, 870],
            nextAt: DateTime.utc(2026, 11, 7, 5),
            active: true,
          ),
        ),
      );
      await pumpEventQueue();

      final routine = routines.said.last.single;
      expect(routine.runs, 'Every day at 02:00 and 14:30');
      expect(routine.times, const RoutineTimes('Every day', [120, 870]));
    });

    test('when it goes off, '
        'then it stays in its place, off, with no next run.', () async {
      api.routineStreams[harbor]!.last.add(
        wire.RoutinesEvent(
          kind: wire.RoutinesEventKind.changed,
          routine: wire.Routine(
            id: 1,
            chatId: 7,
            name: 'The slow tests',
            instructions: 'Run the slow tests, and say what fails.',
            runs: 'Every day at 02:00',
            active: false,
          ),
        ),
      );
      await pumpEventQueue();

      expect(told(routines.said.last), [
        ('The slow tests', 'Every day at 02:00', false),
      ]);
      expect(routines.said.last.single.nextAt, isNull);
    });

    test('when its agent has it start fresh at each run, '
        'then the app has it so.', () async {
      api.routineStreams[harbor]!.last.add(
        wire.RoutinesEvent(
          kind: wire.RoutinesEventKind.changed,
          routine: wire.Routine(
            id: 1,
            chatId: 7,
            name: 'The slow tests',
            instructions: 'Run the slow tests, and say what fails.',
            runs: 'Every day at 02:00',
            active: true,
            startsFresh: true,
          ),
        ),
      );
      await pumpEventQueue();

      expect(routines.said.last.single.startsFresh, isTrue);
    });

    test('when it is deleted, '
        'then the app has none.', () async {
      api.routineStreams[harbor]!.last.add(
        wire.RoutinesEvent(kind: wire.RoutinesEventKind.removed, routineId: 1),
      );
      await pumpEventQueue();

      expect(routines.said.last, isEmpty);
    });
  });

  group(
    "Given the server telling what goes with Ship 2.1's chat, The slow tests alone,",
    () {
      late FakeApi api;
      late Heard<List<Routine>?> going;

      setUp(() async {
        api = FakeApi();
        going = Heard(backendOver(api).watchRoutinesWith(const ChatId(ship)));
        await pumpEventQueue();
        api.routinesWithStreams[ship]!.last.add(
          wire.RoutinesEvent(
            kind: wire.RoutinesEventKind.snapshot,
            routines: [
              wire.Routine(
                id: 1,
                chatId: ship,
                name: 'The slow tests',
                instructions: 'Run the slow tests, and say what fails.',
                runs: 'Every day at 02:00',
                active: false,
              ),
            ],
          ),
        );
        await pumpEventQueue();
      });

      test('when its agent sets another, '
          'then both go with it, in the order they were set.', () async {
        api.routinesWithStreams[ship]!.last.add(
          wire.RoutinesEvent(
            kind: wire.RoutinesEventKind.changed,
            routine: wire.Routine(
              id: 2,
              chatId: ship,
              name: "The relays' night",
              instructions: 'Read what failed.',
              runs: 'Every day at 08:00',
              active: true,
            ),
          ),
        );
        await pumpEventQueue();

        expect(told(going.said.last!), [
          ('The slow tests', 'Every day at 02:00', false),
          ("The relays' night", 'Every day at 08:00', true),
        ]);
      });

      test('when its agent drops it, '
          'then nothing goes with it.', () async {
        api.routinesWithStreams[ship]!.last.add(
          wire.RoutinesEvent(
            kind: wire.RoutinesEventKind.removed,
            routineId: 1,
          ),
        );
        await pumpEventQueue();

        expect(going.said.last, isEmpty);
      });
    },
  );

  test("Given a server from before it could say what goes with a chat, "
      'when that is watched, '
      "then the app hears once that it can't, and asks no more.", () async {
    final api = FakeApi();
    final going = Heard(backendOver(api).watchRoutinesWith(const ChatId(ship)));
    await pumpEventQueue();

    api.routinesWithStreams[ship]!.last.add(null);
    unawaited(api.routinesWithStreams[ship]!.last.close());
    await pumpEventQueue();

    expect(going.said, [null]);
    expect(api.routinesWithStreams[ship], hasLength(1));
  });

  test('Given chats in no project, '
      'when their routines are watched, '
      'then the server is asked for those of no project.', () async {
    final api = FakeApi();

    Heard(backendOver(api).watchRoutines(null));
    await pumpEventQueue();

    expect(api.routineStreams.keys, [null]);
  });

  test('Given a server that refuses the routines of a project gone, '
      'when they are watched, '
      "then they end as a refusal in the server's words.", () async {
    final api = FakeApi();
    final watched = backendOver(api).watchRoutines(const ProjectId(harbor));
    final ended = expectLater(
      watched,
      emitsError(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'This project is gone.',
        ),
      ),
    );
    await pumpEventQueue();

    api.routineStreams[harbor]!.last.addError(
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'This project is gone.',
      ),
    );

    await ended;
  });

  group('Given a routine on the server,', () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test('when you turn it off, '
        'then the server is asked to.', () async {
      await backendOver(
        api,
      ).setRoutineActive(const RoutineId(1), active: false);

      expect(api.calls.last, ['setRoutineActive', 1, false]);
    });

    test('when you delete it, then undo it, '
        'then the server is asked for each in turn.', () async {
      final backend = backendOver(api);

      await backend.deleteRoutine(const RoutineId(1));
      await backend.undeleteRoutine(const RoutineId(1));

      expect(api.calls, [
        ['deleteRoutine', 1],
        ['undeleteRoutine', 1],
      ]);
    });
  });

  test("Given a chat's row that says it has a routine, "
      'when the app maps it, '
      'then the chat has one from its first frame.', () {
    final row = retryFixRow().copyWith(hasRoutines: true);

    final chat = chatOf(row);

    expect(chat.hasRoutines, isTrue);
  });

  test('Given a routine you turned off, '
      'when its line comes, '
      'then the thread has it as yours, with its name.', () {
    final item = wire.ChatItem(
      id: 'routine:4',
      at: DateTime.utc(2026, 11, 3, 12),
      kind: wire.ChatItemKind.routine,
      queued: false,
      truncated: false,
      running: false,
      routine: wire.RoutineLine(
        name: 'The slow tests',
        step: wire.RoutineStep.turnedOff,
        by: wire.GoalActor.you,
      ),
    );

    final line = itemOf(item);

    expect(
      line,
      isA<RoutineLine>()
          .having((line) => line.name, 'name', 'The slow tests')
          .having((line) => line.step, 'step', RoutineStep.off)
          .having((line) => line.yours, 'yours', isTrue),
    );
  });

  test('Given a step of a routine from a later server, '
      'when its line comes, '
      'then the thread leaves it out.', () {
    final item = wire.ChatItem(
      id: 'routine:5',
      at: DateTime.utc(2026, 11, 3, 12),
      kind: wire.ChatItemKind.routine,
      queued: false,
      truncated: false,
      running: false,
      routine: wire.RoutineLine(
        name: 'The slow tests',
        step: wire.RoutineStep.unknown,
      ),
    );

    final line = itemOf(item);

    expect(line, isNull);
  });

  test('Given a run that was due while the PC was off, '
      'when it comes, '
      'then the thread has its name, its time and when it was due.', () {
    final item = wire.ChatItem(
      id: 'run-1',
      at: DateTime.utc(2026, 11, 2, 11, 12),
      kind: wire.ChatItemKind.routineRun,
      queued: false,
      truncated: false,
      running: false,
      text: 'Run the slow tests, and say what fails.',
      routine: wire.RoutineLine(
        name: 'The slow tests',
        dueAt: DateTime.utc(2026, 11, 1, 5),
      ),
    );

    final run = itemOf(item);

    expect(
      run,
      isA<RoutineRun>()
          .having((run) => run.name, 'name', 'The slow tests')
          .having((run) => run.at, 'at', DateTime.utc(2026, 11, 2, 11, 12))
          .having((run) => run.dueAt, 'dueAt', DateTime.utc(2026, 11, 1, 5)),
    );
  });
}
