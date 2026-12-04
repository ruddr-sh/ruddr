import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/machine/memory_log.dart';
import 'package:test/test.dart';

import '../support/server_process.dart'
    show ShellStart, compiledServer, startToShell;
import 'support/machine_world.dart' show mib;

/// The server's memory in its log (S158): a line every hour of its resident
/// memory, its Dart heap's used and capacity, and the heap's external size;
/// and where glibc is its allocator, what glibc holds, which the installed
/// server's start sets to give back the large buffers it frees (S196), and
/// what it holds free every 10 minutes, each line saying what that returned
/// (S214).
void main() {
  // The AOT programs the tests run, built once before any test: a build
  // under a land's load outlasts a test's own limit, which then covers its
  // run alone. A build that fails fails every test with its error.
  late String memoryLine;
  late String mallocLoad;
  late String trimLoad;
  late String server;

  setUpAll(() async {
    memoryLine = await compiledServer(
      target: 'test/machine/support/memory_line.dart',
    );
    mallocLoad = await compiledServer(
      target: 'test/machine/support/malloc_load.dart',
    );
    trimLoad = await compiledServer(
      target: 'test/machine/support/trim_load.dart',
    );
    server = await compiledServer();
  });

  group(
    'Given the server\'s memory log, its server holding 1012 MB resident, a Dart heap of 640 MB used of 702 MB with 38 MB external, and glibc 30 MB in use and 520 MB held free in arenas of 548 MB an hour after it starts, and 1100 MB resident, 700 MB used of 760 MB, 40 MB external, and glibc 32 MB in use and 530 MB held free in arenas of 560 MB an hour later,',
    () {
      late List<String> lines;
      late MemoryLog memory;

      setUp(() {
        lines = [];
        final readings = <MemoryFigures>[
          (
            resident: 1012 * mib,
            heap: (used: 640 * mib, capacity: 702 * mib, external: 38 * mib),
            malloc: (inUse: 30 * mib, heldFree: 520 * mib, arenas: 548 * mib),
          ),
          (
            resident: 1100 * mib,
            heap: (used: 700 * mib, capacity: 760 * mib, external: 40 * mib),
            malloc: (inUse: 32 * mib, heldFree: 530 * mib, arenas: 560 * mib),
          ),
        ];
        var reads = 0;
        memory = MemoryLog(log: lines.add, read: () => readings[reads++]);
      });

      test('when it starts and 59 minutes pass, '
          'then it has logged nothing.', () {
        fakeAsync((time) {
          memory.start();
          time.elapse(const Duration(minutes: 59));
        });

        expect(lines, isEmpty);
      });

      test(
        'when it starts and two hours pass, '
        'then it has logged a line each hour, "resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB, glibc 30 MB in use, 520 MB held free, arenas 548 MB", then "resident 1100 MB, Dart heap 700 MB used of 760 MB, external 40 MB, glibc 32 MB in use, 530 MB held free, arenas 560 MB".',
        () {
          fakeAsync((time) {
            memory.start();
            time.elapse(const Duration(hours: 2));
          });

          expect(lines, [
            'resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB, glibc 30 MB in use, 520 MB held free, arenas 548 MB',
            'resident 1100 MB, Dart heap 700 MB used of 760 MB, external 40 MB, glibc 32 MB in use, 530 MB held free, arenas 560 MB',
          ]);
        },
      );
    },
  );

  group(
    'Given the installed server\'s trims of what glibc holds free, every 10 minutes, each giving back 40 MB of its resident 1000 MB, and its memory log every hour,',
    () {
      late List<String> lines;
      late MemoryLog memory;
      late AllocatorTrims trims;

      setUp(() {
        lines = [];
        var resident = 1000 * mib;
        trims = AllocatorTrims(
          trim: (pad) {
            resident -= 40 * mib;
            return 1;
          },
          resident: () => resident,
        );
        memory = MemoryLog(
          log: lines.add,
          read: () => (resident: resident, heap: null, malloc: null),
          trims: trims,
        );
      });

      test('when they start and 9 minutes pass, '
          'then nothing is returned yet.', () {
        fakeAsync((time) {
          trims.start();
          time.elapse(const Duration(minutes: 9));
        });

        expect(trims.takeReturned(), 0);
      });

      test(
        'when they start and two hours pass, '
        'then each hour\'s line says what that hour\'s six trims returned, "resident 760 MB, Dart heap unknown, returned 240 MB", then "resident 520 MB, Dart heap unknown, returned 240 MB".',
        () {
          fakeAsync((time) {
            trims.start();
            memory.start();
            time.elapse(const Duration(hours: 2));
          });

          expect(lines, [
            'resident 760 MB, Dart heap unknown, returned 240 MB',
            'resident 520 MB, Dart heap unknown, returned 240 MB',
          ]);
        },
      );
    },
  );

  test(
    'Given a server holding 1012 MB resident on a VM that gives no Dart heap and an allocator that isn\'t glibc, '
    'when its memory\'s line is said, '
    'then it reads "resident 1012 MB, Dart heap unknown".',
    () {
      final line = MemoryLog.lineOf((
        resident: 1012 * mib,
        heap: null,
        malloc: null,
      ));

      expect(line, 'resident 1012 MB, Dart heap unknown');
    },
  );

  test(
    'Given a server on an allocator that isn\'t glibc, as on a Mac, holding 1012 MB resident and a Dart heap of 640 MB used of 702 MB with 38 MB external, '
    'when its memory\'s line is said, '
    'then it names no glibc figures: "resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB".',
    () {
      final line = MemoryLog.lineOf((
        resident: 1012 * mib,
        heap: (used: 640 * mib, capacity: 702 * mib, external: 38 * mib),
        malloc: null,
      ));

      expect(
        line,
        'resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB',
      );
    },
  );

  group(
    'Given this test\'s own process, run by the Dart VM, holding 256 MiB in its Dart heap and 64 MiB it read from a file outside it,',
    () {
      late Uint8List inHeap;
      late Uint8List outside;

      setUpAll(() async {
        inHeap = Uint8List(256 * mib)..fillRange(0, 256 * mib, 1);
        final folder = await Directory.systemTemp.createTemp('memory.');
        addTearDown(() => folder.delete(recursive: true));
        final held = File('${folder.path}/held.bin');
        await held.writeAsBytes(Uint8List(64 * mib));
        final file = await held.open();
        outside = await file.read(64 * mib);
        await file.close();
      });

      test(
        'when its memory is read, '
        'then its resident holds both, its heap\'s used the first, within its capacity, and its external the second.',
        () {
          final figures = memoryNow();

          final heap = figures.heap!;
          expect(
            [
              figures.resident >= inHeap.length + outside.length,
              heap.used >= inHeap.length,
              heap.used <= heap.capacity,
              heap.external >= outside.length,
            ],
            [true, true, true, true],
          );
        },
      );
    },
  );

  test(
    'Given this test\'s own process, run by the Dart VM, '
    'when its heap is read through libc, which holds no Dart VM, '
    'then there is no reader.',
    () {
      final reader = dartHeapOf(DynamicLibrary.open('libc.so.6'));

      expect(reader, isNull);
    },
  );

  test(
    'Given this test\'s own process, on glibc, '
    'when what glibc holds is read through the dynamic loader, which holds no glibc, as a Mac\'s libc holds none, '
    'then there is no reader.',
    () {
      final reader = glibcMallocOf(_noGlibc());

      expect(reader, isNull);
    },
  );

  test(
    'Given the installed server\'s start on a machine with no glibc, as a Mac, '
    'when it sets its allocator, '
    'then it logs nothing.',
    () {
      final lines = <String>[];

      setAllocator(installed: true, log: lines.add, library: _noGlibc());

      expect(lines, isEmpty);
    },
  );

  test(
    'Given the installed server\'s start on a machine with no glibc, as a Mac, '
    'when it sets its allocator, '
    'then it has no trims.',
    () {
      final trims = setAllocator(
        installed: true,
        log: (_) {},
        library: _noGlibc(),
      );

      expect(trims, isNull);
    },
  );

  test(
    'Given a program built AOT, as the installed server is, holding 256 MiB in its Dart heap and 64 MiB it read from a file outside it, '
    'when it says its memory\'s line, '
    'then the line names its resident holding both, its heap\'s used the first, within its capacity, and its external the second.',
    () async {
      const inHeapMib = 256;
      const outsideMib = 64;
      final folder = await Directory.systemTemp.createTemp('memory.');
      addTearDown(() => folder.delete(recursive: true));
      final held = File('${folder.path}/held.bin');
      await held.writeAsBytes(Uint8List(outsideMib * mib));

      final run = await Process.run(memoryLine, ['$inHeapMib', held.path]);
      final [resident, used, capacity, external] = _figuresOf(
        run,
        RegExp(
          r'^resident (\d+) MB, Dart heap (\d+) MB used of (\d+) MB, external (\d+) MB(?:, |$)',
        ),
      );

      expect(
        [
          run.exitCode,
          resident >= inHeapMib + outsideMib,
          used >= inHeapMib,
          used <= capacity,
          external >= outsideMib,
        ],
        [0, true, true, true, true],
      );
    },
  );

  group(
    'Given a program built AOT, as the installed server is, with no GLIBC_TUNABLES, that sets glibc\'s allocator as the server\'s start does, frees a block of 8 MiB, takes forty blocks of 4 MiB and frees every other one, as large buffers left the installed server\'s memory behind,',
    () {
      const blocks = 40;
      const blockMib = 4;
      const freedMib = blocks ~/ 2 * blockMib;
      const keptMib = blocks ~/ 2 * blockMib;

      group('when it runs as the installed server,', () {
        late ProcessResult run;

        setUpAll(() async {
          run = await _runLoad(mallocLoad, 'installed', blocks, blockMib);
        });

        test(
          'then glibc gives back the 80 MiB it freed: it holds under a tenth of it free.',
          () {
            final glibc = _glibcOf(run);

            expect(glibc.heldFree * 10 < freedMib, isTrue);
          },
        );

        test('then its line counts the 80 MiB it kept in use.', () {
          final glibc = _glibcOf(run);

          expect(glibc.inUse >= keptMib, isTrue);
        });

        test(
          'then its start logs "glibc\'s mmap threshold held at 128 KB", then "glibc\'s free memory returned every 10 minutes".',
          () {
            expect((run.stderr as String).trim().split('\n'), [
              'glibc\'s mmap threshold held at 128 KB',
              'glibc\'s free memory returned every 10 minutes',
            ]);
          },
        );
      });

      group('when it runs as a development server,', () {
        late ProcessResult run;

        setUpAll(() async {
          run = await _runLoad(mallocLoad, 'development', blocks, blockMib);
        });

        test('then glibc holds the 80 MiB it freed.', () {
          final glibc = _glibcOf(run);

          expect(glibc.heldFree >= freedMib, isTrue);
        });

        test('then its start logs nothing.', () {
          expect(run.stderr, isEmpty);
        });
      });
    },
  );

  group(
    'Given a program built AOT, as the installed server is, with no GLIBC_TUNABLES, that sets glibc\'s allocator as the server\'s start does, takes 4096 blocks of 24 KiB, writes each and frees all but one in 32, the last among those kept, as small buffers left the installed server\'s memory held free,',
    () {
      const blocks = 4096;
      const blockKib = 24;
      const freedMib = blocks * 31 ~/ 32 * blockKib ~/ 1024;

      group(
        'when it runs as the installed server and returns what glibc holds free,',
        () {
          late ProcessResult run;

          setUpAll(() async {
            run = await _runTrimLoad(trimLoad, 'installed', blocks, blockKib);
          });

          test(
            'then its resident falls by more than half of the 93 MiB it freed.',
            () {
              final (:before, :after) = _residentOf(run);

              expect((before - after) * 2 > freedMib, isTrue);
            },
          );

          test(
            'then its line says it returned more than half of the 93 MiB it freed.',
            () {
              final [returned] = _figuresOf(
                run,
                RegExp(r', returned (\d+) MB$'),
              );

              expect(returned * 2 > freedMib, isTrue);
            },
          );
        },
      );

      group('when it runs as a development server,', () {
        late ProcessResult run;

        setUpAll(() async {
          run = await _runTrimLoad(trimLoad, 'development', blocks, blockKib);
        });

        test('then its resident keeps the 93 MiB it freed.', () {
          final (:before, :after) = _residentOf(run);

          expect((before - after) * 10 < freedMib, isTrue);
        });

        test('then its line says nothing returned.', () {
          final line = (run.stdout as String).trim().split('\n').last;

          expect(line, isNot(contains('returned')));
        });
      });
    },
  );

  group(
    'Given the server built from the sources, started in a scratch environment with no GLIBC_TUNABLES, whose login shell writes down the environment it is given and holds the start there,',
    () {
      group('when it starts as the installed server, in production mode,', () {
        late ShellStart start;

        setUpAll(() async {
          final directory = await Directory.systemTemp.createTemp(
            'ruddr-s196-installed-',
          );
          addTearDown(() => directory.delete(recursive: true));
          start = await startToShell(
            directory.path,
            server: server,
            arguments: ['--mode', 'production'],
          );
        });

        test(
          'then its start logs "memory: glibc\'s mmap threshold held at 128 KB".',
          () {
            expect(_thresholdLines(start.output), [
              'memory: glibc\'s mmap threshold held at 128 KB',
            ]);
          },
        );

        test(
          'then its start logs once "memory: glibc\'s free memory returned every 10 minutes".',
          () {
            expect(_trimLines(start.output), [
              'memory: glibc\'s free memory returned every 10 minutes',
            ]);
          },
        );

        test('then the login shell it starts has no GLIBC_TUNABLES.', () {
          expect(start.shellVariables, isNot(contains('GLIBC_TUNABLES')));
        });
      });

      group('when it starts as a development server,', () {
        late ShellStart start;

        setUpAll(() async {
          final directory = await Directory.systemTemp.createTemp(
            'ruddr-s196-development-',
          );
          addTearDown(() => directory.delete(recursive: true));
          start = await startToShell(
            directory.path,
            server: server,
            arguments: ['--mode', 'development'],
          );
        });

        test('then its start logs no mmap threshold.', () {
          expect(_thresholdLines(start.output), isEmpty);
        });

        test('then its start logs no trims.', () {
          expect(_trimLines(start.output), isEmpty);
        });
      });
    },
  );
}

