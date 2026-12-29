import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A guarded run counts among those going while its process group is there,
/// whatever its guard manages to write (S765): past a lease its guard
/// couldn't renew, after its first process ended, and after a guard that
/// couldn't stop it; and no more once the group is gone, its pid is another
/// program's or the machine started again. A run of an older guard counts
/// by its lease, as before. Each runs this checkout's guard in a scratch
/// folder. A run that keeps 99999999 MB free, more than the machine has,
/// waits until it is stopped, and says how much the runs going may still
/// grow: that's what tells whether one counts.
void main() {
  group('Given a guarded run going that may take 512 MB,', () {
    late String folder;
    late GuardRun going;
    late int pid;

    setUp(() async {
      folder = await newScratch('guard-runs-going');
      (run: going, pids: [pid]) = await _going(folder, _alone512, const [
        'sh',
        '-c',
        r'echo "going as $$"; exec sleep 600',
      ]);
    });

    test(
      'when its guard stalls and another run is guarded two minutes later, '
      'then the first run counts.',
      () async {
        going.stall();
        final later = await _waiting(folder, path: _twoMinutesLater(folder));

        expect(_mayGrow(later), isPositive);
      },
    );

    test(
      'when its guard is killed outright and another run is guarded two minutes later, '
      'then the first run counts.',
      () async {
        await going.killOutright();
        final later = await _waiting(folder, path: _twoMinutesLater(folder));

        expect(_mayGrow(later), isPositive);
      },
    );

    test(
      'when its guard stalls and another run is guarded two minutes later, '
      'then the first run has a lease that goes past then, for the older guards that count by it.',
      () async {
        going.stall();
        await _waiting(folder, path: _twoMinutesLater(folder));
        final then = DateTime.now().add(const Duration(minutes: 2));

        expect(_leaseIn(folder).isAfter(then), isTrue);
      },
    );

    test(
      'when an older guard drops it from the ledger and another run is guarded, '
      'then the first run counts.',
      () async {
        going.stall();
        await File('$folder/state/ledger').writeAsString('');
        final other = await _waiting(folder);

        expect(_mayGrow(other), isPositive);
      },
    );

    test(
      'when it is killed outright with its guard and another run is guarded at once, '
      'then the first run counts no more.',
      () async {
        await going.killOutright();
        await _end(pid);
        final other = await _waiting(folder);

        expect(_mayGrow(other), isZero);
      },
    );

    test(
      'when it ends while its guard stalls and another run is guarded at once, '
      'then the first run counts no more.',
      () async {
        going.stall();
        await _end(pid);
        final other = await _waiting(folder);

        expect(_mayGrow(other), isZero);
      },
    );

    test(
      'when its pid is another program\'s from then on and another run is guarded, '
      'then the first run counts no more.',
      () async {
        going.stall();
        final another = await Process.start('sleep', ['600']);
        addTearDown(another.kill);
        final record = _record(folder);
        await record.writeAsString(
          (await record.readAsString()).replaceFirst(
            ' $pid ',
            ' ${another.pid} ',
          ),
        );
        final other = await _waiting(folder);

        expect(_mayGrow(other), isZero);
      },
    );

    test(
      'when the machine starts again and another run is guarded at once, '
      'then the first run counts no more.',
      () async {
        await File('$folder/boot').writeAsString('the next boot\n');
        final other = await _waiting(folder, boot: '$folder/boot');

        expect(_mayGrow(other), isZero);
      },
    );
  });

  group('Given a guarded run of two processes going that may take 512 MB,', () {
    late String folder;
    late GuardRun going;
    late int first;
    late int second;

    setUp(() async {
      folder = await newScratch('guard-runs-going');
      (run: going, pids: [first, second]) = await _going(
        folder,
        _alone512,
        const [
          'sh',
          '-c',
          r'sleep 600 & echo "going as $$ $!"; exec sleep 600',
        ],
      );
    });

    test(
      'when the first of them ends while its guard stalls and another run is guarded, '
      'then the run of two counts.',
      () async {
        going.stall();
        await _end(first);
        final other = await _waiting(folder);

        expect(_mayGrow(other), isPositive);
      },
    );

    test(
      'when both end while its guard stalls and another run is guarded, '
      'then the run of two counts no more.',
      () async {
        going.stall();
        await _end(first);
        await _end(second);
        final other = await _waiting(folder);

        expect(_mayGrow(other), isZero);
      },
    );
  });

  group(
    'Given a guarded run going that may take 512 MB, on a machine where its guard can\'t stop it,',
    () {
      late String folder;
      late GuardRun going;
      late int pid;

      setUp(() async {
        folder = await newScratch('guard-runs-going');
        (run: going, pids: [pid]) = await _going(
          folder,
          _alone512,
          const ['sh', '-c', r'echo "going as $$"; exec sleep 600'],
          path: _stoppingNothing(folder),
        );
      });

      test(
        'when its guard is interrupted and another run is guarded once that guard ended, '
        'then the first run counts.',
        () async {
          await going.stop();
          final other = await _waiting(folder);

          expect(_mayGrow(other), isPositive);
        },
      );

      test(
        'when its guard is interrupted, the run then ends, and another is guarded, '
        'then the first run counts no more.',
        () async {
          await going.stop();
          await _end(pid);
          final other = await _waiting(folder);

          expect(_mayGrow(other), isZero);
        },
      );
    },
  );

  group(
    'Given a run of an older guard going that may take 512 MB, by its line in the ledger,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-runs-going');
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await Directory('$folder/state').create();
        await File(
          '$folder/state/ledger',
        ).writeAsString('1.1 512 ${now + 60} 1 0 older.log $now\n');
      });

      test(
        'when another run is guarded within its lease, '
        'then the older guard\'s run counts.',
        () async {
          final other = await _waiting(folder);

          expect(_mayGrow(other), isPositive);
        },
      );

      test(
        'when another run is guarded two minutes later, its lease not renewed, '
        'then the older guard\'s run counts no more.',
        () async {
          final later = await _waiting(folder, path: _twoMinutesLater(folder));

          expect(_mayGrow(later), isZero);
        },
      );
    },
  );
}

