import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/machine/server_log.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';

/// The server's own log on macOS (S277; platform.md, What every machine
/// needs: "a log file where there's no journal"): launchd writes the
/// server's output and errors to it, and the server rolls it at 20 MB, at
/// its start and at each day's turn, keeping one older file. Each log is a
/// scratch one; where a test's server's output really moves, it's a
/// process of its own whose output goes to its log, as launchd sends it.
void main() {
  group(
    'Given a log of 20 MB, and an older one beside it from a roll before,',
    () {
      late String path;

      setUpAll(() async {
        path = '${await _scratch()}/server.log';
        File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024));
        File('$path.1').writeAsStringSync('the roll before\n');
      });

      group('when the server\'s log starts,', () {
        setUpAll(() {
          // Where the output goes after is the real process's test's.
          ServerLog(path, reopen: (_) => true)
            ..start()
            ..close();
        });

        test('then the older one holds the 20 MB the log held.', () {
          expect(File('$path.1').lengthSync(), 20 * 1024 * 1024);
        });
      });
    },
  );

  group('Given a log 1 byte short of 20 MB,', () {
    late String path;

    setUpAll(() async {
      path = '${await _scratch()}/server.log';
      File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024 - 1));
    });

    group('when the server\'s log starts,', () {
      late List<String> reopened;

      setUpAll(() {
        reopened = [];
        ServerLog(
            path,
            reopen: (at) {
              reopened.add(at);
              return true;
            },
          )
          ..start()
          ..close();
      });

      test('then the log stays as it is, with no older one.', () {
        expect(
          [File(path).lengthSync(), File('$path.1').existsSync(), reopened],
          [20 * 1024 * 1024 - 1, false, isEmpty],
        );
      });
    });
  });

  group(
    'Given a log under 20 MB at the server\'s start at 23:00, which reaches 20 MB at 23:30,',
    () {
      late String path;

      setUp(() async {
        path = '${await _scratch()}/server.log';
        File(path).writeAsStringSync('started\n');
      });

      /// What the log reopened, its start at 23:00 and its growth to 20 MB
      /// at 23:30, when [passed] has passed since the start.
      List<String> reopenedAfter(Duration passed) {
        final reopened = <String>[];
        fakeAsync((time) {
          final start = DateTime(2026, 11, 30, 23);
          final log = ServerLog(
            path,
            now: () => start.add(time.elapsed),
            reopen: (at) {
              reopened.add(at);
              return true;
            },
          )..start();
          time.elapse(const Duration(minutes: 30));
          File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024));
          time.elapse(passed - const Duration(minutes: 30));
          log.close();
        });
        return reopened;
      }

      test('when it is 23:59, '
          'then the log is as it is.', () {
        final reopened = reopenedAfter(const Duration(minutes: 59));

        expect([reopened, File('$path.1').existsSync()], [isEmpty, false]);
      });

      test('when the day turns at midnight, '
          'then it rolls: the older one holds its 20 MB.', () {
        final reopened = reopenedAfter(const Duration(hours: 1));

        expect(
          [reopened, File('$path.1').lengthSync()],
          [
            [path],
            20 * 1024 * 1024,
          ],
        );
      });
    },
  );

  group(
    'Given a log on Linux of 20 MB since 23:30, the server started at 23:00,',
    () {
      late SleepingClock clock;
      late String path;
      late List<String> reopened;

      setUp(() async {
        path = '${await _scratch()}/server.log';
        File(path).writeAsStringSync('started\n');
        clock = SleepingClock.linux(DateTime(2026, 11, 30, 23))..isTheServers();
        reopened = [];
        final log = ServerLog(
          path,
          now: clock.now,
          reopen: (at) {
            reopened.add(at);
            return true;
          },
        )..start();
        addTearDown(log.close);
        await clock.runsFor(const Duration(minutes: 30));
        File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024));
      });

      test(
        'when the computer sleeps from 23:40 to 08:02, and runs a minute, '
        'then it rolled once, as the day turned asleep (S866).',
        () async {
          await clock.runsFor(const Duration(minutes: 10));
          await clock.sleepsFor(const Duration(hours: 8, minutes: 22));
          await clock.runsFor(const Duration(minutes: 1));

          expect(reopened, [path]);
        },
      );
    },
  );

  group(
    'Given a log of 20 MB at the server\'s start at 23:00, whose new log fails to open at its first try and opens at the next,',
    () {
      late String path;

      setUp(() async {
        path = '${await _scratch()}/server.log';
        File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024));
      });

      test(
        'when the day turns at midnight, '
        'then a new log is open at its path, and the older one still holds the 20 MB.',
        () {
          fakeAsync((time) {
            final start = DateTime(2026, 11, 30, 23);
            var tries = 0;
            final log = ServerLog(
              path,
              now: () => start.add(time.elapsed),
              reopen: (at) {
                if (tries++ == 0) return false;
                // As fopen's "a" makes it.
                File(at).createSync();
                return true;
              },
            )..start();
            time.elapse(const Duration(hours: 1));
            log.close();
          });

          expect(
            [File(path).existsSync(), File('$path.1').lengthSync()],
            [true, 20 * 1024 * 1024],
          );
        },
      );
    },
  );

  group(
    'Given the server\'s output going to its log, as launchd sends it, the log holding 20 MB, and RUDDR_LOG naming it,',
    () {
      late String path;

      setUpAll(() async {
        path = '${await _scratch()}/server.log';
        File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024));
      });

      group(
        'when the server starts, writing a line before its log starts and one after,',
        () {
          setUpAll(() async {
            final script = await _serverStartBeside(path);
            // Its output and errors appended to the log, as launchd opens
            // it.
            await _runNaming(path, '/bin/sh', [
              '-c',
              r'exec "$0" --packages="$1" "$2" >> "$3" 2>&1',
              Platform.resolvedExecutable,
              _packages,
              script,
              path,
            ]);
          });

          test(
            'then the older one holds the 20 MB and the line before.',
            () {
              final older = File('$path.1').readAsBytesSync();
              expect(
                [
                  older.length,
                  String.fromCharCodes(older.sublist(20 * 1024 * 1024)),
                ],
                [20 * 1024 * 1024 + 'before\n'.length, 'before\n'],
              );
            },
          );

          test(
            'then the log holds what the server wrote after, its output and its errors.',
            () {
              expect(
                File(path).readAsStringSync(),
                'after\nafter, as an error\n',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given RUDDR_LOG naming a log of 20 MB, and the server\'s output a pipe, as a test\'s server a land starts inherits it,',
    () {
      late String path;

      setUpAll(() async {
        path = '${await _scratch()}/server.log';
        File(path).writeAsBytesSync(Uint8List(20 * 1024 * 1024));
      });

      group('when the server starts,', () {
        setUpAll(() async {
          final script = await _serverStartBeside(path);
          await _runNaming(path, Platform.resolvedExecutable, [
            '--packages=$_packages',
            script,
          ]);
        });

        test('then the log stays as it is, with no older one.', () {
          expect(
            [File(path).lengthSync(), File('$path.1').existsSync()],
            [20 * 1024 * 1024, false],
          );
        });
      });
    },
  );
}

/// A scratch folder, removed after the tests that made it.
Future<String> _scratch() async {
  final folder = await Directory.systemTemp.createTemp('server-log.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// This package's packages, for a script of its own to run on.
String get _packages =>
    '${Directory.current.path}/.dart_tool/package_config.json';

/// Writes, beside [log], a server's start as `run` begins it: it writes
/// "before", starts its log as its environment names it, then writes
/// "after" and an error. Its path.
Future<String> _serverStartBeside(String log) async {
  final script = File('${File(log).parent.path}/server_start.dart');
  await script.writeAsString(_serverStart);
  return script.path;
}

/// Runs [program] with [arguments], RUDDR_LOG naming [log] alone in its
/// environment, to its end; throws when it fails.
Future<void> _runNaming(
  String log,
  String program,
  List<String> arguments,
) async {
  final run = await Process.run(
    program,
    arguments,
    environment: {'RUDDR_LOG': log},
    includeParentEnvironment: false,
  );
  if (run.exitCode != 0) {
    throw StateError('the server\'s start failed: ${run.stdout}${run.stderr}');
  }
}

/// The start of the server's log as `run` starts it, between two lines.
const _serverStart = r'''
import 'dart:io';

import 'package:ruddr_server/src/machine/server_log.dart';

Future<void> main() async {
  stdout.writeln('before');
  await stdout.flush();
  final log = ServerLog.of(Platform.environment);
  log?.start();
  stdout.writeln('after');
  await stdout.flush();
  stderr.writeln('after, as an error');
  await stderr.flush();
  log?.close();
}
''';
