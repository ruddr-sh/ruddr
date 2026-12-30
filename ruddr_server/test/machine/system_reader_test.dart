import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import 'support/machine_world.dart';
import 'support/proc_listing.dart';
import 'support/processes.dart';

/// Linux's reader of what runs on it (S143): each process's parent, name,
/// memory less its shared pages and busy time from `/proc/<pid>/stat` and
/// `statm`, its command line from `cmdline` (S163), the CPUs' time from
/// `/proc/stat`, and RAM from `meminfo`. A process that ends between the
/// listing and its read is left out; one that ends, or a descriptor that
/// closes, as its folder is listed takes nothing from the files the others
/// hold (S320).
void main() {
  test(
    'Given a shell running a tool that runs a test, three processes started in a scratch folder, '
    "when Linux's /proc is read, "
    'then each has the parent it was started under.',
    () async {
      final tree = await ProcessTree.start();

      final reading = await ProcReader().read();

      expect(
        [for (final pid in tree.pids) reading.processes?[pid]?.parent],
        [pid, tree.root, tree.child],
      );
    },
  );

  group(
    'Given a /proc folder of 4 CPUs listing process 42, whose files are gone as it ended once listed, and process 43, "tool (x) y", under 7, busy 30 and 12 ticks of its own and 5 and 3 of its children\'s, started at tick 900, resident in 1000 pages of 4096 bytes, 400 of them shared, with 60 GiB of RAM, 47 available,',
    () {
      late Directory proc;

      setUpAll(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        await Directory('${proc.path}/42').create();
        await Directory('${proc.path}/43').create();
        await File('${proc.path}/43/stat').writeAsString(
          '43 (tool (x) y) S 7 43 43 0 -1 4194304 100 0 0 0 30 12 5 3 20 0 1 0 900 1000000 1000 18446744073709551615\n',
        );
        await File(
          '${proc.path}/43/statm',
        ).writeAsString('2000 1000 400 10 0 500 0\n');
        await File('${proc.path}/stat').writeAsString(
          'cpu  100 10 50 800 20 5 5 10 0 0\n'
          'cpu0 25 3 12 200 5 1 1 3 0 0\n'
          'cpu1 25 3 12 200 5 1 1 3 0 0\n'
          'cpu2 25 2 13 200 5 2 2 2 0 0\n'
          'cpu3 25 2 13 200 5 1 1 2 0 0\n'
          'intr 0\n',
        );
        await File(
          '${proc.path}/meminfo',
        ).writeAsString(meminfoOf(total: 60, available: 47));
      });

      group('when it is read,', () {
        late SystemReading reading;

        setUpAll(() async {
          reading = await ProcReader(proc: proc.path, pageSize: 4096).read();
        });

        test('then 43 is read, and 42 left out.', () {
          expect(reading.processes?.keys, [43]);
        });

        test(
          "then 43 holds its parent, its name, its 600 pages not shared, and its own and its children's ticks.",
          () {
            final tool = reading.processes![43]!;

            expect(
              [
                tool.parent,
                tool.name,
                tool.start,
                tool.memory,
                tool.ticks,
                tool.childTicks,
              ],
              [7, 'tool (x) y', 900, 600 * 4096, 42, 8],
            );
          },
        );

        test(
          'then its 4 CPUs were busy 170 ticks of 1000: all but idle, waiting for IO and stolen.',
          () {
            expect([reading.busy, reading.total, reading.cpus], [170, 1000, 4]);
          },
        );

        test('then its RAM is 60 GiB, 47 of them available.', () {
          expect(
            [reading.memoryTotal, reading.memoryAvailable],
            [60 * gib, 47 * gib],
          );
        });
      });
    },
  );

  group(
    "Given a /proc folder listing process 44, whose command line is `/sdk/bin/dart test --reporter=compact`, 45, the kernel's own, with an empty one, and 46, whose command line is `bash -c ''`, its last argument empty,",
    () {
      late Directory proc;

      setUpAll(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        for (final pid in [44, 45, 46]) {
          await Directory('${proc.path}/$pid').create();
          await File('${proc.path}/$pid/stat').writeAsString(
            '$pid (dart) S 1 $pid $pid 0 -1 4194304 100 0 0 0 30 12 5 3 20 0 1 0 900 1000000 1000 18446744073709551615\n',
          );
          await File(
            '${proc.path}/$pid/statm',
          ).writeAsString('2000 1000 400 10 0 500 0\n');
        }
        await File(
          '${proc.path}/44/cmdline',
        ).writeAsString('/sdk/bin/dart\x00test\x00--reporter=compact\x00');
        await File('${proc.path}/45/cmdline').writeAsString('');
        await File(
          '${proc.path}/46/cmdline',
        ).writeAsString('bash\x00-c\x00\x00');
        await File(
          '${proc.path}/meminfo',
        ).writeAsString(meminfoOf(total: 60, available: 47));
      });

      test(
        'when it is read, then 44 runs its three words, and 45 none.',
        () async {
          final reading = await ProcReader(
            proc: proc.path,
            pageSize: 4096,
          ).read();

          expect(
            [reading.processes![44]!.command, reading.processes![45]!.command],
            [
              ['/sdk/bin/dart', 'test', '--reporter=compact'],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when it is read, then 46 keeps its empty argument, as the agents found outside Ruddr read it.',
        () async {
          final reading = await ProcReader(
            proc: proc.path,
            pageSize: 4096,
          ).read();

          expect(
            [
              reading.processes![46]!.command,
              OutsideSessions(
                homes: {
                  AgentKind.claude: proc.path,
                  AgentKind.codex: proc.path,
                },
                system: ProcReader(proc: proc.path, pageSize: 4096),
              ).commandOf(46),
            ],
            [
              ['bash', '-c', ''],
              ['bash', '-c', ''],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a /proc folder listing process 48, whose environment holds HOME=/home/atlas, HC_SCOPE=4417-a1b2 and a value that isn\'t UTF-8, and 49, a zombie under it, whose environment is empty, as a zombie\'s is,',
    () {
      late Directory proc;

      setUpAll(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        for (final (pid, state, parent) in [(48, 'S', 1), (49, 'Z', 48)]) {
          await Directory('${proc.path}/$pid').create();
          await File('${proc.path}/$pid/stat').writeAsString(
            '$pid (runs) $state $parent $pid $pid 0 -1 4194304 100 0 0 0 30 12 5 3 20 0 1 0 900 1000000 1000 18446744073709551615\n',
          );
          await File(
            '${proc.path}/$pid/statm',
          ).writeAsString('2000 1000 400 10 0 500 0\n');
        }
        await File('${proc.path}/48/environ').writeAsBytes([
          ...'HOME=/home/atlas\x00LANG=\xff\x00HC_SCOPE=4417-a1b2\x00'
              .codeUnits,
        ]);
        await File('${proc.path}/49/environ').writeAsBytes(const []);
        await File(
          '${proc.path}/meminfo',
        ).writeAsString(meminfoOf(total: 60, available: 47));
      });

      test(
        'when HC_SCOPE, HC_RUNTIME and HC_SCOP are read of 48, and HC_SCOPE of 49, '
        'then 48\'s HC_SCOPE is 4417-a1b2 and it holds neither other, and 49 holds none.',
        () {
          final reader = ProcReader(proc: proc.path, pageSize: 4096);

          expect(
            [
              reader.variableOf(48, 'HC_SCOPE'),
              reader.variableOf(48, 'HC_RUNTIME'),
              reader.variableOf(48, 'HC_SCOP'),
              reader.variableOf(49, 'HC_SCOPE'),
            ],
            ['4417-a1b2', null, null, null],
          );
        },
      );

      test(
        'when it is read, then 49 is a zombie, and 48 isn\'t.',
        () async {
          final reading = await ProcReader(
            proc: proc.path,
            pageSize: 4096,
          ).read();

          expect(
            [reading.processes![49]!.zombie, reading.processes![48]!.zombie],
            [true, false],
          );
        },
      );
    },
  );

  group(
    'Given a /proc folder listing process 47, whose stat and statm were there, and whose command line went as it ended after they were read,',
    () {
      late Directory proc;

      setUpAll(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        await Directory('${proc.path}/47').create();
        await File('${proc.path}/47/stat').writeAsString(
          '47 (cat) S 1 47 47 0 -1 4194304 100 0 0 0 30 12 5 3 20 0 1 0 900 1000000 1000 18446744073709551615\n',
        );
        await File(
          '${proc.path}/47/statm',
        ).writeAsString('2000 1000 400 10 0 500 0\n');
        await File(
          '${proc.path}/meminfo',
        ).writeAsString(meminfoOf(total: 60, available: 47));
      });

      test(
        'when it is read, then 47 is read, with no command (S434).',
        () async {
          final reading = await ProcReader(
            proc: proc.path,
            pageSize: 4096,
          ).read();

          expect(
            [reading.processes?.keys, reading.processes?[47]?.command],
            [
              [47],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when its command line is asked, then it has none, as a process gone (S434).',
        () {
          final command = ProcReader(
            proc: proc.path,
            pageSize: 4096,
          ).commandOf(47);

          expect(command, isNull);
        },
      );
    },
  );

  group(
    'Given a /proc folder listing process 53, whose command line is 6,000 words `harbor`, longer than one read of it takes, and 54, whose command line is `sh`,',
    () {
      late Directory proc;
      final long = List.filled(6000, 'harbor');

      setUpAll(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        for (final (pid, command) in [
          (53, long),
          (54, ['sh']),
        ]) {
          await Directory('${proc.path}/$pid').create();
          await File('${proc.path}/$pid/stat').writeAsString(
            '$pid (sh) S 7 $pid $pid 0 -1 4194304 100 0 0 0 30 12 5 3 20 0 1 0 900 1000000 1000 18446744073709551615\n',
          );
          await File(
            '${proc.path}/$pid/statm',
          ).writeAsString('2000 1000 400 10 0 500 0\n');
          await File(
            '${proc.path}/$pid/cmdline',
          ).writeAsString('${command.join('\x00')}\x00');
        }
      });

      test(
        'when 53\'s command line is asked, and then 54\'s, '
        'then each is its own, whole (S913).',
        () {
          final reader = ProcReader(proc: proc.path, pageSize: 4096);

          final first = reader.commandOf(53);
          final second = reader.commandOf(54);

          expect(first, long);
          expect(second, ['sh']);
        },
      );
    },
  );

  group(
    'Given a /proc whose own process\'s status names 1000 as its real user and 0 as its effective one,',
    () {
      late Directory proc;

      setUpAll(() async {
        proc = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => proc.delete(recursive: true));
        await Directory('${proc.path}/self').create();
        await File(
          '${proc.path}/self/status',
        ).writeAsString(
          'Name:\tdart\nUid:\t1000\t0\t0\t0\nGid:\t1000\t0\t0\t0\n',
        );
      });

      test(
        'when the user the server runs as is asked, then it is 1000.',
        () {
          expect(ProcReader(proc: proc.path, pageSize: 4096).userId, 1000);
        },
      );
    },
  );

  group(
    'Given a /proc where process 50 holds sled.lock and notes.txt, through a link to their folder, process 51 holds sled.lock by the folder\'s own path, and process 52 holds a file elsewhere,',
    () {
      late Directory scratch;
      late String locks;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('holding.');
        addTearDown(() => scratch.delete(recursive: true));
        locks = (await Directory(
          '${scratch.path}/locks',
        ).create()).path;
        await Link('${scratch.path}/linked').create(locks);
        Future<void> holds(int pid, List<String> files) async {
          final fd = await Directory(
            '${scratch.path}/proc/$pid/fd',
          ).create(recursive: true);
          for (final (index, file) in files.indexed) {
            await Link('${fd.path}/${index + 3}').create(file);
          }
        }

        await holds(50, [
          '${scratch.path}/linked/sled.lock',
          '${scratch.path}/linked/notes.txt',
        ]);
        await holds(51, ['$locks/sled.lock']);
        await holds(52, ['${scratch.path}/elsewhere/sled.lock']);
      });

      test(
        'when the files held in the linked folder are asked, '
        'then sled.lock is held by 50 and 51, and notes.txt by 50.',
        () {
          final held = ProcReader(
            proc: '${scratch.path}/proc',
            pageSize: 4096,
          ).holding('${scratch.path}/linked');

          expect(held, {
            'sled.lock': [50, 51],
            'notes.txt': [50],
          });
        },
      );
    },
  );

  group(
    'Given a /proc where process 50 holds sled.lock, '
    "and /proc's listing fails on process 49, which ended as it was listed, before it lists 50,",
    () {
      late String locks;
      late String proc;
      late Directory listing;

      setUp(() async {
        final scratch = await Directory.systemTemp.createTemp('holding.');
        addTearDown(() => scratch.delete(recursive: true));
        locks = (await Directory('${scratch.path}/locks').create()).path;
        proc = '${scratch.path}/proc';
        await Directory('$proc/50/fd').create(recursive: true);
        await Link('$proc/50/fd/4').create('$locks/sled.lock');
        listing = ListingAfterOneWent(
          proc,
          went: PathNotFoundException(
            '$proc/49',
            const OSError('No such file or directory', 2),
            'Directory listing failed',
          ),
          after: [Directory('$proc/50')],
        );
      });

      test(
        'when the files held in its folder are asked, '
        'then sled.lock is held by 50.',
        () {
          final outside = Zone.current;
          final held = IOOverrides.runZoned(
            () => ProcReader(proc: proc, pageSize: 4096).holding(locks),
            createDirectory: (path) =>
                path == proc ? listing : outside.run(() => Directory(path)),
          );

          expect(held, {
            'sled.lock': [50],
          });
        },
      );
    },
  );

  group(
    'Given a /proc where process 50 holds sled.lock through descriptor 4, '
    "and its descriptors' listing fails on descriptor 3, which closed as it was listed, before it lists 4,",
    () {
      late String locks;
      late String proc;
      late Directory listing;

      setUp(() async {
        final scratch = await Directory.systemTemp.createTemp('holding.');
        addTearDown(() => scratch.delete(recursive: true));
        locks = (await Directory('${scratch.path}/locks').create()).path;
        proc = '${scratch.path}/proc';
        await Directory('$proc/50/fd').create(recursive: true);
        await Link('$proc/50/fd/4').create('$locks/sled.lock');
        listing = ListingAfterOneWent(
          '$proc/50/fd',
          went: PathNotFoundException(
            '$proc/50/fd/3',
            const OSError('No such file or directory', 2),
            'Directory listing failed',
          ),
          after: [Link('$proc/50/fd/4')],
        );
      });

      test(
        'when the files held in its folder are asked, '
        'then sled.lock is held by 50.',
        () {
          final outside = Zone.current;
          final held = IOOverrides.runZoned(
            () => ProcReader(proc: proc, pageSize: 4096).holding(locks),
            createDirectory: (path) => path == '$proc/50/fd'
                ? listing
                : outside.run(() => Directory(path)),
          );

          expect(held, {
            'sled.lock': [50],
          });
        },
      );
    },
  );
}
