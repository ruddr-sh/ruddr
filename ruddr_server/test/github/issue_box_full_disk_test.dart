import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart'
    show FirstNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// An issue's box is empty once its words went, though a full disk refused the
/// box's own write and the server started again (S802): what went tells it.
/// GitHub is a stand-in, with made-up work of harbor-dev/harbor.
void main() {
  withServerpod(
    'An issue\'s box as the disk fills',
    (builder, _) {
      final at = DateTime.utc(2026, 12, 2, 12);

      group('Given harbor\'s issue #5, and its coordinator,', () {
        late HarborPulls harbor;
        late Teammate coordinator;

        /// What the issue's box holds once the server started again, its row as
        /// [left], the write that emptied it never stored.
        Future<ChatDraft> heldAgain(IssueYours left) async {
          await IssueYours.db.updateRow(builder.build(), left);
          await harbor.restart();
          return (await harbor.watchIssue(5)).last.draft!;
        }

        Future<IssueYours> boxRow() async => (await IssueYours.db.findFirstRow(
          builder.build(),
          where: (t) => t.projectId.equals(harbor.projectId),
        ))!;

        setUp(() async {
          harbor = await harborPulls(
            builder,
            roles: await teamRoles(),
            typesNotes: true,
          );
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          final five = issueShape(
            repository: HarborPulls.repository,
            number: 5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: at,
            updated: at,
            comments: 0,
            body: 'It silts up by June.',
            state: 'open',
          );
          harbor
            ..putRepoIssue(five, comments: const [])
            ..putIssue(five, comments: const [], modified: at);
        });

        test(
          'when you note "Why May?" from its box to the coordinator, the box\'s own write refused, and the server restarts, '
          'then the box is empty.',
          () async {
            await harbor.watchIssues();
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Why May?',
              note: true,
            );
            final left = await boxRow();
            await harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              const FirstNote(element: 'issue', text: 'Why May?'),
            );

            expect((await heldAgain(left)).text, '');
          },
        );

        test(
          'when the words in its box become your reply, the box\'s own write refused, and the server restarts, '
          'then the box is empty.',
          () async {
            await harbor.watchIssues();
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'It moves to June.',
              note: false,
            );
            final left = await boxRow();
            await harbor.world.reviews.replyToIssueFromBox(harbor.projectId, 5);

            expect((await heldAgain(left)).text, '');
          },
        );

        test(
          'when you send "Why May?" to the coordinator and a phone writes "And June?" while GitHub is slow, '
          'then the issue\'s box keeps "And June?".',
          () async {
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Why May?',
              note: true,
            );
            const issuePath = '/repos/${HarborPulls.repository}/issues/5';
            final answer = harbor.holdGitHub();
            harbor.github.holdsOnly = (path) => path == issuePath;
            final alreadyAsked = harbor.github.requests.length;

            final sending = harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              const FirstNote(element: 'issue', text: 'Why May?'),
            );
            await until(
              () => harbor.github.requests
                  .skip(alreadyAsked)
                  .any((request) => request.path == issuePath),
              what: 'the issue request GitHub is holding',
            );
            await harbor.watchIssues();
            final requestedAt = DateTime.now().millisecondsSinceEpoch;
            await until(
              () => DateTime.now().millisecondsSinceEpoch > requestedAt,
              what: 'a later draft timestamp',
            );
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'And June?',
              note: true,
            );
            answer.complete();
            await sending;

            expect((await boxRow()).draft, 'And June?');
          },
        );

        test(
          'when you note "Why May?" to the coordinator, then write "And June?" in its box, and the server restarts, '
          'then the box holds "And June?".',
          () async {
            await harbor.watchIssues();
            await harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              const FirstNote(element: 'issue', text: 'Why May?'),
            );
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'And June?',
              note: true,
            );

            expect((await heldAgain(await boxRow())).text, 'And June?');
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
