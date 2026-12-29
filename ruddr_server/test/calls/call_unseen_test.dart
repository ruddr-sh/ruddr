import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A call an app showed to nobody (S838; calls/p4 A): as a desktop says
/// you've left it with no key or click since, by its PC's 5 minutes or a
/// lock, what still waits for you goes where you are, as one made then; as a
/// phone's app leaves the screen, it stands there by itself, and only its
/// gone goes to it. The phones, the desktops and Google are stand-ins.
void main() {
  withServerpod('A call shown to nobody', (sessionBuilder, endpoints) {
    group('Given the desktop in front on no chat, and the phone behind,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching desktop;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        desktop = watchAs(world, desktopAt(front: true, shown: const []));
        watchAs(world, phoneAt(front: false, shown: const []));
      });

      group('when an agent stops, and the desktop says you left it,', () {
        setUp(() async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop
            ..saysItShowed()
            ..saysYouLeft();
          await world.made();
        });

        test('then its stop is pushed to the phone.', () {
          expect(
            [for (final push in world.pushes) (push.type, push.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        });

        test('then it waits on the desktop as its notification.', () {
          expect(
            [for (final call in desktop.calls) (call.chatId, call.showAs)],
            [
              (agent.chatId, CallShow.toast),
              (agent.chatId, CallShow.notification),
            ],
          );
        });
      });

      test(
        'when an agent stops, and the desktop says you left it and says so again a minute later, '
        'then its stop is pushed once.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop
            ..saysItShowed()
            ..saysYouLeft();
          await world.made();
          world.advance(const Duration(minutes: 1));
          desktop.saysYouLeft();
          await world.made();

          expect(world.pushes, hasLength(1));
        },
      );

      test(
        'when an agent asks to run "git push", and the desktop says you left it, '
        'then the ask is pushed to the phone.',
        () async {
          final asked = await world.ask(agent, 'git push');
          await world.made();
          desktop
            ..saysItShowed()
            ..saysYouLeft();
          await world.made();

          expect([for (final push in world.pushes) push.approvalId], [asked]);
        },
      );

      test(
        'when an agent asks to run "git push", you answer it on the phone, and the desktop says you left it, '
        'then nothing is pushed.',
        () async {
          await world.ask(agent, 'git push');
          await world.made();
          desktop.saysItShowed();
          world.hookTakes(agent, 'allow');
          await world.statusOf(agent, 'working');
          await world.made();
          desktop.saysYouLeft();
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );

      test(
        'when an agent stops, it works again, and the desktop says you left it, '
        'then nothing is pushed.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop.saysItShowed();
          await world.statusOf(agent, 'working');
          await world.made();
          desktop.saysYouLeft();
          await world.made();

          expect(world.pushes, isEmpty);
        },
      );

      test(
        'when the turn of your prompt "Fix the parser" ends, and the desktop says you left it, '
        'then nothing is pushed: it only finished.',
        () async {
          final File transcript = await world.transcriptOf(agent);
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
          await world.made();
          desktop
            ..saysItShowed()
            ..saysYouLeft();
          await world.made();

          expect((desktop.calls.length, world.pushes.length), (1, 0));
        },
      );

      test(
        'when an agent stops, and the desktop says you left it with the cloud out of reach and back in front before it returns, '
        'then it stands there as its notification, and nothing is pushed.',
        () async {
          world.away = true;
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop
            ..saysItShowed()
            ..saysYouLeft();
          await world.made();
          world.away = false;
          desktop.at(desktopAt(front: true, shown: const []));
          world.advance(const Duration(seconds: 15));
          await world.made();

          expect(desktop.calls.last.showAs, CallShow.notification);
          expect(world.pushes, isEmpty);
        },
      );

      test(
        'when an agent stops, the server restarts, and the desktop, back on it, says you left it, '
        'then its stop is pushed to the phone.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop.saysItShowed();
          final stop = desktop.calls.single.id;
          await world.restart();
          final back = watchAs(world, desktopAt(front: true, shown: [stop]));
          await world.made();
          back.at(desktopAt(front: false, shown: const [], unseen: [stop]));
          await world.made();

          expect(
            [for (final push in world.pushes) (push.type, push.chatId)],
            [(CallType.stopped, agent.chatId)],
          );
        },
      );

      test(
        'when an agent stops, you leave the desktop with the server down, and it starts again, '
        'then its stop is pushed once the apps had their 6 s to come back.',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop.saysItShowed();
          final stop = desktop.calls.single.id;
          await world.restart(comesBack: const Duration(seconds: 6));
          watchAs(
            world,
            desktopAt(front: false, shown: const [], unseen: [stop]),
          );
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

      test(
        'when an agent stops, the desktop says you left it with the cloud out of reach, and the server restarts with it back, '
        'then its stop is pushed to the phone.',
        () async {
          world.away = true;
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          desktop
            ..saysItShowed()
            ..saysYouLeft();
          await world.made();
          world.away = false;
          await world.restart();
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

    group(
      'Given a coordinator\'s decision "Where does the window go?" that called as a toast on the desktop in front, the phone behind,',
      () {
        late CallWorld world;
        late Teammate caller;
        late Watching desktop;
        late int decisionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          desktop = watchAs(world, desktopAt(front: true, shown: const []));
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
          desktop.saysItShowed();
        });

        test(
          'when the desktop says you left it, '
          'then the decision is pushed to the phone.',
          () async {
            desktop.saysYouLeft();
            await world.made();

            expect(
              [for (final push in world.pushes) (push.type, push.decisionId)],
              [(CallType.decision, decisionId)],
            );
          },
        );

        test(
          'when its agent settles it on A, and the desktop says you left it, '
          'then nothing is pushed.',
          () async {
            await world.decisions.decisions.settle(caller.token, 'shell/p1', [
              'A',
            ]);
            await world.made();
            desktop.saysYouLeft();
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );

        test(
          'when its agent withdraws it, and the desktop says you left it, '
          'then nothing is pushed.',
          () async {
            await world.decisions.decisions.withdraw(
              caller.token,
              'shell/p1',
              'Opened by mistake',
            );
            await world.made();
            desktop.saysYouLeft();
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );
      },
    );

    group(
      'Given a coordinator\'s check "The list is ready to check" that called as a toast on the desktop in front, the phone behind,',
      () {
        late CallWorld world;
        late Teammate caller;
        late Watching desktop;
        late int decisionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          desktop = watchAs(world, desktopAt(front: true, shown: const []));
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'release',
            kind: DecisionKind.check,
            waits: false,
            markdown: '# The list is ready to check',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
          desktop.saysItShowed();
        });

        test(
          'when the desktop says you left it, '
          'then the check is pushed to the phone.',
          () async {
            desktop.saysYouLeft();
            await world.made();

            expect(
              [for (final push in world.pushes) (push.type, push.decisionId)],
              [(CallType.decision, decisionId)],
            );
          },
        );
      },
    );

    group(
      'Given an agent\'s reply to your note on its decision that called as a toast on the desktop in front, the phone behind,',
      () {
        late CallWorld world;
        late Teammate caller;
        late Watching desktop;
        late int decisionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          final note = await world.decisions.decisions.note(
            decisionId,
            version: 1,
            pin: 'q',
            text: 'Why not below?',
          );
          await world.statusOf(caller.agent, 'working');
          await world.made();
          world.forgetPushes();
          desktop = watchAs(world, desktopAt(front: true, shown: const []));
          await world.decisions.decisions.reply(
            caller.token,
            'shell/p1',
            note.id!,
            'Below hides the input.',
          );
          await world.made();
          desktop.saysItShowed();
        });

        test(
          'when the desktop says you left it, '
          'then the reply is pushed to the phone.',
          () async {
            desktop.saysYouLeft();
            await world.made();

            expect(
              [for (final push in world.pushes) (push.type, push.decisionId)],
              [(CallType.reply, decisionId)],
            );
          },
        );

        test(
          'when you read it on the phone, and the desktop says you left it, '
          'then nothing is pushed.',
          () async {
            await world.decisions.decisions.seen(decisionId);
            await world.made();
            desktop.saysYouLeft();
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );
      },
    );

    group('Given two desktops, the first in front on no chat,', () {
      late CallWorld world;
      late AgentView agent;
      late Watching first;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        first = watchAs(world, desktopAt(front: true, shown: const []));
      });

      group(
        'when an agent stops, you come to the second, and the first says you left it,',
        () {
          late Watching second;

          setUp(() async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
            first.saysItShowed();
            second = watchAs(world, desktopAt(front: true, shown: const []));
            first.saysYouLeft();
            await world.made();
            second.saysItShowed();
            await world.made();
          });

          test('then the second has it as a toast.', () {
            expect(
              [for (final call in second.calls) (call.chatId, call.showAs)],
              [(agent.chatId, CallShow.toast)],
            );
          });

          test('then nothing is pushed.', () {
            expect(world.pushes, isEmpty);
          });
        },
      );

      test(
        'when an agent stops with both in front, and the first alone says you left it, '
        'then the second got it once, and nothing is pushed.',
        () async {
          final second = watchAs(
            world,
            desktopAt(front: true, shown: const []),
          );
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          first.saysItShowed();
          second.saysItShowed();
          first.saysYouLeft();
          await world.made();

          expect((second.calls.length, world.pushes.length), (1, 0));
        },
      );

      test(
        'when an agent stops with both in front, and each says you left it, '
        'then its stop is pushed once.',
        () async {
          final second = watchAs(
            world,
            desktopAt(front: true, shown: const []),
          );
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();
          first.saysItShowed();
          second.saysItShowed();
          first.saysYouLeft();
          await world.made();
          second.saysYouLeft();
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

    group(
      'Given the phone in front on no chat, its app\'s pushes going to device 3,',
      () {
        late CallWorld world;
        late AgentView agent;
        late Watching phone;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.phones[7] = [3];
          agent = await world.launch();
          phone = watchAs(
            world,
            phoneAt(front: true, shown: const []),
            app: 7,
          );
        });

        group(
          'when an agent asks to run "git push", the app leaves the screen, and you answer on the PC,',
          () {
            late String asked;

            setUp(() async {
              asked = await world.ask(agent, 'git push');
              await world.made();
              phone
                ..saysItShowed()
                ..saysYouLeft();
              await world.made();
              world.hookTakes(agent, 'allow');
              await world.statusOf(agent, 'working');
              await world.made();
            });

            test('then nothing was pushed: it stands there by itself.', () {
              expect(world.pushes, isEmpty);
            });

            test('then its gone goes to device 3.', () {
              expect(
                [
                  for (final gone in world.gones)
                    (gone.data.approvalId, gone.to.single),
                ],
                [(asked, 3)],
              );
            });
          },
        );

        test(
          'when an agent asks to run "git push", and the app leaves the screen as you answer it on the PC, '
          'then its gone goes to device 3 all the same.',
          () async {
            final asked = await world.ask(agent, 'git push');
            await world.made();
            phone.saysItShowed();
            world.hookTakes(agent, 'allow');
            await world.statusOf(agent, 'working');
            await world.made();
            phone.saysYouLeft();
            await world.made();

            expect(
              [
                for (final gone in world.gones)
                  (gone.data.approvalId, gone.to.single),
              ],
              [(asked, 3)],
            );
          },
        );

        test(
          'when an agent stops with the desktop in front too, the app leaves the screen, and the desktop says you left it, '
          'then nothing is pushed: the phone has it.',
          () async {
            final desktop = watchAs(
              world,
              desktopAt(front: true, shown: const []),
            );
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
            phone
              ..saysItShowed()
              ..saysYouLeft();
            desktop.saysItShowed();
            await world.made();
            desktop.saysYouLeft();
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );

        test(
          'when an agent stops with the desktop in front too, you see it on the phone and put it away, and the desktop says you left it, '
          'then nothing is pushed.',
          () async {
            final desktop = watchAs(
              world,
              desktopAt(front: true, shown: const []),
            );
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await world.made();
            phone.saysItShowed();
            desktop.saysItShowed();
            phone.at(
              phoneAt(front: false, shown: [phone.calls.single.id]),
            );
            world.advance(const Duration(minutes: 4));
            desktop.saysYouLeft();
            await world.made();

            expect(world.pushes, isEmpty);
          },
        );
      },
    );

    group(
      'Given your phone, paired as app 7, its pushes going to device 3, in front and watching through the endpoint,',
      () {
        late CallWorld world;
        late AgentView agent;
        late StreamController<AppPlace> places;
        late List<CallView> calls;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          RuddrServices.calls = world.calls;
          addTearDown(() => RuddrServices.calls = null);
          world.phones[7] = [3];
          agent = await world.launch();
          places = StreamController<AppPlace>();
          addTearDown(places.close);
          calls = [];
          final watching = endpoints.calls
              .watch(
                sessionBuilder.copyWith(
                  authentication: AuthenticationOverride.authenticationInfo(
                    '7',
                    {Pairing.owner},
                  ),
                ),
                places.stream,
              )
              .where((event) => event.kind == CallEventKind.call)
              .listen((event) => calls.add(event.call!));
          addTearDown(watching.cancel);
          places.add(phoneAt(front: true, shown: const []));
          await until(
            () => world.calls.places.isNotEmpty,
            what: 'the phone\'s first place',
          );
        });

        test(
          'when an agent stops, the app leaves the screen, and the agent works again, '
          'then its gone goes to device 3.',
          () async {
            await world.statusOf(agent, 'error', msg: 'API Error: 500');
            await until(() => calls.isNotEmpty, what: 'the stop\'s toast');
            places.add(
              AppPlace(
                platform: DevicePlatform.android,
                front: false,
                shown: const [],
                unseen: [calls.single.id],
              ),
            );
            await until(
              () => !world.calls.places.single.front,
              what: 'the phone\'s place off the screen',
            );
            await world.made();
            await world.statusOf(agent, 'working');
            await world.made();

            expect(
              [
                for (final gone in world.gones)
                  (gone.data.type, gone.to.single),
              ],
              [(CallType.stopped, 3)],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
