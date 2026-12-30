// Its first test that takes a backup in a process of its own compiles that
// program, once the builds other tests asked for before are done, as they go
// one at a time (tool/test_build.sh): its limit holds them all.
@Timeout(Duration(minutes: 15))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/server_process.dart' show compiledServer;
import 'support/backup_world.dart';

/// The server stopped while it backs up (L613): it ends where it stands,
/// whichever step the backup is at, begins nothing more of it, and leaves no
/// half of it in the backups' folder. The next start takes it, as one that's
/// due, and the last good one stays until then. Each runs in a process of
/// its own, as the server's, whose end is waited for: a call SQLite or the
/// disk is in can hold a process once nobody waits for it.
void main() {
  /// The longest a stop at once takes, on a machine at work.
  const atOnce = Duration(seconds: 3);

  /// Starts the backups of [data] into [folder] at [at], as the server's
  /// next start does, with nothing to wait for first, and gives the names in
  /// the folder once one more backup than [held] is in.
  Future<List<String>> startedAgain(
    String data,
    String folder, {
    required DateTime at,
    required int held,
  }) async {
    final backups = Backups(
      dataFolder: data,
      database: '$data/ruddr.db',
      folder: () async => folder,
      settle: Duration.zero,
      now: () => at,
    );
    await backups.start();
    addTearDown(backups.close);
    await until(
      () => namesIn(folder).length > held && !_stageOf(data).existsSync(),
      within: const Duration(minutes: 1),
      what: 'the backup that was cut taken',
    );
    return namesIn(folder);
  }

  group(
    'Given the backup of 10:00 in the backups folder, and the server copying its database for that of 11:00, another program holding it locked,',
    () {
      late String data;
      late String folder;
      late _Taking taking;
      late void Function() letGo;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
        final other = sqlite3.open('$data/ruddr.db')
          ..execute('BEGIN EXCLUSIVE');
        letGo = other.close;
        taking = await _Taking.start(data, folder, at: '2026-11-23T11:00:00Z');
        await until(
          () => taking.holdsOpen('$data/ruddr.db'),
          what: 'the database\'s copy begun',
        );
      });

      group('when the server is stopped, and starts again at 11:20,', () {
        late Duration stop;
        late List<String> left;
        late List<String> after;

        setUpAll(() async {
          stop = await taking.stop();
          left = namesIn(folder);
          letGo();
          after = await startedAgain(
            data,
            folder,
            at: DateTime.utc(2026, 11, 23, 11, 20),
            held: 1,
          );
        });

        test('then it ended at once, with no tar begun.', () {
          expect([stop < atOnce, taking.ran], [true, isEmpty]);
        });

        test('then it left the backup of 10:00 alone.', () {
          expect(left, ['ruddr-2026-11-23T100000Z.tar.gz']);
        });

        test('then the backup it cut is taken, beside that of 10:00.', () {
          expect(after, [
            'ruddr-2026-11-23T100000Z.tar.gz',
            'ruddr-2026-11-23T112000Z.tar.gz',
          ]);
        });
      });
    },
  );

  group(
    'Given the backup of 10:00 in the backups folder, and the server checking its database\'s copy for that of 11:00, a check that takes half a minute,',
    () {
      late String data;
      late String folder;
      late _Taking taking;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
        _checkSlowly('$data/ruddr.db');
        taking = await _Taking.start(data, folder, at: '2026-11-23T11:00:00Z');
        await until(
          () =>
              taking.holdsOpen('${_stageOf(data).path}/ruddr.db') &&
              !taking.holdsOpen('$data/ruddr.db'),
          what: 'the copy\'s check begun',
        );
      });

      group('when the server is stopped, and starts again at 11:20,', () {
        late Duration stop;
        late List<String> left;
        late List<String> after;

        setUpAll(() async {
          stop = await taking.stop();
          left = namesIn(folder);
          _checkAtOnce('$data/ruddr.db');
          after = await startedAgain(
            data,
            folder,
            at: DateTime.utc(2026, 11, 23, 11, 20),
            held: 1,
          );
        });

        test('then it ended at once, with no tar begun.', () {
          expect([stop < atOnce, taking.ran], [true, isEmpty]);
        });

        test('then it left the backup of 10:00 alone.', () {
          expect(left, ['ruddr-2026-11-23T100000Z.tar.gz']);
        });

        test('then the backup it cut is taken, beside that of 10:00.', () {
          expect(after, [
            'ruddr-2026-11-23T100000Z.tar.gz',
            'ruddr-2026-11-23T112000Z.tar.gz',
          ]);
        });
      });
    },
  );

  group(
    'Given the backup of 10:00 in the backups folder, and the server reading a page\'s file of 512 MB for that of 11:00, which takes it seconds,',
    () {
      late String data;
      late String folder;
      late _Taking taking;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await writeFiles(data, {'units/5/S1.md': 'A brief\n'});
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
        // It takes no room: a file with nothing written in it.
        await Directory('$data/pages/2').create(recursive: true);
        final page = await File(
          '$data/pages/2/page.html',
        ).open(mode: FileMode.write);
        await page.truncate(512 << 20);
        await page.close();
        taking = await _Taking.start(data, folder, at: '2026-11-23T11:00:00Z');
        await until(
          () => Directory('${_stageOf(data).path}/pages/2').existsSync(),
          what: 'the page\'s read begun',
        );
      });

      group('when the server is stopped, and starts again at 11:20,', () {
        late Duration stop;
        late List<String> left;
        late List<String> after;

        setUpAll(() async {
          stop = await taking.stop();
          left = namesIn(folder);
          await File('$data/pages/2/page.html').delete();
          after = await startedAgain(
            data,
            folder,
            at: DateTime.utc(2026, 11, 23, 11, 20),
            held: 1,
          );
        });

        test('then it ended at once, with no tar begun.', () {
          expect([stop < atOnce, taking.ran], [true, isEmpty]);
        });

        test('then it left the backup of 10:00 alone.', () {
          expect(left, ['ruddr-2026-11-23T100000Z.tar.gz']);
        });

        test('then the backup it cut is taken, beside that of 10:00.', () {
          expect(after, [
            'ruddr-2026-11-23T100000Z.tar.gz',
            'ruddr-2026-11-23T112000Z.tar.gz',
          ]);
        });
      });
    },
  );

  group(
    'Given the backup of 10:00 in the backups folder, and the server archiving that of 11:00, its tar held,',
    () {
      late String data;
      late String folder;
      late _Taking taking;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
        taking = await _Taking.start(
          data,
          folder,
          at: '2026-11-23T11:00:00Z',
          holds: 'tar -czf',
        );
        await until(() => taking.held, what: 'its tar begun');
      });

      group('when the server is stopped, and starts again at 11:20,', () {
        late Duration stop;
        late List<String> left;
        late List<String> after;

        setUpAll(() async {
          stop = await taking.stop();
          left = namesIn(folder);
          after = await startedAgain(
            data,
            folder,
            at: DateTime.utc(2026, 11, 23, 11, 20),
            held: 1,
          );
        });

        test('then it ended at once, with nothing begun after that tar.', () {
          expect(
            [stop < atOnce, taking.ran],
            [
              true,
              ['tar -czf'],
            ],
          );
        });

        test('then it left the backup of 10:00 alone.', () {
          expect(left, ['ruddr-2026-11-23T100000Z.tar.gz']);
        });

        test('then the backup it cut is taken, beside that of 10:00.', () {
          expect(after, [
            'ruddr-2026-11-23T100000Z.tar.gz',
            'ruddr-2026-11-23T112000Z.tar.gz',
          ]);
        });
      });
    },
  );

  group(
    'Given the backup of 10:00 in the backups folder, and a tar that never makes the archive of that of 11:00,',
    () {
      late String data;
      late String folder;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
      });

      group('when the server has given it a second,', () {
        late List<String> said;

        setUpAll(() async {
          final taking = await _Taking.start(
            data,
            folder,
            at: '2026-11-23T11:00:00Z',
            holds: 'tar -czf',
            givesSeconds: 1,
          );
          said = await untilDone(taking.said, 'the backup to fail');
        });

        test('then the backup failed, saying why.', () {
          expect(
            said,
            contains(contains('tar: it took more than 1 s, and was ended')),
          );
        });

        test('then the backup of 10:00 stands, with no half of another.', () {
          expect(namesIn(folder), ['ruddr-2026-11-23T100000Z.tar.gz']);
        });
      });
    },
  );

  group(
    'Given the backup of 10:00 in the backups folder, and the server reading back the archive of that of 11:00, its tar held,',
    () {
      late String data;
      late String folder;
      late _Taking taking;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
        taking = await _Taking.start(
          data,
          folder,
          at: '2026-11-23T11:00:00Z',
          holds: 'tar -tzf',
        );
        await until(() => taking.held, what: 'its archive read back');
      });

      group('when the server is stopped, and starts again at 11:20,', () {
        late Duration stop;
        late List<String> left;
        late List<String> after;

        setUpAll(() async {
          stop = await taking.stop();
          left = namesIn(folder);
          after = await startedAgain(
            data,
            folder,
            at: DateTime.utc(2026, 11, 23, 11, 20),
            held: 1,
          );
        });

        test('then it ended at once, with nothing begun after that tar.', () {
          expect(
            [stop < atOnce, taking.ran],
            [
              true,
              ['tar -czf', 'tar -tzf'],
            ],
          );
        });

        test('then it left the backup of 10:00 alone.', () {
          expect(left, ['ruddr-2026-11-23T100000Z.tar.gz']);
        });

        test('then the backup it cut is taken, beside that of 10:00.', () {
          expect(after, [
            'ruddr-2026-11-23T100000Z.tar.gz',
            'ruddr-2026-11-23T112000Z.tar.gz',
          ]);
        });
      });
    },
  );

  group(
    'Given the backup of 10:00 in a backups folder on another disk, as Windows\' is to WSL\'s, and the server copying that of 11:00 there, half of it in,',
    () {
      late String data;
      late String folder;
      late _Taking taking;
      late List<String> halfway;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups', parent: onAnotherDisk(data));
        makeDatabase('$data/ruddr.db', const ['a note']);
        await backUpAt(data, folder, DateTime.utc(2026, 11, 23, 10));
        taking = await _Taking.start(
          data,
          folder,
          at: '2026-11-23T11:00:00Z',
          holds: 'dd',
        );
        await until(() => taking.held, what: 'half of it copied');
        halfway = namesIn(folder);
      });

      group('when the server is stopped, and starts again at 11:20,', () {
        late Duration stop;
        late List<String> left;
        late List<String> after;

        setUpAll(() async {
          stop = await taking.stop();
          left = namesIn(folder);
          after = await startedAgain(
            data,
            folder,
            at: DateTime.utc(2026, 11, 23, 11, 20),
            held: 1,
          );
        });

        test('then it ended at once, with nothing begun after that copy.', () {
          expect(
            [stop < atOnce, taking.ran],
            [
              true,
              ['tar -czf', 'tar -tzf', 'dd'],
            ],
          );
        });

        test(
          'then its half, there as it was copied, is gone from the folder, the backup of 10:00 alone in it.',
          () {
            expect(
              [halfway, left],
              [
                [
                  '.ruddr-2026-11-23T110000Z.tar.gz.part',
                  'ruddr-2026-11-23T100000Z.tar.gz',
                ],
                ['ruddr-2026-11-23T100000Z.tar.gz'],
              ],
            );
          },
        );

        test('then the backup it cut is taken, beside that of 10:00.', () {
          expect(after, [
            'ruddr-2026-11-23T100000Z.tar.gz',
            'ruddr-2026-11-23T112000Z.tar.gz',
          ]);
        });
      });
    },
    skip: onAnotherDisk(Directory.systemTemp.path) == null
        ? 'one disk alone in reach'
        : null,
  );
}

