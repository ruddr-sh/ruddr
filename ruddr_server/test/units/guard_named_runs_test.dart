import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart';
import '../team/support/team_support.dart' show gitRepository;

/// A guarded run's name in the guard's history (S537; guarded-test.sh,
/// `GUARD_KEY`): a land's check runs each of its steps under a guard named
/// by the step, as `land - check`, so a run of that name is sized from
/// that name's last runs whatever its words, which differ from land to
/// land; and the history keeps each name's last five runs beyond the
/// members' many. With `GUARD_ECHO`, the run's output comes on the guard's
/// own output too, as a land's check reads it. A run a land's stop cut
/// short, and the step's runs again of a few of its files, under a name of
/// their own, never size its whole run. Each runs this checkout's guard in
/// a scratch folder, with a history, a ledger and a temp root of its own,
/// none of the guard's settings of the run it is in passed on. A failed
/// run's digest reads tool/ci/app.sh's batches' lines each apart, through
/// the batch's name before each (S538).
void main() {
  group(
    'Given a run named "land - check", of one command, that held 450 MB under a cap of 1G,',
    () {
      late String folder;
      late int peak;

      setUp(() async {
        folder = await scratchFolder('guard');
        final first = await _guarded(
          folder,
          _holding(450, 'first'),
          name: 'land - check',
        );
        peak = int.parse(first.summary['peak_run_mb']!);
      });

      test(
        'when a run of that name, of another command, is guarded, '
        'then it expects a quarter more than that peak.',
        () async {
          final second = await _guarded(
            folder,
            _holding(450, 'second'),
            name: 'land - check',
          );

          expect(second.summary['expected_mb'], '${(peak * 1.25).round()}');
        },
      );

      test(
        'when a run named "land app tests", of the first\'s own command, is guarded, '
        'then it expects its cap, 1024 MB, as no run of its name came before.',
        () async {
          final other = await _guarded(
            folder,
            _holding(450, 'first'),
            name: 'land app tests',
          );

          expect(other.summary['expected_mb'], '1024');
        },
      );

      test(
        'when 500 runs of members\' commands come after it, then a run of that name is guarded, '
        'then it still expects a quarter more than that peak: the history keeps its name\'s last runs.',
        () async {
          final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          // 499 members' runs as the guard writes them, then one more,
          // guarded, whose own line the history then keeps to its last
          // 500 lines.
          await File('$folder/state/history').writeAsString(
            [
              for (var run = 0; run < 499; run++)
                'small ${900000 + run} 100 $now 0\n',
            ].join(),
            mode: FileMode.append,
          );
          await _guarded(folder, _holding(20, 'member'));
          final named = await _guarded(
            folder,
            _holding(450, 'second'),
            name: 'land - check',
          );

          expect(named.summary['expected_mb'], '${(peak * 1.25).round()}');
        },
      );
    },
  );

  group(
    'Given a worktree whose part notes\' tests, named "land notes tests", held 450 MB in their last whole run under a guard capped at 1G, '
    'and whose next tests hold 700 MB, fail test/a_test.dart\'s test, their report counting two files, then run till they\'re ended, noting each INT they take, as Dart\'s tests do whatever INT they start with, '
    'and whose rerun holds 700 MB and passes, and whose files line prints test/a_test.dart and test/b_test.dart,',
    () {
      late String folder;
      late String worktree;
      late int peak;
      late List<LandStep> steps;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        worktree = await gitRepository(name: 'atlas');
        final whole = await _guarded(
          folder,
          _holding(450, 'whole'),
          name: 'land notes tests',
          at: worktree,
        );
        peak = int.parse(whole.summary['peak_run_mb']!);
        await File('$folder/tests.py').writeAsString(_failingThenWaiting);
        steps = [
          (
            part: 'notes',
            tests: true,
            command: 'python3 $folder/tests.py $folder/took',
            rerun:
                'python3 -c "import time; held = b\\"a\\" * (700 * 1048576); time.sleep(3)"',
            files: 'printf "%s\\n" test/a_test.dart test/b_test.dart',
            changed: const [],
            guard: _guardWords(folder),
          ),
        ];
      });

      group(
        'when the land\'s steps run under that guard, given a land\'s grace to end on their own, and then a run named "land notes tests" is guarded,',
        () {
          late ProcessResult ran;
          late String expected;

          setUpAll(() async {
            ran = await Process.run(
              '/bin/bash',
              ['-c', landStepsScript('qa', steps)],
              workingDirectory: worktree,
              environment: scratchGit,
            );
            expected = (await _guarded(
              folder,
              _holding(20, 'next'),
              name: 'land notes tests',
              at: worktree,
            )).summary['expected_mb']!;
          });

          test(
            'then the tests took the INT once, which their guard passed on (S537).',
            () {
              expect(File('$folder/took').readAsStringSync(), 'INT\n');
            },
          );

          test(
            'then they ran again, test/a_test.dart, then the rest of them, test/b_test.dart, and the check passed (S487).',
            () {
              final mark = landStepsMark('qa');
              expect(
                [
                  ran.exitCode,
                  [
                    for (final line in '${ran.stdout}'.split('\n'))
                      if (line.startsWith('${mark}rerun 0 starts') ||
                          line.startsWith('${mark}rest 0 starts'))
                        line.substring(mark.length),
                  ],
                ],
                [
                  0,
                  ['rerun 0 starts test/a_test.dart', 'rest 0 starts 1 files'],
                ],
              );
            },
          );

          test(
            'then that run expects a quarter more than the 450 MB run\'s peak: the run cut short, the rerun and the rest taught "land notes tests" nothing (S537).',
            () {
              expect(expected, '${(peak * 1.25).round()}');
            },
          );
        },
      );
    },
  );

  test(
    'Given GUARD_ECHO=1, '
    'when a run that prints "one", then "two" on its errors, is guarded, '
    'then the guard\'s own output holds them in that order, as its log does.',
    () async {
      final folder = await scratchFolder('guard');

      final run = await _guarded(folder, [
        'bash',
        '-c',
        'echo one; echo two >&2',
      ], echo: true);

      expect(
        [
          run.output.where((line) => !line.startsWith('GUARD')),
          run.log.where((line) => !line.startsWith('GUARD')),
        ],
        [
          ['one', 'two'],
          ['one', 'two'],
        ],
      );
    },
  );

  test(
    'Given a run that prints tool/ci/app.sh\'s batches\' output, each line after its batch\'s name: batch_001\'s widget test failing, Flutter\'s exception block and where its expectation failed written before its failing line, batch_002\'s test failing, its lines between batch_001\'s, and app.sh\'s word on batch_002, then exits 1, '
    'when it is guarded, '
    'then the guard\'s digest of it names each failing test, then its own lines alone, each without its batch\'s name, batch_002\'s first, as its batch\'s next test line came first (S538).',
    () async {
      final folder = await scratchFolder('guard');
      await File('$folder/output').writeAsString('''
[batch_001] 00:01 +0: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens
[batch_002] 00:01 +0: /tmp/atlas/test/theme/colors_test.dart: the accent reads
[batch_001] ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══════════════════════════
[batch_002] 00:01 +0 -1: /tmp/atlas/test/theme/colors_test.dart: the accent reads [E]
[batch_001] The following TestFailure was thrown running a test:
[batch_002]   Expected: 'teal'
[batch_001] Expected: exactly one matching candidate
[batch_002]     Actual: 'grey'
[batch_001]   Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">
[batch_002]   package:matcher                     expect
[batch_001] When the exception was thrown, this was the stack:
[batch_001] #0      fail (package:matcher/src/expect/expect.dart:149:31)
[batch_002] 00:02 +0 -1: Some tests failed.
[batch_001] This was caught by the test expectation on the following line:
app.sh: batch_002, 1 files, failed in 2 s
[batch_001]   file:///tmp/atlas/test/widgets/notes_test.dart line 12
[batch_001] 00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]
[batch_001]   Test failed. See exception logs above.
[batch_001] 00:02 +0 -1: Some tests failed.
''');

      final run = await _guarded(folder, ['bash', '-c', 'cat output; exit 1']);

      expect(
        run.output
            .skipWhile((line) => !line.startsWith('GUARD SUMMARY: '))
            .skip(1),
        [
          '--- /tmp/atlas/test/theme/colors_test.dart: the accent reads',
          "  Expected: 'teal'",
          "    Actual: 'grey'",
          '--- /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens',
          '  The following TestFailure was thrown running a test:',
          '  Expected: exactly one matching candidate',
          '    Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">',
          '  at file:///tmp/atlas/test/widgets/notes_test.dart line 12',
        ],
      );
    },
  );
}

