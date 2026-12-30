import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:ruddr_server/src/machine/process_command.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import 'support/core_starts.dart';
import 'support/scratch_session.dart';

/// Where the server's start of hc's core stops (S232; startup.md, The
/// server starts hc's default core): it asks for your user manager where hc
/// runs, in your login shell's clean environment, never in its own; and its
/// limit ends the start, hc's own start with it, whatever its script left
/// holding its output.
void main() {
  group(
    'Given hc\'s core silent for a scratch session, no systemd user manager answering for it, '
    'and a busctl first on the server\'s PATH that says one answers,',
    () {
      late ScratchSession session;
      late CoreStart start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        final ours = await Directory('${session.root}/server-path').create();
        writeExecutable('${ours.path}/busctl', '#!/bin/sh\nexit 0\n');
        start = CoreStart(
          script: shippedStart,
          hc: ScratchSession.hc,
          shell: '/bin/sh',
          environment: {
            ...session.environment,
            'PATH': '${ours.path}:/usr/bin:/bin',
          },
        );
      });

      group('when the shipped start is asked to start hc\'s core,', () {
        late String? refusal;
        late int? core;

        setUpAll(() async {
          try {
            await start.start();
            refusal = null;
          } on CoreStartException catch (error) {
            refusal = error.message;
          }
          core = await session.corePid();
        });

        test(
          'then it starts no core, saying no user manager answers: it asks where hc runs, not on the server\'s PATH.',
          () {
            expect(
              [refusal, core],
              [
                'start-core.sh: no systemd user manager answers here, so hc '
                    'can\'t give its core a unit of its own, and the core '
                    'would end with whatever started it: nothing started',
                null,
              ],
            );
          },
        );
      });
    },
    tags: ['hc'],
    // A scratch session's folders are in Linux's /dev/shm, and a Mac's start
    // is core_start_mac_test's.
    testOn: 'linux',
    skip: ScratchSession.hc == null ? 'no hc here' : false,
  );

  group(
    'Given hc\'s core silent for a scratch session, no systemd user manager answering for it, '
    'and macOS as the system, as a uname first on the server\'s PATH names it,',
    () {
      late ScratchSession session;
      late CoreStart start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        final ours = await Directory('${session.root}/server-path').create();
        writeExecutable('${ours.path}/uname', '#!/bin/sh\necho Darwin\n');
        start = CoreStart(
          script: shippedStart,
          hc: ScratchSession.hc,
          shell: '/bin/sh',
          environment: {
            ...session.environment,
            'PATH': '${ours.path}:/usr/bin:/bin',
          },
        );
      });

      group('when the shipped start is asked to start hc\'s core,', () {
        late int? core;

        setUpAll(() async {
          await start.start();
          core = await session.corePid();
        });

        test(
          'then a core answers on the session\'s socket, with no manager asked.',
          () {
            expect(core, isNotNull);
          },
        );
      });
    },
    tags: ['hc'],
    // A scratch session's folders are in Linux's /dev/shm, and a Mac's start
    // is core_start_mac_test's.
    testOn: 'linux',
    skip: ScratchSession.hc == null ? 'no hc here' : false,
  );

  group(
    'Given a start whose script stays past its limit of 1 s, '
    'and leaves a helper that holds its output open after it,',
    () {
      late CoreStart start;
      late File helper;
      late TimerGate limit;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('s232.');
        addTearDown(() => takeAway(folder));
        final gate = '${folder.path}/gate';
        final made = await Process.run('mkfifo', [gate]);
        if (made.exitCode != 0) throw StateError('${made.stderr}');
        helper = File('${folder.path}/helper.pid');
        final script = writeExecutable(
          '${folder.path}/start-core.sh',
          '#!/bin/sh\n'
              "cat '$gate' &\n"
              "printf '%s\\n' \"\$!\" > '${helper.path}'\n"
              'wait\n',
        );
        addTearDown(() => _letGo(helper, gate));
        limit = TimerGate(const Duration(seconds: 1));
        start = CoreStart(
          script: script.path,
          hc: '/usr/bin/true',
          shell: '/bin/sh',
          environment: {
            'HOME': folder.path,
            'PATH': '/usr/bin:/bin',
            'XDG_RUNTIME_DIR': folder.path,
            'HC_SESSION': 's232-bounds',
          },
          limit: limit.delay,
        );
      });

      group('when it is asked to start hc\'s core,', () {
        late String? failure;
        late bool held;

        setUpAll(() async {
          failure = await _pastItsLimit(start, limit, once: helper);
          final pid = (await helper.readAsString()).trim();
          held = Directory('/proc/$pid').existsSync();
        });

        test(
          'then it fails, saying it didn\'t end in 1 s, while the helper still holds its output.',
          () {
            expect(
              [failure, held],
              [
                'starting hc\'s core for session s232-bounds didn\'t end in 1 s',
                true,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a helper\'s pid file naming a process whose command line, listed, fails as it\'s read with "No such process", as a helper ending then does,',
    () {
      late File helper;
      late String gate;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('s434.');
        addTearDown(() => folder.delete(recursive: true));
        gate = '${folder.path}/gate';
        helper = File('${folder.path}/helper.pid');
        await helper.writeAsString('$_noProcess\n');
      });

      test(
        'when the teardown lets the helper go, then it ends with no error (S434).',
        () async {
          await expectLater(
            IOOverrides.runWithIOOverrides(
              () => _letGo(helper, gate),
              _CommandLinesEnding(),
            ),
            completes,
          );
        },
      );
    },
  );

  group(
    'Given the shipped start, a user manager that answers, '
    'and an hc whose start waits past the start\'s limit of 1 s,',
    () {
      late CoreStart start;
      late File pid;
      late String hc;
      late TimerGate limit;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('s232.');
        addTearDown(() => takeAway(folder));
        final root = folder.path;
        final gate = '$root/gate';
        final made = await Process.run('mkfifo', [gate]);
        if (made.exitCode != 0) throw StateError('${made.stderr}');
        writeExecutable('$root/busctl', '#!/bin/sh\nexit 0\n');
        // Your login shell, as sh: your profile puts the fakes first.
        final login = writeExecutable(
          '$root/login',
          '#!/bin/sh\n'
              "export PATH='$root:/usr/bin:/bin'\n"
              'shift\n'
              'exec /bin/sh "\$@"\n',
        );
        pid = File('$root/hc.pid');
        hc = '$root/fake-hc';
        writeExecutable(
          hc,
          '#!/bin/sh\n'
          "printf '%s\\n' \"\$\$\" > '${pid.path}'\n"
          "IFS= read -r go < '$gate'\n",
        );
        // Its hc reads the gate until a writer comes: one that opens it and
        // goes lets it end; one still reading it then is stopped by its pid.
        addTearDown(() async {
          await Process.run('sh', ['-c', r'exec 3<>"$1"', 'sh', gate]);
          if (!await pid.exists()) return;
          final number = (await pid.readAsString()).trim();
          if (_runs(number, hc)) {
            Process.killPid(int.parse(number), ProcessSignal.sigkill);
          }
        });
        limit = TimerGate(const Duration(seconds: 1));
        start = CoreStart(
          script: shippedStart,
          hc: hc,
          shell: login.path,
          environment: {
            'HOME': root,
            'PATH': '/usr/bin:/bin',
            'XDG_RUNTIME_DIR': root,
            'HC_SESSION': 's232-deadline',
          },
          limit: limit.delay,
        );
      });

      group('when it is asked to start hc\'s core,', () {
        late String? failure;
        late bool goesOn;

        setUpAll(() async {
          failure = await _pastItsLimit(start, limit, once: pid);
          final number = (await pid.readAsString()).trim();
          try {
            await until(
              () => !_runs(number, hc),
              within: absentFor,
              what: 'hc\'s start to end',
            );
            goesOn = false;
          } on TimeoutException {
            goesOn = true;
          }
        });

        test(
          'then it fails, saying it didn\'t end in 1 s, and hc\'s start ends with it.',
          () {
            expect(
              [failure, goesOn],
              [
                'starting hc\'s core for session s232-deadline didn\'t end in 1 s',
                false,
              ],
            );
          },
        );
      });
    },
  );
}

