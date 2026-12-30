import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/machine/libc.dart' show hardLink;
import 'package:ruddr_server/src/starts/limits.dart';

/// Takes one backup as the server does, as a process a test can cut off, or
/// stop as systemd stops the server, with a SIGTERM (L613):
///
/// `take_backup <data folder> <database> <backups folder> <UTC time>`
///
/// A fifth word gives each of its programs so many seconds, in place of a
/// backup's own time.
///
/// With `HOLDS_LINKS` naming a file, the backup waits for good at the first
/// file it links to a copy it made, as on a disk that doesn't answer, once it
/// wrote that file to say so.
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
    link: Platform.environment.containsKey(_holdsLinks) ? _hold : hardLink,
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

const _holdsLinks = 'HOLDS_LINKS';

/// The link of [path] as [name] that never comes: says in the file
/// [_holdsLinks] names that it waits, and holds its isolate as a call the disk
/// is in does.
void _hold(String path, String name) {
  File(Platform.environment[_holdsLinks]!).createSync();
  sleep(const Duration(days: 1));
}
