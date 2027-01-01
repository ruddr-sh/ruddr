import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/refusals.dart';
import '../support/sessions.dart';
import 'support/graphql_pulls.dart' show GitHubLets;
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart' show gitHubUser, issueShape;

/// What you do to a PR on GitHub from its row in its project's list (S1006;
/// review.md, *A pull request's own actions stand where each shows*): made
/// ready, turned back into a draft, closed with a word or without, its review
/// asked for and the ask taken back, by your click alone, on harbor-dev/harbor
/// on a fake GitHub with made-up PRs. You are sam there.
void main() {
  withServerpod('What you do to a PR', (sessionBuilder, endpoints) {
    final opened = DateTime.utc(2026, 12, 10, 8);
    const conversation = '${HarborPulls.api}/issues/12/comments';

    /// PR #12 by tove, a CONTRIBUTOR, with what a scenario gives it.
    HarborPull pier({
      bool draft = false,
      List<String> requested = const [],
      List<String> teams = const [],
      String? body,
    }) => HarborPull(
      12,
      title: 'Light the pier',
      author: 'tove',
      association: 'CONTRIBUTOR',
      at: opened,
      draft: draft,
      requested: requested,
      teams: teams,
      body: body,
    );

    /// Harbor with [pull] alone on GitHub, which lets you do what [lets] says
    /// there, nobody having commented on it, and what a device watching its PRs
    /// is told, once they're read.
    Future<({HarborPulls harbor, List<PullRequestEvent> events})> watched(
      HarborPull pull, {
      GitHubLets lets = const GitHubLets(),
    }) async {
      final harbor = await harborPulls(sessionBuilder);
      harbor.github.lets = lets;
      await harbor.put([pull], updated: opened);
      harbor.github.putList(conversation, [], modified: opened);
      return (harbor: harbor, events: await harbor.watch());
    }

    /// [pull], in REST's shape, as somebody closed it on GitHub.
    Map<String, Object?> closedThere(Map<String, Object?> pull) => {
      ...pull,
      'state': 'closed',
      'closed_at': '2026-12-10T09:30:00Z',
    };

    /// You said [words] on #12, on GitHub itself, after what's there.
    void saidOnGitHub(
      HarborPulls harbor,
      String words,
    ) => harbor.github.putList(
      conversation,
      [
        ...harbor.github.listAt(conversation),
        {
          'id': 9001,
          'user': gitHubUser('sam'),
          'body': words,
          'created_at': '2026-12-10T09:00:00Z',
          'updated_at': '2026-12-10T09:00:00Z',
          'html_url':
              'https://github.com/harbor-dev/harbor/pull/12#issuecomment-9001',
        },
      ],
      modified: DateTime.now().add(const Duration(minutes: 1)),
    );

    PullRequestPlace on12(HarborPulls harbor) =>
        PullRequestPlace(projectId: harbor.projectId, number: 12);

    /// What GitHub was asked to do, in order: each change of its GraphQL's by
    /// its name, each comment by its words, each delete by its path's end.
    List<String> doneOn(HarborPulls harbor) => [
      for (final request in harbor.github.requests)
        if (request.method == 'DELETE')
          'DELETE ${request.path.split('/').last}'
        else if (request.method == 'POST' && request.path != '/graphql')
          'comment ${(jsonDecode(request.body) as Map)['body']}'
        else if (RegExp(r'mutation[\s\S]*?done: (\w+)').firstMatch(request.body)
            case final change?)
          change[1]!,
    ];

    /// PR #12's row as [events] last told it; null once it left the list.
    PullRequestRow? row12(List<PullRequestEvent> events) =>
        rowsHeld(events)[12];

    group('Given harbor\'s PR #12, and an agent with its own token,', () {
      late HarborPulls harbor;
      late int asked;

      setUp(() async {
        (:harbor, events: _) = await watched(pier(requested: ['rider']));
        RuddrServices.decisions = harbor.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        asked = harbor.github.requests.length;
      });

      /// How [call] ends, and how much GitHub was asked by then.
      Future<(AgentErrorKind?, int)> endOf(Future<Object?> call) async {
        final refusal = await refusalOf(call);
        return (refusal?.kind, harbor.github.requests.length - asked);
      }

      test(
        'when the agent marks it ready, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.act(
              asAgent(sessionBuilder),
              on12(harbor),
              PullRequestAct.ready,
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );

      test(
        'when the agent turns it into a draft, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.act(
              asAgent(sessionBuilder),
              on12(harbor),
              PullRequestAct.draft,
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );

      test(
        'when the agent closes it with a word, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.act(
              asAgent(sessionBuilder),
              on12(harbor),
              PullRequestAct.close,
              word: 'Moored elsewhere.',
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );

      test(
        'when the agent opens it again, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.act(
              asAgent(sessionBuilder),
              on12(harbor),
              PullRequestAct.reopen,
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );

      test(
        'when the agent asks fia for a review, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.ask(
              asAgent(sessionBuilder),
              on12(harbor),
              ['fia'],
              const [],
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );

      test(
        'when the agent takes back the ask of rider, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.takeBack(
              asAgent(sessionBuilder),
              on12(harbor),
              ['rider'],
              const [],
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );

      test(
        'when the agent reads whom you can ask, '
        'then it is refused, and GitHub is asked nothing.',
        () async {
          final end = await endOf(
            endpoints.pullRequests.people(
              asAgent(sessionBuilder),
              on12(harbor),
              '',
            ),
          );

          expect(end, (AgentErrorKind.unauthorized, 0));
        },
      );
    });

    group('Given harbor\'s draft #12, watched on a device,', () {
      late HarborPulls harbor;
      late List<PullRequestEvent> events;

      setUp(() async {
        (:harbor, :events) = await watched(pier(draft: true));
      });

      test(
        'when you mark it ready, '
        'then GitHub is asked once, and its row says open, with what you can do to it now.',
        () async {
          final standing = await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.ready,
          );
          await until(
            () => row12(events)?.draft == false,
            what: '#12 no longer a draft',
          );

          final row = row12(events)!;
          expect(
            [
              doneOn(harbor).join(', '),
              standing.state.name,
              row.standing?.state.name,
              row.standing?.may.map((act) => act.name).join(' '),
              row.standing?.login,
            ],
            [
              'markPullRequestReadyForReview',
              'open',
              'open',
              'draft close ask',
              'sam',
            ],
          );
        },
      );

      test(
        'when it is marked ready on GitHub, and you mark it ready before that shows, '
        'then it is open, and GitHub is asked to change nothing.',
        () async {
          harbor.github.movePull(
            HarborPulls.repository,
            12,
            (pull) => {...pull, 'draft': false},
          );

          final standing = await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.ready,
          );

          expect(
            (standing.state, doneOn(harbor).length),
            (PullRequestState.open, 0),
          );
        },
      );

      test(
        'when you mark it ready and GitHub refuses, '
        'then its own words say why, and the row is a draft\'s still.',
        () async {
          harbor.github.answerNext(
            200,
            path: '/graphql#PullAct',
            body: {
              'data': {'done': null},
              'errors': [
                {
                  'type': 'UNPROCESSABLE',
                  'path': ['done'],
                  'message': 'Draft pull requests need a paid plan here.',
                },
              ],
            },
          );

          final refusal = await refusalOf(
            harbor.world.reviews.pullAct(on12(harbor), PullRequestAct.ready),
          );

          expect(
            [
              refusal?.kind.name,
              refusal?.says?.contains(
                'Draft pull requests need a paid plan here.',
              ),
              row12(events)?.draft,
            ],
            ['failed', true, true],
          );
        },
      );

      test(
        'when you mark it ready and the answer of GitHub, which took it, is lost, '
        'then it is open all the same, asked once.',
        () async {
          harbor.github.loseNextAnswer('/graphql#PullAct', taken: true);

          final standing = await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.ready,
          );

          expect(
            (standing.state, doneOn(harbor).length),
            (PullRequestState.open, 1),
          );
        },
      );
    });

    group('Given harbor\'s open PR #12, watched on a device,', () {
      late HarborPulls harbor;
      late List<PullRequestEvent> events;

      setUp(() async {
        (:harbor, :events) = await watched(pier());
      });

      test(
        'when you turn it back into a draft, '
        'then its row is a draft\'s, never your move.',
        () async {
          await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.draft,
          );
          await until(
            () => row12(events)?.draft ?? false,
            what: '#12 a draft',
          );

          final row = row12(events)!;
          expect(
            (row.standing?.state, row.onYou),
            (PullRequestState.draft, false),
          );
        },
      );

      test(
        'when you close it with the word "Moored elsewhere.", '
        'then your comment goes first, then its close, and its row leaves the list.',
        () async {
          await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.close,
            word: 'Moored elsewhere.',
          );
          await until(() => row12(events) == null, what: '#12 gone');

          expect(
            doneOn(harbor),
            ['comment Moored elsewhere.', 'closePullRequest'],
          );
        },
      );

      test(
        'when you close it with a word that GitHub doesn\'t take, '
        'then it is refused, and nothing is closed.',
        () async {
          harbor.github.answerNext(
            403,
            path: '${HarborPulls.api}/issues/12/comments',
            body: {'message': 'This conversation is locked.'},
          );

          final refusal = await refusalOf(
            harbor.world.reviews.pullAct(
              on12(harbor),
              PullRequestAct.close,
              word: 'Moored elsewhere.',
            ),
          );

          expect(
            [
              refusal?.says?.contains('This conversation is locked.'),
              doneOn(harbor).contains('closePullRequest'),
              row12(events)?.standing?.state.name,
            ],
            [true, false, 'open'],
          );
        },
      );

      /// How it ends when you close it with "Moored elsewhere."; null for one
      /// that closes.
      Future<AgentException?> closes() => refusalOf(
        harbor.world.reviews.pullAct(
          on12(harbor),
          PullRequestAct.close,
          word: 'Moored elsewhere.',
        ),
      );

      /// How many times GitHub was sent that word, and closed the PR.
      (int, int) sent() {
        final done = doneOn(harbor);
        return (
          done.where((each) => each == 'comment Moored elsewhere.').length,
          done.where((each) => each == 'closePullRequest').length,
        );
      }

      test(
        'when its close fails after your word went, you say more there, and you close it again with the same word, '
        'then it closes, your word sent once.',
        () async {
          harbor.github.answerNext(502, path: '/graphql#PullAct');
          final first = await closes();
          saidOnGitHub(harbor, 'Wait for the tide.');

          final second = await closes();

          expect(
            [first?.kind, second, sent()],
            [AgentErrorKind.failed, null, (1, 2)],
          );
        },
      );

      test(
        'when you close it with a word whose answer is lost, GitHub having taken it, and close it again with the same, '
        'then it closes, your word sent once.',
        () async {
          harbor.github.loseNextAnswer(conversation, taken: true);
          final first = await closes();

          final second = await closes();

          expect(
            [first?.kind, second, sent()],
            [AgentErrorKind.failed, null, (1, 1)],
          );
        },
      );

      test(
        'when you close it with a word, and the same click comes again, as its answer was lost to your phone, '
        'then you are told it is closed already, your word sent once.',
        () async {
          await closes();

          final again = await closes();

          expect(
            [again?.says, sent()],
            ['#12 is closed already, so nothing was sent now.', (1, 1)],
          );
        },
      );

      test(
        'when your last comment there reads "Moored elsewhere." already, and you close it with that word, '
        'then your word goes with this close too.',
        () async {
          saidOnGitHub(harbor, 'Moored elsewhere.');

          final end = await closes();

          expect([end, sent()], [null, (1, 1)]);
        },
      );

      test(
        'when you close it with a word, open it again, and close it with the same word, '
        'then your word goes with each close.',
        () async {
          await closes();
          await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.reopen,
          );

          final end = await closes();

          expect([end, sent()], [null, (2, 2)]);
        },
      );

      test(
        'when its close fails after your word went, somebody closes it on GitHub, you open it again, and close it with the same word, '
        'then your word goes with that close too.',
        () async {
          harbor.github.answerNext(502, path: '/graphql#PullAct');
          await closes();
          harbor.github.movePull(HarborPulls.repository, 12, closedThere);
          await harbor.world.reviews.pullAct(
            on12(harbor),
            PullRequestAct.reopen,
          );

          final end = await closes();

          expect([end, sent()], [null, (2, 2)]);
        },
      );

      test(
        'when you close it, and GitHub answers with it open still, '
        'then it is refused, and its row stays.',
        () async {
          harbor.github.answerNext(
            200,
            path: '/graphql#PullAct',
            body: {
              'data': {
                'done': {'pullRequest': null},
              },
            },
          );

          final refusal = await refusalOf(
            harbor.world.reviews.pullAct(on12(harbor), PullRequestAct.close),
          );

          expect(
            (refusal?.kind, row12(events)?.standing?.state),
            (AgentErrorKind.failed, PullRequestState.open),
          );
        },
      );

      test(
        'when you ask rider and the team pier-crew for their review, '
        'then GitHub is asked for both, and its row says both are asked.',
        () async {
          await harbor.world.reviews.askForReview(
            on12(harbor),
            people: ['rider'],
            teams: ['pier-crew'],
          );
          await until(
            () => row12(events)?.standing?.reviewers.length == 2,
            what: 'both asked',
          );

          final [change] = harbor.github.questions('AskForReview');
          final variables =
              (jsonDecode(change.body) as Map)['variables'] as Map;
          expect(
            [
              '${variables['people']} ${variables['teams']}',
              for (final each in row12(events)!.standing!.reviewers)
                '${each.name} ${each.team} ${each.asked}',
            ],
            [
              '[rider] [harbor-dev/pier-crew]',
              'rider false true',
              'pier-crew true true',
            ],
          );
        },
      );
    });

    group(
      'Given harbor\'s open PR #12, its list\'s first reading held at its parts,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;
        late Completer<void> held;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([pier()], updated: opened);
          held = harbor.holdGitHub();
          harbor.github
            ..answersAsAsked = true
            ..holdsOnly = (path) => path == '/graphql#PullParts';
          events = await harbor.follow();
          await until(
            () => harbor.github.questions('PullParts').isNotEmpty,
            what: 'the reading of #12\'s parts',
          );
        });

        test(
          'when you close it, and then that reading ends, '
          'then the list has no row of it.',
          () async {
            await harbor.world.reviews.pullAct(
              on12(harbor),
              PullRequestAct.close,
            );
            held.complete();
            await until(() => readHeld(events), what: 'the reading\'s end');

            expect(row12(events), isNull);
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #12, which closes issue #3, its list\'s first reading held at that issue, its parts read,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;
        late Completer<void> held;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor.putRepoIssue(
            issueShape(
              repository: HarborPulls.repository,
              number: 3,
              title: 'Mend the pier',
              at: opened,
            ),
          );
          await harbor.put([pier(body: 'Closes #3.')], updated: opened);
          held = harbor.holdGitHub();
          harbor.github.holdsOnly = (path) => path == '/graphql#IssueCards';
          events = await harbor.follow();
          await until(
            () => harbor.github.questions('IssueCards').isNotEmpty,
            what: 'the reading of the issue it closes',
          );
        });

        test(
          'when you close it, and then that reading ends, '
          'then the list has no row of it.',
          () async {
            await harbor.world.reviews.pullAct(
              on12(harbor),
              PullRequestAct.close,
            );
            held.complete();
            await until(() => readHeld(events), what: 'the reading\'s end');

            expect(row12(events), isNull);
          },
        );

        test(
          'when you turn it into a draft, and then that reading ends, '
          'then its row is a draft\'s.',
          () async {
            await harbor.world.reviews.pullAct(
              on12(harbor),
              PullRequestAct.draft,
            );
            held.complete();
            await until(() => row12(events) != null, what: 'its row');

            final row = row12(events)!;
            expect(
              (row.draft, row.standing?.state),
              (true, PullRequestState.draft),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #12, in the list on a device, closed on GitHub since, a reading that saw it so on its way,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;
        late Completer<void> held;

        /// How many times what moved in harbor was read.
        int readings() => harbor.github.requests
            .where(
              (request) =>
                  request.path.startsWith('${HarborPulls.api}/issues?'),
            )
            .length;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([pier()], updated: opened);
          await harbor.readOnce();
          harbor.github.movePull(HarborPulls.repository, 12, closedThere);
          held = harbor.holdGitHub();
          harbor.github
            ..answersAsAsked = true
            ..holdsOnly = (path) =>
                path.startsWith('${HarborPulls.api}/issues?');
          final read = readings();
          // Its row is there from the reading before, as this one goes.
          events = await harbor.follow();
          await until(() => readings() > read, what: 'that reading');
        });

        test(
          'when you open it again, and then that reading ends, '
          'then its row never leaves the list.',
          () async {
            final read = readings();
            await harbor.world.reviews.pullAct(
              on12(harbor),
              PullRequestAct.reopen,
            );
            held.complete();
            await until(() => readings() > read, what: 'the reading after it');

            expect(
              [
                [
                  for (final event in events)
                    if (event.kind == PullRequestEventKind.removed)
                      event.number,
                ],
                row12(events)?.standing?.state,
              ],
              [isEmpty, PullRequestState.open],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #12, whose review is asked of rider and of fia, watched on a device,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          (:harbor, :events) = await watched(
            pier(requested: ['rider', 'fia']),
          );
        });

        test(
          'when you take back the ask of rider, '
          'then fia alone is asked still.',
          () async {
            final standing = await harbor.world.reviews.takeAskBack(
              on12(harbor),
              people: ['rider'],
              teams: const [],
            );
            await until(
              () => row12(events)?.standing?.reviewers.length == 1,
              what: 'one asked',
            );

            expect(
              [
                standing.reviewers.single.name,
                row12(events)!.standing!.reviewers.single.name,
              ],
              ['fia', 'fia'],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #12 by tove, where GitHub lets you only read, watched on a device,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          (:harbor, :events) = await watched(
            pier(),
            lets: const GitHubLets(
              permission: 'READ',
              update: false,
              close: false,
              reopen: false,
            ),
          );
        });

        test(
          'when its row is read, '
          'then its state is there, with nothing you can do to it.',
          () {
            final standing = row12(events)!.standing!;

            expect(
              (standing.state, standing.may.length),
              (PullRequestState.open, 0),
            );
          },
        );

        test(
          'when you close it with a word all the same, '
          'then it is refused, and nothing goes to GitHub.',
          () async {
            final refusal = await refusalOf(
              harbor.world.reviews.pullAct(
                on12(harbor),
                PullRequestAct.close,
                word: 'Moored elsewhere.',
              ),
            );

            expect(
              (refusal?.kind, doneOn(harbor).length),
              (AgentErrorKind.invalid, 0),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #12 by tove, for whose review GitHub suggests rider, who changed its files, with Fia Berg, fia, having access to it, and a team Fia\'s crew,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor.github
            ..people['fia'] = 'Fia Berg'
            ..people['tove'] = 'Fia\'s cousin Tove'
            ..teamsFound['fia-crew'] = 'Fia\'s crew';
          await harbor.put([pier()], updated: opened);
          harbor.github.movePull(
            HarborPulls.repository,
            12,
            (pull) => {
              ...pull,
              'suggested': [
                {
                  'isAuthor': true,
                  'isCommenter': false,
                  'reviewer': {
                    '__typename': 'User',
                    'login': 'rider',
                    'name': 'Rider',
                    'avatarUrl': 'https://avatars.example/rider',
                  },
                },
              ],
            },
          );
        });

        test(
          'when whom you can ask is read with no words, '
          'then it is rider, for having changed its files.',
          () async {
            final [rider] = await harbor.world.reviews.pullPeople(
              on12(harbor),
              ' ',
            );

            expect(
              (rider.name, rider.changedFiles, rider.commented),
              ('rider', true, false),
            );
          },
        );

        test(
          'when whom you can ask is found by "fia", '
          'then it is fia, then the team, and never its author.',
          () async {
            final found = await harbor.world.reviews.pullPeople(
              on12(harbor),
              'fia',
            );

            expect(
              [
                for (final each in found)
                  '${each.name} ${each.team} ${each.called}',
              ],
              ['fia false Fia Berg', 'fia-crew true Fia\'s crew'],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
