import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/grok/grok_reads.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/kept_scans.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart';
import 'support/grok_kit.dart';

/// What a Grok chat left running past its turn shows on its row until it
/// reports back (S453; shell.md, *Quiet marks, never calls*: "A command
/// left running in the background counts until it reports back"), as
/// Claude's and Codex's do: a command its shell ran in the background,
/// asked or past its wait, and a subagent it ran in the background, each
/// from the call whose result named its task until the notice of its end,
/// or an await that saw it end. On S453's probe of Grok 2.0.15 (grok-4.7):
/// its kit's store (history/background) and its reader's lines
/// (background.jsonl); S429's, where Grok killed a command and then
/// awaited it (history/notices-failed, notices-failed.jsonl); and S429's
/// notices, where Grok's notices of what a command printed came before the
/// one of its end (notices.jsonl).
void main() {
  const probe = '4e1ea49c-4373-483e-bef7-ff6a089c8101';
  const failed = '22204711-a17f-4c8c-a9fb-0784e4abd253';

  /// The lines of fixture [name] from line [from] to line [to], counting
  /// from 1.
  List<String> lines(String name, int from, int to) =>
      fixtureLines(name).sublist(from - 1, to);

  const background = 'grok/background.jsonl';
  const notices = 'grok/notices-failed.jsonl';
  const ticks = 'grok/notices.jsonl';

  group(
    'Given the store of S453\'s probe session (history/background), where Grok left `sleep 300`, a subagent, `sleep 40; echo delta` past its wait, `sleep 600; echo foxtrot` and `sleep 30; echo golf` running in the background,',
    () {
      group('when Grok\'s reader reads it,', () {
        late List<Map<String, Object?>> read;

        setUpAll(() async {
          read = await GrokReader(
            node: grokNode(),
            sessions: await sessionsAt('background', probe),
          ).read(probe);
        });

        test(
          'then the line of each of those calls names the task its result left running, and no other call\'s line names one.',
          () {
            expect(
              [
                for (final line in read)
                  if (line['type'] == 'toolCall')
                    (line['tool'], line['background']),
              ],
              [
                ('shellToolCall', '448782'),
                ('getMcpToolsToolCall', null),
                ('shellToolCall', null),
                ('getMcpToolsToolCall', null),
                ('taskToolCall', '1638a09f-faaa-41f3-93b9-219abd53a33a'),
                ('shellToolCall', '448783'),
                ('getMcpToolsToolCall', null),
                ('readToolCall', null),
                ('shellToolCall', '448784'),
                ('shellToolCall', '294927'),
                ('getMcpToolsToolCall', null),
                ('awaitToolCall', null),
              ],
            );
          },
        );

        test(
          'then the line of the await that returned while `sleep 30; echo golf` ran names no task it saw end.',
          () {
            expect(
              read.singleWhere((line) => line['tool'] == 'awaitToolCall'),
              isNot(contains('ends')),
            );
          },
        );
      });
    },
  );

  test(
    'Given the store of S429\'s probe session (history/notices-failed), where Grok ran `sleep 60` in the background, killed it with its shell\'s `kill` and then awaited it, '
    'when Grok\'s reader reads it, '
    'then the await\'s line names `sleep 60`\'s task as one it saw end.',
    () async {
      final read = await GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('notices-failed', failed),
      ).read(failed);

      expect(
        [
          for (final line in read)
            if (line['tool'] == 'awaitToolCall') line['ends'],
        ],
        [
          ['365413'],
        ],
      );
    },
  );

  test(
    'Given a Grok turn whose shell ran `git status; ruddr wake at 11:00`, which printed the branch and `w5 · wakes you at 11:00`, '
    'when Grok\'s reader reads it, '
    'then the call\'s line names the wake w5, and nothing else of what it printed (S966).',
    () async {
      final read = await grokLinesOfTurns([
        {
          'agentConversationTurn': {
            'userMessage': {'text': 'Look again at 11:00.', 'messageId': 'm1'},
            'steps': [
              {
                'toolCall': {
                  'toolCallId': 'call-wake',
                  'shellToolCall': {
                    'args': {'command': 'git status; ruddr wake at 11:00'},
                    'result': {
                      'success': {
                        'stdout': 'On branch harbor\nw5 · wakes you at 11:00\n',
                      },
                    },
                  },
                },
              },
            ],
          },
        },
      ]);

      final call = read.singleWhere((line) => line['type'] == 'toolCall');
      expect(
        [call['wakes'], jsonEncode(call).contains('On branch')],
        [
          ['w5'],
          false,
        ],
      );
    },
  );

  group(
    'Given the lines of S541\'s probe session (loop-again.jsonl), where your /loop 1m set a loop every minute, its command task 26025, and the session was resumed,',
    () {
      test(
        'when Grok\'s background reader reads them through that command\'s call, at 07:42:36, '
        'then it holds the loop\'s command as its one wake, due a minute after its call, and no command running (S541).',
        () async {
          final path = '${(await scratchFolder()).path}/loop-again.jsonl';
          await writeLines(
            path,
            linesThrough('grok/loop-again.jsonl', '"background":"26025"'),
          );

          final left = await GrokCommands(path).left();

          expect(
            [
              [for (final (cron: _, :due, since: _) in left.wakes) due],
              left.commands.length,
            ],
            [
              [DateTime.parse('2026-12-20T07:43:36.334Z')],
              0,
            ],
          );
        },
      );

      test(
        'when Grok\'s background reader reads them through the first message after the resume, at 07:42:47, whose reminder names 26025 killed, '
        'then it holds no wake: the loop\'s command ended with its process (S541).',
        () async {
          final path = '${(await scratchFolder()).path}/loop-again.jsonl';
          await writeLines(
            path,
            linesThrough('grok/loop-again.jsonl', '"ends":["26025"]'),
          );

          final left = await GrokCommands(path).left();

          expect(left.wakes, isEmpty);
        },
      );
    },
  );

  withServerpod(
    'A Grok chat\'s work left running',
    (builder, _) {
      Future<T> withSession<T>(Future<T> Function(Session) action) =>
          action(builder.build());

      /// What a server keeps its transcripts' scans in, the database's
      /// (mechanics only).
      KeptScans keeping() => KeptScans(
        DatabaseScanKeeps(withSession),
        keepAfter: const Duration(milliseconds: 10),
        log: (_) {},
      );

      /// A Grok chat in [world] whose transcript, as its mirror writes it,
      /// holds [written], its terminal made at [created], hc reporting it
      /// [state]: its agent and its transcript's path (mechanics only).
      Future<(AgentView, String)> grokChat(
        ChatWorld world,
        List<String> written, {
        required DateTime created,
        required String state,
      }) async {
        world.terminals.createdAt = created;
        final agent = await world.launch(kind: AgentKind.grok);
        final path = '${(await scratchFolder()).path}/$probe.jsonl';
        await writeLines(path, written);
        await world.labelSession(agent.id, sessionId: probe, path: path);
        world.terminals.status(agent.id, state);
        return (agent, path);
      }

      /// What [chatId]'s row shows running in [world]: its command, whether
      /// that is code, and since when.
      (String?, bool?, DateTime?) runningIn(ChatWorld world, int chatId) {
        final row = world.list.rowOf(chatId);
        return (
          row?.runningCommand,
          row?.runningCommandCode,
          row?.runningSince,
        );
      }

      /// Waits until [chatId]'s row in [world] shows [command] running, or
      /// none.
      Future<void> untilRunning(
        ChatWorld world,
        int chatId,
        String? command,
      ) => until(
        () => world.list.rowOf(chatId)?.runningCommand == command,
        what: 'its row to show ${command ?? 'nothing'} running',
      );

      /// Before any of S453's probe's lines: the terminal that wrote them.
      final beforeProbe = DateTime.utc(2026, 12, 14, 5);

      group(
        'Given a Grok chat at rest that left `sleep 300` running in the background, then ran `kill` on its pid in its shell, its turn ended (the probe up to line 12),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              lines(background, 1, 12),
              created: beforeProbe,
              state: 'idle',
            );
            await untilRunning(world, agent.chatId, 'sleep 300');
          });

          test(
            'when its row is read, '
            'then it shows `sleep 300` running, as code, since its call.',
            () {
              expect(runningIn(world, agent.chatId), (
                'sleep 300',
                true,
                DateTime.parse('2026-12-14T05:08:44.626Z'),
              ));
            },
          );

          test(
            'when Grok\'s notice that it ended by SIGTERM comes (lines 13 to 16), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(background, 13, 16));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok chat at rest that left a subagent running in the background, "Sleep then reply done", its turn ended (the probe up to line 25),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              lines(background, 1, 25),
              created: beforeProbe,
              state: 'idle',
            );
            await untilRunning(world, agent.chatId, 'Sleep then reply done');
          });

          test(
            'when its row is read, '
            'then it shows the subagent running by its description, as words, since its call.',
            () {
              expect(runningIn(world, agent.chatId), (
                'Sleep then reply done',
                false,
                DateTime.parse('2026-12-14T05:09:58.248Z'),
              ));
            },
          );

          test(
            'when Grok\'s notice of the subagent\'s end comes (lines 26 to 29), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(background, 26, 29));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok chat at rest whose `sleep 40; echo delta`, run in the foreground, went on in the background past its 5 s wait, its turn ended (the probe up to line 36),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              lines(background, 1, 36),
              created: beforeProbe,
              state: 'idle',
            );
            await untilRunning(world, agent.chatId, 'sleep 40; echo delta');
          });

          test(
            'when its row is read, '
            'then it shows `sleep 40; echo delta` running since its call.',
            () {
              expect(runningIn(world, agent.chatId), (
                'sleep 40; echo delta',
                true,
                DateTime.parse('2026-12-14T05:13:04.304Z'),
              ));
            },
          );

          test(
            'when Grok\'s notice of its end comes (lines 37 to 40), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(background, 37, 40));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok chat at rest that left `sleep 30; echo golf` running in the background and awaited it once, the await returning while it ran, its turn ended (the probe up to line 64), its terminal made by the resume after the restart that ended `sleep 600; echo foxtrot`,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              lines(background, 1, 64),
              created: DateTime.parse('2026-12-14T05:17:47Z'),
              state: 'idle',
            );
            await untilRunning(world, agent.chatId, 'sleep 30; echo golf');
          });

          test(
            'when its row is read, '
            'then it shows `sleep 30; echo golf` running since its call.',
            () {
              expect(runningIn(world, agent.chatId), (
                'sleep 30; echo golf',
                true,
                DateTime.parse('2026-12-14T05:19:03.124Z'),
              ));
            },
          );

          test(
            'when Grok\'s notice of its end comes (lines 65 to 67), '
            'then nothing shows running, `sleep 600; echo foxtrot` included, which the restart ended with its process.',
            () async {
              await appendLines(path, lines(background, 65, 67));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok chat at rest that left its ticks, `for i in 1 2; do echo tick\$i; sleep 4; done`, running in the background, watching what they print, and Grok\'s two notices of what they printed came, each a turn of Grok\'s own that ended (S429\'s probe up to line 82),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              lines(ticks, 1, 82),
              created: DateTime.utc(2026, 12, 11, 13),
              state: 'idle',
            );
            await untilRunning(
              world,
              agent.chatId,
              r'for i in 1 2; do echo tick$i; sleep 4; done',
            );
          });

          test(
            'when its row is read, '
            'then it shows the ticks running, as code, since their call, past both notices of what they printed.',
            () {
              expect(runningIn(world, agent.chatId), (
                r'for i in 1 2; do echo tick$i; sleep 4; done',
                true,
                DateTime.parse('2026-12-11T13:36:45.685Z'),
              ));
            },
          );

          test(
            'when Grok\'s notice of their end comes (line 83), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(ticks, 83, 83));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok chat at work that left `sleep 60` running in the background, then ran `kill` on its pid in its shell (S429\'s probe up to line 28),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              lines(notices, 1, 28),
              created: DateTime.utc(2026, 12, 11, 13),
              state: 'working',
            );
            await untilRunning(world, agent.chatId, 'sleep 60');
          });

          test(
            'when Grok\'s await that saw it end comes, with no notice after (lines 29 to 31), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(notices, 29, 31));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok chat at rest whose transcript its mirror wrote before S453, its calls naming no task: `sleep 300`\'s, then the notice of its end (the probe up to line 16, each call\'s line as it was then),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(
              world,
              [
                for (final line in lines(background, 1, 16))
                  jsonEncode(
                    (jsonDecode(line) as Map<String, Object?>)
                      ..remove('background'),
                  ),
              ],
              created: beforeProbe,
              state: 'idle',
            );
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.latestLineAt != null,
            );
          });

          test(
            'when its mirror\'s first follow after S453 writes `sleep 300`\'s line again, naming its task (line 6), and Grok then runs a subagent in the background until its end (lines 17 to 29), '
            'then nothing shows running once the subagent ended, `sleep 300` included.',
            () async {
              await appendLines(path, [
                ...lines(background, 6, 6),
                ...lines(background, 17, 25),
              ]);
              await untilRunning(
                world,
                agent.chatId,
                'Sleep then reply done',
              );
              await appendLines(path, lines(background, 26, 29));
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.runningCommand !=
                    'Sleep then reply done',
                what: 'its row to read the subagent\'s end',
              );

              expect(runningIn(world, agent.chatId), (null, null, null));
            },
          );
        },
      );

      group(
        'Given a Grok transcript where `sleep 300` runs (the probe up to line 12), scanned to its end and kept as the server stopped,',
        () {
          late int chatId;
          late String path;
          late int readTo;

          setUp(() async {
            chatId = (await Chat.db.insertRow(
              builder.build(),
              withState(
                Chat(
                  agentKind: AgentKind.grok,
                  cwd: '/scratch/s453',
                  createdAt: beforeProbe,
                ),
                const AgentColumns(),
              ),
            )).id!;
            path = '${(await scratchFolder()).path}/$probe.jsonl';
            await writeLines(path, lines(background, 1, 12));
            final kept = keeping();
            await (GrokCommands(path)..keepIn(kept, chatId)).left();
            await kept.keepNow();
            readTo = await File(path).length();
          });

          group('when the server starts again and reads its commands,', () {
            late CountedReads reads;
            late List<BackgroundCommand> running;

            setUp(() async {
              reads = CountedReads(only: (read) => read == path);
              final reader = GrokCommands(path)..keepIn(keeping(), chatId);
              running = (await reads.run(reader.left)).commands;
            });

            test('then `sleep 300` runs, as code, since its call.', () {
              expect(running, [
                (
                  command: 'sleep 300',
                  code: true,
                  since: DateTime.parse('2026-12-14T05:08:44.626Z'),
                ),
              ]);
            });

            test(
              'then it reads none of the transcript before where its scan stopped but the bytes its mark checks.',
              () {
                expect([
                  for (final range in reads.ranges)
                    if (range.start < readTo - FileTail.checked) range,
                ], isEmpty);
              },
            );
          });

          test(
            'when the notice of its end is written while the server is down (lines 13 to 16), and the server starts again and reads its commands, '
            'then none runs.',
            () async {
              await appendLines(path, lines(background, 13, 16));

              final left = await (GrokCommands(
                path,
              )..keepIn(keeping(), chatId)).left();

              expect(left.commands, isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
