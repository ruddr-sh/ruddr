import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Transcript confirmation across a restart',
    (builder, _) {
      group(
        'Given two typed messages with the same text and only the first recorded before a restart,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final (paused, path) = await before.pausedChat('review-equal');
            await before.agents.sendToChat(paused.chatId, 'Same');
            await before.agents.sendToChat(paused.chatId, 'Same');
            resumed = await before.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
              ('Same', HeldState.typed),
            ]);
            await before.labelSession(
              resumed.id,
              sessionId: 'review-equal',
              path: path,
              source: 'resume',
            );
            await before.untilTailReads(paused.chatId, path);
            await appendLines(path, [
              claudePrompt('only-first', 'Same', DateTime.now().toUtc()),
            ]);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
            ]);
            await before.close();
          });

          group(
            'when the new server settles what remains against that same transcript,',
            () {
              late List<(String, HeldState)> held;

              setUpAll(() async {
                final gate = TimerGate(const Duration(hours: 1));
                final clock = DateTime.now();
                final after = await gate.run(
                  () => PauseWorld.start(
                    builder,
                    core: before.core,
                    terminals: before.terminals,
                    now: () => clock,
                    settleAfter: gate.delay,
                  ),
                );
                await until(() => gate.pending);
                final read = after.agents.readSince!;
                final readDone = Completer<void>();
                after.agents.readSince = (chatId, {required after}) async {
                  final told = await read(chatId, after: after);
                  if (chatId == resumed.chatId && !readDone.isCompleted) {
                    readDone.complete();
                  }
                  return told;
                };
                gate.fire();
                await untilDone(
                  readDone.future,
                  'the new server\'s read of the transcript',
                );
                await pumpEventQueue();
                await after.agents.gateway.get(resumed.id);
                held = await heldOnDisk(builder, resumed.chatId);
              });

              test(
                'then the second message remains unconfirmed instead of reusing the first line.',
                () {
                  expect(held, [('Same', HeldState.typed)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a held message whose answer was lost and whose transcript line is older than the newest page,',
        () {
          late PauseWorld before;
          late AgentView resumed;
          late int callsBefore;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final (paused, path) = await before.pausedChat('review-old-page');
            final answer = before.core.onCall;
            before.core.onCall = (method, params) => method == 'terminal.send'
                ? FakeHcCore.noReply
                : answer(method, params);
            await before.agents.sendToChat(paused.chatId, 'First');
            resumed = await before.readyResumed(paused);
            await before.labelSession(
              resumed.id,
              sessionId: 'review-old-page',
              path: path,
              source: 'resume',
            );
            await until(() => before.typedInto(resumed.id).isNotEmpty);
            await before.close();
            before.core.onCall = answer;
            final at = DateTime.now().toUtc();
            // Synthetic long replies put the user line beyond the 1 MiB page window.
            await appendLines(path, [
              claudePrompt('first-recorded', 'First', at),
              for (var i = 0; i < 100; i++)
                claudeReply(
                  'long-reply-$i',
                  'Synthetic explanation. ' * 1000,
                  at.add(Duration(seconds: i + 1)),
                  tokens: 40000,
                ),
            ]);
            callsBefore = before.core.calls.length;
          });

          group('when the restarted server settles the lost answer,', () {
            late List<String> sent;
            late List<(String, HeldState)> held;
            late bool messageWasOnFirstPage;

            setUpAll(() async {
              final gate = TimerGate(const Duration(hours: 1));
              final clock = DateTime.now();
              final after = await gate.run(
                () => PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  now: () => clock,
                  settleAfter: gate.delay,
                ),
              );
              messageWasOnFirstPage =
                  (await after.transcripts.page(resumed.chatId)).items.any(
                    (item) =>
                        item.kind == ChatItemKind.userText &&
                        item.text == 'First',
                  );
              await until(() => gate.pending);
              gate.fire();
              try {
                await until(
                  () => before.core.calls
                      .skip(callsBefore)
                      .any((call) => call.$1 == 'terminal.send'),
                  within: absentFor,
                );
              } on TimeoutException {
                // A transcript-confirmed message is never sent again.
              }
              await pumpEventQueue();
              sent = [
                for (final (method, params) in before.core.calls.skip(
                  callsBefore,
                ))
                  if (method == 'terminal.send') params['text']! as String,
              ];
              held = await heldOnDisk(builder, resumed.chatId);
            });

            test('then the confirmation is found beyond the first page.', () {
              expect(messageWasOnFirstPage, isFalse);
              expect(held, isEmpty);
            });

            test('then the message is not typed a second time.', () {
              expect(sent, isEmpty);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
