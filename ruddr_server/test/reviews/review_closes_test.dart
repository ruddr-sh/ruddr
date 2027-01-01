import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../decisions/support/decision_world.dart';
import '../github/support/fake_github.dart';
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';
import 'support/sled_reviews.dart';

/// The issues a PR closes, in its review (S980; github.md, *Pull requests,
/// Collaborators*): those that GitHub says it does, each as its row in Pull
/// requests has it, by what the server's copy of the repository says while a
/// device keeps it fresh, and else by a question to GitHub, the cards' own
/// (S1027), as the review opens and every five minutes. On made-up PRs, harbor-dev/harbor's #61, whose project
/// is harbor, and acme/rocket-sled's #7, whose repository no project is on, on a
/// fake GitHub.
void main() {
  withServerpod(
    'The issues a PR closes, in its review',
    (sessionBuilder, _) {
      final opened = DateTime.utc(2026, 12, 9, 9);
      final updated = DateTime.utc(2026, 12, 10, 8);
      final later = DateTime.utc(2026, 12, 10, 12);

      /// PR #61 by mira, whose description is [says].
      HarborPull pull(String says) => HarborPull(
        61,
        title: 'Tighten the moorings',
        author: 'mira',
        association: 'MEMBER',
        at: opened,
        body: says,
      );

      /// PR acme/rocket-sled#7, whose description is [says], its review opened by
      /// its address from an agent of another project: the PR read again every
      /// 200 ms, the server's clock [now].
      Future<PullOnGitHub> sledSaying(
        String says, {
        required DateTime Function() now,
      }) async {
        final pull = await pullOnGitHub(
          sessionBuilder,
          author: 'sled-maker',
          description: says,
          commits: [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ],
          pullEvery: const Duration(milliseconds: 200),
          now: now,
        );
        await pull.open();
        return pull;
      }

      /// Issue [number] of [repository], [title], [state] on GitHub, last updated
      /// at [at].
      Map<String, Object?> issue(
        int number,
        String title, {
        String repository = HarborPulls.repository,
        String state = 'open',
        DateTime? at,
      }) => issueShape(
        repository: repository,
        number: number,
        title: title,
        state: state,
        at: opened,
        updated: at,
      );

      /// The issues an app holds of a review that tells it [events], each by its
      /// number, its title and whether it's open.
      List<String> closesIn(Iterable<ReviewEvent> events) => [
        for (final each
            in events.map((event) => event.closes).nonNulls.lastOrNull ??
                const <PullRequestIssue>[])
          '#${each.number} ${each.title}, ${each.open ? 'open' : 'closed'}',
      ];

      /// The issues that each question [github] got of issues asked, by their
      /// numbers.
      List<List<int>> issuesAsked(FakeGitHub github) => [
        for (final asked in github.questions('IssueCards'))
          [
            for (final match in RegExp(
              r'issueOrPullRequest\(number: (\d+)\)',
            ).allMatches(asked.body))
              int.parse(match[1]!),
          ],
      ];

      /// The PRs whose issues each of the cards' questions that [github] got asked,
      /// by their numbers, those that asked none left out.
      List<List<int>> closingAsked(FakeGitHub github) => [
        for (final asked in github.questions('PullCards'))
          if ([
                for (final match in RegExp(
                  r'pullRequest\(number: (\d+)\) \{[^}]*\.\.\.closing',
                ).allMatches(asked.body))
                  int.parse(match[1]!),
              ]
              case final pulls when pulls.isNotEmpty)
            pulls,
      ];

      /// Three more reads from [github] of the PR at [path], each of which its
      /// review looks at its issues after.
      Future<void> readThrice(FakeGitHub github, String path) async {
        final had = github.callsTo(path);
        await until(
          () => github.callsTo(path) >= had + 3,
          what: 'the PR read three times more',
        );
      }

      group(
        'Given PR #61, "Fixes #7, closes #8", #7 open and #8 closed, its project\'s pull requests just read, '
        'when a device looks at its review, and the PR is read three times more,',
        () {
          late HarborPulls harbor;
          late List<PullRequestIssue> row;
          late List<ReviewEvent> events;
          late List<List<List<int>>> before;

          setUpAll(() async {
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
            );
            harbor
              ..putIssue(issue(7, 'Moorings drift'), modified: opened)
              ..putIssue(
                issue(8, 'Light the pier', state: 'closed'),
                modified: opened,
              );
            await harbor.put([pull('Fixes #7, closes #8')], updated: updated);
            row = rowsHeld(await harbor.readOnce())[61]!.closes;
            before = [
              issuesAsked(harbor.github),
              closingAsked(harbor.github),
            ];
            events = await harbor.lookAt(61);
            await readThrice(harbor.github, '${HarborPulls.api}/pulls/61');
          });

          test(
            'then its first word of the review names both, in that order.',
            () {
              expect(closesIn(events.take(1)), [
                '#7 Moorings drift, open',
                '#8 Light the pier, closed',
              ]);
            },
          );

          test('then each is as the PR\'s row has it.', () {
            expect(
              [for (final each in events.first.closes!) each.toJson()],
              [for (final each in row) each.toJson()],
            );
          });

          test('then GitHub is asked for neither again.', () {
            expect(
              [issuesAsked(harbor.github), closingAsked(harbor.github)],
              before,
            );
          });
        },
      );

      group(
        'Given PR #7 of acme/rocket-sled, which no project is on, "Fixes #3", #3 open, its review opened by its address, '
        'when a device looks at it,',
        () {
          late DateTime clock;
          late PullOnGitHub pull;
          late List<ReviewEvent> events;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 11, 9);
            pull = await sledSaying('Fixes #3', now: () => clock);
            pull.github.putRepoIssue(
              PullOnGitHub.repository,
              issue(
                3,
                'The brakes squeal',
                repository: PullOnGitHub.repository,
              ),
            );
            events = await pull.readByDevice();
            await until(
              () => closesIn(events).isNotEmpty,
              what: 'the issue PR #7 closes',
            );
          });

          test('then it names #3, by one question.', () {
            expect(
              [closesIn(events), closingAsked(pull.github)],
              [
                ['#3 The brakes squeal, open'],
                [
                  [7],
                ],
              ],
            );
          });

          test(
            'and looks at it for four minutes more, '
            'then GitHub isn\'t asked again.',
            () async {
              clock = clock.add(const Duration(minutes: 4));
              await readThrice(pull.github, '${PullOnGitHub.api}/pulls/7');

              expect(closingAsked(pull.github), [
                [7],
              ]);
            },
          );

          test(
            'and #3 closes on GitHub, and five minutes go by, '
            'then it says that #3 is closed.',
            () async {
              pull.github.putRepoIssue(
                PullOnGitHub.repository,
                issue(
                  3,
                  'The brakes squeal',
                  repository: PullOnGitHub.repository,
                  state: 'closed',
                ),
              );
              clock = clock.add(const Duration(minutes: 5));
              await until(
                () => closesIn(events).single != '#3 The brakes squeal, open',
                what: '#3 told again',
              );

              expect(closesIn(events), ['#3 The brakes squeal, closed']);
            },
          );
        },
      );

      group(
        'Given PR #7 of acme/rocket-sled, which no project is on, "Fixes #3", #3 open, its review opened by its address, '
        'when a device looks at it, and GitHub fails the question of its issue,',
        () {
          late DateTime clock;
          late PullOnGitHub pull;
          late List<ReviewEvent> events;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 11, 9);
            pull = await sledSaying('Fixes #3', now: () => clock);
            pull.github.putRepoIssue(
              PullOnGitHub.repository,
              issue(
                3,
                'The brakes squeal',
                repository: PullOnGitHub.repository,
              ),
            );
            pull.github.answerNext(
              503,
              path: '/graphql#PullCards',
              body: {'message': 'Temporarily unavailable'},
            );
            events = await pull.readByDevice();
            await until(
              () => closingAsked(pull.github).isNotEmpty,
              what: 'GitHub asked for the issue PR #7 closes',
            );
          });

          test(
            'and the device looks at it for four minutes more, '
            'then GitHub isn\'t asked again.',
            () async {
              clock = clock.add(const Duration(minutes: 4));
              await readThrice(pull.github, '${PullOnGitHub.api}/pulls/7');

              expect(closingAsked(pull.github), [
                [7],
              ]);
            },
          );

          test(
            'and five minutes go by, '
            'then it names #3, by a second question.',
            () async {
              clock = clock.add(const Duration(minutes: 5));
              await until(
                () => closesIn(events).isNotEmpty,
                what: 'the issue PR #7 closes',
              );

              expect(
                [closesIn(events), closingAsked(pull.github)],
                [
                  ['#3 The brakes squeal, open'],
                  [
                    [7],
                    [7],
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given PR #61, "Fixes #7", #7 open, a device that looks at its review and another at its project\'s pull requests,',
        () {
          late HarborPulls harbor;
          late List<ReviewEvent> events;

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
            );
            harbor
              ..putIssue(issue(7, 'Moorings drift'), modified: opened)
              ..putIssue(issue(8, 'Light the pier'), modified: opened);
            await harbor.put([pull('Fixes #7')], updated: updated);
            await harbor.watch();
            events = await harbor.lookAt(61);
          });

          test(
            'when #7 closes on GitHub and opens again an hour later, '
            'then its review says each.',
            () async {
              harbor.putIssue(
                issue(7, 'Moorings drift', state: 'closed', at: later),
                modified: later,
              );
              await until(
                () => closesIn(events).single != '#7 Moorings drift, open',
                what: '#7 closed',
              );
              final closed = closesIn(events);
              final again = later.add(const Duration(hours: 1));
              harbor.putIssue(
                issue(7, 'Moorings drift', at: again),
                modified: again,
              );
              await until(
                () => closesIn(events).single != closed.single,
                what: '#7 opened again',
              );

              expect(
                [...closed, ...closesIn(events)],
                ['#7 Moorings drift, closed', '#7 Moorings drift, open'],
              );
            },
          );

          test(
            'when its description is edited to "Fixes #8", '
            'then its review names #8 alone.',
            () async {
              await harbor.put([pull('Fixes #8')], updated: later);
              await until(
                () => closesIn(events).join().contains('#8'),
                what: '#8 named',
              );

              expect(closesIn(events), ['#8 Light the pier, open']);
            },
          );

          test(
            'when its description is edited to name no issue, '
            'then its review names none.',
            () async {
              await harbor.put([pull('Tighter ropes.')], updated: later);
              await until(
                () => closesIn(events).isEmpty,
                what: '#7 no longer named',
              );

              expect(closesIn(events), isEmpty);
            },
          );
        },
      );

      group(
        'Given harbor\'s issues just read by a device that watches them, #5 open and #8 closed, '
        'and PR #61, "Closes #5 and closes #8", opened since, '
        'when a device looks at its review,',
        () {
          late HarborPulls harbor;
          late DateTime clock;
          late TimerGate minutes;
          late List<IssuesEvent> issues;
          late List<ReviewEvent> events;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 11, 9);
            const every = Duration(minutes: 1);
            minutes = TimerGate(every, periodic: true);
            harbor = await minutes.run(
              () => harborPulls(
                sessionBuilder,
                now: () => clock,
                pullEvery: every,
              ),
            );
            harbor
              ..putRepoIssue(issue(5, 'Dredge the channel'))
              ..putRepoIssue(issue(8, 'Light the pier', state: 'closed'));
            issues = await harbor.watchIssues();
            // Its pull requests' own read ends here, before #61 is there.
            await harbor.readOnce();
            await harbor.put([
              pull('Closes #5 and closes #8'),
            ], updated: updated);
            events = await minutes.run(() => harbor.lookAt(61));
            await until(
              () => closesIn(events).length == 2,
              what: 'both issues PR #61 closes',
            );
          });

          test(
            'then it names both, by one question.',
            () {
              expect(
                [closesIn(events), closingAsked(harbor.github)],
                [
                  ['#5 Dredge the channel, open', '#8 Light the pier, closed'],
                  [
                    [61],
                  ],
                ],
              );
            },
          );

          group(
            'and #5 closes on GitHub under a new name, and the issues are read again a minute later,',
            () {
              setUp(() async {
                harbor.putRepoIssue(
                  issue(
                    5,
                    'Dredge the new channel',
                    state: 'closed',
                    at: later,
                  ),
                );
                clock = clock.add(const Duration(minutes: 1));
                await harbor.readIssuesAgain(issues);
                await until(
                  () => closesIn(events).first != '#5 Dredge the channel, open',
                  what: '#5 told again',
                );
              });

              test(
                'then it says at once that #5 is closed, GitHub asked for nothing more.',
                () {
                  expect(
                    [closesIn(events), closingAsked(harbor.github)],
                    [
                      [
                        '#5 Dredge the channel, closed',
                        '#8 Light the pier, closed',
                      ],
                      [
                        [61],
                      ],
                    ],
                  );
                },
              );

              test(
                'and five minutes more go by, '
                'then #5 has its new name.',
                () async {
                  clock = clock.add(const Duration(minutes: 5));
                  minutes.fireEach();
                  await until(
                    () =>
                        closesIn(events).first !=
                        '#5 Dredge the channel, closed',
                    what: '#5\'s new name',
                  );

                  expect(closesIn(events), [
                    '#5 Dredge the new channel, closed',
                    '#8 Light the pier, closed',
                  ]);
                },
              );
            },
          );
        },
      );

      test(
        'Given PR #61, "Fixes #7", into the branch "next", with #8 linked to it by hand on GitHub, '
        'when a device looks at its review, '
        'then it names #8 alone, as GitHub does.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          harbor
            ..putRepoIssue(issue(7, 'Moorings drift'))
            ..putRepoIssue(issue(8, 'Light the pier'));
          await harbor.put([
            HarborPull(
              61,
              title: 'Tighten the moorings',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              body: 'Fixes #7',
              into: 'next',
              linked: const ['harbor-dev/harbor#8'],
            ),
          ], updated: updated);
          final events = await harbor.lookAt(61);
          await until(
            () => closesIn(events).isNotEmpty,
            what: 'the issue PR #61 closes',
          );

          expect(closesIn(events), ['#8 Light the pier, open']);
        },
      );

      test(
        'Given PR #61, "Fixes #7", its project\'s pull requests read, its review opened once, '
        'and the server started again with GitHub out of reach, '
        'when a device looks at its review, '
        'then its first word of the review names #7.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          harbor.putIssue(issue(7, 'Moorings drift'), modified: opened);
          await harbor.put([pull('Fixes #7')], updated: updated);
          await harbor.readOnce();
          final page = await harbor.world.reviews.openPull(
            harbor.projectId,
            61,
          );
          await harbor.lookAt(61);
          await harbor.github.close();
          await harbor.restart();

          final events = await harbor.world.reviewViewing(page.id!);

          expect(closesIn(events.take(1)), ['#7 Moorings drift, open']);
        },
      );

      test(
        'Given a chat\'s branch, whose commit says "Fixes #7", '
        'when a device looks at its review, '
        'then it names no issue, as only a PR closes one.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final (:pageId, repository: _) = await branchReview(
            world,
            branch: 'moorings',
            message: 'fix: Tighten the moorings\n\nFixes #7',
            base: {'lib/dock.dart': 'dock\n'},
            head: {'lib/dock.dart': 'moor\n'},
          );

          final events = await world.reviewViewing(pageId);

          expect(events.first.closes, isNull);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
