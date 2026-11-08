@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../support/server_process.dart';

/// The avatar seed's migration (SPEC §6) on a database from before it: the
/// server applies it at start, and the chats it had keep the seed the app
/// drew them with then, `chat <id>`. The database is written and read with
/// the `sqlite3` command.
void main() {
  group(
    'Given a database before avatar seeds with two chats and their transcript pointers,',
    () {
      late Directory scratch;
      late String database;
      late List<String> ids;
      late String oldChats;
      late String oldTranscripts;
      late String expectedColumns;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('migration.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/command_dev.db';
        await _sqlite(
          database,
          File(
            'migrations/20261107071451965/definition.sql',
          ).readAsStringSync(),
        );
        await _sqlite(database, '''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt")
VALUES ('claude', '/work/a', 1794031258000), ('codex', '/work/b', 1794031259000);
''');
        ids = (await _sqlite(
          database,
          'SELECT "id" FROM "chat" ORDER BY "id";',
        )).trim().split('\n');
        await _sqlite(database, '''
INSERT INTO "chat_transcript" ("id", "chatId", "sessionId", "path", "source", "at")
VALUES (11, ${ids[0]}, 'session-a', '/scratch/a.jsonl', 'startup', 1794031258001),
       (17, ${ids[0]}, 'session-a-resumed', '/scratch/a-resumed.jsonl', 'resume', 1794031258002),
       (29, ${ids[1]}, 'session-b', '/scratch/b.jsonl', 'startup', 1794031259001);
''');
        oldChats = await _sqlite(database, _chatFields);
        oldTranscripts = await _sqlite(database, _transcriptFields);
        final fresh = '${scratch.path}/fresh.db';
        // The latest migration's schema, which the server migrates to.
        final latest = File('migrations/migration_registry.txt')
            .readAsLinesSync()
            .lastWhere(
              (line) => line.trim().isNotEmpty && !line.startsWith('#'),
            )
            .trim();
        await _sqlite(
          fresh,
          File('migrations/$latest/definition.sql').readAsStringSync(),
        );
        expectedColumns = await _sqlite(fresh, _columns);
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late String seeds;
        late String chats;
        late String transcripts;
        late String foreignKeyErrors;
        late String columns;

        setUpAll(() async {
          (readyz, output) = await _startAndStop(scratch.path);
          seeds = await _sqlite(
            database,
            'SELECT "id", "avatarSeed" FROM "chat" ORDER BY "id";',
          );
          chats = await _sqlite(database, _chatFields);
          transcripts = await _sqlite(database, _transcriptFields);
          foreignKeyErrors = await _sqlite(
            database,
            'PRAGMA foreign_key_check;',
          );
          columns = await _sqlite(database, _columns);
        });

        test('then every pre-existing chat field survives unchanged.', () {
          expect(chats, oldChats);
        });

        test(
          'then every transcript pointer survives with its chat relationship.',
          () {
            expect(transcripts, oldTranscripts);
            expect(foreignKeyErrors, isEmpty);
          },
        );

        test(
          'then the migrated columns agree with a fresh generated schema.',
          () {
            expect(columns, expectedColumns, reason: output);
          },
        );

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test(
          'then each chat has its id\'s seed, the one the app drew it with.',
          () {
            expect(
              seeds,
              '${ids[0]}|chat ${ids[0]}\n${ids[1]}|chat ${ids[1]}\n',
              reason: output,
            );
          },
        );
      });
    },
    skip: _sqlite3 == null ? 'no sqlite3 here' : false,
  );
}

final String? _sqlite3 = [
  '/usr/bin/sqlite3',
  '/bin/sqlite3',
].where((path) => File(path).existsSync()).firstOrNull;

/// Runs [sql] on the database at [path]; returns what it printed.
Future<String> _sqlite(String path, String sql) async {
  final process = await Process.start(_sqlite3!, [path]);
  final stdout = process.stdout.transform(systemEncoding.decoder).join();
  final stderr = process.stderr.transform(systemEncoding.decoder).join();
  process.stdin.write('PRAGMA foreign_keys=ON;\n$sql');
  await process.stdin.close();
  final code = await process.exitCode;
  if (code != 0) throw StateError('sqlite3 failed: ${await stderr}');
  return stdout;
}

/// Starts the development server in [directory], where its database is,
/// from the executable compiled once from the sources, with no hc core, on
/// a port it binds itself, until `/readyz` on that port answers 200 or 60 s
/// pass, then stops it. The port is the one read from the server's own
/// sockets, so no other test's server can answer for it. Returns the last
/// answer and what it printed.
Future<(int, String)> _startAndStop(String directory) async {
  final package = Directory.current.path;
  await Directory('$directory/config').create();
  await File(
    '$package/config/development.yaml',
  ).copy('$directory/config/development.yaml');
  await Link('$directory/migrations').create('$package/migrations');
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
      'SERVERPOD_SERVICE_SECRET': 'command-test-only-service-secret',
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

const _chatFields = '''
SELECT "id", "agentKind", "cwd", "hcAddress", "createdAt", "endedAt"
FROM "chat" ORDER BY "id";
''';

const _transcriptFields = '''
SELECT "id", "chatId", "sessionId", "path", "source", "at"
FROM "chat_transcript" ORDER BY "id";
''';

const _columns = '''
PRAGMA table_info('chat');
PRAGMA table_info('chat_transcript');
PRAGMA foreign_key_list('chat_transcript');
PRAGMA index_list('chat_transcript');
''';
