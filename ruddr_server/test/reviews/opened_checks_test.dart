import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/asks.dart';
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/refusals.dart';
import '../support/slow_disk.dart';
import '../team/support/team_support.dart';
import 'support/checks_held.dart';
import 'support/mooring_review.dart';

/// A PR's check opened in its review (S970; design page 149): its steps and
/// its log, read from GitHub once and kept with the review until that closes,
/// and how the same check stands on the base branch, on harbor-dev/harbor's
/// made-up PRs on a fake GitHub.
void main() {
  withServerpod(
    'A PR\'s check opened in its review',
    (sessionBuilder, _) {
      final opened = DateTime.utc(2026, 12, 9, 9);
      final updated = DateTime.utc(2026, 12, 10, 8);
      final later = DateTime.utc(2026, 12, 10, 12);
      const api = HarborPulls.api;

      /// Second [second] of the minute the jobs here ran in.
      DateTime at(int second) => DateTime.utc(2026, 12, 10, 9, 0, second);

      /// Harbor with its open PR #41 by mira, which writes [writes], its head's
      /// check runs [runs], its PRs and their reviews read again every 200 ms,
      /// and #41's review's page.
      Future<({HarborPulls harbor, int pageId})> reviewWith(
        List<Map<String, Object?>> runs, {
        Map<String, String> writes = const {'lib/dock.dart': 'moor\n'},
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
            writes: writes,
            runs: runs,
          ),
        ], updated: updated);
        final page = await harbor.world.reviews.openPull(harbor.projectId, 41);
        return (harbor: harbor, pageId: page.id!);
      }

      /// Check run "App tests", job 2, that failed.
      Map<String, Object?> appTests() => checkRunShape(
        'App tests',
        id: 2,
        conclusion: 'failure',
        started: at(0),
        completed: at(6),
      );

      /// Puts job 2 on [harbor]'s GitHub, "App tests", run on PR #41's head as
      /// it is now, ended [conclusion], its one step but GitHub's own, "Run the
      /// tests", ended so too, and its log [written] by that step (mechanics
      /// only).
      void putAppTests(
        HarborPulls harbor, {
        String conclusion = 'failure',
        required List<String> written,
      }) {
        harbor.github.put(
          '$api/actions/jobs/2',
          timedJobShape(
            2,
            name: 'App tests',
            head: harbor.heads[41],
            conclusion: conclusion,
            steps: [
              stepShape(
                1,
                'Set up job',
                started: at(0),
                completed: at(1),
                conclusion: 'success',
              ),
              stepShape(
                2,
                'Run the tests',
                started: at(1),
                completed: at(6),
                conclusion: conclusion,
              ),
            ],
          ),
          modified: updated,
        );
        harbor.putLog(
          2,
          [
            'Current runner version: 2.330.0',
            '##[group]Run dart test',
            '##[endgroup]',
            ...written,
          ].indexed.map((line) {
            final second = line.$1 == 0 ? 0 : 1;
            return '2026-12-10T09:00:0$second.1000000Z ${line.$2}\n';
          }).join(),
        );
      }

      /// Where the log of the check that [events] tell of is, as last told.
      ReviewCheckLogState logIn(List<ReviewCheckEvent> events) =>
          events.last.check!.log.state;

      /// The words of the lines told with [events], and the first one's number.
      (int, List<String>) endIn(List<ReviewCheckEvent> events) {
        final lines = events.map((event) => event.lines).nonNulls.single;
        return (lines.first, [for (final line in lines.lines) line.text]);
      }

      /// The folder review [pageId]'s logs are kept in.
      Directory logsOf(HarborPulls harbor, int pageId) =>
          Directory('${harbor.world.directory}/reviews/checks/$pageId');

      group(
        'Given PR #41, whose "App tests" failed at "Run the tests", '
        'when a device opens that check,',
        () {
          late HarborPulls harbor;
          late List<ReviewCheckEvent> events;

          setUpAll(() async {
            final review = await reviewWith([appTests()]);
            harbor = review.harbor;
            putAppTests(
              harbor,
              written: [
                'the tide came in',
                '##[error]Process completed with exit code 1.',
              ],
            );
            events = await harbor.openCheck(review.pageId, 'run/2');
          });

          test('then it has the job\'s steps, each with its lines.', () {
            expect(
              [
                for (final step in events.first.check!.steps)
                  (step.name, step.state, step.firstLine, step.lastLine),
              ],
              [
                ('Set up job', ReviewChecksState.passed, 1, 1),
                ('Run the tests', ReviewChecksState.failed, 2, 5),
              ],
            );
          });

          test('then its step says when it ran, and what.', () {
            final step = events.first.check!.steps.last;

            expect(
              (step.startedAt, step.endedAt, step.runs),
              (at(1), at(6), 'dart test'),
            );
          });

          test('then its log is kept, whole.', () {
            final log = events.first.check!.log;

            expect(
              (log.state, log.firstLine, log.lastLine, log.missingBytes),
              (ReviewCheckLogState.kept, 1, 5, null),
            );
          });

          test('then it\'s told the failed step\'s lines, to its error.', () {
            expect(
              [
                for (final line in events.first.lines!.lines)
                  (line.mark, line.text),
              ],
              [
                (ReviewCheckMark.group, 'Run dart test'),
                (ReviewCheckMark.groupEnd, ''),
                (null, 'the tide came in'),
                (ReviewCheckMark.error, 'Process completed with exit code 1.'),
              ],
            );
          });

          test(
            'then GitHub is asked once for its log, and its token goes with that call alone.',
            () {
              final (:calls, :files) = harbor.logReadsOf(2);

              expect(
                [
                  [
                    for (final call in calls)
                      call.headers.containsKey('authorization'),
                  ],
                  [
                    for (final file in files)
                      file.headers.containsKey('authorization'),
                  ],
                ],
                [
                  [true],
                  [false],
                ],
              );
            },
          );
        },
      );

      group(
        'Given PR #41, whose "App tests" failed at a step that wrote 500 lines,',
        () {
          late HarborPulls harbor;
          late int pageId;

          setUpAll(() async {
            final review = await reviewWith([appTests()]);
            (:harbor, :pageId) = review;
            putAppTests(
              harbor,
              written: [
                for (var line = 1; line <= 499; line++) 'tide $line',
                '##[error]Process completed with exit code 1.',
              ],
            );
          });

          test(
            'when a device opens that check, '
            'then it has the step\'s last 200 lines.',
            () async {
              final events = await harbor.openCheck(pageId, 'run/2');

              final (first, lines) = endIn(events);

              expect(
                (first, lines.length, lines.first, lines.last),
                (304, 200, 'tide 301', 'Process completed with exit code 1.'),
              );
            },
          );

          test(
            'when a device looks for "Tide 49" in that check\'s log, in quotes, '
            'then it has each line with it, by its number.',
            () async {
              final found = await harbor.world.reviews.checkFind(
                pageId,
                'run/2',
                '"Tide 49"',
              );

              expect(
                [found.all, ...found.lines],
                [11, 52, for (var line = 493; line <= 502; line++) line],
              );
            },
          );

          test(
            'when a device asks for that log\'s lines 301 to 303, '
            'then it has those.',
            () async {
              final lines = await harbor.world.reviews.checkLines(
                pageId,
                'run/2',
                301,
                303,
              );

              expect(
                [lines.first, for (final line in lines.lines) line.text],
                [301, 'tide 298', 'tide 299', 'tide 300'],
              );
            },
          );
        },
      );

      test(
        'Given PR #41, whose "App tests" passed, '
        'when a device opens that check, '
        'then its log is kept, and no line of it is told.',
        () async {
          final (:harbor, :pageId) = await reviewWith([
            checkRunShape(
              'App tests',
              id: 2,
              conclusion: 'success',
              completed: at(6),
            ),
          ]);
          putAppTests(harbor, conclusion: 'success', written: ['All passed!']);

          final events = await harbor.openCheck(pageId, 'run/2');

          expect(
            (logIn(events), events.single.lines),
            (ReviewCheckLogState.kept, null),
          );
        },
      );

      group(
        'Given PR #41, whose "App tests" runs, its step "Run the tests" under way,',
        () {
          late HarborPulls harbor;
          late int pageId;

          setUp(() async {
            final review = await reviewWith([
              checkRunShape(
                'App tests',
                id: 2,
                status: 'in_progress',
                started: at(0),
              ),
            ]);
            (:harbor, :pageId) = review;
            harbor.github.put(
              '$api/actions/jobs/2',
              timedJobShape(
                2,
                name: 'App tests',
                status: 'in_progress',
                conclusion: null,
                steps: [
                  stepShape(
                    1,
                    'Set up job',
                    started: at(0),
                    completed: at(1),
                    conclusion: 'success',
                  ),
                  stepShape(2, 'Run the tests', started: at(1)),
                  stepShape(3, 'Complete job'),
                ],
              ),
              modified: updated,
            );
          });

          test(
            'when a device opens that check, '
            'then its steps stand as they go, and its log is to come.',
            () async {
              final events = await harbor.openCheck(pageId, 'run/2');

              final check = events.first.check!;

              expect(
                [
                  for (final step in check.steps)
                    (step.name, step.state, step.startedAt, step.endedAt),
                  check.log.state,
                ],
                [
                  ('Set up job', ReviewChecksState.passed, at(0), at(1)),
                  ('Run the tests', ReviewChecksState.running, at(1), null),
                  ('Complete job', ReviewChecksState.running, null, null),
                  ReviewCheckLogState.coming,
                ],
              );
            },
          );

          test(
            'when it fails as a device has it open, '
            'then the device is told its log, and the lines it failed at.',
            () async {
              final events = await harbor.openCheck(pageId, 'run/2');
              putAppTests(harbor, written: ['##[error]The tide is out.']);
              harbor.putRuns(41, [appTests()], updated: later);
              await until(
                () => logIn(events) == ReviewCheckLogState.kept,
                what: 'the log of "App tests"',
              );

              expect(endIn(events).$2.last, 'The tide is out.');
            },
          );
        },
      );

      group(
        'Given PR #41, whose "App tests" failed so long ago that GitHub deleted its log and its steps,',
        () {
          late HarborPulls harbor;
          late int pageId;

          setUp(() async {
            final review = await reviewWith([appTests()]);
            (:harbor, :pageId) = review;
            harbor.github
              ..put(
                '$api/actions/jobs/2',
                timedJobShape(
                  2,
                  name: 'App tests',
                  conclusion: 'failure',
                  steps: const [],
                ),
                modified: updated,
              )
              ..deleteLog('$api/actions/jobs/2/logs');
          });

          test(
            'when a device opens that check, and harbor keeps its logs for 90 days, '
            'then its log is gone, after 90 days.',
            () async {
              harbor.github.put(
                '$api/actions/permissions/artifact-and-log-retention',
                {'days': 90, 'maximum_allowed_days': 365},
                modified: updated,
              );

              final log = (await harbor.openCheck(
                pageId,
                'run/2',
              )).first.check!.log;

              expect((log.state, log.keptDays), (ReviewCheckLogState.gone, 90));
            },
          );

          test(
            'when a device opens that check, and GitHub doesn\'t tell you for how long harbor keeps its logs, '
            'then its log is gone, with no number of days.',
            () async {
              harbor.github.answerNext(
                HttpStatus.forbidden,
                path: '$api/actions/permissions/artifact-and-log-retention',
                body: {'message': 'Must have admin rights to Repository.'},
              );

              final log = (await harbor.openCheck(
                pageId,
                'run/2',
              )).first.check!.log;

              expect(
                (log.state, log.keptDays),
                (ReviewCheckLogState.gone, null),
              );
            },
          );
        },
      );

      group(
        'Given PR #41, whose "Coverage" is another app\'s check, that wrote "**81%** of the lines",',
        () {
          late HarborPulls harbor;
          late int pageId;

          setUp(() async {
            final run = checkRunShape(
              'Coverage',
              id: 7,
              conclusion: 'success',
              completed: at(6),
              app: 'coverage-of-tides',
            );
            final review = await reviewWith([run]);
            (:harbor, :pageId) = review;
            harbor.github.put('$api/check-runs/7', {
              ...run,
              'output': {'title': '81%', 'summary': '**81%** of the lines'},
            }, modified: updated);
          });

          group('when a device opens that check,', () {
            late ReviewCheck check;

            setUp(() async {
              check = (await harbor.openCheck(pageId, 'run/7')).first.check!;
            });

            test('then it has what the app wrote, and no log.', () {
              expect(
                (check.summary, check.log.state, check.steps.length),
                ('**81%** of the lines', ReviewCheckLogState.none, 0),
              );
            });

            test('then GitHub is asked for no job of it.', () {
              expect(harbor.github.callsTo('$api/actions/jobs/7'), 0);
            });
          });

          test(
            'when a device asks for its lines, '
            'then it\'s refused, as it has no log.',
            () async {
              final refused = await refusalOf(
                harbor.world.reviews.checkLines(pageId, 'run/7', 1, 200),
              );

              expect(
                (refused?.kind, refused?.says),
                (
                  AgentErrorKind.notFound,
                  'This check has no log.',
                ),
              );
            },
          );
        },
      );

      group(
        'Given PR #41, whose "App tests" failed with a log of 21 MB, '
        'when a device opens that check,',
        () {
          late HarborPulls harbor;
          late int pageId;
          late List<ReviewCheckEvent> events;

          setUpAll(() async {
            final review = await reviewWith([appTests()]);
            (:harbor, :pageId) = review;
            final tide = 'tide ' * 200;
            putAppTests(
              harbor,
              written: [
                for (var line = 0; line < 21 * 1024; line++) tide,
                '##[error]Process completed with exit code 1.',
              ],
            );
            events = await harbor.openCheck(pageId, 'run/2');
          });

          test('then it\'s told how much of its start is missing.', () {
            final log = events.first.check!.log;

            expect(
              (log.missingBytes! > 1 << 20, log.firstLine! > 1, log.lastLine),
              (true, true, 21 * 1024 + 4),
            );
          });

          test('then it has the failed step\'s last lines.', () {
            expect(
              endIn(events).$2.last,
              'Process completed with exit code 1.',
            );
          });
        },
      );

      group(
        'Given PR #41, whose "App tests" failed, and GitHub slow to give its log, '
        'when two devices open that check at once,',
        () {
          late HarborPulls harbor;
          late List<ReviewCheckEvent> first;
          late List<ReviewCheckEvent> second;

          setUpAll(() async {
            final review = await reviewWith([appTests()]);
            harbor = review.harbor;
            putAppTests(harbor, written: ['##[error]The tide is out.']);
            harbor.github.holdsOnly = (path) => path.endsWith('/jobs/2/logs');
            final held = harbor.holdGitHub();
            final both = Future.wait([
              harbor.openCheck(review.pageId, 'run/2'),
              harbor.openCheck(review.pageId, 'run/2'),
            ]);
            await until(
              () => harbor.logReadsOf(2).calls.isNotEmpty,
              what: 'the log asked of GitHub',
            );
            held.complete();
            [first, second] = await both;
          });

          test('then each has its last lines.', () {
            expect(
              [endIn(first).$2.last, endIn(second).$2.last],
              ['The tide is out.', 'The tide is out.'],
            );
          });

          test('then GitHub is asked for its log once.', () {
            final (:calls, :files) = harbor.logReadsOf(2);

            expect((calls.length, files.length), (1, 1));
          });
        },
      );

      group(
        'Given PR #41, which adds tides/test/tide_test.dart, whose "App tests" failed, and a device that has its review\'s code,',
        () {
          late HarborPulls harbor;
          late int pageId;
          late String ranOn;

          setUp(() async {
            final review = await reviewWith(
              [appTests()],
              writes: const {'tides/test/tide_test.dart': 'low\n'},
            );
            (:harbor, :pageId) = review;
            putAppTests(harbor, written: ['##[error]The tide is out.']);
            ranOn = harbor.heads[41]!;
            await harbor.world.reviewOnceWhole(pageId);
          });

          test(
            'when it asks which files that check\'s log names, by that one\'s place on GitHub\'s runner and by test/pier_test.dart, '
            'then the first is that file, and the second none.',
            () async {
              final files = await harbor.world.reviews.checkFiles(
                pageId,
                'run/2',
                [
                  '/home/runner/work/harbor/harbor/tides/test/tide_test.dart',
                  'test/pier_test.dart',
                ],
              );

              expect(files, ['tides/test/tide_test.dart', null]);
            },
          );

          test(
            'when a push changes that file and adds app/test/tide_test.dart as it has the check open, and it asks which file test/tide_test.dart is, and for that one at the check\'s commit, '
            'then it\'s the one there was as the check ran, as it was then.',
            () async {
              final events = await harbor.openCheck(pageId, 'run/2');
              final seen = await harbor.lookAt(41);
              await harbor.put([
                HarborPull(
                  41,
                  title: 'Moor the ferries',
                  author: 'mira',
                  association: 'MEMBER',
                  at: later,
                  writes: const {
                    'tides/test/tide_test.dart': 'high\n',
                    'app/test/tide_test.dart': 'high\n',
                  },
                ),
              ], updated: later);
              await until(
                () => checksHeld(seen)!.head != ranOn,
                what: 'the new commit\'s checks',
              );
              final files = await harbor.world.reviews.checkFiles(
                pageId,
                'run/2',
                ['test/tide_test.dart'],
              );
              final commit = events.last.check!.commit!;
              final linked = await harbor.world.reviews.linked(
                pageId,
                files.single!,
                commit,
                '#L1',
              );

              expect(
                (commit, files.single, linked!.path, linked.text),
                (
                  ranOn,
                  'tides/test/tide_test.dart',
                  'tides/test/tide_test.dart',
                  'low\n',
                ),
              );
            },
          );
        },
      );

      test(
        'Given PR #41, whose "App tests" failed at a step that wrote 300 lines of 4000 letters, '
        'when a device opens that check, '
        'then it has the step\'s last lines, no more than 100 KB of them.',
        () async {
          final (:harbor, :pageId) = await reviewWith([appTests()]);
          putAppTests(
            harbor,
            written: [
              for (var line = 0; line < 300; line++) 'a' * 4000,
              '##[error]Process completed with exit code 1.',
            ],
          );

          final events = await harbor.openCheck(pageId, 'run/2');

          final (_, lines) = endIn(events);
          expect(
            (
              lines.last,
              lines.length > 1,
              lines.join().length <= 100 << 10,
            ),
            ('Process completed with exit code 1.', true, true),
          );
        },
      );

      test(
        'Given PR #41, whose "App tests" failed, opened by a device, and the server started again, '
        'when a device opens that check, '
        'then it has its last lines, and GitHub isn\'t asked for them again.',
        () async {
          final (:harbor, :pageId) = await reviewWith([appTests()]);
          putAppTests(harbor, written: ['##[error]The tide is out.']);
          await harbor.openCheck(pageId, 'run/2');
          await harbor.restart();

          final events = await harbor.openCheck(pageId, 'run/2');

          expect(
            (endIn(events).$2.last, harbor.logReadsOf(2).calls.length),
            ('The tide is out.', 1),
          );
        },
      );

      group(
        'Given PR #41, whose "App tests" failed, and a device that looks at its review and opened that check,',
        () {
          late HarborPulls harbor;
          late int pageId;
          late Future<void> streamOver;

          setUp(() async {
            final review = await reviewWith([appTests()]);
            (:harbor, :pageId) = review;
            putAppTests(harbor, written: ['##[error]The tide is out.']);
            await harbor.lookAt(41);
            final told = Completer<void>();
            final over = Completer<void>();
            final watching = harbor.world.reviews
                .watchCheck(pageId, 'run/2')
                .listen(
                  (_) => told.isCompleted ? null : told.complete(),
                  onDone: over.complete,
                );
            addTearDown(watching.cancel);
            await untilDone(told.future, 'the check');
            streamOver = over.future;
          });

          group('when #41 is merged, and its review closes,', () {
            late bool logsKept;
            late AgentException? refused;

            setUp(() async {
              logsKept = logsOf(harbor, pageId).existsSync();
              harbor.closeWhole(41, at: later, merged: true);
              await untilDone(streamOver, 'the check\'s stream over');
              await until(
                () => !logsOf(harbor, pageId).existsSync(),
                what: 'its logs gone',
              );
              refused = await refusalOf(
                harbor.world.reviews.checkLines(pageId, 'run/2', 1, 200),
              );
            });

            test('then its log is kept no more.', () {
              expect(
                (logsKept, logsOf(harbor, pageId).existsSync()),
                (true, false),
              );
            });

            test('then its lines are refused.', () {
              expect(refused?.kind, AgentErrorKind.invalid);
            });
          });
        },
      );

      test(
        'Given PR #41, whose "App tests" failed, its log kept, and a disk slow to give what\'s in it, '
        'when a device opens that check, and #41 is merged as its lines are read, '
        'then the device is told no check, and that the review closed.',
        () async {
          final (:harbor, :pageId) = await reviewWith([appTests()]);
          putAppTests(harbor, written: ['##[error]The tide is out.']);
          await harbor.world.reviews.checkLines(pageId, 'run/2', 1, 1);
          final log = '${logsOf(harbor, pageId).path}/2.log.gz';
          final disk = SlowDisk({log}, opens: true);
          final told = <ReviewCheckEvent>[];
          final refusals = <Object>[];
          final over = Completer<void>();
          final watching = disk.run(
            () => harbor.world.reviews
                .watchCheck(pageId, 'run/2')
                .listen(
                  told.add,
                  onError: refusals.add,
                  onDone: over.complete,
                ),
          );
          addTearDown(watching.cancel);
          await until(() => disk.asked.contains(log), what: 'the lines asked');
          harbor.closeWhole(41, at: later, merged: true);
          await until(
            () => !logsOf(harbor, pageId).existsSync(),
            what: 'its logs gone',
          );
          disk.answer();
          await untilDone(over.future, 'the check\'s stream over');

          expect(
            [
              told.length,
              for (final refusal in refusals) (refusal as AgentException).kind,
            ],
            [0, AgentErrorKind.invalid],
          );
        },
      );

      group('Given PR #41, whose "App tests" and "Lint" failed,', () {
        late HarborPulls harbor;
        late int pageId;

        /// The run of check [name] on a commit of main's, ended [conclusion].
        Map<String, Object?> onMain(String name, String conclusion) =>
            checkRunShape(name, conclusion: conclusion, completed: at(6));

        /// Check run "Lint", job 3, that failed.
        Map<String, Object?> lint() => checkRunShape(
          'Lint',
          id: 3,
          conclusion: 'failure',
          completed: at(6),
        );

        /// How the check [events] tell of stood on the base branch, each time
        /// that was told.
        List<ReviewCheckOnBase> toldIn(List<ReviewCheckEvent> events) => [
          for (final event in events) ?event.check!.onBase,
        ];

        /// How the check [events] tell of stands on main, once it's told
        /// (mechanics only).
        Future<ReviewCheckOnBase> onBaseIn(
          List<ReviewCheckEvent> events,
        ) async {
          await until(
            () => events.last.check!.onBase != null,
            what: 'how the check stands on main',
          );
          return events.last.check!.onBase!;
        }

        /// What devices that open [checks] are told, on a server started again
        /// since "App tests" was opened, once GitHub gave it main's checks: it
        /// gives #41's as what's returned completes (mechanics only).
        Future<({List<List<ReviewCheckEvent>> told, Completer<void> pulls})>
        openedAgain(List<String> checks) async {
          final github = harbor.github;
          final ofMain = '$api/commits/${'c2' * 20}/status';
          await onBaseIn(await harbor.openCheck(pageId, 'run/2'));
          await harbor.restart();
          final read = github.callsTo(ofMain);
          github.holdsOnly = (path) => path.startsWith(
            '$api/commits/${harbor.heads[41]}/check-runs',
          );
          final pulls = harbor.holdGitHub();
          final told = [
            for (final check in checks) await harbor.openCheck(pageId, check),
          ];
          await until(
            () => github.callsTo(ofMain) > read,
            what: 'main\'s checks read',
          );
          // The PR is read again meanwhile, each 200 ms.
          final sent = github.requests.length;
          await until(
            () => github.requests.length > sent + 1,
            what: 'the PR read again',
          );
          return (told: told, pulls: pulls);
        }

        setUp(() async {
          final review = await reviewWith([appTests(), lint()]);
          (:harbor, :pageId) = review;
          putAppTests(harbor, written: ['##[error]The tide is out.']);
          harbor.github.put(
            '$api/actions/jobs/3',
            timedJobShape(
              3,
              name: 'Lint',
              conclusion: 'failure',
              steps: const [],
            ),
            modified: updated,
          );
        });

        group(
          'when a device opens both, "App tests" passed and "Lint" failed at main\'s last commit,',
          () {
            late ReviewCheckOnBase tests;
            late ReviewCheckOnBase lint;

            setUp(() async {
              harbor.putBase('main', [
                (
                  sha: 'c2' * 20,
                  parents: ['c1' * 20],
                  runs: [
                    onMain('App tests', 'success'),
                    onMain('Lint', 'failure'),
                  ],
                ),
              ], updated: updated);
              tests = await onBaseIn(await harbor.openCheck(pageId, 'run/2'));
              lint = await onBaseIn(await harbor.openCheck(pageId, 'run/3'));
            });

            test('then each says how it stands there.', () {
              expect(
                (tests, lint),
                (ReviewCheckOnBase.passed, ReviewCheckOnBase.failed),
              );
            });

            test('then main\'s checks are read once for both.', () {
              expect(
                (
                  harbor.github.questions('BaseChecks').length,
                  harbor.github.callsTo('$api/commits/${'c2' * 20}/check-runs'),
                ),
                (1, 1),
              );
            });
          },
        );

        test(
          'when a device opens "App tests", which still runs at main\'s last commit, and failed at the one before, '
          'then it says that it failed there.',
          () async {
            harbor.putBase('main', [
              (
                sha: 'c2' * 20,
                parents: ['c1' * 20],
                runs: [checkRunShape('App tests', status: 'in_progress')],
              ),
              (
                sha: 'c1' * 20,
                parents: const [],
                runs: [onMain('App tests', 'failure')],
              ),
            ], updated: updated);

            final events = await harbor.openCheck(pageId, 'run/2');

            expect(await onBaseIn(events), ReviewCheckOnBase.failed);
          },
        );

        test(
          'when a device opens "App tests", which passed at main\'s commit before the merge of a branch it failed on, the merge with no checks, '
          'then it says that it passed there.',
          () async {
            harbor.putBase('main', [
              (
                sha: 'c3' * 20,
                parents: ['c1' * 20, 'b2' * 20],
                runs: const [],
              ),
              (
                sha: 'b2' * 20,
                parents: ['c1' * 20],
                runs: [onMain('App tests', 'failure')],
              ),
              (
                sha: 'c1' * 20,
                parents: const [],
                runs: [onMain('App tests', 'success')],
              ),
            ], updated: updated);

            final events = await harbor.openCheck(pageId, 'run/2');

            expect(await onBaseIn(events), ReviewCheckOnBase.passed);
          },
        );

        test(
          'when a device opens both, and main\'s last commit has "Lint" failed, and two "App tests", one passed and one failed, '
          'then "Lint" says that it failed there, and "App tests" says nothing.',
          () async {
            harbor.putBase('main', [
              (
                sha: 'c2' * 20,
                parents: const [],
                runs: [
                  checkRunShape(
                    'App tests',
                    id: 21,
                    conclusion: 'success',
                    completed: at(6),
                  ),
                  checkRunShape(
                    'App tests',
                    id: 22,
                    conclusion: 'failure',
                    completed: at(6),
                  ),
                  onMain('Lint', 'failure'),
                ],
              ),
            ], updated: updated);
            final tests = await harbor.openCheck(pageId, 'run/2');
            final lint = await onBaseIn(
              await harbor.openCheck(pageId, 'run/3'),
            );

            expect(
              (tests.last.check!.onBase, lint),
              (null, ReviewCheckOnBase.failed),
            );
          },
        );

        test(
          'when the server starts again since "App tests" was opened, a device opens it, and GitHub gives main\'s checks, where it passed, before #41\'s, '
          'then it says that it passed there only as #41\'s come.',
          () async {
            harbor.putBase('main', [
              (
                sha: 'c2' * 20,
                parents: const [],
                runs: [onMain('App tests', 'success')],
              ),
            ], updated: updated);
            final (told: [tests], :pulls) = await openedAgain(['run/2']);
            final before = toldIn(tests);
            pulls.complete();
            await onBaseIn(tests);

            expect(
              [before, toldIn(tests)],
              [
                <ReviewCheckOnBase>[],
                [ReviewCheckOnBase.passed],
              ],
            );
          },
        );

        test(
          'when the server starts again since "App tests" was opened, a device opens both, and GitHub gives main\'s checks, where both passed, before #41\'s, two of them "App tests" by now, '
          'then "Lint" says that it passed there, and "App tests" never says a thing.',
          () async {
            harbor.putBase('main', [
              (
                sha: 'c2' * 20,
                parents: const [],
                runs: [
                  onMain('App tests', 'success'),
                  onMain('Lint', 'success'),
                ],
              ),
            ], updated: updated);
            final (told: [tests, linted], :pulls) = await openedAgain([
              'run/2',
              'run/3',
            ]);
            harbor.putRuns(41, [
              appTests(),
              checkRunShape(
                'App tests',
                id: 4,
                conclusion: 'success',
                completed: at(6),
              ),
              lint(),
            ], updated: later);
            pulls.complete();
            await onBaseIn(linted);

            expect(
              [toldIn(tests), toldIn(linted)],
              [
                <ReviewCheckOnBase>[],
                [ReviewCheckOnBase.passed],
              ],
            );
          },
        );

        test(
          'when a device opens "App tests", which passed on main, and #41 goes into release from then on, where it failed, its head as it was, '
          'then it says that it passed, and then that it failed.',
          () async {
            harbor
              ..putBase('main', [
                (
                  sha: 'c2' * 20,
                  parents: const [],
                  runs: [onMain('App tests', 'success')],
                ),
              ], updated: updated)
              ..putBase('release', [
                (
                  sha: 'd2' * 20,
                  parents: const [],
                  runs: [onMain('App tests', 'failure')],
                ),
              ], updated: updated);
            final events = await harbor.openCheck(pageId, 'run/2');
            await onBaseIn(events);
            await harbor.retarget(41, branch: 'release', at: later);
            await until(
              () => toldIn(events).length > 1,
              what: 'how the check stands on release',
            );

            expect(toldIn(events), [
              ReviewCheckOnBase.passed,
              ReviewCheckOnBase.failed,
            ]);
          },
        );

        test(
          'when a device opens "App tests", which main\'s last commit has no check of the name of, '
          'then it says that it isn\'t there.',
          () async {
            harbor.putBase('main', [
              (
                sha: 'c2' * 20,
                parents: const [],
                runs: [onMain('Lint', 'success')],
              ),
            ], updated: updated);

            final events = await harbor.openCheck(pageId, 'run/2');

            expect(await onBaseIn(events), ReviewCheckOnBase.notThere);
          },
        );
      });

      test(
        'Given PR #41, whose "App tests" failed, and GitHub out of reach, '
        'when a device opens that check, '
        'then it\'s refused as what another go may read.',
        () async {
          final (:harbor, :pageId) = await reviewWith([appTests()]);
          putAppTests(harbor, written: ['##[error]The tide is out.']);
          harbor.github.loseNextAnswer(
            '$api/actions/jobs/2/logs',
            taken: false,
          );

          final refused = await refusalOf(
            harbor.world.reviews.watchCheck(pageId, 'run/2').first,
          );

          expect(refused?.kind, AgentErrorKind.unavailable);
        },
      );

      group(
        'Given harbor\'s PR #11, whose "App tests" failed, its review opened, and harbor\'s coordinator,',
        () {
          const aboutCheck = 'App tests failed on #11: find why.';
          late HarborPulls harbor;
          late Page page;
          late Teammate coordinator;

          setUp(() async {
            harbor = await harborWithMooring(
              sessionBuilder,
              roles: await teamRoles(),
              runs: [appTests()],
            );
            putAppTests(harbor, written: ['##[error]The tide is out.']);
            page = await harbor.world.reviews.openPull(harbor.projectId, 11);
            await harbor.lookAt(11);
            coordinator = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
          });

          group('when you ask the coordinator about that check,', () {
            late String message;
            late String log;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                aboutCheck,
                keepAsk: false,
                check: 'run/2',
              );
              message = await nextAsk(harbor, coordinator);
              log = '${logsOf(harbor, page.id!).path}/2.log.gz';
            });

            test('then its agent is told where the log is kept.', () {
              expect(
                message,
                askTyped('', [
                  aboutCheck,
                  mooringUrl,
                  'The log of App tests is kept here, so don\'t ask GitHub for '
                      'it: read it with `gzip -dc \'$log\'`.',
                ]),
              );
            });

            test('then the log is there.', () {
              expect(
                utf8.decode(gzip.decode(File(log).readAsBytesSync())),
                contains('##[error]The tide is out.'),
              );
            });
          });

          test(
            'when you ask the coordinator about that check, and GitHub deleted its log, '
            'then its agent gets your ask, and the PR.',
            () async {
              harbor.github.deleteLog('$api/actions/jobs/2/logs');
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                aboutCheck,
                keepAsk: false,
                check: 'run/2',
              );

              expect(
                await nextAsk(harbor, coordinator),
                askTyped('', [aboutCheck, mooringUrl]),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
