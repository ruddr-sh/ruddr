import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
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
        await File('${ours.path}/busctl').writeAsString('#!/bin/sh\nexit 0\n');
        await Process.run('chmod', ['755', '${ours.path}/busctl']);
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
        await File(
          '${ours.path}/uname',
        ).writeAsString('#!/bin/sh\necho Darwin\n');
        await Process.run('chmod', ['755', '${ours.path}/uname']);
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

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('s232.');
        addTearDown(() => folder.delete(recursive: true));
        final gate = '${folder.path}/gate';
        final made = await Process.run('mkfifo', [gate]);
        if (made.exitCode != 0) throw StateError('${made.stderr}');
        helper = File('${folder.path}/helper.pid');
        final script = File('${folder.path}/start-core.sh');
        await script.writeAsString(
          '#!/bin/sh\n'
          "cat '$gate' &\n"
          "printf '%s\\n' \"\$!\" > '${helper.path}'\n"
          'wait\n',
        );
        await Process.run('chmod', ['755', script.path]);
        // The helper reads the gate until a writer comes: one that opens it
        // and goes lets it end; one still reading it then is stopped by its
        // pid.
        addTearDown(() async {
          await Process.run('sh', ['-c', r'exec 3<>"$1"', 'sh', gate]);
          if (!await helper.exists()) return;
          final pid = (await helper.readAsString()).trim();
          final command = File('/proc/$pid/cmdline');
          if (await command.exists() &&
              (await command.readAsString()).contains(gate)) {
            Process.killPid(int.parse(pid), ProcessSignal.sigkill);
          }
        });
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
          limit: const Duration(seconds: 1),
        );
      });

      group('when it is asked to start hc\'s core,', () {
        late String? failure;
        late bool held;

        setUpAll(() async {
          try {
            await start.start();
            failure = null;
          } on CoreStartException catch (error) {
            failure = error.message;
          }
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
    'Given the shipped start, a user manager that answers, '
    'and an hc whose start waits past the start\'s limit of 1 s,',
    () {
      late CoreStart start;
      late File pid;
      late String hc;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('s232.');
        addTearDown(() => folder.delete(recursive: true));
        final root = folder.path;
        final gate = '$root/gate';
        final made = await Process.run('mkfifo', [gate]);
        if (made.exitCode != 0) throw StateError('${made.stderr}');
        await File('$root/busctl').writeAsString('#!/bin/sh\nexit 0\n');
        // Your login shell, as sh: your profile puts the fakes first.
        final login = File('$root/login');
        await login.writeAsString(
          '#!/bin/sh\n'
          "export PATH='$root:/usr/bin:/bin'\n"
          'shift\n'
          'exec /bin/sh "\$@"\n',
        );
        pid = File('$root/hc.pid');
        hc = '$root/fake-hc';
        await File(hc).writeAsString(
          '#!/bin/sh\n'
          "printf '%s\\n' \"\$\$\" > '${pid.path}'\n"
          "IFS= read -r go < '$gate'\n",
        );
        await Process.run('chmod', [
          '755',
          '$root/busctl',
          login.path,
          hc,
        ]);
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
          limit: const Duration(seconds: 1),
        );
      });

      group('when it is asked to start hc\'s core,', () {
        late String? failure;
        late bool goesOn;

        setUpAll(() async {
          try {
            await start.start();
            failure = null;
          } on CoreStartException catch (error) {
            failure = error.message;
          }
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

/// Whether process [pid] runs [program] now: one that ended, or that runs
/// another, doesn't.
bool _runs(String pid, String program) {
  final command = File('/proc/$pid/cmdline');
  try {
    return command.readAsStringSync().contains(program);
  } on FileSystemException {
    return false;
  }
}
