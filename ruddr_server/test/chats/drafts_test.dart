import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import '../support/sessions.dart';

/// A chat holds one draft, the last one written (SPEC §6, chat.md: Your
/// draft follows you): each write replaces it in the order writes reach
/// the server, numbered one more each time and dated by the server's
/// clock, and every device watching the chat gets it.
void main() {
  withServerpod(
    'A chat\'s draft',
    (sessionBuilder, endpoints) {
      /// [stream]'s events as they come, cancelled after the test or group.
      List<ChatEvent> collect(Stream<ChatEvent> stream) {
        final events = <ChatEvent>[];
        final subscription = stream.listen(events.add);
        addTearDown(subscription.cancel);
        return events;
      }

      /// The drafts the `draft` events in [events] bring, as (text, at,
      /// number).
      List<(String, DateTime, int)> draftsIn(List<ChatEvent> events) => [
        for (final event in events)
          if (event.kind == ChatEventKind.draft)
            (event.draft!.text, event.draft!.at, event.draft!.version),
      ];

      /// The draft [draft] holds, as (text, at, number).
      (String, DateTime, int) whole(ChatDraft draft) =>
          (draft.text, draft.at, draft.version);

      /// The draft the resync of a new watch of [chatId] carries.
      Future<ChatDraft> resyncDraft(PauseWorld world, int chatId) async =>
          (await world.streams.watch(chatId).first).draft!;

      group('Given a Claude chat created at 14:30 and never written to,', () {
        var clock = DateTime.utc(2026, 11, 9, 14, 30);
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 9, 14, 30);
          world = await PauseWorld.start(sessionBuilder, now: () => clock);
          (agent, _) = await idleChat(world, 'draft-never');
        });

        test(
          'when a device watches it at 14:35, '
          'then its resync carries an empty draft numbered 0, dated at the chat\'s creation.',
          () async {
            clock = DateTime.utc(2026, 11, 9, 14, 35);
            final draft = await resyncDraft(world, agent.chatId);

            expect(whole(draft), ('', DateTime.utc(2026, 11, 9, 14, 30), 0));
          },
        );
      });

      group(
        'Given a Claude chat never written to, at 14:31 on the server\'s clock,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 31),
            );
            (agent, _) = await idleChat(world, 'draft-first');
            RuddrServices.agents = world.agents;
            addTearDown(() => RuddrServices.agents = null);
          });

          group(
            'when a device writes "Fix the parser" through chat.setDraft,',
            () {
              late ChatDraft answer;

              setUpAll(() async {
                answer = await endpoints.chat.setDraft(
                  asOwner(sessionBuilder),
                  agent.chatId,
                  'Fix the parser',
                );
              });

              test(
                'then it is answered with "Fix the parser", at 14:31, numbered 1.',
                () {
                  expect(whole(answer), (
                    'Fix the parser',
                    DateTime.utc(2026, 11, 9, 14, 31),
                    1,
                  ));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with the draft "Fix the parser", numbered 1, watched,',
        () {
          var clock = DateTime.utc(2026, 11, 9, 14, 31);
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(sessionBuilder, now: () => clock);
            (agent, _) = await idleChat(world, 'draft-clear');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
          });

          group('when a device clears it at 14:32,', () {
            late ChatDraft answer;

            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 9, 14, 32);
              answer = await world.agents.setDraft(agent.chatId, '');
              await until(() => draftsIn(events).isNotEmpty);
            });

            test(
              'then it is answered with an empty draft, at 14:32, numbered 2.',
              () {
                expect(whole(answer), (
                  '',
                  DateTime.utc(2026, 11, 9, 14, 32),
                  2,
                ));
              },
            );

            test(
              'then its watcher gets the empty draft, at 14:32, numbered 2.',
              () {
                expect(draftsIn(events), [
                  ('', DateTime.utc(2026, 11, 9, 14, 32), 2),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat with the draft "Fix the parser", numbered 1,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 31),
            );
            (agent, _) = await idleChat(world, 'draft-twice');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
          });

          group('when a device writes "Fix the parser" again,', () {
            late ChatDraft answer;
            late ChatDraft stored;

            setUpAll(() async {
              answer = await world.agents.setDraft(
                agent.chatId,
                'Fix the parser',
              );
              stored = await resyncDraft(world, agent.chatId);
            });

            test(
              'then it is answered with "Fix the parser", numbered 2.',
              () {
                expect((answer.text, answer.version), ('Fix the parser', 2));
              },
            );

            test('then the chat\'s draft is still "Fix the parser".', () {
              expect((stored.text, stored.version), ('Fix the parser', 2));
            });
          });
        },
      );

      group(
        'Given a Claude chat with the draft "Fix the parser", numbered 1, watched by the desktop and the phone,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> desktopEvents;
          late List<ChatEvent> phoneEvents;

          setUpAll(() async {
            world = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 31),
            );
            (agent, _) = await idleChat(world, 'draft-two-devices');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
            desktopEvents = collect(world.streams.watch(agent.chatId));
            phoneEvents = collect(world.streams.watch(agent.chatId));
            await until(
              () => desktopEvents.isNotEmpty && phoneEvents.isNotEmpty,
            );
          });

          group(
            'when the desktop writes "Fix the parser first" and the phone "Fix the lexer" at once, the phone\'s reaching the server last,',
            () {
              late List<ChatDraft> answers;
              late ChatDraft stored;

              setUpAll(() async {
                final desktop = world.agents.setDraft(
                  agent.chatId,
                  'Fix the parser first',
                );
                final phone = world.agents.setDraft(
                  agent.chatId,
                  'Fix the lexer',
                );
                answers = await Future.wait([desktop, phone]);
                await until(
                  () =>
                      draftsIn(desktopEvents).length == 2 &&
                      draftsIn(phoneEvents).length == 2,
                );
                stored = await resyncDraft(world, agent.chatId);
              });

              test(
                'then the desktop\'s write is answered numbered 2, and the phone\'s 3.',
                () {
                  expect(
                    [
                      for (final answer in answers)
                        (answer.text, answer.version),
                    ],
                    [('Fix the parser first', 2), ('Fix the lexer', 3)],
                  );
                },
              );

              test('then the chat\'s draft is the phone\'s.', () {
                expect((stored.text, stored.version), ('Fix the lexer', 3));
              });

              test(
                'then the desktop\'s watcher and the phone\'s both get the desktop\'s draft, then the phone\'s.',
                () {
                  final both = [
                    (
                      'Fix the parser first',
                      DateTime.utc(2026, 11, 9, 14, 31),
                      2,
                    ),
                    ('Fix the lexer', DateTime.utc(2026, 11, 9, 14, 31), 3),
                  ];

                  expect(
                    [draftsIn(desktopEvents), draftsIn(phoneEvents)],
                    [both, both],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose draft "Fix the parser" was written at 14:31,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 31),
            );
            (agent, _) = await idleChat(before, 'draft-restart');
            await before.agents.setDraft(agent.chatId, 'Fix the parser');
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
              'then the resync carries "Fix the parser", at 14:31, numbered 1.',
              () {
                expect(whole(carried), (
                  'Fix the parser',
                  DateTime.utc(2026, 11, 9, 14, 31),
                  1,
                ));
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat with the draft "Fix the parser" written at 14:31, numbered 1, watched, on a server that stops as its next draft reaches the database,',
        () {
          var clock = DateTime.utc(2026, 11, 9, 14, 31);
          var stopping = false;
          late PauseWorld before;
          late AgentView agent;
          late List<ChatEvent> events;

          setUpAll(() async {
            before = await PauseWorld.start(
              sessionBuilder,
              now: () => clock,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (stopping && T == Chat) {
                  throw StateError('scratch: the server stopped');
                }
                return action(sessionBuilder.build());
              },
            );
            (agent, _) = await idleChat(before, 'draft-stop-before');
            await before.agents.setDraft(agent.chatId, 'Fix the parser');
            events = collect(before.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
          });

          group(
            'when a device writes "Fix the lexer" at 14:32 and the server restarts,',
            () {
              Object? refusal;
              late ChatDraft carried;

              setUpAll(() async {
                clock = DateTime.utc(2026, 11, 9, 14, 32);
                stopping = true;
                try {
                  await before.agents.setDraft(agent.chatId, 'Fix the lexer');
                } on Object catch (error) {
                  refusal = error;
                }
                await before.close();
                final after = await PauseWorld.start(
                  sessionBuilder,
                  core: before.core,
                  terminals: before.terminals,
                );
                carried = await resyncDraft(after, agent.chatId);
              });

              test('then the write is refused.', () {
                expect(refusal, isA<StateError>());
              });

              test('then its watcher got no draft from it.', () {
                expect(draftsIn(events), isEmpty);
              });

              test(
                'then the resync after the restart carries "Fix the parser" as it was, at 14:31, numbered 1.',
                () {
                  expect(whole(carried), (
                    'Fix the parser',
                    DateTime.utc(2026, 11, 9, 14, 31),
                    1,
                  ));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with the draft "Fix the parser" written at 14:31, numbered 1, on a server that stops after its next draft\'s first database write,',
        () {
          var clock = DateTime.utc(2026, 11, 9, 14, 31);
          var armed = false;
          var writes = 0;
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(
              sessionBuilder,
              now: () => clock,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (armed && T == Chat && ++writes > 1) {
                  throw StateError('scratch: the server stopped');
                }
                return action(sessionBuilder.build());
              },
            );
            (agent, _) = await idleChat(before, 'draft-stop-partway');
            await before.agents.setDraft(agent.chatId, 'Fix the parser');
          });

          group(
            'when a device writes "Fix the lexer" at 14:32 and the server restarts,',
            () {
              late ChatDraft carried;

              setUpAll(() async {
                clock = DateTime.utc(2026, 11, 9, 14, 32);
                armed = true;
                try {
                  await before.agents.setDraft(agent.chatId, 'Fix the lexer');
                } on Object {
                  // Cut off partway: what it left is what the then reads.
                }
                await before.close();
                final after = await PauseWorld.start(
                  sessionBuilder,
                  core: before.core,
                  terminals: before.terminals,
                );
                carried = await resyncDraft(after, agent.chatId);
              });

              test(
                'then the resync after the restart carries the draft as it was or as written, never half of it.',
                () {
                  expect(
                    whole(carried),
                    anyOf(
                      equals((
                        'Fix the parser',
                        DateTime.utc(2026, 11, 9, 14, 31),
                        1,
                      )),
                      equals((
                        'Fix the lexer',
                        DateTime.utc(2026, 11, 9, 14, 32),
                        2,
                      )),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group('Given two Claude chats, each watched,', () {
        late PauseWorld world;
        late AgentView first;
        late AgentView second;
        late List<ChatEvent> firstEvents;

        setUpAll(() async {
          world = await PauseWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 9, 14, 31),
          );
          (first, _) = await idleChat(world, 'draft-first-chat');
          (second, _) = await idleChat(world, 'draft-second-chat');
          firstEvents = collect(world.streams.watch(first.chatId));
          final secondEvents = collect(world.streams.watch(second.chatId));
          await until(() => firstEvents.isNotEmpty && secondEvents.isNotEmpty);
        });

        group(
          'when a device writes "Fix the lexer" to the second, then "Fix the parser" to the first,',
          () {
            setUpAll(() async {
              await world.agents.setDraft(second.chatId, 'Fix the lexer');
              await world.agents.setDraft(first.chatId, 'Fix the parser');
              await until(() => draftsIn(firstEvents).isNotEmpty);
            });

            test(
              'then the first chat\'s watcher gets its own draft alone.',
              () {
                expect(draftsIn(firstEvents), [
                  ('Fix the parser', DateTime.utc(2026, 11, 9, 14, 31), 1),
                ]);
              },
            );
          },
        );
      });

      group('Given the chat services with one Claude chat,', () {
        late PauseWorld world;

        setUpAll(() async {
          world = await PauseWorld.start(sessionBuilder);
          await idleChat(world, 'draft-unknown');
        });

        test(
          'when a draft is written to a chat this server doesn\'t have, '
          'then it is refused as not found.',
          () async {
            await expectLater(
              world.agents.setDraft(999999, 'Fix the parser'),
              throwsA(
                isA<AgentException>().having(
                  (e) => e.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
