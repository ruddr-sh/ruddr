import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/fake_github.dart' show gitHubTime;
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/checks_held.dart';

/// A PR's checks in its review (S698; github-prs/p3 A; github.md, *PR lanes
/// and a project's PRs*): its last commit's check runs and commit statuses,
/// read from GitHub while a device looks at it, told whole once and then by
/// what moved, on harbor-dev/harbor's made-up PRs on a fake GitHub.
void main() {
  withServerpod('A PR\'s checks in its review', (sessionBuilder, _) {
    final opened = DateTime.utc(2026, 12, 9, 9);
    final updated = DateTime.utc(2026, 12, 10, 8);
    final later = DateTime.utc(2026, 12, 10, 12);
    const api = HarborPulls.api;

    /// Harbor with its open PR #41 by mira, its head's check runs [runs]
    /// and commit statuses [statuses], its PRs and their reviews read
    /// again every 200 ms.
    Future<HarborPulls> harborWith({
      List<Map<String, Object?>> runs = const [],
      List<Map<String, Object?>> statuses = const [],
    }) async {
      final harbor = await harborPulls(
        sessionBuilder,
        pullEvery: const Duration(milliseconds: 200),
      );
      await harbor.put([
        HarborPull(
          41,
          title: 'Moor the ferries',
          author: 'mira',
          association: 'MEMBER',
          at: opened,
          runs: runs,
          statuses: statuses,
        ),
      ], updated: updated);
      return harbor;
    }

    group(
      'Given PR #41, whose last commit has "build" passed, '
      'and "App tests" failed at its step "Run the tests", '
      'and "Deploy" skipped, '
      'and "Old build" cancelled, '
      'and "Lint" waiting its turn, '
      'and the commit status "ci/docs" pending, '
      'when a device looks at its review, and its lane is watched,',
      () {
        late HarborPulls harbor;
        late List<ReviewEvent> events;
        late PullRequestRow row;

        setUpAll(() async {
          harbor = await harborWith(
            runs: [
              checkRunShape(
                'build',
                id: 1,
                conclusion: 'success',
                started: DateTime.utc(2026, 12, 10, 9),
                completed: DateTime.utc(2026, 12, 10, 9, 4),
                url:
                    'https://github.com/harbor-dev/harbor/actions/runs/9/job/1',
              ),
              checkRunShape(
                'App tests',
                id: 2,
                conclusion: 'failure',
                started: DateTime.utc(2026, 12, 10, 9),
                completed: DateTime.utc(2026, 12, 10, 9, 6),
              ),
              checkRunShape(
                'Deploy',
                id: 3,
                conclusion: 'skipped',
                completed: DateTime.utc(2026, 12, 10, 9),
              ),
              checkRunShape(
                'Old build',
                id: 4,
                conclusion: 'cancelled',
                completed: DateTime.utc(2026, 12, 10, 9, 1),
              ),
              checkRunShape('Lint', id: 5, status: 'queued'),
            ],
            statuses: [
              {
                'context': 'ci/docs',
                'state': 'pending',
                'target_url': 'https://docs.example.com/builds/7',
                'created_at': gitHubTime(DateTime.utc(2026, 12, 10, 9, 2)),
                'updated_at': gitHubTime(DateTime.utc(2026, 12, 10, 9, 2)),
              },
            ],
          );
          harbor.github.put(
            '$api/actions/jobs/2',
            jobShape(2, {
              'Set up job': 'success',
              'Run the tests': 'failure',
              'Send the report': 'skipped',
            }),
            modified: updated,
          );
          events = await harbor.lookAt(41);
          await until(
            () => checkIn(events, 'App tests').step != null,
            what: 'the step "App tests" failed at',
          );
          row = rowsHeld(await harbor.watch())[41]!;
        });

        test('then each has its state, a cancelled one cancelled (S897).', () {
          expect(
            {
              for (final check in checksHeld(events)!.rows)
                check.name: check.state,
            },
            {
              'build': ReviewChecksState.passed,
              'App tests': ReviewChecksState.failed,
              'Deploy': ReviewChecksState.skipped,
              'Old build': ReviewChecksState.cancelled,
              'Lint': ReviewChecksState.running,
              'ci/docs': ReviewChecksState.running,
            },
          );
        });

        test('then "build" has when it began and ended, and its page.', () {
          final check = checkIn(events, 'build');

          expect(
            (check.startedAt, check.endedAt, check.url),
            (
              DateTime.utc(2026, 12, 10, 9),
              DateTime.utc(2026, 12, 10, 9, 4),
              'https://github.com/harbor-dev/harbor/actions/runs/9/job/1',
            ),
          );
        });

        test('then "Lint" has no beginning yet.', () {
          final check = checkIn(events, 'Lint');

          expect((check.startedAt, check.endedAt), (null, null));
        });

        test('then "ci/docs" has when it was posted, and where it links.', () {
          final check = checkIn(events, 'ci/docs');

          expect(
            (check.startedAt, check.endedAt, check.url),
            (
              DateTime.utc(2026, 12, 10, 9, 2),
              null,
              'https://docs.example.com/builds/7',
            ),
          );
        });

        test('then "App tests" names the step it failed at.', () {
          expect(checkIn(events, 'App tests').step, 'Run the tests');
        });

        test('then they\'re the last commit\'s.', () {
          expect(checksHeld(events)!.head, harbor.heads[41]);
        });

        test('then the review and its lane\'s row count alike.', () {
          final ReviewChecks(
            :checks,
            :runningChecks,
            :failedChecks,
            :cancelledChecks,
            :failingCheck,
          ) = checksHeld(
            events,
          )!;

          expect(
            [
              (
                checks,
                runningChecks,
                failedChecks,
                cancelledChecks,
                failingCheck,
              ),
              (
                row.checks,
                row.runningChecks,
                row.failedChecks,
                row.cancelledChecks,
                row.failingCheck,
              ),
            ],
            [(6, 2, 1, 1, 'App tests'), (6, 2, 1, 1, 'App tests')],
          );
        });
      },
    );

    group(
      'Given PR #41, whose last commit has "build" passed and "App tests" running, '
      'and a device that looks at its review,',
      () {
        final build = checkRunShape(
          'build',
          id: 1,
          conclusion: 'success',
          completed: DateTime.utc(2026, 12, 10, 9),
        );
        late HarborPulls harbor;
        late List<ReviewEvent> events;

        setUp(() async {
          harbor = await harborWith(
            runs: [
              build,
              checkRunShape('App tests', id: 2, status: 'in_progress'),
            ],
          );
          events = await harbor.lookAt(41);
        });

        test(
          'when "App tests" passes, '
          'then the device is told that check alone, with nothing running.',
          () async {
            harbor.putRuns(41, [
              build,
              checkRunShape(
                'App tests',
                id: 2,
                conclusion: 'success',
                completed: DateTime.utc(2026, 12, 10, 9, 6),
              ),
            ], updated: later);
            await until(
              () => events.any((event) => event.checksMove != null),
              what: 'the checks moved',
            );

            final move = events
                .singleWhere((event) => event.checksMove != null)
                .checksMove!;
            expect(
              (
                [for (final row in move.moved) (row.name, row.state)].single,
                move.gone.length,
                move.checks,
                move.runningChecks,
              ),
              (('App tests', ReviewChecksState.passed), 0, 2, 0),
            );
          },
        );

        test(
          'when a second device looks at it, '
          'then its snapshot has both checks.',
          () async {
            final page = await harbor.world.reviews.openPull(
              harbor.projectId,
              41,
            );
            final second = await harbor.world.reviewViewing(page.id!);

            expect(
              {for (final row in second.first.checks!.rows) row.name},
              {'build', 'App tests'},
            );
          },
        );

        test(
          'when GitHub can\'t be reached for a read, and "App tests" fails meanwhile, '
          'then the device is told so once GitHub answers again.',
          () async {
            final path =
                '$api/commits/${harbor.heads[41]}/check-runs?per_page=100';
            harbor.github.answerNext(502, path: path);
            harbor.putRuns(41, [
              build,
              checkRunShape(
                'App tests',
                id: 2,
                conclusion: 'failure',
                completed: DateTime.utc(2026, 12, 10, 9, 6),
              ),
            ], updated: later);
            await until(
              () => events.any((event) => event.checksMove != null),
              what: 'the checks moved',
            );

            expect(
              (
                harbor.github.answered
                    .where((answer) => answer.path == path)
                    .any((answer) => answer.status == 502),
                checksHeld(events)!.failingCheck,
              ),
              (true, 'App tests'),
            );
          },
        );

        test(
          'when a new commit is pushed, with "build" running on it, '
          'then the device is told that commit\'s checks whole.',
          () async {
            final before = harbor.heads[41]!;
            await harbor.put([
              HarborPull(
                41,
                title: 'Moor the ferries tighter',
                author: 'mira',
                association: 'MEMBER',
                at: later,
                writes: const {'lib/dock.dart': 'moor tight\n'},
                runs: [checkRunShape('build', id: 7, status: 'in_progress')],
              ),
            ], updated: later);
            await until(
              () => checksHeld(events)!.head != before,
              what: 'the new commit\'s checks',
            );

            final told = events.lastWhere((event) => event.checks != null);
            expect(
              (
                told.kind,
                told.checks!.head,
                [
                  for (final row in told.checks!.rows) (row.id, row.state),
                ].single,
              ),
              (
                ReviewEventKind.checks,
                harbor.heads[41],
                ('run/7', ReviewChecksState.running),
              ),
            );
          },
        );
      },
    );

    group(
      'Given PR #41, whose last commit has "App tests" failed at its step "Run the tests", with nothing running, '
      'and a device that looks at its review, '
      'when "App tests" runs again on GitHub,',
      () {
        late List<ReviewEvent> events;

        setUpAll(() async {
          final harbor = await harborWith(
            runs: [
              checkRunShape(
                'App tests',
                id: 2,
                conclusion: 'failure',
                completed: DateTime.utc(2026, 12, 10, 9, 6),
              ),
            ],
          );
          harbor.github.put(
            '$api/actions/jobs/2',
            jobShape(2, {'Run the tests': 'failure'}),
            modified: updated,
          );
          events = await harbor.lookAt(41);
          await until(
            () => checkIn(events, 'App tests').step != null,
            what: 'the step "App tests" failed at',
          );

          harbor.putRuns(41, [
            checkRunShape('App tests', id: 9, status: 'in_progress'),
          ], updated: later);
          await until(
            () => checksHeld(events)!.runningChecks == 1,
            what: '"App tests" running again',
          );
        });

        test('then it counts once, running, with none failed.', () {
          final held = checksHeld(events)!;

          expect(
            (held.checks, held.runningChecks, held.failedChecks),
            (1, 1, 0),
          );
        });

        test('then it names no step.', () {
          expect(checkIn(events, 'App tests').step, isNull);
        });
      },
    );

    group(
      'Given PR #41, whose last commit has 481 check runs, 12 of them failed, each a minute after the one before, '
      'when a device looks at its review,',
      () {
        late HarborPulls harbor;
        late List<ReviewEvent> events;

        setUpAll(() async {
          harbor = await harborWith(
            runs: [
              for (var run = 1; run <= 469; run++)
                checkRunShape(
                  'Unit $run',
                  id: run,
                  conclusion: 'success',
                  completed: DateTime.utc(2026, 12, 10, 9),
                ),
              // The last to fail first, as GitHub lists the newest first.
              for (var run = 12; run >= 1; run--)
                checkRunShape(
                  'Failing $run',
                  id: 1000 + run,
                  conclusion: 'failure',
                  completed: DateTime.utc(2026, 12, 10, 10, run),
                ),
            ],
          );
          for (var run = 1; run <= 12; run++) {
            harbor.github.put(
              '$api/actions/jobs/${1000 + run}',
              jobShape(1000 + run, {'Step of $run': 'failure'}),
              modified: updated,
            );
          }
          events = await harbor.lookAt(41);
          await until(
            () => checksHeld(events)!.rows.any((row) => row.step != null),
            what: 'the steps the first failed at',
          );
        });

        test('then the device has all 481.', () {
          final held = checksHeld(events)!;

          expect(
            (held.checks, held.rows.length, held.failedChecks),
            (481, 481, 12),
          );
        });

        test(
          'then the first 10 to fail name their steps, the others none.',
          () {
            expect(
              {
                for (final row in checksHeld(events)!.rows)
                  if (row.state == ReviewChecksState.failed) row.name: row.step,
              },
              {
                'Failing 1': 'Step of 1',
                'Failing 2': 'Step of 2',
                'Failing 3': 'Step of 3',
                'Failing 4': 'Step of 4',
                'Failing 5': 'Step of 5',
                'Failing 6': 'Step of 6',
                'Failing 7': 'Step of 7',
                'Failing 8': 'Step of 8',
                'Failing 9': 'Step of 9',
                'Failing 10': 'Step of 10',
                'Failing 11': null,
                'Failing 12': null,
              },
            );
          },
        );
      },
    );

    group(
      'Given PR #41, whose last commit has "build" passed, '
      'and "App tests" under way, '
      'and "Lint" queued for a machine, '
      'and "Deploy" waiting for the rule of where it deploys, '
      'and "Notes" waiting for another run to end, '
      'and "Report" just asked for, '
      'and the commit status "ci/docs" pending, '
      'when a device looks at its review, and its lane is watched,',
      () {
        late List<ReviewEvent> events;
        late ReviewChecks older;
        late PullRequestRow row;

        setUpAll(() async {
          final harbor = await harborWith(
            runs: [
              checkRunShape(
                'build',
                id: 1,
                conclusion: 'success',
                completed: DateTime.utc(2026, 12, 10, 9),
              ),
              checkRunShape('App tests', id: 2, status: 'in_progress'),
              checkRunShape('Lint', id: 3, status: 'queued'),
              checkRunShape('Deploy', id: 4, status: 'waiting'),
              checkRunShape('Notes', id: 5, status: 'pending'),
              checkRunShape('Report', id: 6, status: 'requested'),
            ],
            statuses: [
              {
                'context': 'ci/docs',
                'state': 'pending',
                'target_url': null,
                'created_at': gitHubTime(DateTime.utc(2026, 12, 10, 9, 2)),
                'updated_at': gitHubTime(DateTime.utc(2026, 12, 10, 9, 2)),
              },
            ],
          );
          events = await harbor.lookAt(41);
          older = checksHeld([
            for (final event in events)
              readWithout({'waits', 'waitingChecks'}, event),
          ])!;
          row = rowsHeld(await harbor.watch())[41]!;
        });

        test('then those that haven\'t begun wait, and no other.', () {
          expect(
            {
              for (final check in checksHeld(events)!.rows)
                check.name: check.waits,
            },
            {
              'build': null,
              'App tests': false,
              'Lint': true,
              'Deploy': true,
              'Notes': true,
              'Report': true,
              'ci/docs': null,
            },
          );
        });

        test(
          'then an app from before S1038 reads each that waits as running, and counts it so.',
          () {
            expect(
              [
                (older.checks, older.runningChecks, older.waitingChecks),
                for (final check in older.rows)
                  (check.name, check.state, check.waits),
              ],
              [
                (7, 6, null),
                ('build', ReviewChecksState.passed, null),
                ('App tests', ReviewChecksState.running, null),
                ('Lint', ReviewChecksState.running, null),
                ('Deploy', ReviewChecksState.running, null),
                ('Notes', ReviewChecksState.running, null),
                ('Report', ReviewChecksState.running, null),
                ('ci/docs', ReviewChecksState.running, null),
              ],
            );
          },
        );

        test('then the review says how many wait of those to go.', () {
          final ReviewChecks(:runningChecks, :waitingChecks) = checksHeld(
            events,
          )!;

          expect((runningChecks, waitingChecks), (6, 4));
        });

        test('then its lane\'s row counts those that wait as to go.', () {
          expect((row.checks, row.runningChecks), (7, 6));
        });
      },
    );

    group(
      'Given PR #41, whose last commit has "Lint" queued for a machine, '
      'and a device that looks at its review,',
      () {
        final begun = DateTime.utc(2026, 12, 10, 9, 5);
        late HarborPulls harbor;
        late List<ReviewEvent> events;

        setUp(() async {
          harbor = await harborWith(
            runs: [checkRunShape('Lint', id: 5, status: 'queued')],
          );
          events = await harbor.lookAt(41);
        });

        test(
          'when a machine takes "Lint", '
          'then the device is told that it runs, since when, and that none waits.',
          () async {
            harbor.putRuns(41, [
              checkRunShape(
                'Lint',
                id: 5,
                status: 'in_progress',
                started: begun,
              ),
            ], updated: later);
            await until(
              () => events.any((event) => event.checksMove != null),
              what: '"Lint" taken',
            );

            final move = events
                .singleWhere((event) => event.checksMove != null)
                .checksMove!;
            final row = move.moved.single;
            expect(
              (
                row.state,
                row.waits,
                row.startedAt,
                move.runningChecks,
                move.waitingChecks,
              ),
              (ReviewChecksState.running, false, begun, 1, 0),
            );
          },
        );

        test(
          'when a machine takes "Lint", and it passes, '
          'then it neither runs nor waits.',
          () async {
            harbor.putRuns(41, [
              checkRunShape(
                'Lint',
                id: 5,
                status: 'in_progress',
                started: begun,
              ),
            ], updated: later);
            await until(
              () => checkIn(events, 'Lint').startedAt != null,
              what: '"Lint" taken',
            );
            harbor.putRuns(41, [
              checkRunShape(
                'Lint',
                id: 5,
                conclusion: 'success',
                started: begun,
                completed: DateTime.utc(2026, 12, 10, 9, 6),
              ),
            ], updated: later.add(const Duration(minutes: 1)));
            await until(
              () => checkIn(events, 'Lint').endedAt != null,
              what: '"Lint" passed',
            );

            final held = checksHeld(events)!;
            expect(
              (
                held.rows.single.state,
                held.rows.single.waits,
                held.runningChecks,
                held.waitingChecks,
              ),
              (ReviewChecksState.passed, null, 0, 0),
            );
          },
        );
      },
    );

    group(
      'Given PR #41, whose last commit has "App tests" failed, '
      'and a device that looks at its review, '
      'when "App tests" is asked again on GitHub,',
      () {
        late ReviewChecks held;
        late ReviewChecksMove older;

        setUpAll(() async {
          final harbor = await harborWith(
            runs: [
              checkRunShape(
                'App tests',
                id: 2,
                conclusion: 'failure',
                completed: DateTime.utc(2026, 12, 10, 9, 6),
              ),
            ],
          );
          final events = await harbor.lookAt(41);

          harbor.putRuns(41, [
            checkRunShape('App tests', id: 9, status: 'queued'),
          ], updated: later);
          await until(
            () => events.any((event) => event.checksMove != null),
            what: '"App tests" asked again',
          );

          held = checksHeld(events)!;
          older = readWithout({
            'waits',
            'waitingChecks',
          }, events.lastWhere((event) => event.checksMove != null)).checksMove!;
        });

        test('then it counts once, waiting, with none failed.', () {
          expect(
            (
              held.rows.single.waits,
              held.checks,
              held.waitingChecks,
              held.failedChecks,
            ),
            (true, 1, 1, 0),
          );
        });

        test(
          'then an app from before S1038 is told that it runs, in place of the one before.',
          () {
            expect(
              (
                older.moved.single.state,
                older.moved.single.waits,
                older.gone.single,
                older.runningChecks,
                older.waitingChecks,
                older.failedChecks,
              ),
              (ReviewChecksState.running, null, 'run/2', 1, null, 0),
            );
          },
        );
      },
    );

    test(
      'Given PR #41, whose last commit has no checks, '
      'when a device looks at its review, '
      'then it\'s told there are none.',
      () async {
        final harbor = await harborWith();

        final events = await harbor.lookAt(41);

        final held = checksHeld(events)!;
        expect((held.checks, held.rows.length), (0, 0));
      },
    );

    test(
      'Given PR #41, whose last commit has "build" running, its review opened and looked at by no device, '
      'when its head is read twice more, '
      'then its checks are never read.',
      () async {
        final harbor = await harborWith(
          runs: [checkRunShape('build', status: 'in_progress')],
        );
        await harbor.world.reviews.openPull(harbor.projectId, 41);
        int headReads() => harbor.github.requestsOf('$api/pulls/41').length;
        final before = headReads();

        await until(
          () => headReads() >= before + 2,
          what: '#41\'s head read twice more',
        );

        expect(harbor.runsReadOf(41), isEmpty);
      },
    );

    test(
      'Given PR #41, whose last commit has "build" running, and the one device that looks at its review, '
      'when the device leaves, and its head is read 5 times more, '
      'then its checks are read no more, but for a read under way as it left.',
      () async {
        final harbor = await harborWith(
          runs: [checkRunShape('build', status: 'in_progress')],
        );
        final page = await harbor.world.reviews.openPull(
          harbor.projectId,
          41,
        );
        final events = <ReviewEvent>[];
        final looking = harbor.world.reviews.get(page.id!).listen(events.add);
        addTearDown(looking.cancel);
        await until(
          () => harbor.runsReadOf(41).length >= 2,
          what: '#41\'s checks read again',
        );
        int headReads() => harbor.github.requestsOf('$api/pulls/41').length;

        await looking.cancel();
        final (heads, runs) = (headReads(), harbor.runsReadOf(41).length);
        await until(
          () => headReads() >= heads + 5,
          what: '#41\'s head read 5 times more',
        );

        expect(harbor.runsReadOf(41).length - runs, lessThanOrEqualTo(1));
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
