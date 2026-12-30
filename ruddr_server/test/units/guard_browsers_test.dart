import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/process_runs.dart' show endStillRunning, runs;
import 'support/guard_runs.dart';

/// A browser a guarded run leaves running ends with it (L750;
/// guarded-test.sh, `end_browsers`): a snap moves its Chromium into a scope
/// of its own, which the end of the run's doesn't reach. The guard ends
/// each program whose command names a `--user-data-dir` in the run's
/// temporary folder, and as it starts, those of the runs no longer going,
/// and never one whose profile is elsewhere or whose run goes on. The
/// browsers here are stand-ins of that name, each started by its run in a
/// scope of its own; each guard is this checkout's, over a ledger and a
/// folder in memory of the test's own.
void main() {
  group(
    'Given a run that starts a browser in a scope of its own, as a snap does, its profile in the run\'s temporary folder, '
    'and another so, its profile in a home folder,',
    () {
      late String folder;
      late Map<String, String> settings;
      late List<String> command;

      setUp(() async {
        folder = await scratchFolder('guard');
        settings = {..._atOnce, 'GUARD_MEMORY': await scratchFolder('memory')};
        command = _starts([
          _browser(folder, 'its-own', profile: r'$TMPDIR/profile'),
          _browser(folder, 'at-home', profile: '$folder/home/profile'),
        ]);
      });

      group('when the run ends,', () {
        late int itsOwn;
        late int atHome;

        setUp(() async {
          final run = await GuardRun.start(folder, settings, command);
          await run.ended;
          itsOwn = await _pidOf(folder, 'its-own');
          atHome = await _pidOf(folder, 'at-home');
        });

        test('then the one with its profile in its folder has ended.', () {
          expect(runs(itsOwn), isFalse);
        });

        test('then the one with its profile in the home folder goes on.', () {
          expect(runs(atHome), isTrue);
        });
      });
    },
  );

  test(
    'Given a run that starts a browser that ignores being asked to end, its profile in the run\'s temporary folder, '
    'when the run ends, '
    'then the browser has ended.',
    () async {
      final folder = await scratchFolder('guard');
      final settings = {
        ..._atOnce,
        'GUARD_MEMORY': await scratchFolder('memory'),
      };
      final command = _starts([
        _browser(
          folder,
          'its-own',
          profile: r'$TMPDIR/profile',
          ignoresTerm: true,
        ),
      ]);

      final run = await GuardRun.start(folder, settings, command);
      await run.ended;

      expect(runs(await _pidOf(folder, 'its-own')), isFalse);
    },
  );

  test(
    'Given a machine with no room for a run\'s temporary folder, '
    'when a run that starts a browser ends, its profile in a home folder, '
    'then the browser goes on.',
    () async {
      final folder = await scratchFolder('guard');
      final settings = {
        ..._atOnce,
        'GUARD_MEMORY': await scratchFolder('memory'),
      };

      final run = await GuardRun.start(
        folder,
        settings,
        _starts([_browser(folder, 'at-home', profile: '$folder/home/profile')]),
        path: _noFolderPath(folder),
      );
      await run.ended;

      expect(runs(await _pidOf(folder, 'at-home')), isTrue);
    },
  );

  group(
    'Given a browser with its profile in the folder of a run, guarded-test-run.1.Ab12Cd,',
    () {
      late String folder;
      late int browser;

      setUp(() async {
        folder = await scratchFolder('runs');
        browser = await _standing(
          folder,
          'browser',
          _browser(
            folder,
            'browser',
            profile: '$folder/guarded-test-run.1.Ab12Cd/profile',
          ),
        );
      });

      test(
        'when the guard ends the browsers of that run, '
        'then it has ended.',
        () async {
          await _endsBrowsers(folder, ['guarded-test-run.1.Ab12Cd']);

          expect(runs(browser), isFalse);
        },
      );

      test(
        'when the guard ends the browsers of no run, '
        'then it goes on.',
        () async {
          await _endsBrowsers(folder, []);

          expect(runs(browser), isTrue);
        },
      );

      test(
        'when the guard ends the browsers of a run with an empty name, '
        'then it goes on.',
        () async {
          await _endsBrowsers(folder, ['']);

          expect(runs(browser), isTrue);
        },
      );
    },
  );

  test(
    'Given a browser with its profile in a folder of another shape, guarded-test-run.1.keep-data, '
    'when the guard ends the browsers of a run of that name, '
    'then it goes on.',
    () async {
      final folder = await scratchFolder('runs');
      final browser = await _standing(
        folder,
        'browser',
        _browser(
          folder,
          'browser',
          profile: '$folder/guarded-test-run.1.keep-data/profile',
        ),
      );

      await _endsBrowsers(folder, ['guarded-test-run.1.keep-data']);

      expect(runs(browser), isTrue);
    },
  );

  group(
    'Given a run whose guard was killed outright, its run then stopped, '
    'and a run that goes on, their temporary folders in one folder in memory, '
    'and in each a browser\'s profile, which that run started in a scope of its own,',
    () {
      late String folder;
      late Map<String, String> settings;
      late int left;
      late int going;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        settings = {
          ..._atOnce,
          'GUARD_MEMORY': await scratchFolder('memory'),
          'GUARD_TMP_ROOT': '',
        };
        await GuardRun.start(
          folder,
          settings,
          _starts([
            _browser(folder, 'going', profile: r'$TMPDIR/profile'),
          ], thenGoesOn: true),
        );
        going = await _pidOf(folder, 'going');

        // Last, so that no guard's start above ends its browser before the
        // run guarded next.
        final killed = await GuardRun.start(
          folder,
          settings,
          _starts([
            _browser(folder, 'left', profile: r'$TMPDIR/profile'),
          ], thenGoesOn: true),
        );
        left = await _pidOf(folder, 'left');
        final scope = scopeOf(await _pidOf(folder, 'left.run'));
        await killed.killOutright();
        await stopScope(scope);
      });

      group('when another run is guarded,', () {
        late bool leftBefore;

        setUpAll(() async {
          leftBefore = runs(left);
          final next = await GuardRun.start(folder, settings, [
            'echo',
            'ran',
          ]);
          await next.ended;
        });

        test(
          'then the browser of the stopped run, there till then, has ended.',
          () {
            expect(
              (before: leftBefore, now: runs(left)),
              (
                before: true,
                now: false,
              ),
            );
          },
        );

        test('then the browser of the run that goes on goes on too.', () {
          expect(runs(going), isTrue);
        });
      });
    },
  );
}

