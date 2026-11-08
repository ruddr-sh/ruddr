import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Held messages behind ignored transcript lines',
    (builder, _) {
      group(
        'Given a first message recorded before a restart with its send answer lost and more than 8 MiB of progress after it,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final answer = before.core.onCall;
            before.core.onCall = (method, params) => method == 'terminal.send'
                ? FakeHcCore.noReply
                : answer(method, params);
            resumed = await before.launch(task: 'First');
            final path = '${(await scratchFolder()).path}/empty-page.jsonl';
            await writeLines(path, []);
            await before.labelSession(
              resumed.id,
              sessionId: 'review-empty-page',
              path: path,
            );
            await before.status(resumed.id, 'idle');
            await until(() => before.typedInto(resumed.id).isNotEmpty);
            await before.close();
            before.core.onCall = answer;
            final at = DateTime.now().toUtc();
            // Made-up progress entries, ignored by the adapter. Their whole
            // lines exceed the pager's 8 MiB scan budget, leaving a cursor.
            await appendLines(path, [
              claudePrompt('recorded-before-restart', 'First', at),
              for (var i = 0; i < 80; i++)
                jsonEncode({
                  'type': 'progress',
                  'uuid': 'synthetic-progress-$i',
                  'timestamp': at.toIso8601String(),
                  'data': {'text': 'Synthetic progress. ' * 8000},
                }),
            ]);
          });

          group('when the new server settles the lost answer at idle,', () {
            late ChatPage newest;
            late List<String> sent;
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
              newest = await after.transcripts.page(resumed.chatId);
              await until(() => gate.pending);
              gate.fire();
              await until(
                () =>
                    after.agents.heldOf(resumed.chatId).isEmpty ||
                    before.typedInto(resumed.id).length > 1,
              );
              await pumpEventQueue();
              sent = before.typedInto(resumed.id);
              held = await _settledHeld(builder, resumed.chatId);
            });

            test('then it finds the confirmation beyond the empty page.', () {
              expect(newest.items, isEmpty);
              expect(newest.before, isNotNull);
              expect(held, isEmpty);
            });

            test('then the message has been typed only once.', () {
              expect(sent, ['First']);
            });
          });
        },
      );

      group(
        'Given a resumed chat with a recorded held message whose answer was lost and more than 8 MiB of progress after it,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final (paused, path) = await before.pausedChat('review-pause-page');
            final answer = before.core.onCall;
            before.core.onCall = (method, params) => method == 'terminal.send'
                ? FakeHcCore.noReply
                : answer(method, params);
            await before.agents.sendToChat(paused.chatId, 'First');
            resumed = await before.readyResumed(paused);
            await before.labelSession(
              resumed.id,
              sessionId: 'review-pause-page',
              path: path,
              source: 'resume',
            );
            await until(() => before.typedInto(resumed.id).isNotEmpty);
            await before.close();
            before.core.onCall = answer;
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('recorded-after-resume', 'First', at),
              for (var i = 0; i < 80; i++)
                jsonEncode({
                  'type': 'progress',
                  'uuid': 'synthetic-resume-progress-$i',
                  'timestamp': at.toIso8601String(),
                  'data': {'text': 'Synthetic progress. ' * 8000},
                }),
            ]);
          });

          group('when the new server settles the lost answer at idle,', () {
            late ChatPage newest;
            late List<String> sent;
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
              newest = await after.transcripts.page(resumed.chatId);
              await until(() => gate.pending);
              gate.fire();
              await until(
                () =>
                    after.agents.heldOf(resumed.chatId).isEmpty ||
                    before.typedInto(resumed.id).length > 1,
              );
              await pumpEventQueue();
              sent = before.typedInto(resumed.id);
              held = await _settledHeld(builder, resumed.chatId);
            });

            test('then it reads beyond the older pause and resume lines.', () {
              expect(newest.items.map((item) => item.kind), [
                ChatItemKind.paused,
                ChatItemKind.resumed,
              ]);
              expect(newest.before, isNotNull);
              expect(held, isEmpty);
            });

            test('then the message has been typed only once after Resume.', () {
              expect(sent, ['First']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Waits for the confirmation's delete or the duplicate's successful send
/// to finish writing. Neither observation presumes which outcome occurred.
Future<List<(String, HeldState)>> _settledHeld(
  TestSessionBuilder builder,
  int chatId,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (true) {
    final held = await heldOnDisk(builder, chatId);
    if (!held.any((message) => message.$2 == HeldState.going)) return held;
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('the held message never settled');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
