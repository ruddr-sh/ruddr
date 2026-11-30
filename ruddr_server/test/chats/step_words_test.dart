import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// Every agent gives its words for what it does now through the contract
/// (S255; live-line/p1 A; other-agents.md, part 4): its chat's row carries
/// them in its status's message, the one field the app reads them from to
/// name each step on the chat's line. Claude's are what it reports to hc,
/// Codex's its newest progress note in the turn, and an agent that gives
/// neither has none. Each scenario plays its agent's recorded kit.
void main() {
  withServerpod(
    'An agent\'s words for what it does now',
    (sessionBuilder, _) {
      /// Gives [agent], in [world], a transcript, a scratch file of [lines],
      /// as its session's hook labels it, [source] telling how it began.
      /// Returns the transcript's path.
      Future<String> sessionOf(
        ChatWorld world,
        AgentView agent,
        List<String> lines, {
        String source = 'startup',
      }) async {
        final path = '${(await scratchFolder()).path}/session.jsonl';
        await writeLines(path, lines);
        await world.labelSession(
          agent.id,
          sessionId: 's-1',
          path: path,
          source: source,
        );
        return path;
      }

      group(
        'Given a live Codex chat hc reports working, whose transcript holds nothing yet,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.working,
            );
          });

          group(
            'when L220\'s probe\'s turn is written through its prompt of 17:45:37.191,',
            () {
              setUp(() async {
                await appendLines(
                  path,
                  linesThrough('codex/progress_notes.jsonl', '"UserMessage"'),
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.latestMessageAt ==
                      DateTime.utc(2026, 11, 25, 17, 45, 37, 191),
                );
              });

              test('then its row says it at work with no words.', () {
                final status = world.list.rowOf(agent.chatId)!.status;

                expect(
                  (status?.state, status?.message),
                  (AgentState.working, null),
                );
              });
            },
          );

          group(
            'when the turn is written through its first progress note and the call of 17:45:39.607 after it, all at once,',
            () {
              late List<ChatListRow> rows;

              setUp(() async {
                rows = rowsTold(world, agent.chatId);
                await appendLines(
                  path,
                  linesThrough(
                    'codex/progress_notes.jsonl',
                    '"custom_tool_call"',
                  ),
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.runningSince ==
                      DateTime.utc(2026, 11, 25, 17, 45, 39, 607),
                );
              });

              test(
                'then the first row that shows that call running says that note\'s words.',
                () {
                  final running = rows.firstWhere(
                    (row) =>
                        row.runningSince ==
                        DateTime.utc(2026, 11, 25, 17, 45, 39, 607),
                  );

                  expect(
                    running.status?.message,
                    'I’ll call the probe server’s echo tool with `hello`.',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, its transcript holding L220\'s probe\'s turn through its first progress note and the call of 17:45:39.607 after it, '
        'and its row saying that note\'s words,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;
          late List<String> written;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            written = linesThrough(
              'codex/progress_notes.jsonl',
              '"custom_tool_call"',
            );
            await appendLines(path, written);
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.runningSince ==
                      DateTime.utc(2026, 11, 25, 17, 45, 39, 607) &&
                  row.status?.message ==
                      'I’ll call the probe server’s echo tool with `hello`.',
            );
          });

          group('when that call\'s output is written,', () {
            setUp(() async {
              await appendLines(
                path,
                linesThrough(
                  'codex/progress_notes.jsonl',
                  '"custom_tool_call_output"',
                ).skip(written.length),
              );
              await until(
                () => world.list.rowOf(agent.chatId)?.runningSince == null,
              );
            });

            test('then its row still says that note\'s words.', () {
              expect(
                world.list.rowOf(agent.chatId)!.status?.message,
                'I’ll call the probe server’s echo tool with `hello`.',
              );
            });
          });

          group(
            'when the turn is written on through its second progress note and the call of 17:45:41.286 after it,',
            () {
              late List<ChatListRow> rows;

              setUp(() async {
                rows = rowsTold(world, agent.chatId);
                await appendLines(
                  path,
                  linesThrough(
                    'codex/progress_notes.jsonl',
                    '"custom_tool_call"',
                    nth: 2,
                  ).skip(written.length),
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.runningSince ==
                      DateTime.utc(2026, 11, 25, 17, 45, 41, 286),
                );
              });

              test(
                'then the first row that shows that call running says the second note\'s words.',
                () {
                  final running = rows.firstWhere(
                    (row) =>
                        row.runningSince ==
                        DateTime.utc(2026, 11, 25, 17, 45, 41, 286),
                  );

                  expect(
                    running.status?.message,
                    'I’ll send `hello` to the probe echo tool now.',
                  );
                },
              );
            },
          );

          group(
            'when the rest of the turn is written, through its end at 17:45:46.482,',
            () {
              late List<ChatListRow> rows;

              setUp(() async {
                rows = rowsTold(world, agent.chatId);
                await appendLines(
                  path,
                  fixtureLines(
                    'codex/progress_notes.jsonl',
                  ).skip(written.length),
                );
                await rowRead(
                  world.list,
                  agent.chatId,
                  (row) =>
                      row.lastTurnEndedAt ==
                      DateTime.utc(2026, 11, 25, 17, 45, 46, 482),
                );
              });

              test(
                'then the first row that shows the turn ended says no words.',
                () {
                  final ended = rows.firstWhere(
                    (row) =>
                        row.lastTurnEndedAt ==
                        DateTime.utc(2026, 11, 25, 17, 45, 46, 482),
                  );

                  expect(ended.status?.message, isNull);
                },
              );
            },
          );

          group(
            'when hc reports it blocked on a permission, with no words,',
            () {
              setUp(() async {
                world.terminals.status(agent.id, 'blocked', kind: 'permission');
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.status?.state ==
                      AgentState.blocked,
                );
              });

              test(
                'then its row carries no words, its stop told by hc\'s alone.',
                () {
                  expect(
                    world.list.rowOf(agent.chatId)!.status?.message,
                    isNull,
                  );
                },
              );
            },
          );

          group(
            'when hc reports it blocked on a permission, then working again once it\'s answered,',
            () {
              setUp(() async {
                world.terminals.status(agent.id, 'blocked', kind: 'permission');
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.status?.state ==
                      AgentState.blocked,
                );
                world.terminals.status(agent.id, 'working');
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.status?.state ==
                      AgentState.working,
                );
              });

              test('then its row says that note\'s words again.', () {
                expect(
                  world.list.rowOf(agent.chatId)!.status?.message,
                  'I’ll call the probe server’s echo tool with `hello`.',
                );
              });
            },
          );
        },
      );

      group('Given a live Codex chat hc reports working,', () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.terminals.status(agent.id, 'working');
        });

        test(
          'when its session resumes onto a transcript holding L220\'s probe\'s turn through its second progress note and the call after it, '
          'then its row says the second note\'s words.',
          () async {
            await sessionOf(
              world,
              agent,
              linesThrough(
                'codex/progress_notes.jsonl',
                '"custom_tool_call"',
                nth: 2,
              ),
              source: 'resume',
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.status?.message != null,
            );

            expect(
              world.list.rowOf(agent.chatId)!.status?.message,
              'I’ll send `hello` to the probe echo tool now.',
            );
          },
        );
      });

      group(
        'Given a server whose live Codex chat, hc reporting it working, read L220\'s probe\'s turn through its second progress note and the call of 17:45:41.286 after it,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUp(() async {
            before = await ChatWorld.start(sessionBuilder);
            agent = await before.launch(kind: AgentKind.codex);
            await sessionOf(
              before,
              agent,
              linesThrough(
                'codex/progress_notes.jsonl',
                '"custom_tool_call"',
                nth: 2,
              ),
            );
            before.terminals.status(agent.id, 'working');
            await until(
              () =>
                  before.list.rowOf(agent.chatId)?.runningSince ==
                  DateTime.utc(2026, 11, 25, 17, 45, 41, 286),
            );
            await before.close();
          });

          test(
            'when the server starts again on the same hc, '
            'then its row says the second note\'s words.',
            () async {
              final after = await ChatWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () => after.list.rowOf(agent.chatId)?.status?.message != null,
              );

              expect(
                after.list.rowOf(agent.chatId)!.status?.message,
                'I’ll send `hello` to the probe echo tool now.',
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose transcript holds L233\'s probe\'s turn through its progress note and the call of 22:44:29.404 after it,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch();
            await sessionOf(
              world,
              agent,
              linesThrough('claude/progress_notes.jsonl', '"type":"tool_use"'),
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.runningSince ==
                  DateTime.utc(2026, 11, 26, 22, 44, 29, 404),
            );
          });

          test(
            'when hc reports it working with the words its kit recorded, "Listing entries in the working directory", '
            'then its row says those words, never its progress note.',
            () async {
              world.terminals.status(
                agent.id,
                'working',
                msg: 'Listing entries in the working directory',
              );
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.status?.state ==
                    AgentState.working,
              );

              expect(
                world.list.rowOf(agent.chatId)!.status?.message,
                'Listing entries in the working directory',
              );
            },
          );
        },
      );

      group(
        'Given a live Cursor chat hc reports working, its state alone as its kit recorded it,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.cursor);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.working,
            );
          });

          test(
            'when its kit\'s turn is written through its shell call of 18:16:31.212, short of its result, '
            'then its row names the command it runs, with no words.',
            () async {
              await appendLines(
                path,
                linesThrough('cursor/turn.jsonl', '"type":"toolCall"'),
              );
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.runningSince ==
                    DateTime.utc(2026, 11, 27, 18, 16, 31, 212),
              );

              final row = world.list.rowOf(agent.chatId)!;
              expect(
                (row.runningCommand, row.status?.message),
                ('ls | wc -l', null),
              );
            },
          );

          test(
            'when its kit\'s turn is written through its shell call and its words of 18:16:33.505, short of its end, '
            'then its row says it at work with no words.',
            () async {
              await appendLines(
                path,
                linesThrough('cursor/turn.jsonl', '"type":"assistantText"'),
              );
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.latestMessageAt ==
                    DateTime.utc(2026, 11, 27, 18, 16, 33, 505),
              );

              final status = world.list.rowOf(agent.chatId)!.status;
              expect(
                (status?.state, status?.message),
                (AgentState.working, null),
              );
            },
          );
        },
      );

      group(
        'Given a live Cursor chat hc reports working, its kit\'s turn written through its shell call of 18:16:31.212, '
        'and its row naming that command,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;
          late List<String> written;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.cursor);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            written = linesThrough('cursor/turn.jsonl', '"type":"toolCall"');
            await appendLines(path, written);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.runningCommand == 'ls | wc -l',
            );
          });

          test(
            'when its result of 18:16:32.849 is written, '
            'then its row names no command running.',
            () async {
              final read = world.list.tailEvents.firstWhere(
                (told) =>
                    told.chatId == agent.chatId && told.event is TailWrote,
              );
              await appendLines(
                path,
                linesThrough(
                  'cursor/turn.jsonl',
                  '"type":"toolResult"',
                ).skip(written.length),
              );
              await read;

              expect(world.list.rowOf(agent.chatId)!.runningCommand, isNull);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The lines of the probe fixture [name] through the [nth] that holds
/// [marker].
List<String> linesThrough(String name, String marker, {int nth = 1}) {
  final lines = fixtureLines(name);
  var seen = 0;
  for (final (index, line) in lines.indexed) {
    if (line.contains(marker) && ++seen == nth) {
      return lines.sublist(0, index + 1);
    }
  }
  throw StateError('$name holds no line $nth with $marker');
}

/// The rows [world]'s list tells of chat [chatId] from now on, in the
/// order it tells them, until the test ends.
List<ChatListRow> rowsTold(ChatWorld world, int chatId) {
  final rows = <ChatListRow>[];
  final told = world.list.changes.listen((event) {
    if (event.row case final row? when row.chatId == chatId) rows.add(row);
  });
  addTearDown(told.cancel);
  return rows;
}
