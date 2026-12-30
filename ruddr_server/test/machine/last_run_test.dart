@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:ruddr_server/src/machine/last_run.dart';
import 'package:test/test.dart';

import '../service/support/linux_pc.dart';
import '../support/scratch_files.dart' show newScratch;

/// How the server's last run ended, as the next one's log says it (S862;
/// [LastRun]).
void main() {
  late String folder;

  setUp(() async {
    folder = await newScratch('last-run');
  });

  test('Given a data folder no server has run on, '
      'when one starts, '
      'then nothing ended.', () async {
    expect(await _startIn(folder), isNull);
  });

  test('Given a run that was asked to stop, '
      'when the server starts again, '
      'then nothing ended that nobody asked for.', () async {
    final run = LastRun(folder, boot: _boot('monday'));
    await run.began();
    await run.asked();
    await _systemdSaw(folder, 'success exited 0');

    expect(await _startIn(folder), isNull);
  });

  group('Given a run that nobody asked to stop,', () {
    setUp(() async {
      await _startIn(folder);
    });

    test('when it left by itself with status 255, and the server starts again, '
        'then it says so.', () async {
      await _systemdSaw(folder, 'exit-code exited 255');

      expect(await _startIn(folder), 'by itself: status 255');
    });

    test('when signal KILL ended it, and the server starts again, '
        'then it says so.', () async {
      await _systemdSaw(folder, 'signal killed KILL');

      expect(await _startIn(folder), 'killed: signal KILL');
    });

    test(
      'when the machine ran out of memory and ended it, and the server starts again, '
      'then it says so.',
      () async {
        await _systemdSaw(folder, 'oom-kill killed KILL');

        expect(
          await _startIn(folder),
          'killed: the machine was out of memory',
        );
      },
    );

    test('when nothing says how it ended, and the server starts again, '
        'then that is unknown.', () async {
      expect(await _startIn(folder), 'unknown');
    });

    test(
      'when the machine went down with it, and the server starts again, '
      'then how it ended is unknown, and that the machine started again is said.',
      () async {
        expect(
          await _startIn(folder, boot: 'tuesday'),
          'unknown, and this machine has started again since',
        );
      },
    );

    test(
      'when it left by itself, and the server starts twice more, the first asked to stop, '
      'then the second says nothing of it.',
      () async {
        await _systemdSaw(folder, 'exit-code exited 255');
        final next = LastRun(folder, boot: _boot('monday'));
        await next.began();
        await next.asked();

        expect(await _startIn(folder), isNull);
      },
    );
  });

  test(
    'Given the unit install.sh wrote, and a run under way on its data folder, '
    'when systemd runs the unit\'s ExecStopPost for one that signal SEGV ended, and the server starts again, '
    'then it says that signal.',
    () async {
      final pc = await LinuxPc.create('stop-post');
      await pc.install(await pc.bundle('new', server: const StandInServer()));
      await _startIn(pc.data);
      final line = File(pc.systemd.unit)
          .readAsLinesSync()
          .singleWhere((each) => each.startsWith('ExecStopPost='))
          .substring('ExecStopPost='.length)
          // As systemd reads it.
          .replaceAll('%%', '%')
          .replaceAll(r'$$', r'$');

      final ran = await Process.run(
        '/bin/sh',
        ['-c', line],
        workingDirectory: pc.data,
        environment: {
          'SERVICE_RESULT': 'core-dump',
          'EXIT_CODE': 'dumped',
          'EXIT_STATUS': 'SEGV',
        },
      );

      expect(
        [ran.exitCode, await _startIn(pc.data)],
        [0, 'killed: signal SEGV'],
      );
    },
  );
}

/// Starts a run on [folder], in the boot [boot], and gives what it says of the
/// one before it.
Future<String?> _startIn(String folder, {String boot = 'monday'}) =>
    LastRun(folder, boot: _boot(boot)).began();

/// What the unit's ExecStopPost leaves in [folder] of an end systemd saw as
/// [told].
Future<void> _systemdSaw(String folder, String told) =>
    File('$folder/last-end').writeAsString('$told\n');

Future<({String id, Duration uptime})?> Function() _boot(String id) =>
    () async => (id: id, uptime: Duration.zero);
