import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../grok/support/grok_mirrors.dart'
    show
        GrokMirrors,
        grokOneCallTurn,
        grokRecordedSession,
        grokRunsOn,
        grokTwoCallTurn;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod('A chat\'s context', (sessionBuilder, endpoints) {
    /// Starts a world on Claude's [settings], launches [kind] and labels
    /// its transcript, a scratch file of [lines], and waits for its row to
    /// tell a context.
    Future<(CompactionWorld, AgentView, String)> chatOf(
      List<String> lines, {
      AgentKind kind = AgentKind.claude,
      Map<String, Object?> settings = const {},
    }) async {
      final world = await CompactionWorld.start(
        sessionBuilder,
        settingsPath: await claudeSettings(settings),
      );
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      await until(() => world.rowOf(agent.chatId).contextTokens != null);
      return (world, agent, path);
    }

    /// An ended Grok chat of its recorded session, its transcript a file of
    /// [lines] at [path], a scratch one unless given, which its row is read
    /// from alone, no terminal tailing it (mechanics only).
    Future<Chat> endedGrokChat(List<String> lines, {String? path}) async {
      final file = path ?? '${(await scratchFolder()).path}/transcript.jsonl';
      await File(file).parent.create(recursive: true);
      await writeLines(file, lines);
      final session = sessionBuilder.build();
      final chat = await Chat.db.insertRow(
        session,
        withState(
          Chat(
            agentKind: AgentKind.grok,
            cwd: '/work/ended',
            createdAt: DateTime.utc(2026, 12, 17, 6),
            sessionId: grokRecordedSession,
          ),
          AgentColumns(
            hcAddress: 't80',
            endedAt: DateTime.utc(2026, 12, 17, 7),
          ),
        ),
      );
      await ChatTranscript.db.insertRow(
        session,
        ChatTranscript(
          chatId: chat.id!,
          sessionId: grokRecordedSession,
          path: file,
          source: 'startup',
          at: DateTime.utc(2026, 12, 17, 6, 6),
        ),
      );
      return chat;
    }

    const haikuWindow = {
      'modelSettings': {
        'claude-haiku-5-5': {'autoCompactWindow': 200000},
      },
    };

    group(
      'Given a Claude chat whose transcript is the compacted probe\'s, and Claude\'s settings giving claude-haiku-5-5 a 200000-token window,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
            settings: haikuWindow,
          );
        });

        group('when its row is read,', () {
          late ChatListRow row;

          setUpAll(() {
            row = world.rowOf(agent.chatId);
          });

          test(
            'then it tells the context of the last reply against its model\'s window.',
            () {
              expect((row.contextTokens, row.contextWindow), (45718, 200000));
            },
          );

          test(
            'then it tells the last turn\'s end, and the cache warm until an hour after its last reply, its latest request.',
            () {
              expect(
                (row.lastTurnEndedAt, row.cacheWarmUntil),
                (
                  DateTime.utc(2026, 11, 8, 7, 24, 42, 120),
                  DateTime.utc(2026, 11, 8, 8, 24, 42, 89),
                ),
              );
            },
          );

          test(
            'then the idle rule is on for it, as for every Claude chat.',
            () {
              expect(row.autoCompact, isTrue);
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat read from the compacted probe\'s transcript, and Claude\'s settings giving claude-haiku-5-5 a 200000-token window,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          (world, agent, path) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
            settings: haikuWindow,
          );
        });

        group(
          'when a reply read at 52000 tokens on claude-opus-5-5 comes, followed by its turn\'s end,',
          () {
            late ChatListRow row;

            setUpAll(() async {
              await appendLines(path, [
                claudeReply(
                  'r9',
                  'Done.',
                  DateTime.utc(2026, 11, 8, 7, 30),
                  tokens: 52000,
                  model: 'claude-opus-5-5',
                ),
                claudeTurnEnd('e9', DateTime.utc(2026, 11, 8, 7, 30, 2)),
              ]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) =>
                    row.lastTurnEndedAt == DateTime.utc(2026, 11, 8, 7, 30, 2),
              );
              row = world.rowOf(agent.chatId);
            });

            test(
              'then its row tells the new reading against Claude\'s auto, 400000 tokens, since the settings save no window for that model.',
              () {
                expect((row.contextTokens, row.contextWindow), (52000, 400000));
              },
            );

            test(
              'then its row tells the cache warm until an hour after that reply, its latest request.',
              () {
                expect(row.cacheWarmUntil, DateTime.utc(2026, 11, 8, 8, 30));
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat read from the compacted probe\'s transcript, and Claude\'s settings giving claude-haiku-5-5 a 200000-token window,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          (world, agent, path) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
            settings: haikuWindow,
          );
        });

        group(
          'when a reply read at 52000 tokens comes, and Claude compacts that context to 9000 tokens,',
          () {
            setUpAll(() async {
              await appendLines(path, [
                claudeReply(
                  'r10',
                  'Done again.',
                  DateTime.utc(2026, 11, 8, 7, 35),
                  tokens: 52000,
                ),
                claudeCompaction(
                  'c9',
                  DateTime.utc(2026, 11, 8, 7, 40),
                  trigger: 'manual',
                  before: 52000,
                  after: 9000,
                ),
              ]);
              await until(
                () => world.rowOf(agent.chatId).contextTokens == 9000,
              );
            });

            test('then its row tells what the compaction left.', () {
              expect(world.rowOf(agent.chatId).contextTokens, 9000);
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose transcript ends with Claude\'s compaction of 52000 tokens to 9000,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          final at = DateTime.utc(2026, 11, 8, 7);
          (world, agent, _) = await chatOf([
            claudePrompt('p1', 'Write it.', at),
            claudeReply(
              'r1',
              'Written.',
              at.add(const Duration(seconds: 10)),
              tokens: 52000,
            ),
            claudeTurnEnd('e1', at.add(const Duration(seconds: 11))),
            claudeCompaction(
              'c1',
              at.add(const Duration(minutes: 10)),
              trigger: 'manual',
              before: 52000,
              after: 9000,
            ),
          ]);
        });

        test('when its row is read, '
            'then it tells what the compaction left.', () {
          expect(world.rowOf(agent.chatId).contextTokens, 9000);
        });
      },
    );

    group(
      'Given an ended Claude chat whose transcript ends with Claude\'s compaction of 52000 tokens to 9000, after its turn\'s end,',
      () {
        late CompactionWorld world;
        late Chat ended;

        setUpAll(() async {
          final at = DateTime.utc(2026, 11, 8, 7);
          final path = '${(await scratchFolder()).path}/ended.jsonl';
          await writeLines(path, [
            claudePrompt('p1', 'Write it.', at),
            claudeReply(
              'r1',
              'Written.',
              at.add(const Duration(seconds: 10)),
              tokens: 52000,
            ),
            claudeTurnEnd('e1', at.add(const Duration(seconds: 11))),
            claudeCompaction(
              'c1',
              at.add(const Duration(minutes: 10)),
              trigger: 'manual',
              before: 52000,
              after: 9000,
            ),
          ]);
          final session = sessionBuilder.build();
          ended = await Chat.db.insertRow(
            session,
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/work/ended',
                createdAt: at,
              ),
              AgentColumns(
                hcAddress: 't80',
                endedAt: at.add(const Duration(minutes: 20)),
              ),
            ),
          );
          await ChatTranscript.db.insertRow(
            session,
            ChatTranscript(
              chatId: ended.id!,
              sessionId: 'ended',
              path: path,
              source: 'startup',
              at: at,
            ),
          );
          world = await CompactionWorld.start(sessionBuilder);
          await rowRead(
            world.list,
            ended.id!,
            (row) => row.lastTurnEndedAt != null,
          );
        });

        group('when its row is read,', () {
          late ChatListRow row;

          setUpAll(() {
            row = world.rowOf(ended.id!);
          });

          test('then it tells what the compaction left.', () {
            expect(row.contextTokens, 9000);
          });

          test(
            'then it tells its last turn\'s end, and the cache warm until an hour after the compaction, its latest request.',
            () {
              expect(
                (row.lastTurnEndedAt, row.cacheWarmUntil),
                (
                  DateTime.utc(2026, 11, 8, 7, 0, 11),
                  DateTime.utc(2026, 11, 8, 8, 10),
                ),
              );
            },
          );
        });
      },
    );

    group(
      'Given a watched Claude chat read from the compacted probe\'s transcript, and Claude\'s settings giving claude-haiku-5-5 a 200000-token window,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          (world, agent, path) = await chatOf(
            fixtureLines('claude/compacted.jsonl'),
            settings: haikuWindow,
          );
          events = [];
          final watching = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
        });

        test(
          'when its initial stream event is read, '
          'then its resync tells the context, the window, the last turn\'s end and the cache\'s, an hour after its last reply.',
          () {
            final resync = events.first;
            expect(
              (
                resync.kind,
                resync.contextTokens,
                resync.contextWindow,
                resync.lastTurnEndedAt,
                resync.cacheWarmUntil,
              ),
              (
                ChatEventKind.resync,
                45718,
                200000,
                DateTime.utc(2026, 11, 8, 7, 24, 42, 120),
                DateTime.utc(2026, 11, 8, 8, 24, 42, 89),
              ),
            );
          },
        );

        group('when a reply read at 61000 tokens comes,', () {
          late List<ChatEvent> contexts;

          setUpAll(() async {
            await appendLines(path, [
              claudeReply(
                'r9',
                'Done.',
                DateTime.utc(2026, 11, 8, 7, 30),
                tokens: 61000,
              ),
            ]);
            await until(
              () => events.any((event) => event.kind == ChatEventKind.context),
            );
            contexts = [
              for (final event in events)
                if (event.kind == ChatEventKind.context) event,
            ];
          });

          test(
            'then one context event tells its reading, with the window and the last turn\'s end as they were, and the cache warm until an hour after it.',
            () {
              expect(
                [
                  for (final event in contexts)
                    (
                      event.contextTokens,
                      event.contextWindow,
                      event.lastTurnEndedAt,
                      event.cacheWarmUntil,
                    ),
                ],
                [
                  (
                    61000,
                    200000,
                    DateTime.utc(2026, 11, 8, 7, 24, 42, 120),
                    DateTime.utc(2026, 11, 8, 8, 30),
                  ),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given an ended Grok chat, its row read from its transcript alone, whose reader read its session as running grok-4.7 with a 256k context before its recorded first turn, of one call, 33,807 tokens,',
      () {
        late CompactionWorld world;
        late Chat chat;

        setUpAll(() async {
          chat = await endedGrokChat([
            grokRunsOn('grok-4.7', context: '256k'),
            ...grokOneCallTurn(),
          ]);
          world = await CompactionWorld.start(
            sessionBuilder,
            settingsPath: await claudeSettings(const {}),
          );
          await until(() => world.list.rowOf(chat.id!)?.contextTokens != null);
        });

        test(
          'when its row is read, '
          'then it tells that turn\'s count against a 256,000-token window.',
          () {
            final row = world.rowOf(chat.id!);

            expect((row.contextTokens, row.contextWindow), (33807, 256000));
          },
        );
      },
    );

    group(
      'Given a Grok chat that ended before the server read windows, its transcript its recorded first turn, of one call, 33,807 tokens, its reader naming grok-4.7 and no context, its session\'s store as that turn left it, naming a 256k context,',
      () {
        late CompactionWorld world;
        late Chat chat;

        setUpAll(() async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          final gateway = HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          );
          final grok = await GrokMirrors.follow(gateway);
          await grok.storesAsAt(grokRecordedSession, 'turn');
          chat = await endedGrokChat([
            grokRunsOn('grok-4.7'),
            ...grokOneCallTurn(),
          ], path: grok.mirrors.fileOf(grokRecordedSession));
          gateway.start();
          addTearDown(gateway.stop);
          world = await CompactionWorld.start(
            sessionBuilder,
            settingsPath: await claudeSettings(const {}),
            core: core,
            mirrors: grok.mirrors,
          );
        });

        test(
          'when its row is read as the server starts, '
          'then it tells that turn\'s count against a 256,000-token window.',
          () async {
            await until(
              () => world.list.rowOf(chat.id!)?.contextTokens != null,
              what: 'its count',
            );
            final row = world.rowOf(chat.id!);

            expect((row.contextTokens, row.contextWindow), (33807, 256000));
          },
        );
      },
    );

    group(
      'Given an ended Grok chat, its row read from its transcript alone, whose transcript is its recorded first turn, of one call, 33,807 tokens, on grok-4.7 with a 256k context, then a pick onto Composer 2.5, which names none, and its recorded second turn, of two calls, which tell no count,',
      () {
        late CompactionWorld world;
        late Chat chat;

        setUpAll(() async {
          chat = await endedGrokChat([
            grokRunsOn('grok-4.7', context: '256k'),
            ...grokOneCallTurn(),
            grokRunsOn('composer-2.5'),
            ...grokTwoCallTurn(),
          ]);
          world = await CompactionWorld.start(
            sessionBuilder,
            settingsPath: await claudeSettings(const {}),
          );
          await until(() => world.list.rowOf(chat.id!)?.contextTokens != null);
        });

        test(
          'when its row is read, '
          'then it tells the first turn\'s count alone, with no window.',
          () {
            final row = world.rowOf(chat.id!);

            expect((row.contextTokens, row.contextWindow), (33807, null));
          },
        );
      },
    );

    group(
      'Given a Grok chat whose reader reads its session as running grok-4.7 with a 256k context, before its recorded first turn, of one call, 33,807 tokens,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf([
            grokRunsOn('grok-4.7', context: '256k'),
            ...grokOneCallTurn(),
          ], kind: AgentKind.grok);
        });

        test(
          'when its row is read, '
          'then it tells that turn\'s count against a 256,000-token window, which its donut draws.',
          () {
            final row = world.rowOf(agent.chatId);

            expect((row.contextTokens, row.contextWindow), (33807, 256000));
          },
        );
      },
    );

    group(
      'Given a Grok chat whose reader reads its session as running Composer 2.5, which names no context, before its recorded first turn, of one call, 33,807 tokens,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf([
            grokRunsOn('composer-2.5'),
            ...grokOneCallTurn(),
          ], kind: AgentKind.grok);
        });

        test(
          'when its row is read, '
          'then it tells that turn\'s count alone, with no window.',
          () {
            final row = world.rowOf(agent.chatId);

            expect((row.contextTokens, row.contextWindow), (33807, null));
          },
        );
      },
    );

    group(
      'Given a Grok chat whose transcript is its recorded first turn, of one call, 33,807 tokens, on grok-4.7 with a 256k context, then a pick onto Composer 2.5, which names none, and its recorded second turn, of two calls, which tell no count,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent, _) = await chatOf([
            grokRunsOn('grok-4.7', context: '256k'),
            ...grokOneCallTurn(),
            grokRunsOn('composer-2.5'),
            ...grokTwoCallTurn(),
          ], kind: AgentKind.grok);
        });

        test(
          'when its row is read, '
          'then it tells the first turn\'s count alone, with no window.',
          () {
            final row = world.rowOf(agent.chatId);

            expect((row.contextTokens, row.contextWindow), (33807, null));
          },
        );
      },
    );

    group(
      'Given a watched Grok chat whose transcript is its recorded first turn, of one call, 33,807 tokens, on grok-4.7 with a 256k context,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          (world, agent, path) = await chatOf([
            grokRunsOn('grok-4.7', context: '256k'),
            ...grokOneCallTurn(),
          ], kind: AgentKind.grok);
          await until(
            () => world.rowOf(agent.chatId).contextWindow == 256000,
            what: 'its window',
          );
        });

        group(
          'when a pick moves its session onto Composer 2.5, which names no context, and its recorded second turn, of two calls, which tell no count, ends,',
          () {
            setUpAll(() async {
              await appendLines(path, [
                grokRunsOn('composer-2.5'),
                ...grokTwoCallTurn(),
              ]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) =>
                    row.lastTurnEndedAt ==
                    DateTime.utc(2026, 12, 17, 6, 6, 55, 788, 430),
                what: 'its second turn\'s end',
              );
            });

            test(
              'then its row tells the first turn\'s count alone, with no window.',
              () {
                final row = world.rowOf(agent.chatId);

                expect((row.contextTokens, row.contextWindow), (33807, null));
              },
            );
          },
        );
      },
    );

    group(
      'Given a watched Grok chat whose transcript is its recorded first turn, of one call, 33,807 tokens, as the server wrote it before it read windows, its reader naming grok-4.7 and no context,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          (world, agent, path) = await chatOf([
            grokRunsOn('grok-4.7'),
            ...grokOneCallTurn(),
          ], kind: AgentKind.grok);
        });

        group(
          'when its reader, updated, gives what its session runs on again with its 256k context,',
          () {
            setUpAll(() async {
              await appendLines(path, [
                grokRunsOn('grok-4.7', context: '256k'),
              ]);
              await until(
                () => world.rowOf(agent.chatId).contextWindow != null,
                what: 'its window',
              );
            });

            test(
              'then its row tells that turn\'s count against a 256,000-token window.',
              () {
                final row = world.rowOf(agent.chatId);

                expect((row.contextTokens, row.contextWindow), (33807, 256000));
              },
            );
          },
        );
      },
    );

    group('Given a Codex chat whose transcript is the compacted probe\'s,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        (world, agent, _) = await chatOf(
          fixtureLines('codex/compacted.jsonl'),
          kind: AgentKind.codex,
          settings: haikuWindow,
        );
      });

      group('when its row is read,', () {
        late ChatListRow row;

        setUpAll(() {
          row = world.rowOf(agent.chatId);
        });

        test(
          'then it tells the context of the last token count against the window Codex gave.',
          () {
            expect((row.contextTokens, row.contextWindow), (23116, 258400));
          },
        );

        test('then it tells the last turn\'s end, and no cache.', () {
          expect(
            (row.lastTurnEndedAt, row.cacheWarmUntil),
            (
              DateTime.utc(2026, 11, 8, 7, 25, 54, 220),
              null,
            ),
          );
        });

        test('then the idle rule is off for it, as for every Codex chat.', () {
          expect(row.autoCompact, isFalse);
        });
      });
    });

    group('Given a Claude chat,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await CompactionWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      group('when you turn its idle rule off,', () {
        late List<ChatListEvent> events;
        late Chat? stored;

        setUpAll(() async {
          events = [];
          final watching = world.list.watchList().listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          await world.agents.setAutoCompact(agent.chatId, false);
          await until(
            () => events.last.row?.autoCompact == false,
            what: 'the list telling its row off',
          );
          stored = await Chat.db.findById(sessionBuilder.build(), agent.chatId);
        });

        test('then its row tells it off.', () {
          expect(
            (events.last.row?.chatId, events.last.row?.autoCompact),
            (
              agent.chatId,
              false,
            ),
          );
        });

        test('then its chat keeps it off.', () {
          expect(stored?.autoCompact, isFalse);
        });
      });
    });

    group('Given a server with no chat 999,', () {
      late CompactionWorld world;

      setUpAll(() async {
        world = await CompactionWorld.start(sessionBuilder);
      });

      test(
        'when you turn chat 999\'s idle rule off, '
        'then it fails as not found.',
        () async {
          await expectLater(
            world.agents.setAutoCompact(999, false),
            throwsA(
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            ),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