/// The guard, at this checkout's path.
final _guard = File(
  '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
).absolute.path;

/// A command, its words ending in [mark], that holds [megabytes] MB for
/// three seconds, as the guard samples it each second (mechanics only).
List<String> _holding(int megabytes, String mark) => [
  'python3',
  '-c',
  'import time; held = b"a" * ($megabytes * 1048576); time.sleep(3)',
  mark,
];

/// What a part's tests do in a land whose first run fails (S537;
/// mechanics only): hold 700 MB, write a report that counts two files,
/// name test/a_test.dart's test failing, then wait till they're ended,
/// noting each INT they take in the file their first word names, and
/// ending on it with 1, as dart test's do whatever INT they start with.
const _failingThenWaiting = r'''
import os, signal, sys, time
held = b"a" * (700 * 1048576)
with open(os.environ["RUDDR_TESTS_REPORT"], "w") as report:
    report.write('{"type":"start"}\n{"count":2,"type":"allSuites"}\n')
def took(*_):
    with open(sys.argv[1], "a") as noted:
        noted.write("INT\n")
    sys.exit(1)
signal.signal(signal.SIGINT, took)
print("00:01 +0 -1: test/a_test.dart: a test [E]", flush=True)
while True:
    time.sleep(1)
''';

/// The names of the guard's settings.
final _guardSettings = RegExp(
  r'^(GUARD_\w+|MAX_MEMORY|MAX_CPUS|MIN_AVAILABLE_MB|MIN_DISK_MB|'
  r'MAX_QUIET_SECONDS|SAMPLE_SECONDS)$',
);

