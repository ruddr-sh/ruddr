import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';

/// Takes one backup as the server does, as a process a test can cut off:
///
/// `take_backup <data folder> <database> <backups folder> <UTC time>`
///
/// Exits 0 once it's in the backups folder, 1 when it failed.
Future<void> main(List<String> args) async {
  final [data, database, folder, at] = args;
  final backups = Backups(
    dataFolder: data,
    database: database,
    folder: () async => folder,
    now: () => DateTime.parse(at),
    log: stderr.writeln,
  );
  final taken = await backups.take();
  await stderr.flush();
  exit(taken == null ? 1 : 0);
}
