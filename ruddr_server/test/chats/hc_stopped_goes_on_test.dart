import 'package:ruddr_server/src/generated/protocol.dart' show TerminalView;
import 'package:ruddr_server/src/terminals/chat_terminals.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show isResumeNote, resumeLineIn;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;
import '../transcripts/support/held_reads.dart' show HeldReads;
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudePrompt,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/pull_world.dart';
import 'support/resume_world.dart';

/// hc stopped by hand, as by `hc server stop`, and started again while
/// Ruddr's server runs (S772; startup.md, The agents after a restart): it
/// ends its terminals first, each for `server_stop`, refuses every launch
/// asked as it stops, and lets the server go; what it ended comes back once
/// it's back. The sessions and commands are made up.
void main() {
  withServerpod(
    'hc stopped by hand',
    (builder, _) {
      final startedAt = DateTime.utc(2026, 12, 25, 12, 20);
      final stoppedAt = DateTime.utc(2026, 12, 25, 12, 28);
      final backAt = DateTime.utc(2026, 12, 25, 12, 35);

      late ResumeWorld world;
      late ({String agentId, int chatId, String path}) agent;

      /// Waits until what [agent]'s record was told is taken, with what that
      /// asked in turn, a try it began among it (mechanics only).
      Future<void> settled() async {
        for (var turn = 0; turn < 5; turn++) {
          await pumpEventQueue();
          await world.chats.agents.recordHeard(agent.chatId);
        }
      }

      /// hc begins its stop at [stoppedAt]: [agent]'s terminal ends, its
      /// loss read, and hc answers each launch that it's stopping.
      Future<void> hcStops() async {
        world.clock.moveTo(stoppedAt);
        world.chats.terminals
          ..refuseRun = 'unavailable'
          ..finish(agent.agentId, reason: 'server_stop');
        await world.chats.agents.until(
          agent.chatId,
          (record) =>
              !(record.latestTerminal?.live ?? true) &&
              !record.latestTerminal!.lossUnread,
          timeout: hangAfter,
        );
        await settled();
      }

      Future<void> hcGoes() async {
        await world.chats.core.down();
        await until(
          () => !world.chats.agents.gateway.connected,
          what: 'hc\'s connection to drop',
        );
      }

      Future<void> hcComesBack() async {
        world.chats.terminals.refuseRun = null;
        world.clock.moveTo(backAt);
        await world.chats.core.restart(
          seq: 0,
          terminals: world.chats.terminals.records.values.toList(),
        );
      }

      group(
        'Given a Claude chat of session "stopped-in-turn" in its turn on your message "Check the parser.",',
        () {
          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(startedAt),
            );
            world.chats.terminals.createdAt = startedAt;
            agent = await world.idleAgent('stopped-in-turn');
            await world.writes(agent.path, [
              claudePrompt('u1', 'Check the parser.', startedAt),
            ]);
            await world.status(agent.agentId, 'working');
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
          });

          test(
            'when hc is stopped at 12:28, its terminal ended and hc gone, '
            'then Ruddr asks hc for no launch meanwhile.',
            () async {
              await hcStops();
              await hcGoes();
              await settled();

              expect(world.runsFor(agent.chatId), hasLength(1));
            },
          );

          test(
            'when hc is stopped at 12:28 and is back at 12:35, '
            'then Ruddr launches its agent again on session "stopped-in-turn".',
            () async {
              await hcStops();
              await hcGoes();
              await hcComesBack();
              await until(
                () => world.runsFor(agent.chatId).length == 2,
                what: 'the chat launched again',
              );

              expect(
                world.runsFor(agent.chatId).last,
                contains('stopped-in-turn'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "stopped-lost" running `dart test` in its turn, hc\'s holder of its terminal lost at 12:28 and its transcript still being read for it,',
        () {
          late HeldReads reads;

          setUp(() async {
            final path = '${(await scratchFolder()).path}/stopped-lost.jsonl';
            await writeLines(path, const []);
            reads = HeldReads(path);
            addTearDown(reads.release);
            world = await reads.run(
              () => ResumeWorld.start(builder, clock: FakeClock(startedAt)),
            );
            world.chats.terminals.createdAt = startedAt;
            final view = await world.chats.launch();
            agent = (agentId: view.id, chatId: view.chatId, path: path);
            await world.chats.labelSession(
              view.id,
              sessionId: 'stopped-lost',
              path: path,
            );
            await world.status(view.id, 'idle');
            await world.writes(path, [
              claudePrompt('u1', 'Check the parser.', startedAt),
            ]);
            await world.status(view.id, 'working');
            await world.chats.agents.until(
              view.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
            reads.hold();
            world.clock.moveTo(stoppedAt);
            // A read waits only at new lines: its last one, before its end.
            await world.writes(path, [
              claudeCommandCall('c1', 'dart test', stoppedAt),
            ]);
            await untilDone(reads.held, 'the read of its last line');
            world.chats.terminals.finish(view.id, reason: 'holder_lost');
            await world.chats.agents.until(
              view.chatId,
              (record) => record.latestTerminal?.lossUnread ?? false,
              timeout: hangAfter,
            );
          });

          test(
            'when hc goes, and that read ends after, '
            'then its first try is still to come, and has no time.',
            () async {
              await hcGoes();
              reads.release();
              await until(
                () => world.interruptionOf(agent.chatId) != null,
                what: 'its interruption',
              );
              await settled();
              final interruption = world.interruptionOf(agent.chatId)!;

              expect(
                (interruption.attempt ?? 0, interruption.nextTryAt),
                (0, null),
              );
            },
          );
        },
      );

      group(
        'Given hc back at 12:35 from its stop at 12:28, a shell it ended then kept in its chat, and a Claude chat of session "stopped-before" in its turn since,',
        () {
          late ChatTerminals shells;
          late String shell;

          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(startedAt),
            );
            world.chats.terminals.createdAt = startedAt;
            shells = ChatTerminals(agents: world.chats.agents)..start();
            addTearDown(shells.close);
            agent = await world.idleAgent('stopped-shell');
            shell = (await shells.open(agent.chatId)).address;
            world.chats.terminals.finish(shell, reason: 'server_stop');
            await hcStops();
            await hcGoes();
            await hcComesBack();
            await until(
              () => !world.chats.agents.hcAway && !world.chats.agents.resyncing,
              what: 'hc back',
            );
            agent = await world.idleAgent('stopped-before');
            await world.writes(agent.path, [
              claudePrompt('u1', 'Check the parser.', backAt),
            ]);
            await world.status(agent.agentId, 'working');
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
          });

          test(
            'when you open that shell, and hc then loses the holder of that chat\'s terminal, '
            'then Ruddr launches its agent again on session "stopped-before".',
            () async {
              await untilDone(
                shells.view(shell, const Stream<TerminalView>.empty()).toList(),
                'the shell shown',
              );
              world.chats.terminals.finish(
                agent.agentId,
                reason: 'holder_lost',
              );
              await until(
                () => world.runsFor(agent.chatId).length == 2,
                what: 'the chat launched again',
              );

              expect(
                world.runsFor(agent.chatId).last,
                contains('stopped-before'),
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat at rest on its background command `sleep 30`, still running, '
        'when hc is stopped at 12:28 and is back at 12:35, and its agent, launched again, rests, '
        'then Ruddr tells it that hc was stopped at 12:28, ending that command.',
        () async {
          world = await ResumeWorld.start(builder, clock: FakeClock(startedAt));
          world.chats.terminals.createdAt = startedAt;
          agent = await world.idleAgent('stopped-at-rest');
          await world.writes(agent.path, [
            claudePrompt('u1', 'Run the check.', startedAt),
            claudeBackgroundCall('b1', 'sleep 30', startedAt),
            claudeTaskStarted('b1', startedAt),
            claudeTurnEnd('e1', startedAt),
          ]);
          await world.readThrough(agent.chatId, agent.path);
          await world.chats.agents.until(
            agent.chatId,
            (record) =>
                (record.liveTerminal?.tasks.isNotEmpty ?? false) &&
                !(record.liveTerminal?.inTurn ?? true),
            timeout: hangAfter,
          );

          await hcStops();
          await hcGoes();
          await hcComesBack();
          await until(
            () => world.runsFor(agent.chatId).length == 2,
            what: 'the chat launched again',
          );
          final again = world.latestTerminalOf(agent.chatId);
          await world.status(again, 'idle');
          await until(
            () => world.typedInto(again).any(isResumeNote),
            what: 'the line Ruddr types as it goes on',
          );
          final told = [
            for (final typed in world.typedInto(again)) ?resumeLineIn(typed),
          ];

          expect(told, [
            'hc was stopped at 12:28, ending the command you had running, `sleep 30`: look at what it had done before you run it again, and go on from there.',
          ]);
        },
      );

      test(
        'Given a Claude chat running `sleep 600` in its turn, pausing for Pause all since 12:28, '
        'when hc is stopped there and is back at 12:35, and you press Resume all, '
        'then Ruddr launches its agent again on its session.',
        () async {
          final pulled = await PullWorld.start(builder, at: startedAt);
          final pausing = await pulled.inTurn(
            'stopped-pausing',
            lines: [
              claudePrompt('u1', 'Check the parser.', startedAt),
              claudeCommandCall('c1', 'sleep 600', startedAt),
            ],
            screen: '❯ Check the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n',
          );
          await pulled.pullAt(stoppedAt);

          await pulled.hcStopped(pausing, backAt: backAt);
          await pulled.resumeAll();
          await pulled.untilJoining(pausing);

          expect(pulled.latestRunOf(pausing), contains('stopped-pausing'));
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
