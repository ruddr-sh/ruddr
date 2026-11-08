@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/server_process.dart';

/// A database the server migrated before the rename to Ruddr, when Serverpod
/// knew its module as `command`, under the renamed server: the server takes
/// the record over before Serverpod migrates, so nothing runs twice.
void main() {
  group(
    'Given a database the server migrated before the rename, its migrations recorded under command, with a chat and its transcript,',
    () {
      late Directory scratch;
      late String database;
      late List<Map<String, Object?>> recordsBefore;
      late List<Map<String, Object?>> schemaBefore;
      late List<Map<String, Object?>> rowsBefore;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('former.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          // The schema it migrated to then: the latest's, recorded under the
          // module's name then.
          db.execute(
            File('migrations/$_latest/definition.sql').readAsStringSync(),
          );
          db.execute(
            "UPDATE serverpod_migrations SET module = 'command' "
            "WHERE module = 'ruddr'",
          );
          db.execute('''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt", "avatarSeed")
VALUES ('claude', '/work/a', 1794031258000, 'as56');
INSERT INTO "chat_transcript" ("chatId", "sessionId", "path", "source", "at")
VALUES (1, 'session-a', '/scratch/a.jsonl', 'startup', 1794031258001);
''');
          recordsBefore = _rows(db, _records);
          schemaBefore = _rows(db, _schema);
          rowsBefore = _rows(db, _chats);
        } finally {
          db.close();
        }
      });

      group(
        'when the renamed server starts on it and applies its migrations,',
        () {
          late int readyz;
          late String output;
          late List<Map<String, Object?>> records;
          late List<Map<String, Object?>> schema;
          late List<Map<String, Object?>> rows;

          setUpAll(() async {
            (readyz, output) = await _startAndStop(scratch.path);
            final db = sqlite3.open(database, mode: OpenMode.readOnly);
            try {
              records = _rows(db, _records);
              schema = _rows(db, _schema);
              rows = _rows(db, _chats);
            } finally {
              db.close();
            }
          });

          test('then it started.', () {
            expect(readyz, 200, reason: output);
          });

          test(
            'then its migrations are recorded under ruddr, at the version and time they had, and no longer under command.',
            () {
              expect(
                records,
                [
                  for (final record in recordsBefore)
                    {
                      ...record,
                      if (record['module'] == 'command') 'module': 'ruddr',
                    },
                ]..sort((a, b) => '${a['module']}'.compareTo('${b['module']}')),
              );
            },
          );

          test('then its tables are as they were.', () {
            expect(schema, schemaBefore, reason: output);
          });

          test('then its chat and transcript rows are as they were.', () {
            expect(rows, rowsBefore);
          });

          test('then it says it took the record over.', () {
            expect(
              output,
              contains(
                'migrations: the database\'s record of "command", from before '
                'the rename, is now "ruddr"',
              ),
            );
          });
        },
      );
    },
  );

  group(
    'Given a database the renamed server took over from before the rename,',
    () {
      late Directory scratch;
      late String database;
      late List<Map<String, Object?>> recordsBefore;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('former.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File('migrations/$_latest/definition.sql').readAsStringSync(),
          );
          db.execute(
            "UPDATE serverpod_migrations SET module = 'command' "
            "WHERE module = 'ruddr'",
          );
        } finally {
          db.close();
        }
        await _startAndStop(scratch.path);
        final taken = sqlite3.open(database, mode: OpenMode.readOnly);
        try {
          recordsBefore = _rows(taken, _records);
        } finally {
          taken.close();
        }
      });

      test('when the server starts on it again, '
          'then its migrations\' records stay as they were.', () async {
        final (readyz, output) = await _startAndStop(scratch.path);

        final db = sqlite3.open(database, mode: OpenMode.readOnly);
        final records = _rows(db, _records);
        db.close();
        expect(readyz, 200, reason: output);
        expect(records, recordsBefore);
      });
    },
  );

  group(
    'Given a database migrated under ruddr that also holds a record under command,',
    () {
      late Directory scratch;
      late String database;
      late List<Map<String, Object?>> recordsBefore;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('former.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File('migrations/$_latest/definition.sql').readAsStringSync(),
          );
          db.execute(
            'INSERT INTO "serverpod_migrations" '
            '("module", "version", "timestamp") '
            "SELECT 'command', \"version\", \"timestamp\" "
            "FROM \"serverpod_migrations\" WHERE \"module\" = 'ruddr'",
          );
          recordsBefore = _rows(db, _records);
        } finally {
          db.close();
        }
      });

      group('when the renamed server starts on it,', () {
        late int readyz;
        late String output;
        late List<Map<String, Object?>> records;

        setUpAll(() async {
          (readyz, output) = await _startAndStop(scratch.path);
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            records = _rows(db, _records);
          } finally {
            db.close();
          }
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test('then both records stay as they were.', () {
          expect(records, recordsBefore);
        });
      });
    },
  );
}

