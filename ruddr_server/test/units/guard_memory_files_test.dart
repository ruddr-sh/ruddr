import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart' show gitRepository;
import 'support/guard_runs.dart';

/// A guarded run's temporary files stay in memory (S592; guarded-test.sh,
/// `GUARD_MEMORY`): on Linux they go in a folder in memory, under
/// `guarded-test-<uid>`, unless that folder isn't in memory or is short of
/// the memory the run expects, and then in the repository's scratch;
/// `GUARD_TMP_ROOT` still names the folder itself. A run expects what the
/// runs of its name took with their files where its own go, in memory or
/// on disk, or with no such run, the disk its kind of run takes with them
/// there; a run waiting for room sizes itself again each time it looks,
/// from the runs of its name that ended meanwhile. A run deletes, as it
/// starts, the folders that a guard killed outright left in the guards'
/// own folder in memory, its run ended, named as a guard names them, and
/// never one of a run going on, one of another name, or one in a folder
/// `GUARD_TMP_ROOT` names. Each runs this checkout's guard in a scratch
/// folder, with a history, a ledger and a folder in memory of its own, and
/// where the room matters, a `df` that gives the folders the room each test
/// names.
void main() {
  group(
    'Given a folder in memory with room for the 512 MB a run capped at 512M expects, as GUARD_MEMORY, and no GUARD_TMP_ROOT,',
    () {
      late String folder;
      late String memory;

      setUp(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
      });

      test(
        'when a small run capped at 512M is guarded at once, '
        'then its temporary folder is in that folder in memory, under guarded-test-<uid> (S592).',
        () async {
          final run = await GuardRun.start(folder, {
            ..._sampled,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': '',
          }, _tmpdirShown);
          await run.ended;

          expect(
            _tmpdirOf(run.logLines),
            startsWith('$memory/guarded-test-$_uid/'),
          );
        },
      );

      test(
        'when a suite run capped at 512M is guarded at once, '
        'then its temporary folder is in that folder in memory, under guarded-test-<uid> (S592).',
        () async {
          final run = await GuardRun.start(folder, {
            ..._sampled,
            'GUARD_PROFILE': 'suite',
            'MAX_MEMORY': '512M',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': '',
          }, _tmpdirShown);
          await run.ended;

          expect(
            _tmpdirOf(run.logLines),
            startsWith('$memory/guarded-test-$_uid/'),
          );
        },
      );
    },
  );

  group(
    'Given a folder in memory whose 100 MB of room is short of the 512 MB a run capped at 512M expects, as GUARD_MEMORY, no GUARD_TMP_ROOT, '
    'and a repository to run in, on disk, under /var/tmp, with 99999 MB of room,',
    () {
      late String folder;
      late String memory;
      late String repository;
      late String path;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        repository = await gitRepository(
          name: 'atlas',
          within: await _onDisk('guard-repos'),
        );
        path = roomsPath('$folder/tools', {memory: 100, repository: 99999});
      });

      group(
        'when a small run capped at 512M, with no history, is guarded at once in the repository,',
        () {
          late GuardRun run;

          setUpAll(() async {
            run = await GuardRun.start(
              folder,
              {
                ..._sampled,
                'GUARD_PROFILE': 'small',
                'MAX_MEMORY': '512M',
                'GUARD_WAIT': '0',
                'MIN_DISK_MB': '0',
                'GUARD_MEMORY': memory,
                'GUARD_TMP_ROOT': '',
              },
              _tmpdirShown,
              at: repository,
              path: path,
            );
            await run.ended;
          });

          test(
            'then its temporary folder is in the repository\'s scratch, .ruddr/scratch (S592).',
            () {
              expect(
                _tmpdirOf(run.logLines),
                startsWith('$repository/.ruddr/scratch/'),
              );
            },
          );

          test(
            'then it expects the disk a small run with no history takes with its temporary files on disk, 4096 MB, never the one it takes with them in memory (S592).',
            () {
              expect(run.summary['expected_disk_mb'], '4096');
            },
          );
        },
      );
    },
  );

  group(
    'Given a folder on disk, under /var/tmp, not in memory, with 99999 MB of room, as GUARD_MEMORY, no GUARD_TMP_ROOT, '
    'and a repository to run in, on disk too, with 99999 MB of room,',
    () {
      late String folder;
      late String notInMemory;
      late String repository;
      late String path;

      setUp(() async {
        folder = await scratchFolder('guard');
        notInMemory = await _onDisk('guard-memory');
        repository = await gitRepository(
          name: 'atlas',
          within: await _onDisk('guard-repos'),
        );
        path = roomsPath('$folder/tools', {
          notInMemory: 99999,
          repository: 99999,
        });
      });

      test(
        'when a small run capped at 512M is guarded at once in the repository, '
        'then its temporary folder is in the repository\'s scratch, .ruddr/scratch, never in that folder on disk (S592).',
        () async {
          final run = await GuardRun.start(
            folder,
            {
              ..._sampled,
              'GUARD_PROFILE': 'small',
              'MAX_MEMORY': '512M',
              'GUARD_WAIT': '0',
              'MIN_DISK_MB': '0',
              'GUARD_MEMORY': notInMemory,
              'GUARD_TMP_ROOT': '',
            },
            _tmpdirShown,
            at: repository,
            path: path,
          );
          await run.ended;

          expect(
            _tmpdirOf(run.logLines),
            startsWith('$repository/.ruddr/scratch/'),
          );
        },
      );
    },
  );

  test(
    'Given GUARD_TMP_ROOT naming a folder, and a folder in memory with room for the 512 MB a run capped at 512M expects, as GUARD_MEMORY, '
    'when a small run capped at 512M is guarded at once, '
    'then its temporary folder is in GUARD_TMP_ROOT\'s folder (S592).',
    () async {
      final folder = await scratchFolder('guard');
      final memory = await scratchFolder('memory');
      final root = await scratchFolder('root');

      final run = await GuardRun.start(folder, {
        ..._sampled,
        'GUARD_PROFILE': 'small',
        'MAX_MEMORY': '512M',
        'GUARD_WAIT': '0',
        'MIN_DISK_MB': '0',
        'GUARD_MEMORY': memory,
        'GUARD_TMP_ROOT': root,
      }, _tmpdirShown);
      await run.ended;

      expect(_tmpdirOf(run.logLines), startsWith('$root/'));
    },
  );

  group(
    'Given a folder in memory with room for the 512 MB a run capped at 512M expects, as GUARD_MEMORY, no GUARD_TMP_ROOT, and no floor of disk,',
    () {
      late String folder;
      late String memory;
      late String work;

      setUp(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        work = await scratchFolder('work');
      });

      group(
        'and a disk to run on with 189 MB of room, what a small run takes with its temporary files in memory,',
        () {
          late String path;

          setUp(() {
            path = roomsPath('$folder/tools', {work: 189});
          });

          test(
            'when a small run capped at 512M with no history is guarded, '
            'then it starts at once (S592).',
            () async {
              final run = await GuardRun.start(
                folder,
                {
                  ..._sampled,
                  'GUARD_PROFILE': 'small',
                  'MAX_MEMORY': '512M',
                  'MIN_DISK_MB': '0',
                  'GUARD_MEMORY': memory,
                  'GUARD_TMP_ROOT': '',
                },
                _ran,
                at: work,
                path: path,
              );
              await run.ended;

              expect(
                [run.waits, run.logLines.contains('ran')],
                [<String>[], true],
              );
            },
          );
        },
      );

      group(
        'and a disk to run on with 188 MB of room, a megabyte short of what a small run takes with its temporary files in memory,',
        () {
          late String path;

          setUp(() {
            path = roomsPath('$folder/tools', {work: 188});
          });

          test(
            'when a small run capped at 512M with no history is guarded, '
            'then it waits for the disk, its command unrun (S592).',
            () async {
              final run = await GuardRun.start(
                folder,
                {
                  ..._sampled,
                  'GUARD_PROFILE': 'small',
                  'MAX_MEMORY': '512M',
                  'MIN_DISK_MB': '0',
                  'GUARD_MEMORY': memory,
                  'GUARD_TMP_ROOT': '',
                },
                _ran,
                at: work,
                path: path,
              );
              final wait = await run.firstWait.timeout(hangAfter);
              await run.stop();

              expect(
                [wait, run.logLines.contains('ran')],
                [contains('MB of disk with 188 MB of room'), false],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given GUARD_TMP_ROOT naming a folder on disk, under /var/tmp, and no floor of disk, '
    'and a disk to run on with 4095 MB of room, a megabyte short of the 4 GB a small run with no history takes with its temporary files on disk, '
    'and a small run capped at 512M named "land app tests", with no history, waiting for that disk,',
    () {
      late String folder;
      late String memory;
      late String root;
      late String work;
      late String path;
      late GuardRun waiting;

      setUp(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        root = await _onDisk('guard-disk');
        work = await scratchFolder('work');
        path = roomsPath('$folder/tools', {work: 4095});
        waiting = await GuardRun.start(
          folder,
          {
            ..._sampled,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': root,
            'GUARD_KEY': 'land app tests',
          },
          _ran,
          at: work,
          path: path,
        );
        await waiting.firstWait.timeout(hangAfter);
      });

      test(
        'when a small run of that name, started at once, holding 50 MB and writing nothing to the disk, ends, '
        'then the run that waited starts, expecting a quarter more disk than that run\'s peak, at least 256 MB (S592).',
        () async {
          final ended = await GuardRun.start(
            folder,
            {
              ..._sampled,
              'GUARD_PROFILE': 'small',
              'MAX_MEMORY': '512M',
              'GUARD_WAIT': '0',
              'MIN_DISK_MB': '0',
              'GUARD_MEMORY': memory,
              'GUARD_TMP_ROOT': root,
              'GUARD_KEY': 'land app tests',
            },
            _holding50,
            at: work,
            path: path,
          );
          await ended.ended;
          final peak = int.parse(ended.summary['peak_disk_mb']!);
          await waiting.ended.timeout(hangAfter);

          expect(
            [
              waiting.waits,
              waiting.logLines.contains('ran'),
              waiting.summary['expected_disk_mb'],
            ],
            [isNotEmpty, true, '${max(256, (peak * 1.25).round())}'],
          );
        },
      );
    },
  );

  test(
    'Given a tree with a build folder and no .dart_tool, '
    'when its guarded run writes 30 MB in that build folder, '
    'then the guard counts them as the disk the run took (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final tree = await scratchFolder('tree');
      await Directory('$tree/build').create();

      final run = await GuardRun.start(
        folder,
        {
          ..._sampled,
          'GUARD_PROFILE': 'small',
          'MAX_MEMORY': '512M',
          'GUARD_WAIT': '0',
          'MIN_DISK_MB': '0',
        },
        ['sh', '-c', 'head -c 30M /dev/zero > build/made'],
        at: tree,
      );
      await run.ended.timeout(hangAfter);

      expect(
        int.parse(run.summary['peak_disk_mb']!),
        inInclusiveRange(30, 31),
      );
    },
  );

  group(
    'Given a small run capped at 512M named "land app tests" that ended with its temporary files in memory, holding 50 MB and writing nothing to the disk,',
    () {
      late String folder;
      late String memory;
      late String work;

      setUp(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        work = await scratchFolder('work');
        final ended = await GuardRun.start(
          folder,
          {
            ..._sampled,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': '',
            'GUARD_KEY': 'land app tests',
          },
          _holding50,
          at: work,
        );
        await ended.ended;
      });

      test(
        'when a small run of that name is guarded at once with its temporary files on disk, under a GUARD_TMP_ROOT in /var/tmp, '
        'then it expects the disk a small run with no history takes with them on disk, 4096 MB, as no run of that name had its files there (S592).',
        () async {
          final root = await _onDisk('guard-disk');
          final next = await GuardRun.start(
            folder,
            {
              ..._sampled,
              'GUARD_PROFILE': 'small',
              'MAX_MEMORY': '512M',
              'GUARD_WAIT': '0',
              'MIN_DISK_MB': '0',
              'GUARD_MEMORY': memory,
              'GUARD_TMP_ROOT': root,
              'GUARD_KEY': 'land app tests',
            },
            _ran,
            at: work,
          );
          await next.ended;

          expect(next.summary['expected_disk_mb'], '4096');
        },
      );
    },
  );

  group(
    'Given a small run capped at 512M named "land app tests" that ended with its temporary files on disk, under a GUARD_TMP_ROOT in /var/tmp, holding 50 MB and writing nothing to the disk,',
    () {
      late String folder;
      late String memory;
      late String work;

      setUp(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        work = await scratchFolder('work');
        final ended = await GuardRun.start(
          folder,
          {
            ..._sampled,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': await _onDisk('guard-disk'),
            'GUARD_KEY': 'land app tests',
          },
          _holding50,
          at: work,
        );
        await ended.ended;
      });

      test(
        'when a small run of that name is guarded at once with its temporary files in memory, '
        'then it expects the disk a small run with no history takes with them in memory, 189 MB, as no run of that name had its files there (S592).',
        () async {
          final next = await GuardRun.start(
            folder,
            {
              ..._sampled,
              'GUARD_PROFILE': 'small',
              'MAX_MEMORY': '512M',
              'GUARD_WAIT': '0',
              'MIN_DISK_MB': '0',
              'GUARD_MEMORY': memory,
              'GUARD_TMP_ROOT': '',
              'GUARD_KEY': 'land app tests',
            },
            _ran,
            at: work,
          );
          await next.ended;

          expect(next.summary['expected_disk_mb'], '189');
        },
      );
    },
  );

  group(
    'Given a folder in memory with room for the 512 MB a run capped at 512M expects, as GUARD_MEMORY, no GUARD_TMP_ROOT, '
    'and in that folder the temporary folder of a run whose guard was killed outright, its run then stopped, '
    'and the one of a run whose guard was killed outright, its run going on, '
    'and the one of a run whose guard goes on, '
    'and the one of a guard that goes on, its run in no scope yet, as between making its folder and starting its run,',
    () {
      late String folder;
      late String memory;
      late String stopped;
      late String goingOn;
      late String guarded;
      late String starting;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        final settings = {
          ..._sampled,
          'GUARD_PROFILE': 'small',
          'MAX_MEMORY': '512M',
          'GUARD_WAIT': '0',
          'MIN_DISK_MB': '0',
          'GUARD_MEMORY': memory,
          'GUARD_TMP_ROOT': '',
        };
        final left = await GuardRun.start(
          folder,
          settings,
          _goingOnTill('$folder/left'),
        );
        final (folder: leftFolder, scope: leftScope) = await _readyAt(
          '$folder/left',
        );
        await left.killOutright();
        addTearDown(() => stopScope(leftScope));
        goingOn = leftFolder;

        await GuardRun.start(folder, settings, _goingOnTill('$folder/going'));
        guarded = (await _readyAt('$folder/going')).folder;

        // A guard between making its run's folder and starting the run in its
        // scope: a process going on, its pid in the folder's name as a
        // guard's is.
        final guard = await Process.start('sleep', ['300']);
        addTearDown(guard.kill);
        starting =
            '$memory/guarded-test-$_uid/guarded-test-run.${guard.pid}.Ab12Cd';
        await Directory(starting).create(recursive: true);

        // Last, so no guard's start above deletes its folder before the
        // run guarded next.
        final killed = await GuardRun.start(
          folder,
          settings,
          _goingOnTill('$folder/killed'),
        );
        final (folder: killedFolder, scope: killedScope) = await _readyAt(
          '$folder/killed',
        );
        await killed.killOutright();
        await stopScope(killedScope);
        stopped = killedFolder;
      });

      group('when a run is guarded at once,', () {
        late bool stoppedBefore;

        setUpAll(() async {
          stoppedBefore = Directory(stopped).existsSync();
          final next = await GuardRun.start(folder, {
            ..._sampled,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': '',
          }, _ran);
          await next.ended;
        });

        test(
          'then the folder of the run whose guard was killed outright, its run stopped, there as the run was guarded, is gone (S592).',
          () {
            expect(
              [stoppedBefore, Directory(stopped).existsSync()],
              [
                true,
                false,
              ],
            );
          },
        );

        test(
          'then the folder of the run whose guard was killed outright, its run going on, stays (S592).',
          () {
            expect(Directory(goingOn).existsSync(), isTrue);
          },
        );

        test(
          'then the folder of the run whose guard goes on stays (S592).',
          () {
            expect(Directory(guarded).existsSync(), isTrue);
          },
        );

        test(
          'then the folder of the guard that goes on, its run in no scope yet, stays (S592).',
          () {
            expect(Directory(starting).existsSync(), isTrue);
          },
        );
      });
    },
  );

  group(
    'Given a folder in memory with room for the 512 MB a run capped at 512M expects, as GUARD_MEMORY, '
    'and GUARD_TMP_ROOT naming another folder in memory, '
    'and a guard that ended, its process gone and in no scope, with the temporary folder it made in the folder in memory, '
    'and beside that folder one named as it with a word after its pid, guarded-test-run.<pid>.keep-data, '
    'and beside it one of another tool\'s name, tmp-run.<pid>.Ab12Cd, '
    'and a temporary folder of that guard in GUARD_TMP_ROOT\'s folder,',
    () {
      late String folder;
      late String memory;
      late String root;
      late String made;
      late String named;
      late String other;
      late String shared;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        memory = await scratchFolder('memory');
        root = await scratchFolder('root');
        final ended = await Process.start('true', const []);
        await ended.exitCode.timeout(hangAfter);
        final own = '$memory/guarded-test-$_uid';
        made = '$own/guarded-test-run.${ended.pid}.Ab12Cd';
        named = '$own/guarded-test-run.${ended.pid}.keep-data';
        other = '$own/tmp-run.${ended.pid}.Ab12Cd';
        shared = '$root/guarded-test-run.${ended.pid}.Ef34Gh';
        for (final each in [made, named, other, shared]) {
          await Directory(each).create(recursive: true);
        }
      });

      group('when a run is guarded at once with that GUARD_TMP_ROOT,', () {
        late bool madeBefore;

        setUpAll(() async {
          madeBefore = Directory(made).existsSync();
          final next = await GuardRun.start(folder, {
            ..._sampled,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'GUARD_MEMORY': memory,
            'GUARD_TMP_ROOT': root,
          }, _ran);
          await next.ended;
        });

        test(
          'then the temporary folder it made in the folder in memory, there as the run was guarded, is gone (S592).',
          () {
            expect([madeBefore, Directory(made).existsSync()], [true, false]);
          },
        );

        test(
          'then the folder named with a word after its pid stays (S592).',
          () {
            expect(Directory(named).existsSync(), isTrue);
          },
        );

        test('then the folder of another tool\'s name stays (S592).', () {
          expect(Directory(other).existsSync(), isTrue);
        });

        test(
          'then its temporary folder in GUARD_TMP_ROOT\'s folder stays, as others may share that folder (S592).',
          () {
            expect(Directory(shared).existsSync(), isTrue);
          },
        );
      });
    },
  );
}