/// The folder a backup of [data] is made in.
Directory _stageOf(String data) => Directory('$data/${Backups.stageName}');

/// Takes the backup of [data] into [folder] at [at], whole.
Future<void> backUpAt(String data, String folder, DateTime at) async {
  final taken = await Backups(
    dataFolder: data,
    database: '$data/ruddr.db',
    folder: () async => folder,
    now: () => at,
  ).take();
  if (taken == null) throw StateError('the backup of $at failed');
}

/// Gives the SQLite database [path] an index `PRAGMA integrity_check` takes
/// half a minute or more over, as a large database's: it works each of its
/// 5,000 entries out again, 8 MB of text each. They're written by a rule
/// that gives the same at no cost, its place then taken by the slow one.
void _checkSlowly(String path) {
  final db = sqlite3.open(path);
  try {
    db
      ..execute('CREATE TABLE slow (n INT)')
      ..execute('CREATE INDEX slow_n ON slow (n < 0)')
      ..execute(
        'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n '
        'WHERE i < 5000) INSERT INTO slow SELECT i FROM n',
      )
      ..execute('PRAGMA writable_schema = ON')
      ..execute(
        "UPDATE sqlite_schema SET sql = 'CREATE INDEX slow_n ON slow "
        "(length(hex(zeroblob(4000000 + n))) < 0)' WHERE name = 'slow_n'",
      );
  } finally {
    db.close();
  }
}

