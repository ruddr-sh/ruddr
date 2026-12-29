import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// No guarded run starts while Linux's own disk, `/`, has less than 25 GB
/// free for its users, whatever the drives of the guard's settings file
/// have, and one going goes on (S764). A line of the file for `/` sets
/// another floor, and one for a folder on that disk counts in its place.
/// Each runs this checkout's guard in a scratch folder, as on a machine
/// that isn't GitHub's unless it says so, with a stand-in for `df` that
/// gives `/` and the settings' drives the room each test names.
void main() {
  late String folder;

  setUp(() async {
    folder = await newScratch('guard-linux-disk');
  });

  group(
    'Given a drive that must keep 90 GB, with 100 free, and Linux\'s disk with 21,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/': (users: 21, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it waits for Linux\'s disk alone, and says what it has and needs.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'Linux\'s disk has 21 GB free, this run waits for 25',
          ]);
        },
      );

      test(
        'when Linux\'s disk has 25 GB again while a run waits for it, '
        'then the run starts.',
        () async {
          final run = await _guarded(folder, path, _run);
          await run.firstWait;
          _disks(folder, {
            '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
            '/': (users: 25, root: 0, on: '/'),
          });
          await run.ended;

          expect(run.logLines, contains('ran'));
        },
      );
    },
  );

  group(
    'Given a drive that must keep 90 GB, with 88 free, and Linux\'s disk with 25,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 88, root: 0, on: '/mnt/harbor'),
          '/': (users: 25, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it waits for the drive alone, and says what it has and needs.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'the drive of /mnt/harbor has 88 GB free, this run waits for 90',
          ]);
        },
      );
    },
  );

  group(
    'Given a drive that must keep 90 GB, with 88 free, and Linux\'s disk with 21,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 88, root: 0, on: '/mnt/harbor'),
          '/': (users: 21, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it waits for both, and says what each has and needs.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'the drive of /mnt/harbor has 88 GB free, this run waits for 90',
            'Linux\'s disk has 21 GB free, this run waits for 25',
          ]);
        },
      );
    },
  );

  group(
    'Given a drive that must keep 90 GB, with 100 free, and Linux\'s disk with 25,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/': (users: 25, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it starts without waiting.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect([wait, run.logLines.contains('ran')], [null, true]);
        },
      );
    },
  );

  group(
    'Given two drives that must keep 90 GB each, the first with 100 free and the second with 88,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, [
          '90000000000 /mnt/harbor',
          '90000000000 /mnt/tide',
        ]);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/mnt/tide': (users: 88, root: 0, on: '/mnt/tide'),
          '/': (users: 100, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it waits for the second drive alone, and says what it has and needs.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'the drive of /mnt/tide has 88 GB free, this run waits for 90',
          ]);
        },
      );
    },
  );

  group(
    'Given two drives that must keep 90 GB each, with 100 free on both,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, [
          '90000000000 /mnt/harbor',
          '90000000000 /mnt/tide',
        ]);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/mnt/tide': (users: 100, root: 0, on: '/mnt/tide'),
          '/': (users: 100, root: 0, on: '/'),
        });
      });

      test(
        'when the second falls to 88 GB free while a run is going, '
        'then the run is stopped, and the guard says which drive it was for.',
        () async {
          final run = await _guarded(folder, path, _untilTold(folder));
          await until(() => _looks(run) > 0, what: 'the guard\'s first look');
          _disks(folder, {
            '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
            '/mnt/tide': (users: 88, root: 0, on: '/mnt/tide'),
            '/': (users: 100, root: 0, on: '/'),
          });
          await run.ended;

          expect(
            [
              for (final line in run.lines)
                if (line.endsWith(', killing the run')) line,
            ],
            [
              'GUARD: the drive of /mnt/tide has 88000000000 bytes free, under its 90000000000 floor, killing the run',
            ],
          );
        },
      );
    },
  );

  group(
    'Given no settings of the guard\'s, and Linux\'s disk with 21 GB free,',
    () {
      late String path;

      setUp(() {
        path = _disks(folder, {'/': (users: 21, root: 0, on: '/')});
      });

      test(
        'when a run is guarded, '
        'then it waits for that disk.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'Linux\'s disk has 21 GB free, this run waits for 25',
          ]);
        },
      );
    },
  );

  group(
    'Given Linux\'s disk with 21 GB free for its users and 30 more for root,',
    () {
      late String path;

      setUp(() {
        path = _disks(folder, {'/': (users: 21, root: 30, on: '/')});
      });

      test(
        'when a run is guarded, '
        'then it waits, by its users\' 21.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'Linux\'s disk has 21 GB free, this run waits for 25',
          ]);
        },
      );
    },
  );

  group(
    'Given a machine of GitHub\'s with 14 GB free on its disk,',
    () {
      late Map<String, String> machine;
      late String path;

      setUp(() {
        machine = {'GITHUB_ACTIONS': 'true'};
        path = _disks(folder, {'/': (users: 14, root: 0, on: '/')});
      });

      test(
        'when a run is guarded, '
        'then it starts without waiting.',
        () async {
          final run = await _guarded(folder, path, _run, machine: machine);
          final wait = await run.firstWait;

          expect([wait, run.logLines.contains('ran')], [null, true]);
        },
      );
    },
  );

  group(
    'Given Linux\'s disk with 26 GB free,',
    () {
      late String path;

      setUp(() {
        path = _disks(folder, {'/': (users: 26, root: 0, on: '/')});
      });

      test(
        'when it falls to 21 while a run is going, '
        'then the run ends by itself.',
        () async {
          final run = await _guarded(folder, path, _untilTold(folder));
          await until(() => _looks(run) > 0, what: 'the guard\'s first look');
          _disks(folder, {'/': (users: 21, root: 0, on: '/')});
          final before = _looks(run);
          await until(
            () => _looks(run) > before + 1,
            what: 'two looks with 21 GB free',
          );
          await File('$folder/told').create();
          final exit = await run.ended;

          expect([exit, run.logLines.contains('ran')], [0, true]);
        },
      );
    },
  );

  group(
    'Given settings that have Linux\'s disk keep 20 GB, and 21 free on it,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor', '20000000000 /']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/': (users: 21, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it starts without waiting.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect([wait, run.logLines.contains('ran')], [null, true]);
        },
      );
    },
  );

  group(
    'Given settings that have Linux\'s disk keep 40 GB, and 30 free on it,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor', '40000000000 /']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/': (users: 30, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it waits for those 40.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'Linux\'s disk has 30 GB free, this run waits for 40',
          ]);
        },
      );

      test(
        'when the line of Linux\'s disk is taken out while a run waits by it, '
        'then the run starts, by the guard\'s own 25.',
        () async {
          final run = await _guarded(folder, path, _run);
          await run.firstWait;
          await _settings(folder, ['90000000000 /mnt/harbor']);
          await run.ended;

          expect(run.logLines, contains('ran'));
        },
      );
    },
  );

  group(
    'Given settings that have a folder on Linux\'s disk keep 30 GB, and 21 free on it,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['30000000000 /home/harbor']);
        path = _disks(folder, {
          '/home/harbor': (users: 21, root: 0, on: '/'),
          '/': (users: 21, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it waits for that folder\'s 30 alone.',
        () async {
          final run = await _guarded(folder, path, _run);
          final wait = await run.firstWait;

          expect(_disksIn(wait), [
            'the drive of /home/harbor has 21 GB free, this run waits for 30',
          ]);
        },
      );
    },
  );

  group(
    'Given settings whose second line names no disk,',
    () {
      late String path;

      setUp(() async {
        await _settings(folder, ['90000000000 /mnt/harbor', '40000000000']);
        path = _disks(folder, {
          '/mnt/harbor': (users: 100, root: 0, on: '/mnt/harbor'),
          '/': (users: 100, root: 0, on: '/'),
        });
      });

      test(
        'when a run is guarded, '
        'then it is refused, with what a line needs.',
        () async {
          final run = await _guarded(folder, path, _run);
          final exit = await run.ended;

          expect(
            [exit, run.lines],
            [
              2,
              [
                'GUARD: $folder/drive needs a line for each disk, <min free bytes> <path>',
              ],
            ],
          );
        },
      );
    },
  );
}

