import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show fixtureLines;
import 'support/unit_world.dart';

/// A member's own runs in the background, such as its tests, are its work (S297,
/// S439), whatever hc says as its turn ends (S896): its next unit waits for
/// them, and so does whoever asked to be woken at its rest, till they end and the
/// turn that began is over. A Codex's end begins no turn of its, so its next unit
/// goes in beside one (S368); who waits for its rest waits for it all the same.
void main() {
  withServerpod(
    'A member whose own tests run past its turn',
    (sessionBuilder, _) {
      group(
        'Given a team whose server-implementer, a Claude with no unit, ended its turn with `dart test` running in the background, hc saying it rests, and whose light-implementer, with none, and server-reviewer rest,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate other;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            other = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.taskStarts(implementer, 'tests', command: 'dart test');
            await world.endTurn(implementer);
            await until(
              () => world.chats.agents
                  .backgroundRunning(implementer.chatId)
                  .isNotEmpty,
              what: 'its record to hold its tests',
            );
          });

          test(
            'when S79 is added for it, and then S80 for the light-implementer, which is handed it, '
            'then S79 waits.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              await world.units.add(
                coordinator.token,
                member: 'light-implementer',
                brief: briefOf('S80', 'The second'),
              );
              await world.watchWith(other, 'unit S80 is yours');

              expect(world.watchesOf(implementer), isEmpty);
            },
          );

          test(
            'when S79 is added for it, and its tests end, the turn their notice began over, '
            'then it is handed S79.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              await world.taskEnds(implementer, 'tests');
              final lines = await world.watchWith(
                implementer,
                'unit S79 is yours',
              );

              expect(lines.single, startsWith('unit S79 is yours: The first'));
            },
          );

          test(
            'when the coordinator asks to be woken once it rests, '
            'then it is told that it will be, as it doesn\'t rest yet.',
            () async {
              final asked = await world.wakes.rest(
                coordinator.token,
                'server-implementer',
              );

              expect(
                asked.split(' · ').skip(1),
                ['wakes you once server-implementer rests'],
              );
            },
          );

          test(
            'when the coordinator asks to be woken once it rests, and its tests end, the turn their notice began over, '
            'then the coordinator is told that it rests.',
            () async {
              final asked = await world.wakes.rest(
                coordinator.token,
                'server-implementer',
              );
              await world.taskEnds(implementer, 'tests');
              final lines = await world.watchWith(coordinator, 'wake w');

              expect(lines.where((line) => line.startsWith('wake w')), [
                'wake ${asked.split(' · ').first} · server-implementer rests',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose server-implementer, a Codex with no unit, ended its turn with `sleep 30; echo finished > done.txt` running (its kit\'s cell_left_running.jsonl), hc saying it rests, and whose server-reviewer rests,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late List<String> kit;

          setUp(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'implementer'},
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            kit = fixtureLines('codex/cell_left_running.jsonl');
            await world.recordedLines(implementer, [
              for (final line in [16, 18, 24, 26]) kit[line - 1],
            ]);
            await world.endTurn(implementer);
            await until(
              () => world.chats.agents
                  .backgroundRunning(implementer.chatId)
                  .isNotEmpty,
              what: 'its record to hold its command',
            );
          });

          test(
            'when S79 is added for it, '
            'then it is handed S79 beside the command (S368).',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              final lines = await world.watchWith(
                implementer,
                'unit S79 is yours',
              );

              expect(
                (
                  lines.single.startsWith('unit S79 is yours: The first'),
                  world.chats.agents
                      .backgroundRunning(implementer.chatId)
                      .length,
                ),
                (true, 1),
              );
            },
          );

          test(
            'when the coordinator asks to be woken once it rests, '
            'then it is told that it will be, as it doesn\'t rest yet.',
            () async {
              final asked = await world.wakes.rest(
                coordinator.token,
                'server-implementer',
              );

              expect(
                asked.split(' · ').skip(1),
                ['wakes you once server-implementer rests'],
              );
            },
          );

          test(
            'when the coordinator asks to be woken once it rests, and the command then ends (line 33), '
            'then the coordinator is told that it rests.',
            () async {
              final asked = await world.wakes.rest(
                coordinator.token,
                'server-implementer',
              );
              await world.recordedLines(implementer, [kit[32]]);
              final lines = await world.watchWith(coordinator, 'wake w');

              expect(lines.where((line) => line.startsWith('wake w')), [
                'wake ${asked.split(' · ').first} · server-implementer rests',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