/// The lines of [output] that speak of glibc's mmap threshold.
List<String> _thresholdLines(String output) => [
  for (final line in output.split('\n'))
    if (line.contains('mmap threshold')) line.trim(),
];

/// The lines of [output] that speak of returning glibc's free memory.
List<String> _trimLines(String output) => [
  for (final line in output.split('\n'))
    if (line.contains('free memory returned')) line.trim(),
];

/// [program] run as `trim_load <mode> <blocks> <blockKib>`, with no
/// GLIBC_TUNABLES of this test's, so only its start sets glibc.
Future<ProcessResult> _runTrimLoad(
  String program,
  String mode,
  int blocks,
  int blockKib,
) => Process.run(
  program,
  [mode, '$blocks', '$blockKib'],
  environment: {...Platform.environment}..remove('GLIBC_TUNABLES'),
  includeParentEnvironment: false,
);

/// The resident memory, in whole MiB, that [run] printed before it returned
/// what glibc held free, and the one its memory's line names after.
({int before, int after}) _residentOf(ProcessResult run) {
  final [before] = _figuresOf(
    run,
    RegExp(r'^resident before (\d+)$', multiLine: true),
  );
  final [after] = _figuresOf(
    run,
    RegExp(r'^resident (\d+) MB', multiLine: true),
  );
  return (before: before ~/ mib, after: after);
}

