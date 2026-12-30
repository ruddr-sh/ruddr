import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/outside_homes.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import '../support/sessions.dart';

/// A chat's name is yours to change (SPEC §19, shell.md, Names are yours to
/// change): the rail shows it over the agent's titles, clearing it shows the
/// latest title again, and the last rename wins.
void main() {
  withServerpod('Naming a chat', (builder, endpoints) {
    /// [world]'s rail row of chat [chatId].
    ChatListRow rowOf(ChatList list, int chatId) =>
        list.rows.firstWhere((row) => row.chatId == chatId);

    /// A live Claude chat in [world] whose transcript the rail follows, its
    /// agent's title [title], if any. Returns the agent and the transcript.
    Future<({AgentView agent, String path})> titled(
      ChatWorld world, {
      String? title,
    }) async {
      final agent = await world.launch();
      final path = '${(await scratchFolder()).path}/titled.jsonl';
      await writeLines(path, []);
      await world.labelSession(agent.id, sessionId: 'titled', path: path);
      if (title != null) {
        await appendLines(path, [_title(title)]);
        await until(() => rowOf(world.list, agent.chatId).name == title);
      }
      return (agent: agent, path: path);
    }

    group('Given a live Claude chat its agent titled "Parser work",', () {
      late ChatWorld world;
      late AgentView agent;
      late String path;

      setUpAll(() async {
        world = await ChatWorld.start(builder);
        (:agent, :path) = await titled(world, title: 'Parser work');
      });

      group(
        'when you rename it "Lexer" and Claude titles it "Later work",',
        () {
          late String? named;
          late String? afterTitle;
          late Chat? stored;

          setUpAll(() async {
            await world.agents.rename(agent.chatId, 'Lexer');
            await until(() => rowOf(world.list, agent.chatId).name == 'Lexer');
            named = rowOf(world.list, agent.chatId).name;
            await appendLines(path, [
              _title('Later work'),
              _message('after', 'Next step'),
            ]);
            await until(
              () =>
                  rowOf(world.list, agent.chatId).latestMessage == 'Next step',
            );
            afterTitle = rowOf(world.list, agent.chatId).name;
            stored = await Chat.db.findById(builder.build(), agent.chatId);
          });

          test('then its row is named "Lexer".', () {
            expect(named, 'Lexer');
          });

          test('then Claude\'s new title doesn\'t replace your name.', () {
            expect(afterTitle, 'Lexer');
          });

          test('then the chat row keeps your name.', () {
            expect(stored?.name, 'Lexer');
          });
        },
      );
    });

    group(
      'Given a live Claude chat you named "Lexer", its agent\'s titles "Parser work" then "Later work",',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final String path;
          (:agent, :path) = await titled(world, title: 'Parser work');
          await world.agents.rename(agent.chatId, 'Lexer');
          await appendLines(path, [
            _title('Later work'),
            _message('after', 'Next step'),
          ]);
          await until(
            () => rowOf(world.list, agent.chatId).latestMessage == 'Next step',
          );
        });

        group('when you clear its name with a blank one,', () {
          late String? shown;
          late Chat? stored;

          setUpAll(() async {
            await world.agents.rename(agent.chatId, '   ');
            try {
              await until(
                () => rowOf(world.list, agent.chatId).name != 'Lexer',
              );
            } on TimeoutException {
              // What the row shows is the outcome under test.
            }
            shown = rowOf(world.list, agent.chatId).name;
            stored = await Chat.db.findById(builder.build(), agent.chatId);
          });

          test('then its row shows the latest title again.', () {
            expect(shown, 'Later work');
          });

          test('then the chat row has no name of yours.', () {
            expect(stored?.name, isNull);
          });
        });
      },
    );

    group(
      'Given a live Claude chat its agent titled after your message, "List the ferries by size.",',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(builder);
          final String path;
          (:agent, :path) = await titled(world);
          await appendLines(path, [
            _title('List the ferries by size.'),
            _message('first', 'List the ferries by size.'),
          ]);
          await until(
            () =>
                rowOf(world.list, agent.chatId).latestMessage ==
                    'List the ferries by size.' &&
                rowOf(world.list, agent.chatId).name != null,
            what: 'its row to show its message and its title',
          );
        });

        test(
          'when its row shows, '
          'then it is named "List the ferries by size", with no full stop (L605).',
          () {
            expect(
              rowOf(world.list, agent.chatId).name,
              'List the ferries by size',
            );
          },
        );

        test(
          'when you rename it "Ferries, etc.", '
          'then its row keeps the full stop you typed (L605).',
          () async {
            await world.agents.rename(agent.chatId, 'Ferries, etc.');
            await until(
              () => rowOf(
                world.list,
                agent.chatId,
              ).name!.startsWith('Ferries'),
              what: 'its row to show your name',
            );

            expect(rowOf(world.list, agent.chatId).name, 'Ferries, etc.');
          },
        );
      },
    );

    group('Given a live chat with no title that you named "Lexer",', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(builder);
        (:agent, path: _) = await titled(world);
        await world.agents.rename(agent.chatId, 'Lexer');
        await until(() => rowOf(world.list, agent.chatId).name == 'Lexer');
      });

      test(
        'when you clear its name, '
        'then its row has none, which the app shows as New chat.',
        () async {
          await world.agents.rename(agent.chatId, null);
          try {
            await until(() => rowOf(world.list, agent.chatId).name == null);
          } on TimeoutException {
            // What the row shows is the outcome under test.
          }

          expect(rowOf(world.list, agent.chatId).name, isNull);
        },
      );
    });

    group('Given a chat whose agent has ended,', () {
      late ChatWorld world;
      late AgentView agent;
      late AgentStop? stoppedBefore;

      setUpAll(() async {
        world = await ChatWorld.start(builder);
        agent = await world.launch();
        await world.agents.gateway.kill(agent.id);
        await world.agents.gateway.rm(agent.id);
        await until(() => world.agents.rowOf(agent.chatId)?.endedAt != null);
        await until(() => rowOf(world.list, agent.chatId).agentId == null);
        stoppedBefore = rowOf(world.list, agent.chatId).stopped;
      });

      group('when you rename it "Old parser",', () {
        late ChatListRow row;

        setUpAll(() async {
          await world.agents.rename(agent.chatId, 'Old parser');
          try {
            await until(
              () => rowOf(world.list, agent.chatId).name == 'Old parser',
            );
          } on TimeoutException {
            // What the row shows is the outcome under test.
          }
          row = rowOf(world.list, agent.chatId);
        });

        test('then its row is named "Old parser".', () {
          expect(row.name, 'Old parser');
        });

        test('then its row\'s stop stays as it was.', () {
          expect(row.stopped, stoppedBefore);
        });
      });
    });

    group('Given a live chat,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(builder);
        agent = await world.launch();
      });

      test(
        'when you rename it "  Fix   the\\nparser ", '
        'then it is named "Fix the parser".',
        () async {
          await world.agents.rename(agent.chatId, '  Fix   the\nparser ');

          expect(world.agents.chat(agent.chatId)?.name, 'Fix the parser');
        },
      );

      test(
        'when a chat the server has none of is renamed, '
        'then it is refused as not found.',
        () async {
          Object? failure;
          try {
            await world.agents.rename(987654321, 'Lexer');
          } on Object catch (error) {
            failure = error;
          }

          expect(
            failure,
            isA<AgentException>()
                .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                .having((e) => e.message, 'message', 'no chat 987654321'),
          );
        },
      );
    });

    group('Given a chat you named "Lexer",', () {
      late int chatId;

      setUpAll(() async {
        final world = await ChatWorld.start(builder);
        chatId = (await world.launch()).chatId;
        await world.agents.rename(chatId, 'Lexer');
        await world.close();
      });

      test(
        'when the server starts again, '
        'then its row is still named "Lexer".',
        () async {
          final world = await ChatWorld.start(builder);
          await until(() => world.list.rows.any((row) => row.chatId == chatId));

          expect(rowOf(world.list, chatId).name, 'Lexer');
        },
      );
    });

    /// The services on a new fake core, reading scratch homes, whose agent
    /// service's first database call once [_Held.holdWhen] holds waits until
    /// [_releaseHeld].
    Future<_Held> heldWorld() async {
      final homes = await OutsideHomes.create();
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final held = _Held(
        homes,
        core,
        FakeTerminals(core, outside: homes.sessions),
      );
      final gateway = HcGateway(
        socketPath: core.socketPath,
        filter: ServerHc.filter,
        requiredFeatures: ServerHc.requiredFeatures,
      );
      Future<T> withSession<T>(Future<T> Function(Session) action) async {
        if (held.holdWhen case final due? when due()) {
          held.holdWhen = null;
          held.entered.complete();
          await held.released.future;
        }
        return action(builder.build());
      }

      held.agents = AgentService(
        gateway: gateway,
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: withSession,
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
      );
      addTearDown(held.agents.close);
      final transcripts = TranscriptService(
        gateway: gateway,
        withSession: <T>(action) => action(builder.build()),
        chatOf: held.agents.chat,
        addressOf: held.agents.addressOf,
      )..start();
      addTearDown(transcripts.close);
      held.list = ChatList(agents: held.agents, transcripts: transcripts);
      addTearDown(held.list.close);
      return held;
    }

    group(
      'Given a live chat whose rename to "First" is still being written,',
      () {
        late _Held world;
        late int chatId;
        late Future<void> first;

        setUpAll(() async {
          world = await heldWorld();
          await world.agents.start();
          world.list.start();
          await until(() => world.agents.gateway.connected);
          final folder = await world.homes.folder('two-devices');
          final agent = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          chatId = agent.chatId;
          await until(() => world.agents.agents.containsKey(agent.id));
          world.holdWhen = () => true;
          first = world.agents.rename(chatId, 'First');
          await untilDone(world.entered.future, 'the write of "First" begun');
          addTearDown(() => _releaseHeld(world));
        });

        group('when another device renames it "Second" meanwhile,', () {
          late Chat? stored;
          late String? kept;
          late String? shown;

          setUpAll(() async {
            final second = world.agents.rename(chatId, 'Second');
            // The first write goes on once the second call has come.
            await pumpEventQueue();
            _releaseHeld(world);
            await first;
            await second;
            stored = await Chat.db.findById(builder.build(), chatId);
            kept = world.agents.chat(chatId)?.name;
            try {
              await until(() => rowOf(world.list, chatId).name == 'Second');
            } on TimeoutException {
              // What the row shows is the outcome under test.
            }
            shown = rowOf(world.list, chatId).name;
          });

          test('then the chat row has the later name, "Second".', () {
            expect(stored?.name, 'Second');
          });

          test('then the server and its rail show "Second".', () {
            expect((kept, shown), ('Second', 'Second'));
          });
        });
      },
    );

    group(
      'Given a stuck Claude chat whose replay is writing its revival,',
      () {
        const session = '22220000-0000-4000-8000-000000000001';
        late _Held world;
        late int chatId;
        late Future<BringInResult> replay;

        setUpAll(() async {
          world = await heldWorld();
          final folder = await world.homes.folder('rename-during-revival');
          await world.homes.claudeSession(session, cwd: folder);
          chatId = (await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 8),
                avatarSeed: 'stuck chat',
                sessionId: session,
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 8, 0, 1),
              ),
            ),
          )).id!;
          await world.agents.start();
          world.list.start();
          await until(() => world.agents.gateway.connected);
          // The revival: the first write once hc ran the replay.
          world.holdWhen = () =>
              world.core.calls.any((call) => call.$1 == 'terminal.run');
          replay = world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          await untilDone(world.entered.future, 'its revival\'s write begun');
          addTearDown(() => _releaseHeld(world));
        });

        group('when you rename it "Revived" before the revival lands,', () {
          late BringInResult result;
          late String? kept;
          late Chat? stored;

          setUpAll(() async {
            await world.agents.rename(chatId, 'Revived');
            _releaseHeld(world);
            result = await replay;
            kept = world.agents.chat(chatId)?.name;
            stored = await Chat.db.findById(builder.build(), chatId);
          });

          test('then it is replayed.', () {
            expect(result.outcome, BringInOutcome.replayed);
          });

          test('then the server keeps your name after the revival.', () {
            expect(kept, 'Revived');
          });

          test('then the chat row keeps your name.', () {
            expect(stored?.name, 'Revived');
          });
        });
      },
    );

    group('Given a named chat whose database rejects the name "Rejected",', () {
      late _Held world;
      late int chatId;
      late List<String?> announced;

      setUpAll(() async {
        world = await heldWorld();
        await world.agents.start();
        world.list.start();
        await until(() => world.agents.gateway.connected);
        chatId = (await world.agents.launch(
          LaunchRequest(
            kind: AgentKind.claude,
            cwd: await world.homes.folder('failed-rename'),
          ),
        )).chatId;
        await world.agents.rename(chatId, 'Original');
        await builder.build().db.unsafeExecute('''
          CREATE TRIGGER reject_one_chat_name
          BEFORE UPDATE OF "name" ON "chat"
          WHEN NEW.id = $chatId AND NEW.name = 'Rejected'
          BEGIN
            SELECT RAISE(FAIL, 'scratch name write failed');
          END;
        ''');
        addTearDown(
          () => builder.build().db.unsafeExecute(
            'DROP TRIGGER IF EXISTS reject_one_chat_name',
          ),
        );
        announced = [];
        final watch = world.agents.chatChanges
            .where((change) => change.chat.id == chatId)
            .listen((change) => announced.add(change.chat.name));
        addTearDown(watch.cancel);
      });

      group(
        'when a refused rename is followed by another device naming it "Accepted",',
        () {
          late Object? failure;
          late Chat? stored;
          late String? remembered;
          late List<String?> names;

          setUpAll(() async {
            world.holdWhen = () => true;
            addTearDown(() => _releaseHeld(world));
            final rejected = world.agents
                .rename(chatId, 'Rejected')
                .then<Object?>(
                  (_) => null,
                  onError: (Object error) => error,
                );
            await untilDone(
              world.entered.future,
              'the write of "Rejected" begun',
            );
            final accepted = world.agents.rename(chatId, 'Accepted');
            _releaseHeld(world);
            failure = await rejected;
            await accepted;
            stored = await Chat.db.findById(builder.build(), chatId);
            remembered = world.agents.chat(chatId)?.name;
            names = List.of(announced);
          });

          test(
            'then the failed write is reported and never announced as a name.',
            () {
              expect(failure, isNotNull);
              expect(names, ['Accepted']);
            },
          );

          test('then the later name reaches storage and memory.', () {
            expect((stored?.name, remembered), ('Accepted', 'Accepted'));
          });
        },
      );
    });

    group(
      'Given a restarted server with a named chat and a later title in its transcript,',
      () {
        late ChatWorld world;
        late int chatId;
        late List<ChatListEvent> first;
        late List<ChatListEvent> second;

        setUpAll(() async {
          final before = await ChatWorld.start(builder);
          final (:agent, :path) = await titled(before, title: 'First title');
          chatId = agent.chatId;
          await before.agents.rename(chatId, 'My name');
          await appendLines(path, [
            _title('Latest title'),
            _message('later-title', 'Saved'),
          ]);
          await until(
            () => rowOf(before.list, chatId).latestMessage == 'Saved',
          );
          await before.close();

          world = await ChatWorld.start(builder);
          RuddrServices.agents = world.agents;
          RuddrServices.chatList = world.list;
          addTearDown(() {
            RuddrServices.agents = null;
            RuddrServices.chatList = null;
          });
          first = [];
          second = [];
          for (final events in [first, second]) {
            final watch = endpoints.chats
                .watchList(asOwner(builder))
                .listen(events.add);
            addTearDown(watch.cancel);
            await until(() => events.isNotEmpty);
          }
        });

        group('when a device clears its name through chats.rename,', () {
          late List<String?> shown;
          late Chat? stored;

          setUpAll(() async {
            await endpoints.chats.rename(asOwner(builder), chatId, null);
            await until(
              () => [first, second].every(
                (events) => events.any(
                  (event) =>
                      event.row?.chatId == chatId &&
                      event.row?.name == 'Latest title',
                ),
              ),
            );
            shown = [
              for (final events in [first, second])
                events
                    .lastWhere((event) => event.row?.chatId == chatId)
                    .row!
                    .name,
            ];
            stored = await Chat.db.findById(builder.build(), chatId);
          });

          test('then both devices show the latest transcript title.', () {
            expect(shown, ['Latest title', 'Latest title']);
          });

          test('then the persisted override is cleared.', () {
            expect(stored?.name, isNull);
          });
        });
      },
    );

    group('Given a chat row outside this server\'s loaded chats,', () {
      late ChatWorld world;
      late Chat foreign;

      setUpAll(() async {
        world = await ChatWorld.start(builder);
        foreign = await Chat.db.insertRow(
          builder.build(),
          Chat(
            agentKind: AgentKind.claude,
            cwd: '/scratch/another-server',
            createdAt: DateTime.utc(2026, 11, 8),
            name: 'Another server',
          ),
        );
        RuddrServices.agents = world.agents;
        addTearDown(() => RuddrServices.agents = null);
      });

      group('when a device tries to rename that row through this server,', () {
        Object? failure;
        late Chat? stored;

        setUpAll(() async {
          try {
            await endpoints.chats.rename(
              asOwner(builder),
              foreign.id!,
              'Taken',
            );
          } on Object catch (error) {
            failure = error;
          }
          stored = await Chat.db.findById(builder.build(), foreign.id!);
        });

        test(
          'then it is refused as not found and its name stays untouched.',
          () {
            expect(
              failure,
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            );
            expect(stored?.name, 'Another server');
          },
        );
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The services of [heldWorld], and the database call they hold.
final class _Held {
  _Held(this.homes, this.core, this.terminals);

  final OutsideHomes homes;
  final FakeHcCore core;
  final FakeTerminals terminals;
  late final AgentService agents;
  late final ChatList list;

  /// When the agent service's next database call is held: the first one
  /// for which it holds, once set. That call completes [entered], and
  /// waits for [released].
  bool Function()? holdWhen;
  final entered = Completer<void>();
  final released = Completer<void>();
}

/// Lets the database call [world] holds go on.
void _releaseHeld(_Held world) {
  if (!world.released.isCompleted) world.released.complete();
}

String _title(String title) =>
    jsonEncode({'type': 'ai-title', 'aiTitle': title});

String _message(String id, String text) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': '2026-11-08T16:00:00Z',
  'message': {'content': text},
});
