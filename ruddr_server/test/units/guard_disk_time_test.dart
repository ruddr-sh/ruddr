import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A guarded run waits for the disk's own time (S756; guarded-test.sh,
/// `GUARD_PRESSURE`): while the disk keeps others waiting more than a
/// quarter of the time, by the last ten seconds of the kernel's record, and
/// another guarded run is going, a due one and a land's too; and while it
/// did over the last five minutes, for the 30 s after another started,
/// which may not show yet. The only one starts whatever the disk does, and
/// where the kernel keeps no record, no run waits for it. Each runs this
/// checkout's guard in a scratch folder, with a ledger, a temp root and no
/// drive of its own, over a stand-in for the kernel's record that says how
/// long the disk keeps others waiting. The runs going are the ledger's own
/// lines, which hold no CPU and no memory back from the run a test guards.
void main() {
  group(
    'Given another guarded run going for ten minutes, and a disk that keeps others waiting 42.17% of the last ten seconds, and 3% of the last minute and of the last five,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-disk-time');
        await _goingIn(folder, {'other': _tenMinutes});
        await _diskWaits(folder, avg10: '42.17', avg60: '3.00', avg300: '3.00');
      });

      test(
        'when a run with room for its memory, CPUs and disk is guarded, '
        'then it waits, saying how long the disk keeps others waiting and that 1 run is going, its command unrun.',
        () async {
          final run = await GuardRun.start(folder, {
            ..._roomFor(folder),
            'GUARD_CPU_WEIGHT': '20',
          }, _ran);
          final wait = await run.firstWait;
          await run.stop();

          expect(
            [wait, run.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  '; the disk keeps others waiting 42% of the time, over 25%, '
                  r'with 1 going; none stands before it, due at '
                  r'[0-9]{2}:[0-9]{2}$',
                ),
              ),
              false,
            ],
          );
        },
      );

      test(
        'when a run due at once, as its GUARD_DUE_SECONDS is 0, with room for its memory, CPUs and disk, is guarded, '
        'then it waits for the disk too, its command unrun.',
        () async {
          final due = await GuardRun.start(folder, {
            ..._roomFor(folder),
            'GUARD_CPU_WEIGHT': '20',
            'GUARD_DUE_SECONDS': '0',
          }, _ran);
          final wait = await due.firstWait;
          await due.stop();

          expect(
            [wait, due.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  '; the disk keeps others waiting 42% of the time, over 25%, '
                  r'with 1 going; none stands before it, due since '
                  r'[0-9]{2}:[0-9]{2}$',
                ),
              ),
              false,
            ],
          );
        },
      );

      test(
        'when a land\'s run weighing 100, with room for its memory, CPUs and disk, is guarded, '
        'then it waits for the disk too, its command unrun.',
        () async {
          final land = await GuardRun.start(folder, {
            ..._roomFor(folder),
            'GUARD_CPU_WEIGHT': '100',
          }, _ran);
          final wait = await land.firstWait;
          await land.stop();

          expect(
            [wait, land.logLines.contains('ran')],
            [
              contains('; the disk keeps others waiting 42% of the time, '),
              false,
            ],
          );
        },
      );

      test('when a run with GUARD_WAIT=0 is guarded, '
          'then it starts at once, its command run.', () async {
        final run = await GuardRun.start(folder, {
          ..._roomFor(folder),
          'GUARD_WAIT': '0',
        }, _ran);
        final exit = await run.ended;

        expect(
          [exit, run.waits, run.logLines.contains('ran')],
          [0, <String>[], true],
        );
      });

      group('and a run waiting for that disk,', () {
        late GuardRun waiting;

        setUp(() async {
          waiting = await GuardRun.start(folder, {
            ..._roomFor(folder),
            'GUARD_CPU_WEIGHT': '20',
            'GUARD_DUE_SECONDS': '0',
          }, _ran);
          await waiting.firstWait;
        });

        test('when the other run ends, the disk as busy as before, '
            'then the waiting run starts, its command run.', () async {
          await _goingIn(folder, {});
          final exit = await waiting.ended;

          expect([exit, waiting.logLines.contains('ran')], [0, true]);
        });

        test(
          'when the disk keeps others waiting 10% of the last ten seconds, and 90% of the last minute and of the last five, the other run still going, '
          'then the waiting run starts, its command run.',
          () async {
            await _diskWaits(
              folder,
              avg10: '10.00',
              avg60: '90.00',
              avg300: '90.00',
            );
            final exit = await waiting.ended;

            expect([exit, waiting.logLines.contains('ran')], [0, true]);
          },
        );

        test(
          'when a newer run of its weight is guarded, '
          'then the newer one waits behind it, as it is due, its command unrun.',
          () async {
            final newer = await GuardRun.start(folder, {
              ..._roomFor(folder),
              'GUARD_CPU_WEIGHT': '20',
            }, _ran);
            final wait = await newer.firstWait;
            await newer.stop();

            expect(
              [wait, newer.logLines.contains('ran')],
              [
                contains(
                  ': a run that came before it is due; 1 stands before it, ',
                ),
                false,
              ],
            );
          },
        );
      });
    },
  );

  test(
    'Given two other guarded runs going for ten minutes, and a disk that keeps others waiting 98.40% of the time, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it waits, saying that 2 are going.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {'other': _tenMinutes, 'another': _tenMinutes});
      await _diskWaits(folder, avg10: '98.40', avg60: '98.40', avg300: '98.40');

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final wait = await run.firstWait;
      await run.stop();

      expect(
        wait,
        contains(
          '; the disk keeps others waiting 98% of the time, over 25%, with 2 '
          'going; ',
        ),
      );
    },
  );

  test(
    'Given no other guarded run going, and a disk that keeps others waiting 98.40% of the time, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it starts at once, its command run.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {});
      await _diskWaits(folder, avg10: '98.40', avg60: '98.40', avg300: '98.40');

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final exit = await run.ended;

      expect(
        [exit, run.waits, run.logLines.contains('ran')],
        [0, <String>[], true],
      );
    },
  );

  test(
    'Given another guarded run going for ten minutes, and a disk that keeps others waiting 25.00% of the time, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it starts at once, its command run.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {'other': _tenMinutes});
      await _diskWaits(folder, avg10: '25.00', avg60: '25.00', avg300: '25.00');

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final exit = await run.ended;

      expect(
        [exit, run.waits, run.logLines.contains('ran')],
        [0, <String>[], true],
      );
    },
  );

  test(
    'Given another guarded run that started this second, and a disk that keeps others waiting 10% of the last ten seconds and of the last minute, and 40% of the last five, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it waits, as the other run may not show yet, its command unrun.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {'other': Duration.zero});
      await _diskWaits(folder, avg10: '10.00', avg60: '10.00', avg300: '40.00');

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final wait = await run.firstWait;
      await run.stop();

      expect(
        [wait, run.logLines.contains('ran')],
        [
          matches(
            RegExp(
              '; the disk kept others waiting 40% of the last five minutes, '
              'over 25%, and of the 1 going, one started [0-9]+ s ago and may '
              'not show yet; none stands before it, ',
            ),
          ),
          false,
        ],
      );
    },
  );

  test(
    'Given another guarded run that started this second, and a disk that keeps others waiting 10% of the last ten seconds, 40% of the last minute and 10% of the last five, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it starts at once, its command run.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {'other': Duration.zero});
      await _diskWaits(folder, avg10: '10.00', avg60: '40.00', avg300: '10.00');

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final exit = await run.ended;

      expect(
        [exit, run.waits, run.logLines.contains('ran')],
        [0, <String>[], true],
      );
    },
  );

  test(
    'Given another guarded run that started a minute ago, and a disk that keeps others waiting 10% of the last ten seconds and of the last minute, and 40% of the last five, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it starts at once, its command run.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {'other': const Duration(minutes: 1)});
      await _diskWaits(folder, avg10: '10.00', avg60: '10.00', avg300: '40.00');

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final exit = await run.ended;

      expect(
        [exit, run.waits, run.logLines.contains('ran')],
        [0, <String>[], true],
      );
    },
  );

  test(
    'Given another guarded run going for ten minutes, on a machine whose kernel keeps no record of the disk, as a Mac\'s, '
    'when a run with room for its memory, CPUs and disk is guarded, '
    'then it starts at once, its command run, saying nothing of the record it can\'t read.',
    () async {
      final folder = await newScratch('guard-disk-time');
      await _goingIn(folder, {'other': _tenMinutes});

      final run = await GuardRun.start(folder, _roomFor(folder), _ran);
      final exit = await run.ended;

      expect(
        [
          exit,
          run.waits,
          run.lines.where((line) => line.contains('pressure')),
          run.logLines.contains('ran'),
        ],
        [0, <String>[], isEmpty, true],
      );
    },
  );
}

