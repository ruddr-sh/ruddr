import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// A call is owed until a device has shown it (S834): an app in front says
/// it showed its toast, and one that nobody says so of within 10 s goes on
/// to where you are without that app; a push that couldn't leave goes again,
/// once; and a start waits for the apps to come back. The phones, the
/// desktops and Google are stand-ins, and an app's line that's gone is one
/// that says nothing.
void main() {
  withServerpod('A call owed until it is shown', (sessionBuilder, _) {
    group('Given the phone in front on no chat, its line to the PC gone,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        watchAs(world, phoneAt(front: true, shown: const []));
      });

      test(
        'when an agent stops, and 9 s pass, '
        'then nothing is pushed yet.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          world.advance(const Duration(seconds: 9));
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );

      test(
        'when an agent stops, and 10 s pass, '
        'then its stop is pushed to the phone.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          world.advance(const Duration(seconds: 10));
          await world.made();

          expect(
            [for (final push in world.pushes) (push.type, push.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );

      test(
        'when an agent asks to run "git push", you answer it on the PC, and 10 s pass, '
        'then nothing is pushed.',
        () async {
          await world.ask(agent, 'git push');
          await world.made();
          world.hookTakes(agent, 'allow');
          await world.statusOf(agent, 'working');
          world.advance(const Duration(seconds: 10));
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );
    });

    group('Given the phone in front on no chat, its line to the PC up,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching phone;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        phone = watchAs(world, phoneAt(front: true, shown: const []));
      });

      test(
        'when an agent stops, the phone says it showed the toast, and a minute passes, '
        'then nothing is pushed.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          phone.saysItShowed();
          world.advance(const Duration(minutes: 1));
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );
    });

    group("Given the phone in front on an agent's chat, its line gone,", () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        watchAs(
          world,
          phoneAt(front: true, chatId: agent.chatId, shown: const []),
        );
      });

      test(
        'when that agent stops, and 10 s pass, '
        'then its stop is pushed to the phone.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          world.advance(const Duration(seconds: 10));
          await world.made();

          expect(
            [for (final push in world.pushes) push.chatId],
            [
              agent.chatId,
            ],
          );
        },
      );
    });

    group("Given the phone in front on an agent's chat, its line up,", () {
      late CallWorld world;
      late AgentView agent;
      late Watching phone;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        phone = watchAs(
          world,
          phoneAt(front: true, chatId: agent.chatId, shown: const []),
        );
      });

      test(
        'when that agent stops, the phone says you have it before you, and a minute passes, '
        'then nothing is pushed.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          phone.saysItShowed();
          world.advance(const Duration(minutes: 1));
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );
    });

    group(
      'Given the desktop in front on no chat, its line gone, and the phone behind,',
      () {
        late CallWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          watchAs(world, desktopAt(front: true, shown: const []));
          watchAs(world, phoneAt(front: false, shown: const []));
        });

        test(
          'when an agent stops, and 10 s pass, '
          'then its stop is pushed to the phone.',
          () async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
            world.advance(const Duration(seconds: 10));
            await world.made();

            expect(
              [for (final push in world.pushes) push.chatId],
              [
                agent.chatId,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the desktop and the phone both in front on no chat, the phone\'s line gone,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching desktop;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          desktop = watchAs(world, desktopAt(front: true, shown: const []));
          watchAs(world, phoneAt(front: true, shown: const []));
        });

        test(
          'when an agent stops, the desktop says it showed the toast, and a minute passes, '
          'then nothing is pushed.',
          () async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
            desktop.saysItShowed();
            world.advance(const Duration(minutes: 1));
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );
      },
    );

    group(
      'Given the phone in front on an agent\'s chat whose newest message hasn\'t come to it, so that it says it reads none, and the desktop in front on no chat,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching desktop;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          desktop = watchAs(world, desktopAt(front: true, shown: const []));
          phone = watchAs(
            world,
            phoneAt(
              front: true,
              chatId: agent.chatId,
              reads: const [],
              shown: const [],
            ),
          );
        });

        test(
          'when that agent stops, '
          'then the desktop gets its toast too (A674).',
          () async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();

            expect(
              [
                for (final watching in [desktop, phone])
                  [for (final call in watching.calls) call.showAs],
              ],
              [
                [CallShow.toast],
                [CallShow.toast],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the phone in front on no chat, its app from before S834, which says nothing of what it showed,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          phone = watchAs(world, phoneAt(front: true));
        });

        group('when an agent stops, and a minute passes,', () {
          setUp(() async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
            world.advance(const Duration(minutes: 1));
            await world.made();
          });

          test('then the phone got its one toast.', () {
            expect(
              [for (final call in phone.calls) call.showAs],
              [
                CallShow.toast,
              ],
            );
          });

          test('then nothing is pushed.', () {
            expect(world.pushes, isEmpty);
          });
        });
      },
    );

    group('Given nobody in front, and the cloud out of reach,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        world.away = true;
        agent = await world.launch();
      });

      test(
        'when an agent asks to run "git push", and the cloud is back 15 s later, '
        'then the ask is pushed.',
        () async {
          final asked = await world.ask(agent, 'git push');
          await world.made();
          world
            ..away = false
            ..advance(const Duration(seconds: 15));
          await world.made();

          expect([for (final push in world.pushes) push.approvalId], [asked]);
        },
      );

      test(
        'when an agent asks to run "git push", the cloud is back 15 s later, and ten minutes pass, '
        'then the ask was pushed once.',
        () async {
          await world.ask(agent, 'git push');
          await world.made();
          world
            ..away = false
            ..advance(const Duration(seconds: 15));
          await world.made();
          world.advance(const Duration(minutes: 10));
          await world.made();

          expect(world.pushes, hasLength(1));
        },
      );

      test(
        'when an agent asks to run "git push", you answer it on the PC, and the cloud is back, '
        'then nothing is pushed.',
        () async {
          await world.ask(agent, 'git push');
          await world.made();
          world.hookTakes(agent, 'allow');
          await world.statusOf(agent, 'working');
          await world.made();
          world
            ..away = false
            ..advance(const Duration(seconds: 15));
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );

      test(
        'when two agents stop, one after the other, and the cloud is back as a third stops, '
        "then the third's goes, and the two after it, the older first.",
        () async {
          final second = await world.launch();
          final third = await world.launch();
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          await world.statusOf(second, 'error', msg: 'API Error: 500');
          await world.made();
          world.away = false;
          await world.statusOf(third, 'error', msg: 'API Error: 500');
          await world.made();

          expect(
            [for (final push in world.pushes) push.chatId],
            [third.chatId, agent.chatId, second.chatId],
          );
        },
      );

      test(
        'when an agent stops, you come to the phone in front, and it says it showed the toast, '
        'then nothing is pushed as the cloud is back.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          final phone = watchAs(
            world,
            phoneAt(front: true, shown: const []),
          );
          world.advance(const Duration(seconds: 15));
          await world.made();
          phone.saysItShowed();
          world
            ..away = false
            ..advance(const Duration(minutes: 1));
          await world.made();

          expect((phone.calls.length, world.pushes.length), (1, 0));
        },
      );

      test(
        'when an agent stops, the server restarts, and the cloud is back, '
        'then its stop is pushed once the apps had their 6 s to come back.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          world.away = false;
          await world.restart(comesBack: const Duration(seconds: 6));
          await world.made();
          final before = world.pushes.length;
          world.advance(const Duration(seconds: 6));
          await world.made();

          expect(before, 0);
          expect(
            [for (final push in world.pushes) push.chatId],
            [
              agent.chatId,
            ],
          );
        },
      );
    });

    group(
      'Given a chat whose turn of yours ended while the server was down,',
      () {
        late CallWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            comesBack: const Duration(seconds: 6),
          );
          agent = await world.launch();
          final File transcript = await world.transcriptOf(agent);
          await world.stop();
          final at = DateTime.now().toUtc();
          final end = at.add(const Duration(seconds: 3));
          await world.write(agent, transcript, [
            claudePrompt(
              'u1',
              'Fix the parser',
              at.add(const Duration(seconds: 1)),
            ),
            claudeReply(
              'r1',
              'Fixed.',
              at.add(const Duration(seconds: 2)),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', end),
          ], end: end);
        });

        group(
          'when the server starts, and your desktop, in front on no chat, is back 4 s later,',
          () {
            late Watching desktop;

            setUp(() async {
              await world.restart();
              await world.made();
              world.advance(const Duration(seconds: 4));
              desktop = watchAs(
                world,
                desktopAt(front: true, shown: const []),
              );
              world.advance(const Duration(seconds: 2));
              await world.made();
            });

            test('then the desktop has it as a toast.', () {
              expect(
                [for (final call in desktop.calls) (call.type, call.showAs)],
                [(CallType.finished, CallShow.toast)],
              );
            });

            test('then nothing is pushed.', () {
              expect(world.pushes, isEmpty);
            });
          },
        );

        test(
          'when the server starts, and no app is back within 6 s, '
          'then it is pushed to the phone.',
          () async {
            await world.restart();
            await world.made();
            world.advance(const Duration(seconds: 6));
            await world.made();

            expect(
              [for (final push in world.pushes) (push.type, push.chatId)],
              [(CallType.finished, agent.chatId)],
            );
          },
        );
      },
    );

    group('Given no phone paired, and the desktop closed,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        world.reaches = const [];
        agent = await world.launch();
      });

      test(
        'when an agent stops, and the desktop opens in front an hour later, '
        'then its stop shows there as a toast.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          world.advance(const Duration(hours: 1));
          final desktop = watchAs(
            world,
            desktopAt(front: true, shown: const []),
          );
          await world.made();

          expect(
            [for (final call in desktop.calls) (call.chatId, call.showAs)],
            [(agent.chatId, CallShow.toast)],
          );
        },
      );

      test(
        'when an agent stops, and the desktop opens behind another window an hour later, '
        'then its stop shows there as a notification, once.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          world.advance(const Duration(hours: 1));
          final behind = desktopAt(front: false, shown: const []);
          final desktop = watchAs(world, behind);
          await world.made();
          desktop.at(behind);
          await world.made();

          expect(
            [for (final call in desktop.calls) (call.chatId, call.showAs)],
            [(agent.chatId, CallShow.notification)],
          );
        },
      );

      test(
        'when an agent stops, it works again, and the desktop opens, '
        'then nothing shows there.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          await world.statusOf(agent, 'working');
          await world.made();
          final desktop = watchAs(
            world,
            desktopAt(front: true, shown: const []),
          );
          await world.made();

          expect(desktop.calls, isEmpty);
        },
      );

      test(
        'when an agent stops, the server restarts, and the desktop opens, '
        'then its stop shows there as a toast.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          await world.restart();
          await world.made();
          final desktop = watchAs(
            world,
            desktopAt(front: true, shown: const []),
          );
          await world.made();

          expect(
            [for (final call in desktop.calls) (call.chatId, call.showAs)],
            [(agent.chatId, CallShow.toast)],
          );
        },
      );
    });

    group('Given the phone paired and behind, and the desktop closed,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        world.reaches = const [3];
        agent = await world.launch();
      });

      test(
        'when an agent stops, its push reaches the phone, and the desktop opens, '
        'then nothing shows there.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          final desktop = watchAs(
            world,
            desktopAt(front: true, shown: const []),
          );
          await world.made();

          expect((world.pushes.length, desktop.calls.length), (1, 0));
        },
      );
    });

    group('Given an app that watches the calls,', () {
      late CallWorld world;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
      });

      test(
        'when its stream opens, '
        'then the server first says it hears which calls the app showed.',
        () async {
          final first = await untilDone(
            world.calls.watch(const Stream.empty()).first,
            'the stream\'s first event',
          );

          expect(first.kind, CallEventKind.hearsShown);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
