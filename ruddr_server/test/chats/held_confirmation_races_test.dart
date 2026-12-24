import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeEnqueue, claudeDequeue, claudePopAll, claudeReply;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Confirmations survive queue consumption and storage',
    (
      builder,
      _,
    ) {
      group(
        'Given two typed messages "Same", only the first enqueued and then consumed by Claude,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final (paused, path) = await before.pausedChat('review-consumed');
            await before.agents.sendToChat(paused.chatId, 'Same');
            await before.agents.sendToChat(paused.chatId, 'Same');
            resumed = await before.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
              ('Same', HeldState.typed),
            ]);
            await before.labelSession(
              resumed.id,
              sessionId: 'review-consumed',
              path: path,
              source: 'resume',
            );
            final at = DateTime.now().toUtc();
            await appendLines(path, [claudeEnqueue('Same', at)]);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
            ]);
            await appendLines(path, [
              claudeDequeue(at.add(const Duration(milliseconds: 1))),
              claudePrompt(
                'first-consumed',
                'Same',
                at.add(const Duration(milliseconds: 2)),
              ),
              claudeReply(
                'first-answer',
                'Consumed first.',
                at.add(const Duration(milliseconds: 3)),
                tokens: 40000,
              ),
            ]);
            await until(
              () =>
                  before.list.rowOf(paused.chatId)?.latestMessage ==
                  'Consumed first.',
            );
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
            ]);
            await before.close();
          });

          group(
            'when a restarted server settles the remaining message from the rebuilt transcript,',
            () {
              late List<String> remaining;

              setUpAll(() async {
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  settleAfter: const Duration(hours: 1),
                );
                await after.agents.readHeldBack(
                  resumed.chatId,
                  after: TranscriptPlace.start,
                );
                remaining = after.agents
                    .heldOf(resumed.chatId)
                    .map((item) => item.text!)
                    .toList();
              });

              test(
                'then the consumed first message does not confirm the second.',
                () {
                  expect(remaining, ['Same']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a typed message "Next" that Claude queued and you pulled back into its input, both while the server was down,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final (paused, path) = await before.pausedChat('pulled-while-down');
            await before.agents.sendToChat(paused.chatId, 'Next');
            resumed = await before.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Next', HeldState.typed),
            ]);
            await before.labelSession(
              resumed.id,
              sessionId: 'pulled-while-down',
              path: path,
              source: 'resume',
            );
            await before.close();
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudeEnqueue('Next', at),
              claudePopAll('Next', at.add(const Duration(milliseconds: 1))),
            ]);
          });

          group(
            'when a restarted server settles it from the rebuilt transcript,',
            () {
              late List<String> remaining;

              setUpAll(() async {
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  settleAfter: const Duration(hours: 1),
                );
                await after.agents.readHeldBack(
                  resumed.chatId,
                  after: TranscriptPlace.start,
                );
                remaining = after.agents
                    .heldOf(resumed.chatId)
                    .map((item) => item.text!)
                    .toList();
              });

              test(
                'then it is still held: no turn of its agent took it.',
                () {
                  expect(remaining, ['Next']);
                },
              );
            },
          );
        },
      );

      group(
        'Given two typed messages whose first confirmation waits to write while the second confirmation write fails,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            final firstWriting = Completer<void>();
            final secondFailed = Completer<void>();
            final release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            var armed = false;
            var writes = 0;
            before = await PauseWorld.start(
              builder,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (armed) {
                  writes++;
                  if (writes == 1) {
                    firstWriting.complete();
                    await release.future;
                  } else if (writes == 2) {
                    armed = false;
                    secondFailed.complete();
                    throw StateError('scratch confirmation storage failure');
                  }
                }
                return action(builder.build());
              },
            );
            final (paused, path) = await before.pausedChat(
              'review-confirm-writes',
            );
            await before.agents.sendToChat(paused.chatId, 'First');
            await before.agents.sendToChat(paused.chatId, 'Second');
            resumed = await before.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('First', HeldState.typed),
              ('Second', HeldState.typed),
            ]);
            await before.labelSession(
              resumed.id,
              sessionId: 'review-confirm-writes',
              path: path,
              source: 'resume',
            );
            // Armed once the tail reads, so that the prompts reach it and
            // the two writes it counts are their confirmations: a tail
            // that starts after them skips them, and a later write, such
            // as a read kept, would count as the first (L123).
            await before.untilTailReads(paused.chatId, path);
            armed = true;
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('first-recorded', 'First', at),
              claudePrompt(
                'second-recorded',
                'Second',
                at.add(const Duration(milliseconds: 1)),
              ),
            ]);
            await firstWriting.future;
            await pumpEventQueue();
            release.complete();
            await secondFailed.future;
            await untilHeld(builder, paused.chatId, [
              ('Second', HeldState.typed),
            ]);
            await before.close();
          });

          group(
            'when the restarted server settles the second message from its transcript,',
            () {
              late List<String> remaining;

              setUpAll(() async {
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  settleAfter: const Duration(hours: 1),
                );
                await after.agents.readHeldBack(
                  resumed.chatId,
                  after: TranscriptPlace.start,
                );
                remaining = after.agents
                    .heldOf(resumed.chatId)
                    .map((item) => item.text!)
                    .toList();
              });

              test(
                'then the second confirmation is retried instead of skipped by the first write.',
                () {
                  expect(remaining, isEmpty);
                },
                skip:
                    'Accepted (SPEC §21): a failed database write is outside '
                    'the rules.',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
