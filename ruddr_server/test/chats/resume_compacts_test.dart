import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCompaction,
        claudePrompt,
        claudeReply,
        claudeTaskStarted,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTokenCount,
        codexTurnEnd;
import 'support/pull_world.dart';

/// An agent over 150,000 tokens brought back more than an hour after its last
/// request (S708; handbrake/p2 C; compaction.md, Each compactor): it compacts
/// before its first turn, and what brought it back goes in after. One back
/// sooner, or with less, comes back as it was. The machine's own cases, every
/// way it's brought back among them, are agent_machine_compacts_back_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);

  /// 20 minutes after its last request, and 62.
  final soonAt = DateTime.utc(2026, 12, 24, 19);
  final lateAt = DateTime.utc(2026, 12, 24, 19, 42);

  withServerpod(
    'A resume that compacts first',
    (builder, _) {
      late PullWorld world;

      setUp(() async => world = await PullWorld.start(builder, at: startedAt));

      /// A Claude chat of [session] at rest since its last request at 18:40,
      /// its context of [tokens], [leftRunning] left running in the
      /// background, which a pause ends (S783; mechanics only).
      Future<PulledAgent> atRestWith(
        String session, {
        required int tokens,
        String? leftRunning,
      }) => world.atRest(
        session,
        lines: [
          claudePrompt('u1', 'Check the parser.', startedAt),
          claudeReply('r1', 'It reads.', startedAt, tokens: tokens),
          if (leftRunning != null) ...[
            claudeBackgroundCall('b1', leftRunning, startedAt),
            claudeTaskStarted('b1', startedAt),
          ],
          claudeTurnEnd('e1', startedAt),
        ],
        leftRunning: leftRunning == null ? 0 : 1,
      );

      group(
        'Given a Claude chat at 160,000 tokens, its last request at 18:40, which Pause all paused at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await atRestWith('s708-large', tokens: 160000);
            await world.pullAt(pulledAt);
            await world.untilPaused(agent);
          });

          test(
            'when you write "Where were we?" to it at 19:00, and it\'s back, '
            'then your message goes in first.',
            () async {
              world.moveTo(soonAt);
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 1);

              expect(told, ['Where were we?']);
            },
          );

          test(
            'when you write "Where were we?" to it at 19:42, and it\'s back, at rest, '
            'then it compacts first, your message waiting in its chat.',
            () async {
              world.moveTo(lateAt);
              await world.write(agent, 'Where were we?');
              final back = await world.backUp(agent);
              final told = await world.told(back, count: 1);

              expect(
                [told, world.waitingIn(agent)],
                [
                  ['/compact'],
                  ['Where were we?'],
                ],
              );
            },
          );

          test(
            'when you write "Where were we?" to it at 19:42, and it\'s back and has compacted, '
            'then your message goes in after.',
            () async {
              world.moveTo(lateAt);
              await world.write(agent, 'Where were we?');
              final back = await world.backUp(agent);
              await world.compacts(back);
              await world.compacted(back);
              final told = await world.told(back, count: 2);

              expect(told, ['/compact', 'Where were we?']);
            },
          );

          test(
            'when the server restarts as it compacts at 19:42, back by your "Where were we?", and it has compacted, '
            'then your message goes in after, once.',
            () async {
              world.moveTo(lateAt);
              await world.write(agent, 'Where were we?');
              final back = await world.backUp(agent);
              await world.compacts(back);
              await world.restart();
              await world.compacted(
                back,
                lines: [
                  claudeCompaction(
                    'k1',
                    lateAt,
                    trigger: 'manual',
                    before: 160000,
                    after: 20000,
                  ),
                ],
              );
              final told = await world.told(back, count: 2);

              expect(told, ['/compact', 'Where were we?']);
            },
          );
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens, its last request at 18:40, `sleep 600` left running, which Pause all paused at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await atRestWith(
              's708-left',
              tokens: 160000,
              leftRunning: 'sleep 600',
            );
            await world.pullAt(pulledAt);
            await world.untilPaused(agent);
          });

          test(
            'when Resume all brings it back at 19:42, at rest, '
            'then it compacts, to resume.',
            () async {
              world.moveTo(lateAt);
              await world.resumeAll();
              final back = await world.backUp(agent);
              await world.compacts(back);
              final causes = await world.compactionsOf(agent);

              expect(causes, [CompactionCause.resume]);
            },
          );

          test(
            'when this PC restarts at 19:42, which brings back what Pause all held, at rest, '
            'then it compacts first.',
            () async {
              await world.restartPc(at: lateAt);
              final told = await world.toldBack(agent, count: 1);

              expect(told, ['/compact']);
            },
          );

          test(
            'when Resume all brings it back at 19:42, and hc refuses its `/compact` as its launch still starts, then takes it, '
            'then it compacts, to resume.',
            () async {
              world.moveTo(lateAt);
              world.refusesTyping('unavailable');
              await world.resumeAll();
              final back = await world.backUp(agent);
              await world.askedToCompact(back, times: 2);
              world.refusesTyping(null);
              await world.compacts(back);
              final causes = await world.compactionsOf(agent);

              expect(causes, [CompactionCause.resume]);
            },
          );

          test(
            'when the server restarts meanwhile, and Resume all brings it back at 19:42, at rest, '
            'then it compacts first.',
            () async {
              await world.restart();
              world.moveTo(lateAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, ['/compact']);
            },
          );

          test(
            'when the server restarts as Resume all brings it back at 19:42, at rest by then, hc\'s word in before the chats\' rows, '
            'then it compacts first.',
            () async {
              world.moveTo(lateAt);
              await world.resumeAll();
              await world.untilJoining(agent);
              await world.restart(rests: [agent], rowsAfterHc: true);
              final told = await world.toldBack(agent, count: 1);

              expect(told, ['/compact']);
            },
          );
        },
      );

      test(
        'Given a Claude chat at 149,000 tokens, its last request at 18:40, which Pause all paused at 18:42, '
        'when you write "Where were we?" to it at 19:42, and it\'s back, '
        'then your message goes in first.',
        () async {
          final agent = await atRestWith('s708-small', tokens: 149000);
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(lateAt);
          await world.write(agent, 'Where were we?');
          final told = await world.toldBack(agent, count: 1);

          expect(told, ['Where were we?']);
        },
      );

      test(
        'Given a Claude chat at 160,000 tokens you paused alone at 18:42, its last request at 18:40, '
        'when you resume it at 19:42, and it\'s back, at rest, '
        'then it compacts first.',
        () async {
          final agent = await atRestWith('s708-alone', tokens: 160000);
          world.moveTo(pulledAt);
          await world.pause(agent);
          await world.untilPaused(agent);
          world.moveTo(lateAt);
          await world.resume(agent);
          final told = await world.toldBack(agent, count: 1);

          expect(told, ['/compact']);
        },
      );

      test(
        'Given a Codex chat at 160,000 tokens, its last request at 18:40, which Pause all paused at 18:42, '
        'when you write "Where were we?" to it at 19:42, and it\'s back, at rest, '
        'then it compacts first.',
        () async {
          final agent = await world.atRest(
            's708-codex-back',
            kind: AgentKind.codex,
            lines: [
              codexPrompt('u1', 'Check the parser.', startedAt),
              codexReply('r1', 'It reads.', startedAt),
              codexTokenCount(160000, startedAt),
              codexTurnEnd(startedAt),
            ],
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(lateAt);
          await world.write(agent, 'Where were we?');
          final told = await world.toldBack(agent, count: 1);

          expect(told, ['/compact']);
        },
      );

      group(
        'Given a Claude chat at 160,000 tokens, its last request at 18:40, whose `sleep 600` Pause all\'s minute cut at 18:43,',
        () {
          const cutAt1843 =
              'You were paused at 18:43, ending your turn and the command you '
              'had running, `sleep 600`: look at what it had done before you '
              'run it again, then continue where you stopped.';
          final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's708-cut',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeReply('r1', 'I\'ll wait.', startedAt, tokens: 160000),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
            );
            await world.pullAt(pulledAt);
            world.moveTo(minuteAt);
            await world.untilPaused(agent);
          });

          test(
            'when Resume all brings it back at 19:00, at rest, '
            'then its line goes in at once.',
            () async {
              world.moveTo(soonAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [cutAt1843]);
            },
          );

          test(
            'when you write "Where were we?" to it at 19:42, and it\'s back and has compacted, '
            'then its line goes in after, then your message.',
            () async {
              world.moveTo(lateAt);
              await world.write(agent, 'Where were we?');
              final back = await world.backUp(agent);
              await world.compacts(back);
              await world.compacted(back);
              final told = await world.told(back, count: 3);

              expect(told, ['/compact', cutAt1843, 'Where were we?']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
