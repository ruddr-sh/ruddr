import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../../tool/github_night.dart';
import '../projects/support/folders.dart';
import 'support/night_checkout.dart';
import 'support/stand_in_gh.dart';

/// The night on GitHub's machines (S635; tool/ci/github_night.sh): every
/// server test and a release's rehearsal there, the test files that need
/// this machine here, and what fails told as nightly.sh tells it, so the
/// nightly's check reads it as before: a flake by its file, passed alone,
/// and each run's other failures, or why GitHub gave nothing of it, on that
/// run's one line; and a run that couldn't start as no failure, with why
/// (S807).
void main() {
  setUpAll(compileNightTools);

  /// A night's run of the server's test test/notes/a_test.dart.
  final server = serverRun('0123abc', ['test/notes/a_test.dart']);

  /// What the night makes of [server], started at 02:00, on a clock that
  /// moves only as it waits, while GitHub answers each of its calls with
  /// what [answer] gives for it so long after: what it prints, or throws
  /// for one that fails.
  Future<({NightResult result, List<String> calls})> followed(
    String Function(String call, Duration after) answer,
  ) async {
    final start = DateTime(2026, 12, 24, 2);
    var now = start;
    final calls = <String>[];
    final github = GitHubRuns(
      gh: (args) async {
        final call = args.join(' ');
        calls.add(call);
        try {
          return (exit: 0, out: answer(call, now.difference(start)), err: '');
        } on _Fails catch (failed) {
          return (exit: 1, out: '', err: failed.words);
        }
      },
      scratch: Directory(await scratchFolder('artifacts')),
      say: (_) {},
      now: () => now,
      wait: (time) async => now = now.add(time),
    );
    return (result: await github.follow(server), calls: calls);
  }

  const page = 'https://github.com/owner/app/actions/runs/7';

  /// How GitHub shows a run, as `gh run view` prints it.
  String shown(String status, [String conclusion = '']) =>
      jsonEncode({'status': status, 'conclusion': conclusion});

  group(
    "Given GitHub, which starts the night's run and then shows it in progress for good, "
    'when the night waits for it,',
    () {
      late NightResult result;
      late List<String> calls;

      setUpAll(() async {
        (:result, :calls) = await followed(
          (call, after) => switch (call) {
            _ when call.startsWith('workflow run') => page,
            _ when call.startsWith('run view 7') => shown('in_progress'),
            _ => '',
          },
        );
      });

      test(
        "then after 6 h it goes on without it, saying so, with the run's page.",
        () {
          expect(
            (result.lost, result.url),
            ('it was still going after 6 h, so it was cancelled', page),
          );
        },
      );

      test("then it cancels it, so it holds none of the day's machines.", () {
        expect(calls.last, 'run cancel 7');
      });
    },
  );

  test(
    "Given GitHub, which takes the night's run and keeps it queued, "
    'when the night waits for it, '
    'then after 1 h it cancels it and goes on, saying that it never started.',
    () async {
      final (:result, :calls) = await followed(
        (call, after) => switch (call) {
          _ when call.startsWith('workflow run') => page,
          _ when call.startsWith('run view 7') => shown('queued'),
          _ => '',
        },
      );

      expect(
        (result.unstarted, calls.last),
        (
          'it never started: still queued after 1 h, so it was cancelled',
          'run cancel 7',
        ),
      );
    },
  );

  test(
    "Given GitHub, which keeps the night's run queued and fails its cancel at 03:00 and 03:01, "
    'when the night waits for it, '
    'then it cancels it at 03:02, and says so.',
    () async {
      final (:result, :calls) = await followed(
        (call, after) => switch (call) {
          _ when call.startsWith('workflow run') => page,
          _ when call.startsWith('run view 7') => shown('queued'),
          'run cancel 7' when after.inMinutes < 62 => throw _Fails(
            'HTTP 500: Internal Server Error',
          ),
          _ => '',
        },
      );

      expect(
        (
          result.unstarted,
          calls.where((call) => call == 'run cancel 7').length,
        ),
        (
          'it never started: still queued after 1 h 2 min, so it was cancelled',
          3,
        ),
      );
    },
  );

  test(
    "Given GitHub, which keeps the night's run queued and refuses to cancel it, "
    'when the night waits for it, '
    "then after 1 h of trying it goes on, saying in gh's words that the run may go on, with its page.",
    () async {
      final (:result, calls: _) = await followed(
        (call, after) => switch (call) {
          _ when call.startsWith('workflow run') => page,
          _ when call.startsWith('run view 7') => shown('queued'),
          'run cancel 7' => throw _Fails('HTTP 500: Internal Server Error'),
          _ => '',
        },
      );

      expect(
        (result.unstarted, result.url),
        (
          'it never started: still queued after 2 h, and gh run cancel '
              'failed for 1 h, so it may go on: HTTP 500: Internal Server '
              'Error',
          page,
        ),
      );
    },
  );

  test(
    "Given GitHub, whose run of the night ends just as the night cancels it at 08:00, "
    'when the night waits for it, '
    'then it takes how the run ended, not that it was late.',
    () async {
      final (:result, calls: _) = await followed(
        (call, after) => switch (call) {
          _ when call.startsWith('workflow run') => page,
          _ when call.startsWith('run view 7') =>
            after.inMinutes <= 360
                ? shown('in_progress')
                : shown('completed', 'success'),
          'run cancel 7' => throw _Fails(
            'Cannot cancel a workflow run that is completed',
          ),
          _ => '{"artifacts": []}',
        },
      );

      expect(result.lost, 'it ended as success and left no finding');
    },
  );

  test(
    "Given GitHub, which starts the night's run at 02:30, shows it queued again from 02:50 as its last job waits for a machine, and shows it cancelled, with no artifact, at 03:20, "
    'when the night waits for it, '
    'then it waits past 03:00 to its end, and says it left no finding.',
    () async {
      final (:result, calls: _) = await followed(
        (call, after) => switch (call) {
          _ when call.startsWith('workflow run') => page,
          _ when call.startsWith('run view 7') => switch (after.inMinutes) {
            < 30 => shown('queued'),
            < 50 => shown('in_progress'),
            < 80 => shown('queued'),
            _ => shown('completed', 'cancelled'),
          },
          _ when call.startsWith('api ') => '{"artifacts": []}',
          _ => '',
        },
      );

      expect(result.lost, 'it ended as cancelled and left no finding');
    },
  );

  test(
    'Given GitHub out of reach all night, '
    "when the night starts its run, "
    'then it tries for 1 h and goes on without it, saying so in gh\'s words.',
    () async {
      final (:result, calls: _) = await followed(
        (call, after) => throw _Fails(
          'error connecting to api.github.com\n'
          'check your internet connection or https://githubstatus.com\n',
        ),
      );

      expect(
        (result.unstarted, result.url),
        (
          'gh workflow run failed for 1 h: error connecting to '
              'api.github.com check your internet connection or '
              'https://githubstatus.com',
          null,
        ),
      );
    },
  );

  test(
    'Given GitHub, which has disabled Actions for the repository, '
    'when the night starts its run, '
    "then it asks once, and says that GitHub refused it, in GitHub's words.",
    () async {
      final (:result, :calls) = await followed(
        (call, after) => throw _Fails(
          'could not create workflow dispatch event: HTTP 422: Actions has '
          'been disabled for this repository. (https://api.github.com/repos/'
          'owner/app/actions/workflows/7/dispatches)\n',
        ),
      );

      expect(
        (result.unstarted, calls.length),
        (
          'GitHub refused it (Actions has been disabled for this repository)',
          1,
        ),
      );
    },
  );

  test(
    "Given GitHub, which answers that it's asked too often till 02:05, and then starts the night's run, which ends with no artifact, "
    'when the night starts its run, '
    'then it asks again till it starts, and sees how the run ended.',
    () async {
      final (:result, calls: _) = await followed(
        (call, after) => switch (call) {
          _ when after.inMinutes < 5 => throw _Fails(
            'HTTP 403: You have exceeded a secondary rate limit. Please wait '
            'a few minutes before you try again. (https://api.github.com/'
            'repos/owner/app/actions/workflows/7/dispatches)',
          ),
          _ when call.startsWith('workflow run') => page,
          _ when call.startsWith('run view 7') => shown('completed', 'success'),
          _ => '{"artifacts": []}',
        },
      );

      expect(
        (result.unstarted, result.lost),
        (null, 'it ended as success and left no finding'),
      );
    },
  );

  test(
    "Given GitHub out of reach from 02:10 to 02:50, while the night's run goes on and ends, "
    'when the night waits for it, '
    'then it goes on waiting, and sees how the run ended.',
    () async {
      final (:result, calls: _) = await followed(
        (call, after) => switch (after.inMinutes) {
          >= 10 && < 50 => throw _Fails('error connecting to api.github.com'),
          final minutes => switch (call) {
            _ when call.startsWith('workflow run') => page,
            _ when call.startsWith('run view 7') =>
              minutes < 10
                  ? shown('in_progress')
                  : shown('completed', 'success'),
            _ => '{"artifacts": []}',
          },
        },
      );

      expect(result.lost, 'it ended as success and left no finding');
    },
  );

  test(
    "Given a finding of the server's tests in which 23 tests of test/notes/a_test.dart failed, and one of test/notes/b_test.dart, and which holds nothing of the four files after them, "
    'when the night tells it, '
    'then it names each of the 24 tests by its file, and three of the four files, counting the other.',
    () {
      final told = toldOf(
        serverRun('0123abc', [
          for (final file in ['a', 'b', 'c', 'd', 'e', 'f'])
            'test/notes/${file}_test.dart',
        ]),
        (
          url: page,
          unstarted: null,
          lost: null,
          findings: [
            (
              name: 'test/notes/a_test.dart',
              failures: [
                for (var test = 1; test <= 23; test++)
                  (name: 'note $test', words: ''),
              ],
              again: null,
            ),
            (
              name: 'test/notes/b_test.dart',
              failures: [(name: 'tide', words: '')],
              again: null,
            ),
          ],
        ),
      );

      expect(
        [
          for (final line in told.lines)
            if (line.endsWith(' [E]')) line.split('_test.dart: ').skip(1),
        ],
        [
          for (var test = 1; test <= 23; test++)
            ['test/notes/a', 'note $test [E]'],
          ['test/notes/b', 'tide [E]'],
          [
            'not run: test/notes/c_test.dart, test/notes/d_test.dart, '
                'test/notes/e_test.dart and 1 more · $page [E]',
          ],
        ],
      );
    },
  );

  test(
    "Given a checkout whose server's test/notes/a_test.dart has no tag and whose test/machine/loop_test.dart is tagged here, whose app's tests are tagged server, android, service and here, a file each, one more has none, and whose tool's test/wire_test.dart is tagged night, "
    'when the files of the night are asked, '
    'then GitHub runs the first, the app\'s tagged server and android and the tool\'s, and this machine the others tagged (S842).',
    () async {
      String tagged(String tag) =>
          "@Tags(['$tag'])\nlibrary;\n\nvoid main() {}\n";
      final checkout = await nightCheckout(
        files: [
          'test/notes/a_test.dart',
          '../ruddr_flutter/test/shell/a_test.dart',
        ],
        texts: {
          'test/machine/loop_test.dart': tagged('here'),
          '../ruddr_flutter/test/server/pairing_test.dart': tagged('server'),
          '../ruddr_flutter/test/android/build_test.dart': tagged('android'),
          '../ruddr_flutter/test/service/start_test.dart': tagged('service'),
          '../ruddr_flutter/test/theme/colours_test.dart': tagged('here'),
          '../tool/test/wire_test.dart': tagged('night'),
        },
        dart: standInDart(''),
      );

      final (:away, :here) = nightFilesIn(checkout.checkout);

      expect(
        [away, here],
        [
          [
            'test/notes/a_test.dart',
            '../ruddr_flutter/test/android/build_test.dart',
            '../ruddr_flutter/test/server/pairing_test.dart',
            '../tool/test/wire_test.dart',
          ],
          [
            'test/machine/loop_test.dart',
            '../ruddr_flutter/test/service/start_test.dart',
            '../ruddr_flutter/test/theme/colours_test.dart',
          ],
        ],
      );
    },
  );

  /// How the night runs, as a nightly's check runs it, in a checkout whose
  /// server tests are [passing], which GitHub's runs of the night check,
  /// and [here], which holds a test that needs this machine and passes on
  /// it, as [installs], tagged service, do, the app's among them by their
  /// paths from ruddr_server, each of which [appFails] with the words given,
  /// when given: how the check reads it, what ran here, and the [calls] that
  /// ran it. GitHub's run of the server's tests ends with the finding
  /// [server], and a release's rehearsal with [release], each as finding.json
  /// holds it; null for a run that fails and leaves none. With [disabled],
  /// GitHub has disabled Actions for the repository, and starts neither.
  Future<({LandStepsRan steps, List<String> ranHere, List<String> calls})>
  night({
    required List<String> away,
    required String here,
    List<String> installs = const [],
    String? appFails,
    required List<Object>? server,
    required List<Object>? release,
    bool disabled = false,
  }) async {
    final calls = '${await scratchFolder('calls')}/dart';
    final gh = await StandInGh.make();
    if (disabled) await gh.disablesActions();
    for (final (workflow, run, finding) in [
      ('night.yml', '7', server),
      ('release.yml', '8', release),
    ]) {
      await gh.startsRun(
        workflow,
        run: run,
        conclusion: finding == null ? 'failure' : 'success',
        finding: finding,
      );
    }
    final checkout = await nightCheckout(
      files: away,
      texts: {
        here: "void main() => test('it', () {}, tags: 'here');\n",
        for (final file in installs)
          file: "@Tags(['service'])\nlibrary;\n\nvoid main() {}\n",
      },
      flutter: standInFlutter(calls: calls, fails: appFails),
      dart: standInDart('''
      *)
        echo "dart \$*" | sed -E 's/ --file-reporter [^ ]+//' >> "$calls"
        passed "\$@"
        exit 0 ;;
'''),
    );
    await StandInGh.onGitHub(checkout.checkout);
    final ran = await nightRan(
      checkout,
      'tool/ci/github_night.sh',
      environment: {
        'PATH': '${gh.folder}:${checkout.bin}:${Platform.environment['PATH']}',
      },
    );
    final called = File(calls).readAsLinesSync();
    return (
      steps: ran.steps,
      ranHere: [for (final call in called) call.split(' ').last],
      calls: called,
    );
  }

  /// The files [steps] ran again by themselves, each with whether it
  /// passed, and the tests that failed again.
  List<(String, bool, List<String>)> rerunsOf(LandStepsRan steps) => [
    for (final rerun in steps.reruns)
      (
        rerun.files.single,
        rerun.passed,
        [for (final test in rerun.again) test.name],
      ),
  ];

  /// Something a finding says passed, by its [name].
  Map<String, Object> passes(String name) => {'name': name, 'failures': []};

  /// A failure in a finding: test [name], with [words].
  Map<String, Object> failure(String name, String words) => {
    'name': name,
    'words': words,
  };

  group(
    "Given GitHub's runs that find test/notes/a_test.dart, test/notes/b_test.dart and each platform's app passing, "
    'and test/machine/loop_test.dart, which needs this machine and passes on it, '
    "when the nightly's check runs the night,",
    () {
      late LandStepsRan steps;
      late List<String> ranHere;

      setUpAll(() async {
        (:steps, :ranHere, calls: _) = await night(
          away: ['test/notes/a_test.dart', 'test/notes/b_test.dart'],
          here: 'test/machine/loop_test.dart',
          server: [
            passes('test/notes/a_test.dart'),
            passes('test/notes/b_test.dart'),
          ],
          release: [
            passes('linux'),
            passes('windows'),
            passes('mac'),
            passes('iphone'),
          ],
        );
      });

      test('then it passed whole: the two runs, and that file.', () {
        expect(
          (steps.passedWhole, steps.whole, steps.reruns.length),
          (true, (passed: 3, listed: 3), 0),
        );
      });

      test('then no other file ran on this machine.', () {
        expect(ranHere, ['test/machine/loop_test.dart']);
      });
    },
  );

  group(
    "Given GitHub's runs that find test/notes/a_test.dart and each platform's app passing, "
    "and two files tagged service, which install a real build: the server's test/service/build_test.dart, which passes, and the app's test/service/start_test.dart, whose \"the server answers\" gets a 401, "
    "when the nightly's check runs the night,",
    () {
      late LandStepsRan steps;
      late List<String> calls;

      setUpAll(() async {
        (:steps, ranHere: _, :calls) = await night(
          away: ['test/notes/a_test.dart'],
          here: 'test/machine/loop_test.dart',
          installs: [
            'test/service/build_test.dart',
            '../ruddr_flutter/test/service/start_test.dart',
          ],
          appFails: 'Unauthorized, statusCode: 401',
          server: [passes('test/notes/a_test.dart')],
          release: [
            passes('linux'),
            passes('windows'),
            passes('mac'),
            passes('iphone'),
          ],
        );
      });

      test(
        "then each ran on this machine, its tests not skipped, the app's once more by itself (L652).",
        () {
          const start =
              'flutter test -j 1 --tags service || here --run-skipped '
              '--dart-define=APP_CSS=design/shell/app.css '
              'test/service/start_test.dart';
          expect(
            [
              // The pages' app.css, in the checkout.
              for (final call in calls)
                call.replaceFirst(RegExp(r'(?<=APP_CSS=)\S*/(?=design/)'), ''),
            ],
            [
              'dart test -j 1 -P service test/machine/loop_test.dart',
              'dart test -j 1 -P service test/service/build_test.dart',
              start,
              start,
            ],
          );
        },
      );

      test(
        "then the night didn't pass whole, for the app's file alone, which it names from ruddr_server (L652).",
        () {
          expect(
            [steps.whole, steps.notWhole],
            [
              (passed: 4, listed: 5),
              [
                (
                  file: '../ruddr_flutter/test/service/start_test.dart',
                  failing: true,
                ),
              ],
            ],
          );
        },
      );

      test('then it says what failed of it, with its words (L652).', () {
        final failing = steps.failing.single;
        expect(
          (failing.name, steps.reruns.single.failureOf(failing)),
          (
            'the server answers',
            '00:01 +0 -1: ../ruddr_flutter/test/service/start_test.dart: '
                'the server answers [E]\n'
                '  Unauthorized, statusCode: 401',
          ),
        );
      });
    },
  );

  group(
    "Given GitHub's run of the server's tests, in which test/notes/b_test.dart's \"a rest\" failed, then passed by itself, and a rehearsal that built each platform's app, "
    "when the nightly's check runs the night,",
    () {
      late LandStepsRan steps;
      late List<String> ranHere;

      setUpAll(() async {
        (:steps, :ranHere, calls: _) = await night(
          away: ['test/notes/a_test.dart', 'test/notes/b_test.dart'],
          here: 'test/machine/loop_test.dart',
          server: [
            passes('test/notes/a_test.dart'),
            {
              'name': 'test/notes/b_test.dart',
              'failures': [failure('a rest', 'waited for t1 ended')],
              'again': <Object>[],
            },
          ],
          release: [
            passes('linux'),
            passes('windows'),
            passes('mac'),
            passes('iphone'),
          ],
        );
      });

      test('then it says "a rest" failed, by its file, with its words.', () {
        final failing = steps.failing.single;
        expect(
          (failing.file, steps.reruns.single.failureOf(failing)),
          (
            'test/notes/b_test.dart',
            '+2 -1: test/notes/b_test.dart: a rest [E]\n'
                '  waited for t1 ended',
          ),
        );
      });

      test(
        'then it passed whole, that file by itself, a flake, and nothing ran again on this machine.',
        () {
          expect(
            [steps.passedWhole, '${rerunsOf(steps)}', ranHere],
            [
              true,
              '[(test/notes/b_test.dart, true, [])]',
              ['test/machine/loop_test.dart'],
            ],
          );
        },
      );
    },
  );

  group(
    "Given GitHub's run of the server's tests, in which test/notes/a_test.dart's \"a rest\" failed, by itself too, and which holds nothing of test/notes/b_test.dart, as its machine was lost, and a rehearsal that built each platform's app, "
    "when the nightly's check runs the night,",
    () {
      late LandStepsRan steps;

      setUpAll(() async {
        (:steps, ranHere: _, calls: _) = await night(
          away: ['test/notes/a_test.dart', 'test/notes/b_test.dart'],
          here: 'test/machine/loop_test.dart',
          server: [
            {
              'name': 'test/notes/a_test.dart',
              'failures': [failure('a rest', 'Expected: <2>')],
              'again': [failure('a rest', 'Expected: <2>')],
            },
          ],
          release: [
            passes('linux'),
            passes('windows'),
            passes('mac'),
            passes('iphone'),
          ],
        );
      });

      test("then it didn't pass whole, for the server's run alone.", () {
        expect(
          [steps.passedWhole, steps.notWhole],
          [
            false,
            [(file: 'github/server_test.dart', failing: true)],
          ],
        );
      });

      test(
        "then that run's line names the test that failed, by its file, and the file that didn't run, with the run's page.",
        () {
          expect(
            '${rerunsOf(steps)}',
            '[(github/server_test.dart, false, '
                '[test/notes/a_test.dart: a rest, '
                'not run: test/notes/b_test.dart · $page])]',
          );
        },
      );
    },
  );

  group(
    "Given GitHub's run of the server's tests, which failed and left no finding, and a rehearsal in which Windows' package failed and the Mac's job was lost, "
    "when the nightly's check runs the night,",
    () {
      late LandStepsRan steps;

      setUpAll(() async {
        (:steps, ranHere: _, calls: _) = await night(
          away: ['test/notes/a_test.dart', 'test/notes/b_test.dart'],
          here: 'test/machine/loop_test.dart',
          server: null,
          release: [
            passes('linux'),
            {
              'name': 'windows',
              'failures': [failure("Windows' package", 'error C2039')],
            },
            passes('iphone'),
          ],
        );
      });

      test(
        "then neither run passed whole, and this machine's file did.",
        () {
          expect(
            [steps.whole, steps.notWhole],
            [
              (passed: 1, listed: 3),
              [
                (file: 'github/server_test.dart', failing: true),
                (file: 'github/release_test.dart', failing: true),
              ],
            ],
          );
        },
      );

      test(
        "then the server's run says why nothing is known of its tests, and the rehearsal's what failed and what wasn't tried, each with its page.",
        () {
          expect(
            '${rerunsOf(steps)}',
            '[(github/release_test.dart, false, '
                "[windows: Windows' package, "
                'not run: mac · https://github.com/owner/app/actions/runs/8]), '
                '(github/server_test.dart, false, '
                '[it ended as failure and left no finding · $page])]',
          );
        },
      );
    },
  );

  group(
    'Given GitHub, which has disabled Actions for the repository, and test/machine/loop_test.dart, which needs this machine and passes on it, '
    "when the nightly's check runs the night,",
    () {
      late LandStepsRan steps;
      late List<String> ranHere;

      setUpAll(() async {
        (:steps, :ranHere, calls: _) = await night(
          away: ['test/notes/a_test.dart'],
          here: 'test/machine/loop_test.dart',
          server: null,
          release: null,
          disabled: true,
        );
      });

      test(
        "then each of GitHub's two runs is said not to have started, and why, and neither as failing (S807).",
        () {
          const why =
              'GitHub refused it (Actions has been disabled for this repository)';
          expect(
            [steps.unstarted, steps.notWhole, steps.failing],
            [
              [
                (file: 'github/server_test.dart', why: why),
                (file: 'github/release_test.dart', why: why),
              ],
              isEmpty,
              isEmpty,
            ],
          );
        },
      );

      test('then only those two kept it from passing whole.', () {
        expect(
          [steps.whole, steps.passedWhole, steps.unstartedAlone],
          [(passed: 1, listed: 3), false, true],
        );
      });

      test("then this machine's file ran, once, and nothing ran again.", () {
        expect(
          [ranHere, steps.reruns],
          [
            ['test/machine/loop_test.dart'],
            isEmpty,
          ],
        );
      });
    },
  );
}

/// A call of gh's that fails with [words].
final class _Fails implements Exception {
  _Fails(this.words);

  final String words;
}
