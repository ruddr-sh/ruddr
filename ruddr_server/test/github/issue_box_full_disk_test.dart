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
/// box's own write and the server started again (S802): what went tells it, by
/// the number of the draft it took (A622), so that words begun before it went,
/// and given after, stay.
/// GitHub is a stand-in, with made-up work of harbor-dev/harbor.
void main() {
  withServerpod(
    'An issue\'s box as the disk fills',
    (builder, _) {
      final at = DateTime.utc(2026, 12, 2, 12);

      /// What the issue's box holds once [harbor]'s server started again, its row
      /// as [left], the write that emptied it never stored.
      Future<ChatDraft> heldAgain(HarborPulls harbor, IssueYours left) async {
        await IssueYours.db.updateRow(builder.build(), left);
        await harbor.restart();
        return (await harbor.watchIssue(5)).last.draft!;
      }

      Future<IssueYours> boxRow(HarborPulls harbor) async =>
          (await IssueYours.db.findFirstRow(
            builder.build(),
            where: (t) => t.projectId.equals(harbor.projectId),
          ))!;

      /// Puts issue #5, "Dredge the channel" by mira, on [harbor]'s GitHub.
      void putFive(HarborPulls harbor) {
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
      }

      group('Given harbor\'s issue #5, and its coordinator,', () {
        late HarborPulls harbor;
        late Teammate coordinator;

        setUp(() async {
          harbor = await harborPulls(
            builder,
            roles: await teamRoles(),
            typesNotes: true,
          );
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          putFive(harbor);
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
            final left = await boxRow(harbor);
            await harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              const FirstNote(element: 'issue', text: 'Why May?'),
            );

            expect((await heldAgain(harbor, left)).text, '');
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
            final left = await boxRow(harbor);
            await harbor.world.reviews.replyToIssueFromBox(harbor.projectId, 5);

            expect((await heldAgain(harbor, left)).text, '');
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

            expect((await boxRow(harbor)).draft, 'And June?');
          },
        );

        test(
          'when a phone with no connection for ten minutes sends "Why May?" to the coordinator, then the "And June?" it began meanwhile, and the server restarts, '
          'then the box holds "And June?", for your agent.',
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
              typed: (
                ago: const Duration(minutes: 10),
                over: null,
                write: null,
              ),
            );
            await harbor.restart();

            final glance = (await harbor.watchIssue(5)).last;
            expect(
              (glance.draft!.text, glance.draftNote),
              ('And June?', true),
            );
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

            expect(
              (await heldAgain(harbor, await boxRow(harbor))).text,
              'And June?',
            );
          },
        );
      });

      group(
        'Given harbor\'s issue #5 the coordinator works on, and "And June?" on its box\'s Note,',
        () {
          late HarborPulls harbor;
          late int page;
          late IssueYours left;

          setUp(() async {
            harbor = await harborPulls(
              builder,
              roles: await teamRoles(),
              typesNotes: true,
            );
            final coordinator = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            putFive(harbor);
            await harbor.watchIssues();
            await harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              const FirstNote(element: 'issue', text: 'Why May?'),
            );
            page = (await harbor.world.reviews.openIssue(
              harbor.projectId,
              5,
            )).id!;
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'And June?',
              note: true,
            );
            left = await boxRow(harbor);
          });

          test(
            'when you send it from the box, the box\'s own write refused, and the server restarts, '
            'then the box is empty.',
            () async {
              await harbor.world.pages.note(
                page,
                version: 1,
                path: 'issue',
                element: 'issue',
                text: 'And June?',
              );

              expect((await heldAgain(harbor, left)).text, '');
            },
          );

          test(
            'when you ask for a reply with it, the box\'s own write refused, and the server restarts, '
            'then the box is empty.',
            () async {
              await harbor.world.reviews.askIssueDraft(
                harbor.projectId,
                5,
                null,
                'And June?',
              );

              expect((await heldAgain(harbor, left)).text, '');
            },
          );

          test(
            'when a phone\'s "Is it May?", which waited for the connection, goes to the coordinator, '
            'then the box holds "And June?" still.',
            () async {
              await harbor.world.pages.note(
                page,
                version: 1,
                path: 'issue',
                element: 'issue',
                text: 'Is it May?',
                keepsDraft: true,
              );

              expect((await boxRow(harbor)).draft, 'And June?');
            },
          );

          test(
            'when a phone writes "It moves to June." there on Comment, and the desktop\'s note "And June?", sent before that, goes to the coordinator, '
            'then the box holds "It moves to June." (the coordinator on A622, round 2).',
            () async {
              await harbor.world.reviews.setIssueDraft(
                harbor.projectId,
                5,
                'It moves to June.',
                note: false,
              );
              await harbor.world.pages.note(
                page,
                version: 1,
                path: 'issue',
                element: 'issue',
                text: 'And June?',
                takes: left.draftVersion,
              );

              final row = await boxRow(harbor);
              expect((row.draft, row.draftNote), ('It moves to June.', false));
            },
          );

          test(
            'when a phone\'s Draft reply, which waited for the connection, goes to the coordinator, '
            'then the box holds "And June?" still.',
            () async {
              await harbor.world.reviews.askIssueDraft(
                harbor.projectId,
                5,
                null,
                'Say May.',
                keepsDraft: true,
              );

              expect((await boxRow(harbor)).draft, 'And June?');
            },
          );
        },
      );

      group(
        'Given harbor\'s issue #5 no chat works on, and "Why May?" on its box\'s Note,',
        () {
          late HarborPulls harbor;
          late IssueYours left;

          setUp(() async {
            harbor = await harborPulls(builder, typesNotes: true);
            putFive(harbor);
            await harbor.watchIssues();
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Why May?',
              note: true,
            );
            left = await boxRow(harbor);
          });

          test(
            'when you start a new coordinator on it with that note, '
            'then the box is empty.',
            () async {
              await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                5,
                LaunchRequest(kind: AgentKind.claude, cwd: ''),
                note: const FirstNote(element: 'issue', text: 'Why May?'),
              );

              expect((await boxRow(harbor)).draft, isNull);
            },
          );

          test(
            'when you start a new coordinator on it with that note, the box\'s own write refused, and the server restarts, '
            'then the box is empty.',
            () async {
              await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                5,
                LaunchRequest(kind: AgentKind.claude, cwd: ''),
                note: const FirstNote(element: 'issue', text: 'Why May?'),
              );

              expect((await heldAgain(harbor, left)).text, '');
            },
          );
        },
      );

      group(
        'Given your reply "It moves to June." to harbor\'s issue #5, which waits for Post,',
        () {
          late HarborPulls harbor;

          setUp(() async {
            harbor = await harborPulls(builder, typesNotes: true);
            putFive(harbor);
            await harbor.watchIssues();
            await harbor.world.reviews.replyToIssue(
              harbor.projectId,
              5,
              'It moves to June.',
            );
          });

          test(
            'when "Tell Tove too." from its box joins it, the box\'s own write refused, and the server restarts, '
            'then the box is empty.',
            () async {
              await harbor.world.reviews.setIssueDraft(
                harbor.projectId,
                5,
                'Tell Tove too.',
                note: false,
              );
              final left = await boxRow(harbor);
              await harbor.world.reviews.replyToIssueFromBox(
                harbor.projectId,
                5,
              );

              expect((await heldAgain(harbor, left)).text, '');
            },
          );

          test(
            'when the same words from its box become your reply again, the box\'s own write refused, and the server restarts, '
            'then the box is empty.',
            () async {
              await harbor.world.reviews.setIssueDraft(
                harbor.projectId,
                5,
                'It moves to June.',
                note: false,
              );
              final left = await boxRow(harbor);
              await harbor.world.reviews.replyToIssueFromBox(
                harbor.projectId,
                5,
              );

              expect((await heldAgain(harbor, left)).text, '');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