/// Asks [start] to start hc's core, whose [limit] passes only [once] the
/// start's own process has written its pid there, however late this machine
/// runs it (S800): why it failed, or null (mechanics only).
Future<String?> _pastItsLimit(
  CoreStart start,
  TimerGate limit, {
  required File once,
}) async {
  final failure = limit.run(() async {
    try {
      await start.start();
      return null;
    } on CoreStartException catch (error) {
      return error.message;
    }
  });
  await until(
    () =>
        limit.pending &&
        once.existsSync() &&
        once.readAsStringSync().endsWith('\n'),
    what: 'the start\'s process to write its pid',
  );
  limit.fire();
  return untilDone(failure, 'the start\'s end');
}

/// Lets the helper whose pid [helper] holds go: it reads [gate] until a
/// writer comes, so one that opens it and goes lets it end; one still
/// reading it then ([_runs]) is stopped by its pid. One that ends as its
/// command line is read has gone (S434).
Future<void> _letGo(File helper, String gate) async {
  await Process.run('sh', ['-c', r'exec 3<>"$1"', 'sh', gate]);
  if (!await helper.exists()) return;
  final pid = (await helper.readAsString()).trim();
  if (_runs(pid, gate)) {
    Process.killPid(int.parse(pid), ProcessSignal.sigkill);
  }
}

/// A pid past Linux's largest, so no process has it.
const _noProcess = 4194305;

/// Each process's command line in `/proc` there as it's listed, and gone as
/// it's read, "No such process", as a process's that ends between the two.
final class _CommandLinesEnding extends IOOverrides {
  @override
  File createFile(String path) =>
      path.startsWith('/proc/') && path.endsWith('/cmdline')
      ? _EndingCommandLine(path)
      : super.createFile(path);
}

/// A process's command line, there until it's read.
final class _EndingCommandLine implements File {
  _EndingCommandLine(this.path);

  @override
  final String path;

  @override
  Future<bool> exists() async => true;

  @override
  bool existsSync() => true;

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      _EndingRead(path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The read of [path] as its process ends.
final class _EndingRead implements RandomAccessFile {
  _EndingRead(this.path);

  @override
  final String path;

  @override
  int readIntoSync(List<int> buffer, [int start = 0, int? end]) =>
      throw FileSystemException(
        'read failed',
        path,
        const OSError('No such process', 3),
      );

  @override
  void closeSync() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Whether process [pid] runs [program] now, as the server reads a
/// command line ([commandAt]), at once: one that ended, even as it's read,
/// or that runs another, doesn't (S434).
bool _runs(String pid, String program) =>
    commandAt('/proc', int.parse(pid))?.any(
      (argument) => argument.contains(program),
    ) ??
    false;
