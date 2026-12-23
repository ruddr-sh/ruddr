import 'package:test/test.dart';

import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A run that has waited GUARD_DUE_SECONDS, 20 minutes unless set, is due:
/// no run of its weight that came after it starts until it has, one that
/// waits for no CPU included, and the oldest of several due goes first; a
/// heavier run still goes before it, and a due run that is gone holds
/// nobody (L518). Each runs this checkout's guard in a scratch folder, with
/// a ledger, a temp root and no drive of its own. A run is due at once with
/// GUARD_DUE_SECONDS=0, so no test waits 20 minutes; one that keeps
/// 99999999 MB free, more than the machine has, waits for room until it is
/// stopped.
void main() {
  group(
    'Given a run weighing 20, due at once as its GUARD_DUE_SECONDS is 0, waiting for memory, as it keeps 99999999 MB free,',
    () {
      late String folder;
      late GuardRun due;

      setUp(() async {
        folder = await newScratch('guard-due-runs');
        due = await GuardRun.start(folder, {
          'GUARD_PROFILE': 'small',
          'MAX_MEMORY': '512M',
          'MAX_CPUS': '1',
          'GUARD_CPU_WAIT': '0',
          'GUARD_CPU_WEIGHT': '20',
          'GUARD_DUE_SECONDS': '0',
          'MIN_AVAILABLE_MB': '99999999',
          'MIN_DISK_MB': '0',
        }, _ran);
        await due.firstWait;
      });

      test(
        'when a newer smaller run weighing 20, with room for its memory and disk, is guarded, '
        'then it waits, the due run standing before it, its command unrun.',
        () async {
          final newer = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_CPU_WEIGHT': '20',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final wait = await newer.firstWait;
          await newer.stop();

          expect(
            [wait, newer.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  r'^GUARD: waiting for room: a run that came before it is due; '
                  r'1 stands before it, due at [0-9]{2}:[0-9]{2}$',
                ),
              ),
              false,
            ],
          );
        },
      );

      test(
        'when a newer run weighing 20 with GUARD_CPU_WAIT=0, with room for its memory and disk, is guarded, '
        'then it waits, the due run standing before it, its command unrun.',
        () async {
          final newer = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_CPU_WAIT': '0',
            'GUARD_CPU_WEIGHT': '20',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final wait = await newer.firstWait;
          await newer.stop();

          expect(
            [wait, newer.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  r'^GUARD: waiting for room: a run that came before it is due; '
                  r'1 stands before it, due at [0-9]{2}:[0-9]{2}$',
                ),
              ),
              false,
            ],
          );
        },
      );

      test(
        'when a newer run weighing 20, itself due at once, with room for its memory and disk, is guarded, '
        'then it waits, the older due run standing before it, its command unrun.',
        () async {
          final newer = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_CPU_WAIT': '0',
            'GUARD_CPU_WEIGHT': '20',
            'GUARD_DUE_SECONDS': '0',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final wait = await newer.firstWait;
          await newer.stop();

          expect(
            [wait, newer.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  r'^GUARD: waiting for room: a run that came before it is due; '
                  r'1 stands before it, due since [0-9]{2}:[0-9]{2}$',
                ),
              ),
              false,
            ],
          );
        },
      );

      test(
        'when a land\'s run weighing 100 with GUARD_CPU_WAIT=0, with room for its memory and disk, is guarded, '
        'then it starts at once, its command run.',
        () async {
          final land = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_CPU_WAIT': '0',
            'GUARD_CPU_WEIGHT': '100',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final exit = await land.ended;

          expect(
            [exit, land.waits, land.logLines.contains('ran')],
            [0, <String>[], true],
          );
        },
      );

      group(
        'and a newer run weighing 20 with GUARD_CPU_WAIT=0, with room for its memory and disk, waiting behind it,',
        () {
          late GuardRun newer;

          setUp(() async {
            newer = await GuardRun.start(folder, {
              'GUARD_PROFILE': 'small',
              'MAX_MEMORY': '256M',
              'MAX_CPUS': '1',
              'GUARD_CPU_WAIT': '0',
              'GUARD_CPU_WEIGHT': '20',
              'MIN_AVAILABLE_MB': '0',
              'MIN_DISK_MB': '0',
            }, _ran);
            await newer.firstWait;
          });

          test(
            'when the due run is stopped, '
            'then the newer run starts, its command run.',
            () async {
              await due.stop();
              final exit = await newer.ended;

              expect([exit, newer.logLines.contains('ran')], [0, true]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a run weighing 20, due only after the default 20 minutes, waiting for memory, as it keeps 99999999 MB free,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-due-runs');
        final waiting = await GuardRun.start(folder, {
          'GUARD_PROFILE': 'small',
          'MAX_MEMORY': '512M',
          'MAX_CPUS': '1',
          'GUARD_CPU_WAIT': '0',
          'GUARD_CPU_WEIGHT': '20',
          'MIN_AVAILABLE_MB': '99999999',
          'MIN_DISK_MB': '0',
        }, _ran);
        await waiting.firstWait;
      });

      test(
        'when a newer smaller run weighing 20 with GUARD_CPU_WAIT=0, with room for its memory and disk, is guarded, '
        'then it starts at once, passing the run that has no room yet, its command run.',
        () async {
          final newer = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_CPU_WAIT': '0',
            'GUARD_CPU_WEIGHT': '20',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final exit = await newer.ended;

          expect(
            [exit, newer.waits, newer.logLines.contains('ran')],
            [0, <String>[], true],
          );
        },
      );
    },
  );

  test(
    'Given a run whose GUARD_DUE_SECONDS is soon, '
    'when it is guarded, '
    'then the guard refuses it with exit 2, saying the setting takes a whole number.',
    () async {
      final folder = await newScratch('guard-due-runs');

      final run = await GuardRun.start(folder, {
        'GUARD_PROFILE': 'small',
        'MAX_MEMORY': '512M',
        'MAX_CPUS': '1',
        'GUARD_DUE_SECONDS': 'soon',
      }, _ran);
      final exit = await run.ended;

      expect(
        [exit, run.lines],
        [
          2,
          [
            'GUARD: GUARD_DUE_SECONDS must be a whole number, 0 for due at '
                'once, got \'soon\'',
          ],
        ],
      );
    },
  );
}

/// A command that says it ran.
const _ran = ['echo', 'ran'];
