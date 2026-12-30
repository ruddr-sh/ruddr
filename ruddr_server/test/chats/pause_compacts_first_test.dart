import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart'
    show grokCall, grokContext, grokReply, grokTurn, grokUser;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCommandEnded,
        claudeCompaction,
        claudeEnqueue,
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTaskStarted,
        claudeTurnEnd,
        codexLeftRunning,
        codexPrompt,
        codexReply,
        codexTokenCount,
        codexTurnEnd;
import 'support/pull_world.dart';

/// A Pause all pulled with Compact large contexts first, from its sheet
/// (S708; handbrake/p2 C; SPEC §21): each agent over 150,000 tokens finishes
/// its step as every other, compacts, then stops, with no limit but Pause
/// now, and goes on from that step as it's back. Held, or one chat's own
/// Pause, compacts nobody. The machine's own cases are
/// agent_machine_compacts_first_test's, and what the sheet is told is
/// pause_all_told_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);
  final compactedAt = DateTime.utc(2026, 12, 24, 18, 45);

  /// Claude's screen as it works on a command.
  const working = '❯ Check the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n';

  /// Claude's notice of a command its interrupt killed.
  const killed =
      '<task-notification>\n'
      '<task-id>task-7</task-id>\n'
      '<status>killed</status>\n'
      '<summary>Task "sleep 900" was stopped by the user</summary>\n'
      '</task-notification>';

  withServerpod(
    'A pause that compacts first',
    (builder, _) {
      late PullWorld world;

      setUp(() async => world = await PullWorld.start(builder, at: startedAt));

      /// A Claude chat of [session] at rest since 18:40, its context of
      /// [tokens], [leaving] running in the background if given (mechanics
      /// only).
      Future<PulledAgent> atRestWith(
        String session, {
        required int tokens,
        String? leaving,
      }) => world.atRest(
        session,
        lines: [
          claudePrompt('u1', 'Check the parser.', startedAt),
          claudeReply('r1', 'It reads.', startedAt, tokens: tokens),
          if (leaving != null) ...[
            claudeBackgroundCall('b1', leaving, startedAt),
            claudeTaskStarted('b1', startedAt),
          ],
          claudeTurnEnd('e1', startedAt),
        ],
        leftRunning: leaving == null ? 0 : 1,
      );

      group(
        'Given a Claude chat at rest at 160,000 tokens with `sleep 300` left running,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await atRestWith(
              's708-rest',
              tokens: 160000,
              leaving: 'sleep 300',
            );
          });

          test(
            'when Pause all is pulled compacting large contexts first, '
            'then it compacts, not stopped yet.',
            () async {
              await world.pullAt(pulledAt, compactFirst: true);
              await world.compacts(agent);
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when Pause all is pulled compacting large contexts first, and it compacts until 18:45, '
            'then it\'s paused then, compacted to pause.',
            () async {
              await world.pullAt(pulledAt, compactFirst: true);
              await world.compacts(agent);
              world.moveTo(compactedAt);
              await world.compacted(
                agent,
                lines: [
                  claudeCompaction(
                    'c1',
                    compactedAt,
                    trigger: 'manual',
                    before: 160000,
                    after: 20000,
                  ),
                ],
              );
              await world.untilPaused(agent);
              final causes = await world.compactionsOf(agent);

              expect(
                [world.pausedAtOf(agent), causes],
                [
                  compactedAt,
                  [CompactionCause.pause],
                ],
              );
            },
          );

          test(
            'when Pause all is held at 18:42, '
            'then it\'s paused then, nothing typed into it.',
            () async {
              await world.pullAt(pulledAt);
              await world.untilPaused(agent);
              final told = await world.told(agent, count: 0);

              expect([world.pausedAtOf(agent), told], [pulledAt, isEmpty]);
            },
          );

          test(
            'when you pause its chat alone at 18:42, '
            'then it\'s paused then, nothing typed into it.',
            () async {
              world.moveTo(pulledAt);
              await world.pause(agent);
              await world.untilPaused(agent);
              final told = await world.told(agent, count: 0);

              expect([world.pausedAtOf(agent), told], [pulledAt, isEmpty]);
            },
          );
        },
      );

      test(
        'Given a Claude chat at rest at 200,000 tokens with nothing running, '
        'when Pause all is pulled at 18:42 compacting large contexts first, '
        'then it\'s paused then, not compacted (S783).',
        () async {
          final agent = await atRestWith('s783-large', tokens: 200000);
          await world.pullAt(pulledAt, compactFirst: true);
          await world.untilPaused(agent);
          final told = await world.told(agent, count: 0);

          expect([world.pausedAtOf(agent), told], [pulledAt, isEmpty]);
        },
      );

      test(
        'Given a Claude chat at rest at 149,000 tokens with `sleep 300` left running, '
        'when Pause all is pulled at 18:42 compacting large contexts first, '
        'then it\'s paused then, nothing typed into it.',
        () async {
          final agent = await atRestWith(
            's708-under',
            tokens: 149000,
            leaving: 'sleep 300',
          );
          await world.pullAt(pulledAt, compactFirst: true);
          await world.untilPaused(agent);
          final told = await world.told(agent, count: 0);

          expect([world.pausedAtOf(agent), told], [pulledAt, isEmpty]);
        },
      );

      test(
        'Given a Codex chat at rest at 160,000 tokens with `sleep 300` left running, which has no compaction switch, '
        'when Pause all is pulled compacting large contexts first, '
        'then it compacts, not stopped yet.',
        () async {
          final agent = await world.atRest(
            's708-codex',
            kind: AgentKind.codex,
            lines: [
              codexPrompt('u1', 'Check the parser.', startedAt),
              codexReply('r1', 'It reads.', startedAt),
              ...codexLeftRunning(7, 'sleep 300', startedAt),
              codexTokenCount(160000, startedAt),
              codexTurnEnd(startedAt),
            ],
            leftRunning: 1,
          );
          await world.pullAt(pulledAt, compactFirst: true);
          await world.compacts(agent);
          final isStopped = await world.stopped(agent);

          expect(isStopped, false);
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens running `sleep 600` in its turn as Pause all was pulled at 18:42, compacting large contexts first,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's708-command',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeReply('r1', 'I\'ll wait.', startedAt, tokens: 160000),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              screen: working,
            );
            await world.pullAt(pulledAt, compactFirst: true);
          });

          test(
            'when that command runs still, '
            'then its stop key isn\'t pressed.',
            () async {
              await world.stopped(agent);

              expect(world.stopKeys(agent), 0);
            },
          );

          test(
            'when that command\'s result comes, and its turn stops there, '
            'then it compacts.',
            () async {
              await world.writes(agent, [
                claudeCommandEnded('c1', 'Done.', pulledAt),
              ]);
              await world.turnStops(
                agent,
                lines: [claudeInterrupt('i1', pulledAt)],
              );
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );

          test(
            'when that command\'s result comes, and its turn stops there, a command it left running killed with it, '
            'then it compacts, that one\'s notice left in its queue.',
            () async {
              await world.writes(agent, [
                claudeCommandEnded('c1', 'Done.', pulledAt),
              ]);
              await world.turnStops(
                agent,
                lines: [
                  claudeEnqueue(killed, pulledAt),
                  claudeInterrupt('i1', pulledAt),
                ],
              );
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );

          test(
            'when its turn stops there, your queued "Then the tests." begins the next at once, hc saying it works on, and that one\'s first command is over, '
            'then its stop key is pressed again, and it compacts.',
            () async {
              world.worksOnThroughItsKey();
              await world.writes(agent, [
                claudeCommandEnded('c1', 'Done.', pulledAt),
              ]);
              await world.keyPressed(agent, count: 1);
              await world.writes(agent, [
                claudeInterrupt('i1', pulledAt),
                claudePrompt('u2', 'Then the tests.', pulledAt),
                claudeCommandCall('c2', 'dart test', pulledAt),
                claudeCommandEnded('c2', 'Passed.', pulledAt),
              ]);
              await world.keyPressed(agent, count: 2);
              await world.writes(agent, [claudeInterrupt('i2', pulledAt)]);
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens in the turn your "Check the tests." has just begun, nothing of it written, as Pause all was pulled at 18:42, compacting large contexts first,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's708-begun',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeReply('r1', 'It reads.', startedAt, tokens: 160000),
                claudeTurnEnd('e1', startedAt),
                claudePrompt('u2', 'Check the tests.', pulledAt),
              ],
              screen: working,
            );
            await world.pullAt(pulledAt, compactFirst: true);
            await world.toCompactInItsTurn(agent);
          });

          test(
            'when its first command is over, and its turn stops there, '
            'then it compacts.',
            () async {
              await world.writes(agent, [
                claudeCommandCall('c1', 'dart test', pulledAt),
                claudeCommandEnded('c1', 'Passed.', pulledAt),
              ]);
              await world.turnStops(
                agent,
                lines: [claudeInterrupt('i1', pulledAt)],
              );
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );

          test(
            'when its first command runs still at 18:43, and its turn stops there, '
            'then it compacts, its command cut.',
            () async {
              await world.writes(agent, [
                claudeCommandCall('c1', 'sleep 600', pulledAt),
              ]);
              final before = (
                await world.stopped(agent),
                world.stopKeys(agent),
              );
              world.moveTo(minuteAt);
              await world.turnStops(
                agent,
                lines: [claudeInterrupt('i1', minuteAt)],
              );
              final told = await world.told(agent, count: 1);

              expect(
                [before, told],
                [
                  (false, 0),
                  ['/compact'],
                ],
              );
            },
          );

          test(
            'when its first command begins as its screen is read, '
            'then its stop key isn\'t pressed: that command has its minute.',
            () async {
              await world.writesAsItsScreenIsRead(agent, [
                claudeCommandCall('c1', 'sleep 600', pulledAt),
              ]);
              final pressed = await world.stopKeysInTime(agent);

              expect(pressed, 0);
            },
          );

          test(
            'when nothing of it is written by 18:43, '
            'then it\'s paused then, uncompacted, its stop key never pressed.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              final told = await world.told(agent, count: 0);

              expect(
                [world.pausedAtOf(agent), told, world.stopKeys(agent)],
                [minuteAt, isEmpty, 0],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens in the turn your "Check the tests." has just begun, nothing of it written,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's751-begins',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeReply('r1', 'It reads.', startedAt, tokens: 160000),
                claudeTurnEnd('e1', startedAt),
                claudePrompt('u2', 'Check the tests.', pulledAt),
              ],
              screen: working,
            );
          });

          test(
            'when Pause all is pulled compacting large contexts first, and its first command begins as its screen is first read to stop its turn, '
            'then its stop key isn\'t pressed: that command has its minute.',
            () async {
              await world.pullAtAsItsTurnIsToStop(
                agent,
                pulledAt,
                writing: [claudeCommandCall('c1', 'sleep 600', pulledAt)],
              );
              final pressed = await world.stopKeysInTime(agent);

              expect(pressed, 0);
            },
          );
        },
      );

      group(
        'Given a Grok chat at 160,000 tokens whose words are "Sleep 600", the first command of its turn, its store holding none of it, as Pause all was pulled at 18:42, compacting large contexts first,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's708-grok',
              kind: AgentKind.grok,
              lines: [
                grokUser('s708-grok', 0, 'Check the parser.', startedAt),
                grokReply('s708-grok', 1, 'It reads.', startedAt),
                grokContext('s708-grok', 160000, startedAt),
                grokTurn('s708-grok', 1, startedAt),
                grokUser('s708-grok', 2, 'Check the tests.', startedAt),
              ],
              words: 'Sleep 600',
            );
            await world.pullAt(pulledAt, compactFirst: true);
          });

          test(
            'when its minute stops it there, '
            'then it compacts.',
            () async {
              world.moveTo(minuteAt);
              await world.turnStops(
                agent,
                lines: [
                  grokCall('s708-grok', 3, 'shellToolCall', {
                    'command': 'sleep 600',
                  }, minuteAt),
                  grokTurn('s708-grok', 2, minuteAt),
                ],
              );
              final told = await world.told(agent, count: 1);

              expect(told, ['/compact']);
            },
          );
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens whose `sleep 600` Pause all\'s minute stopped at 18:43, compacting since,',
        () {
          const stoppedAt1845 =
              'You were paused at 18:45, ending your turn and the command you '
              'had running, `sleep 600`: look at what it had done before you '
              'run it again, then continue where you stopped.';
          final backAt = DateTime.utc(2026, 12, 24, 19);
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's708-compacting',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeReply('r1', 'I\'ll wait.', startedAt, tokens: 160000),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              screen: working,
            );
            await world.pullAt(pulledAt, compactFirst: true);
            world.moveTo(minuteAt);
            await world.turnStops(
              agent,
              lines: [
                claudeCommandEnded('c1', 'Stopped.', minuteAt),
                claudeInterrupt('i1', minuteAt),
              ],
            );
            await world.compacts(agent);
          });

          test(
            'when it compacts still at 18:45, '
            'then it isn\'t stopped, and its row says since when it compacts.',
            () async {
              world.moveTo(compactedAt);
              final isStopped = await world.stopped(agent);
              final row = await world.rowOf(
                agent,
                (row) => row.compactingSince != null,
              );

              expect(
                [isStopped, row.compactingSince, row.step?.since],
                [false, minuteAt, minuteAt],
              );
            },
          );

          test(
            'when it has compacted at 18:45, and Resume all brings it back at 19:00, at rest, '
            'then one line tells it that it was paused in its turn, and `sleep 600` with it.',
            () async {
              world.moveTo(compactedAt);
              await world.compacted(agent);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [stoppedAt1845]);
            },
          );

          test(
            'when Pause now takes it at 18:45, '
            'then it\'s paused then.',
            () async {
              await world.pauseNowAt(compactedAt);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), compactedAt);
            },
          );

          test(
            'when Pause now takes it at 18:45, and Resume all brings it back at 19:00, at rest, '
            'then the same line tells it so, its context as it was.',
            () async {
              await world.pauseNowAt(compactedAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [stoppedAt1845]);
            },
          );

          test(
            'when the server restarts at 18:44, and it has compacted at 18:45, '
            'then it\'s paused then.',
            () async {
              world.moveTo(DateTime.utc(2026, 12, 24, 18, 44));
              await world.restart();
              world.moveTo(compactedAt);
              await world.compacted(
                agent,
                lines: [
                  claudeCompaction(
                    'k1',
                    compactedAt,
                    trigger: 'manual',
                    before: 160000,
                    after: 20000,
                  ),
                ],
              );
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), compactedAt);
            },
          );

          test(
            'when the server restarts at 18:44, '
            'then Pause all\'s sheet is told still that it compacts first, with no time it stops by.',
            () async {
              world.moveTo(DateTime.utc(2026, 12, 24, 18, 44));
              await world.restart();
              final told = await world.sheetNow();

              expect([told.compactFirst, told.stopsBy], [true, null]);
            },
          );

          test(
            'when Resume all calls it off at 18:45, and it\'s back, at rest, '
            'then the same line tells it to go on.',
            () async {
              world.moveTo(compactedAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(
                [told, world.standOf(agent) is m.Paused],
                [
                  [stoppedAt1845],
                  false,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
