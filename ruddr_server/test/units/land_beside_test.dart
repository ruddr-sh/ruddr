import 'dart:io';

import 'package:ruddr_server/src/shell_word.dart';
import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;

/// A part's check that starts steps beside it with tool/beside.sh (S498;
/// S471's map, item 3), as the server part's batches beside its
/// analysis, run as a land runs its steps (S469): each step is waited
/// for before the part's tests, whether the check passed or failed, and
/// one that fails fails the check with its own words and a line naming
/// it. Each step's end comes after the analysis', as the analysis holds a
/// pipe open that the step reads to its end, so the check's end alone
/// can't tell it.
void main() {
  group(
    'Given the server part\'s check, whose batches, started beside its analysis, fail with exit 3 once the analysis ended, saying "no batches here", '
    'and its tests,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await _fifo(worktree, 'analysed');
        steps = [
          _check(
            _beside(
              {
                'batches':
                    'cat analysed > /dev/null; echo "no batches here" >&2; exit 3',
              },
              'exec 3> analysed; echo analysis passed',
            ),
          ),
          _tests('echo tests ran'),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({String output, LandStepsRan ran}) checked;

        setUpAll(() async {
          checked = await _run(worktree, steps);
        });

        test(
          'then the check failed as the server part\'s check, with exit 3 (S498).',
          () {
            expect(checked.ran.failed, (part: 'server', tests: false, exit: 3));
          },
        );

        test('then its tests never started.', () {
          expect(checked.ran.steps, hasLength(1));
        });

        test(
          'then its output ends with the batches\' words, then a line naming them with their exit (S498).',
          () {
            expect(
              withoutStepLines(checked.output, 'qa').trim().split('\n'),
              [
                'analysis passed',
                'no batches here',
                'batches, started beside the check, failed with exit 3',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given the server part\'s check, whose batches, started beside its analysis, write batch_000 to batches.txt once the analysis ended, '
    'and its tests, which read batches.txt,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await _fifo(worktree, 'analysed');
        steps = [
          _check(
            _beside(
              {
                'batches':
                    'cat analysed > /dev/null; echo batch_000 > batches.txt',
              },
              'exec 3> analysed',
            ),
          ),
          _tests('cat batches.txt'),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({String output, LandStepsRan ran}) checked;

        setUpAll(() async {
          checked = await _run(worktree, steps);
        });

        test('then its check and its tests each passed.', () {
          expect(checked.ran.steps, [
            (part: 'server', tests: false, exit: 0),
            (part: 'server', tests: true, exit: 0),
          ]);
        });

        test(
          'then its tests read batch_000, as the batches wrote it before they started (S498).',
          () {
            expect(
              withoutStepLines(checked.output, 'qa').trim().split('\n').last,
              'batch_000',
            );
          },
        );
      });
    },
  );

  group(
    'Given the server part\'s check, whose analysis fails with exit 2, saying "analysis failed", '
    'and whose batches, started beside it, fail with exit 3 once the analysis ended, saying "no batches here",',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await _fifo(worktree, 'analysed');
        steps = [
          _check(
            _beside(
              {
                'batches':
                    'cat analysed > /dev/null; echo "no batches here" >&2; exit 3',
              },
              'exec 3> analysed; echo "analysis failed"; exit 2',
            ),
          ),
          _tests('echo tests ran'),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({String output, LandStepsRan ran}) checked;

        setUpAll(() async {
          checked = await _run(worktree, steps);
        });

        test(
          'then the check failed as the server part\'s check, with the analysis\' exit 2 (S498).',
          () {
            expect(checked.ran.failed, (part: 'server', tests: false, exit: 2));
          },
        );

        test('then its tests never started.', () {
          expect(checked.ran.steps, hasLength(1));
        });

        test(
          'then its output ends with the batches\' words, then a line naming them with their exit, as the check waited for them (S498).',
          () {
            expect(
              withoutStepLines(checked.output, 'qa').trim().split('\n'),
              [
                'analysis failed',
                'no batches here',
                'batches, started beside the check, failed with exit 3',
              ],
            );
          },
        );
      });
    },
  );
}

/// tool/beside.sh's command that starts each of [beside], by its name,
/// beside [check].
String _beside(Map<String, String> beside, String check) => [
  shellWord('${Directory.current.path}/tool/beside.sh'),
  for (final MapEntry(key: name, value: command) in beside.entries) ...[
    '--beside',
    shellWord(name),
    shellWord(command),
  ],
  '--',
  shellWord(check),
].join(' ');

/// The server part's check, [command].
LandStep _check(String command) => (
  part: 'server',
  tests: false,
  command: command,
  rerun: null,
  files: null,
  changed: [],
  guard: null,
);

/// The server part's tests, [command], which never run again and run to
/// their end.
LandStep _tests(String command) => (
  part: 'server',
  tests: true,
  command: command,
  rerun: null,
  files: null,
  changed: [],
  guard: null,
);

/// Makes a named pipe [name] in [folder].
Future<void> _fifo(String folder, String name) async {
  final made = await Process.run('mkfifo', ['$folder/$name']);
  if (made.exitCode != 0) throw StateError('mkfifo $name: ${made.stderr}');
}

/// The output of [steps] run as a land's check in [worktree], its error
/// output in it, and how they ran, as its log says.
Future<({String output, LandStepsRan ran})> _run(
  String worktree,
  List<LandStep> steps,
) async {
  // Its error output in its output, as a land's log holds both.
  final ran = await Process.run(
    '/bin/bash',
    ['-c', 'exec 2>&1\n${landStepsScript('qa', steps)}'],
    workingDirectory: worktree,
    environment: scratchGit,
  );
  final output = ran.stdout as String;
  return (output: output, ran: LandStepsRan.read(output, 'qa'));
}
