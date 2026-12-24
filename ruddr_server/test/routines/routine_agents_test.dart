import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/routine_world.dart';

/// Every agent can set a routine (S682; routines.md, *Setting one*): Ruddr
/// keeps its time and types its instructions into each alike, one that
/// starts fresh into a session of its own (S705).
void main() {
  // Thursday, and the Sunday after it.
  final thursday = DateTime.utc(2026, 12, 24, 9);
  final sunday = DateTime.utc(2026, 12, 27, 10);

  withServerpod(
    'Each agent\'s routine',
    (builder, _) {
      late RoutineWorld world;

      setUp(() async {
        world = await RoutineWorld.start(builder, now: thursday);
      });

      test(
        'Given a resting Claude that set "The week\'s posts" for Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it is typed the instructions.',
        () async {
          final chat = await world.chat('s682-a', kind: AgentKind.claude);
          await world.routines.set(
            chat.token,
            'The week\'s posts',
            '0 10 * * 0',
            'Write the week\'s posts.',
          );

          await world.clockAt(sunday);
          await world.runsCome(chat.agentId, 1);

          expect(
            world.runsInto(chat.agentId).single.instructions,
            'Write the week\'s posts.',
          );
        },
      );

      test(
        'Given a resting Codex that set "The week\'s posts" for Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it is typed the instructions.',
        () async {
          final chat = await world.chat('s682-b', kind: AgentKind.codex);
          await world.routines.set(
            chat.token,
            'The week\'s posts',
            '0 10 * * 0',
            'Write the week\'s posts.',
          );

          await world.clockAt(sunday);
          await world.runsCome(chat.agentId, 1);

          expect(
            world.runsInto(chat.agentId).single.instructions,
            'Write the week\'s posts.',
          );
        },
      );

      test(
        'Given a resting Grok that set "The week\'s posts" for Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it is typed the instructions.',
        () async {
          final chat = await world.chat('s682-c', kind: AgentKind.grok);
          await world.routines.set(
            chat.token,
            'The week\'s posts',
            '0 10 * * 0',
            'Write the week\'s posts.',
          );

          await world.clockAt(sunday);
          await world.runsCome(chat.agentId, 1);

          expect(
            world.runsInto(chat.agentId).single.instructions,
            'Write the week\'s posts.',
          );
        },
      );

      test(
        'Given a resting Antigravity that set "The week\'s posts" for Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it is typed the instructions.',
        () async {
          final chat = await world.chat('s682-d', kind: AgentKind.antigravity);
          await world.routines.set(
            chat.token,
            'The week\'s posts',
            '0 10 * * 0',
            'Write the week\'s posts.',
          );

          await world.clockAt(sunday);
          await world.runsCome(chat.agentId, 1);

          expect(
            world.runsInto(chat.agentId).single.instructions,
            'Write the week\'s posts.',
          );
        },
      );

      test(
        'Given a resting Codex that set "The numbers" to start fresh on Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it starts fresh, and its new session is typed the instructions.',
        () async {
          final chat = await world.chat('s705-e', kind: AgentKind.codex);
          await world.routines.set(
            chat.token,
            'The numbers',
            '0 10 * * 0',
            'Read the numbers.',
            startsFresh: true,
          );

          await world.clockAt(sunday);
          final fresh = await world.fresh(chat, 's705-e-2');
          await world.runsCome(fresh.agentId, 1);

          expect(
            [
              world.runsInto(chat.agentId).length,
              world.runsInto(fresh.agentId).single.instructions,
              world.freshesOf(chat),
            ],
            [0, 'Read the numbers.', 1],
          );
        },
      );

      test(
        'Given a resting Grok that set "The numbers" to start fresh on Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it starts fresh, and its new session is typed the instructions.',
        () async {
          final chat = await world.chat('s705-f', kind: AgentKind.grok);
          await world.routines.set(
            chat.token,
            'The numbers',
            '0 10 * * 0',
            'Read the numbers.',
            startsFresh: true,
          );

          await world.clockAt(sunday);
          final fresh = await world.fresh(chat, 's705-f-2');
          await world.runsCome(fresh.agentId, 1);

          expect(
            [
              world.runsInto(chat.agentId).length,
              world.runsInto(fresh.agentId).single.instructions,
              world.freshesOf(chat),
            ],
            [0, 'Read the numbers.', 1],
          );
        },
      );

      test(
        'Given a resting Antigravity that set "The numbers" to start fresh on Sundays at 10:00, '
        'when Sunday comes to 10:00, '
        'then it starts fresh, and its new session is typed the instructions.',
        () async {
          final chat = await world.chat('s705-g', kind: AgentKind.antigravity);
          await world.routines.set(
            chat.token,
            'The numbers',
            '0 10 * * 0',
            'Read the numbers.',
            startsFresh: true,
          );

          await world.clockAt(sunday);
          final fresh = await world.fresh(chat, 's705-g-2');
          await world.runsCome(fresh.agentId, 1);

          expect(
            [
              world.runsInto(chat.agentId).length,
              world.runsInto(fresh.agentId).single.instructions,
              world.freshesOf(chat),
            ],
            [0, 'Read the numbers.', 1],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