/// Has the guard's own `end_browsers` end the browsers of the runs [named]
/// whose folders are in [runs], and returns once it has (mechanics only).
Future<void> _endsBrowsers(String runs, List<String> named) async {
  final ended = await Process.run('bash', [
    '-uo',
    'pipefail',
    '-c',
    'eval "\$(sed -n \'/^run_named() {/p; /^browsers_in() {/,/^}/p; '
        '/^browsers_of() {/,/^}/p; /^end_browsers() {/,/^}/p\' "\$0")"; '
        'log=/dev/null; end_browsers "\$@"',
    guardScript,
    runs,
    ...named,
  ]).timeout(hangAfter);
  if (ended.exitCode != 0) throw StateError('${ended.stderr}');
}

/// A PATH first in which `mktemp` makes no folder, as on a full disk, and
/// `ps` shows none but the programs whose words name [folder], so that a
/// guard that ended more than it should would end this test's own alone
/// (mechanics only).
String _noFolderPath(String folder) {
  final found = Process.runSync('sh', ['-c', 'command -v ps']);
  writeExecutable('$folder/tools/mktemp', '#!/bin/sh\nexit 1\n');
  writeExecutable(
    '$folder/tools/ps',
    '#!/bin/sh\n'
        '${'${found.stdout}'.trim()} "\$@" | grep -F "$folder"\n',
  );
  return '$folder/tools:${Platform.environment['PATH']}';
}

/// Starts [browser], and returns its pid once it stands.
Future<int> _standing(String folder, String name, String browser) async {
  // The browser has its words of its own, or it would hold this one's open.
  await Process.run('sh', [
    '-c',
    'exec > /dev/null 2>&1; $browser',
  ]).timeout(hangAfter);
  return _pidOf(folder, name);
}

/// The settings of a small run that starts at once, whatever room this
/// machine has. Each test gives its guards a GUARD_MEMORY of its own, so
/// that none ends what this machine's own runs left.
const _atOnce = {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '256M',
  'MAX_CPUS': '1',
  'GUARD_WAIT': '0',
  'GUARD_CPU_WAIT': '0',
  'SAMPLE_SECONDS': '1',
  'MIN_AVAILABLE_MB': '0',
  'MIN_DISK_MB': '0',
};

/// The words of a shell that start a browser's stand-in in a scope of its
/// own, a program named `chromium` whose `--user-data-dir` is [profile], and
/// that go on once it stands and has its pid, and the shell's as
/// `<name>.run`, in [folder] by [name]. It stands till it's ended, by a TERM
/// unless it [ignoresTerm], or with the test (mechanics only).
String _browser(
  String folder,
  String name, {
  required String profile,
  bool ignoresTerm = false,
}) {
  final program = '$folder/$name/chromium';
  writeExecutable(
    program,
    '#!/bin/sh\n'
    '${ignoresTerm ? "trap '' TERM\n" : ''}'
    'mkfifo "\$0.stands"\n'
    'echo \$\$ > "\$0.up"\n'
    'read -r _ < "\$0.stands"\n',
  );
  addTearDown(() async {
    if (_pidIn(folder, name) case final pid?) endStillRunning([pid]);
  });
  return 'mkfifo $program.up; '
      'systemd-run --user --scope --quiet $program --user-data-dir="$profile" & '
      'read -r pid < $program.up; '
      'echo \$\$ > $folder/$name.run.pid; '
      'echo \$pid > $folder/$name.part; '
      'mv $folder/$name.part $folder/$name.pid';
}

/// A run's command that starts [browsers], then ends, or goes on till it's
/// stopped when it [thenGoesOn].
List<String> _starts(List<String> browsers, {bool thenGoesOn = false}) => [
  'sh',
  '-c',
  [...browsers, if (thenGoesOn) 'exec tail -f /dev/null'].join('; '),
];

/// The pid written as [name] in [folder], once it's there.
Future<int> _pidOf(String folder, String name) async {
  await until(() => _pidIn(folder, name) != null, what: 'the pid of $name');
  return _pidIn(folder, name)!;
}

/// The pid written as [name] in [folder] so far; null for none.
int? _pidIn(String folder, String name) {
  final file = File('$folder/$name.pid');
  return file.existsSync()
      ? int.tryParse(file.readAsStringSync().trim())
      : null;
}