/// A command that says it ran.
const _ran = ['echo', 'ran'];

/// The settings of a small run with room on any machine for its memory, its
/// CPUs and its disk, over [folder]'s stand-in for the kernel's record: what
/// is left for it to wait for is the disk's time.
Map<String, String> _roomFor(String folder) => {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '256M',
  'MAX_CPUS': '1',
  'GUARD_CPU_WAIT': '0',
  'MIN_AVAILABLE_MB': '0',
  'MIN_DISK_MB': '0',
  'GUARD_PRESSURE': '$folder/pressure',
};

/// How long a run has been going whose writes show by now.
const _tenMinutes = Duration(minutes: 10);

/// Makes [runs], each by its id and how long ago it started, the guarded
/// runs going by [folder]'s ledger, each a line of its own: its id, the
/// memory it expects, its lease's end, its CPU cap, 0, its log's name and
/// its start.
Future<void> _goingIn(String folder, Map<String, Duration> runs) async {
  await Directory('$folder/state').create(recursive: true);
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final next = File('$folder/state/ledger.next');
  await next.writeAsString(
    [
      for (final MapEntry(key: id, value: ago) in runs.entries)
        '$id 0 ${now + 600} 1 0 $id.log ${now - ago.inSeconds}\n',
    ].join(),
  );
  await next.rename('$folder/state/ledger');
}

/// Has [folder]'s stand-in for `/proc/pressure/io` say, as the kernel
/// writes it, that some task waited for the disk [avg10] percent of the last
/// ten seconds, [avg60] of the last minute and [avg300] of the last five,
/// and that at no time every task did.
Future<void> _diskWaits(
  String folder, {
  required String avg10,
  required String avg60,
  required String avg300,
}) async {
  final next = File('$folder/pressure.next');
  await next.writeAsString(
    'some avg10=$avg10 avg60=$avg60 avg300=$avg300 total=9460441969\n'
    'full avg10=0.00 avg60=0.00 avg300=0.00 total=7493596942\n',
  );
  await next.rename('$folder/pressure');
}
