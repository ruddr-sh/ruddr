import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit is work for a member at rest that Pause all took (S783;
/// startup.md, The agents after a restart): one that waits for it brings it
/// back with Resume all, and one that comes once it stays at rest with no
/// process starts it. A member's question starts its coordinator the same
/// way. An agent with neither isn't started.
void main() {
  withServerpod(
    'A unit for a member at rest with no process',
    (sessionBuilder, _) {
      group(
        'Given a coordinator, its server-implementer and its server-reviewer, all at rest, paused by Pause all, and the coordinator, which you resumed by itself since,',
        () {
          late UnitWorld world;
          late Pauses pauses;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            pauses = world.pausesNow();
            coordinator = await world.coordinator();
            // It names its session, as an agent told anything does.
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
            await pauses.pauseAll();
            for (final agent in [coordinator, implementer, reviewer]) {
              await world.untilPaused(agent);
            }
            await world.chats.agents.resume(coordinator.chatId);
            await world.chats.readyBack(coordinator.chatId);
          });

          /// How many times hc was asked to run [agent] (mechanics only).
          int runsOf(Teammate agent) => world.chats.core.calls
              .where(
                (call) =>
                    call.$1 == 'terminal.run' &&
                    (call.$2['labels']! as Map)['ruddr.chat'] ==
                        '${agent.chatId}',
              )
              .length;

          /// Waits until each of [agents] is at rest with no process
          /// (mechanics only).
          Future<void> untilAsleep(List<Teammate> agents) => until(
            () => agents.every((it) => world.chats.agents.asleep(it.chatId)),
            what: 'them at rest with no process',
          );

          /// [agent] on the terminal it came back on, ready (mechanics only).
          Future<Teammate> back(Teammate agent) async => (
            agent: await world.chats.readyBack(agent.chatId),
            chatId: agent.chatId,
            token: agent.token,
          );

          test(
            'when S79 is added to the implementer and you pull Resume all, '
            'then the implementer starts and is told of S79, and the reviewer isn\'t started.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              await pauses.resumeAll();
              final line = await world.watchWith(
                await back(implementer),
                'unit S79 is yours',
              );
              await untilAsleep([reviewer]);

              expect(line.first, startsWith('unit S79 is yours'));
              expect(
                [runsOf(implementer), runsOf(reviewer)],
                [2, 1],
              );
            },
          );

          test(
            'when you pull Resume all, and S79 is then added to the implementer, '
            'then the implementer starts and is told of S79, and the reviewer isn\'t started.',
            () async {
              await pauses.resumeAll();
              await untilAsleep([implementer, reviewer]);
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              final line = await world.watchWith(
                await back(implementer),
                'unit S79 is yours',
              );

              expect(line.first, startsWith('unit S79 is yours'));
              expect(
                [runsOf(implementer), runsOf(reviewer)],
                [2, 1],
              );
            },
          );
        },
      );

      group(
        'Given S79 worked on by its server-implementer, which you resumed, and its coordinator at rest with no process, as Resume all left it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final pauses = world.pausesNow();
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
            // Its rest before S79 came wakes its coordinator, which took it.
            await world.watchWith(
              coordinator,
              'server-implementer rests with no unit',
            );
            await world.firstTurnEnds(coordinator);
            await world.status(coordinator, 'idle');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.endTurn(implementer);
            await pauses.pauseAll();
            await world.untilPaused(coordinator);
            await world.untilPaused(implementer);
            await pauses.resumeAll();
            await until(
              () => world.chats.agents.asleep(coordinator.chatId),
              what: 'the coordinator at rest with no process',
            );
            await world.chats.agents.resume(implementer.chatId);
            await world.chats.readyBack(implementer.chatId);
          });

          test(
            'when the implementer asks on S79 "May I touch docs/SPEC.md?", '
            'then the coordinator starts, and is asked it.',
            () async {
              await world.units.ask(
                implementer.token,
                'S79',
                'May I touch docs/SPEC.md?',
              );
              final line = await world.watchWith((
                agent: await world.chats.readyBack(coordinator.chatId),
                chatId: coordinator.chatId,
                token: coordinator.token,
              ), 'unit S79');

              expect(line, contains('May I touch docs/SPEC.md?'));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
