import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import 'support/fake_github.dart' show gitHubTime;
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// A project's PRs view, read from GitHub (S556; github.md, *PR lanes and
/// a project's PRs*; the GitHub page's Collaborators): each open PR's
/// lane, review load, CI, tag, issues and pin, as the server streams them
/// (`pullRequests.watch`), from harbor-dev/harbor on a fake GitHub with
/// made-up PRs.
void main() {
  withServerpod('A project\'s PRs', (sessionBuilder, _) {
    final opened = DateTime.utc(2026, 12, 9, 9);
    final updated = DateTime.utc(2026, 12, 10, 8);

    /// The row of PR [number] among [events]' rows.
    PullRequestRow rowOf(List<PullRequestEvent> events, int number) =>
        rowsHeld(events)[number]!;

    /// Once [events] told PR [number]'s row again, past the [told] times
    /// they had.
    Future<void> toldAgain(
      List<PullRequestEvent> events,
      int number, {
      required int told,
    }) => until(
      () => events.where((event) => event.row?.number == number).length > told,
      what: '#$number told again',
    );

    /// How many times [events] told PR [number]'s row as it changed or
    /// came.
    int toldOf(List<PullRequestEvent> events, int number) =>
        events.where((event) => event.row?.number == number).length;

    group(
      'Given harbor\'s open PRs #11 by mira, a MEMBER, '
      'and #12 by tove, a CONTRIBUTOR, '
      'and #13 by dependabot[bot], a CONTRIBUTOR, '
      'and #14 by Copilot, a CONTRIBUTOR, '
      'when the view watches them,',
      () {
        late List<PullRequestEvent> events;

        setUpAll(() async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
            HarborPull(
              12,
              title: 'Light the pier',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
            HarborPull(
              13,
              title: 'Bump tide from 2.1.0 to 2.2.0',
              author: 'dependabot[bot]',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
            HarborPull(
              14,
              title: 'Chart the buoys',
              author: 'Copilot',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test('then mira\'s #11 stands in Collaborators, as a MEMBER\'s.', () {
          expect(rowOf(events, 11).lane, PullRequestLane.collaborators);
        });

        test(
          'then dependabot\'s #13 stands in Collaborators, as dependabot starts on the list.',
          () {
            expect(
              (rowOf(events, 13).lane, rowOf(events, 13).dependabot),
              (PullRequestLane.collaborators, true),
            );
          },
        );

        test('then tove\'s #12 stands in Community, as a CONTRIBUTOR\'s.', () {
          expect(rowOf(events, 12).lane, PullRequestLane.community);
        });

        test(
          'then Copilot\'s #14 stands in Community, following its association.',
          () {
            expect(rowOf(events, 14).lane, PullRequestLane.community);
          },
        );
      },
    );

    test(
      'Given harbor\'s open PRs #11 by mira, a MEMBER, '
      'and #15 by rhea, an OWNER, all by its collaborators, '
      'when the view watches them, '
      'then none stands in Community, which tells the view it has no lanes.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferries',
            author: 'mira',
            association: 'MEMBER',
            at: opened,
          ),
          HarborPull(
            15,
            title: 'Paint the lighthouse',
            author: 'rhea',
            association: 'OWNER',
            at: opened,
          ),
        ], updated: updated);

        final events = await harbor.watch();

        expect(
          {for (final row in rowsHeld(events).values) row.number: row.lane},
          {
            11: PullRequestLane.collaborators,
            15: PullRequestLane.collaborators,
          },
        );
      },
    );

    group(
      'Given the view watching harbor\'s open PRs #11 by mira, a MEMBER, '
      'and #12 by tove, a CONTRIBUTOR, '
      'and #13 by dependabot[bot], a CONTRIBUTOR,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
            HarborPull(
              12,
              title: 'Light the pier',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
            HarborPull(
              13,
              title: 'Bump tide from 2.1.0 to 2.2.0',
              author: 'dependabot[bot]',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test('when you add tove to the Collaborators list, '
            'then tove\'s #12 moves to Collaborators.', () async {
          final told = toldOf(events, 12);
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'tove');
          await toldAgain(events, 12, told: told);

          expect(rowOf(events, 12).lane, PullRequestLane.collaborators);
        });

        test(
          'when you add Tove, in another case than its author\'s, '
          'then tove\'s #12 moves to Collaborators, as GitHub reads logins in any case.',
          () async {
            final told = toldOf(events, 12);
            await harbor.world.reviews.addCollaborator(
              harbor.projectId,
              'Tove',
            );
            await toldAgain(events, 12, told: told);

            expect(rowOf(events, 12).lane, PullRequestLane.collaborators);
          },
        );

        test('when you add tove and then take tove off the list, '
            'then tove\'s #12 goes back to Community.', () async {
          final told = toldOf(events, 12);
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'tove');
          await harbor.world.reviews.removeCollaborator(
            harbor.projectId,
            'tove',
          );
          await toldAgain(events, 12, told: told + 1);

          expect(
            [
              for (final event in events)
                if (event.row case PullRequestRow(number: 12, :final lane))
                  lane,
            ],
            [
              PullRequestLane.community,
              PullRequestLane.collaborators,
              PullRequestLane.community,
            ],
          );
        });

        test('when you take mira, a member from GitHub, off the list, '
            'then mira\'s #11 moves to Community.', () async {
          final told = toldOf(events, 11);
          await harbor.world.reviews.removeCollaborator(
            harbor.projectId,
            'mira',
          );
          await toldAgain(events, 11, told: told);

          expect(rowOf(events, 11).lane, PullRequestLane.community);
        });

        test('when you take mira off the list and add mira again, '
            'then mira\'s #11 stands in Collaborators again.', () async {
          final told = toldOf(events, 11);
          await harbor.world.reviews.removeCollaborator(
            harbor.projectId,
            'mira',
          );
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'mira');
          await toldAgain(events, 11, told: told + 1);

          expect(rowOf(events, 11).lane, PullRequestLane.collaborators);
        });

        test('when you take dependabot off the list, '
            'then its #13 moves to Community.', () async {
          final told = toldOf(events, 13);
          await harbor.world.reviews.removeCollaborator(
            harbor.projectId,
            'dependabot[bot]',
          );
          await toldAgain(events, 13, told: told);

          expect(rowOf(events, 13).lane, PullRequestLane.community);
        });

        test(
          'when you add "tove pier", which no GitHub login reads, '
          'then it\'s refused as invalid, and #12 stays in Community.',
          () async {
            final failure = await harbor.world.reviews
                .addCollaborator(harbor.projectId, 'tove pier')
                .then<Object>((_) => 'added', onError: (Object e) => e);

            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.invalid,
              ),
            );
            expect(rowOf(events, 12).lane, PullRequestLane.community);
          },
        );
      },
    );

    group(
      'Given harbor\'s open PRs #11 by mira, a MEMBER, '
      'and #12 by tove, a CONTRIBUTOR, '
      'and #13 by dependabot[bot], a CONTRIBUTOR, '
      'and its Collaborators list watched with no PRs view open, read from GitHub,',
      () {
        late HarborPulls harbor;
        late List<CollaboratorsEvent> lists;

        /// Each login of [lists]' last list, and where it stands.
        List<(String, CollaboratorPlace)> listedIn(
          List<CollaboratorsEvent> lists,
        ) => [
          for (final collaborator in lists.last.collaborators!)
            (collaborator.login, collaborator.place),
        ];

        /// Once [lists] told the list again, past the [told] times they had.
        Future<void> listedAgain(
          List<CollaboratorsEvent> lists, {
          required int told,
        }) => until(() => lists.length > told, what: 'the list told again');

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
            HarborPull(
              12,
              title: 'Light the pier',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
            HarborPull(
              13,
              title: 'Bump tide from 2.1.0 to 2.2.0',
              author: 'dependabot[bot]',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
          ], updated: updated);
          lists = await harbor.watchList();
          await until(
            () => lists.last.collaborators!.any(
              (collaborator) =>
                  collaborator.place == CollaboratorPlace.fromGitHub,
            ),
            what: 'harbor\'s PRs read',
          );
        });

        test(
          'then the list holds mira under From GitHub, and dependabot under Added by you, as it starts there.',
          () {
            expect(listedIn(lists), [
              ('mira', CollaboratorPlace.fromGitHub),
              ('dependabot[bot]', CollaboratorPlace.added),
            ]);
          },
        );

        test('then each row shows the avatar of its login\'s PR.', () {
          expect(
            [
              for (final collaborator in lists.last.collaborators!)
                collaborator.avatarUrl,
            ],
            [
              'https://avatars.example/mira',
              'https://avatars.example/dependabot[bot]',
            ],
          );
        });

        test('when you add wren, who has no open PR, '
            'then wren\'s row shows wren\'s picture on GitHub.', () async {
          final listed = lists.length;
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'wren');
          await listedAgain(lists, told: listed);

          expect(
            lists.last.collaborators!.last,
            isA<Collaborator>()
                .having((row) => row.login, 'login', 'wren')
                .having(
                  (row) => row.avatarUrl,
                  'avatarUrl',
                  'https://github.com/wren.png',
                ),
          );
        });

        test('when you add tove, '
            'then tove comes under Added by you, after dependabot.', () async {
          final listed = lists.length;
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'tove');
          await listedAgain(lists, told: listed);

          expect(listedIn(lists), [
            ('mira', CollaboratorPlace.fromGitHub),
            ('dependabot[bot]', CollaboratorPlace.added),
            ('tove', CollaboratorPlace.added),
          ]);
        });

        test('when you add sam, your own login, '
            'then sam\'s row is marked as yours, and no other.', () async {
          final listed = lists.length;
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'sam');
          await listedAgain(lists, told: listed);

          expect(
            [
              for (final collaborator in lists.last.collaborators!)
                if (collaborator.you) collaborator.login,
            ],
            ['sam'],
          );
        });

        test('when you take mira off the list, '
            'then mira leaves it, and dependabot stays.', () async {
          final listed = lists.length;
          await harbor.world.reviews.removeCollaborator(
            harbor.projectId,
            'mira',
          );
          await listedAgain(lists, told: listed);

          expect(listedIn(lists), [
            ('dependabot[bot]', CollaboratorPlace.added),
          ]);
        });

        test(
          'when you take mira off the list and add mira again, '
          'then mira stands under Added by you, after dependabot.',
          () async {
            final listed = lists.length;
            await harbor.world.reviews.removeCollaborator(
              harbor.projectId,
              'mira',
            );
            await harbor.world.reviews.addCollaborator(
              harbor.projectId,
              'mira',
            );
            await listedAgain(lists, told: listed + 1);

            expect(listedIn(lists), [
              ('dependabot[bot]', CollaboratorPlace.added),
              ('mira', CollaboratorPlace.added),
            ]);
          },
        );

        test('when you take dependabot off the list, '
            'then the list holds mira alone.', () async {
          final listed = lists.length;
          await harbor.world.reviews.removeCollaborator(
            harbor.projectId,
            'dependabot[bot]',
          );
          await listedAgain(lists, told: listed);

          expect(listedIn(lists), [('mira', CollaboratorPlace.fromGitHub)]);
        });
      },
    );

    group(
      'Given harbor\'s open PRs by mira, #21 writing lib/dock.dart\'s 3 lines and lib/tide.json\'s 5, '
      'and #22 writing the same and a .gitattributes marking lib/tide.json linguist-generated, '
      'and #23 writing lib/charts.csv\'s 40 lines, which GitHub left uncounted, '
      'when the view watches them,',
      () {
        late List<PullRequestEvent> events;

        setUpAll(() async {
          final harbor = await harborPulls(sessionBuilder);
          const dock = 'one\ntwo\nthree\n';
          const tide = '{\n"low": 1,\n"high": 2,\n"at": 3\n}\n';
          final charts = [for (var at = 1; at <= 40; at++) 'row $at\n'].join();
          await harbor.put([
            HarborPull(
              21,
              title: 'Read the tides',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              writes: {'lib/dock.dart': dock, 'lib/tide.json': tide},
              listed: [
                pullFileShape('lib/dock.dart', added: 3, removed: 1),
                pullFileShape('lib/tide.json', added: 5),
              ],
            ),
            HarborPull(
              22,
              title: 'Read the tides, generated',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              writes: {
                'lib/dock.dart': dock,
                'lib/tide.json': tide,
                '.gitattributes': 'lib/tide.json linguist-generated\n',
              },
              listed: [
                pullFileShape('lib/dock.dart', added: 3, removed: 1),
                pullFileShape('lib/tide.json', added: 5),
                pullFileShape('.gitattributes', added: 1, status: 'added'),
              ],
            ),
            HarborPull(
              23,
              title: 'Chart the harbor',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              writes: {'lib/charts.csv': charts},
              listed: [
                pullFileShape(
                  'lib/charts.csv',
                  status: 'added',
                  uncounted: true,
                ),
              ],
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        /// [row]'s review load: its lines and files, its generated lines,
        /// and whether GitHub left some uncounted.
        (int, int, int, bool) loadOf(PullRequestRow row) =>
            (row.lines, row.files, row.generatedLines, row.uncounted);

        test(
          'then #21 counts 9 lines in 2 files, none generated, all counted.',
          () {
            expect(loadOf(rowOf(events, 21)), (9, 2, 0, false));
          },
        );

        test(
          'then #22 counts 5 lines in 2 files, '
          'and lib/tide.json\'s 5 apart as generated, by its .gitattributes.',
          () {
            expect(loadOf(rowOf(events, 22)), (5, 2, 5, false));
          },
        );

        test(
          'then #23 counts lib/charts.csv\'s 40 lines with git, as GitHub left them uncounted.',
          () {
            expect(loadOf(rowOf(events, 23)), (40, 1, 0, true));
          },
        );
      },
    );

    group(
      'Given harbor\'s open PRs by mira, #31 whose checks build and test passed, with the status ci/docs, '
      'and #32 whose build passed, test failed at 10:05 and lint at 10:02, '
      'and #33 with no checks, '
      'and #34 whose build passed and test still runs, '
      'and #35 whose build passed, nightly cancelled at 10:04 and deploy at 10:01, '
      'and #36 whose lint was cancelled at 10:01 and test failed at 10:05, '
      'when the view watches them,',
      () {
        late List<PullRequestEvent> events;

        setUpAll(() async {
          final harbor = await harborPulls(sessionBuilder);
          final done = DateTime.utc(2026, 12, 10, 10);
          await harbor.put([
            HarborPull(
              31,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [
                checkRunShape('build', conclusion: 'success', completed: done),
                checkRunShape('test', conclusion: 'success', completed: done),
              ],
              statuses: [
                {
                  'context': 'ci/docs',
                  'state': 'success',
                  'updated_at': gitHubTime(done),
                },
              ],
            ),
            HarborPull(
              32,
              title: 'Light the pier',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [
                checkRunShape('build', conclusion: 'success', completed: done),
                checkRunShape(
                  'test',
                  conclusion: 'failure',
                  completed: DateTime.utc(2026, 12, 10, 10, 5),
                ),
                checkRunShape(
                  'lint',
                  conclusion: 'failure',
                  completed: DateTime.utc(2026, 12, 10, 10, 2),
                ),
              ],
            ),
            HarborPull(
              33,
              title: 'Chart the buoys',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
            HarborPull(
              34,
              title: 'Paint the lighthouse',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [
                checkRunShape('build', conclusion: 'success', completed: done),
                checkRunShape('test', status: 'in_progress'),
              ],
            ),
            HarborPull(
              35,
              title: 'Tar the hulls',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [
                checkRunShape('build', conclusion: 'success', completed: done),
                checkRunShape(
                  'nightly',
                  conclusion: 'cancelled',
                  completed: DateTime.utc(2026, 12, 10, 10, 4),
                ),
                checkRunShape(
                  'deploy',
                  conclusion: 'cancelled',
                  completed: DateTime.utc(2026, 12, 10, 10, 1),
                ),
              ],
            ),
            HarborPull(
              36,
              title: 'Splice the ropes',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [
                checkRunShape(
                  'lint',
                  conclusion: 'cancelled',
                  completed: DateTime.utc(2026, 12, 10, 10, 1),
                ),
                checkRunShape(
                  'test',
                  conclusion: 'failure',
                  completed: DateTime.utc(2026, 12, 10, 10, 5),
                ),
              ],
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        /// [row]'s CI: how many checks, how many still run, how many
        /// failed, and the first that failed, else the first cancelled.
        (int, int, int, String?) ciOf(PullRequestRow row) => (
          row.checks,
          row.runningChecks,
          row.failedChecks,
          row.failingCheck,
        );

        test('then #31 reads 3 checks passed.', () {
          expect(ciOf(rowOf(events, 31)), (3, 0, 0, null));
        });

        test(
          'then #32 names lint, the first to fail, with 2 of its 3 failed.',
          () {
            expect(ciOf(rowOf(events, 32)), (3, 0, 2, 'lint'));
          },
        );

        test('then #33 reads no checks.', () {
          expect(ciOf(rowOf(events, 33)), (0, 0, 0, null));
        });

        test(
          'then #34 reads 1 of its 2 checks still running, none failed.',
          () {
            expect(ciOf(rowOf(events, 34)), (2, 1, 0, null));
          },
        );

        test(
          'then #35 names deploy, the first cancelled, with none failed and 2 cancelled (S897).',
          () {
            final row = rowOf(events, 35);

            expect(
              (ciOf(row), row.cancelledChecks),
              ((3, 0, 0, 'deploy'), 2),
            );
          },
        );

        test(
          'then #36 names test, which failed, over lint, cancelled before it (S897).',
          () {
            final row = rowOf(events, 36);

            expect((ciOf(row), row.cancelledChecks), ((2, 0, 1, 'test'), 1));
          },
        );
      },
    );

    group(
      'Given harbor\'s open PRs #61 by you, sam, closing #7 "Moorings drift", open with 3 comments and the label bug, which tove approved, '
      'and #62 by mira, asking you to review it, your review pending, '
      'when the view watches them,',
      () {
        late List<PullRequestEvent> events;

        setUpAll(() async {
          final harbor = await harborPulls(sessionBuilder);
          harbor.github.put(
            '${HarborPulls.api}/issues/7',
            issueShape(
              repository: HarborPulls.repository,
              number: 7,
              title: 'Moorings drift',
              comments: 3,
              labels: ['bug'],
              at: DateTime.utc(2026, 12, 1, 12),
            ),
            modified: updated,
          );
          await harbor.put([
            HarborPull(
              61,
              title: 'Tighten the moorings',
              author: 'sam',
              association: 'OWNER',
              at: opened,
              body: 'Closes #7.',
              timeline: [
                reviewedEvent(
                  id: 610,
                  who: 'tove',
                  at: DateTime.utc(2026, 12, 10, 7),
                  state: 'approved',
                  body: '',
                  commit: 'c61',
                  repository: HarborPulls.repository,
                  number: 61,
                ),
              ],
            ),
            HarborPull(
              62,
              title: 'Light the pier',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              requested: ['sam'],
              reviews: [
                reviewShape(
                  id: 620,
                  who: 'sam',
                  state: 'PENDING',
                  commit: 'c62',
                ),
              ],
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test('then #61 is yours, and reads Approved · tove.', () {
          final row = rowOf(events, 61);

          expect(
            (row.byYou, row.move, row.onYou),
            (
              true,
              'Approved · tove',
              false,
            ),
          );
        });

        test(
          'then #61 closes #7, open, with its title, 3 comments, the label bug and its age.',
          () {
            expect(
              [
                for (final issue in rowOf(events, 61).closes) issue.toJson(),
              ],
              [
                PullRequestIssue(
                  number: 7,
                  title: 'Moorings drift',
                  open: true,
                  comments: 3,
                  labels: ['bug'],
                  openedAt: DateTime.utc(2026, 12, 1, 12),
                ).toJson(),
              ],
            );
          },
        );

        test(
          'then #62 reads Review requested, your move, your review pending.',
          () {
            final row = rowOf(events, 62);

            expect(
              (row.move, row.onYou, row.reviewPending),
              (
                'Review requested',
                true,
                true,
              ),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PRs #41, #42 and #43 by mira, watched,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([
            for (final (number, title) in [
              (41, 'Moor the ferries'),
              (42, 'Light the pier'),
              (43, 'Chart the buoys'),
            ])
              HarborPull(
                number,
                title: title,
                author: 'mira',
                association: 'MEMBER',
                at: opened,
              ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test('when you pin #43, then #41, '
            'then #43 is pinned first and #41 after it, #42 not.', () async {
          await harbor.world.reviews.pinPullRequest(
            harbor.projectId,
            43,
            pinned: true,
          );
          await harbor.world.reviews.pinPullRequest(
            harbor.projectId,
            41,
            pinned: true,
          );
          await until(
            () =>
                rowOf(events, 41).pin != null && rowOf(events, 43).pin != null,
            what: '#41 and #43 pinned',
          );

          final pins = {
            for (final row in rowsHeld(events).values) row.number: row.pin,
          };
          expect(
            (pins[42], pins[43]! < pins[41]!),
            (null, true),
          );
        });

        test(
          'when you pin #42, and it closes on GitHub and opens again, '
          'then its row comes back unpinned.',
          () async {
            await harbor.world.reviews.pinPullRequest(
              harbor.projectId,
              42,
              pinned: true,
            );
            await until(
              () => rowOf(events, 42).pin != null,
              what: '#42 pinned',
            );
            harbor.close(42, updated: DateTime.utc(2026, 12, 10, 9));
            await until(
              () => !rowsHeld(events).containsKey(42),
              what: '#42 gone',
            );
            await harbor.put([
              HarborPull(
                42,
                title: 'Light the pier',
                author: 'mira',
                association: 'MEMBER',
                at: opened,
              ),
            ], updated: DateTime.utc(2026, 12, 10, 10));
            await until(
              () => rowsHeld(events).containsKey(42),
              what: '#42 back',
            );

            expect(rowOf(events, 42).pin, isNull);
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #51 by mira, its test check still running, '
      'and the view watching it, its PRs read again every 200 ms,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([
            HarborPull(
              51,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [checkRunShape('test', status: 'in_progress')],
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test(
          'when its test passes on GitHub, '
          'then its row reads 1 check passed, as its checks are read again.',
          () async {
            harbor.github.put(
              '${HarborPulls.api}/commits/${harbor.heads[51]}/check-runs'
              '?per_page=100',
              {
                'total_count': 1,
                'check_runs': [
                  checkRunShape(
                    'test',
                    conclusion: 'success',
                    completed: DateTime.utc(2026, 12, 10, 9),
                  ),
                ],
              },
              modified: DateTime.utc(2026, 12, 10, 9),
            );
            await until(
              () => rowOf(events, 51).runningChecks == 0,
              what: '#51\'s test done',
            );

            final row = rowOf(events, 51);
            expect(
              (row.checks, row.runningChecks, row.failedChecks),
              (1, 0, 0),
            );
          },
        );

        test(
          'when GitHub cancels that check, '
          'then its row names it, with none failed and 1 cancelled, as its checks are read again (S897).',
          () async {
            harbor.putRuns(51, [
              checkRunShape(
                'test',
                conclusion: 'cancelled',
                completed: DateTime.utc(2026, 12, 10, 9),
              ),
            ], updated: DateTime.utc(2026, 12, 10, 9));
            await until(
              () => rowOf(events, 51).runningChecks == 0,
              what: '#51\'s test done',
            );

            final row = rowOf(events, 51);
            expect(
              (row.failedChecks, row.cancelledChecks, row.failingCheck),
              (0, 1, 'test'),
            );
          },
        );

        test(
          'when the poll reads what moved again, #51 unchanged, '
          'then #51\'s parts aren\'t read again.',
          () async {
            final asked = harbor.github.pullsAsked('PullChecks').length;
            await until(
              () => harbor.github.pullsAsked('PullChecks').length >= asked + 2,
              what: 'two more readings',
            );

            expect(harbor.github.pullsAsked('PullParts'), [
              [51],
            ]);
          },
        );

        test('when #52 opens on GitHub, then its row comes.', () async {
          await harbor.put([
            HarborPull(
              52,
              title: 'Light the pier',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
            ),
          ], updated: DateTime.utc(2026, 12, 10, 9));
          await until(
            () => rowsHeld(events).containsKey(52),
            what: '#52\'s row',
          );

          expect(rowOf(events, 52).title, 'Light the pier');
        });
      },
    );
    group(
      'Given harbor\'s open PR #53 by mira, with no checks yet on its head, '
      'and the view watching it, its PRs read again every 200 ms,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([
            HarborPull(
              53,
              title: 'Light the pier',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test(
          'when its test starts on GitHub, its PR list unchanged, '
          'then its row reads 1 check, running.',
          () async {
            harbor.github.put(
              '${HarborPulls.api}/commits/${harbor.heads[53]}/check-runs'
              '?per_page=100',
              {
                'total_count': 1,
                'check_runs': [checkRunShape('test', status: 'in_progress')],
              },
              modified: DateTime.utc(2026, 12, 10, 9),
            );
            await until(
              () => rowOf(events, 53).checks == 1,
              what: '#53\'s test read',
            );

            final row = rowOf(events, 53);
            expect((row.checks, row.runningChecks), (1, 1));
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #54 by mira, its test passed, '
      'and the view watching it, its PRs read again every 200 ms,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([
            HarborPull(
              54,
              title: 'Light the pier',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              runs: [
                checkRunShape(
                  'test',
                  conclusion: 'success',
                  completed: DateTime.utc(2026, 12, 10, 8),
                ),
              ],
            ),
          ], updated: updated);
          events = await harbor.watch();
        });

        test(
          'when its test runs again on GitHub, its PR list unchanged, '
          'then its row reads 1 check, running.',
          () async {
            harbor.github.put(
              '${HarborPulls.api}/commits/${harbor.heads[54]}/check-runs'
              '?per_page=100',
              {
                'total_count': 1,
                'check_runs': [checkRunShape('test', status: 'in_progress')],
              },
              modified: DateTime.utc(2026, 12, 10, 9),
            );
            await until(
              () => rowOf(events, 54).runningChecks == 1,
              what: '#54\'s test running again',
            );

            final row = rowOf(events, 54);
            expect((row.checks, row.runningChecks), (1, 1));
          },
        );
      },
    );

    test(
      'Given harbor\'s open PR #73 by tove, whose .gitattributes marks its 2 lines of dock-model.txt as generated, '
      'and its head missing from GitHub\'s repository as the view first reads it, '
      'and its PRs read again every 300 ms, '
      'when its head comes back there, its PR list unchanged, '
      'then its row counts dock-model.txt\'s 2 lines as generated.',
      () async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 300),
        );
        await harbor.put([
          HarborPull(
            73,
            title: 'Update the dock model',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: opened,
            writes: const {
              '.gitattributes': 'dock-model.txt linguist-generated\n',
              'dock-model.txt': 'dock one\ndock two\n',
            },
          ),
        ], updated: updated);
        await gitIn(harbor.bare, ['update-ref', '-d', 'refs/pull/73/head']);
        final events = await harbor.watch();
        await gitIn(harbor.bare, [
          'update-ref',
          'refs/pull/73/head',
          harbor.heads[73]!,
        ]);
        await until(
          () => rowOf(events, 73).generatedLines == 2,
          what: '#73 counted with git',
        );

        final row = rowOf(events, 73);
        expect((row.lines, row.files, row.generatedLines), (1, 1, 2));
      },
    );

    test(
      'Given harbor with no open PR, its PRs read again every 200 ms, '
      'when a device\'s watch of its PRs ends before its snapshot, '
      'then its list isn\'t read again and again.',
      () async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 200),
        );
        await harbor.put([], updated: updated);
        await harbor.world.reviews
            .pullRequests(harbor.projectId)
            .listen((_) {})
            .cancel();
        final polled =
            await until(
              () => harbor.github.questions('StandingPulls').length >= 2,
              within: absentFor,
              what: 'the list read again after its only watch ended',
            ).then(
              (_) => true,
              onError: (Object error) {
                if (error is TimeoutException) return false;
                throw error;
              },
            );

        expect(polled, isFalse);
      },
    );

    test(
      'Given harbor\'s open PR #11 by mira, and gh signed out of GitHub, '
      'when the view watches its PRs, '
      'then the watch fails with the server\'s refusal, saying gh has no login.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferries',
            author: 'mira',
            association: 'MEMBER',
            at: opened,
          ),
        ], updated: updated);
        await harbor.gh.setToken(null);
        final refused = Completer<Object>();
        final watching = harbor.world.reviews
            .pullRequests(harbor.projectId)
            .listen((_) {}, onError: refused.complete);
        addTearDown(watching.cancel);
        final error = await untilDone(refused.future, 'the watch refused');

        expect(
          error,
          isA<AgentException>()
              .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
              .having(
                (error) => error.message,
                'message',
                'GitHub can\'t read project ${harbor.projectId}\'s PRs: gh '
                    'has no login for github.com (no oauth token found for '
                    'github.com): run `gh auth login`',
              ),
        );
      },
    );

    test(
      'Given harbor\'s open PR #11 by mira, GitHub answering the first read of its list with a 503, '
      'and its PRs read again every 200 ms, '
      'when the view watches its PRs, '
      'then the watch reads #11 at the next poll, with no refusal.',
      () async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 200),
        );
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferries',
            author: 'mira',
            association: 'MEMBER',
            at: opened,
          ),
        ], updated: updated);
        harbor.github.answerNext(
          503,
          path: '/graphql#StandingPulls',
          body: {'message': 'Temporarily unavailable'},
        );
        final events = <PullRequestEvent>[];
        final errors = <Object>[];
        final watching = harbor.world.reviews
            .pullRequests(harbor.projectId)
            .listen(events.add, onError: errors.add);
        addTearDown(watching.cancel);
        await until(
          () =>
              errors.isNotEmpty ||
              events.any((event) => event.kind == PullRequestEventKind.read),
          what: 'the watch to read or fail',
        );

        expect(
          harbor.github.questions('StandingPulls').length,
          greaterThanOrEqualTo(2),
        );
        expect(errors, isEmpty);
        expect(rowsHeld(events).keys, [11]);
      },
    );

    test(
      'Given harbor\'s open PRs #74 by tove, pinned, #75 by tove, its test passed, and #77 by tove, its test passed, '
      'and the view watching them, its PRs read again every 250 ms, '
      'when #74 closes on GitHub and #77\'s test runs again, while GitHub stops each question of checks that asks #75, '
      'then #74\'s row and its pin go, #77 reads its test running, and #75 stays, its test passed.',
      () async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 250),
        );
        await harbor.put([
          HarborPull(
            74,
            title: 'Light the pier',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: opened,
          ),
          HarborPull(
            75,
            title: 'Check the buoys',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: opened,
            runs: [
              checkRunShape(
                'test',
                conclusion: 'success',
                completed: DateTime.utc(2026, 12, 10, 8),
              ),
            ],
          ),
          HarborPull(
            77,
            title: 'Paint the bollards',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: opened,
            runs: [
              checkRunShape(
                'test',
                conclusion: 'success',
                completed: DateTime.utc(2026, 12, 10, 8),
              ),
            ],
          ),
        ], updated: updated);
        final events = await harbor.watch();
        await harbor.world.reviews.pinPullRequest(
          harbor.projectId,
          74,
          pinned: true,
        );
        await until(
          () => rowsHeld(events)[74]?.pin != null,
          what: '#74 pinned',
        );
        harbor.github.stops = (name, pulls) =>
            name == 'PullChecks' && pulls.contains(75);
        int askedAlone(int number) => harbor.github
            .pullsAsked('PullChecks')
            .where((pulls) => pulls.length == 1 && pulls.single == number)
            .length;
        harbor.close(74, updated: updated.add(const Duration(hours: 1)));
        harbor.github.put(
          '${HarborPulls.api}/commits/${harbor.heads[77]}/check-runs'
          '?per_page=100',
          {
            'total_count': 1,
            'check_runs': [checkRunShape('test', status: 'in_progress')],
          },
          modified: DateTime.utc(2026, 12, 10, 9),
        );
        await until(
          () => askedAlone(75) >= 2 && askedAlone(77) >= 2,
          what: 'two readings after #74 closed, #75\'s checks refused',
        );
        final pins = await PullRequestPin.db.find(
          sessionBuilder.build(),
          where: (t) => t.projectId.equals(harbor.projectId),
        );

        final rows = rowsHeld(events);
        expect(rows.keys, unorderedEquals([75, 77]));
        expect(pins, isEmpty);
        expect(
          [
            for (final number in [75, 77])
              (rows[number]?.checks, rows[number]?.runningChecks),
          ],
          [(1, 0), (1, 1)],
        );
      },
    );

    test(
      'Given harbor\'s open PR #76 by tove, closing issue #7, open, the view watching it, '
      'and its PRs read again every 200 ms, '
      'when #7 closes on GitHub, with 2 comments and the label done, #76 unchanged, '
      'then #76\'s card reads #7 closed, with 2 comments and the label done.',
      () async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 200),
        );
        const issue = '${HarborPulls.api}/issues/7';
        harbor.github.put(
          issue,
          issueShape(
            repository: HarborPulls.repository,
            number: 7,
            title: 'Provide moorings',
            at: opened,
          ),
          modified: opened,
        );
        await harbor.put([
          HarborPull(
            76,
            title: 'Provide moorings',
            author: 'tove',
            association: 'CONTRIBUTOR',
            body: 'Closes #7',
            at: opened,
          ),
        ], updated: updated);
        final events = await harbor.watch();
        final was = rowOf(events, 76).closes.single.open;
        harbor.github.put(
          issue,
          issueShape(
            repository: HarborPulls.repository,
            number: 7,
            title: 'Provide moorings',
            state: 'closed',
            comments: 2,
            labels: ['done'],
            at: opened,
          ),
          modified: updated.add(const Duration(hours: 1)),
        );
        await until(
          () => !rowOf(events, 76).closes.single.open,
          what: '#7 read closed on #76',
        );

        final card = rowOf(events, 76).closes.single;
        expect(
          [was, card.open, card.comments, card.labels],
          [
            true,
            false,
            2,
            ['done'],
          ],
        );
      },
    );

    test(
      'Given harbor\'s open PR #76 by tove, closing issue #7, open, its test passed, and your review on it pending, '
      'and a view that read it and left, '
      'when #76 is renamed on GitHub, its test running again and your review submitted, '
      'and GitHub answers the next question of its parts with a 503, '
      'and the view opens it twice more, '
      'then the second reading shows #76 as last read, '
      'and the third renamed, its test running and your review no longer pending.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        const issue = '${HarborPulls.api}/issues/7';
        harbor.github.put(
          issue,
          issueShape(
            repository: HarborPulls.repository,
            number: 7,
            title: 'Provide moorings',
            at: opened,
          ),
          modified: opened,
        );
        await harbor.put([
          HarborPull(
            76,
            title: 'Moor the boats',
            author: 'tove',
            association: 'CONTRIBUTOR',
            body: 'Closes #7',
            at: opened,
            runs: [
              checkRunShape(
                'test',
                conclusion: 'success',
                completed: DateTime.utc(2026, 12, 10, 8),
              ),
            ],
            reviews: [
              reviewShape(id: 760, who: 'sam', state: 'PENDING', commit: 'c76'),
            ],
          ),
        ], updated: updated);
        final first = rowOf(await harbor.readOnce(), 76);
        await harbor.put([
          HarborPull(
            76,
            title: 'Moor the boats at the new pier',
            author: 'tove',
            association: 'CONTRIBUTOR',
            body: 'Closes #7',
            at: opened,
            runs: [checkRunShape('test', status: 'in_progress')],
            reviews: [
              reviewShape(
                id: 760,
                who: 'sam',
                state: 'COMMENTED',
                commit: 'c76',
              ),
            ],
          ),
        ], updated: updated.add(const Duration(hours: 1)));
        harbor.github.answerNext(
          503,
          path: '/graphql#PullParts',
          body: {'message': 'Temporarily unavailable'},
        );

        final second = rowOf(await harbor.readOnce(), 76);
        final third = rowOf(await harbor.readOnce(), 76);

        expect(
          [
            for (final row in [first, second, third])
              [
                row.title,
                [for (final card in row.closes) (card.number, card.open)],
                (row.checks, row.runningChecks),
                row.reviewPending,
              ],
          ],
          [
            [
              'Moor the boats',
              [(7, true)],
              (1, 0),
              true,
            ],
            [
              'Moor the boats',
              [(7, true)],
              (1, 0),
              true,
            ],
            [
              'Moor the boats at the new pier',
              [(7, true)],
              (1, 1),
              false,
            ],
          ],
        );
      },
    );

    group(
      'Given harbor\'s open PR #11 by mira, asking you for a review, '
      'and GitHub answering the first read of your login with a 403, ',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              requested: ['sam'],
              at: opened,
            ),
          ], updated: updated);
          harbor.github.answerNext(
            403,
            path: '/user',
            body: {'message': 'Forbidden'},
          );
        });

        test(
          'when the view watches its PRs, '
          'then its first reading shows #11 as Waiting on sam, not your move, with no refusal.',
          () async {
            final events = <PullRequestEvent>[];
            final errors = <Object>[];
            final watching = harbor.world.reviews
                .pullRequests(harbor.projectId)
                .listen(events.add, onError: errors.add);
            addTearDown(watching.cancel);
            await until(
              () =>
                  errors.isNotEmpty ||
                  events.any(
                    (event) => event.kind == PullRequestEventKind.read,
                  ),
              what: 'the watch to read or fail',
            );

            final row = rowsHeld(events)[11];
            expect(errors, isEmpty);
            expect([row?.move, row?.onYou], ['Waiting on sam', false]);
          },
        );

        test(
          'when the view opens its PRs twice, your login read the second time, '
          'then the second reading shows #11 as Review requested, your move.',
          () async {
            await harbor.readOnce();
            final second = rowOf(await harbor.readOnce(), 11);

            expect(
              [second.move, second.onYou],
              ['Review requested', true],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #11 by mira, a MEMBER, '
      'and your fork sam/harbor of it, with no open PR, its folder\'s remote fork, '
      'and a device that watches harbor\'s PRs,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
          ], updated: updated);
          await harbor.addFork('sam/harbor', remote: 'fork', updated: updated);
          events = await harbor.watch();
        });

        test(
          'when you pick your fork sam/harbor, '
          'then the watch is sent sam/harbor\'s snapshot, with no PR, that GitHub was reached, and then read, with none of harbor\'s.',
          () async {
            final before = events.length;
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            await until(
              () => events
                  .skip(before)
                  .any((event) => event.kind == PullRequestEventKind.read),
              what: 'sam/harbor\'s PRs read',
            );

            expect(
              [
                for (final event in events.skip(before))
                  (event.kind, event.repository, event.rows?.length),
              ],
              [
                (PullRequestEventKind.snapshot, 'sam/harbor', 0),
                (PullRequestEventKind.reach, null, null),
                (PullRequestEventKind.read, null, null),
              ],
            );
          },
        );

        test(
          'when you pick your fork sam/harbor, and then harbor-dev/harbor again, '
          'then the watch holds #11 again once read.',
          () async {
            final before = events.length;
            int readsSince() => events
                .skip(before)
                .where((event) => event.kind == PullRequestEventKind.read)
                .length;
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            await until(
              () => readsSince() == 1,
              what: 'sam/harbor\'s PRs read',
            );
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              HarborPulls.repository,
            );
            await until(() => readsSince() == 2, what: 'harbor\'s PRs read');

            expect(rowsHeld(events).keys, [11]);
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #11 by mira, a MEMBER, '
      'and your fork sam/harbor of it, with no open PR, its folder\'s remote fork, '
      'and a device whose first read of harbor\'s PRs is still under way, '
      'when you pick sam/harbor, and harbor\'s PRs come only then,',
      () {
        late List<PullRequestEvent> events;

        setUpAll(() async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
          ], updated: updated);
          await harbor.addFork('sam/harbor', remote: 'fork', updated: updated);
          final come = Completer<void>();
          harbor.github
            ..holdsOnly = ((path) => path == '/graphql#PullParts')
            ..holdsAnswers = come.future;
          events = await harbor.follow();
          await until(
            () => harbor.github.questions('PullParts').isNotEmpty,
            what: 'harbor\'s PRs asked for',
          );

          await harbor.world.projects.pickGitHub(
            harbor.projectId,
            'sam/harbor',
          );
          come.complete();
          await until(
            () =>
                events.any((event) => event.kind == PullRequestEventKind.read),
            what: 'sam/harbor\'s PRs read',
          );
        });

        test(
          'then the device is sent harbor-dev/harbor\'s snapshot, sam/harbor\'s, that GitHub was reached, and read, with none of harbor\'s PRs.',
          () {
            expect(
              [
                for (final event in events)
                  (event.kind, event.repository, event.rows?.length),
              ],
              [
                (PullRequestEventKind.snapshot, 'harbor-dev/harbor', 0),
                (PullRequestEventKind.snapshot, 'sam/harbor', 0),
                (PullRequestEventKind.reach, null, null),
                (PullRequestEventKind.read, null, null),
              ],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #11 by mira, a MEMBER, '
      'and your fork sam/harbor of it, with no open PR, its folder\'s remote fork, '
      'and your pick of sam/harbor, whose PRs are still being read for a device, '
      'when a second device opens the project\'s PRs, and sam/harbor\'s come only then,',
      () {
        late List<PullRequestEvent> second;

        setUpAll(() async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
          ], updated: updated);
          await harbor.addFork('sam/harbor', remote: 'fork', updated: updated);
          await harbor.watch();
          final asked = harbor.github.questions('StandingPulls').length;
          final come = Completer<void>();
          harbor.github
            ..holdsOnly = ((path) => path == '/graphql#StandingPulls')
            ..holdsAnswers = come.future;
          await harbor.world.projects.pickGitHub(
            harbor.projectId,
            'sam/harbor',
          );
          await until(
            () => harbor.github.questions('StandingPulls').length > asked,
            what: 'sam/harbor\'s PRs asked for',
          );

          second = await harbor.follow();
          come.complete();
          await until(
            () =>
                second.any((event) => event.kind == PullRequestEventKind.read),
            what: 'sam/harbor\'s PRs read',
          );
        });

        test(
          'then the second is sent sam/harbor\'s snapshot, with no PR, that GitHub was reached, and read once.',
          () {
            expect(
              [
                for (final event in second)
                  (event.kind, event.repository, event.rows?.length),
              ],
              [
                (PullRequestEventKind.snapshot, 'sam/harbor', 0),
                (PullRequestEventKind.reach, null, null),
                (PullRequestEventKind.read, null, null),
              ],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #11 by mira, whose review holds your comment, a draft, '
      'and your fork sam/harbor of it, its folder\'s remote fork, with its own open PR #11 by tove,',
      () {
        late HarborPulls harbor;

        /// Picks [repository] for the project, until [events] say its PRs
        /// are read.
        Future<void> pick(
          String repository,
          List<PullRequestEvent> events,
        ) async {
          final before = events.length;
          await harbor.world.projects.pickGitHub(harbor.projectId, repository);
          await until(
            () => events
                .skip(before)
                .any((event) => event.kind == PullRequestEventKind.read),
            what: '$repository\'s PRs read',
          );
        }

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.addFork('sam/harbor', remote: 'fork', updated: updated);
          await harbor.put(
            [
              HarborPull(
                11,
                title: 'Light the fork\'s pier',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: opened,
              ),
            ],
            updated: updated,
            repository: 'sam/harbor',
          );
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
          ], updated: updated);
          final review = await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          );
          await harbor.world.reviews.commentOnLines(
            review.id!,
            'lib/dock.dart:1',
            harbor.heads[11],
            'Moor it at the pier',
          );
        });

        test(
          'when a device watches harbor\'s PRs, and you pick sam/harbor, '
          'then sam/harbor\'s #11 reads no review pending.',
          () async {
            final events = await harbor.watch();
            await pick('sam/harbor', events);

            final row = rowOf(events, 11);
            expect((row.author, row.reviewPending), ('tove', false));
          },
        );

        test(
          'when you pick sam/harbor, a device watches its PRs, and you pick harbor-dev/harbor again, '
          'then harbor\'s #11 reads your review pending.',
          () async {
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            final events = await harbor.watch();
            await pick(HarborPulls.repository, events);

            final row = rowOf(events, 11);
            expect((row.author, row.reviewPending), ('mira', true));
          },
        );
      },
    );

    test(
      'Given harbor\'s open PR #11 by mira, your fork sam/harbor of it, its folder\'s remote fork, and a device that watches harbor\'s PRs, '
      'when you pick sam/harbor, whose PRs GitHub answers 404 "Not Found", '
      'then the watch is sent sam/harbor\'s snapshot, with no PR, and ends refused in GitHub\'s words.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferries',
            author: 'mira',
            association: 'MEMBER',
            at: opened,
          ),
        ], updated: updated);
        await harbor.addFork('sam/harbor', remote: 'fork', updated: updated);
        final told = <String?>[];
        var read = false;
        var ended = false;
        final watching = harbor.world.reviews
            .pullRequests(harbor.projectId)
            .listen(
              (event) {
                if (event.kind == PullRequestEventKind.read) read = true;
                if (event.kind == PullRequestEventKind.snapshot) {
                  told.add('${event.repository}: ${event.rows!.length}');
                }
              },
              onError: (Object error) =>
                  told.add((error as AgentException).message),
              onDone: () => ended = true,
            );
        addTearDown(watching.cancel);
        await until(() => read, what: 'harbor\'s PRs read');

        harbor.github.answerNext(
          404,
          path: '/graphql#StandingPulls',
          body: {'message': 'Not Found'},
        );
        await harbor.world.projects.pickGitHub(harbor.projectId, 'sam/harbor');
        await until(() => ended, what: 'the watch\'s end');

        expect(told, [
          'harbor-dev/harbor: 0',
          'sam/harbor: 0',
          startsWith('GitHub can\'t read project ${harbor.projectId}\'s PRs: '),
        ]);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
