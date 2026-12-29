import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../calls/support/pushes.dart' show pairedPhone;
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import 'support/agent_boxes.dart';
import 'support/pull_world.dart' show claudeScreen;

/// A panel or a menu of an agent's own standing open in its terminal (S775), as
/// Codex's `/status`, Claude's `/config` and Antigravity's `/context` do,
/// whoever opened it. hc calls its agent at rest under it, and it would take a
/// message's words as its keys and its Enter as a choice: so nothing is typed
/// into it, its chat says it stands at its own dialog, and what's for it goes
/// in once the panel is closed.
void main() {
  withServerpod(
    'A panel open in an agent\'s terminal',
    (builder, endpoints) {
      late PauseWorld world;
      late AgentView agent;

      /// Has a Codex chat in [state], its terminal showing [screen] (mechanics
      /// only).
      Future<void> codexShowing(String screen, {required String state}) async {
        agent = await codexIn(
          world,
          session: 's775-${DateTime.now().microsecondsSinceEpoch}',
          state: state,
        );
        world.terminals.screens[agent.id] = screen;
      }

      setUp(() async {
        await noEarlierChats(builder);
        world = await PauseWorld.start(
          builder,
          settleAfter: const Duration(seconds: 1),
        );
      });

      Future<void> waitForDelivery() async {
        await until(
          () => world.typedInto(agent.id).isNotEmpty,
          what: 'the message typed',
        );
        await until(
          () => world.agents.heldOf(agent.chatId).isEmpty,
          what: 'nothing waiting',
        );
      }

      /// Waits until what was sent, refused, waits for its agent to be ready
      /// (mechanics only).
      Future<void> waitsForReady() => until(
        () =>
            world.agents
                .recordOf(agent.chatId)
                ?.batches
                .any((it) => it.phase == m.BatchPhase.waiting) ??
            false,
        what: 'the message waiting for its agent',
      );

      group(
        'Given a resting Codex chat, its status panel open in its terminal,',
        () {
          setUp(() async {
            await codexShowing(codexPanel, state: 'idle');
          });

          group('when you send "Go on.",', () {
            setUp(() async {
              await world.agents.sendToChat(
                agent.chatId,
                'Go on.',
                sendId: 's775-${DateTime.now().microsecondsSinceEpoch}',
              );
            });

            test('then nothing is typed into it.', () {
              expect(world.typedInto(agent.id), isEmpty);
            });

            test('then "Go on." waits in its chat.', () {
              expect(
                [for (final it in world.agents.heldOf(agent.chatId)) it.text],
                ['Go on.'],
              );
            });

            test('then its chat is blocked at Codex\'s own dialog.', () {
              expect(
                world.agents.stopOf(agent.chatId),
                AgentStop.ownDialog,
              );
            });
          });

          group('when you send "Go on." and close the panel,', () {
            setUp(() async {
              await world.agents.sendToChat(
                agent.chatId,
                'Go on.',
                sendId: 's775-${DateTime.now().microsecondsSinceEpoch}',
              );
              world.terminals.screens[agent.id] = codexScreen('');
              await waitForDelivery();
            });

            test('then "Go on." goes in, once.', () {
              expect(world.typedInto(agent.id), ['Go on.']);
            });

            test('then its chat is blocked no more.', () {
              expect(world.agents.stopOf(agent.chatId), isNull);
            });
          });
        },
      );

      test(
        'Given a resting Codex chat, a menu open over its thread and its empty box under it, '
        'when another agent sends it "Merge it.", '
        'then nothing is typed into it.',
        () async {
          await codexShowing(codexMenuOver, state: 'idle');

          await world.agents.sendToChat(
            agent.chatId,
            'Merge it.',
            caller: 't7',
          );

          expect(world.typedInto(agent.id), isEmpty);
        },
      );

      group(
        'Given a resting Codex chat with its persistent-mode model picker open in the terminal and a paired phone,',
        () {
          setUp(() async {
            await codexShowing(codexModelPicker, state: 'idle');
            await pairedPhone(builder.build(), id: 775);
            addTearDown(() async {
              final session = builder.build();
              await PairedDevice.db.deleteWhere(
                session,
                where: (row) => row.id.equals(775),
              );
            });
            RuddrServices.agents = world.agents;
            addTearDown(() => RuddrServices.agents = null);
          });

          group('when you send "Go on." from the phone,', () {
            late bool waits;

            setUp(() async {
              waits = await endpoints.agents.sendToChat(
                asOwner(builder, app: 775),
                agent.chatId,
                'Go on.',
                sendId: 'phone-panel-send',
              );
            });

            test('then it waits in the chat.', () {
              expect(waits, isTrue);
              expect(
                world.agents
                    .heldOf(agent.chatId)
                    .map((message) => message.text),
                ['Go on.'],
              );
            });

            test('then nothing reaches the model picker.', () {
              expect(world.typedInto(agent.id), isEmpty);
            });
          });
        },
      );

      test(
        'Given a resting Codex chat, its list of sessions to resume open in its terminal, '
        'when you send "Go on.", '
        'then nothing is typed into it.',
        () async {
          await codexShowing(codexResumePicker, state: 'idle');

          await world.agents.sendToChat(agent.chatId, 'Go on.');

          expect(world.typedInto(agent.id), isEmpty);
        },
      );

      group(
        'Given a resting Codex chat with its model picker open, whose screen hc is slow to show, and "Go on.", sent to it, waiting,',
        () {
          late Completer<void> shown;

          setUp(() async {
            await world.close();
            world = await PauseWorld.start(
              builder,
              lookWithin: const Duration(milliseconds: 50),
              settleAfter: const Duration(seconds: 1),
            );
            await codexShowing(codexModelPicker, state: 'idle');
            shown = Completer<void>();
            addTearDown(() {
              if (!shown.isCompleted) shown.complete();
            });
            world.terminals.answeringRead = (_) => shown.future;
            await world.agents.sendToChat(agent.chatId, 'Go on.');
            await waitsForReady();
          });

          test(
            'when hc shows nothing yet, '
            'then nothing is typed into it.',
            () {
              expect(
                (
                  world.typedInto(agent.id).length,
                  world.agents.heldOf(agent.chatId).length,
                ),
                (0, 1),
              );
            },
          );

          test(
            'when hc shows the picker at last, '
            'then its chat says it stands at its own dialog.',
            () async {
              shown.complete();
              await until(
                () => world.agents.stopOf(agent.chatId) != null,
                what: 'its chat stopped',
              );

              expect(
                world.agents.stopOf(agent.chatId),
                AgentStop.ownDialog,
              );
            },
          );

          test(
            'when hc shows it at last, and you close the picker, '
            'then "Go on." goes in once.',
            () async {
              shown.complete();
              await until(
                () => world.agents.stopOf(agent.chatId) == AgentStop.ownDialog,
                what: 'the chat standing at its model picker',
              );
              world.terminals.screens[agent.id] = codexScreen('');
              await waitForDelivery();

              expect(world.typedInto(agent.id), ['Go on.']);
            },
          );
        },
      );

      test(
        'Given a resting Codex chat, its box empty, whose screen hc is slow to show, '
        'when you send "Go on.", and hc shows it at last, '
        'then "Go on." goes in once.',
        () async {
          await world.close();
          world = await PauseWorld.start(
            builder,
            lookWithin: const Duration(milliseconds: 50),
            settleAfter: const Duration(seconds: 1),
          );
          await codexShowing(codexScreen(''), state: 'idle');
          final shown = Completer<void>();
          addTearDown(() {
            if (!shown.isCompleted) shown.complete();
          });
          world.terminals.answeringRead = (_) => shown.future;

          await world.agents.sendToChat(agent.chatId, 'Go on.');
          await waitsForReady();
          world.terminals.answeringRead = null;
          shown.complete();
          await waitForDelivery();

          expect(world.typedInto(agent.id), ['Go on.']);
        },
      );

      group(
        'Given a resting Claude chat, its settings open in its terminal,',
        () {
          setUp(() async {
            agent = await claudeIn(
              world,
              session: 's775-${DateTime.now().microsecondsSinceEpoch}',
              state: 'idle',
            );
            world.terminals.screens[agent.id] = claudeSettings;
          });

          test(
            'when you send "Go on.", '
            'then nothing is typed into it.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');

              expect(world.typedInto(agent.id), isEmpty);
            },
          );

          group('when you send "Go on." and close the settings,', () {
            setUp(() async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');
              world.terminals.screens[agent.id] = claudeScreen('');
              await waitForDelivery();
            });

            test('then "Go on." goes in once.', () {
              expect(world.typedInto(agent.id), ['Go on.']);
            });
          });
        },
      );

      group(
        'Given a resting Antigravity chat, its context panel open under its empty box,',
        () {
          setUp(() async {
            agent = await antigravityIn(
              world,
              session: 's775-${DateTime.now().microsecondsSinceEpoch}',
              model: 'gemini-4-hydrogen',
              effort: 'low',
              state: 'idle',
            );
            world.terminals.screens[agent.id] = antigravityPanel;
          });

          test(
            'when you send "Go on.", '
            'then nothing is typed into it.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');

              expect(world.typedInto(agent.id), isEmpty);
            },
          );

          group('when you send "Go on." and close the panel,', () {
            setUp(() async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');
              world.terminals.screens[agent.id] = antigravityScreen('');
              await waitForDelivery();
            });

            test('then "Go on." goes in once.', () {
              expect(world.typedInto(agent.id), ['Go on.']);
            });
          });
        },
      );

      test(
        'Given a resting Claude chat, the permission it was given still drawn on its screen, '
        'when you send "Go on.", '
        'then "Go on." goes in.',
        () async {
          agent = await claudeIn(
            world,
            session: 's775-${DateTime.now().microsecondsSinceEpoch}',
            state: 'idle',
          );
          world.terminals.screens[agent.id] =
              Kit.named('claude').json('screens/permission.json')['text']!
                  as String;

          await world.agents.sendToChat(agent.chatId, 'Go on.');

          expect(world.typedInto(agent.id), ['Go on.']);
        },
      );

      test(
        'Given a resting Codex chat started on Codex 0.169.0, which answers "/status" in its chat, and Codex 0.180.0, whose "/status" opens a panel, installed since, '
        'when you send it "/status", '
        'then "/status" goes in.',
        () async {
          var installed = '0.169.0';
          world.agents.installedVersion = (_) => installed;
          await codexShowing(codexScreen(''), state: 'idle');
          installed = '0.180.0';

          await world.agents.sendToChat(agent.chatId, '/status');

          expect(world.typedInto(agent.id), ['/status']);
        },
      );

      group(
        'Given a Codex chat at work, its status panel open in its terminal,',
        () {
          setUp(() async {
            await codexShowing(codexPanel, state: 'working');
          });

          group('when you send "Go on.",', () {
            setUp(() async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');
            });

            test('then nothing is typed into it.', () {
              expect(world.typedInto(agent.id), isEmpty);
            });

            test('then its chat says it stands at its own dialog.', () {
              expect(
                world.agents.stopOf(agent.chatId),
                AgentStop.ownDialog,
              );
            });
          });

          test(
            'when you send "Go on.", and close the panel as it works on, '
            'then its chat says it stands at no dialog any more.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');
              world.terminals.screens[agent.id] = codexScreen('');
              await until(
                () => world.agents.stopOf(agent.chatId) == null,
                what: 'its chat at no panel',
              );

              expect(
                world.agents.agentOf(agent.chatId)?.status?.state,
                AgentState.working,
              );
            },
          );

          group(
            'when you send "Go on.", its turn ends, and you close the panel,',
            () {
              setUp(() async {
                await world.agents.sendToChat(agent.chatId, 'Go on.');
                world.terminals.status(agent.id, 'idle');
                await until(
                  () =>
                      world.agents.stopOf(agent.chatId) == AgentStop.ownDialog,
                  what: 'its chat at that panel',
                );
                world.terminals.screens[agent.id] = codexScreen('');
                await waitForDelivery();
              });

              test('then "Go on." goes in once.', () {
                expect(world.typedInto(agent.id), ['Go on.']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
