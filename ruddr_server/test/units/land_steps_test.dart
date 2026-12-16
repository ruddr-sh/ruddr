import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;

/// A land's check a step at a time, its script run as a land runs it
/// (S469; SPEC §19, *A check that fails on tests alone*): a part's tests
/// that fail run again from the worktree as they found it, what their
/// first run wrote there gone first, the index and the files git holds no
/// copy of among it; and a failing widget test's record reads the
/// expectation Flutter's framework wrote before its failing line, as the
/// guard's digest does.
void main() {
  group(
    'Given a worktree whose part notes\' check makes an untracked cache holding "original", '
    'and whose tests write "changed" over it, name a failing test and fail with exit 1,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        steps = [
          _check('notes', 'echo original > cache'),
          _tests(
            'notes',
            'echo changed > cache; echo "$_failing"; exit 1',
            rerun: 'cat cache',
          ),
        ];
      });

      group('when the land\'s steps run, its rerun reading the cache,', () {
        late LandStepsRan ran;

        setUpAll(() async {
          ran = await _run(worktree, steps);
        });

        test(
          'then the rerun reads "original", as the check made it, not as the first run left it (S469; SPEC §19).',
          () {
            expect(ran.reruns.single.output.toString(), 'original\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree that ignores .dart_tool/, whose part notes\' check makes .dart_tool/kernel holding "check", '
    'and whose tests write "tests" over it, name a failing test and fail with exit 1,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await File('$worktree/.gitignore').writeAsString('.dart_tool/\n');
        await _git(worktree, ['add', '.gitignore']);
        steps = [
          _check('notes', 'mkdir .dart_tool && echo check > .dart_tool/kernel'),
          _tests(
            'notes',
            'echo tests > .dart_tool/kernel; echo "$_failing"; exit 1',
            rerun: 'cat .dart_tool/kernel',
          ),
        ];
      });

      group('when the land\'s steps run, its rerun reading the kernel,', () {
        late LandStepsRan ran;

        setUpAll(() async {
          ran = await _run(worktree, steps);
        });

        test(
          'then the rerun reads "check", as the check made it, not as the first run left it (S469; SPEC §19).',
          () {
            expect(ran.reruns.single.output.toString(), 'check\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose staged land holds notes.txt, "land", '
    'and whose part notes\' tests write and stage "tests" over it, name a failing test and fail with exit 1,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await File('$worktree/notes.txt').writeAsString('land\n');
        await _git(worktree, ['add', 'notes.txt']);
        steps = [
          _tests(
            'notes',
            'echo tests > notes.txt; git add notes.txt; echo "$_failing"; '
                'exit 1',
            rerun: 'git show :notes.txt; cat notes.txt',
          ),
        ];
      });

      group(
        'when the land\'s steps run, its rerun reading notes.txt as staged and as it is,',
        () {
          late LandStepsRan ran;

          setUpAll(() async {
            ran = await _run(worktree, steps);
          });

          test(
            'then the rerun reads "land" twice, the land\'s index and its file, not the first run\'s (S469; SPEC §19).',
            () {
              expect(ran.reruns.single.output.toString(), 'land\nland\n');
            },
          );
        },
      );
    },
  );

  test(
    'Given the output of a widget test that failed, Flutter\'s exception block, its expectation in it, written before its failing line, '
    'when its failure is read, then it holds its failing line, the block\'s words up to its stack, and the lines after it, as the guard\'s digest reads them (S469).',
    () {
      const output = '''
00:01 +0: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens
══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══════════════════════════
The following TestFailure was thrown running a test:
Expected: exactly one matching candidate
  Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">
When the exception was thrown, this was the stack:
#0      fail (package:matcher/src/expect/expect.dart:149:31)
00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]
  Test failed. See exception logs above.
  The test description was: the sidebar opens
00:02 +0 -1: Some tests failed.
''';

      final failure = failureIn(output, (
        file: '/tmp/atlas/test/widgets/notes_test.dart',
        name: 'the sidebar opens',
      ));

      expect(failure.split('\n'), [
        '00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]',
        'The following TestFailure was thrown running a test:',
        'Expected: exactly one matching candidate',
        '  Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">',
        '  Test failed. See exception logs above.',
        '  The test description was: the sidebar opens',
      ]);
    },
  );
}

/// What a part's tests print of a test that failed, as dart test does.
const _failing = '00:01 +0 -1: test/notes_test.dart: a note [E]';

/// Part [part]'s check, [command].
LandStep _check(String part, String command) =>
    (part: part, tests: false, command: command, rerun: null, changed: []);

/// Part [part]'s tests, [command], run again by [rerun].
LandStep _tests(String part, String command, {required String rerun}) =>
    (part: part, tests: true, command: command, rerun: rerun, changed: []);

/// How [steps] ran as a land's check in [worktree], as its log says.
Future<LandStepsRan> _run(String worktree, List<LandStep> steps) async {
  final ran = await Process.run(
    '/bin/bash',
    ['-c', landStepsScript('qa', steps)],
    workingDirectory: worktree,
    environment: scratchGit,
  );
  return LandStepsRan.read(ran.stdout as String, 'qa');
}

/// Runs git with [args] in [folder].
Future<void> _git(String folder, List<String> args) async {
  final ran = await Process.run(
    'git',
    args,
    workingDirectory: folder,
    environment: scratchGit,
  );
  if (ran.exitCode != 0) throw StateError('git $args: ${ran.stderr}');
}
