/// Runs of this checkout's guard, `guarded-test.sh`, each started in the
/// background in a scratch folder with the guard's settings it is given,
/// none of the guard's settings of the run it is in passed on; and a `df`
/// that gives the folders it names the room a test gives them (S592).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart' show writeExecutable;

/// The guard, at this checkout's path.
final guardScript = File(
  '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
).absolute.path;

/// A guarded run of a command, started in the background in a scratch
/// folder with the guard's settings it is given, over that folder's
/// ledger, temp root and no drive, by this checkout's copy of the guard,
/// never its main checkout's (L526), unless [start]'s [guard] names another
/// (mechanics only): the guard's own lines,
/// those that say it waits among them, as they come, and its log. It stops
/// with the test or group that started it.
final class GuardRun {
  GuardRun._(this._guardProcess, this._log) {
    unawaited(_guardProcess.stdout.drain<void>());
    _guardProcess.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            lines.add(line);
            if (!line.startsWith('GUARD: waiting for room: ')) return;
            waits.add(line);
            if (!_firstWait.isCompleted) _firstWait.complete(line);
          },
          onDone: () {
            if (!_firstWait.isCompleted) _firstWait.complete(null);
            _read.complete();
          },
        );
  }

  /// Starts [command] under the guard in [folder], or [at] when given,
  /// with [settings] over [folder]'s ledger, temp root and no drive, an
  /// empty GUARD_TMP_ROOT naming none, as the guard reads it, and with no
  /// other of the guard's settings: a land's check sets them for the tests
  /// it runs. Its log is [logName] in [folder], or one of its own. [path],
  /// when given, is its PATH. [guard], when given, is
  /// the guard it runs, else [guardScript]; GUARD_OWN_COPY is 1 unless
  /// [settings] say otherwise.
  static Future<GuardRun> start(
    String folder,
    Map<String, String> settings,
    List<String> command, {
    String? at,
    String? path,
    String? guard,
    String? logName,
  }) async {
    final log = '$folder/${logName ?? 'run-${_runs++}.log'}';
    final guardProcess = await Process.start(
      guard ?? guardScript,
      [log, ...command],
      workingDirectory: at ?? folder,
      includeParentEnvironment: false,
      environment: {
        for (final MapEntry(:key, :value) in Platform.environment.entries)
          if (!_guardSettings.hasMatch(key)) key: value,
        'GUARD_STATE': '$folder/state',
        'GUARD_TMP_ROOT': '$folder/tmp',
        'GUARD_DRIVE': '$folder/no-drive',
        'GUARD_OWN_COPY': '1',
        ...settings,
        'PATH': ?path,
      },
    );
    final run = GuardRun._(guardProcess, log);
    addTearDown(run.stop);
    return run;
  }

  /// The names of the guard's settings.
  static final _guardSettings = RegExp(
    r'^(GUARD_\w+|MAX_MEMORY|MAX_CPUS|MIN_AVAILABLE_MB|MIN_DISK_MB|'
    r'MAX_QUIET_SECONDS|SAMPLE_SECONDS)$',
  );

  static var _runs = 0;

  final Process _guardProcess;
  final String _log;

  /// The log the run was given, the guard's first word.
  String get log => _log;
  final _firstWait = Completer<String?>();
  final _read = Completer<void>();

  /// The guard's own lines, on its standard error, so far.
  final lines = <String>[];

  /// Each of [lines] that said the run waits for room.
  final waits = <String>[];

  /// The guard's first line saying the run waits for room, or null once it
  /// ended with none.
  Future<String?> get firstWait => _firstWait.future;

  /// The guard's exit, once it ended and each of its lines was read.
  Future<int> get ended async {
    final exit = await _guardProcess.exitCode;
    await _read.future;
    return exit;
  }

  /// The run's log, its guard's lines and its command's, as it is now.
  List<String> get logLines => File(_log).readAsLinesSync();

  /// The figures of the guard's summary in its log, by name; none before
  /// it ended.
  Map<String, String> get summary {
    final line = logLines.lastWhere(
      (line) => line.startsWith('GUARD SUMMARY: '),
      orElse: () => 'GUARD SUMMARY: ',
    );
    return {
      for (final figure in line.substring('GUARD SUMMARY: '.length).split(' '))
        if (figure.contains('='))
          figure.split('=').first: figure.split('=').last,
    };
  }

  /// Stops the guard, as an interrupted land does, and waits for its end. It
  /// is asked each second until then: bash loses a signal now and then that
  /// comes as it reads a command's output, and a land's stop goes on to KILL.
  Future<int> stop() async {
    _guardProcess.kill();
    final again = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _guardProcess.kill(),
    );
    try {
      return await ended;
    } finally {
      again.cancel();
    }
  }

  /// Holds the guard where it is, as a busy disk does, its run going on, till
  /// the test ends.
  void stall() {
    _guardProcess.kill(ProcessSignal.sigstop);
    addTearDown(() => _guardProcess.kill(ProcessSignal.sigcont));
  }

  /// Kills the guard outright, with a KILL it can't take, and waits for its
  /// end; its run, in a scope of its own, goes on.
  Future<int> killOutright() {
    _guardProcess.kill(ProcessSignal.sigkill);
    return ended;
  }
}

