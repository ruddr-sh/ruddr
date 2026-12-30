import 'dart:async';

import 'package:ruddr_client/call_words.dart'
    show conversationNamed, decisionNamed;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';
import '../support/sessions.dart';

/// Where a call goes (S51's rule), decided once for all the apps: nowhere
/// when one in front reads its chat; else, with any in front, a toast on
/// each of those alone; else a push to each phone and a notification on
/// each desktop. A place stands 90 s, while its stream does.
void main() {
  withServerpod('Where a call goes', (sessionBuilder, endpoints) {
    group(
      'Given a desktop app in front reading another chat, and the phone behind,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching desktop;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          final other = await world.launch();
          desktop = watchAs(
            world,
            desktopAt(front: true, chatId: other.chatId),
          );
          phone = watchAs(world, phoneAt(front: false));
        });

        group('when a chat\'s agent reports the error "API Error: 500",', () {
          setUp(() async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
          });

          test('then the desktop app gets it as a toast.', () {
            expect(
              [
                for (final call in desktop.calls)
                  (call.type, call.chatId, call.showAs),
              ],
              [(CallType.stopped, agent.chatId, CallShow.toast)],
            );
          });

          test('then the phone gets nothing.', () {
            expect(phone.calls, isEmpty);
          });

          test('then nothing is pushed.', () {
            expect(world.pushes, isEmpty);
          });
        });
      },
    );

    group(
      'Given a desktop app in front reading a chat, and the phone behind,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching desktop;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          desktop = watchAs(
            world,
            desktopAt(front: true, chatId: agent.chatId),
          );
          phone = watchAs(world, phoneAt(front: false));
        });

        group('when its agent reports the error "API Error: 500",', () {
          late List<Call> made;

          setUp(() async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            made = await world.made();
          });

          test('then neither app gets it.', () {
            expect([...desktop.calls, ...phone.calls], isEmpty);
          });

          test('then nothing is pushed.', () {
            expect(world.pushes, isEmpty);
          });

          test('then its call is made all the same.', () {
            expect([for (final call in made) call.type], [CallType.stopped]);
          });
        });
      },
    );

    group(
      'Given the phone in front on a chat\'s decision "Where does the window go?", which covers its conversation, your note on it, and the desktop app in front on no chat,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int decisionId;
        late String noteId;
        late Watching desktop;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
          final note = await world.decisions.decisions.note(
            decisionId,
            version: 1,
            pin: 'q',
            text: 'Why not below?',
          );
          noteId = note.id!;
          await world.statusOf(caller.agent, 'working');
          await world.made();
          desktop = watchAs(world, desktopAt(front: true));
          phone = watchAs(
            world,
            phoneAt(
              front: true,
              chatId: caller.chatId,
              reads: [decisionNamed(decisionId)],
            ),
          );
        });

        test(
          'when its agent reports the error "API Error: 500", '
          'then each gets it as a toast, as nobody reads the conversation (A674).',
          () async {
            await world.statusOf(caller.agent, 'error', msg: 'API Error: 500');
            await world.made();

            expect(
              [
                for (final app in [desktop, phone])
                  [for (final call in app.calls) (call.type, call.showAs)],
              ],
              [
                [(CallType.stopped, CallShow.toast)],
                [(CallType.stopped, CallShow.toast)],
              ],
            );
          },
        );

        test(
          'when its agent replies to your note, '
          'then the reply\'s call is made, and neither gets it, as you read it there (A674).',
          () async {
            await world.decisions.decisions.reply(
              caller.token,
              'shell/p1',
              noteId,
              'Below hides the input.',
            );
            final made = await world.made();

            expect(
              (made.last.type, desktop.calls.length + phone.calls.length),
              (CallType.reply, 0),
            );
          },
        );
      },
    );

    group(
      'Given the phone in front on a chat, its conversation open, and the desktop app in front on no chat,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching desktop;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          desktop = watchAs(world, desktopAt(front: true));
          phone = watchAs(
            world,
            phoneAt(
              front: true,
              chatId: agent.chatId,
              reads: [conversationNamed(agent.chatId)],
            ),
          );
        });

        test(
          'when its agent reports the error "API Error: 500", '
          'then the call is made, and neither gets it (A674).',
          () async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            final made = await world.made();

            expect(
              (made.single.type, desktop.calls.length + phone.calls.length),
              (CallType.stopped, 0),
            );
          },
        );
      },
    );

    group('Given the desktop app and the phone behind,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching desktop;
      late Watching phone;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        desktop = watchAs(world, desktopAt(front: false));
        phone = watchAs(world, phoneAt(front: false));
      });

      group('when a chat\'s agent reports the error "API Error: 500",', () {
        setUp(() async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
        });

        test('then the desktop app gets it as a notification.', () {
          expect(
            [
              for (final call in desktop.calls)
                (call.type, call.chatId, call.showAs),
            ],
            [(CallType.stopped, agent.chatId, CallShow.notification)],
          );
        });

        test('then the phone\'s stream gets nothing.', () {
          expect(phone.calls, isEmpty);
        });

        test('then one push names the stop and its chat.', () {
          expect(world.pushes, [
            (
              type: CallType.stopped,
              chatId: agent.chatId,
              decisionId: null,
              approvalId: null,
              threadId: null,
            ),
          ]);
        });
      });
    });

    group(
      'Given the Mac\'s app, a Linux desktop\'s, an iPhone\'s, and one on a platform this server doesn\'t know, all behind,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching mac;
        late Watching linux;
        late Watching iPhone;
        late Watching unknown;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          mac = watchAs(
            world,
            AppPlace(platform: DevicePlatform.macOS, front: false),
          );
          linux = watchAs(
            world,
            AppPlace(platform: DevicePlatform.linux, front: false),
          );
          iPhone = watchAs(
            world,
            AppPlace(platform: DevicePlatform.iOS, front: false),
          );
          unknown = watchAs(
            world,
            AppPlace(platform: DevicePlatform.unknown, front: false),
          );
        });

        group('when a chat\'s agent reports the error "API Error: 500",', () {
          setUp(() async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
          });

          test(
            'then the Mac\'s app and the Linux desktop\'s each get it as a notification, as Windows does.',
            () {
              expect(
                [
                  for (final desktop in [mac, linux])
                    [
                      for (final call in desktop.calls)
                        (call.type, call.chatId, call.showAs),
                    ],
                ],
                [
                  [(CallType.stopped, agent.chatId, CallShow.notification)],
                  [(CallType.stopped, agent.chatId, CallShow.notification)],
                ],
              );
            },
          );

          test(
            'then the iPhone\'s stream gets nothing, as Android\'s, and neither does the unknown one\'s.',
            () {
              expect([...iPhone.calls, ...unknown.calls], isEmpty);
            },
          );
        });
      },
    );

    group('Given the phone in front, and the desktop app behind,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching desktop;
      late Watching phone;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        desktop = watchAs(world, desktopAt(front: false));
        phone = watchAs(world, phoneAt(front: true));
      });

      group('when a chat\'s agent reports the error "API Error: 500",', () {
        setUp(() async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
        });

        test('then the phone gets it as a toast.', () {
          expect(
            [for (final call in phone.calls) (call.type, call.showAs)],
            [(CallType.stopped, CallShow.toast)],
          );
        });

        test('then the desktop app gets nothing.', () {
          expect(desktop.calls, isEmpty);
        });

        test('then nothing is pushed.', () {
          expect(world.pushes, isEmpty);
        });
      });
    });

    group('Given a desktop app that said it was in front 91 s ago,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching desktop;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        desktop = watchAs(world, desktopAt(front: true));
        world.advance(const Duration(seconds: 91));
      });

      group('when a chat\'s agent reports the error "API Error: 500",', () {
        setUp(() async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
        });

        test('then the desktop app gets it as a notification.', () {
          expect(
            [for (final call in desktop.calls) call.showAs],
            [CallShow.notification],
          );
        });

        test('then it is pushed.', () {
          expect(
            [for (final push in world.pushes) push.type],
            [
              CallType.stopped,
            ],
          );
        });
      });
    });

    group('Given a desktop app in front whose places\' stream ended,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching desktop;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        desktop = watchAs(world, desktopAt(front: true));
        await desktop.endPlaces();
      });

      group('when a chat\'s agent reports the error "API Error: 500",', () {
        setUp(() async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
        });

        test('then the desktop app gets it as a notification.', () {
          expect(
            [for (final call in desktop.calls) call.showAs],
            [CallShow.notification],
          );
        });

        test('then it is pushed.', () {
          expect(
            [for (final push in world.pushes) push.type],
            [
              CallType.stopped,
            ],
          );
        });
      });
    });

    group(
      'Given a coordinator in "app" named "Window", '
      'and the desktop app behind, watching through the endpoint,',
      () {
        late CallWorld world;
        late Teammate caller;
        late List<CallEvent> events;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          RuddrServices.calls = world.calls;
          addTearDown(() => RuddrServices.calls = null);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.chats.agents.rename(caller.chatId, 'Window');
          await until(
            () => world.chats.list.rowOf(caller.chatId)?.name == 'Window',
          );
          final places = StreamController<AppPlace>();
          addTearDown(places.close);
          events = [];
          final watching = endpoints.calls
              .watch(asOwner(sessionBuilder), places.stream)
              // What comes first says only that the server hears what the app
              // shows (S834).
              .where((event) => event.kind != CallEventKind.hearsShown)
              .listen(events.add);
          addTearDown(watching.cancel);
          places.add(desktopAt(front: false));
          await until(() => world.calls.places.isNotEmpty);
        });

        group(
          'when its agent opens a decision it waits for, '
          '"Where does the window go?", and its turn ends,',
          () {
            late CallView? read;

            setUp(() async {
              await world.decisions.decisions.open(
                caller.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# Where does the window go?\n## A. Beside the chat',
              );
              await world.endTurnOf(caller.agent);
              await world.made();
              await until(() => events.isNotEmpty);
              read = await endpoints.calls.read(
                asOwner(sessionBuilder),
                caller.chatId,
                CallType.decision,
                (await world.decisions.rowsOf(caller)).single.id,
                null,
              );
            });

            test(
              'then the desktop app\'s notification names the chat, its project, '
              'and the decision\'s kind and question.',
              () {
                final call = events.single.call!;
                expect(
                  (
                    call.showAs,
                    call.chatName,
                    call.avatarSeed,
                    call.projectName,
                    call.decisionKind,
                    call.title,
                  ),
                  (
                    CallShow.notification,
                    'Window',
                    world.chats.list.rowOf(caller.chatId)!.avatarSeed,
                    'app',
                    DecisionKind.one,
                    'Where does the window go?',
                  ),
                );
              },
            );

            test(
              'then calls.read gives the phone the same call, with no way to show it.',
              () {
                expect(
                  read?.toJson(),
                  events.single.call!.copyWith(showAs: null).toJson(),
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