var _runs = 0;

/// The guard's settings of a run in [folder] ([_guarded]): over [folder]'s
/// history, ledger and temp root and no drive, at the small profile capped
/// at 1G, started at once, sampled each second, keeping no floor, by this
/// checkout's own copy of the guard (L526).
Map<String, String> _settingsOf(String folder) => {
  'GUARD_OWN_COPY': '1',
  'GUARD_STATE': '$folder/state',
  'GUARD_TMP_ROOT': '$folder/tmp',
  'GUARD_DRIVE': '$folder/no-drive',
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '1G',
  'MAX_CPUS': '1',
  'GUARD_WAIT': '0',
  'GUARD_CPU_WAIT': '0',
  'MIN_AVAILABLE_MB': '0',
  'MIN_DISK_MB': '0',
  'SAMPLE_SECONDS': '1',
};

/// The guard's words for a land's step, with [_settingsOf] [folder]'s.
String _guardWords(String folder) => [
  for (final MapEntry(:key, :value) in _settingsOf(folder).entries)
    '$key=$value',
  _guard,
].join(' ');

/// Runs [command] under the guard in [folder], or [at] when given, named
/// [name] when given, with [echo] as GUARD_ECHO, with [_settingsOf]
/// [folder]'s (mechanics only): its exit, the figures of its summary by
/// name, the lines of its own output and of its log.
Future<
  ({
    int exit,
    Map<String, String> summary,
    List<String> output,
    List<String> log,
  })
>
_guarded(
  String folder,
  List<String> command, {
  String? name,
  String? at,
  bool echo = false,
}) async {
  final log = '$folder/run-${_runs++}.log';
  final ran = await Process.run(
    _guard,
    [log, ...command],
    workingDirectory: at ?? folder,
    includeParentEnvironment: false,
    environment: {
      for (final MapEntry(:key, :value) in Platform.environment.entries)
        if (!_guardSettings.hasMatch(key)) key: value,
      ..._settingsOf(folder),
      'GUARD_KEY': ?name,
      if (echo) 'GUARD_ECHO': '1',
    },
  );
  final output = '${ran.stdout}'.split('\n').where((line) => line.isNotEmpty);
  final summary = output.lastWhere(
    (line) => line.startsWith('GUARD SUMMARY: '),
  );
  return (
    exit: ran.exitCode,
    summary: {
      for (final figure
          in summary.substring('GUARD SUMMARY: '.length).split(' '))
        figure.split('=').first: figure.split('=').last,
    },
    output: output.toList(),
    log: File(log).readAsLinesSync(),
  );
}