/// The dynamic loader, a library with no glibc in it, as a Mac's libc.
DynamicLibrary _noGlibc() => DynamicLibrary.open('ld-linux-x86-64.so.2');

/// [program] run as `malloc_load <mode> <blocks> <blockMib>`, with no
/// GLIBC_TUNABLES of this test's, so only its start sets glibc.
Future<ProcessResult> _runLoad(
  String program,
  String mode,
  int blocks,
  int blockMib,
) => Process.run(
  program,
  [mode, '$blocks', '$blockMib'],
  environment: {...Platform.environment}..remove('GLIBC_TUNABLES'),
  includeParentEnvironment: false,
);

/// glibc's figures, in whole MB, on the memory line [run] printed.
({int inUse, int heldFree, int arenas}) _glibcOf(ProcessResult run) {
  final [inUse, heldFree, arenas] = _figuresOf(
    run,
    RegExp(r', glibc (\d+) MB in use, (\d+) MB held free, arenas (\d+) MB$'),
  );
  return (inUse: inUse, heldFree: heldFree, arenas: arenas);
}

/// The figures [line] reads on the memory line [run] printed, in order; a
/// failure that tells what it printed when it printed no such line.
List<int> _figuresOf(ProcessResult run, RegExp line) {
  final match = line.firstMatch((run.stdout as String).trim());
  if (match == null) {
    fail(
      'No memory line read "${line.pattern}": it exited ${run.exitCode}, '
      'printing "${run.stdout}" and "${run.stderr}".',
    );
  }
  return [
    for (var group = 1; group <= match.groupCount; group++)
      int.parse(match.group(group)!),
  ];
}