/// The systemd user scope the process [pid] goes in.
String scopeOf(int pid) =>
    File('/proc/$pid/cgroup').readAsStringSync().trim().split('/').last;

/// Stops the systemd user scope [scope], as its guard would, and waits
/// till it's down.
Future<void> stopScope(String scope) async {
  await Process.run('systemctl', ['--user', 'stop', scope]);
}

/// What a disk has free, in GB: what its [users] can still write, with what
/// it keeps for [root] beside it, and [on], where it's mounted.
typedef DiskRoom = ({int users, int root, String on});

/// A PATH with a `df` first, in [folder], that gives each folder of
/// [rooms], and each folder in it, the room [rooms] names, in MB, as
/// `df -Pm` prints it, and each path of [disks] the room of its disk, as
/// `df -PB1` prints it, and leaves every other to this machine's own
/// (mechanics only). Asked again with other rooms, it gives those.
String roomsPath(
  String folder,
  Map<String, int> rooms, {
  Map<String, DiskRoom> disks = const {},
}) {
  final found = Process.runSync('sh', ['-c', 'command -v df']);
  final own = '${found.stdout}'.trim();
  if (found.exitCode != 0 || own.isEmpty) {
    throw StateError('this machine has no df');
  }
  final ofRooms = [
    for (final MapEntry(key: room, value: mb) in rooms.entries)
      "    '$room'|'$room'/*) echo 'Filesystem 1048576-blocks Used Available Capacity Mounted on'; echo 'stand-in ${mb * 2 + 1} $mb $mb 50% $room'; exit 0 ;;\n",
  ];
  final ofDisks = [
    for (final MapEntry(key: path, value: (:users, :root, :on))
        in disks.entries)
      "    '$path') echo 'Filesystem 1-blocks Used Available Capacity Mounted on'; echo 'stand-in ${users + root + 500}000000000 500000000000 ${users}000000000 50% $on'; exit 0 ;;\n",
  ];
  writeExecutable(
    '$folder/df',
    '#!/bin/bash\n'
        'if [ "\$1" = -Pm ]; then\n'
        '  case \${@: -1} in\n'
        '${ofRooms.join()}'
        '  esac\n'
        'elif [ "\$1" = -PB1 ]; then\n'
        '  case \${@: -1} in\n'
        '${ofDisks.join()}'
        '  esac\n'
        'fi\n'
        'exec $own "\$@"\n',
  );
  return '$folder:${Platform.environment['PATH']}';
}

/// A PATH with a `du` first, in [folder]'s `tools`, that holds each look a
/// guard takes at its run until the run makes the file `ready` in
/// [folder], however late this machine starts it: the guard reads there,
/// at each look, what its run's temporary files take, before it can stop
/// the run. [folder] is the guard's GUARD_TMP_ROOT, so nothing else it
/// reads is held, and nothing is once [folder] has gone. [lookedOnceReady]
/// says whether the guard looked through it (S800; mechanics only).
String onceReadyPath(String folder) {
  final found = Process.runSync('sh', ['-c', 'command -v du']);
  final own = '${found.stdout}'.trim();
  if (found.exitCode != 0 || own.isEmpty) {
    throw StateError('this machine has no du');
  }
  writeExecutable(
    '$folder/tools/du',
    '#!/bin/bash\n'
        'case \${@: -1} in\n'
        '  \'$folder\'/*)\n'
        '    : > \'$folder/looked\'\n'
        '    while [ -d \'$folder\' ] && [ ! -e \'$folder/ready\' ]; do\n'
        '      sleep 0.02\n'
        '    done\n'
        '    ;;\n'
        'esac\n'
        'exec $own "\$@"\n',
  );
  return '$folder/tools:${Platform.environment['PATH']}';
}

/// Throws unless a guard looked at its run through [onceReadyPath]'s `du`
/// in [folder]: one that reads its run another way would look, and stop
/// it, before it's ready (S800).
void lookedOnceReady(String folder) {
  if (File('$folder/looked').existsSync()) return;
  throw StateError('the guard looked at its run with no du to hold it');
}