/// The settings of a run that needs no more of the machine than its memory.
const _alone = {
  'GUARD_PROFILE': 'small',
  'MAX_CPUS': '1',
  'GUARD_CPU_WAIT': '0',
  'MIN_DISK_MB': '-999999999',
};

/// The settings of a run that may take 512 MB, and starts whatever memory
/// the machine has.
const _alone512 = {
  ..._alone,
  'MAX_MEMORY': '512M',
  'MIN_AVAILABLE_MB': '0',
};

/// Guards [command] in [folder] with [settings], over [path] when it's
/// given, till the guard has recorded it, and returns it with the pids it
/// says it goes as, its group's leader first. What is left of it is stopped
/// with the test, whatever became of its guard.
Future<({GuardRun run, List<int> pids})> _going(
  String folder,
  Map<String, String> settings,
  List<String> command, {
  String? path,
}) async {
  final run = await GuardRun.start(folder, settings, command, path: path);
  final pids = await _pidsOf(run);
  final scope = scopeOf(pids.first);
  addTearDown(() => stopScope(scope));
  await until(
    () => _record(folder).readAsStringSync().contains(' ${pids.first} '),
    what: 'the guard to record the run',
  );
  return (run: run, pids: pids);
}

/// Guards a run in [folder] that waits for memory until it's stopped, over
/// [path] and on the machine's boot [boot] names, when they're given, and
/// returns the line it waits with.
Future<String?> _waiting(String folder, {String? path, String? boot}) async {
  final run = await GuardRun.start(
    folder,
    {
      ..._alone,
      'MAX_MEMORY': '256M',
      'MIN_AVAILABLE_MB': '99999999',
      'GUARD_BOOT': ?boot,
    },
    const ['true'],
    path: path,
  );
  return run.firstWait;
}

/// How many MB the runs going may still grow, by [wait], a guard's line.
int _mayGrow(String? wait) => int.parse(
  RegExp(r'the runs going may grow (\d+) MB').firstMatch('$wait')![1]!,
);

/// What the guards of [folder] record of its one run going.
File _record(String folder) =>
    Directory('$folder/state/going').listSync().whereType<File>().single;

/// When the lease of [folder]'s one run going runs out, by its line in the
/// ledger, where older guards read it.
DateTime _leaseIn(String folder) {
  final line = File('$folder/state/ledger').readAsLinesSync().single;
  return DateTime.fromMillisecondsSinceEpoch(
    int.parse(line.split(' ')[2]) * 1000,
  );
}

/// The pids that [run]'s command, once it started, said it goes as.
Future<List<int>> _pidsOf(GuardRun run) async {
  const words = 'going as ';
  List<int>? said() {
    if (!File(run.log).existsSync()) return null;
    for (final line in run.logLines) {
      if (!line.startsWith(words)) continue;
      return [
        for (final pid in line.substring(words.length).split(' '))
          int.parse(pid),
      ];
    }
    return null;
  }

  await until(() => said() != null, what: 'the run to start');
  return said()!;
}

/// Kills the process [pid] outright, and waits for its end.
Future<void> _end(int pid) async {
  Process.killPid(pid, ProcessSignal.sigkill);
  await until(
    () {
      final ps = Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']);
      final state = '${ps.stdout}'.trim();
      return state.isEmpty || state.startsWith('Z');
    },
    what: 'the end of $pid',
  );
}

/// A PATH with a `systemctl` first, in [folder], that stops nothing, as on
/// a machine too busy to answer it (mechanics only).
String _stoppingNothing(String folder) {
  writeExecutable('$folder/busy/systemctl', r'''
#!/bin/bash
PATH=${PATH#*:}
case " $* " in *' stop '*) exit 1 ;; esac
exec systemctl "$@"
''');
  return '$folder/busy:${Platform.environment['PATH']}';
}

/// A PATH with a `date` first, in [folder], whose seconds are two minutes
/// ahead (mechanics only).
String _twoMinutesLater(String folder) {
  writeExecutable('$folder/later/date', r'''
#!/bin/bash
PATH=${PATH#*:}
if [ "$*" = +%s ]; then echo $(($(date +%s) + 120)); else exec date "$@"; fi
''');
  return '$folder/later:${Platform.environment['PATH']}';
}
