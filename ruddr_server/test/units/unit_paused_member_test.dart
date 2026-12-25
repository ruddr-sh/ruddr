import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/quiet_launch_test.dart' show resumeIn;
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit that comes to wait on a paused member resumes it, as any write to
/// it does (S344; SPEC §21, Writing to a paused agent resumes it): a unit
/// handed in to a paused reviewer, findings back to a paused implementer,
/// on whichever of its units, or the answer to its question, resumes it on
/// the session it paused on, and its line comes once it's back, as a
/// hand-off's does. `ruddr agent ls` names a paused member paused, with its
/// unit and its queue. A unit asks once, so one its team's pause kept from
/// waking its member keeps it paused across a restart, until you resume it
/// (S370; SPEC §21, A coordinator's pause).
void main() {
  withServerpod(
    'A unit for a paused member',
    (sessionBuilder, _) {
      group(
        'Given S79 worked on by its server-implementer, and its server-reviewer paused on session 5d0c7a21-0000-4000-8000-000000000344,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.chats.pause(
              reviewer.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000344',
            );
          });

          group(
            'when the implementer hands S79 in, and the reviewer comes back and rests,',
            () {
              late Map<String, Object?> run;
              late List<String> line;

              setUpAll(() async {
                await world.units.done(
                  implementer.token,
                  'S79',
                  await world.patchAdding(coordinator, 'from S79'),
                  '',
                );
                await world.endTurn(implementer);
                final back = await world.chats.readyBack(reviewer.chatId);
                run = runOf(world.chats.core, reviewer.chatId);
                line = await world.watchWith((
                  agent: back,
                  chatId: reviewer.chatId,
                  token: reviewer.token,
                ), 'unit S79 to review');
              });

              test(
                'then the reviewer resumed on the session it paused on.',
                () {
                  expect(
                    resumeIn(run['argv']),
                    '5d0c7a21-0000-4000-8000-000000000344',
                  );
                },
              );

              test('then the reviewer is typed S79\'s line to review it.', () {
                expect(line, [
                  'unit S79 to review, round 1, from server-implementer · '
                      'ruddr unit next',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given S79 in its first review with its server-reviewer, and its server-implementer paused on session 5d0c7a21-0000-4000-8000-000000000345,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.chats.pause(
              implementer.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000345',
            );
          });

          group(
            'when the reviewer gives its findings, and the implementer comes back,',
            () {
              late Map<String, Object?> run;
              late List<String> line;

              setUpAll(() async {
                await world.units.findings(
                  reviewer.token,
                  'S79',
                  'blocker: the parser drops the last line.',
                );
                final back = await world.chats.readyBack(implementer.chatId);
                run = runOf(world.chats.core, implementer.chatId);
                line = await world.lineIn((
                  agent: back,
                  chatId: implementer.chatId,
                  token: implementer.token,
                ), 'unit S79 findings');
              });

              test(
                'then the implementer resumed on the session it paused on.',
                () {
                  expect(
                    resumeIn(run['argv']),
                    '5d0c7a21-0000-4000-8000-000000000345',
                  );
                },
              );

              test('then the implementer is typed S79\'s findings.', () {
                expect(line, [
                  'unit S79 findings, round 1, from server-reviewer · fix '
                      'them, then ruddr unit done S79 --patch <file>',
                  'blocker: the parser drops the last line.',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given S79 worked on by its server-implementer, which asked on it with --block "May I touch docs/SPEC.md?", and was then paused on session 5d0c7a21-0000-4000-8000-000000000346,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.ask(
              implementer.token,
              'S79',
              'May I touch docs/SPEC.md?',
              block: true,
            );
            await world.chats.pause(
              implementer.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000346',
            );
          });

          group(
            'when the coordinator answers, and the implementer comes back,',
            () {
              late Map<String, Object?> run;
              late List<String> line;

              setUpAll(() async {
                await world.units.answer(
                  coordinator.token,
                  'S79',
                  'No: mail your line for it.',
                );
                final back = await world.chats.readyBack(implementer.chatId);
                run = runOf(world.chats.core, implementer.chatId);
                line = await world.watchWith((
                  agent: back,
                  chatId: implementer.chatId,
                  token: implementer.token,
                ), 'unit S79 answer');
              });

              test(
                'then the implementer resumed on the session it paused on.',
                () {
                  expect(
                    resumeIn(run['argv']),
                    '5d0c7a21-0000-4000-8000-000000000346',
                  );
                },
              );

              test('then the implementer is typed the answer.', () {
                expect(line, [
                  'unit S79 answer from the coordinator:',
                  'No: mail your line for it.',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given S79 back in its server-implementer\'s hand with its coordinator\'s findings, which it was told, S80 in its first review with its server-reviewer, and the implementer paused on session 5d0c7a21-0000-4000-8000-000000000347,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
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
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.findings(
              coordinator.token,
              'S79',
              'blocker: S79 drops the last line.',
            );
            await world.watchWith(implementer, 'unit S79 findings');
            await until(() => !world.units.owes(implementer.chatId));
            await world.chats.pause(
              implementer.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000347',
            );
          });

          group(
            'when the reviewer gives S80\'s findings, and the implementer comes back,',
            () {
              late List<String> line;

              setUpAll(() async {
                await world.units.findings(
                  reviewer.token,
                  'S80',
                  'blocker: S80 skips the first item.',
                );
                final back = await world.chats.readyBack(implementer.chatId);
                line = await world.lineIn((
                  agent: back,
                  chatId: implementer.chatId,
                  token: implementer.token,
                ), 'unit S80 findings');
              });

              test('then the implementer is typed S80\'s findings.', () {
                expect(line, [
                  'unit S80 findings, round 1, from server-reviewer · fix '
                      'them, then ruddr unit done S80 --patch <file>',
                  'blocker: S80 skips the first item.',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given S79 worked on by its server-implementer, S80 queued after it, and the implementer paused on session 5d0c7a21-0000-4000-8000-000000000348, its pause looked at by the units,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            for (final (name, title) in [('S79', 'First'), ('S80', 'Next')]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
              );
            }
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.chats.pause(
              implementer.chatId,
              session: '5d0c7a21-0000-4000-8000-000000000348',
            );
            await world.lookedAt(implementer);
          });

          group('when the coordinator lists its team,', () {
            late TeamMemberView listed;

            setUpAll(() async {
              listed = world.units
                  .withWork(await world.chats.team.list(coordinator.token))
                  .firstWhere((view) => view.name == 'server-implementer');
            });

            test(
              'then the list names the implementer paused, with S79 in its hand and S80 in its queue.',
              () {
                expect(
                  (listed.state, listed.unit, listed.queue?.join(' ')),
                  ('paused', 'S79', 'S80'),
                );
              },
            );
          });
        },
      );

      group(
        'Given S79 worked on by its server-implementer, on a coordinator whose wakes the units\' clock and timers, held by the test, keep from going, so that none reaches it before its pause, your pause of its team under way, its server-reviewer paused at rest and the implementer\'s pause waiting for its `dart test`, '
        'then S79 handed in to the reviewer, which that pause kept from waking it, and the team paused (S370),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            // Whole milliseconds, as a unit's line keeps its time.
            final clock = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch,
              isUtc: true,
            );
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
              timers: HeldTimers(),
            );
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.runsCommand(implementer, 'dart test');
            // The coordinator reports its session and rests, as one does
            // before its pause (mechanics only).
            world.chats.terminals
              ..label(coordinator.agent.id, {
                'ruddr.session': '5d0c7a21-0000-4000-8000-000000000370',
              })
              ..status(coordinator.agent.id, 'idle');
            final pauses = Pauses(
              agents: world.chats.agents,
              list: world.chats.list,
              compactor: world.compactor,
              team: world.chats.team,
              // Its minute is none of this scenario's.
              stopWithin: const Duration(hours: 1),
            );
            addTearDown(pauses.close);
            final paused = pauses.pause(coordinator.chatId);
            await world.chats.agents.until(
              reviewer.chatId,
              (record) => record.stand is m.Paused,
            );
            await world.chats.agents.until(
              coordinator.chatId,
              (record) => record.stand is m.Pausing,
            );
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
            await until(
              () => world.logLines.contains(
                'chat ${reviewer.chatId} stays paused, S79 waiting: a unit '
                'wakes only what another agent\'s message would',
              ),
              what: 'S79 to wake none as the team pauses',
            );
            await world.endTurn(implementer);
            await paused;
          });

          group(
            'when the server restarts, and you then resume the reviewer,',
            () {
              late List<Object?> stood;
              late List<String> line;

              setUpAll(() async {
                bool keptPaused(String line) => line.startsWith(
                  'chat ${reviewer.chatId} stays paused, S79 waiting: asked to '
                  'wake it once already',
                );
                final before = world.logLines.where(keptPaused).length;
                await world.restartServer();
                await until(
                  () =>
                      world.logLines.where(keptPaused).length > before ||
                      world.chats.agents.recordOf(reviewer.chatId)?.stand
                          is! m.Paused,
                  what: 'the units to look at the reviewer after the restart',
                );
                final unit = await world.unitOf(coordinator, 'S79');
                stood = [
                  world.chats.agents.recordOf(reviewer.chatId)?.stand
                      is m.Paused,
                  unit.status,
                  unit.handedAt,
                ];
                await world.chats.agents.resume(reviewer.chatId);
                final back = await world.chats.readyBack(reviewer.chatId);
                line = await world.watchWith((
                  agent: back,
                  chatId: reviewer.chatId,
                  token: reviewer.token,
                ), 'unit S79 to review');
              });

              test(
                'then the reviewer stays paused after the restart, S79 waiting in its review.',
                () {
                  expect(stood, [true, UnitStatus.review, null]);
                },
              );

              test(
                'then the reviewer is typed S79\'s line to review it.',
                () {
                  expect(line, [
                    'unit S79 to review, round 1, from server-implementer · '
                        'ruddr unit next',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 in its first review with its server-reviewer, on a coordinator whose wakes the units\' clock and timers, held by the test, keep from going, so that none reaches it before its pause, your pause of its team under way, its server-implementer paused at rest and the reviewer\'s pause waiting for its `dart test`, '
        'then the reviewer\'s findings on S79, which that pause kept from waking the implementer, and the team paused (S370),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            // Whole milliseconds, as a unit's line keeps its time.
            final clock = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch,
              isUtc: true,
            );
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
              timers: HeldTimers(),
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.runsCommand(reviewer, 'dart test');
            // The coordinator reports its session and rests, as one does
            // before its pause (mechanics only).
            world.chats.terminals
              ..label(coordinator.agent.id, {
                'ruddr.session': '5d0c7a21-0000-4000-8000-000000000371',
              })
              ..status(coordinator.agent.id, 'idle');
            final pauses = Pauses(
              agents: world.chats.agents,
              list: world.chats.list,
              compactor: world.compactor,
              team: world.chats.team,
              // Its minute is none of this scenario's.
              stopWithin: const Duration(hours: 1),
            );
            addTearDown(pauses.close);
            final paused = pauses.pause(coordinator.chatId);
            await world.chats.agents.until(
              implementer.chatId,
              (record) => record.stand is m.Paused,
            );
            await world.chats.agents.until(
              coordinator.chatId,
              (record) => record.stand is m.Pausing,
            );
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: S79 drops the last line.',
            );
            await until(
              () => world.logLines.contains(
                'chat ${implementer.chatId} stays paused, S79 waiting: a unit '
                'wakes only what another agent\'s message would',
              ),
              what: 'S79\'s findings to wake none as the team pauses',
            );
            await world.endTurn(reviewer);
            await paused;
          });

          group(
            'when the server restarts, and you then resume the implementer,',
            () {
              late List<Object?> stood;
              late List<String> line;

              setUpAll(() async {
                bool keptPaused(String line) => line.startsWith(
                  'chat ${implementer.chatId} stays paused, S79 waiting: '
                  'asked to wake it once already',
                );
                final before = world.logLines.where(keptPaused).length;
                await world.restartServer();
                await until(
                  () =>
                      world.logLines.where(keptPaused).length > before ||
                      world.chats.agents.recordOf(implementer.chatId)?.stand
                          is! m.Paused,
                  what:
                      'the units to look at the implementer after the restart',
                );
                final unit = await world.unitOf(coordinator, 'S79');
                stood = [
                  world.chats.agents.recordOf(implementer.chatId)?.stand
                      is m.Paused,
                  unit.status,
                ];
                await world.chats.agents.resume(implementer.chatId);
                final back = await world.chats.readyBack(implementer.chatId);
                line = await world.lineIn((
                  agent: back,
                  chatId: implementer.chatId,
                  token: implementer.token,
                ), 'unit S79 findings');
              });

              test(
                'then the implementer stays paused after the restart, S79 back in its hand with the findings.',
                () {
                  expect(stood, [true, UnitStatus.fixing]);
                },
              );

              test('then the implementer is typed S79\'s findings.', () {
                expect(line, [
                  'unit S79 findings, round 1, from server-reviewer · fix '
                      'them, then ruddr unit done S79 --patch <file>',
                  'blocker: S79 drops the last line.',
                ]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
