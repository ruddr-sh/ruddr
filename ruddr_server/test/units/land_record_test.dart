import 'dart:io';

import 'package:ruddr_server/src/units/land_record.dart';
import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../projects/support/folders.dart' show scratchFolder;
import '../team/support/team_support.dart' show gitRepository;
import 'support/recorded_checks.dart';

/// The record a check here writes of what ran, as its last act (S885;
/// lands.md, *Checked on your machine*): a check stands for a pass by it
/// alone, never by its exit or its log.
void main() {
  /// Part server's tests, [command], run again by [rerun], its files line
  /// [files]; none for one that lists none.
  LandStep tests(String command, {String? rerun, String? files}) => (
    part: 'server',
    tests: true,
    command: command,
    rerun: rerun,
    files: files,
    changed: [],
    guard: null,
  );

  group(
    'Given a worktree whose part server lists test/a_test.dart and test/b_test.dart, and whose tests pass the one test of each whole in their report,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        final fakes = await nightlyFakes();
        steps = [
          tests(
            'FAKES=$fakes bash $fakes/tests.sh test/a_test.dart test/b_test.dart',
            files: r'printf "%s\n" test/a_test.dart test/b_test.dart',
          ),
        ];
      });

      group('when they\'re checked as c0ffee\'s,', () {
        late ({int exit, String record, String script}) check;

        setUpAll(() async {
          check = await recordedCheck(worktree, steps, of: 'c0ffee 1');
        });

        test(
          'then the record stands for a pass, with two tests green.',
          () async {
            expect(await saysOf(check, of: 'c0ffee 1'), (
              green: 2,
              short: null,
            ));
          },
        );

        test(
          'then it stands for no pass of another commit\'s check, decade\'s.',
          () async {
            expect(await saysOf(check, of: 'decade 1'), (
              green: 0,
              short: 'its check\'s record of what ran is another check\'s',
            ));
          },
        );

        test(
          'then it stands for no pass of a later check of c0ffee\'s.',
          () async {
            expect(await saysOf(check, of: 'c0ffee 2'), (
              green: 0,
              short: 'its check\'s record of what ran is another check\'s',
            ));
          },
        );

        test(
          'then it stands for no pass of a check that was to run part web\'s tests too.',
          () async {
            final says = await saysOf(
              check,
              of: 'c0ffee 1',
              plan: const [
                (part: 'server', tests: true, lists: true),
                (part: 'web', tests: true, lists: true),
              ],
            );

            expect(
              says.short,
              'its check\'s record says nothing of the web part\'s tests',
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part server lists test/a_test.dart to test/d_test.dart, and whose tests pass the first three whole in their report, run nothing of test/d_test.dart, and end with exit 0,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        final fakes = await nightlyFakes();
        steps = [
          tests(
            'FAKES=$fakes UNRUN=test/d_test.dart bash $fakes/tests.sh '
            '${_fourFiles.join(' ')}',
            files: 'printf "%s\\n" ${_fourFiles.join(' ')}',
          ),
        ];
      });

      test(
        'when they\'re checked, '
        'then the record is short of test/d_test.dart, so it stands for no pass, though the check ended with exit 0.',
        () async {
          final check = await recordedCheck(worktree, steps, of: 'c0ffee 1');

          expect(check.exit, 0);
          expect(
            (await saysOf(check, of: 'c0ffee 1')).short,
            'a file the server part lists never ran whole, though its tests '
            'passed: test/d_test.dart',
          );
        },
      );

      test(
        'when they\'re checked, test/d_test.dart one that runs on another platform alone, '
        'then the record stands for a pass, with three tests green.',
        () async {
          final check = await recordedCheck(
            worktree,
            steps,
            of: 'c0ffee 1',
            elsewhere: ['test/d_test.dart'],
          );

          expect(await saysOf(check, of: 'c0ffee 1'), (green: 3, short: null));
        },
      );
    },
  );

  group(
    'Given a worktree whose part server lists test/a_test.dart to test/d_test.dart, and whose tests fail test/a_test.dart\'s test and pass the others whole,',
    () {
      late String worktree;
      late String fakes;

      setUp(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await nightlyFakes();
      });

      /// Those tests, run again by [rerun], which is given the files.
      List<LandStep> failingFirst({required String rerun}) => [
        tests(
          'FAKES=$fakes BROKEN=test/a_test.dart bash $fakes/tests.sh '
          '${_fourFiles.join(' ')}',
          rerun: rerun,
          files: 'printf "%s\\n" ${_fourFiles.join(' ')}',
        ),
      ];

      test(
        'when they\'re checked, and their rerun passes each file it\'s given whole, '
        'then the record stands for a pass, each file\'s test counted once.',
        () async {
          final check = await recordedCheck(
            worktree,
            failingFirst(rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"'),
            of: 'c0ffee 1',
          );

          expect(await saysOf(check, of: 'c0ffee 1'), (green: 4, short: null));
        },
      );

      test(
        'when they\'re checked, and their rerun ends with exit 0 having run nothing of test/a_test.dart, '
        'then the record is short of test/a_test.dart, so it stands for no pass.',
        () async {
          final check = await recordedCheck(
            worktree,
            failingFirst(
              rerun:
                  'FAKES=$fakes UNRUN=test/a_test.dart '
                  'bash $fakes/tests.sh "\$@"',
            ),
            of: 'c0ffee 1',
          );

          expect(check.exit, 0);
          expect(
            (await saysOf(check, of: 'c0ffee 1')).short,
            'a file the server part lists never ran whole, though its tests '
            'passed: test/a_test.dart',
          );
        },
      );

      test(
        'when they\'re checked, and their rerun fails test/a_test.dart\'s test again, '
        'then the check fails, and leaves no record.',
        () async {
          final check = await recordedCheck(
            worktree,
            failingFirst(
              rerun:
                  'FAKES=$fakes BROKEN=test/a_test.dart '
                  'bash $fakes/tests.sh "\$@"',
            ),
            of: 'c0ffee 1',
          );

          expect(check.exit, 1);
          expect(await File(check.record).exists(), isFalse);
        },
      );
    },
  );

  group(
    'Given a worktree whose part server\'s files line fails with exit 3, and whose tests pass test/a_test.dart whole and end with exit 0,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        final fakes = await nightlyFakes();
        steps = [
          tests(
            'FAKES=$fakes bash $fakes/tests.sh test/a_test.dart',
            files: 'exit 3',
          ),
        ];
      });

      test(
        'when they\'re checked, '
        'then the record stands for no pass, as nothing tells what they were to run.',
        () async {
          final check = await recordedCheck(worktree, steps, of: 'c0ffee 1');

          expect(
            (await saysOf(check, of: 'c0ffee 1')).short,
            'nothing tells whether the server part\'s tests all ran: their '
            'files line failed with exit 3',
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose part server lists test/a_test.dart, whose tests pass one of its tests and skip another, as their report says,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        steps = [
          tests(r'''
cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":2},"type":"group"}
{"test":{"id":2,"name":"a test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","skipped":false,"hidden":false,"type":"testDone"}
{"test":{"id":3,"name":"another","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":3,"result":"success","skipped":true,"hidden":false,"type":"testDone"}
JSON
''', files: 'echo test/a_test.dart'),
        ];
      });

      test(
        'when they\'re checked, '
        'then the record stands for a pass, with one test green.',
        () async {
          final check = await recordedCheck(worktree, steps, of: 'c0ffee 1');

          expect(await saysOf(check, of: 'c0ffee 1'), (green: 1, short: null));
        },
      );
    },
  );

  group(
    'Given the record of a check of c0ffee\'s that ran test/a_test.dart, the one file its part server lists, whole,',
    () {
      const plan = [(part: 'server', tests: true, lists: true)];
      late File record;

      setUp(() async {
        record = File('${await scratchFolder('land-record')}/land.ran');
        await record.writeAsString('''
ruddr-land-record 1
of c0ffee 1
part tests server
in /tmp/atlas
given test/a_test.dart
ended test/a_test.dart
tests 1 0 0
end
''');
      });

      test(
        'when it\'s gone, '
        'then the check stands for no pass.',
        () async {
          await record.delete();

          final says = await landRecordAt(
            record.path,
            of: 'c0ffee 1',
            plan: plan,
          );

          expect(says.short, 'its check left no record of what ran');
        },
      );

      test(
        'when its last lines are cut, '
        'then the check stands for no pass.',
        () async {
          final lines = await record.readAsLines();
          await record.writeAsString('${lines.take(6).join('\n')}\n');

          final says = await landRecordAt(
            record.path,
            of: 'c0ffee 1',
            plan: plan,
          );

          expect(says.short, 'its check\'s record of what ran can\'t be read');
        },
      );
    },
  );
}

/// The files a part lists: `test/a_test.dart` to `test/d_test.dart`.
const _fourFiles = [
  'test/a_test.dart',
  'test/b_test.dart',
  'test/c_test.dart',
  'test/d_test.dart',
];
