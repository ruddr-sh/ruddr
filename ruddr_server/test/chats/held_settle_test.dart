import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Settling a message left going',
    (builder, _) {
      /// A world whose chat, paused to resume [session], had "First" going
      /// into its resumed agent, its box empty, reporting the session's transcript, as
      /// the server stopped, hc never answering; its transcript held the
      /// lines [held] before. Returns the world, the resumed agent and the
      /// transcript's path.
      Future<(PauseWorld, AgentView, String)> leftGoing(
        String session, {
        List<String> held = const [],
      }) async {
        final world = await PauseWorld.start(builder);
        final (paused, path) = await world.pausedChat(session);
        await appendLines(path, held);
        final answer = world.core.onCall;
        world.core.onCall = (method, params) =>
            method == 'terminal.send' && params['text'] == 'First'
            ? FakeHcCore.noReply
            : answer(method, params);
        await world.agents.sendToChat(paused.chatId, 'First');
        final resumed = await world.readyResumed(paused);
        await world.labelSession(
          resumed.id,
          sessionId: session,
          path: path,
          source: 'resume',
        );
        world.terminals.screens[resumed.id] = claudeScreen('');
        await until(() => world.typedInto(resumed.id).contains('First'));
        await untilHeld(builder, paused.chatId, [('First', HeldState.going)]);
        await world.close();
        world.core.onCall = answer;
        return (world, resumed, path);
      }

      /// Starts the server again on [before]'s core, its clock still, its
      /// settle held by [settle].
      Future<PauseWorld> again(PauseWorld before, TimerGate settle) {
        final clock = DateTime.now();
        return settle.run(
          () => PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            now: () => clock,
            settleAfter: settle.delay,
          ),
        );
      }

      group(
        'Given "First" left going into a resumed agent whose turn is done as the server stopped, and the same words typed into its terminal from outside the app meanwhile,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            late String path;
            (before, resumed, path) = await leftGoing('s-done');
            before.terminals.status(resumed.id, 'done');
            await appendLines(path, [
              claudePrompt('outside', 'First', DateTime.now().toUtc()),
            ]);
          });

          group('when the server starts again and the settle time passes,', () {
            late List<(String, HeldState)> held;

            setUpAll(() async {
              final settle = TimerGate(const Duration(hours: 1));
              await again(before, settle);
              await until(() => settle.pending);
              settle.fire();
              await untilHeld(builder, resumed.chatId, []);
              held = await heldOnDisk(builder, resumed.chatId);
            });

            test('then its transcript settles it: it goes from disk.', () {
              expect(held, isEmpty);
            });
          });
        },
      );

      group(
        'Given "First" left going into an idle resumed agent as the server stopped, and the same words typed into its terminal from outside the app meanwhile,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            late String path;
            (before, resumed, path) = await leftGoing('s-outside');
            await appendLines(path, [
              claudePrompt('outside', 'First', DateTime.now().toUtc()),
            ]);
          });

          group('when the server starts again and the settle time passes,', () {
            late List<(String, HeldState)> held;
            late List<String> typed;

            setUpAll(() async {
              final settle = TimerGate(const Duration(hours: 1));
              final after = await again(before, settle);
              await until(() => settle.pending);
              final calls = before.core.calls.length;
              settle.fire();
              await untilHeld(builder, resumed.chatId, []);
              await after.agents.gateway.get(resumed.id);
              typed = [
                for (final (method, params) in before.core.calls.skip(calls))
                  if (method == 'terminal.send') params['text']! as String,
              ];
              held = await heldOnDisk(builder, resumed.chatId);
            });

            test('then its transcript settles it: it goes from disk.', () {
              expect(held, isEmpty);
            });

            test('then it is not typed again.', () {
              expect(typed, isEmpty);
            });
          });
        },
      );

      group(
        'Given "First" left going into an idle resumed agent as the server stopped, its transcript not holding it,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            (before, resumed, _) = await leftGoing('s-lost');
          });

          group('when the server starts again,', () {
            late List<(String, HeldState)> held;

            setUpAll(() async {
              final settle = TimerGate(const Duration(hours: 1));
              final after = await again(before, settle);
              await until(() => settle.pending);
              await after.agents.gateway.get(resumed.id);
              held = await heldOnDisk(builder, resumed.chatId);
            });

            test('then it stays going until the settle time passes.', () {
              expect(held, [('First', HeldState.going)]);
            });
          });
        },
      );

      group(
        'Given "First" left going into an idle resumed agent as the server stopped, its transcript not holding it, and the server started again,',
        () {
          late PauseWorld before;
          late AgentView resumed;
          late TimerGate settle;
          late int calls;

          setUpAll(() async {
            (before, resumed, _) = await leftGoing('s-again');
            settle = TimerGate(const Duration(hours: 1));
            final after = await again(before, settle);
            await until(() => settle.pending);
            await after.agents.gateway.get(resumed.id);
            calls = before.core.calls.length;
          });

          group('when the settle time passes,', () {
            late List<String> typed;

            setUpAll(() async {
              settle.fire();
              await until(
                () => before.core.calls
                    .skip(calls)
                    .any((call) => call.$1 == 'terminal.send'),
              );
              await untilHeld(builder, resumed.chatId, [
                ('First', HeldState.typed),
              ]);
              typed = [
                for (final (method, params) in before.core.calls.skip(calls))
                  if (method == 'terminal.send') params['text']! as String,
              ];
            });

            test('then it waits again and is typed in once more.', () {
              expect(typed, ['First']);
            });
          });
        },
      );
      group(
        'Given "First" left going into an idle resumed agent as the server stopped, and the server started again, its settle pending,',
        () {
          late PauseWorld before;
          late PauseWorld after;
          late AgentView resumed;
          late int calls;

          setUpAll(() async {
            (before, resumed, _) = await leftGoing('s-ahead');
            final settle = TimerGate(const Duration(hours: 1));
            after = await again(before, settle);
            await until(() => settle.pending);
            calls = before.core.calls.length;
          });

          group('when you send it "Third",', () {
            late bool waits;
            late List<(String, HeldState)> held;
            late List<String> typed;

            setUpAll(() async {
              waits = await after.agents.sendToChat(resumed.chatId, 'Third');
              // After any move of it on disk, and any typing that follows.
              await heldOnDisk(builder, resumed.chatId);
              await pumpEventQueue();
              held = await heldOnDisk(builder, resumed.chatId);
              await after.agents.gateway.get(resumed.id);
              typed = [
                for (final (method, params) in before.core.calls.skip(calls))
                  if (method == 'terminal.send') params['text']! as String,
              ];
            });

            test('then it waits.', () {
              expect(waits, isTrue);
            });

            test('then it waits on disk behind "First".', () {
              expect(held, [
                ('First', HeldState.going),
                ('Third', HeldState.waiting),
              ]);
            });

            test('then nothing is typed while "First" may have gone in.', () {
              expect(typed, isEmpty);
            });
          });
        },
      );

      group(
        'Given "First" left going into an idle resumed agent as the server stopped, its transcript holding only an older "First", from before it was sent,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            (before, resumed, _) = await leftGoing(
              's-older',
              held: [
                claudePrompt(
                  'older',
                  'First',
                  DateTime.now().toUtc().subtract(const Duration(hours: 1)),
                ),
              ],
            );
          });

          group('when the server starts again and the settle time passes,', () {
            late List<String> typed;

            setUpAll(() async {
              final settle = TimerGate(const Duration(hours: 1));
              final after = await again(before, settle);
              await until(() => settle.pending);
              final calls = before.core.calls.length;
              settle.fire();
              await until(
                () => before.core.calls
                    .skip(calls)
                    .any((call) => call.$1 == 'terminal.send'),
              );
              await after.agents.gateway.get(resumed.id);
              typed = [
                for (final (method, params) in before.core.calls.skip(calls))
                  if (method == 'terminal.send') params['text']! as String,
              ];
            });

            test(
              'then the older line doesn\'t settle it: it is typed in once more.',
              () {
                expect(typed, ['First']);
              },
            );
          });
        },
      );

      group(
        'Given "First" left going into an idle resumed agent by a server before S674, which kept no place, and its transcript holding a "First" from an hour before,',
        () {
          var sessions = 0;
          late PauseWorld before;
          late AgentView resumed;
          late String path;

          setUp(() async {
            (before, resumed, path) = await leftGoing(
              's-no-place-${sessions++}',
              held: [
                claudePrompt(
                  'older',
                  'First',
                  DateTime.now().toUtc().subtract(const Duration(hours: 1)),
                ),
              ],
            );
            // As a server before S674 kept it, by its date alone.
            await HeldMessage.db.updateWhere(
              builder.build(),
              where: (t) => t.chatId.equals(resumed.chatId),
              columnValues: (t) => [t.sentAfter(null)],
            );
          });

          test(
            'when the server starts again and the settle time passes, '
            'then the older line doesn\'t settle it: it is typed in once more.',
            () async {
              final settle = TimerGate(const Duration(hours: 1));
              await again(before, settle);
              await until(() => settle.pending, what: 'its settle');
              final calls = before.core.calls.length;
              settle.fire();
              await until(
                () => before.core.calls
                    .skip(calls)
                    .any((call) => call.$1 == 'terminal.send'),
                what: '"First" typed again',
              );

              expect(
                [
                  for (final (method, params) in before.core.calls.skip(calls))
                    if (method == 'terminal.send') params['text']! as String,
                ],
                ['First'],
              );
            },
          );

          test(
            'when its own line was written while the server was down, and the server starts again and the settle time passes, '
            'then it goes from disk.',
            () async {
              await appendLines(path, [
                claudePrompt('its-own', 'First', DateTime.now().toUtc()),
              ]);
              final settle = TimerGate(const Duration(hours: 1));
              await again(before, settle);
              await until(() => settle.pending, what: 'its settle');
              settle.fire();
              await untilHeld(builder, resumed.chatId, []);

              expect(await heldOnDisk(builder, resumed.chatId), isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
