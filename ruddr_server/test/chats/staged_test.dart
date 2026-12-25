import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import '../support/sessions.dart';

/// A chat's staged messages (S118; chat.md, Stage a message, send another,
/// bring it back): what you stage waits on the chat's list, the newest
/// first, until you bring it back or discard it, and follows you to every
/// device as the draft does (SPEC §6). Each stage, bring back or discard is
/// one change of the chat's box, numbered with its draft's writes.
void main() {
  withServerpod(
    'A chat\'s staged messages',
    (sessionBuilder, endpoints) {
      /// [stream]'s events as they come, cancelled after the test or group.
      List<ChatEvent> collect(Stream<ChatEvent> stream) {
        final events = <ChatEvent>[];
        final subscription = stream.listen(events.add);
        addTearDown(subscription.cancel);
        return events;
      }

      /// What [draft] holds: its text, its number, and its staged messages,
      /// each as (id, text, at).
      List<Object> box(ChatDraft draft) => [
        draft.text,
        draft.version,
        [
          for (final message in draft.staged!)
            (message.id, message.text, message.at),
        ],
      ];

      /// The drafts the `draft` events in [events] bring, each as [box]
      /// gives it.
      List<List<Object>> boxesIn(List<ChatEvent> events) => [
        for (final event in events)
          if (event.kind == ChatEventKind.draft) box(event.draft!),
      ];

      /// The draft the resync of a new watch of [chatId] carries.
      Future<ChatDraft> resyncDraft(PauseWorld world, int chatId) async =>
          (await world.streams.watch(chatId).first).draft!;

      /// [kind] as an [AgentException]'s.
      Matcher refusedAs(AgentErrorKind kind) =>
          isA<AgentException>().having((e) => e.kind, 'kind', kind);

      group(
        'Given a Claude chat with the draft "Fix the parser", numbered 1, watched by the phone, at 14:32 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> phoneEvents;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 32),
            );
            (agent, _) = await idleChat(world, 'staged-stage');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
            RuddrServices.agents = world.agents;
            addTearDown(() => RuddrServices.agents = null);
            phoneEvents = collect(world.streams.watch(agent.chatId));
            await until(() => phoneEvents.isNotEmpty);
          });

          group(
            'when the desktop stages the box\'s "Fix the parser" through chat.stage,',
            () {
              late ChatDraft answer;
              late ChatDraft carried;

              setUpAll(() async {
                answer = await endpoints.chat.stage(
                  asOwner(sessionBuilder),
                  agent.chatId,
                  'Fix the parser',
                );
                await until(() => boxesIn(phoneEvents).isNotEmpty);
                carried = await resyncDraft(world, agent.chatId);
              });

              test(
                'then it is answered with an empty draft numbered 2, "Fix the parser" staged as message 2 at 14:32.',
                () {
                  expect(box(answer), [
                    '',
                    2,
                    [(2, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 32))],
                  ]);
                },
              );

              test('then the phone\'s watcher gets that draft.', () {
                expect(boxesIn(phoneEvents), [box(answer)]);
              });

              test('then a new watch\'s resync carries that draft.', () {
                expect(box(carried), box(answer));
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" at 14:32, then "Fix the lexer" at 14:33,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            var clock = DateTime.utc(2026, 11, 16, 14, 32);
            world = await PauseWorld.start(sessionBuilder, now: () => clock);
            (agent, _) = await idleChat(world, 'staged-list');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            clock = DateTime.utc(2026, 11, 16, 14, 33);
            await world.agents.stage(agent.chatId, 'Fix the lexer');
          });

          test(
            'when a device watches it, '
            'then its resync lists "Fix the lexer" first, as message 2, then "Fix the parser", as message 1, the draft empty.',
            () async {
              final carried = await resyncDraft(world, agent.chatId);

              expect(box(carried), [
                '',
                2,
                [
                  (2, 'Fix the lexer', DateTime.utc(2026, 11, 16, 14, 33)),
                  (1, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 32)),
                ],
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, its draft empty, watched by the phone, at 14:33 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> phoneEvents;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 33),
            );
            (agent, _) = await idleChat(world, 'staged-back-empty');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            RuddrServices.agents = world.agents;
            addTearDown(() => RuddrServices.agents = null);
            phoneEvents = collect(world.streams.watch(agent.chatId));
            await until(() => phoneEvents.isNotEmpty);
          });

          group(
            'when the desktop brings message 1 back through chat.bringBack,',
            () {
              late ChatDraft answer;

              setUpAll(() async {
                answer = await endpoints.chat.bringBack(
                  asOwner(sessionBuilder),
                  agent.chatId,
                  1,
                );
                await until(() => boxesIn(phoneEvents).isNotEmpty);
              });

              test(
                'then it is answered with the draft "Fix the parser" numbered 2, nothing staged.',
                () {
                  expect(box(answer), ['Fix the parser', 2, isEmpty]);
                },
              );

              test('then the phone\'s watcher gets that draft.', () {
                expect(boxesIn(phoneEvents), [box(answer)]);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, then wrote the draft "Ask about the lexer", numbered 2, watched by the phone, at 14:34 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> phoneEvents;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 34),
            );
            (agent, _) = await idleChat(world, 'staged-back-words');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            await world.agents.setDraft(agent.chatId, 'Ask about the lexer');
            phoneEvents = collect(world.streams.watch(agent.chatId));
            await until(() => phoneEvents.isNotEmpty);
          });

          group('when the desktop brings message 1 back,', () {
            late ChatDraft answer;

            setUpAll(() async {
              answer = await world.agents.bringBack(agent.chatId, 1);
              await until(() => boxesIn(phoneEvents).isNotEmpty);
            });

            test(
              'then it is answered with the draft "Fix the parser" numbered 3, "Ask about the lexer" staged in its place as message 3 at 14:34.',
              () {
                expect(box(answer), [
                  'Fix the parser',
                  3,
                  [
                    (
                      3,
                      'Ask about the lexer',
                      DateTime.utc(2026, 11, 16, 14, 34),
                    ),
                  ],
                ]);
              },
            );

            test('then the phone\'s watcher gets that draft.', () {
              expect(boxesIn(phoneEvents), [box(answer)]);
            });
          });
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1 and "Fix the lexer" as message 2, then wrote the draft "Ask about the tests", numbered 3, watched by the phone, at 14:35 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> phoneEvents;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 35),
            );
            (agent, _) = await idleChat(world, 'staged-discard');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            await world.agents.stage(agent.chatId, 'Fix the lexer');
            await world.agents.setDraft(agent.chatId, 'Ask about the tests');
            RuddrServices.agents = world.agents;
            addTearDown(() => RuddrServices.agents = null);
            phoneEvents = collect(world.streams.watch(agent.chatId));
            await until(() => phoneEvents.isNotEmpty);
          });

          group(
            'when the desktop discards message 1 through chat.discardStaged,',
            () {
              late ChatDraft answer;

              setUpAll(() async {
                answer = await endpoints.chat.discardStaged(
                  asOwner(sessionBuilder),
                  agent.chatId,
                  1,
                );
                await until(() => boxesIn(phoneEvents).isNotEmpty);
              });

              test(
                'then it is answered with the draft "Ask about the tests" numbered 4, "Fix the lexer" alone staged.',
                () {
                  expect(box(answer), [
                    'Ask about the tests',
                    4,
                    [(2, 'Fix the lexer', DateTime.utc(2026, 11, 16, 14, 35))],
                  ]);
                },
              );

              test('then the phone\'s watcher gets that draft.', () {
                expect(boxesIn(phoneEvents), [box(answer)]);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, at 14:36 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 36),
            );
            (agent, _) = await idleChat(world, 'staged-write');
            await world.agents.stage(agent.chatId, 'Fix the parser');
          });

          test(
            'when a device writes the draft "Fix the lexer", '
            'then it is answered with "Fix the lexer" numbered 2, "Fix the parser" still staged.',
            () async {
              final answer = await world.agents.setDraft(
                agent.chatId,
                'Fix the lexer',
              );

              expect(box(answer), [
                'Fix the lexer',
                2,
                [(1, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 36))],
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, with the draft "Fix the lexer", numbered 2, watched, at 14:37 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 37),
            );
            (agent, _) = await idleChat(world, 'staged-send');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            await world.agents.setDraft(agent.chatId, 'Fix the lexer');
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
          });

          test(
            'when you send "Fix the lexer" to its agent, '
            'then its watcher gets the empty draft numbered 3, "Fix the parser" still staged.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the lexer');
              await until(() => boxesIn(events).isNotEmpty);

              expect(boxesIn(events), [
                [
                  '',
                  3,
                  [(1, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 37))],
                ],
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, its draft empty, watched by the desktop and the phone,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> desktopEvents;
          late List<ChatEvent> phoneEvents;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 38),
            );
            (agent, _) = await idleChat(world, 'staged-same-at-once');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            desktopEvents = collect(world.streams.watch(agent.chatId));
            phoneEvents = collect(world.streams.watch(agent.chatId));
            await until(
              () => desktopEvents.isNotEmpty && phoneEvents.isNotEmpty,
            );
          });

          group(
            'when the desktop and the phone bring message 1 back at once, the phone\'s reaching the server last,',
            () {
              late ChatDraft desktopAnswer;
              Object? phoneRefusal;
              late ChatDraft stored;

              setUpAll(() async {
                final desktop = world.agents.bringBack(agent.chatId, 1);
                final phone = world.agents.bringBack(agent.chatId, 1);
                desktopAnswer = await desktop;
                try {
                  await phone;
                } on Object catch (error) {
                  phoneRefusal = error;
                }
                await until(
                  () =>
                      boxesIn(desktopEvents).isNotEmpty &&
                      boxesIn(phoneEvents).isNotEmpty,
                );
                stored = await resyncDraft(world, agent.chatId);
              });

              test(
                'then the desktop\'s is answered with the draft "Fix the parser" numbered 2, nothing staged.',
                () {
                  expect(box(desktopAnswer), ['Fix the parser', 2, isEmpty]);
                },
              );

              test('then the phone\'s is refused as not found.', () {
                expect(phoneRefusal, refusedAs(AgentErrorKind.notFound));
              });

              test('then both watchers get the desktop\'s draft alone.', () {
                expect(
                  [boxesIn(desktopEvents), boxesIn(phoneEvents)],
                  [
                    [box(desktopAnswer)],
                    [box(desktopAnswer)],
                  ],
                );
              });

              test('then the chat keeps the desktop\'s draft.', () {
                expect(box(stored), box(desktopAnswer));
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1 and "Fix the lexer" as message 2, its draft empty, at 14:39 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 39),
            );
            (agent, _) = await idleChat(world, 'staged-two-at-once');
            await world.agents.stage(agent.chatId, 'Fix the parser');
            await world.agents.stage(agent.chatId, 'Fix the lexer');
          });

          group(
            'when the desktop brings message 1 back and the phone message 2 at once, the phone\'s reaching the server last,',
            () {
              late List<ChatDraft> answers;
              late ChatDraft stored;

              setUpAll(() async {
                final desktop = world.agents.bringBack(agent.chatId, 1);
                final phone = world.agents.bringBack(agent.chatId, 2);
                answers = await Future.wait([desktop, phone]);
                stored = await resyncDraft(world, agent.chatId);
              });

              test(
                'then the desktop\'s is answered with "Fix the parser" numbered 3, and the phone\'s with "Fix the lexer" numbered 4.',
                () {
                  expect(
                    [
                      for (final answer in answers)
                        (answer.text, answer.version),
                    ],
                    [('Fix the parser', 3), ('Fix the lexer', 4)],
                  );
                },
              );

              test(
                'then the chat\'s draft is the phone\'s "Fix the lexer", and the desktop\'s "Fix the parser" is staged again as message 4.',
                () {
                  expect(box(stored), [
                    'Fix the lexer',
                    4,
                    [(4, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 39))],
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1 at 14:40,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 40),
            );
            (agent, _) = await idleChat(before, 'staged-restart');
            await before.agents.stage(agent.chatId, 'Fix the parser');
          });

          group('when the server restarts and a device watches the chat,', () {
            late ChatDraft carried;

            setUpAll(() async {
              await before.close();
              final after = await PauseWorld.start(
                sessionBuilder,
                core: before.core,
                terminals: before.terminals,
              );
              carried = await resyncDraft(after, agent.chatId);
            });

            test(
              'then the resync carries "Fix the parser" staged as message 1 at 14:40, the draft empty, numbered 1.',
              () {
                expect(box(carried), [
                  '',
                  1,
                  [(1, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 40))],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, sent with an id,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String sendId;

          setUp(() async {
            world = await PauseWorld.start(sessionBuilder);
            (agent, _) = await idleChat(world, 'staged-once');
            // Its own in every run: chats outlive each test here.
            sendId = 'stage-${agent.chatId}';
            await world.agents.stage(
              agent.chatId,
              'Fix the parser',
              sendId: sendId,
            );
          });

          test(
            'when the server restarts and the same goes again with that id, '
            'then the box stages it once.',
            () async {
              await world.close();
              final after = await PauseWorld.start(
                sessionBuilder,
                core: world.core,
                terminals: world.terminals,
              );
              RuddrServices.agents = after.agents;
              addTearDown(() => RuddrServices.agents = null);
              final answer = await endpoints.chat.stage(
                asOwner(sessionBuilder),
                agent.chatId,
                'Fix the parser',
                sendId: sendId,
              );

              expect(
                [answer.version, for (final it in answer.staged!) it.text],
                [1, 'Fix the parser'],
              );
            },
          );

          group(
            'when you bring it back, write "Fix the lexer" over it, and the same goes again with that id,',
            () {
              late ChatDraft answer;

              setUp(() async {
                await world.agents.bringBack(agent.chatId, 1);
                await world.agents.setDraft(agent.chatId, 'Fix the lexer');
                answer = await world.agents.stage(
                  agent.chatId,
                  'Fix the parser',
                  sendId: sendId,
                );
              });

              test('then it answers as the first did, message 1 staged.', () {
                expect(
                  [answer.version, for (final it in answer.staged!) it.id],
                  [1, 1],
                );
              });

              test('then the box holds what you wrote, nothing staged.', () {
                expect(box(world.agents.draftOf(agent.chatId)!), [
                  'Fix the lexer',
                  3,
                  isEmpty,
                ]);
              });
            },
          );

          test(
            'when you stage the same words with an id of their own, then with none, '
            'then the box stages them three times.',
            () async {
              await world.agents.stage(
                agent.chatId,
                'Fix the parser',
                sendId: '$sendId-2',
              );
              final answer = await world.agents.stage(
                agent.chatId,
                'Fix the parser',
              );

              expect([for (final it in answer.staged!) it.id], [3, 2, 1]);
            },
          );
        },
      );

      group(
        'Given a Claude chat that staged "Fix the parser" as message 1, its draft empty,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 16, 14, 41),
            );
            (agent, _) = await idleChat(world, 'staged-refused');
            await world.agents.stage(agent.chatId, 'Fix the parser');
          });

          group(
            'when a device brings back message 7, which it never staged,',
            () {
              Object? refusal;
              late ChatDraft stored;

              setUpAll(() async {
                try {
                  await world.agents.bringBack(agent.chatId, 7);
                } on Object catch (error) {
                  refusal = error;
                }
                stored = await resyncDraft(world, agent.chatId);
              });

              test('then it is refused as not found.', () {
                expect(refusal, refusedAs(AgentErrorKind.notFound));
              });

              test(
                'then the chat still stages "Fix the parser", its draft empty, numbered 1.',
                () {
                  expect(box(stored), [
                    '',
                    1,
                    [(1, 'Fix the parser', DateTime.utc(2026, 11, 16, 14, 41))],
                  ]);
                },
              );
            },
          );

          test(
            'when a device discards message 7, which it never staged, '
            'then it is refused as not found.',
            () async {
              await expectLater(
                world.agents.discardStaged(agent.chatId, 7),
                throwsA(refusedAs(AgentErrorKind.notFound)),
              );
            },
          );

          test(
            'when a device stages a box that holds only spaces and a line feed, '
            'then it is refused as invalid.',
            () async {
              await expectLater(
                world.agents.stage(agent.chatId, '  \n'),
                throwsA(refusedAs(AgentErrorKind.invalid)),
              );
            },
          );

          test(
            'when a device stages "Fix the lexer" in a chat this server doesn\'t have, '
            'then it is refused as not found.',
            () async {
              await expectLater(
                world.agents.stage(999999, 'Fix the lexer'),
                throwsA(refusedAs(AgentErrorKind.notFound)),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s chat that staged "Fix the parser", with the draft "Fix the lexer",',
        () {
          late DecisionWorld world;
          late int chatId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            chatId = (await world.coordinatorOf('staged-delete')).chatId;
            await world.chats.agents.stage(chatId, 'Fix the parser');
            await world.chats.agents.setDraft(chatId, 'Fix the lexer');
          });

          test(
            'when the chat is deleted, '
            'then its row keeps no staged message and no draft.',
            () async {
              await ChatDeletes(
                agents: world.chats.agents,
                list: world.chats.list,
                transcripts: world.chats.transcripts,
                asks: world.chats.asks,
                decisions: world.decisions,
              ).delete(chatId);
              final row = await Chat.db.findById(
                sessionBuilder.build(),
                chatId,
              );

              expect(
                (row?.deletedAt != null, row?.staged, row?.draft),
                (
                  true,
                  null,
                  null,
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
