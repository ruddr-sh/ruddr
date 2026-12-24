import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show isResumeNote, resumeLineIn;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokTurn;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart'
    show fixtureLines, scratchFolder, writeLines;
import '../transcripts/support/held_reads.dart' show HeldReads;
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudePrompt,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/pause_world.dart';
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// An agent that ended its turn to wait on a command it left running, whose
/// terminal your pause ended with that command (S683; startup.md, The agents
/// after a restart): as it comes back, by Resume, Resume all or a message,
/// Ruddr's one line tells it when its terminal ended, and what with it, and
/// it goes on; a message that woke it comes after that line. One whose
/// commands had reported back comes back at rest, told nothing. Every agent
/// whose transcript tells what it left running is told so, Claude, Codex and
/// Grok; Antigravity's tells none. The machine's own cases are
/// agent_machine_left_work_test's, and a restart's restart_goes_on_test's.
void main() {
  final restedAt = DateTime.utc(2026, 12, 24, 1, 5);
  final pausedAt = DateTime.utc(2026, 12, 24, 1, 10);
  final backAt = DateTime.utc(2026, 12, 24, 1, 52);

  withServerpod(
    'The commands a pause ended',
    (builder, _) {
      /// Waits until [agent]'s record in [world] holds what its agent left
      /// running, its turn ended, as its transcript tells it.
      Future<void> untilLeftRunning(ResumeWorld world, _Agent agent) =>
          world.chats.agents.until(
            agent.chatId,
            (record) => switch (record.liveTerminal) {
              final terminal? => terminal.tasks.isNotEmpty && !terminal.inTurn,
              null => false,
            },
            timeout: hangAfter,
          );

      /// A world at [at] whose terminals are made then, before any line, so
      /// that a command its agent starts is its process's own (S239;
      /// mechanics only).
      Future<ResumeWorld> worldAt(DateTime at) async {
        final world = await ResumeWorld.start(builder, clock: FakeClock(at));
        world.chats.terminals.createdAt = at;
        return world;
      }

      /// [world]'s Claude chat of [session], at rest with [command] it left
      /// running, paused by you at 01:10.
      Future<_Agent> pausedOn(
        ResumeWorld world,
        String session, {
        required String command,
      }) async {
        final agent = await world.idleAgent(session);
        await world.writes(agent.path, [
          claudePrompt('u1', 'Run the check.', restedAt),
          claudeBackgroundCall('b1', command, restedAt),
          claudeTaskStarted('b1', restedAt),
          claudeTurnEnd('e1', restedAt),
        ]);
        await untilLeftRunning(world, agent);
        world.clock.moveTo(pausedAt);
        await world.chats.pause(agent.chatId, session: session);
        return agent;
      }

      /// Waits until the server has read what [agent]'s terminal ended
      /// (mechanics only).
      Future<void> untilEndRead(ResumeWorld world, _Agent agent) =>
          world.chats.agents.until(
            agent.chatId,
            (record) => !(record.latestTerminal?.lossUnread ?? true),
            timeout: hangAfter,
          );

      /// [agent]'s new terminal in [world], once hc was asked to run it, its
      /// agent there at rest.
      Future<String> restsAgain(ResumeWorld world, _Agent agent) async {
        await until(
          () => world.runsFor(agent.chatId).length == 2,
          what: 'its resume',
        );
        final back = world.latestTerminalOf(agent.chatId);
        await world.status(back, 'idle');
        return back;
      }

      group(
        'Given a Claude chat at rest with `sleep 300` it left running in the background, which you paused at 01:10,',
        () {
          const line =
              'Your terminal ended at 01:10, and with it the command you had '
              'running, `sleep 300`: run again what was in flight, and go on '
              'from there.';
          late ResumeWorld world;
          late _Agent agent;

          setUp(() async {
            world = await worldAt(restedAt);
            agent = await pausedOn(world, 's683-one', command: 'sleep 300');
            await untilEndRead(world, agent);
            world.clock.moveTo(backAt);
          });

          test(
            'when you resume it at 01:52 and its new terminal rests, '
            'then Ruddr\'s one line tells it that its terminal ended at 01:10, and `sleep 300` with it.',
            () async {
              await world.chats.agents.resume(agent.chatId);
              final back = await restsAgain(world, agent);
              await until(
                () => world.typedInto(back).isNotEmpty,
                what: 'its line',
              );

              expect(world.typedInto(back).map(resumeLineIn), [line]);
            },
          );

          test(
            'when you write "Where were we?" to it at 01:52 and its new terminal rests, '
            'then your message goes in right after Ruddr\'s line.',
            () async {
              await world.chats.agents.sendToChat(
                agent.chatId,
                'Where were we?',
              );
              final back = await restsAgain(world, agent);
              await until(
                () => world.typedInto(back).length == 2,
                what: 'its line, then your message',
              );

              expect(
                [
                  for (final text in world.typedInto(back))
                    resumeLineIn(text) ?? text,
                ],
                [line, 'Where were we?'],
              );
            },
          );

          test(
            'when hc refuses the line as its new terminal rests at 01:52, '
            'then Ruddr tries again a minute later, at 01:53.',
            () async {
              await world.chats.agents.resume(agent.chatId);
              await until(
                () => world.runsFor(agent.chatId).length == 2,
                what: 'its resume',
              );
              world.chats.terminals.refuseSend = 'blocked';
              addTearDown(() => world.chats.terminals.refuseSend = null);
              await world.status(world.latestTerminalOf(agent.chatId), 'idle');
              await until(
                () => world.interruptionOf(agent.chatId)?.nextTryAt != null,
                what: 'its next try',
              );

              expect(
                world.interruptionOf(agent.chatId)?.nextTryAt,
                DateTime.utc(2026, 12, 24, 1, 53),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest with `sleep 300` it left running in the background, its transcript\'s reads held as that command\'s notice comes at 01:10 and you pause the chat,',
        () {
          late ResumeWorld world;
          late HeldReads reads;
          late _Agent agent;

          setUp(() async {
            final path = '${(await scratchFolder()).path}/s683-done.jsonl';
            await writeLines(path, const []);
            reads = HeldReads(path);
            addTearDown(reads.release);
            world = await reads.run(() => worldAt(restedAt));
            final view = await world.chats.launch();
            await world.chats.labelSession(
              view.id,
              sessionId: 's683-done',
              path: path,
            );
            await world.status(view.id, 'idle');
            await until(
              () => world.chats.list.follows(view.chatId),
              what: 'its tail to follow its transcript',
            );
            agent = (agentId: view.id, chatId: view.chatId, path: path);
            await world.writes(path, [
              claudePrompt('u1', 'Run the check.', restedAt),
              claudeBackgroundCall('b1', 'sleep 300', restedAt),
              claudeTaskStarted('b1', restedAt),
              claudeTurnEnd('e1', restedAt),
            ]);
            await untilLeftRunning(world, agent);
            world.clock.moveTo(pausedAt);
            reads.hold();
            await world.writes(path, [
              claudeTaskNotice(
                'b1',
                'Background command "sleep 300" completed',
                pausedAt,
              ),
              claudeTurnEnd('e2', pausedAt),
            ]);
            await untilDone(reads.held, 'the tail\'s read of the notice');
            await world.chats.pause(agent.chatId, session: 's683-done');
          });

          test(
            'when the reads go on, and you resume it at 01:52 and its new terminal rests, '
            'then nothing is typed into it: the command had reported back.',
            () async {
              reads.release();
              await untilEndRead(world, agent);
              world.clock.moveTo(backAt);
              await world.chats.agents.resume(agent.chatId);
              final back = await restsAgain(world, agent);
              // A move of the rules alone, through its record's own queue:
              // whatever its rest brought is asked by then.
              await world.chats.agents.ask(agent.chatId, const m.TeamMoved());

              expect(world.typedInto(back), isEmpty);
            },
          );
        },
      );

      test(
        'Given a Claude chat in its turn on your prompt "Check the parser." at 01:10, your pause waiting for that turn\'s end, '
        'when a restart of WSL ends its terminal at 01:38, and you resume it at 01:52 and its new terminal rests, '
        'then Ruddr\'s one line tells it that WSL restarted at 01:38, ending its turn (S683, the coordinator\'s answer 1).',
        () async {
          final stoppedAt = DateTime.utc(2026, 12, 24, 1, 38);
          final before = await worldAt(pausedAt);
          final agent = await before.idleAgent('s683-cut');
          await before.writes(agent.path, [
            claudePrompt('u1', 'Check the parser.', pausedAt),
          ]);
          await before.status(agent.agentId, 'working');
          await before.chats.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.inTurn ?? false,
            timeout: hangAfter,
          );
          await before.chats.agents.ask(
            agent.chatId,
            const m.Pause(why: m.PauseCause.pauseAll),
          );
          await before.close();

          before.chats.terminals.finishedAway(
            agent.agentId,
            reason: 'stopped_by_restart',
          );
          before.clock.moveTo(stoppedAt);
          final world = await ResumeWorld.start(
            builder,
            clock: before.clock,
            core: before.chats.core,
            terminals: before.chats.terminals,
            onWsl: true,
          );
          await untilEndRead(world, agent);
          world.clock.moveTo(backAt);
          await world.chats.agents.resume(agent.chatId);
          final back = await restsAgain(world, agent);
          await until(
            () => world.typedInto(back).isNotEmpty,
            what: 'its line',
          );

          expect(world.typedInto(back).map(resumeLineIn), [
            'WSL restarted at 01:38, ending your turn: continue where you '
                'stopped.',
          ]);
        },
      );

      test(
        'Given a Codex chat at rest with `sleep 15; echo probe-done` it left running past its turn (the probe up to line 28), which you paused at 21:07, '
        'when you resume it at 21:09 and its new terminal rests, '
        'then Ruddr\'s one line tells it that its terminal ended at 21:07, and that command with it.',
        () async {
          final world = await worldAt(DateTime.utc(2026, 11, 10, 21));
          final agent = await world.idleAgent(
            's683-codex',
            kind: AgentKind.codex,
          );
          await world.writes(
            agent.path,
            fixtureLines('codex/background_commands.jsonl').sublist(0, 28),
          );
          await untilLeftRunning(world, agent);
          world.clock.moveTo(DateTime.utc(2026, 11, 10, 21, 7));
          await world.chats.pause(agent.chatId, session: 's683-codex');
          await untilEndRead(world, agent);

          world.clock.moveTo(DateTime.utc(2026, 11, 10, 21, 9));
          await world.chats.agents.resume(agent.chatId);
          final back = await restsAgain(world, agent);
          await until(
            () => world.typedInto(back).any(isResumeNote),
            what: 'its line',
          );

          expect(
            [for (final text in world.typedInto(back)) ?resumeLineIn(text)],
            [
              'Your terminal ended at 21:07, and with it the command you had '
                  'running, `sleep 15; echo probe-done`: run again what was '
                  'in flight, and go on from there.',
            ],
          );
        },
      );

      test(
        'Given a Grok chat at rest with `sleep 600; echo foxtrot` it left running in the background (S453\'s probe up to line 54, then the server\'s line of its fifth turn\'s end at 05:16:53), which you paused at 05:17, '
        'when you resume it at 05:18 and its new terminal rests, '
        'then Ruddr\'s one line tells it that its terminal ended at 05:17, and that command with it.',
        () async {
          final world = await worldAt(DateTime.utc(2026, 12, 14, 5));
          final agent = await world.idleAgent(
            's453-grok',
            kind: AgentKind.grok,
          );
          await world.writes(agent.path, [
            ...fixtureLines('grok/background.jsonl').sublist(0, 54),
            grokTurn('s453-grok', 5, DateTime.utc(2026, 12, 14, 5, 16, 53)),
          ]);
          await untilLeftRunning(world, agent);
          world.clock.moveTo(DateTime.utc(2026, 12, 14, 5, 17));
          await world.chats.pause(agent.chatId, session: 's453-grok');
          await untilEndRead(world, agent);

          world.clock.moveTo(DateTime.utc(2026, 12, 14, 5, 18));
          await world.chats.agents.resume(agent.chatId);
          final back = await restsAgain(world, agent);
          await until(
            () => world.typedInto(back).any(isResumeNote),
            what: 'its line',
          );

          expect(
            [for (final text in world.typedInto(back)) ?resumeLineIn(text)],
            [
              'Your terminal ended at 05:17, and with it the command you had '
                  'running, `sleep 600; echo foxtrot`: run again what was in '
                  'flight, and go on from there.',
            ],
          );
        },
      );

      test(
        'Given an Antigravity chat at rest, whose transcript tells no command it left running, which you paused at 01:10, '
        'when you resume it at 01:52 and its new terminal rests, '
        'then nothing is typed into it.',
        () async {
          final world = await worldAt(restedAt);
          final agent = await world.idleAgent(
            's683-antigravity',
            kind: AgentKind.antigravity,
          );
          world.clock.moveTo(pausedAt);
          await world.chats.pause(agent.chatId, session: 's683-antigravity');

          world.clock.moveTo(backAt);
          await world.chats.agents.resume(agent.chatId);
          final back = await restsAgain(world, agent);
          // A move of the rules alone, through its record's own queue:
          // whatever its rest brought is asked by then.
          await world.chats.agents.ask(agent.chatId, const m.TeamMoved());

          expect(world.typedInto(back).where(isResumeNote), isEmpty);
        },
      );

      group(
        'Given a Claude chat at rest with `sleep 300` and `dart test` it left running, and one at rest with nothing running, both held by Pause all since 01:10, '
        'when Resume all brings both back at 01:52 and their new terminals rest,',
        () {
          late List<String> waiting;
          late List<String> resting;

          setUpAll(() async {
            final clock = FakeClock(restedAt);
            final world = await PauseWorld.start(builder, now: clock.now);
            world.terminals.createdAt = restedAt;
            Future<int> atRest(String session, List<String> lines) async {
              final view = await world.launch();
              final path = '${(await scratchFolder()).path}/$session.jsonl';
              await writeLines(path, lines);
              await world.labelSession(view.id, sessionId: session, path: path);
              await world.status(view.id, 'idle');
              return view.chatId;
            }

            final testsAt = restedAt.add(const Duration(seconds: 1));
            final both = await atRest('s683-all-waiting', [
              claudePrompt('u1', 'Run both checks.', restedAt),
              claudeBackgroundCall('b1', 'sleep 300', restedAt),
              claudeTaskStarted('b1', restedAt),
              claudeBackgroundCall('b2', 'dart test', testsAt),
              claudeTaskStarted('b2', testsAt),
              claudeTurnEnd('e1', testsAt),
            ]);
            final none = await atRest('s683-all-resting', [
              claudePrompt('u1', 'Say ready.', restedAt),
              claudeTurnEnd('e1', restedAt),
            ]);
            await world.agents.until(
              both,
              (record) => record.liveTerminal?.tasks.length == 2,
              timeout: hangAfter,
            );
            clock.moveTo(pausedAt);
            await world.pauses.pauseAll();
            for (final chatId in [both, none]) {
              await world.agents.until(
                chatId,
                (record) => record.stand is m.Paused,
                timeout: hangAfter,
              );
            }

            clock.moveTo(backAt);
            await world.pauses.resumeAll();
            final typed = <int, List<String> Function()>{};
            for (final chatId in [both, none]) {
              final record = await world.agents.until(
                chatId,
                (record) => record.liveTerminal != null,
                timeout: hangAfter,
              );
              final back = record!.liveTerminal!.address;
              typed[chatId] = () => [
                for (final (method, params) in world.core.calls)
                  if (method == 'terminal.send' && params['terminal'] == back)
                    params['text']! as String,
              ];
              await world.status(back, 'idle');
            }
            await until(() => typed[both]!().isNotEmpty, what: 'its line');
            // A move of the rules alone, through its record's own queue:
            // whatever its rest brought is asked by then.
            await world.agents.ask(none, const m.TeamMoved());
            waiting = typed[both]!();
            resting = typed[none]!();
          });

          test('then the first is told of its two commands, once.', () {
            expect(waiting.map(resumeLineIn), [
              'Your terminal ended at 01:10, and with it the 2 commands you '
                  'had running, `sleep 300` and `dart test`: run again what '
                  'was in flight, and go on from there.',
            ]);
          });

          test('then nothing is typed into the other.', () {
            expect(resting, isEmpty);
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
