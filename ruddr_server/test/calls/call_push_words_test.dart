import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A call's push carries its words (S557): its chat and its kind over its
/// title, as the app's notification of it writes them (A386), so that an
/// iPhone shows them before Ruddr opens. Each kind's, as the calls push
/// it; the sender seals them (fcm_sender_test).
void main() {
  withServerpod('The words a call pushes', (sessionBuilder, _) {
    test(
      'Given an untitled chat in tide whose agent is working, '
      'when its agent opens a check and ends its turn, '
      'then the push reads New chat · Ready to check over the check.',
      () async {
        final world = await CallWorld.start(sessionBuilder);
        final caller = await world.decisions.coordinatorOf('tide');
        await world.chats.agents.rename(caller.chatId, null);
        await world.statusOf(caller.agent, 'working');

        await world.decisions.decisions.open(
          caller.token,
          topic: 'shell',
          kind: DecisionKind.check,
          waits: false,
          markdown: '# The tiles are ready to check',
        );
        await world.endTurnOf(caller.agent);
        await world.made();

        expect(world.pushedWords, [
          (
            heading: 'New chat · Ready to check',
            title: 'The tiles are ready to check',
          ),
        ]);
      },
    );

    test(
      'Given a working coordinator in "app", '
      'when the server opens its check "Log Claude in before Jan 5" in its chat, for a login that ends at 22:30 UTC that day, and its turn ends, '
      'then the push gives Jan 5, as its title says it, and that time (S846).',
      () async {
        // The server opens its checks in a chat its agents hold.
        final world = await CallWorld.start(sessionBuilder, typesNotes: true);
        final caller = await world.decisions.coordinatorOf('app');
        await world.statusOf(caller.agent, 'working');

        await world.decisions.decisions.openServerCheck(
          caller.chatId,
          topic: 'login',
          markdown: '# Log Claude in before Jan 5',
          waits: false,
          day: SaidDay(
            said: 'Jan 5',
            at: DateTime.utc(2027, 1, 5, 22, 30),
          ),
        );
        await world.endTurnOf(caller.agent);
        await world.made();

        expect(
          [
            for (final (i, words) in world.pushedWords.indexed)
              (
                words?.title,
                world.pushedDays[i]?.said,
                world.pushedDays[i]?.at.toUtc(),
              ),
          ],
          [
            (
              'Log Claude in before Jan 5',
              'Jan 5',
              DateTime.utc(2027, 1, 5, 22, 30),
            ),
          ],
        );
      },
    );

    group(
      'Given a working coordinator in "app" named "Search", and a coordinator in "sync" named "Sync",',
      () {
        late CallWorld world;
        late Teammate caller;
        late Teammate sync;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          sync = await world.decisions.coordinatorOf('sync');
          await world.statusOf(caller.agent, 'working');
          await world.chats.agents.rename(caller.chatId, 'Search');
          await world.chats.agents.rename(sync.chatId, 'Sync');
          await until(
            () =>
                world.chats.list.rowOf(caller.chatId)?.name == 'Search' &&
                world.chats.list.rowOf(sync.chatId)?.name == 'Sync',
            what: 'both chats named',
          );
        });

        test(
          "when its agent opens a decision it waits for, its question in Markdown naming Sync's chat by its number, and its turn ends, "
          'then its push\'s words are "Search · Decision" over the question\'s words, Sync\'s chat by its name (S557).',
          () async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Which `empty` state ships first, as chat ${sync.chatId} drew it?\n'
                  '## A. The list\'s',
            );
            await world.endTurnOf(caller.agent);
            await world.made();

            expect(world.pushedWords, [
              (
                heading: 'Search · Decision',
                title: 'Which empty state ships first, as @Sync drew it?',
              ),
            ]);
          },
        );

        test(
          "when its agent opens a check it doesn't wait for, and its turn ends, "
          'then its push\'s words are "Search · Ready to check" over the check (S557).',
          () async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.check,
              waits: false,
              markdown: '# The list is ready to check in the live app',
            );
            await world.endTurnOf(caller.agent);
            await world.made();

            expect(world.pushedWords, [
              (
                heading: 'Search · Ready to check',
                title: 'The list is ready to check in the live app',
              ),
            ]);
          },
        );

        test(
          'when its agent opens a decision it waits for, whose question runs past 200 characters with an emoji, 🚢, as its 199th, and its turn ends, '
          'then its push\'s title keeps the emoji whole before its ellipsis (S557).',
          () async {
            final before = 'Which option ships? '.padRight(198, 'x');
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# $before🚢 at the end\n## A. The list',
            );
            await world.endTurnOf(caller.agent);
            await world.made();

            expect(world.pushedWords, [
              (heading: 'Search · Decision', title: '$before🚢…'),
            ]);
          },
        );

        group(
          'and its agent opened a decision it waits for, "Where does the window go?", its turn ended, '
          'and you noted "Why not below?" on it, its agent working again,',
          () {
            late String noteId;

            setUp(() async {
              await world.decisions.decisions.open(
                caller.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# Where does the window go?\n## A. Beside the chat',
              );
              final decisionId = (await world.decisions.rowsOf(
                caller,
              )).single.id!;
              await world.endTurnOf(caller.agent);
              await world.made();
              noteId = (await world.decisions.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'Why not below?',
              )).id!;
              await world.statusOf(caller.agent, 'working');
            });

            test(
              'when its agent replies to your note, '
              'then the reply\'s push\'s words are "Search · Reply" over the decision\'s question (S557).',
              () async {
                final pushed = world.pushedWords.length;
                await world.decisions.decisions.reply(
                  caller.token,
                  'shell/p1',
                  noteId,
                  'Below hides the input.',
                );
                await world.made();

                expect(world.pushedWords.sublist(pushed), [
                  (
                    heading: 'Search · Reply',
                    title: 'Where does the window go?',
                  ),
                ]);
              },
            );
          },
        );
      },
    );

    group('Given a working chat named "Search", with its transcript,', () {
      late CallWorld world;
      late AgentView agent;
      late File transcript;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        transcript = await world.transcriptOf(agent);
        await world.chats.agents.rename(agent.chatId, 'Search');
        await until(
          () => world.chats.list.rowOf(agent.chatId)?.name == 'Search',
          what: 'the chat named',
        );
      });

      test(
        'when its agent asks to run "git push origin main", '
        'then its push\'s words are "Search · Allow?" over the command as written (S557).',
        () async {
          await world.ask(agent, 'git push origin main');
          await world.made();

          expect(world.pushedWords, [
            (heading: 'Search · Allow?', title: 'git push origin main'),
          ]);
        },
      );

      test(
        'when its agent reports the error "API Error: 500", '
        'then its push\'s words are "Search · Stopped" over why, "An error: API Error: 500" (S557, S834).',
        () async {
          await world.statusOf(agent, 'error', msg: 'API Error: 500');
          await world.made();

          expect(world.pushedWords, [
            (heading: 'Search · Stopped', title: 'An error: API Error: 500'),
          ]);
        },
      );

      test(
        'when the turn of your prompt "Fix the parser" ends on its reply "Fixed **the** parser.", '
        'then its push\'s words are "Search · Finished" over the reply\'s words (S557).',
        () async {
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
              'Fixed **the** parser.',
              at.add(const Duration(seconds: 2)),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', end),
          ], end: end);
          await world.made();

          expect(world.pushedWords, [
            (heading: 'Search · Finished', title: 'Fixed the parser.'),
          ]);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
