import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/starts/limits.dart';

/// Takes one backup as the server does, as a process a test can cut off, or
/// stop as systemd stops the server, with a SIGTERM (L613):
///
/// `take_backup <data folder> <database> <backups folder> <UTC time>`
///
/// A fifth word gives each of its programs so many seconds, in place of a
/// backup's own time.
///
/// Exits 0 once it's in the backups folder, 1 when it failed. Stopped, it
/// closes the backups and exits 0, as the server's stop does.
Future<void> main(List<String> args) async {
  final [data, database, folder, at, ...has] = args;
  final backups = Backups(
    dataFolder: data,
    database: database,
    folder: () async => folder,
    now: () => DateTime.parse(at),
    within: has.isEmpty
        ? hourlyWithin
        : Duration(seconds: int.parse(has.single)),
    log: stderr.writeln,
  );
  var stopping = false;
  ProcessSignal.sigterm.watch().listen((_) async {
    stopping = true;
    await backups.close();
    exit(0);
  });
  final taken = await backups.take();
  // The stop ends the process itself.
  if (stopping) return Completer<void>().future;
  await stderr.flush();
  exit(taken == null ? 1 : 0);
}
