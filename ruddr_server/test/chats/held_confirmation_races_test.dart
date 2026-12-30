import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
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

      /// A server that stopped once it typed [words] into the agent that came
      /// back for its paused chat on [session]: sent by [caller], or by the app
      /// under that session's name. Returns it, that agent and its transcript's
      /// path (mechanics only).
      Future<(PauseWorld, AgentView, String)> stoppedOnceTyped(
        String session,
        String words, {
        String? caller,
      }) async {
        final before = await PauseWorld.start(builder);
        final (paused, path) = await before.pausedChat(session);
        await before.agents.sendToChat(
          paused.chatId,
          words,
          caller: caller,
          sendId: caller == null ? session : null,
        );
        final resumed = await before.readyResumed(paused);
        await untilHeld(builder, paused.chatId, [(words, HeldState.typed)]);
        await before.labelSession(
          resumed.id,
          sessionId: session,
          path: path,
          source: 'resume',
        );
        await before.close();
        return (before, resumed, path);
      }

      group(
        'Given a typed message "Next" that Claude queued and you pulled back into its input, both while the server was down,',
        () {
          late PauseWorld before;
          late AgentView resumed;

          setUpAll(() async {
            final String path;
            (before, resumed, path) = await stoppedOnceTyped(
              'pulled-while-down',
              'Next',
            );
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
        'Given a typed message "Next" that Claude queued and you pulled back into its box, where it stands, both while the server was down,',
        () {
          late PauseWorld before;
          late AgentView resumed;
          late String path;

          // The tests share the database: each has a session of its own.
          var sessions = 0;

          setUp(() async {
            (before, resumed, path) = await stoppedOnceTyped(
              'pulled-in-box-${++sessions}',
              'Next',
            );
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudeEnqueue('Next', at),
              claudePopAll('Next', at.add(const Duration(milliseconds: 1))),
            ]);
            before.terminals.screens[resumed.id] = claudeScreen('Next');
          });

          test(
            'when the server starts again, and looks for what it typed and saw no line of, '
            'then it is Not sent.',
            () async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                settleAfter: const Duration(milliseconds: 50),
              );
              final sends = after.agents.sendOnce;
              final sendId = 'pulled-in-box-$sessions';
              // Kept on its way until that look tells what became of it.
              await until(
                () async =>
                    (await sends.fateOf(sendId)).kind != SendFateKind.saved,
                what: 'what that look tells the app',
              );
              final fate = await sends.fateOf(sendId);

              expect(fate.kind, SendFateKind.none);
            },
          );

          test(
            'when the server starts again, and you press Enter on it there, '
            'then it is held no more, by its own line.',
            () async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                settleAfter: const Duration(hours: 1),
              );
              await after.untilTailReads(resumed.chatId, path);
              await after.agents.readHeldBack(
                resumed.chatId,
                after: TranscriptPlace.start,
              );
              await appendLines(path, [
                claudePrompt('next', 'Next', DateTime.now().toUtc()),
              ]);
              await after.agents.until(
                resumed.chatId,
                (record) => record.liveAsks.every((ask) => ask.takenAt != null),
                timeout: hangAfter,
              );

              expect(after.agents.heldOf(resumed.chatId), isEmpty);
            },
          );
        },
      );

      test(
        'Given another agent\'s typed "Merge it." that Claude queued, and that you pulled back into its box and cleared there, all while the server was down, '
        'when the server starts again, and looks for what it typed and saw no line of, '
        'then it goes in again.',
        () async {
          final (before, resumed, path) = await stoppedOnceTyped(
            'pulled-mail-cleared',
            'Merge it.',
            caller: 't7',
          );
          const mail = '<hc from="t7">Merge it.</hc>';
          final at = DateTime.now().toUtc();
          await appendLines(path, [
            claudeEnqueue(mail, at),
            claudePopAll(mail, at.add(const Duration(milliseconds: 1))),
          ]);
          before.terminals.screens[resumed.id] = claudeScreen('');
          final typedBefore = before.typedInto(resumed.id).length;
          final after = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            settleAfter: const Duration(milliseconds: 50),
          );
          await until(
            () => after.typedInto(resumed.id).length > typedBefore,
            what: 'what goes in next',
          );

          expect(
            after.typedInto(resumed.id).skip(typedBefore).join(),
            contains('Merge it.'),
          );
        },
      );

      group(
        'Given another agent\'s "Merge it.", held for a paused chat and typed as its agent came back,',
        () {
          late PauseWorld world;
          late AgentView resumed;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final AgentView paused;
            (paused, path) = await world.pausedChat('mail-queued');
            await world.agents.sendToChat(
              paused.chatId,
              'Merge it.',
              caller: 't7',
            );
            resumed = await world.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Merge it.', HeldState.typed),
            ]);
            await world.labelSession(
              resumed.id,
              sessionId: 'mail-queued',
              path: path,
              source: 'resume',
            );
            await world.untilTailReads(paused.chatId, path);
          });

          test(
            'when Claude queues it, '
            'then it is held still, as another agent\'s message goes with its own line (S752).',
            () async {
              await appendLines(path, [
                claudeEnqueue(
                  '<hc from="t7">Merge it.</hc>',
                  DateTime.now().toUtc(),
                ),
              ]);
              final queued = await world.agents.until(
                resumed.chatId,
                (record) => record.liveAsks.any((ask) => ask.queuedAt != null),
                timeout: hangAfter,
              );

              expect(
                (
                  queued != null,
                  world.agents
                      .heldOf(resumed.chatId)
                      .map((it) => it.text)
                      .join(),
                ),
                (true, 'Merge it.'),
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
            await untilDone(
              firstWriting.future,
              'the first confirmation\'s write begun',
            );
            await pumpEventQueue();
            release.complete();
            await untilDone(
              secondFailed.future,
              'the second confirmation\'s write to fail',
            );
            await before.agents.until(
              paused.chatId,
              (record) => record.liveAsks.every((ask) => ask.takenAt != null),
              timeout: hangAfter,
            );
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
                'then the second is held no more: its record\'s proof took it along (S857).',
                () {
                  expect(remaining, isEmpty);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
