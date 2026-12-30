import 'package:ruddr_server/src/agents/agent_machine.dart' show Pausing;
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// `ruddr wake rest` on an agent that Resume all leaves at rest with no process
/// (S884): it's at rest, for whoever asks then or asked before; one a pause
/// holds isn't yet.
void main() {
  withServerpod(
    'A wake on the rest of an agent left at rest with no process',
    (sessionBuilder, _) {
      late UnitWorld world;
      late Pauses pauses;
      late Teammate coordinator;
      late Teammate implementer;
      late Teammate reviewer;

      /// A coordinator at rest, its server-implementer at work and its
      /// server-reviewer at rest (mechanics only).
      Future<void> teamAtWork() async {
        world = await UnitWorld.start(sessionBuilder, team: quietTeam);
        pauses = world.pausesNow();
        coordinator = await world.coordinator();
        // Its session is named, as an agent's told anything is.
        await world.firstTurnEnds(coordinator);
        implementer = await world.member(
          coordinator,
          'implementer',
          name: 'server-implementer',
        );
        reviewer = await world.member(
          coordinator,
          'reviewer',
          name: 'server-reviewer',
        );
        // Its implementer's rest is told it, and it takes that line: a pause
        // waits for one typed and not taken yet (S853).
        await world.watchWith(
          coordinator,
          'server-implementer rests with no unit',
        );
        await world.endTurn(coordinator);
        await world.status(implementer, 'working');
      }

      /// The implementer's turn ends by itself once its pause waits for that,
      /// which takes it as its transcript says so (mechanics only).
      Future<void> endsItsTurn() async {
        await until(
          () =>
              world.chats.agents.recordOf(implementer.chatId)?.stand is Pausing,
          what: 'its pause under way',
        );
        await world.endTurn(implementer);
        await world.untilPaused(implementer);
      }

      /// You resume the coordinator by itself, which is ready again, on the
      /// terminal it came back on (mechanics only).
      Future<void> coordinatorBack() async {
        await world.untilPaused(coordinator);
        await world.chats.agents.resume(coordinator.chatId);
        coordinator = (
          agent: await world.chats.readyBack(coordinator.chatId),
          chatId: coordinator.chatId,
          token: coordinator.token,
        );
      }

      /// Waits until [agent] is at rest with no process (mechanics only).
      Future<void> untilAsleep(Teammate agent) => until(
        () => world.chats.agents.asleep(agent.chatId),
        what: 'it at rest with no process',
      );

      /// The lines typed into the coordinator that a wake of its wrote.
      List<String> wakeLines() => [
        for (final lines in world.watchesOf(coordinator))
          for (final line in lines)
            if (line.startsWith('wake w')) line,
      ];

      group(
        'Given the coordinator\'s ask to be woken once server-implementer rests, whose turn then ends by itself under Pause all,',
        () {
          late String asked;

          setUp(() async {
            await teamAtWork();
            asked = await world.wakes.rest(
              coordinator.token,
              'server-implementer',
            );
            final pulled = pauses.pauseAll();
            await endsItsTurn();
            await untilDone(pulled, 'Pause all');
            await coordinatorBack();
          });

          test(
            'when Pause all still holds it, '
            'then the wake waits.',
            () async {
              final listed = await world.wakes.list(coordinator.token);

              expect([listed, ...wakeLines()], [asked]);
            },
          );

          test(
            'when you pull Resume all, '
            'then the coordinator is told once that server-implementer rests.',
            () async {
              await pauses.resumeAll();
              await world.watchWith(coordinator, 'wake w');
              await untilAsleep(implementer);
              final listed = await world.wakes.list(coordinator.token);

              expect(
                [...wakeLines(), listed],
                [
                  'wake ${asked.split(' · ').first} · server-implementer rests',
                  'no wakes asked',
                ],
              );
            },
          );

          test(
            'when the server restarts, and finds server-implementer left at rest by Resume all meanwhile, '
            'then the coordinator is told once that server-implementer rests.',
            () async {
              await world.restart(
                whileDown: () async {
                  await pauses.resumeAll();
                  await untilAsleep(implementer);
                },
              );
              await world.watchWith(coordinator, 'wake w');

              expect(wakeLines(), [
                'wake ${asked.split(' · ').first} · server-implementer rests',
              ]);
            },
          );
        },
      );

      test(
        'Given server-implementer left at rest with no process by Resume all, '
        'when the coordinator asks to be woken once it rests, '
        'then it answers that server-implementer rests now, and keeps nothing.',
        () async {
          await teamAtWork();
          final pulled = pauses.pauseAll();
          await endsItsTurn();
          await untilDone(pulled, 'Pause all');
          await coordinatorBack();
          await pauses.resumeAll();
          await untilAsleep(implementer);

          final asked = await world.wakes.rest(
            coordinator.token,
            'server-implementer',
          );
          final listed = await world.wakes.list(coordinator.token);

          expect(
            [asked, listed],
            ['server-implementer rests now', 'no wakes asked'],
          );
        },
      );

      test(
        'Given the coordinator\'s ask to be woken once server-implementer rests, which you paused by itself as its turn ended, '
        'when Pause all and Resume all leave server-reviewer at rest with no process, '
        'then the wake waits.',
        () async {
          await teamAtWork();
          final asked = await world.wakes.rest(
            coordinator.token,
            'server-implementer',
          );
          final paused = pauses.pause(implementer.chatId);
          await endsItsTurn();
          await untilDone(paused, 'its pause');

          await pauses.pauseAll();
          await coordinatorBack();
          await pauses.resumeAll();
          await untilAsleep(reviewer);
          final listed = await world.wakes.list(coordinator.token);

          expect([listed, ...wakeLines()], [asked]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