/// What each run does, and says.
const _run = ['echo', 'ran'];

/// The same, once the file `told` stands in [folder].
List<String> _untilTold(String folder) => [
  'sh',
  '-c',
  'until [ -e "$folder/told" ]; do sleep 0.1; done; echo ran',
];

/// Writes [lines] as the settings file of [folder]'s guard.
Future<void> _settings(String folder, List<String> lines) =>
    File('$folder/drive').writeAsString('${lines.join('\n')}\n');

/// Gives each path of [disks] its room from now on, for the runs of
/// [folder], and returns the PATH they read it by.
String _disks(String folder, Map<String, DiskRoom> disks) =>
    roomsPath('$folder/tools', const {}, disks: disks);

/// Guards [command] in [folder], with its settings file, if it has one, and
/// the `df` of [path], on a machine that sets [machine], one that isn't
/// GitHub's unless it says so, waiting for nothing else a machine can lack.
Future<GuardRun> _guarded(
  String folder,
  String path,
  List<String> command, {
  Map<String, String> machine = const {'GITHUB_ACTIONS': ''},
}) => GuardRun.start(
  folder,
  {
    'GUARD_PROFILE': 'small',
    'MAX_MEMORY': '256M',
    'MAX_CPUS': '1',
    'GUARD_CPU_WAIT': '0',
    'MIN_AVAILABLE_MB': '0',
    'MIN_DISK_MB': '-999999999',
    'SAMPLE_SECONDS': '1',
    'GUARD_DRIVE': '$folder/drive',
    ...machine,
  },
  command,
  path: path,
);

/// The disks that [wait], a guard's line, says its run waits for.
List<String> _disksIn(String? wait) => [
  for (final part in (wait ?? '').split('; '))
    if (part.contains(', this run waits for ')) part,
];

/// How often [run]'s guard has looked at the machine since it started.
int _looks(GuardRun run) {
  final looks = File(run.log.replaceFirst(RegExp(r'\.log$'), '.mem.tsv'));
  return looks.existsSync() ? looks.readAsLinesSync().length - 1 : 0;
}
