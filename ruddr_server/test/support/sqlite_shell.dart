import 'dart:io';

/// The `sqlite3` command here, or null where it isn't installed: the
/// migration tests write and read their databases with it.
final String? sqlite3Here = [
  '/usr/bin/sqlite3',
  '/bin/sqlite3',
].where((path) => File(path).existsSync()).firstOrNull;

/// Runs [sql] on the database at [path] with [sqlite3Here], its foreign
/// keys on; returns what it printed.
Future<String> sqliteRun(String path, String sql) async {
  final process = await Process.start(sqlite3Here!, [path]);
  final stdout = process.stdout.transform(systemEncoding.decoder).join();
  final stderr = process.stderr.transform(systemEncoding.decoder).join();
  process.stdin.write('PRAGMA foreign_keys=ON;\n$sql');
  await process.stdin.close();
  final code = await process.exitCode;
  if (code != 0) throw StateError('sqlite3 failed: ${await stderr}');
  return stdout;
}
