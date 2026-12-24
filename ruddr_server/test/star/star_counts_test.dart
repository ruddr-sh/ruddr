import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/star/star_asks.dart';
import 'package:ruddr_server/src/team/member_answers.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:test/test.dart';

import '../calls/support/call_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/star_world.dart';

/// Which messages and answers are yours, of the ten Ruddr asks you for a
/// star after (S642; stars.md, *The app asks once*; stars/p1 A): what you
/// send in a chat or a thread, a chat's first message, and your answers to
/// a decision, a check and an Allow?; never what an agent sends another,
/// nor what a coordinator answers for its member. Each goes as the tenth,
/// on your second day, through the server's own services, with no login in
/// gh, so that it asks as soon as it counts.
void main() {
  withServerpod('Your messages and answers', (sessionBuilder, endpoints) {
    group(
      'Given nine messages of yours went, on your second day, and a coordinator with its working member "implementer",',
      () {
        late StarWorld star;
        late CallWorld world;
        late ApprovalService approvals;
        late Teammate coordinator;
        late Teammate member;

        setUp(() async {
          star = await StarWorld.make(
            sessionBuilder,
            firstStart: DateTime(2026, 12, 23, 9),
            now: DateTime(2026, 12, 24, 9),
            login: null,
          );
          await star.serverStarts();
          await star.youSend(9);
          world = await CallWorld.start(
            sessionBuilder,
            calling: false,
            roles: await teamRoles(),
          );
          approvals = RuddrServices.approvals = ApprovalService(
            agents: world.chats.agents,
            ackWait: const Duration(milliseconds: 50),
          )..start();
          addTearDown(() async {
            RuddrServices.approvals = null;
            await approvals.close();
          });
          coordinator = await coordinatorIn(world.chats);
          member = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
          await readyIn(world.chats, member);
          await star.serverStarts(
            yours: StarAsks.yoursOf(
              agents: world.chats.agents,
              decisions: world.decisions.decisions,
              approvals: approvals,
            ),
          );
        });

        /// A decision or a check of the coordinator's, open.
        Future<Decision> opened(DecisionKind kind, String markdown) async {
          await world.decisions.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: kind,
            waits: true,
            markdown: markdown,
          );
          return (await world.decisions.rowsOf(coordinator)).single;
        }

        test(
          'when you send the coordinator a message, '
          'then it\'s the tenth: it asks.',
          () async {
            await world.chats.agents.sendToChat(coordinator.chatId, 'Go on');
            await star.star.settled;

            expect(star.seen.last.asks, isTrue);
          },
        );

        test(
          'when you start a thread in its chat, '
          'then it\'s the tenth: it asks.',
          () async {
            final threads = ThreadService(
              directory: world.decisions.directory,
              withSession: world.chats.withSession,
              agents: world.chats.agents,
              transcripts: world.chats.transcripts,
              team: world.chats.team,
              list: world.chats.list,
            );
            addTearDown(threads.close);
            await threads.start();
            await threads.begin(coordinator.chatId, 'And the docs?');
            await star.star.settled;

            expect(star.seen.last.asks, isTrue);
          },
        );

        test(
          'when you start a chat with "Fix the parser" as its first message, '
          'then it\'s the tenth: it asks.',
          () async {
            await world.chats.launch(task: 'Fix the parser');
            await star.star.settled;

            expect(star.seen.last.asks, isTrue);
          },
        );

        test(
          'when you start a chat with no message, '
          'then none of yours went: it doesn\'t ask.',
          () async {
            await world.chats.launch();
            await star.star.settled;

            expect(star.seen.last.asks, isFalse);
          },
        );

        test(
          'when you answer its decision, '
          'then it\'s the tenth: it asks.',
          () async {
            final decision = await opened(
              DecisionKind.one,
              '# Where does the window go?\n## A. Beside the chat',
            );
            await world.decisions.decisions.answer(
              decision.id!,
              version: 1,
              options: ['A'],
              note: null,
            );
            await star.star.settled;

            expect(star.seen.last.asks, isTrue);
          },
        );

        test(
          'when you answer its check Done, '
          'then it\'s the tenth: it asks.',
          () async {
            final check = await opened(
              DecisionKind.check,
              '# Look at the window',
            );
            await world.decisions.decisions.answer(
              check.id!,
              version: 1,
              options: const [],
              note: null,
            );
            await star.star.settled;

            expect(star.seen.last.asks, isTrue);
          },
        );

        test(
          'when you allow its Allow? for "git push origin main", '
          'then it\'s the tenth: it asks.',
          () async {
            final id = await world.ask(
              coordinator.agent,
              'git push origin main',
            );
            await endpoints.approvals.answer(sessionBuilder, id, true);
            await star.star.settled;

            expect(star.seen.last.asks, isTrue);
          },
        );

        test(
          'when the coordinator sends its member a message, '
          'then none of yours went: it doesn\'t ask (stars/p1 A).',
          () async {
            await world.chats.team.send(
              coordinator.token,
              'implementer',
              'Go on',
            );
            await star.star.settled;

            expect(star.seen.last.asks, isFalse);
          },
        );

        test(
          'when the coordinator starts another member with a task, '
          'then none of yours went: it doesn\'t ask (stars/p1 A).',
          () async {
            await startIn(world.chats, coordinator, 'reviewer');
            await star.star.settled;

            expect(star.seen.last.asks, isFalse);
          },
        );

        test(
          'when the coordinator denies its member\'s Allow? for "git push origin main", '
          'then none of yours went: it doesn\'t ask (stars/p1 A).',
          () async {
            final id = await world.ask(member.agent, 'git push origin main');
            await MemberAnswers(
              withSession: world.chats.withSession,
              team: world.chats.team,
              agents: world.chats.agents,
              approvals: approvals,
              list: world.chats.list,
              asks: world.chats.asks,
            ).deny(coordinator.token, 'implementer', id, 'Not yet.');
            await star.star.settled;

            expect(star.seen.last.asks, isFalse);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
