import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// What the readings of a project's open PRs ask GitHub (S720; github.md,
/// *Reads and refresh*): by what moved, never by how many stand still, many
/// PRs a question, and never the last fifth of GitHub's hour. GitHub is a
/// fake signed in as sam, you, with made-up PRs, that counts each hour as
/// GitHub does.
void main() {
  withServerpod(
    'What a project\'s PRs ask of GitHub',
    (sessionBuilder, _) {
      const api = HarborPulls.api;
      final opened = DateTime.utc(2026, 12, 9, 9);
      final updated = DateTime.utc(2026, 12, 10, 8);
      final later = DateTime.utc(2026, 12, 11, 8);

      /// PR [number], [title], by tove, a CONTRIBUTOR (mechanics only).
      HarborPull byTove(
        int number,
        String title, {
        String? body,
        List<Map<String, Object?>> runs = const [],
        List<Map<String, Object?>> timeline = const [],
        List<Map<String, Object?>>? listed,
      }) => HarborPull(
        number,
        title: title,
        author: 'tove',
        association: 'CONTRIBUTOR',
        at: opened,
        body: body,
        runs: runs,
        timeline: timeline,
        listed: listed,
      );

      /// The titles of the rows [events] hold, by their PRs' numbers.
      Map<int, String> titlesHeld(Iterable<PullRequestEvent> events) => {
        for (final row in rowsHeld(events).values) row.number: row.title,
      };

      /// Waits for [harbor]'s next reading to begin, and gives how many
      /// requests GitHub had by then, its own the last, and what each hour
      /// had left: GitHub holds its ask of what moved meanwhile, so nothing
      /// of it nor of the reading before is under way.
      Future<({int requests, int calls, int points})> nextReading(
        HarborPulls harbor,
      ) async {
        final github = harbor.github;
        final asked = github.requests.length;
        final held = Completer<void>();
        bool asksWhatMoved(String path) =>
            path.startsWith('$api/issues?state=all&');
        github
          ..holdsOnly = asksWhatMoved
          ..holdsAnswers = held.future;
        await until(
          () => github.requests
              .skip(asked)
              .any((request) => asksWhatMoved(request.path)),
          what: 'the next reading of harbor\'s PRs',
        );
        final had = (
          requests: github.requests.length,
          calls: github.remaining,
          points: github.points,
        );
        github
          ..holdsOnly = null
          ..holdsAnswers = null;
        held.complete();
        return had;
      }

      group(
        'Given harbor\'s 500 open PRs, read, and read again every second, '
        'when a reading finds nothing moved, '
        'and #250 is renamed on GitHub, and a reading finds that,',
        () {
          late List<String> asked;
          late ({int calls, int points}) spent;
          late List<List<int>> read;
          late String title;

          setUpAll(() async {
            final harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(seconds: 1),
            );
            await harbor.putMany([
              for (var number = 1; number <= 500; number++) number,
            ], updated: updated);
            final events = await harbor.watch();
            // The first ask of what moved holds no answer of GitHub's yet to
            // be unchanged from: it counts, and those after it don't.
            await nextReading(harbor);
            final before = await nextReading(harbor);
            final after = await nextReading(harbor);
            asked = [
              for (final request
                  in harbor.github.requests
                      .take(after.requests - 1)
                      .skip(before.requests - 1))
                request.method,
            ];
            spent = (
              calls: before.calls - after.calls,
              points: before.points - after.points,
            );
            harbor.rename(250, 'Mend the north pier', updated: later);
            await until(
              () => titlesHeld(events)[250] != 'Mend pier 250',
              what: '#250 renamed',
            );
            read = harbor.github.pullsAsked('PullParts', past: after.requests);
            title = titlesHeld(events)[250]!;
          });

          test(
            'then the first made one call of REST\'s and asked one question.',
            () {
              expect(asked, ['GET', 'POST']);
            },
          );

          test(
            'then the first spent none of REST\'s hour, as GitHub answers it unchanged, and 2 points of GraphQL\'s.',
            () {
              expect(spent, (calls: 0, points: 2));
            },
          );

          test('then the second asked the parts of #250 alone.', () {
            expect(read, [
              [250],
            ]);
          });

          test('then the view has #250\'s new name.', () {
            expect(title, 'Mend the north pier');
          });
        },
      );

      group(
        'Given harbor\'s 250 open PRs, their test passed, read, and read again every 300 ms, '
        'when three readings go by, '
        'and #137\'s test runs again on GitHub, the PR standing still, and then fails,',
        () {
          late List<List<int>> asked;
          late PullRequestRow running;
          late PullRequestRow done;

          setUpAll(() async {
            final harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 300),
            );
            await harbor.putMany([
              for (var number = 1; number <= 250; number++) number,
            ], updated: updated);
            final events = await harbor.watch();
            final past = (await nextReading(harbor)).requests;
            for (var reading = 0; reading < 3; reading++) {
              await nextReading(harbor);
            }
            asked = harbor.github.pullsAsked('PullChecks', past: past);
            harbor.putRuns(137, [
              checkRunShape('test', status: 'in_progress'),
            ], updated: later);
            await until(
              () => rowsHeld(events)[137]!.runningChecks == 1,
              what: '#137\'s test running',
            );
            running = rowsHeld(events)[137]!;
            harbor.putRuns(137, [
              checkRunShape('test', conclusion: 'failure', completed: later),
            ], updated: later);
            await until(
              () => rowsHeld(events)[137]!.runningChecks == 0,
              what: '#137\'s test done',
            );
            done = rowsHeld(events)[137]!;
          });

          test('then each PR\'s checks were asked, 100 PRs a reading.', () {
            expect(
              [
                asked.expand((pulls) => pulls).toSet().length,
                for (final pulls in asked) pulls.length,
              ],
              [250, 100, 100, 100],
            );
          });

          test('then its row says that it runs.', () {
            expect((running.checks, running.failedChecks), (1, 0));
          });

          test('then its row says that it failed, by its name.', () {
            expect((done.failedChecks, done.failingCheck), (1, 'test'));
          });
        },
      );

      group(
        'Given harbor\'s 60 open PRs, never read, and the answer to the second question about their parts lost on its way, '
        'when the view opens, and reads them again a second later,',
        () {
          late HarborPulls harbor;
          late int told;
          late bool? reached;
          late List<PullRequestEvent> events;

          setUpAll(() async {
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(seconds: 1),
            );
            await harbor.putMany([
              for (var number = 1; number <= 60; number++) number,
            ], updated: updated);
            harbor.github.loseNextAnswer(
              '/graphql#PullParts',
              taken: false,
              after: 1,
            );
            events = await harbor.follow();
            await until(
              () => events.any(
                (event) => event.kind == PullRequestEventKind.reach,
              ),
              what: 'the first reading\'s end',
            );
            told = rowsHeld(events).length;
            reached = pullReachHeld(events).reached;
            await until(
              () => pullReachHeld(events).reached ?? false,
              what: 'the next reading\'s end',
            );
          });

          test(
            'then the first reading told the 25 of its first question, GitHub out of reach.',
            () {
              expect((told, reached), (25, false));
            },
          );

          test('then the next asked for the other 35 alone.', () {
            final parts = harbor.github.pullsAsked('PullParts');

            final next = parts.skip(2);
            expect(
              [
                for (final pulls in next) pulls.length,
                next.expand((pulls) => pulls).any(parts.first.contains),
              ],
              [25, 10, false],
            );
          });

          test('then the view holds all 60.', () {
            expect(rowsHeld(events), hasLength(60));
          });
        },
      );

      group(
        'Given harbor\'s open PRs #11, #12, #13 and #14, never read, #13 too large for GitHub to answer for, '
        'when the view opens and reads them,',
        () {
          late HarborPulls harbor;
          late List<PullRequestEvent> events;

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
            );
            await harbor.put([
              byTove(11, 'Moor the ferries'),
              byTove(12, 'Light the pier'),
              byTove(13, 'Chart the buoys'),
              byTove(14, 'Paint the bollards'),
            ], updated: updated);
            harbor.github.stops = (name, pulls) =>
                name == 'PullParts' && pulls.contains(13);
            events = await harbor.watch();
          });

          test('then it holds the other three, GitHub reached.', () {
            expect(
              [rowsHeld(events).keys.toSet(), pullReachHeld(events).reached],
              [
                {11, 12, 14},
                true,
              ],
            );
          });

          test('then #13 comes once GitHub gives it.', () async {
            harbor.github.stops = null;
            await until(
              () => rowsHeld(events).containsKey(13),
              what: '#13\'s row',
            );

            expect(titlesHeld(events)[13], 'Chart the buoys');
          });
        },
      );

      group(
        'Given harbor\'s open PR #11 and its issue #5, #11 read at 12:00 with a fifth of GraphQL\'s hour left on GitHub, until 12:30, and #11 renamed since,',
        () {
          late HarborPulls harbor;
          late DateTime clock;
          late List<PullRequestEvent> events;
          late DateTime readAt;
          late int asked;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 24, 12);
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
              gitHubNow: () => clock,
            );
            await harbor.put([
              byTove(11, 'Moor the ferries'),
            ], updated: updated);
            harbor
              ..putIssue(
                issueShape(
                  repository: HarborPulls.repository,
                  number: 5,
                  title: 'Moorings drift',
                  at: opened,
                  author: 'mira',
                ),
                modified: opened,
              )
              ..github.points = 1002
              ..github.pointsReset = DateTime.utc(2026, 12, 24, 12, 30);
            events = await harbor.watch();
            readAt = pullReachHeld(events).readAt!;
            await harbor.put([
              byTove(11, 'Moor the ferries by the pier'),
            ], updated: later);
            await until(
              () => pullReachHeld(events).reached == false,
              what: 'a reading that waits',
            );
            asked = harbor.github.requestsOf('/graphql').length;
          });

          test(
            'when more readings are due, '
            'then the view holds #11 as it was, GitHub out of reach since that reading, with no question asked.',
            () async {
              final told = events.length;
              await until(
                () => events.length >= told + 3,
                what: 'three more readings that wait',
              );

              final reach = pullReachHeld(events);
              expect(
                [
                  titlesHeld(events),
                  reach.reached,
                  !reach.readAt!.isBefore(readAt),
                  harbor.github.requestsOf('/graphql').length - asked,
                ],
                [
                  {11: 'Moor the ferries'},
                  false,
                  true,
                  0,
                ],
              );
            },
          );

          test('when you open #5\'s glance, then it reads.', () async {
            final glances = await harbor.watchIssue(5);

            expect(glances.single.title, 'Moorings drift');
          });

          test(
            'when the hour starts again at 12:30, and nobody presses anything, '
            'then the view tells #11 renamed.',
            () async {
              harbor.github
                ..points = 5000
                ..pointsReset = DateTime.utc(2026, 12, 24, 13, 30);
              clock = DateTime.utc(2026, 12, 24, 12, 30);
              await until(
                () =>
                    titlesHeld(events)[11] == 'Moor the ferries by the pier' &&
                    pullReachHeld(events).reached!,
                what: '#11 renamed, GitHub reached',
              );

              expect(titlesHeld(events), {11: 'Moor the ferries by the pier'});
            },
          );
        },
      );

      test(
        'Given harbor\'s open PR #11, read, and read again every 200 ms, '
        'when #12 opens, and GitHub never lists it among what moved, '
        'then its row comes, as GitHub counts one more PR open than the view holds.',
        () async {
          final harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([byTove(11, 'Moor the ferries')], updated: updated);
          final events = await harbor.watch();
          // Dated before what the copy read last, so that no list of what
          // moved since holds it.
          await harbor.put([byTove(12, 'Light the pier')], updated: opened);
          harbor.rename(11, 'Moor the ferries', updated: updated);
          await until(
            () => rowsHeld(events).containsKey(12),
            what: '#12\'s row',
          );

          expect(titlesHeld(events)[12], 'Light the pier');
        },
      );

      group(
        'Given harbor\'s open PR #11, closing its open issue #5, kept by a server from before that followed no moves, '
        'when the server restarts, and the view opens and reads it,',
        () {
          late HarborPulls harbor;
          late List<PullRequestEvent> events;
          late int past;

          setUpAll(() async {
            harbor = await harborPulls(sessionBuilder);
            harbor.putIssue(
              issueShape(
                repository: HarborPulls.repository,
                number: 5,
                title: 'Moorings drift',
                at: opened,
              ),
              modified: opened,
            );
            await harbor.put([
              byTove(11, 'Moor the ferries', body: 'Closes #5'),
            ], updated: updated);
            await harbor.readOnce();
            final session = sessionBuilder.build();
            final read = await IssueCopyRead.db.findFirstRow(
              session,
              where: (t) => t.repository.equals(HarborPulls.repository),
            );
            await IssueCopyRead.db.updateRow(
              session,
              read!.copyWith(pullsSince: null),
            );
            harbor.putIssue(
              issueShape(
                repository: HarborPulls.repository,
                number: 5,
                title: 'Moorings drift at night',
                at: opened,
              ),
              modified: later,
            );
            await harbor.restart();
            past = harbor.github.requests.length;
            events = await harbor.readOnce();
          });

          test('then no part of #11 is read again.', () {
            expect(harbor.github.pullsAsked('PullParts', past: past), isEmpty);
          });

          test('then its card has #5\'s title now.', () {
            expect(
              [for (final card in rowsHeld(events)[11]!.closes) card.title],
              ['Moorings drift at night'],
            );
          });
        },
      );

      test(
        'Given harbor\'s open PRs #11 and #12, "build" running on both, read again every 200 ms, '
        'when a device looks at #11\'s review, '
        'then the lanes ask #12\'s checks, and leave #11\'s to its review.',
        () async {
          final harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 200),
          );
          await harbor.put([
            for (final (number, title) in [
              (11, 'Moor the ferries'),
              (12, 'Light the pier'),
            ])
              byTove(
                number,
                title,
                runs: [checkRunShape('build', status: 'in_progress')],
              ),
          ], updated: updated);
          await harbor.watch();
          await harbor.lookAt(11);
          final past = (await nextReading(harbor)).requests;
          await nextReading(harbor);

          expect(harbor.github.pullsAsked('PullChecks', past: past), [
            [12],
          ]);
        },
      );

      group(
        'Given harbor\'s open PR #11 by tove, which you reviewed before its last push, and 100 people commented on since, '
        'and #12 with 101 files of a line each, '
        'and #13 with a check of each of 21 apps failed, the last app\'s "Tide tables" first, '
        'when the view reads them,',
        () {
          late Map<int, PullRequestRow> rows;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              byTove(
                11,
                'Moor the ferries',
                timeline: [
                  reviewedEvent(
                    id: 110,
                    who: 'sam',
                    at: DateTime.utc(2026, 12, 9, 10),
                    state: 'changes_requested',
                    body: '',
                    commit: 'c11',
                    repository: HarborPulls.repository,
                    number: 11,
                  ),
                  for (var id = 0; id < 100; id++)
                    commentedEvent(
                      id: id,
                      who: 'reader-$id',
                      at: DateTime.utc(2026, 12, 9, 11, id ~/ 60, id % 60),
                      body: 'Me too.',
                      repository: HarborPulls.repository,
                      number: 11,
                    ),
                ],
              ),
              byTove(
                12,
                'Light the pier',
                listed: [
                  for (var file = 0; file < 101; file++)
                    pullFileShape('lib/light_$file.dart', added: 1),
                ],
              ),
              byTove(
                13,
                'Chart the buoys',
                runs: [
                  for (var app = 1; app <= 21; app++)
                    checkRunShape(
                      app == 21 ? 'Tide tables' : 'Check $app',
                      id: app,
                      conclusion: 'failure',
                      completed: DateTime.utc(2026, 12, 9, 12, 21 - app),
                      app: 'app-$app',
                    ),
                ],
              ),
            ], updated: updated);
            rows = rowsHeld(await harbor.watch());
          });

          test('then #11 says it was updated since your review.', () {
            expect(rows[11]!.move, 'Updated since your review');
          });

          test('then #12 counts all 101 files.', () {
            expect((rows[12]!.files, rows[12]!.lines), (101, 101));
          });

          test(
            'then #13 names "Tide tables", the first of its 21 to fail.',
            () {
              expect(
                (rows[13]!.failedChecks, rows[13]!.failingCheck),
                (21, 'Tide tables'),
              );
            },
          );
        },
      );

      group(
        'Given harbor\'s open PR #11 by Copilot, which Copilot\'s reviewer commented on, and #12 by dependabot, '
        'when the view reads them,',
        () {
          late Map<int, PullRequestRow> rows;

          setUpAll(() async {
            final harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferries',
                author: 'Copilot',
                association: 'CONTRIBUTOR',
                at: opened,
                timeline: [
                  reviewedEvent(
                    id: 110,
                    who: 'Copilot',
                    at: DateTime.utc(2026, 12, 9, 10),
                    state: 'commented',
                    body: '',
                    commit: 'c11',
                    repository: HarborPulls.repository,
                    number: 11,
                  ),
                ],
              ),
              HarborPull(
                12,
                title: 'Bump the tide tables',
                author: 'dependabot[bot]',
                association: 'CONTRIBUTOR',
                at: opened,
              ),
            ], updated: updated);
            rows = rowsHeld(await harbor.watch());
          });

          test('then #11 is Copilot\'s, with no reviewer.', () {
            expect(
              (rows[11]!.author, rows[11]!.move),
              ('Copilot', 'No reviewer'),
            );
          });

          test('then #12 is dependabot\'s, among the upgrades.', () {
            expect(
              (rows[12]!.author, rows[12]!.dependabot),
              ('dependabot[bot]', true),
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