/// What every run here takes from the machine, whatever its scenario: no
/// wait for idle CPUs, one CPU, no floor of free memory, and a sample each
/// second.
const _sampled = {
  'GUARD_CPU_WAIT': '0',
  'MAX_CPUS': '1',
  'MIN_AVAILABLE_MB': '0',
  'SAMPLE_SECONDS': '1',
};

/// This user's id, as the guard names its folder in memory by.
final _uid = '${Process.runSync('id', ['-u']).stdout}'.trim();

/// A new folder on disk, named for [prefix], gone after the test or group
/// that made it: under /var/tmp, as the TMPDIR of a guarded run is in
/// memory (mechanics only).
Future<String> _onDisk(String prefix) async {
  final folder = await Directory('/var/tmp').createTemp('$prefix.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// A command that says it ran.
const _ran = ['echo', 'ran'];

/// A command that prints its TMPDIR, after `TMPDIR=`.
const _tmpdirShown = ['sh', '-c', r'echo "TMPDIR=$TMPDIR"'];

/// The TMPDIR [_tmpdirShown] printed in a run's log's [lines]; null when it
/// printed none.
String? _tmpdirOf(List<String> lines) {
  for (final line in lines) {
    if (line.startsWith('TMPDIR=')) return line.substring('TMPDIR='.length);
  }
  return null;
}

/// A command that holds 50 MB for two seconds, as the guard samples it
/// each second, and writes nothing.
const _holding50 = [
  'python3',
  '-c',
  'import time; held = b"a" * (50 * 1048576); time.sleep(2)',
];

/// A command that writes its TMPDIR and its cgroup's path to [ready], whole
/// once it's there, then goes on till it's stopped (mechanics only).
List<String> _goingOnTill(String ready) => [
  'sh',
  '-c',
  'echo "\$TMPDIR \$(cut -d: -f3 /proc/self/cgroup)" > $ready.part && '
      'mv $ready.part $ready && exec tail -f /dev/null',
];

/// The TMPDIR and the scope of the run [_goingOnTill] wrote to [ready],
/// once it wrote them.
Future<({String folder, String scope})> _readyAt(String ready) async {
  await until(() => File(ready).existsSync(), what: 'the run at $ready');
  final [folder, cgroup] = File(ready).readAsStringSync().trim().split(' ');
  return (folder: folder, scope: cgroup.split('/').last);
}
