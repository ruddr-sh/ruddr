import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// A project's open PRs as the server's copy keeps them (S672; github.md,
/// *PR lanes and a project's PRs*, *Reads and refresh*): shown at once after
/// a restart, before GitHub answers, then read again behind that, only what
/// moved; standing while GitHub is out of reach, with since when; and one
/// repository's, whichever project reads it. GitHub is a fake signed in as
/// sam, you, with made-up PRs.
void main() {
  withServerpod(
    'A project\'s PRs in the server\'s copy',
    (sessionBuilder, _) {
      const api = HarborPulls.api;
      final opened = DateTime.utc(2026, 12, 9, 9);
      final updated = DateTime.utc(2026, 12, 10, 8);
      final later = DateTime.utc(2026, 12, 11, 8);

      /// PR [number], [title], by tove, a CONTRIBUTOR (mechanics only).
      HarborPull byTove(int number, String title) => HarborPull(
        number,
        title: title,
        author: 'tove',
        association: 'CONTRIBUTOR',
        at: opened,
      );

      /// The titles of the rows [events] hold, by their PRs' numbers.
      Map<int, String> titlesHeld(Iterable<PullRequestEvent> events) => {
        for (final row in rowsHeld(events).values) row.number: row.title,
      };

      /// The PRs whose parts, their timelines, reviews and files, were asked
      /// of [harbor]'s GitHub past its first [asked] requests.
      Set<int> partsRead(HarborPulls harbor, int asked) => {
        for (final pulls in harbor.github.pullsAsked(
          'PullParts',
          past: asked,
        ))
          ...pulls,
      };

      /// What the log says of a first reading of [harbor]'s PRs, how long it
      /// took apart.
      List<String> firstReadings(HarborPulls harbor) => [
        for (final line in harbor.world.logLines)
          if (line.contains('first reading'))
            line.replaceFirst(RegExp(r'took \d+\.\d s'), 'took a while'),
      ];

      group(
        'Given harbor\'s open PRs #11, #12 and #13, read before the server restarted, '
        'and since then #11 closed, #12 renamed and #14 opened on GitHub, '
        'when the view opens while GitHub is slow to answer, and GitHub then answers,',
        () {
          late HarborPulls harbor;
          late List<PullRequestEvent> before;
          late List<PullRequestEvent> shown;
          late List<PullRequestEvent> events;
          late Set<int> read;
          late int calls;

          setUpAll(() async {
            harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              byTove(11, 'Moor the ferries'),
              byTove(12, 'Light the pier'),
              byTove(13, 'Chart the buoys'),
            ], updated: updated);
            before = await harbor.readOnce();
            harbor.close(11, updated: later);
            await harbor.put([
              byTove(12, 'Light the pier at night'),
              byTove(14, 'Paint the bollards'),
            ], updated: later);
            await harbor.restart();
            final had = harbor.github.requests.length;
            final held = harbor.holdGitHub();
            events = await harbor.watchShown();
            await until(
              () => harbor.github.requests.length > had,
              what: 'the reading GitHub holds',
            );
            shown = [...events];
            held.complete();
            await until(() => readHeld(events), what: 'harbor\'s PRs read');
            read = partsRead(harbor, had);
            calls = harbor.github.requests.length - had;
          });

          test(
            'then it shows #11, #12 and #13 as last read, before GitHub answers.',
            () {
              expect(
                [titlesHeld(shown), readHeld(shown)],
                [
                  {
                    11: 'Moor the ferries',
                    12: 'Light the pier',
                    13: 'Chart the buoys',
                  },
                  false,
                ],
              );
            },
          );

          test('then it shows since when those rows stand.', () {
            expect(shown.single.readAt, pullReachHeld(before).readAt!);
          });

          test(
            'then #11 goes, #12 has its new name, #13 stays and #14 comes, once GitHub answers.',
            () {
              expect(titlesHeld(events), {
                12: 'Light the pier at night',
                13: 'Chart the buoys',
                14: 'Paint the bollards',
              });
            },
          );

          test(
            'then #12 and #14 have their timelines, reviews and files read, and #13, unchanged, none of them.',
            () {
              expect(read, {12, 14});
            },
          );

          test(
            'then the log says how long the reading took, its calls to GitHub, none failed, and the 3 PRs open.',
            () {
              expect(
                firstReadings(harbor).last,
                'project ${harbor.projectId}\'s PRs: first reading took a while, '
                '$calls calls to GitHub, 0 failed, 3 open',
              );
            },
          );
        },
      );

      group(
        'Given harbor\'s open PRs #11 and #12, read, '
        'and read again once #11 closed and #12\'s test failed, '
        'when the server restarts, and the view opens while GitHub is slow to answer,',
        () {
          late Map<int, PullRequestRow> shown;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              byTove(11, 'Moor the ferries'),
              byTove(12, 'Light the pier'),
            ], updated: updated);
            await harbor.readOnce();
            harbor
              ..close(11, updated: later)
              ..github.put(
                '$api/commits/${harbor.heads[12]}/check-runs?per_page=100',
                {
                  'total_count': 1,
                  'check_runs': [
                    checkRunShape(
                      'test',
                      conclusion: 'failure',
                      completed: later,
                    ),
                  ],
                },
                modified: later,
              );
            await harbor.readOnce();
            await harbor.restart();
            harbor.holdGitHub();
            shown = rowsHeld(await harbor.watchShown());
          });

          test('then it shows #12 alone.', () {
            expect(shown.keys, [12]);
          });

          test('then #12 names its test, failed.', () {
            expect(
              (shown[12]!.failedChecks, shown[12]!.failingCheck),
              (
                1,
                'test',
              ),
            );
          });
        },
      );

      group(
        'Given harbor\'s open PR #11, never read, '
        'when the view opens while GitHub is slow to answer, and GitHub then answers,',
        () {
          late List<PullRequestEvent> shown;
          late List<PullRequestEvent> events;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              byTove(11, 'Moor the ferries'),
            ], updated: updated);
            final held = harbor.holdGitHub();
            events = await harbor.watchShown();
            await until(
              () => harbor.github.requests.isNotEmpty,
              what: 'the reading GitHub holds',
            );
            shown = [...events];
            held.complete();
            await until(() => readHeld(events), what: 'harbor\'s PRs read');
          });

          test(
            'then it has no row and no time they were read, not said to be read, before GitHub answers.',
            () {
              expect(
                [titlesHeld(shown), shown.single.readAt, readHeld(shown)],
                [<int, String>{}, null, false],
              );
            },
          );

          test('then it has #11 once its reading ends.', () {
            expect(titlesHeld(events), {11: 'Moor the ferries'});
          });
        },
      );

      test(
        'Given harbor\'s open PR #11, never read, its PRs read again every 200 ms, '
        'and GitHub answering the first read of their list with a 503, '
        'when the view opens and its first reading ends, '
        'then the log counts every call since it opened, with 1 failed.',
        () async {
          final harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([byTove(11, 'Moor the ferries')], updated: updated);
          harbor.github.answerNext(
            503,
            path: '/graphql#StandingPulls',
            body: {'message': 'Temporarily unavailable'},
          );
          var calls = 0;
          final events = <PullRequestEvent>[];
          final watching = harbor.world.reviews
              .pullRequests(harbor.projectId)
              .listen((event) {
                events.add(event);
                if (event.kind == PullRequestEventKind.read) {
                  calls = harbor.github.requests.length;
                }
              });
          addTearDown(watching.cancel);
          await until(() => readHeld(events), what: 'harbor\'s PRs read');

          expect(firstReadings(harbor), [
            'project ${harbor.projectId}\'s PRs: first reading took a while, '
                '$calls calls to GitHub, 1 failed, 1 open',
          ]);
        },
      );

      group(
        'Given harbor\'s open PR #11, read before the server restarted, its PRs read again every 200 ms, '
        'and GitHub out of reach since,',
        () {
          late HarborPulls harbor;
          late List<PullRequestEvent> before;

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
            );
            await harbor.put([
              byTove(11, 'Moor the ferries'),
            ], updated: updated);
            before = await harbor.readOnce();
            harbor.github.remaining = 0;
            await harbor.restart();
          });

          test(
            'when the view opens, '
            'then it shows #11, GitHub out of reach since the copy last matched it, with no reading ended and no refusal.',
            () async {
              final refusals = <Object>[];
              final events = await harbor.watchShown(refusals: refusals);
              await until(
                () => events.any(
                  (event) => event.kind == PullRequestEventKind.reach,
                ),
                what: 'the reading GitHub failed',
              );

              final reach = pullReachHeld(events);
              expect(
                [
                  titlesHeld(events),
                  reach.reached,
                  reach.readAt,
                  readHeld(events),
                  refusals,
                ],
                [
                  {11: 'Moor the ferries'},
                  false,
                  pullReachHeld(before).readAt!,
                  false,
                  <Object>[],
                ],
              );
            },
          );

          test(
            'when the view opens, and GitHub is back by a later reading, '
            'then it\'s told GitHub was reached, its rows of that time, and its reading ended.',
            () async {
              final events = await harbor.watchShown();
              await until(
                () => events.any(
                  (event) => event.kind == PullRequestEventKind.reach,
                ),
                what: 'the reading GitHub failed',
              );
              harbor.github.remaining = 5000;
              await until(() => readHeld(events), what: 'harbor\'s PRs read');

              final reach = pullReachHeld(events);
              expect(
                [
                  reach.reached,
                  reach.readAt!.isAfter(pullReachHeld(before).readAt!),
                  titlesHeld(events),
                ],
                [
                  true,
                  true,
                  {11: 'Moor the ferries'},
                ],
              );
            },
          );
        },
      );

      test(
        'Given harbor\'s open PR #11, read before the server restarted, '
        'and gh signed out of GitHub since, '
        'when the view opens, '
        'then it shows #11, GitHub out of reach, with no refusal.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([byTove(11, 'Moor the ferries')], updated: updated);
          await harbor.readOnce();
          await harbor.gh.setToken(null);
          await harbor.restart();
          final refusals = <Object>[];
          final events = await harbor.watchShown(refusals: refusals);
          await until(
            () =>
                refusals.isNotEmpty ||
                events.any((event) => event.kind == PullRequestEventKind.reach),
            what: 'the watch told GitHub\'s reach, or refused',
          );

          expect(refusals, isEmpty);
          expect(titlesHeld(events), {11: 'Moor the ferries'});
          expect(pullReachHeld(events).reached, isFalse);
        },
      );

      test(
        'Given harbor\'s open PR #11, read before the server restarted, '
        'and none of GraphQL\'s hour left on GitHub since, '
        'when the view opens, which reads what moved and not #11\'s checks, '
        'then it\'s told GitHub is out of reach since the reading before.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([byTove(11, 'Moor the ferries')], updated: updated);
          final before = await harbor.readOnce();
          await harbor.restart();
          final had = harbor.github.answered.length;
          harbor.github.points = 0;
          final events = await harbor.readOnce();

          final reach = pullReachHeld(events);
          expect(
            [
              for (final answer in harbor.github.answered.skip(had))
                if (answer.method == 'GET') answer.path,
            ],
            [startsWith('$api/issues?state=all&'), '/user'],
          );
          expect(
            (reach.reached, reach.readAt),
            (false, pullReachHeld(before).readAt!),
          );
        },
      );

      group(
        'Given harbor\'s open PRs #11 by you, sam, and #12 by mira, asking your review, both read before the server restarted, '
        'and GitHub refusing your login since, '
        'when the view opens and its reading ends,',
        () {
          late List<PullRequestEvent> events;
          late bool askedLogin;
          late Set<int> read;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferries',
                author: 'sam',
                association: 'OWNER',
                at: opened,
              ),
              HarborPull(
                12,
                title: 'Light the pier',
                author: 'mira',
                association: 'MEMBER',
                requested: ['sam'],
                at: opened,
              ),
            ], updated: updated);
            await harbor.readOnce();
            await harbor.restart();
            harbor.github.answerNext(
              403,
              path: '/user',
              body: {'message': 'Forbidden'},
            );
            final had = harbor.github.requests.length;
            events = await harbor.readOnce();
            askedLogin = harbor.github.requests
                .skip(had)
                .any((request) => request.path == '/user');
            read = partsRead(harbor, had);
          });

          test('then #11 is still yours, and #12 your move.', () {
            final rows = rowsHeld(events);

            expect(
              [
                rows[11]!.byYou,
                (rows[12]!.move, rows[12]!.onYou),
              ],
              [
                true,
                ('Review requested', true),
              ],
            );
          });

          test('then neither is read again as no one\'s.', () {
            expect([askedLogin, read], [true, <int>{}]);
          });
        },
      );

      group(
        'Given the view watching harbor-dev/harbor\'s open PRs #11, pinned, and #12, read again every 200 ms, '
        'and sam/harbor\'s open PR #11 on GitHub, never read, '
        'when the project\'s folder names sam/harbor as its remote,',
        () {
          late List<PullRequestEvent> since;

          setUpAll(() async {
            final harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
            );
            await harbor.put([
              byTove(11, 'Moor the ferries'),
              byTove(12, 'Light the pier'),
            ], updated: updated);
            await harbor.put(
              [byTove(11, 'Sand the deck')],
              updated: updated,
              repository: HarborPulls.other,
            );
            final events = await harbor.watch();
            await harbor.world.reviews.pinPullRequest(
              harbor.projectId,
              11,
              pinned: true,
            );
            await until(
              () => rowsHeld(events)[11]!.pin != null,
              what: '#11 pinned',
            );
            final told = events.length;
            await harbor.remoteNames(HarborPulls.other);
            await until(
              () => events
                  .skip(told)
                  .any((event) => event.kind == PullRequestEventKind.read),
              what: 'sam/harbor\'s PRs read',
            );
            since = [
              ...events.skip(
                events.lastIndexWhere(
                  (event) => event.kind == PullRequestEventKind.snapshot,
                ),
              ),
            ];
          });

          test(
            'then it\'s given sam/harbor\'s rows whole, none yet, in place of the two it had.',
            () {
              expect(
                [since.first.kind, since.first.rows, since.first.readAt],
                [PullRequestEventKind.snapshot, <PullRequestRow>[], null],
              );
            },
          );

          test(
            'then it has sam/harbor\'s #11 alone, not pinned, once that\'s read.',
            () {
              expect(
                [
                  for (final row in rowsHeld(since).values)
                    (row.number, row.title, row.pin),
                ],
                [(11, 'Sand the deck', null)],
              );
            },
          );

          test('then no row of harbor-dev/harbor\'s is told any more.', () {
            expect(
              {for (final event in since) ?event.row?.title},
              {'Sand the deck'},
            );
          });
        },
      );

      group(
        'Given harbor-dev/harbor\'s open PR #11, pinned, read in a view that left, '
        'and sam/harbor\'s open PR #11 on GitHub, never read, '
        'when the project\'s folder names sam/harbor and the view opens and is read, '
        'and it names harbor-dev/harbor again and the view opens while GitHub is slow to answer,',
        () {
          late List<PullRequestEvent> there;
          late List<PullRequestEvent> back;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              byTove(11, 'Moor the ferries'),
            ], updated: updated);
            await harbor.put(
              [byTove(11, 'Sand the deck')],
              updated: updated,
              repository: HarborPulls.other,
            );
            await harbor.readOnce();
            await harbor.world.reviews.pinPullRequest(
              harbor.projectId,
              11,
              pinned: true,
            );
            await harbor.remoteNames(HarborPulls.other);
            there = await harbor.readOnce();
            await harbor.remoteNames(HarborPulls.repository);
            harbor.holdGitHub();
            back = await harbor.watchShown();
          });

          test(
            'then the first opening shows no row before sam/harbor\'s #11 is read.',
            () {
              expect(
                [titlesHeld(there.take(1)), titlesHeld(there)],
                [
                  <int, String>{},
                  {11: 'Sand the deck'},
                ],
              );
            },
          );

          test(
            'then the second shows harbor-dev/harbor\'s #11 as last read, pinned.',
            () {
              expect(
                [
                  for (final row in rowsHeld(back).values)
                    (row.number, row.title, row.pin),
                ],
                [(11, 'Moor the ferries', 1)],
              );
            },
          );
        },
      );

      group(
        'Given harbor\'s open PR #11, read in project harbor, '
        'and project pier on the same repository, never opened, '
        'when pier\'s view opens while GitHub is slow to answer, '
        'and reads #11 renamed there, and the server restarts, '
        'and harbor\'s view opens while GitHub is slow to answer,',
        () {
          late List<PullRequestEvent> pierShown;
          late List<PullRequestEvent> harborShown;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              byTove(11, 'Moor the ferries'),
            ], updated: updated);
            await harbor.readOnce();
            final pier = await harbor.projectOnRepository('pier');
            await harbor.put([
              byTove(11, 'Moor the ferries by the pier'),
            ], updated: later);
            final held = harbor.holdGitHub();
            final events = await harbor.watchShown(project: pier);
            pierShown = [...events];
            held.complete();
            await until(() => readHeld(events), what: 'pier\'s PRs read');
            await harbor.restart();
            harbor.holdGitHub();
            harborShown = await harbor.watchShown();
          });

          test('then pier shows #11 as harbor read it.', () {
            expect(titlesHeld(pierShown), {11: 'Moor the ferries'});
          });

          test('then harbor shows #11 as pier read it.', () {
            expect(titlesHeld(harborShown), {
              11: 'Moor the ferries by the pier',
            });
          });
        },
      );

      test(
        'Given harbor\'s open PR #11 with your review begun on GitHub, read, '
        'and that review deleted there since, #11 standing as it was, '
        'when its review opens and the row says none is pending, and the server restarts, '
        'and the view opens while GitHub is slow to answer, '
        'then #11 still says none is pending.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
              reviews: [
                reviewShape(
                  id: 41,
                  who: 'sam',
                  state: 'PENDING',
                  commit: 'c11',
                ),
              ],
            ),
          ], updated: updated);
          final events = await harbor.watch();
          final was = rowsHeld(events)[11]!.reviewPending;
          harbor.github.putList('$api/pulls/11/reviews', [], modified: later);
          final review = await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          );
          await harbor.world.reviews.postSheet(review.id!);
          await until(
            () => !rowsHeld(events)[11]!.reviewPending,
            what: '#11 told no review pending',
          );
          await harbor.restart();
          harbor.holdGitHub();
          final shown = await harbor.watchShown();

          expect([was, rowsHeld(shown)[11]!.reviewPending], [true, false]);
        },
      );

      test(
        'Given harbor\'s open PR #11, its last commit\'s "build" running, read, '
        'and that check failed on GitHub since, '
        'when a device looks at its review and the row says one failed, and the server restarts, '
        'and the view opens while GitHub is slow to answer, '
        'then #11 still says one failed.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
              runs: [checkRunShape('build', id: 1, status: 'in_progress')],
            ),
          ], updated: updated);
          final events = await harbor.watch();
          final was = rowsHeld(events)[11]!.failedChecks;
          harbor.putRuns(11, [
            checkRunShape(
              'build',
              id: 1,
              conclusion: 'failure',
              completed: later,
            ),
          ], updated: later);
          await harbor.lookAt(11);
          await until(
            () => rowsHeld(events)[11]!.failedChecks == 1,
            what: '#11 told its check failed',
          );
          await harbor.restart();
          harbor.holdGitHub();
          final shown = await harbor.watchShown();

          expect([was, rowsHeld(shown)[11]!.failedChecks], [0, 1]);
        },
      );

      group(
        'Given harbor\'s open PR #11, asking your review, kept by a server of other rules, whose tag for it was "Yours to look at", '
        'when the server restarts and the view opens and is read,',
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
                requested: ['sam'],
                at: opened,
              ),
            ], updated: updated);
            await harbor.readOnce();
            final session = sessionBuilder.build();
            final kept = await PullCopy.db.findFirstRow(
              session,
              where: (t) =>
                  t.repository.equals(HarborPulls.repository) &
                  t.number.equals(11),
            );
            await PullCopy.db.updateRow(
              session,
              kept!.copyWith(move: 'Yours to look at', rules: kept.rules - 1),
            );
            await harbor.restart();
            events = await harbor.readOnce();
          });

          test('then it shows that tag first.', () {
            expect(rowsHeld(events.take(1))[11]!.move, 'Yours to look at');
          });

          test('then its tag reads Review requested, #11 read again.', () {
            expect(rowsHeld(events)[11]!.move, 'Review requested');
          });
        },
      );

      test(
        'Given harbor\'s open PR #11, its last commit\'s "build" cancelled, kept by a server from before S897, which counted none cancelled and named none, '
        'when the server restarts and the view opens and is read, '
        'then #11 names "build", with 1 cancelled.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: opened,
              runs: [
                checkRunShape(
                  'build',
                  conclusion: 'cancelled',
                  completed: opened,
                ),
              ],
            ),
          ], updated: updated);
          await harbor.readOnce();
          final session = sessionBuilder.build();
          final kept = await PullCopy.db.findFirstRow(
            session,
            where: (t) =>
                t.repository.equals(HarborPulls.repository) &
                t.number.equals(11),
          );
          await PullCopy.db.updateRow(
            session,
            kept!.copyWith(cancelledChecks: null, failingCheck: null),
          );
          await harbor.restart();

          final row = rowsHeld(await harbor.readOnce())[11]!;

          expect((row.cancelledChecks, row.failingCheck), (1, 'build'));
        },
      );

      group(
        'Given harbor\'s open PR #11, closing its open issue #5, its PRs read, then its issues, then its PRs again, '
        'when the server restarts with GitHub out of reach, and both views open,',
        () {
          late List<IssuesEvent> issuesRead;
          late List<PullRequestEvent> pullsRead;
          late List<IssuesEvent> issues;
          late List<PullRequestEvent> pulls;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            final five = issueShape(
              repository: HarborPulls.repository,
              number: 5,
              title: 'Moorings drift',
              at: opened,
            );
            harbor
              ..putRepoIssue(five)
              ..putIssue(five, modified: opened);
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferries',
                author: 'tove',
                association: 'CONTRIBUTOR',
                body: 'Closes #5',
                at: opened,
              ),
            ], updated: updated);
            await harbor.readOnce();
            issuesRead = await harbor.watchIssues();
            pullsRead = await harbor.readOnce();
            harbor.github.remaining = 0;
            await harbor.restart();
            issues = await harbor.watchIssues();
            pulls = await harbor.watchShown();
            await until(
              () => pulls.any(
                (event) => event.kind == PullRequestEventKind.reach,
              ),
              what: 'the reading GitHub failed',
            );
          });

          test('then the PRs stand since they were last read.', () {
            final reach = pullReachHeld(pulls);

            expect(
              (reach.reached, reach.readAt),
              (false, pullReachHeld(pullsRead).readAt!),
            );
          });

          test('then the issues stand since they were last read.', () {
            final reach = reachHeld(issues);

            expect(
              (reach.reached, reach.readAt),
              (false, reachHeld(issuesRead).readAt!),
            );
          });

          test('then #5 names #11, which closes it, as it opens.', () {
            expect(issueRowsHeld(issues.take(1))[5]!.pulls, [11]);
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
