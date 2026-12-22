import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Resuming a paused agent',
    (builder, _) {
      /// Launches Claude in [world], reporting [session], idle, and pauses
      /// it. Returns its agent as it was before the pause.
      Future<AgentView> pausedChat(
        PauseWorld world, {
        required String session,
      }) async {
        final agent = await world.launch();
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: 40000),
          claudeTurnEnd('end', at),
        ]);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await world.status(agent.id, 'idle');
        await world.pauses.pause(agent.chatId);
        return agent;
      }

      /// A Claude chat's row in a scratch folder, paused to resume
      /// [session], and marked resuming as a resume left it.
      Future<Chat> resumingRow(String session) async {
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        return Chat.db.insertRow(
          builder.build(),
          withState(
            Chat(
              agentKind: AgentKind.claude,
              cwd: folder.path,
              createdAt: DateTime.now().toUtc(),
              avatarSeed: 'a1b2',
              sessionId: session,
            ),
            AgentColumns(
              pausedAt: DateTime.now().toUtc(),
              resuming: true,
            ),
          ),
        );
      }

      /// The pause and resume lines of [chatId]'s first page: their kinds
      /// and ids.
      Future<List<(ChatItemKind, String)>> linesOf(
        PauseWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.streams.page(chatId)).items)
          if (item.kind == ChatItemKind.paused ||
              item.kind == ChatItemKind.resumed)
            (item.kind, item.id),
      ];

      group('Given a Claude chat paused to resume session "r-paused",', () {
        late PauseWorld world;
        late AgentView paused;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          paused = await pausedChat(world, session: 'r-paused');
        });

        group('when you resume it,', () {
          late AgentView resumed;
          late Map<String, Object?> run;
          late Chat stored;
          late List<ChatItemKind> lines;

          setUpAll(() async {
            resumed = await world.agents.resume(paused.chatId);
            run = world.core.calls
                .where(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map?)?['ruddr.chat'] ==
                          '${paused.chatId}',
                )
                .last
                .$2;
            stored = (await Chat.db.findById(builder.build(), paused.chatId))!;
            lines = [
              for (final (kind, _) in await linesOf(world, paused.chatId)) kind,
            ];
          });

          test(
            'then hc runs Claude again with that session, in its folder.',
            () {
              expect(
                (run['argv']! as List).cast<String>(),
                containsAllInOrder(['--resume', 'r-paused']),
              );
              expect(run['cwd'], world.chatOf(paused.chatId).cwd);
            },
          );

          test('then its chat is live again in the new terminal, on disk.', () {
            expect(
              (
                stored.agentState.pausedAt,
                stored.agentState.resuming,
                stored.agentState.hcAddress,
              ),
              (null, false, resumed.id),
            );
          });

          test(
            'then its thread has the pause\'s line, '
            'then the resume\'s.',
            () {
              expect(lines, [ChatItemKind.paused, ChatItemKind.resumed]);
            },
          );
        });
      });

      group(
        'Given a Claude chat paused to resume session "r-marked", whose resume hc hasn\'t answered yet,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late Completer<void> release;
          late Future<Object?> resuming;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            paused = await pausedChat(world, session: 'r-marked');
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final answer = world.core.onCall;
            world.core.onCall = (method, params) => method == 'terminal.run'
                ? release.future.then((_) => answer(method, params))
                : answer(method, params);
            resuming = world.agents
                .resume(paused.chatId)
                .then<Object?>((_) => null, onError: (Object error) => error);
            await until(() => world.runsOf(paused.chatId).length == 2);
          });

          group('when you read its row,', () {
            late Chat stored;

            setUpAll(() async {
              stored = (await Chat.db.findById(
                builder.build(),
                paused.chatId,
              ))!;
            });

            test('then it is marked resuming, still paused.', () {
              expect(
                (
                  stored.agentState.resuming,
                  stored.agentState.pausedAt != null,
                ),
                (true, true),
              );
            });
          });

          group('when you resume it again,', () {
            late Object? first;
            late Object? second;
            late int runs;

            setUpAll(() async {
              final again = world.agents
                  .resume(paused.chatId)
                  .then<Object?>((_) => null, onError: (Object error) => error);
              release.complete();
              (first, second) = (await resuming, await again);
              runs = world.runsOf(paused.chatId).length;
            });

            test('then both resumes complete.', () {
              expect((first, second), (null, null));
            });

            test('then hc ran the resume once.', () {
              expect(runs, 2);
            });
          });
        },
      );

      group(
        'Given a Claude chat marked resuming session "r-joins" as the server stopped, whose terminal hc runs,',
        () {
          late Chat chat;
          late FakeHcCore core;

          setUpAll(() async {
            chat = await resumingRow('r-joins');
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            core.terminals = [
              terminalRecord(
                't40',
                labels: {
                  'app': 'ruddr',
                  'ruddr.agent': 'claude',
                  'ruddr.chat': '${chat.id}',
                  'ruddr.session': 'r-joins',
                  'ruddr.s.r-joins': jsonEncode({
                    'path': '/scratch/r-joins.jsonl',
                    'source': 'resume',
                    'at': 1794034700000,
                  }),
                },
                status: {'state': 'idle'},
              ),
            ];
            // Run for its resume, so after its pause (S168: an unlabelled
            // terminal made before it isn't the resume's): a second after
            // it, never the clock read again, which can give its own
            // millisecond (L508).
            core.terminals.single['created_ms'] = chat.agentState.pausedAt!
                .add(const Duration(seconds: 1))
                .millisecondsSinceEpoch;
          });

          group('when the server starts again,', () {
            late PauseWorld world;
            late Chat stored;

            setUpAll(() async {
              world = await PauseWorld.start(builder, core: core);
              await until(() => world.stateOf(chat.id!).hcAddress == 't40');
              await until(() => !world.stateOf(chat.id!).resuming);
              stored = (await Chat.db.findById(builder.build(), chat.id!))!;
            });

            test(
              'then that terminal joins the chat, live, no longer paused.',
              () {
                expect(
                  (
                    stored.agentState.hcAddress,
                    stored.agentState.pausedAt,
                    stored.agentState.resuming,
                  ),
                  ('t40', null, false),
                );
              },
            );

            test('then hc is asked to run nothing.', () {
              expect(world.runsOf(chat.id!), isEmpty);
            });
          });
        },
      );

      group(
        'Given a Claude chat marked resuming session "r-again" as the server stopped, of which hc runs nothing,',
        () {
          late Chat chat;

          setUpAll(() async {
            chat = await resumingRow('r-again');
          });

          group('when the server starts again,', () {
            late PauseWorld world;
            late List<List<String>> runs;
            late Chat stored;

            setUpAll(() async {
              world = await PauseWorld.start(builder);
              await until(() => world.stateOf(chat.id!).hcAddress != null);
              await until(() => !world.stateOf(chat.id!).resuming);
              runs = world.runsOf(chat.id!);
              stored = (await Chat.db.findById(builder.build(), chat.id!))!;
            });

            test('then it runs the resume again, once, with that session.', () {
              expect(runs, hasLength(1));
              expect(runs.single, containsAllInOrder(['--resume', 'r-again']));
            });

            test('then its chat is live again on disk.', () {
              expect(
                (
                  stored.agentState.hcAddress != null,
                  stored.agentState.pausedAt,
                  stored.agentState.resuming,
                ),
                (true, null, false),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat paused and resumed, as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView paused;
          late List<(ChatItemKind, String)> shown;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            paused = await pausedChat(before, session: 'r-lines');
            await before.agents.resume(paused.chatId);
            shown = await linesOf(before, paused.chatId);
            await before.close();
          });

          group('when the server starts again,', () {
            late List<(ChatItemKind, String)> lines;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              lines = await linesOf(after, paused.chatId);
            });

            test('then its thread has the same two lines, with their ids.', () {
              expect(
                [for (final (kind, _) in lines) kind],
                [ChatItemKind.paused, ChatItemKind.resumed],
              );
              expect(lines, shown);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
