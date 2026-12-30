import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeLineIn;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart' show weekWindow;
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeTaskStarted,
        claudeTurnEnd,
        codexLeftRunning,
        codexTurnEnd;
import 'support/fake_clock.dart';
import 'support/handover_fixtures.dart';
import 'support/limit_world.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// The commands an agent left running end with its terminal as its chat
/// moves to another agent, which is told so (S707; other-agents.md, *A chat
/// moves to another agent*; design page 112, `#gets-a`): the note that opens
/// its first turn names them, three and how many more, and when they ended,
/// as the chat moved or before it, as you paused it. Nothing where nothing
/// ran. Going back tells the first agent of its own that ended as it left,
/// once, on the session that left them running (S717), then the same of the
/// other's. A move
/// that fails tells its own agent, by S683's line. Claude's commands hold a
/// move until they end (L445), so one ends them where a limit stopped it,
/// or a pause ended its terminal. The note's other words are
/// handover_test's.
void main() {
  /// How the note's first paragraph ends, before what ended.
  const same = 'the person you work for are the same.';

  withServerpod(
    'The commands a chat\'s move ended',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A world on [clock], whose terminals are made at its time, before
      /// any command a scenario leaves running (mechanics only).
      Future<PauseWorld> worldOn(FakeClock clock) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
          now: clock.now,
        );
        world.terminals.createdAt = clock.now();
        return world;
      }

      /// Writes [lines] to [agent]'s transcript at [path], and waits until
      /// its record holds [running] commands it left running (mechanics
      /// only).
      Future<void> leaves(
        PauseWorld world,
        AgentView agent,
        String path,
        List<String> lines, {
        required int running,
      }) async {
        await appendLines(path, lines);
        await world.agents.until(
          agent.chatId,
          (record) =>
              record.liveTerminal?.address == agent.id &&
              record.liveTerminal?.tasks.length == running,
          timeout: hangAfter,
        );
      }

      /// The first paragraph of the first message typed into [agent].
      String firstParagraph(PauseWorld world, AgentView agent) =>
          world.typedInto(agent.id).first.split('\n').first;

      group(
        'Given Codex in a chat, idle since 14:05 with `npm run dev` it left running,',
        () {
          final leftAt = DateTime(2026, 12, 24, 14, 5);
          late FakeClock clock;
          late PauseWorld world;
          late AgentView codex;
          late String codexFile;

          setUp(() async {
            clock = FakeClock(leftAt);
            world = await worldOn(clock);
            codex = await codexIn(world, session: 's707-a', state: 'idle');
            codexFile = transcriptOf(world, codex);
            await leaves(world, codex, codexFile, [
              ...codexLeftRunning(7071, 'npm run dev', leftAt),
              codexTurnEnd(leftAt),
            ], running: 1);
          });

          test(
            'when your message moves the chat to Claude at 14:31, '
            'then Claude\'s note says that `npm run dev` ended as the chat moved, at 14:31.',
            () async {
              clock.moveTo(DateTime(2026, 12, 24, 14, 31));
              final claude = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Look again.',
                session: 's707-a2',
                path: await newTranscript('s707-a2'),
              );

              expect(
                firstParagraph(world, claude),
                endsWith(
                  '$same As the chat moved at 14:31, `npm run dev` ended.',
                ),
              );
            },
          );

          test(
            'when that command ends by itself at 14:20, and your message moves the chat to Claude at 14:31, '
            'then Claude\'s note says nothing of it.',
            () async {
              await leaves(world, codex, codexFile, [
                jsonEncode({
                  'timestamp': DateTime(
                    2026,
                    12,
                    24,
                    14,
                    20,
                  ).toUtc().toIso8601String(),
                  'type': 'event_msg',
                  'payload': {
                    'type': 'item_completed',
                    'item': {
                      'type': 'CommandExecution',
                      'id': 'exec-7071',
                      'process_id': '7071',
                      'command': ['/bin/bash', '-lc', 'npm run dev'],
                      'aggregated_output': '',
                    },
                  },
                }),
              ], running: 0);
              clock.moveTo(DateTime(2026, 12, 24, 14, 31));
              final claude = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Look again.',
                session: 's707-a3',
                path: await newTranscript('s707-a3'),
              );

              expect(firstParagraph(world, claude), endsWith(same));
            },
          );

          test(
            'when you pause the chat at 14:10, and your message moves it to Claude at 14:31, '
            'then Claude\'s note says that Codex\'s terminal ended at 14:10, and `npm run dev` with it.',
            () async {
              clock.moveTo(DateTime(2026, 12, 24, 14, 10));
              await world.pauses.pause(codex.chatId);
              clock.moveTo(DateTime(2026, 12, 24, 14, 31));
              final claude = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Look again.',
                session: 's707-a4',
                path: await newTranscript('s707-a4'),
              );

              expect(
                firstParagraph(world, claude),
                endsWith(
                  '$same Codex\'s terminal ended at 14:10, and with it the '
                  'command it had running, `npm run dev`.',
                ),
              );
            },
          );

          test(
            'when you pause the chat at 14:10, your message moves it to Claude at 14:31, and another moves it back to Codex at 14:52, '
            'then Codex\'s note says that its own terminal ended at 14:10, and `npm run dev` with it.',
            () async {
              clock.moveTo(DateTime(2026, 12, 24, 14, 10));
              await world.pauses.pause(codex.chatId);
              clock.moveTo(DateTime(2026, 12, 24, 14, 31));
              final claude = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Look again.',
                session: 's707-a5',
                path: await newTranscript('s707-a5'),
              );
              clock.moveTo(DateTime(2026, 12, 24, 14, 52));
              final back = await moveTo(
                world,
                codex.chatId,
                left: claude,
                kind: AgentKind.codex,
                message: 'Back to you.',
                session: 's707-a',
                path: codexFile,
              );

              expect(
                firstParagraph(world, back),
                endsWith(
                  '$same Your terminal ended at 14:10, and with it the '
                  'command you had running, `npm run dev`.',
                ),
              );
            },
          );

          test(
            'when your message moves the chat to Claude at 14:31, and another moves it back at 14:52 to a Codex that comes in on a new session, '
            'then Codex\'s note says nothing of `npm run dev`, which that session never knew.',
            () async {
              clock.moveTo(DateTime(2026, 12, 24, 14, 31));
              final claude = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Look again.',
                session: 's707-a6',
                path: await newTranscript('s707-a6'),
              );
              clock.moveTo(DateTime(2026, 12, 24, 14, 52));
              final back = await moveTo(
                world,
                codex.chatId,
                left: claude,
                kind: AgentKind.codex,
                message: 'Back to you.',
                session: 's707-a7',
                path: await newTranscript('s707-a7'),
              );

              expect(firstParagraph(world, back), endsWith(same));
            },
          );

          test(
            'when your message would move the chat to Claude at 14:31, whose run hc refuses, and Codex is back on its thread, idle, '
            'then Codex is typed only that its own terminal ended at 14:31, and `npm run dev` with it.',
            () async {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) =>
                  method == 'terminal.run' &&
                      (params['argv'] as List?)?.contains('claude') == true
                  ? throw FakeHcError('refused', 'no room for it')
                  : answer(method, params);
              clock.moveTo(DateTime(2026, 12, 24, 14, 31));
              await world.agents.pickAgent(
                codex.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );
              await world.agents.sendToChat(
                codex.chatId,
                'Look again.',
                sendId: 's707-a-send',
              );
              final back = await movedAgentIn(
                world,
                codex.chatId,
                left: codex,
                session: 's707-a',
                path: codexFile,
              );
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf('s707-a-send')).kind ==
                    SendFateKind.refused,
                what: 'your message back in its box',
              );
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'Codex\'s line',
              );

              expect(world.typedInto(back.id).map(resumeLineIn), [
                'Your terminal ended at 14:31, and with it the command '
                    'you had running, `npm run dev`: look at what it had done '
                    'before you run it again, and go on from there.',
              ]);
            },
          );
        },
      );

      test(
        'Given Codex in a chat, idle with five commands it left running, `npm run dev`, `dart test`, `sleep 300`, `tail -f app.log` and `make watch`, in that order, '
        'when your message moves the chat to Claude at 14:31, '
        'then Claude\'s note names the first three and says 2 more ended with them.',
        () async {
          final leftAt = DateTime(2026, 12, 24, 14, 5);
          final clock = FakeClock(leftAt);
          final world = await worldOn(clock);
          final codex = await codexIn(world, session: 's707-b', state: 'idle');
          DateTime after(int seconds) => leftAt.add(Duration(seconds: seconds));
          await leaves(world, codex, transcriptOf(world, codex), [
            ...codexLeftRunning(7071, 'npm run dev', after(1)),
            ...codexLeftRunning(7072, 'dart test', after(2)),
            ...codexLeftRunning(7073, 'sleep 300', after(3)),
            ...codexLeftRunning(7074, 'tail -f app.log', after(4)),
            ...codexLeftRunning(7075, 'make watch', after(5)),
            codexTurnEnd(after(6)),
          ], running: 5);

          clock.moveTo(DateTime(2026, 12, 24, 14, 31));
          final claude = await moveTo(
            world,
            codex.chatId,
            left: codex,
            kind: AgentKind.claude,
            message: 'Look again.',
            session: 's707-b2',
            path: await newTranscript('s707-b2'),
          );

          expect(
            firstParagraph(world, claude),
            endsWith(
              '$same As the chat moved at 14:31, `npm run dev`, `dart test`, '
              '`sleep 300` and 2 more ended.',
            ),
          );
        },
      );

      group(
        'Given a chat that moved from Claude to Codex at 14:31 with nothing running, Codex idle with `make watch` it left running,',
        () {
          final movedAt = DateTime(2026, 12, 24, 14, 31);
          late FakeClock clock;
          late PauseWorld world;
          late AgentView codex;
          late String claudeFile;
          late String codexFile;

          setUp(() async {
            clock = FakeClock(DateTime(2026, 12, 24, 14, 5));
            world = await worldOn(clock);
            final claude = await claudeIn(
              world,
              session: 's707-c1',
              state: 'idle',
            );
            claudeFile = transcriptOf(world, claude);
            codexFile = await newTranscript('s707-c2');
            clock.moveTo(movedAt);
            codex = await moveTo(
              world,
              claude.chatId,
              left: claude,
              kind: AgentKind.codex,
              message: 'Look again.',
              session: 's707-c2',
              path: codexFile,
              labelledNow: true,
            );
            await leaves(world, codex, codexFile, [
              ...codexLeftRunning(7071, 'make watch', movedAt),
              codexTurnEnd(movedAt),
            ], running: 1);
          });

          test(
            'when your message moves the chat back to Claude at 14:52, '
            'then Claude\'s note says that `make watch` ended as the chat moved, at 14:52, and nothing else is typed into it.',
            () async {
              clock.moveTo(DateTime(2026, 12, 24, 14, 52));
              final back = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Back to you.',
                session: 's707-c1',
                path: claudeFile,
              );

              expect(
                [firstParagraph(world, back), world.typedInto(back.id).length],
                [
                  endsWith(
                    '$same As the chat moved at 14:52, `make watch` ended.',
                  ),
                  1,
                ],
              );
            },
          );

          test(
            'when it moves back to Claude at 14:52, which leaves `sleep 300` running, you pause it at 15:00, and your message moves it to Codex again at 15:10, '
            'then Codex\'s note says first that its own `make watch` ended as the chat moved, at 14:52, then that Claude\'s terminal ended at 15:00, and `sleep 300` with it (S717).',
            () async {
              final backAt = DateTime(2026, 12, 24, 14, 52);
              clock.moveTo(backAt);
              final back = await moveTo(
                world,
                codex.chatId,
                left: codex,
                kind: AgentKind.claude,
                message: 'Back to you.',
                session: 's707-c1',
                path: claudeFile,
              );
              await leaves(world, back, claudeFile, [
                claudeBackgroundCall('c1', 'sleep 300', backAt),
                claudeTaskStarted('c1', backAt),
                claudeTurnEnd('end-c1', backAt),
              ], running: 1);
              clock.moveTo(DateTime(2026, 12, 24, 15));
              await world.pauses.pause(codex.chatId);
              clock.moveTo(DateTime(2026, 12, 24, 15, 10));
              final again = await moveTo(
                world,
                codex.chatId,
                left: back,
                kind: AgentKind.codex,
                message: 'And you again.',
                session: 's707-c2',
                path: codexFile,
              );

              expect(
                firstParagraph(world, again),
                endsWith(
                  '$same As the chat moved at 14:52, your `make watch` ended. '
                  'Claude\'s terminal ended at 15:00, and with it the '
                  'command it had running, `sleep 300`.',
                ),
              );
            },
          );

          test(
            'when it moves back to Claude at 14:52, to Codex again at 15:10, to Claude at 15:20 and to Codex at 15:30, with nothing more left running, '
            'then Codex\'s note at 15:30 says nothing of `make watch`, told at 15:10.',
            () async {
              var last = codex;
              for (final (at, kind) in [
                (DateTime(2026, 12, 24, 14, 52), AgentKind.claude),
                (DateTime(2026, 12, 24, 15, 10), AgentKind.codex),
                (DateTime(2026, 12, 24, 15, 20), AgentKind.claude),
                (DateTime(2026, 12, 24, 15, 30), AgentKind.codex),
              ]) {
                clock.moveTo(at);
                // Each move makes a terminal of its own, after what an
                // earlier one left running.
                world.terminals.createdAt = at;
                final claude = kind == AgentKind.claude;
                last = await moveTo(
                  world,
                  codex.chatId,
                  left: last,
                  kind: kind,
                  message: 'Go on.',
                  session: claude ? 's707-c1' : 's707-c2',
                  path: claude ? claudeFile : codexFile,
                );
              }

              expect(firstParagraph(world, last), endsWith(same));
            },
          );
        },
      );

      test(
        'Given Claude in a chat with `sleep 300` it left running, its turn stopped on its week\'s limit at 09:00, '
        'when your message moves the chat to Codex at 09:20, before the limit resets, '
        'then Codex\'s note says that `sleep 300` ended as the chat moved, at 09:20.',
        () async {
          final stoppedAt = DateTime(2026, 12, 24, 9);
          final weekBack = DateTime(2026, 12, 27, 14);
          final clock = FakeClock(stoppedAt);
          final world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 50, resetsAt: weekBack)],
            models: await listing(handoverModels),
          );
          final chats = world.chats.chats;
          chats.terminals.createdAt = stoppedAt;
          final claude = await world.chatOn('Main', 's707-d');
          await world.chats.writes(claude.path, [
            claudeBackgroundCall('d1', 'sleep 300', stoppedAt),
            claudeTaskStarted('d1', stoppedAt),
          ]);
          await chats.agents.until(
            claude.chatId,
            (record) => record.liveTerminal?.tasks.length == 1,
            timeout: hangAfter,
          );
          await world.limitOf(
            claude,
            id: 'limit-d',
            at: stoppedAt,
            resetsAt: weekBack,
            rateLimitType: 'seven_day',
          );

          clock.moveTo(DateTime(2026, 12, 24, 9, 20));
          await chats.agents.pickAgent(
            claude.chatId,
            NextAgent(agentKind: AgentKind.codex),
          );
          await chats.agents.sendToChat(claude.chatId, 'Go on with Codex.');
          await until(
            () => world.chats
                .runsFor(claude.chatId)
                .any((argv) => argv.contains('codex')),
            what: 'Codex\'s run',
          );
          final codex = world.chats.latestTerminalOf(claude.chatId);
          await world.chats.status(codex, 'idle');
          await until(
            () => world.chats.typedInto(codex).isNotEmpty,
            what: 'Codex\'s first message',
          );

          expect(
            world.chats.typedInto(codex).first.split('\n').first,
            endsWith('$same As the chat moved at 09:20, `sleep 300` ended.'),
          );
        },
      );
    },
  );
}
