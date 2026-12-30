import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/cut_reads.dart';
import 'support/call_world.dart';

/// What a call says it's about (S834): an answer in a side thread, its
/// thread's own words, and which thread, which its tap opens; and a stop,
/// always why.
void main() {
  withServerpod('What a call says it is about', (sessionBuilder, _) {
    group(
      'Given a chat whose agent last said "They do, under Fixed.", and a side thread "Docs" of yours in it,',
      () {
        late CallWorld world;
        late AgentView agent;
        late int thread;
        late DateTime at;

        DateTime after(int seconds) => at.add(Duration(seconds: seconds));

        setUp(() async {
          world = await CallWorld.start(sessionBuilder, threads: true)
            // A phone gets each push, so a start sends none of them again.
            ..reaches = const [3];
          agent = await world.launch(status: 'idle');
          at = DateTime.now().toUtc();
          await world.write(agent, await world.transcriptOf(agent), [
            claudePrompt('p1', 'Shall the notes list the fixes?', after(1)),
            claudeReply('r1', 'They do, under Fixed.', after(2), tokens: 9),
            claudeTurnEnd('e1', after(3)),
          ], end: after(3));
          await world.made();
          world.forgetPushes();
          thread = (await world.threads.begin(
            agent.chatId,
            'And the docs?',
            topic: 'Docs',
          )).id!;
        });

        group('when it answers "The docs have them too." in the thread,', () {
          setUp(() async {
            await world.write(agent, await world.transcriptOf(agent), [
              claudePrompt(
                'p2',
                '[thread t1 · Docs] And the docs?',
                after(6),
              ),
              claudeReply('r2', 'The docs have them too.', after(7), tokens: 9),
              claudeTurnEnd('e2', after(8)),
            ], end: after(8));
            await world.made();
          });

          test("then its push says the thread's answer.", () {
            expect(
              [for (final words in world.pushedWords) words?.title],
              ['The docs have them too.'],
            );
          });

          test('then its push names the thread.', () {
            expect([for (final push in world.pushes) push.threadId], [thread]);
          });
        });

        test(
          'when it answers "The docs have them too." in the thread as the server is asked to end, and the server starts again, '
          "then one push goes, and says the thread's answer (S983).",
          () async {
            final transcript = await world.transcriptOf(agent);
            await world.write(agent, transcript, [
              claudePrompt(
                'p2',
                '[thread t1 · Docs] And the docs?',
                after(6),
              ),
              claudeReply(
                'r2',
                'The docs have them too.',
                after(7),
                tokens: 9,
              ),
              claudeTurnEnd('e2', after(8)),
            ], end: after(8));
            // Its turn's end is read, and the thread's own words aren't yet.
            await withReadsCut(() async {
              await world.made();
              await world.stop();
            });
            await world.restart();
            await world.made();

            expect(
              [for (final words in world.pushedWords) words?.title],
              ['The docs have them too.'],
            );
          },
        );

        group(
          'when it answers "Yes, by date." to a message of yours in the chat itself,',
          () {
            setUp(() async {
              await world.write(agent, await world.transcriptOf(agent), [
                claudePrompt('p2', 'Are they in order?', after(6)),
                claudeReply('r2', 'Yes, by date.', after(7), tokens: 9),
                claudeTurnEnd('e2', after(8)),
              ], end: after(8));
              await world.made();
            });

            test('then its push says that answer.', () {
              expect(
                [for (final words in world.pushedWords) words?.title],
                ['Yes, by date.'],
              );
            });

            test('then its push names no thread.', () {
              expect(
                [for (final push in world.pushes) push.threadId],
                [null],
              );
            });
          },
        );

        test(
          'when it answers in the thread, then a message of yours in the chat starts another turn, which it answers "Yes, by date.", '
          "then the second push names no thread, and says the chat's answer.",
          () async {
            final transcript = await world.transcriptOf(agent);
            await world.write(agent, transcript, [
              claudePrompt(
                'p2',
                '[thread t1 · Docs] And the docs?',
                after(6),
              ),
              claudeReply('r2', 'The docs have them too.', after(7), tokens: 9),
              claudeTurnEnd('e2', after(8)),
            ], end: after(8));
            await world.made();
            world.forgetPushes();
            await world.write(agent, transcript, [
              claudePrompt('p3', 'Are they in order?', after(9)),
              claudeReply('r3', 'Yes, by date.', after(10), tokens: 9),
              claudeTurnEnd('e3', after(11)),
            ], end: after(11));
            await world.made();

            expect(
              (
                world.pushes.single.threadId,
                world.pushedWords.single?.title,
              ),
              (null, 'Yes, by date.'),
            );
          },
        );
      },
    );

    group('Given a working chat,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      test(
        'when its program exits by itself with code 1, '
        'then its push says "Its program exited".',
        () async {
          await world.exit(agent, 1);
          await world.made();

          expect(world.pushedWords.single?.title, 'Its program exited');
        },
      );

      test(
        'when its agent reports an error with no words of its own, '
        'then its push says "An error".',
        () async {
          await world.statusOf(agent, 'error');
          await world.made();

          expect(world.pushedWords.single?.title, 'An error');
        },
      );

      test(
        'when Claude blocks on a question of its own, '
        'then its push says "Blocked on a question".',
        () async {
          await world.statusOf(agent, 'blocked', kind: 'question');
          await world.made();

          expect(world.pushedWords.single?.title, 'Blocked on a question');
        },
      );

      test(
        'when Ruddr gives up on a lost connection of its after 14 hours, the computer asleep for 8 of them, '
        'then its push says "Lost connection for 6 hours" (S866).',
        () async {
          final now = DateTime.now().toUtc();
          await world.chats.agents.turnFailed(
            agent.chatId,
            Interruption(
              cause: InterruptionCause.connection,
              since: now.subtract(const Duration(hours: 14)),
              asleepMs: const Duration(hours: 8).inMilliseconds,
              lastAt: now,
              attempt: 9,
              waitsForYouSince: now,
            ),
          );
          await until(
            () =>
                world.chats.list
                    .rowOf(agent.chatId)
                    ?.interruption
                    ?.waitsForYouSince !=
                null,
            what: 'its row waiting for you',
          );
          await world.made();

          expect(
            world.pushedWords.single?.title,
            'Lost connection for 6 hours',
          );
        },
      );

      test(
        'when Ruddr gives up on a lost connection of its after 6 hours, '
        'then its push says "Lost connection for 6 hours".',
        () async {
          final now = DateTime.now().toUtc();
          await world.chats.agents.turnFailed(
            agent.chatId,
            Interruption(
              cause: InterruptionCause.connection,
              since: now.subtract(const Duration(hours: 6)),
              lastAt: now,
              attempt: 9,
              waitsForYouSince: now,
            ),
          );
          await until(
            () =>
                world.chats.list
                    .rowOf(agent.chatId)
                    ?.interruption
                    ?.waitsForYouSince !=
                null,
            what: 'its row waiting for you',
          );
          await world.made();

          expect(
            world.pushedWords.single?.title,
            'Lost connection for 6 hours',
          );
        },
      );
    });

    group('Given a chat whose login its API refused 6 hours ago,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      test(
        'when Ruddr gives up on it, '
        "then its push says so as its card does, the login's refusal and how long it tried.",
        () async {
          final now = DateTime.now().toUtc();
          await world.chats.agents.turnFailed(
            agent.chatId,
            Interruption(
              cause: InterruptionCause.login,
              since: now.subtract(const Duration(hours: 6)),
              lastAt: now,
              attempt: 9,
              waitsForYouSince: now,
            ),
          );
          await until(
            () =>
                world.chats.list
                    .rowOf(agent.chatId)
                    ?.interruption
                    ?.waitsForYouSince !=
                null,
            what: 'its row waiting for you',
          );
          await world.made();

          expect(
            world.pushedWords.single?.title,
            'Claude needs you to sign in again · no success in 6 hours',
          );
        },
      );
    });

    group(
      'Given a chat just launched, its program given 1 second to say something,',
      () {
        late CallWorld world;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            startLimit: const Duration(seconds: 1),
          );
        });

        test(
          'when it says nothing by then, '
          'then its push says "No status 1 s after its launch".',
          () async {
            final agent = await world.chats.launch();
            await until(
              () =>
                  world.chats.list.rowOf(agent.chatId)?.stopped ==
                  AgentStop.noStatus,
              what: 'its row saying it told nothing',
            );
            await world.made();

            expect(
              world.pushedWords.single?.title,
              'No status 1 s after its launch',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
