import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// Every agent gives its words for what it does now through the contract
/// (S255; live-line/p1 A; other-agents.md, part 4): its chat's row carries
/// them in its status's message, the field an app from before reads them
/// from to name each step on the chat's line, and in its step (S336).
/// Claude's are what it reports to hc, Codex's its newest progress note in
/// the turn until its next step, a call, a poll or the item a script that
/// names no command lands, which then names the line (S321, S336). Each
/// scenario plays its agent's recorded kit.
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
            'when the turn is written through its fourth progress note and the call of `ls` of 17:45:45.181 after it, all at once,',
            () {
              late List<ChatListRow> rows;

              setUp(() async {
                rows = rowsTold(world.list, agent.chatId);
                await appendLines(
                  path,
                  linesThrough(
                    'codex/progress_notes.jsonl',
                    '"custom_tool_call"',
                    nth: 4,
                  ),
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.runningSince ==
                      DateTime.utc(2026, 11, 25, 17, 45, 45, 181),
                );
              });

              test(
                'then the first row that shows that call running says no words, the call naming its line.',
                () {
                  final running = rows.firstWhere(
                    (row) =>
                        row.runningSince ==
                        DateTime.utc(2026, 11, 25, 17, 45, 45, 181),
                  );

                  expect(
                    (running.status?.message, running.step?.text),
                    (null, 'ls'),
                  );
                },
              );
            },
          );

          group(
            'when L220\'s probe\'s turn, its first progress note alone and its three later ones left out, is written through its call of `ls`, of 17:45:45.181,',
            () {
              late List<ChatListRow> rows;

              setUp(() async {
                // The row as it stands, then each told as the turn is read.
                rows = rowsTold(world.list, agent.chatId)
                  ..add(world.list.rowOf(agent.chatId)!);
                var notes = 0;
                final turn = [
                  for (final line in fixtureLines('codex/progress_notes.jsonl'))
                    if (!line.contains('"phase":"commentary"') || ++notes == 1)
                      line,
                ];
                await appendLines(
                  path,
                  linesOf(turn, '"custom_tool_call"', nth: 4),
                );
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.runningSince ==
                      DateTime.utc(2026, 11, 25, 17, 45, 45, 181),
                );
              });

              test(
                'then its rows name each step in turn, the note in its words, then the MCP tool\'s argument, the file it patched and `ls`, never a script\'s source (S336).',
                () {
                  final named = <(ChatStepKind?, String?, String?)>[];
                  for (final row in rows) {
                    final step = (
                      row.step?.kind,
                      row.step?.text,
                      row.status?.message,
                    );
                    if (named.lastOrNull != step) named.add(step);
                  }

                  expect(named, [
                    (ChatStepKind.working, null, null),
                    (
                      ChatStepKind.words,
                      'I’ll call the probe server’s echo tool with `hello`.',
                      'I’ll call the probe server’s echo tool with `hello`.',
                    ),
                    (ChatStepKind.call, 'hello', null),
                    (
                      ChatStepKind.call,
                      '/dev/shm/l220-probe/work/notes.txt',
                      null,
                    ),
                    (ChatStepKind.call, 'ls', null),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, its transcript holding L220\'s probe\'s turn through its first progress note, of 17:45:39.068, '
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
              '"phase":"commentary"',
            );
            await appendLines(path, written);
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.status?.message ==
                  'I’ll call the probe server’s echo tool with `hello`.',
            );
          });

          group(
            'when the script of 17:45:39.607 after it, which searches its tools and names no command, is written,',
            () {
              setUp(() async {
                final told = world.list.tailEvents.firstWhere(
                  (told) =>
                      told.chatId == agent.chatId &&
                      told.event is TailItems &&
                      (told.event as TailItems).items.any(
                        (item) =>
                            item.id == 'call_d2d838c0acad4b76a987c5e9f1aadd0c',
                      ),
                );
                await appendLines(
                  path,
                  linesThrough(
                    'codex/progress_notes.jsonl',
                    '"custom_tool_call"',
                  ).skip(written.length),
                );
                await told;
              });

              test(
                'then its row still says that note\'s words, running no command, never the script\'s source (S336).',
                () {
                  final row = world.list.rowOf(agent.chatId)!;

                  expect(
                    (row.status?.message, row.runningCommand),
                    (
                      'I’ll call the probe server’s echo tool with `hello`.',
                      null,
                    ),
                  );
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

              test(
                'then its row says no words, Working until its next step, as back from an Allow? (S336; chat.md, *Its next step*, 5).',
                () {
                  final row = world.list.rowOf(agent.chatId)!;

                  expect(
                    (row.status?.message, row.step?.kind),
                    (null, ChatStepKind.working),
                  );
                },
              );
            },
          );
        },
      );

      // Two probes' lines, in the order a turn writes them: the words go by
      // the order of its lines alone.
      group(
        'Given a live Codex chat hc reports working, its transcript holding L220\'s probe\'s turn through its first progress note, '
        'then the Codex kit\'s call of `sleep 10; echo waited` and its output, naming session 9292, the command left running (background_commands.jsonl), '
        'then L220\'s second progress note, of 17:45:40.963, and its row saying that note\'s words,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            final kit = fixtureLines('codex/background_commands.jsonl');
            await appendLines(path, [
              ...linesThrough(
                'codex/progress_notes.jsonl',
                '"phase":"commentary"',
              ),
              kit.singleWhere(
                (line) =>
                    line.contains('"custom_tool_call"') &&
                    line.contains('sleep 10; echo waited'),
              ),
              kit.singleWhere(
                (line) =>
                    line.contains('"custom_tool_call_output"') &&
                    line.contains('session_id\\":9292'),
              ),
              linesThrough(
                'codex/progress_notes.jsonl',
                '"phase":"commentary"',
                nth: 2,
              ).last,
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.status?.message ==
                  'I’ll send `hello` to the probe echo tool now.',
            );
          });

          group(
            'when the kit\'s write_stdin poll of session 9292 is written,',
            () {
              setUp(() async {
                final poll = fixtureLines(
                  'codex/background_commands.jsonl',
                ).singleWhere((line) => line.contains('tools.write_stdin('));
                final told = world.list.tailEvents.firstWhere(
                  (told) =>
                      told.chatId == agent.chatId &&
                      told.event is TailItems &&
                      (told.event as TailItems).items.any(
                        (item) =>
                            item.id == 'call_54b03d5297bd43f1a482c53df0164abf',
                      ),
                );
                await appendLines(path, [poll]);
                await told;
              });

              test(
                'then its row says no words, its step naming `sleep 10; echo waited`, a poll a step after a note too (S336; design page 60, case P).',
                () {
                  final row = world.list.rowOf(agent.chatId)!;

                  expect(
                    (row.status?.message, row.step?.kind, row.step?.text),
                    (null, ChatStepKind.waits, 'sleep 10; echo waited'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, its transcript holding L220\'s probe\'s turn through its first progress note, then the Codex kit\'s call of `sleep 10; echo waited` after it (background_commands.jsonl), '
        'and its row showing that call running with no words,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            await appendLines(path, [
              ...linesThrough(
                'codex/progress_notes.jsonl',
                '"phase":"commentary"',
              ),
              fixtureLines('codex/background_commands.jsonl').singleWhere(
                (line) =>
                    line.contains('"custom_tool_call"') &&
                    line.contains('sleep 10; echo waited'),
              ),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.runningCommand == 'sleep 10; echo waited' &&
                  row.status?.state == AgentState.working &&
                  row.status?.message == null,
            );
          });

          group(
            'when that call\'s output is written, naming session 9292, the command left running,',
            () {
              setUp(() async {
                await appendLines(path, [
                  fixtureLines('codex/background_commands.jsonl').singleWhere(
                    (line) =>
                        line.contains('"custom_tool_call_output"') &&
                        line.contains('session_id\\":9292'),
                  ),
                ]);
                await until(
                  () =>
                      world.list.rowOf(agent.chatId)?.step?.item?.running ==
                      false,
                );
              });

              test(
                'then its row still says no words, its step the call it ran.',
                () {
                  final row = world.list.rowOf(agent.chatId)!;

                  expect(
                    (row.status?.message, row.step?.text),
                    (null, 'sleep 10; echo waited'),
                  );
                },
              );
            },
          );

          group(
            'when L220\'s second progress note, of 17:45:40.963, is written,',
            () {
              setUp(() async {
                await appendLines(path, [
                  linesThrough(
                    'codex/progress_notes.jsonl',
                    '"phase":"commentary"',
                    nth: 2,
                  ).last,
                ]);
                await until(
                  () => world.list.rowOf(agent.chatId)?.status?.message != null,
                );
              });

              test('then its row says the second note\'s words.', () {
                expect(
                  world.list.rowOf(agent.chatId)!.status?.message,
                  'I’ll send `hello` to the probe echo tool now.',
                );
              });
            },
          );
        },
      );

      group(
        'Given a live Codex chat hc reports working, its transcript holding L220\'s probe\'s turn through its fourth progress note, of 17:45:44.605, '
        'and its row saying that note\'s words,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            path = await sessionOf(world, agent, []);
            world.terminals.status(agent.id, 'working');
            await appendLines(
              path,
              linesThrough(
                'codex/progress_notes.jsonl',
                '"phase":"commentary"',
                nth: 4,
              ),
            );
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.status?.message ==
                  'I’ll run `ls` in the workspace folder.',
            );
          });

          group(
            'when its reply and its turn\'s end at 17:45:46.482 are written, its last call left out,',
            () {
              late List<ChatListRow> rows;

              setUp(() async {
                rows = rowsTold(world.list, agent.chatId);
                await appendLines(
                  path,
                  fixtureLines(
                    'codex/progress_notes.jsonl',
                  ).skipWhile((line) => !line.contains('"final_answer"')),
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
          'when its session resumes onto a transcript holding L220\'s probe\'s turn through its second progress note, '
          'then its row says the second note\'s words.',
          () async {
            await sessionOf(
              world,
              agent,
              linesThrough(
                'codex/progress_notes.jsonl',
                '"phase":"commentary"',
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
        'Given a server whose live Codex chat, hc reporting it working since its turn began, at 17:45:36.283, read L220\'s probe\'s turn through its second progress note, of 17:45:40.963,',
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
                '"phase":"commentary"',
                nth: 2,
              ),
            );
            before.terminals.status(
              agent.id,
              'working',
              since: DateTime.utc(2026, 11, 25, 17, 45, 36, 283),
            );
            await until(
              () =>
                  before.list.rowOf(agent.chatId)?.status?.message ==
                  'I’ll send `hello` to the probe echo tool now.',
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
