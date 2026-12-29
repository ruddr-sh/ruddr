import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show formDigest;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show codexPrompt, codexReply, codexTokenCount;
import 'support/fake_clock.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/resume_world.dart';

/// Codex's lines prove its turn asks as Claude's do (S225; S207): your
/// message, as Codex records it, and Ruddr's resume note, are each known by
/// their line, and their turn's end closes them. A turn that ends with one
/// still typed, no line of it read, is logged, its chat, ask and form
/// named, so a proof that doesn't match shows in the server's log: live, only
/// the server's look at its agent at rest closes it (S752), and a restart's
/// read back closes it unproven once hc rests (S296, R4).
void main() {
  withServerpod(
    'A Codex agent\'s turn asks proven by its lines',
    (builder, _) {
      /// What the server logged, of [lines], of turns that ended with an ask
      /// typed still.
      List<String> untaken(List<String> lines) => [
        for (final line in lines)
          if (line.contains('typed still')) line,
      ];

      /// Your message's form, as its record knows it.
      final form = formDigest('Check the parser.');

      /// A time a moment from now, to the millisecond, as transcripts date
      /// their lines (mechanics only).
      DateTime soon(int ms) => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch + ms,
        isUtc: true,
      );

      group(
        'Given a resting Codex agent your message "Check the parser." went into,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await codexIn(world, session: 's225-yours', state: 'idle');
            await world.agents.sendToChat(agent.chatId, 'Check the parser.');
          });

          test(
            'when its transcript shows it taken, as Codex records your message, and its turn ended, '
            'then it rests.',
            () async {
              final took = soon(100);
              await appendLines(transcriptOf(world, agent), [
                codexPrompt('prompt-yours', 'Check the parser.', took),
                codexReply('reply-yours', 'Done.', took),
                codexTurnEnd(soon(200)),
              ]);
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          test(
            'when its transcript shows another message, "Something else", taken and its turn ended, '
            'then the server logs that turn\'s end with your message\'s ask typed still, naming the chat, the ask and its form, '
            'and the ask stays typed, untaken.',
            () async {
              final ended = soon(200);
              await appendLines(transcriptOf(world, agent), [
                codexPrompt('prompt-other', 'Something else', soon(100)),
                codexTurnEnd(ended),
              ]);
              await until(
                () => untaken(world.logLines).isNotEmpty,
                what: 'its log',
              );
              final ask = world.agents
                  .recordOf(agent.chatId)!
                  .asks
                  .singleWhere((it) => it.form == form);

              expect(
                [untaken(world.logLines), ask.phase, ask.takenAt],
                [
                  [
                    'chat ${agent.chatId}\'s turn ended at '
                        '${ended.toIso8601String()} with ask ${ask.id} typed '
                        'still, no line of it in its transcript: message, '
                        'form $form',
                  ],
                  m.AskPhase.typed,
                  null,
                ],
              );
            },
          );

          test(
            'when its transcript shows another message, "Something else", taken and its turn failing on a lost connection, '
            'then the server logs that failure with your message\'s ask typed still, naming the chat, the ask and its form, '
            'and the ask stays typed, untaken.',
            () async {
              final failed = soon(200);
              await appendLines(transcriptOf(world, agent), [
                codexPrompt('prompt-other', 'Something else', soon(100)),
                codexFailedEnd(failed, 'http_connection_failed'),
              ]);
              await until(
                () => untaken(world.logLines).isNotEmpty,
                what: 'its log',
              );
              final ask = world.agents
                  .recordOf(agent.chatId)!
                  .asks
                  .singleWhere((it) => it.form == form);

              expect(
                [untaken(world.logLines), ask.phase, ask.takenAt],
                [
                  [
                    'chat ${agent.chatId}\'s turn ended at '
                        '${failed.toIso8601String()} with ask ${ask.id} typed '
                        'still, no line of it in its transcript: message, '
                        'form $form',
                  ],
                  m.AskPhase.typed,
                  null,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex agent your message "Check the parser." went into, as the server stopped, '
        'and its transcript, meanwhile, showing it taken, a turn of many lines after it, another message, "Also check the tokenizer.", taken, and that turn\'s end,',
        () {
          late PauseWorld before;
          late AgentView agent;
          late DateTime took;

          setUp(() async {
            before = await PauseWorld.start(builder);
            agent = await codexIn(
              before,
              session: 's225-restart',
              state: 'idle',
            );
            await before.agents.sendToChat(agent.chatId, 'Check the parser.');
            await before.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any(
                (it) => it.form == form && it.phase == m.AskPhase.typed,
              ),
            );
            await before.close();
            took = soon(1000);
            final ended = took.add(const Duration(seconds: 5));
            // Enough of them that a start's summary reads the turn's end
            // before its read back reaches the take (S225's review).
            final busy = jsonEncode({
              'timestamp': took
                  .add(const Duration(seconds: 1))
                  .toIso8601String(),
              'type': 'event_msg',
              'payload': {'type': 'agent_progress', 'output': 'x' * 512},
            });
            await appendLines(transcriptOf(before, agent), [
              codexPrompt('prompt-yours', 'Check the parser.', took),
              for (var line = 0; line < 4300; line++) busy,
              codexPrompt(
                'prompt-also',
                'Also check the tokenizer.',
                ended.subtract(const Duration(seconds: 1)),
              ),
              codexReply('reply-also', 'Done.', ended),
              codexTokenCount(300, ended),
              codexTurnEnd(ended),
            ]);
          });

          test(
            'when the server starts again, '
            'then its read back proves your message taken, and no turn\'s end is logged with it typed still.',
            () async {
              final logs = <String>[];
              // Its sessions' titles read as `run` reads them.
              final titles = SessionTitles.inHomes({
                AgentKind.codex: (await scratchFolder()).path,
              });
              addTearDown(titles.close);
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                log: logs.add,
                titles: titles,
              );
              await after.list.summarized.timeout(hangAfter);
              final record = await after.agents.until(
                agent.chatId,
                (record) => record.asks.any(
                  (it) => it.form == form && it.phase == m.AskPhase.answered,
                ),
                timeout: hangAfter,
              );
              final ask = record?.asks.singleWhere((it) => it.form == form);

              expect([ask?.takenAt, untaken(logs)], [took, <String>[]]);
            },
          );
        },
      );

      group(
        'Given a Codex agent your message "Check the parser." went into, as the server stopped, '
        'and its transcript, meanwhile, showing another message, "Continue the check.", taken, its turn failing on a lost connection, '
        'then another, "Check the connection.", taken and its turn ended,',
        () {
          late PauseWorld before;
          late AgentView agent;
          late DateTime failed;
          late DateTime ended;

          setUp(() async {
            before = await PauseWorld.start(builder);
            agent = await codexIn(
              before,
              session: 's225-replay-failed',
              state: 'idle',
            );
            await before.agents.sendToChat(agent.chatId, 'Check the parser.');
            await before.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any(
                (it) => it.form == form && it.phase == m.AskPhase.typed,
              ),
            );
            await before.close();
            final began = soon(1000);
            failed = began.add(const Duration(seconds: 1));
            ended = began.add(const Duration(seconds: 3));
            await appendLines(transcriptOf(before, agent), [
              codexPrompt('prompt-continue', 'Continue the check.', began),
              codexFailedEnd(failed, 'http_connection_failed'),
              codexPrompt(
                'prompt-connection',
                'Check the connection.',
                began.add(const Duration(seconds: 2)),
              ),
              codexReply('reply-connection', 'The connection is back.', ended),
              codexTurnEnd(ended),
            ]);
          });

          test(
            'when the server starts again, '
            'then its read back logs both turns\' ends with your message\'s ask typed still, the failed one first, naming the chat, the ask and its form, '
            'and the ask, untaken, closes unproven once hc says it rests: those turns ended after it with no line of it (S296, R4).',
            () async {
              final logs = <String>[];
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                log: logs.add,
              );
              await until(
                () => untaken(
                  logs,
                ).any((line) => line.contains(ended.toIso8601String())),
                what: 'its log of the later turn',
              );
              final record = await after.agents.until(
                agent.chatId,
                (record) => record.asks.any(
                  (it) => it.form == form && it.phase != m.AskPhase.typed,
                ),
                timeout: hangAfter,
              );
              final ask = (record ?? after.agents.recordOf(agent.chatId)!).asks
                  .singleWhere((it) => it.form == form);
              String endedWith(DateTime at) =>
                  'chat ${agent.chatId}\'s turn ended at '
                  '${at.toIso8601String()} with ask ${ask.id} typed still, '
                  'no line of it in its transcript: message, form $form';

              expect(
                [untaken(logs), ask.phase, ask.takenAt],
                [
                  [endedWith(failed), endedWith(ended)],
                  m.AskPhase.unproven,
                  null,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex agent whose turn failed on a lost connection at 17:00, Ruddr\'s resume note typed into it at its try at 17:01,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            );
            agent = await world.idleAgent(
              's225-resume',
              kind: AgentKind.codex,
            );
            await world.writes(agent.path, [
              codexFailedEnd(
                DateTime.utc(2026, 11, 20, 17),
                'http_connection_failed',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(() => world.interruptionOf(agent.chatId) != null);
            world.clock.moveTo(world.interruptionOf(agent.chatId)!.nextTryAt!);
            await until(
              () => world.typedInto(agent.agentId).contains(resumeNote),
            );
          });

          test(
            'when its transcript shows the note taken at 17:01:01, as Codex records it, and its turn ended at 17:01:05, '
            'then the note\'s ask closes, answered, taken at 17:01:01.',
            () async {
              await world.writes(agent.path, [
                codexPrompt(
                  'note-1',
                  resumeNote,
                  DateTime.utc(2026, 11, 20, 17, 1, 1),
                ),
                codexTurnEnd(DateTime.utc(2026, 11, 20, 17, 1, 5)),
              ]);
              final record = await world.chats.agents.until(
                agent.chatId,
                (record) => record.asks.any(
                  (it) =>
                      it.what == m.Typing.resumeNote &&
                      it.phase == m.AskPhase.answered,
                ),
                timeout: hangAfter,
              );
              final note = record?.asks
                  .where((it) => it.what == m.Typing.resumeNote)
                  .lastOrNull;

              expect(
                (note?.phase, note?.takenAt),
                (m.AskPhase.answered, DateTime.utc(2026, 11, 20, 17, 1, 1)),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