/// Takes the table [_checkSlowly] made of the database [path] away.
void _checkAtOnce(String path) {
  final db = sqlite3.open(path);
  try {
    db.execute('DROP TABLE slow');
  } finally {
    db.close();
  }
}

/// The server taking a backup, in a process of its own (take_backup.dart),
/// ended after the test or group that started it. The tar and the dd it runs
/// are stand-ins that note each run, then run the machine's own, but for the
/// one it's told to hold: that one waits for good, a dd once it copied half.
final class _Taking {
  _Taking._(this._process, this._scripts, this.said);

  final Process _process;
  final String _scripts;

  /// What it logged, a line each, once it ended.
  final Future<List<String>> said;

  /// Starts it on [data], into [folder], as the backup of [at], holding what
  /// runs as [holds], `tar -czf` or `dd`, with [givesSeconds] for each tar and
  /// dd, or a backup's own time for null.
  static Future<_Taking> start(
    String data,
    String folder, {
    required String at,
    String? holds,
    int? givesSeconds,
  }) async {
    final program = await compiledServer(
      target: 'test/backups/support/take_backup.dart',
    );
    final scripts = await scratchFolder('stand-ins');
    final path = Platform.environment['PATH']!;
    for (final name in ['tar', 'dd']) {
      writeExecutable(
        '$scripts/$name',
        '#!/bin/sh\n'
            'PATH="$path"\n'
            'run="$name"\n'
            'case "\$1" in -*) run="$name \$1" ;; esac\n'
            'echo "\$run" >> "$scripts/ran"\n'
            'if [ "\$run" = "${holds ?? ''}" ]; then\n'
            // A copy's second word is where to; a read's has none.
            '  case "\$2" in of=*) head -c 200 "\${1#if=}" > "\${2#of=}" ;; esac\n'
            '  : > "$scripts/held"\n'
            '  exec sleep 600\n'
            'fi\n'
            'exec $name "\$@"\n',
      );
    }
    final process = await Process.start(
      program,
      [
        data,
        '$data/ruddr.db',
        folder,
        at,
        if (givesSeconds != null) '$givesSeconds',
      ],
      environment: {'PATH': '$scripts:$path'},
    );
    unawaited(process.stdout.drain<void>());
    final said = process.stderr
        .transform(const SystemEncoding().decoder)
        .transform(const LineSplitter())
        .toList();
    addTearDown(() async {
      process.kill(ProcessSignal.sigkill);
      await untilDone(process.exitCode, 'the process to end');
    });
    return _Taking._(process, scripts, said);
  }

  /// Whether the run it holds waits.
  bool get held => File('$_scripts/held').existsSync();

  /// Each tar and dd it ran, in order, as `tar -czf` or `dd`.
  List<String> get ran {
    final noted = File('$_scripts/ran');
    return noted.existsSync() ? noted.readAsLinesSync() : const [];
  }

  /// Whether it holds the file [path] open, as `/proc` tells.
  bool holdsOpen(String path) {
    final real = File(path).existsSync()
        ? File(path).resolveSymbolicLinksSync()
        : path;
    try {
      return Directory(
        '/proc/${_process.pid}/fd',
      ).listSync(followLinks: false).any((fd) {
        try {
          return Link(fd.path).targetSync() == real;
        } on FileSystemException {
          // Closed as it was listed.
          return false;
        }
      });
    } on FileSystemException {
      return false;
    }
  }

  /// Stops it as systemd stops the server, and gives how long it took to
  /// end.
  Future<Duration> stop() async {
    final watch = Stopwatch()..start();
    _process.kill();
    await untilDone(_process.exitCode, 'the server to stop');
    return watch.elapsed;
  }
}
