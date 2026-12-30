import 'package:ruddr_server/src/chats/place_drafts.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/box_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// Every call that gives an issue or a PR's review to an agent with a box's
/// words empties that box (S748; chat.md, *Your draft follows you*): Ask an
/// agent's, for a chat and for a new one, and an issue's first note and its
/// Draft reply. GitHub is a stand-in, with made-up work of
/// harbor-dev/harbor.
void main() {
  withServerpod(
    'A box whose words give work to an agent',
    (builder, endpoints) {
      final at = DateTime.utc(2026, 12, 2, 12);

      /// Your drafts, and harbor, served to the app's calls, with its
      /// coordinator, in the roles given with its team (mechanics only).
      Future<({HarborPulls harbor, Teammate coordinator, PlaceDrafts drafts})>
      harborServed() async {
        final harbor = await harborPulls(
          builder,
          roles: await teamRoles(),
          typesNotes: true,
        );
        RuddrServices.decisions = harbor.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        return (
          harbor: harbor,
          coordinator: await harbor.world.coordinatorInRepository(
            harbor.checkout,
          ),
          drafts: await boxesOver(harbor.world.chats),
        );
      }

      group(
        'Given harbor\'s issue #5 "Dredge the channel", harbor\'s coordinator, and "Work on it before May." in the issue\'s box,',
        () {
          late HarborPulls harbor;
          late Teammate coordinator;
          late PlaceDrafts drafts;
          late ChatDraft wrote;
          final box = appBox('harbor #5');

          setUp(() async {
            (:harbor, :coordinator, :drafts) = await harborServed();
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
            await harbor.watchIssues();
            wrote = await drafts.set(box, 'Work on it before May.');
          });

          test(
            'when you give the issue to the coordinator with it, '
            'then the box is empty.',
            () async {
              await endpoints.issues.giveTo(
                asOwner(builder),
                harbor.projectId,
                5,
                coordinator.chatId,
                'Work on it before May.',
                box: box,
                sendId: 'gives-an-issue',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when your phone writes "Not before June." there, and you give the issue to the coordinator with what stood before, '
            'then the box holds "Not before June." (the coordinator on A622, round 2).',
            () async {
              await drafts.set(box, 'Not before June.');
              await endpoints.issues.giveTo(
                asOwner(builder),
                harbor.projectId,
                5,
                coordinator.chatId,
                'Work on it before May.',
                box: box.copyWith(draft: wrote.version),
                sendId: 'gives-an-issue-late',
              );
              final held = await wordsIn(drafts, box);

              expect(held, 'Not before June.');
            },
          );

          test(
            'when you Start a new coordinator on the issue with it, '
            'then the box is empty.',
            () async {
              await endpoints.issues.startCoordinator(
                asOwner(builder),
                harbor.projectId,
                5,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Work on it before May.',
                ),
                box: box,
                sendId: 'starts-on-an-issue',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you note it on the issue to the coordinator, '
            'then the box is empty.',
            () async {
              await endpoints.issues.noteTo(
                asOwner(builder),
                harbor.projectId,
                5,
                coordinator.chatId,
                'issue',
                'Work on it before May.',
                box: box,
                sendId: 'notes-an-issue',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when the coordinator has the issue, and you ask it for a Draft reply with it, '
            'then the box is empty.',
            () async {
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                5,
                coordinator.chatId,
                'Look at it.',
              );

              await endpoints.issues.askDraft(
                asOwner(builder),
                harbor.projectId,
                5,
                null,
                'Work on it before May.',
                box: box,
                sendId: 'asks-for-a-reply',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );
        },
      );

      group(
        'Given harbor\'s PR #11 "Moor the ferry", its review open, harbor\'s coordinator, and "Look at the moorings" in Ask an agent\'s box,',
        () {
          late HarborPulls harbor;
          late Teammate coordinator;
          late PlaceDrafts drafts;
          late int pageId;
          late DraftPlace box;

          setUp(() async {
            (:harbor, :coordinator, :drafts) = await harborServed();
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferry',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: at,
              ),
            ], updated: at);
            pageId = (await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            )).id!;
            box = pageBox(pageId, reply: 'ask');
            await drafts.set(box, 'Look at the moorings');
          });

          test(
            'when you give the review to the coordinator with it, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.giveTo(
                asOwner(builder),
                pageId,
                coordinator.chatId,
                'Look at the moorings',
                box: box,
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you Start a reviewer with it, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.startReviewer(
                asOwner(builder),
                pageId,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  role: 'reviewer',
                  task: 'Look at the moorings',
                ),
                box: box,
                sendId: 'starts-a-reviewer',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
