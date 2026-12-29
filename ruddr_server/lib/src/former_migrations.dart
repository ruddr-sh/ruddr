import 'dart:io';

import 'package:serverpod/serverpod.dart';
import 'package:sqlite3/sqlite3.dart' show OpenMode, sqlite3;

/// The name Serverpod knew the server's module by before the rename to Ruddr
/// (2026-11-08). It takes the name from the server's package, so it was
/// `command` until then.
const formerModule = 'command';

/// Has a database migrated before the rename keep its migrations: renames
/// its `serverpod_migrations` record of [formerModule] to [module], the name
/// the generated protocol gives, before Serverpod migrates it. A database
/// with no record of [module] would otherwise look new to Serverpod, which
/// would create its tables again.
///
/// It renames the record once, only while there is no [module] record, and
/// only in the SQLite file [database] names when that file exists. The
/// record keeps its version and time, so no migration runs twice. Returns
/// whether it renamed one.
bool adoptFormerMigrations({
  required DatabaseConfig? database,
  required Directory serverDirectory,
  required String module,
}) {
  if (database is! SqliteDatabaseConfig) return false;
  final path = database.withResolvedLocalPath(serverDirectory.path).filePath;
  if (path == ':memory:' || !File(path).existsSync()) return false;
  final db = sqlite3.open(path, mode: OpenMode.readWrite);
  try {
    db.execute('PRAGMA busy_timeout = 5000');
    final tables = db.select(
      "SELECT 1 FROM sqlite_master "
      "WHERE type = 'table' AND name = 'serverpod_migrations'",
    );
    if (tables.isEmpty) return false;
    // Asked first: on a disk that takes no writes, a server with nothing to
    // rename starts all the same (S749).
    final former = db.select(
      'SELECT 1 FROM serverpod_migrations WHERE module = ?',
      [formerModule],
    );
    if (former.isEmpty) return false;
    db.execute(
      'UPDATE serverpod_migrations SET module = ? '
      'WHERE module = ? AND NOT EXISTS '
      '(SELECT 1 FROM serverpod_migrations WHERE module = ?)',
      [module, formerModule, module],
    );
    return db.updatedRows > 0;
  } finally {
    db.close();
  }
}