/// The latest migration, which a database the server migrated last stands at.
final String _latest = File('migrations/migration_registry.txt')
    .readAsLinesSync()
    .lastWhere((line) => line.trim().isNotEmpty && !line.startsWith('#'))
    .trim();

const _records =
    'SELECT "module", "version", "timestamp" FROM "serverpod_migrations" '
    'ORDER BY "module"';

/// The tables and indexes, but SQLite's own: a start's `PRAGMA optimize`
/// may add its statistics.
const _schema =
    'SELECT "type", "name", "tbl_name", "sql" FROM "sqlite_master" '
    'WHERE "name" NOT LIKE \'sqlite_%\' ORDER BY "name"';

const _chats = '''
SELECT "chat"."id", "agentKind", "cwd", "createdAt", "avatarSeed",
  "chat_transcript"."id" AS "transcript", "chat_transcript"."sessionId",
  "chat_transcript"."path"
FROM "chat" LEFT JOIN "chat_transcript" ON "chat_transcript"."chatId" = "chat"."id"
ORDER BY "chat"."id"
''';

List<Map<String, Object?>> _rows(Database db, String sql) => [
  for (final row in db.select(sql)) {...row},
];

/// Starts the development server in [directory], where its database is,
/// from the executable compiled once from the sources, with no hc core, on
/// a port it binds itself, until `/readyz` on that port answers 200 or 60 s
/// pass, then stops it. The port is the one read from the server's own
/// sockets, so no other test's server can answer for it. Returns the last
/// answer and what it printed.
Future<(int, String)> _startAndStop(String directory) async {
  final package = Directory.current.path;
  await Directory('$directory/config').create(recursive: true);
  await File(
    '$package/config/development.yaml',
  ).copy('$directory/config/development.yaml');
  final migrations = Link('$directory/migrations');
  if (!migrations.existsSync()) await migrations.create('$package/migrations');
  final server = await Process.start(
    await compiledServer(),
    ['--mode', 'development', '--apply-migrations'],
    workingDirectory: directory,
    environment: {
      for (final entry in Platform.environment.entries)
        if (!entry.key.startsWith('SERVERPOD_') &&
            entry.key != 'CLAUDE_CONFIG_DIR' &&
            entry.key != 'CODEX_HOME')
          entry.key: entry.value,
      'SERVERPOD_API_SERVER_PORT': '0',
      'SERVERPOD_SERVICE_SECRET': 'ruddr-test-only-service-secret',
      // A scratch HOME: the server reads Claude's settings there, never
      // the owner's (SPEC §9.1).
      'HOME': '$directory/home',
      // No core answers here, so the server never reaches the owner's.
      'HC_SOCKET': '$directory/no-core.sock',
    },
    includeParentEnvironment: false,
  );
  final output = StringBuffer();
  final done = Future.wait([
    server.stdout.transform(systemEncoding.decoder).forEach(output.write),
    server.stderr.transform(systemEncoding.decoder).forEach(output.write),
  ]);
  var readyz = 0;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 1);
  try {
    final port = (await untilListening(
      server,
      output: output.toString,
      within: const Duration(seconds: 60),
    )).single;
    final deadline = DateTime.now().add(const Duration(seconds: 60));
    while (readyz != 200 && DateTime.now().isBefore(deadline)) {
      try {
        final request = await client.get('127.0.0.1', port, '/readyz');
        final response = await request.close();
        await response.drain<void>();
        readyz = response.statusCode;
      } on SocketException {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      } on HttpException {
        // A server still starting can take the connection and close it
        // before it answers.
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  } on StateError {
    // It never listened: the expects say so, with what it printed.
  } finally {
    client.close(force: true);
    server.kill(ProcessSignal.sigterm);
    await server.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        server.kill(ProcessSignal.sigkill);
        return server.exitCode;
      },
    );
    await done;
  }
  return (readyz, '$output');
}
