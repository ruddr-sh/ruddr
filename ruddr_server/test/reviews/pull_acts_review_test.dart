import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/graphql_pulls.dart' show GitHubLets;
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/refusals.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart' show HeldGit;
import 'support/sled_reviews.dart' show branchReview;

/// How a PR stands in its review, and what you do to it on GitHub from there
/// (S1006; review.md, *A pull request's own actions stand where each shows*),
/// on a fake GitHub with a made-up PR.
void main() {
  withServerpod(
    'A PR\'s own actions in its review',
    (sessionBuilder, _) {
      /// PR acme/rocket-sled#7 by sled-maker, nobody having commented on it.
      Future<PullOnGitHub> brakesPull({
        GitHubLets lets = const GitHubLets(),
        HeldGit? git,
      }) async {
        final pull = await pullOnGitHub(
          sessionBuilder,
          author: 'sled-maker',
          description: 'Softer brakes for the hill.',
          commits: [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ],
          pullEvery: const Duration(milliseconds: 200),
          git: git,
        );
        pull.github
          ..lets = lets
          ..putList(
            '${PullOnGitHub.api}/issues/7/comments',
            [],
            modified: DateTime.utc(2026, 11, 29, 9),
          );
        return pull;
      }

      PullRequestPlace on(PullOnGitHub pull) =>
          PullRequestPlace(pageId: pull.pageId);

      /// How its PR stands as [events] last told it; null before that.
      PullRequestStanding? standsIn(List<ReviewEvent> events) =>
          [for (final event in events) ?event.standing].lastOrNull;

      /// Whether [pull]'s review closed, as its row keeps it.
      Future<ReviewClose?> closeOf(PullOnGitHub pull) async =>
          (await Review.db.findFirstRow(
            sessionBuilder.build(),
            where: (t) => t.pageId.equals(pull.pageId),
          ))!.closed;

      group(
        'Given a draft that rider approved and fia is asked for, its review read by a device,',
        () {
          late PullOnGitHub pull;
          late List<ReviewEvent> events;

          setUp(() async {
            pull = await brakesPull();
            pull.github
              ..movePull(
                PullOnGitHub.repository,
                PullOnGitHub.number,
                (shape) => {
                  ...shape,
                  'draft': true,
                  'requested_reviewers': [gitHubUser('fia')],
                },
              )
              ..putList(
                '${PullOnGitHub.api}/issues/7/timeline',
                [
                  reviewedEvent(
                    id: 41,
                    who: 'rider',
                    at: DateTime.utc(2026, 11, 29, 10),
                    state: 'approved',
                    body: '',
                    commit: pull.head,
                    repository: PullOnGitHub.repository,
                    number: PullOnGitHub.number,
                  ),
                  requestedEvent(
                    login: 'fia',
                    by: 'sled-maker',
                    at: DateTime.utc(2026, 11, 29, 11),
                  ),
                ],
                modified: DateTime.utc(2026, 11, 29, 12),
              );
            await pull.open();
            events = await pull.readByDevice();
            await until(() => standsIn(events) != null, what: 'how it stands');
          });

          test(
            'when it has been read, '
            'then the device is told it is a draft, and who is in its review.',
            () {
              final standing = standsIn(events)!;

              expect(
                [
                  standing.state.name,
                  for (final each in standing.reviewers)
                    '${each.name} ${each.asked} ${each.said?.name}',
                ],
                ['draft', 'rider false approved', 'fia true null'],
              );
            },
          );

          test(
            'when it is marked ready on GitHub, '
            'then the device is told so.',
            () async {
              pull.github.movePull(
                PullOnGitHub.repository,
                PullOnGitHub.number,
                (shape) => {...shape, 'draft': false},
              );
              await until(
                () => standsIn(events)?.state != PullRequestState.draft,
                what: 'the draft\'s end',
              );

              expect(standsIn(events)!.state, PullRequestState.open);
            },
          );
        },
      );

      group(
        'Given a PR that rider approved before fia reviewed it a hundred times, its review read by a device,',
        () {
          late PullOnGitHub pull;
          late List<ReviewEvent> events;

          setUp(() async {
            pull = await brakesPull();
            pull.github.putList(
              '${PullOnGitHub.api}/issues/7/timeline',
              [
                for (var at = 0; at <= 100; at++)
                  reviewedEvent(
                    id: 41 + at,
                    who: at == 0 ? 'rider' : 'fia',
                    at: DateTime.utc(2026, 11, 29, 10, at),
                    state: at == 0 ? 'approved' : 'commented',
                    body: '',
                    commit: pull.head,
                    repository: PullOnGitHub.repository,
                    number: PullOnGitHub.number,
                  ),
              ],
              modified: DateTime.utc(2026, 11, 29, 12),
            );
            await pull.open();
            events = await pull.readByDevice();
            await until(() => standsIn(events) != null, what: 'how it stands');
          });

          test(
            'when it has been read, '
            'then rider\'s approval is there, first.',
            () {
              final first = standsIn(events)!.reviewers.first;

              expect(
                (first.name, first.said),
                ('rider', ReviewTalkState.approved),
              );
            },
          );

          test(
            'when you turn it into a draft, '
            'then rider\'s approval is there still.',
            () async {
              final standing = await pull.world.reviews.pullAct(
                on(pull),
                PullRequestAct.draft,
              );

              final first = standing.reviewers.first;
              expect(
                (first.name, first.said),
                ('rider', ReviewTalkState.approved),
              );
            },
          );
        },
      );

      group('Given an open PR, its review read by a device,', () {
        late PullOnGitHub pull;
        late List<ReviewEvent> events;

        setUp(() async {
          pull = await brakesPull();
          await pull.open();
          events = await pull.readByDevice();
          await until(() => standsIn(events) != null, what: 'how it stands');
        });

        test(
          'when you close it from its review, '
          'then the review closes, and the device is told it can open again.',
          () async {
            await pull.world.reviews.pullAct(on(pull), PullRequestAct.close);
            await until(
              () async => await closeOf(pull) != null,
              what: 'the review\'s close',
            );

            final standing = standsIn(events)!;
            expect(
              [
                (await closeOf(pull))?.name,
                standing.state.name,
                standing.may.map((act) => act.name).join(' '),
              ],
              ['closed', 'closed', 'reopen'],
            );
          },
        );

        test(
          'when you close it with the word "Snow is gone.", and GitHub takes the word and refuses the close, '
          'then the review stays open, your word in its Conversation at once.',
          () async {
            pull.github.answerNext(502, path: '/graphql#PullAct');
            final read = events.length;

            await refusalOf(
              pull.world.reviews.pullAct(
                on(pull),
                PullRequestAct.close,
                word: 'Snow is gone.',
              ),
            );

            expect(
              [
                await closeOf(pull),
                [
                  for (final event in events.skip(read)) ?event.github,
                ].first.talk.last.body,
              ],
              [null, 'Snow is gone.'],
            );
          },
        );

        test(
          'when you close it from its review, then open it again there, '
          'then the review is open, and stays so as GitHub is read again.',
          () async {
            await pull.world.reviews.pullAct(on(pull), PullRequestAct.close);
            await until(
              () async => await closeOf(pull) != null,
              what: 'the review\'s close',
            );
            await pull.world.reviews.pullAct(on(pull), PullRequestAct.reopen);
            final read = pull.github.callsTo('${PullOnGitHub.api}/pulls/7');
            await until(
              () =>
                  pull.github.callsTo('${PullOnGitHub.api}/pulls/7') > read + 2,
              what: 'two reads of the PR since',
            );

            expect(
              (await closeOf(pull), standsIn(events)!.state),
              (null, PullRequestState.open),
            );
          },
        );
      });

      group(
        'Given a PR closed on GitHub, its review closed with it, with nothing read of it since the server started,',
        () {
          late PullOnGitHub pull;

          setUp(() async {
            pull = await brakesPull();
            await pull.open();
            await pull.readByDevice();
            // A note of yours keeps its page as it closes, once it's answered.
            await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: 'lib/sled.dart:2',
              element: '',
              address: pull.head,
              text: 'Softer still?',
            );
            await pull.world.pages.sendNotes(pull.pageId);
            await pull.world.pages.reply(
              pull.first.token,
              '${PullOnGitHub.topic}/n1',
              'For the hill.',
            );
            pull.closeOnGitHub(
              at: DateTime.utc(2026, 11, 29, 13),
              merged: false,
            );
            await until(
              () async => await closeOf(pull) != null,
              what: 'the review\'s close',
            );
            await pull.world.restart();
          });

          test(
            'when a device opens it, '
            'then it is told that the PR is closed, and can open again.',
            () async {
              final events = await pull.world.reviewViewing(pull.pageId);
              await until(
                () => standsIn(events)?.may.isNotEmpty ?? false,
                what: 'what you can do to it',
              );

              final standing = standsIn(events)!;
              expect(
                (standing.state, standing.may.single),
                (PullRequestState.closed, PullRequestAct.reopen),
              );
            },
          );
        },
      );

      group(
        'Given a review that closed with its PR, which somebody opened again on GitHub since,',
        () {
          late PullOnGitHub pull;

          setUp(() async {
            pull = await brakesPull();
            await pull.open();
            await pull.readByDevice();
            await pull.world.reviews.pullAct(on(pull), PullRequestAct.close);
            await until(
              () async => await closeOf(pull) != null,
              what: 'the review\'s close',
            );
            pull.github.movePull(
              PullOnGitHub.repository,
              PullOnGitHub.number,
              (shape) => {...shape, 'state': 'open', 'closed_at': null},
            );
          });

          test(
            'when you open it again from its review, '
            'then the review is open, with GitHub asked to change nothing.',
            () async {
              final standing = await pull.world.reviews.pullAct(
                on(pull),
                PullRequestAct.reopen,
              );

              expect(
                (
                  await closeOf(pull),
                  standing.state,
                  pull.github.questions('PullAct').length,
                ),
                // Its close's alone.
                (null, PullRequestState.open, 1),
              );
            },
          );
        },
      );

      group(
        'Given an open review whose PR closed on GitHub, its reading of that held as it fetches the code,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;

          setUp(() async {
            git = await HeldGit.make();
            pull = await brakesPull(git: git);
            await pull.open();
            await pull.readByDevice();
            await git.holdLast(PullOnGitHub.fetch);
            pull.closeOnGitHub(
              at: DateTime.utc(2026, 11, 29, 13),
              merged: false,
            );
            await until(() => git.held, what: 'the fetch of its code');
          });

          test(
            'when you open it again from its review, and then that reading ends, '
            'then the review stays open.',
            () async {
              await pull.world.reviews.pullAct(
                on(pull),
                PullRequestAct.reopen,
              );
              final read = pull.github.callsTo('${PullOnGitHub.api}/pulls/7');
              await git.release();
              await until(
                () =>
                    pull.github.callsTo('${PullOnGitHub.api}/pulls/7') >
                    read + 1,
                what: 'two reads of the PR since',
              );

              expect(await closeOf(pull), isNull);
            },
          );
        },
      );

      group(
        'Given a branch\'s review, of no PR,',
        () {
          late PullOnGitHub pull;
          late int pageId;

          setUp(() async {
            pull = await brakesPull();
            (:pageId, repository: _) = await branchReview(
              pull.world,
              branch: 'runners',
              message: 'feat: Wax the runners',
              base: {'lib/runners.dart': 'const wax = 1;\n'},
              head: {'lib/runners.dart': 'const wax = 2;\n'},
            );
          });

          test(
            'when a PR\'s act is done from it, '
            'then it is refused, and GitHub is asked nothing.',
            () async {
              final asked = pull.github.requests.length;

              final refusal = await refusalOf(
                pull.world.reviews.pullAct(
                  PullRequestPlace(pageId: pageId),
                  PullRequestAct.close,
                ),
              );

              expect(
                (refusal?.kind, pull.github.requests.length - asked),
                (AgentErrorKind.invalid, 0),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
