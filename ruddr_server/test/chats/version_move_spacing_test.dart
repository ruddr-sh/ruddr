import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_clock.dart';
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// Update all now moves every agent resting on an older Claude Code, a
/// minute apart, in the order their turns ended, those working at their
/// rest (S147; agents.md, Onto a new Claude Code or Codex); one that moves
/// for its own work waits for no minute (S782). Each group's clock is on a day of its own: the records of
/// the groups before it, which share its database, count their starts too.
void main() {
  withServerpod('Moves a minute apart', (builder, _) {
    /// Claude reporting [session] in [world], resting on its first turn.
    Future<AgentView> resting(PauseWorld world, String session) => claudeIn(
      world,
      session: session,
      replyModel: 'claude-opus-5-5',
      state: 'idle',
    );

    /// When each of [agents]' terminals ended, by [clock], as hc tells it:
    /// kept from now until the test or group ends.
    Map<String, DateTime> endsOf(
      PauseWorld world,
      FakeClock clock,
      List<AgentView> agents,
    ) {
      final ended = <String, DateTime>{};
      final ids = {for (final agent in agents) agent.id};
      final changes = world.agents.gateway.changes.listen((change) {
        if (change case HcChanged(:final terminal) || HcRemoved(:final terminal)
            when ids.contains(terminal.address) && !terminal.live) {
          ended.putIfAbsent(terminal.address, clock.now);
        }
      });
      addTearDown(changes.cancel);
      return ended;
    }

    group(
      'Given Claude "s147-behind-a" and "s147-behind-b" working on Claude Code 2.1.300 under launch 1, behind the launch, 2.1.330 found since, and the clock at 17:00,',
      () {
        late FakeClock clock;
        late PauseWorld world;
        late List<AgentView> agents;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 11, 22, 17));
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await PauseWorld.start(
            builder,
            relaunching: true,
            versions: await versionsOf(programs),
            moveClock: clock,
          );
          agents = [
            for (final session in ['s147-behind-a', 's147-behind-b'])
              await claudeIn(
                world,
                session: session,
                replyModel: 'claude-opus-5-5',
                state: 'working',
              ),
          ];
          for (final agent in agents) {
            world.terminals.label(agent.id, {'ruddr.launch': '1'});
          }
          programs.claude = '2.1.330 (Claude Code)';
          await world.versions!.read();
        });

        group(
          'when their turns end in that order, you Update all now, and the clock moves on to 17:01 as the second move waits,',
          () {
            late Map<String, DateTime> ended;
            late List<String?> launches;

            setUpAll(() async {
              ended = endsOf(world, clock, agents);
              for (final agent in agents) {
                await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
              }
              await world.versionMoves!.updateAll();
              final next = DateTime.utc(2026, 11, 22, 17, 1);
              await until(
                () => clock.waiting.contains(next),
                what: 'the second move to wait for $next',
              );
              clock.moveTo(next);
              await until(() => ended.length == 2, what: 'two moves');
              launches = [
                for (final agent in agents)
                  await world
                      .readyResumed(agent)
                      .then(
                        (back) => world
                            .agents
                            .gateway
                            .terminals[back.id]
                            ?.labels['ruddr.launch'],
                      ),
              ];
            });

            test(
              'then each was stopped a minute after the one before: at 17:00 and 17:01.',
              () {
                expect(
                  [for (final agent in agents) ended[agent.id]],
                  [
                    DateTime.utc(2026, 11, 22, 17),
                    DateTime.utc(2026, 11, 22, 17, 1),
                  ],
                );
              },
            );

            test('then each came back under the launch as it is now.', () {
              expect(launches, [
                '${LaunchRecipe.version}',
                '${LaunchRecipe.version}',
              ]);
            });
          },
        );
      },
    );

    group(
      'Given Claude "s147-a", "s147-b" and "s147-c", resting on Claude Code 2.1.300 since before 2.1.330 was found, Claude "s147-busy" working on it, and the clock at 17:00,',
      () {
        late FakeClock clock;
        late PauseWorld world;
        late List<AgentView> resters;
        late AgentView busy;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 11, 23, 17));
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await PauseWorld.start(
            builder,
            relaunching: true,
            versions: await versionsOf(programs),
            moveClock: clock,
          );
          resters = [
            await resting(world, 's147-a'),
            await resting(world, 's147-b'),
            await resting(world, 's147-c'),
          ];
          busy = await resting(world, 's147-busy');
          await world.status(busy.id, 'working');
          programs.claude = '2.1.330 (Claude Code)';
          await world.versions!.read();
        });

        group(
          'when you Update all now at 17:00, and the clock moves on a minute at a time as each next move waits,',
          () {
            late List<int> answered;
            late Map<String, DateTime> ended;

            setUpAll(() async {
              ended = endsOf(world, clock, [...resters, busy]);
              answered = await world.versionMoves!.updateAll();
              for (final minute in [1, 2]) {
                final next = DateTime.utc(2026, 11, 23, 17, minute);
                await until(
                  () => clock.waiting.contains(next),
                  what: 'the next move to wait for $next',
                );
                clock.moveTo(next);
              }
              await until(() => ended.length == 3, what: 'three moves');
            });

            test(
              'then it answers the three resting chats, in their order.',
              () {
                expect(answered, [for (final agent in resters) agent.chatId]);
              },
            );

            test(
              'then each resting one was stopped a minute after the one before: at 17:00, 17:01 and 17:02.',
              () {
                expect(
                  [for (final agent in resters) ended[agent.id]],
                  [
                    DateTime.utc(2026, 11, 23, 17),
                    DateTime.utc(2026, 11, 23, 17, 1),
                    DateTime.utc(2026, 11, 23, 17, 2),
                  ],
                );
              },
            );

            test('then "s147-busy" works on, not stopped.', () {
              expect(stopped(world, busy.id), isFalse);
            });
          },
        );
      },
    );

    group(
      'Given Claude "s147-later" working on Claude Code 2.1.300, 2.1.330 found since, and Update all now asked while it worked,',
      () {
        late PauseWorld world;
        late AgentView later;

        setUpAll(() async {
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await PauseWorld.start(
            builder,
            relaunching: true,
            versions: await versionsOf(programs),
            moveClock: FakeClock(DateTime.utc(2026, 11, 24, 17)),
          );
          later = await resting(world, 's147-later');
          await world.status(later.id, 'working');
          programs.claude = '2.1.330 (Claude Code)';
          await world.versions!.read();
          await world.versionMoves!.updateAll();
        });

        test(
          'when its turn ends, '
          'then it moves onto 2.1.330 at that rest.',
          () async {
            await turnEnds(world, later, replyModel: 'claude-opus-5-5');
            await until(() => stopped(world, later.id));

            expect(
              [
                for (final move in await VersionMove.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(later.chatId),
                ))
                  move.version,
              ],
              ['2.1.330'],
            );
          },
        );
      },
    );

    group(
      'Given Claude "s147-slow" and "s147-next", resting on Claude Code 2.1.300, 2.1.330 found since, the clock at 17:00, and hc slow to stop "s147-slow"\'s terminal,',
      () {
        late FakeClock clock;
        late PauseWorld world;
        late AgentView slow;
        late AgentView next;
        late Completer<void> stops;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 11, 25, 17));
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await PauseWorld.start(
            builder,
            relaunching: true,
            versions: await versionsOf(programs),
            moveClock: clock,
          );
          slow = await resting(world, 's147-slow');
          next = await resting(world, 's147-next');
          stops = Completer<void>();
          addTearDown(() {
            if (!stops.isCompleted) stops.complete();
          });
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.kill' && params['terminal'] == slow.id) {
              await stops.future;
            }
            return answer(method, params);
          };
          programs.claude = '2.1.330 (Claude Code)';
          await world.versions!.read();
        });

        group(
          'when their turns end in that order, you Update all now, the clock moves on to 17:03 while hc stops nothing, and hc then stops it,',
          () {
            late DateTime? started;

            setUpAll(() async {
              await turnEnds(world, slow, replyModel: 'claude-opus-5-5');
              await turnEnds(world, next, replyModel: 'claude-opus-5-5');
              await world.versionMoves!.updateAll();
              await until(
                () => world.agents.recordOf(next.chatId)?.admissible != null,
                what: 'the second move to be due',
              );
              clock.moveTo(DateTime.utc(2026, 11, 25, 17, 1));
              clock.moveTo(DateTime.utc(2026, 11, 25, 17, 3));
              stops.complete();
              await until(
                () => versionMoveOf(world, next)?.startedAt != null,
                what: 'the second move to start',
              );
              started = versionMoveOf(world, next)!.startedAt;
            });

            test(
              'then "s147-next"\'s move started as "s147-slow"\'s old terminal stopped, at 17:03, not at 17:01.',
              () {
                expect(started, DateTime.utc(2026, 11, 25, 17, 3));
              },
            );
          },
        );
      },
    );

    // Last, as its moves start by the server's own clock, which the groups
    // before it, on theirs, would wait on.
    group(
      'Given Claude "s147-first", "s147-second" and "s147-third", resting on Claude Code 2.1.300, 2.1.330 found since, and the clock at 17:00,',
      () {
        late FakeClock clock;
        late PauseWorld world;
        late List<AgentView> agents;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 11, 26, 17));
          final programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          world = await PauseWorld.start(
            builder,
            relaunching: true,
            versions: await versionsOf(programs),
            moveClock: clock,
          );
          agents = [
            await resting(world, 's147-first'),
            await resting(world, 's147-second'),
            await resting(world, 's147-third'),
          ];
          programs.claude = '2.1.330 (Claude Code)';
          await world.versions!.read();
        });

        group(
          'when their turns end, and you send each of them "And now?",',
          () {
            late Map<String, DateTime> ended;

            setUpAll(() async {
              ended = endsOf(world, clock, agents);
              for (final agent in agents) {
                await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
              }
              for (final agent in agents) {
                await workFor(world, agent, words: 'And now?');
              }
              await until(() => ended.length == 3, what: 'three moves');
              for (final agent in agents) {
                await world.readyResumed(agent);
              }
            });

            test(
              'then each was stopped at once, at 17:00, with no minute between them (S782).',
              () {
                expect(
                  [for (final agent in agents) ended[agent.id]],
                  [
                    DateTime.utc(2026, 11, 26, 17),
                    DateTime.utc(2026, 11, 26, 17),
                    DateTime.utc(2026, 11, 26, 17),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
