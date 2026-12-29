import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A guarded run that others stand before looks at the line alone, keeping
/// its place in it, and sizes itself and reads the machine only once none
/// does (S872). Each runs this checkout's guard in a scratch folder, with a
/// ledger, a temp root and no drive of its own. A line of the file
/// `waiting` is a waiting run's place: its id, its weight, until when it
/// holds, when it came, when it is due and its log's name, the times in
/// seconds; a test writes the places of the runs that stand before its own.
void main() {
  group(
    'Given a due run of its weight waiting for room, '
    'and a guard whose every reading of its history, the machine or the disk is counted,',
    () {
      late String folder;
      late File readings;
      late GuardRun run;

      setUp(() async {
        folder = await newScratch('guard-line-looks');
        readings = File('$folder/readings');
        final now = _seconds();
        await _standing(folder, [
          'due 20 ${now + 600} ${now - 60} ${now - 30} 20:due.log',
        ]);
        run = await GuardRun.start(
          folder,
          _withRoom,
          _ran,
          path: _countedPath(folder, readings),
        );
        await run.firstWait;
      });

      group('when it has waited until its place was renewed,', () {
        late List<String> readAsItWaited;

        setUp(() async {
          readings.writeAsStringSync('');
          final place = _placeOf(folder, run);
          await until(
            () => _placeOf(folder, run) > place,
            what: 'its place renewed',
          );
          readAsItWaited = readings.readAsLinesSync();
        });

        test('then it has read none of them.', () {
          expect(readAsItWaited, isEmpty);
        });
      });

      group('when the due run is gone,', () {
        late List<String> readToStart;

        setUp(() async {
          readings.writeAsStringSync('');
          await _standing(folder, []);
          await run.ended;
          readToStart = readings.readAsLinesSync();
        });

        test('then it starts, its command run.', () {
          expect(run.logLines, contains('ran'));
        });

        test('then it read the disk\'s room before it did.', () {
          expect(readToStart, contains('df'));
        });
      });
    },
  );

  test(
    'Given twelve due runs of its weight waiting for room, '
    'when a run has waited behind them until its place was renewed twice, '
    'then its place never lapsed meanwhile.',
    () async {
      final folder = await newScratch('guard-line-looks');
      final now = _seconds();
      await _standing(folder, [
        for (var n = 10; n < 22; n++)
          'due-$n 20 ${now + 600} ${now - 60} ${now - 30} 20:due-$n.log',
      ]);

      final run = await GuardRun.start(folder, _withRoom, _ran);
      await run.firstWait;
      var lapsed = false;
      final places = <int>{};
      await until(() {
        final place = _placeOf(folder, run);
        places.add(place);
        lapsed = lapsed || place < _seconds();
        return places.length == 3;
      }, what: 'its place renewed twice');

      expect(lapsed, isFalse);
    },
  );

  test(
    'Given an older guard\'s run of weight 100 waiting for room, whose place says neither when it came nor when it is due, '
    'when a run of weight 20 is guarded, '
    'then it waits, the older guard\'s run standing before it and keeping its place.',
    () async {
      final folder = await newScratch('guard-line-looks');
      await _standing(folder, ['land 100 ${_seconds() + 600} land.log']);

      final run = await GuardRun.start(folder, _withRoom, _ran);
      final wait = await run.firstWait;
      final ids = [for (final place in _places(folder)) place.first];

      expect(
        [wait, ids],
        [
          contains('a land waits for room first; 1 stands before it, '),
          contains('land'),
        ],
      );
    },
  );
}

/// A command that says it ran.
const _ran = ['echo', 'ran'];

/// The settings of a small run weighing 20 that the machine has room for.
const _withRoom = {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '256M',
  'MAX_CPUS': '1',
  'GUARD_CPU_WAIT': '0',
  'GUARD_CPU_WEIGHT': '20',
  'MIN_AVAILABLE_MB': '0',
  'MIN_DISK_MB': '0',
};

int _seconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// Puts [places] in the line of [folder]'s runs, in place of all in it, as
/// a guard does: written beside it, then renamed (mechanics only).
Future<void> _standing(String folder, List<String> places) async {
  await Directory('$folder/state').create(recursive: true);
  final written = File('$folder/state/waiting.test');
  await written.writeAsString([for (final place in places) '$place\n'].join());
  await written.rename('$folder/state/waiting');
}

/// The words of each place in the line of [folder]'s runs.
List<List<String>> _places(String folder) => [
  for (final line in File('$folder/state/waiting').readAsLinesSync())
    line.split(' '),
];

/// Until when [run]'s place in the line of [folder]'s runs holds, in
/// seconds; 0 while it has none.
int _placeOf(String folder, GuardRun run) => _places(folder)
    .where((place) => place.last == '20:${run.log.split('/').last}')
    .map((place) => int.parse(place[2]))
    .fold(0, (_, holds) => holds);

/// A PATH whose `awk`, `df` and `stat`, which the guard reads its history,
/// the machine and the disk with, each write their name in [readings]
/// before this machine's own runs (mechanics only).
String _countedPath(String folder, File readings) {
  final programs = Directory('$folder/counted')..createSync();
  for (final name in ['awk', 'df', 'stat']) {
    final found = Process.runSync('sh', ['-c', 'command -v $name']);
    writeExecutable(
      '${programs.path}/$name',
      '#!/bin/sh\n'
          'echo $name >> ${readings.path}\n'
          'exec ${'${found.stdout}'.trim()} "\$@"\n',
    );
  }
  return '${programs.path}:${Platform.environment['PATH']}';
}
