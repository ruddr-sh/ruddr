import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/machine/memory_log.dart';
import 'package:test/test.dart';

import '../support/server_process.dart' show compiledServer;
import 'support/machine_world.dart' show mib;

/// The server's memory in its log (S158): a line every hour of its resident
/// memory, its Dart heap's used and capacity, and the heap's external size.
void main() {
  group(
    'Given the server\'s memory log, its server holding 1012 MB resident and a Dart heap of 640 MB used of 702 MB with 38 MB external an hour after it starts, and 1100 MB resident, 700 MB used of 760 MB and 40 MB external an hour later,',
    () {
      late List<String> lines;
      late MemoryLog memory;

      setUp(() {
        lines = [];
        final readings = <MemoryFigures>[
          (
            resident: 1012 * mib,
            heap: (used: 640 * mib, capacity: 702 * mib, external: 38 * mib),
          ),
          (
            resident: 1100 * mib,
            heap: (used: 700 * mib, capacity: 760 * mib, external: 40 * mib),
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
        'then it has logged a line each hour, "resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB", then "resident 1100 MB, Dart heap 700 MB used of 760 MB, external 40 MB".',
        () {
          fakeAsync((time) {
            memory.start();
            time.elapse(const Duration(hours: 2));
          });

          expect(lines, [
            'resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB',
            'resident 1100 MB, Dart heap 700 MB used of 760 MB, external 40 MB',
          ]);
        },
      );
    },
  );

  test(
    'Given a server holding 1012 MB resident on a VM that gives no Dart heap, '
    'when its memory\'s line is said, '
    'then it reads "resident 1012 MB, Dart heap unknown".',
    () {
      final line = MemoryLog.lineOf((resident: 1012 * mib, heap: null));

      expect(line, 'resident 1012 MB, Dart heap unknown');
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
      final program = await compiledServer(
        target: 'test/machine/support/memory_line.dart',
      );

      final run = await Process.run(program, ['$inHeapMib', held.path]);
      final line = RegExp(
        r'^resident (\d+) MB, Dart heap (\d+) MB used of (\d+) MB, external (\d+) MB$',
      ).firstMatch((run.stdout as String).trim());
      final [resident, used, capacity, external] = [
        for (var group = 1; group <= 4; group++) int.parse(line!.group(group)!),
      ];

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
}
