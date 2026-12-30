import 'dart:io';

import 'package:ruddr_server/src/backups/kept_once.dart';
import 'package:ruddr_server/src/machine/libc.dart';
import 'package:sqlite3/sqlite3.dart' show OpenMode, sqlite3;
import 'package:test/test.dart';

/// A scratch folder made under [parent], the system's temporary folder
/// unless given, and removed after the test, or the group in a
/// `setUpAll`.
Future<String> scratchFolder(String name, {String? parent}) async {
  final folder = await Directory(
    parent ?? Directory.systemTemp.path,
  ).createTemp('$name.');
  addTearDown(() async {
    // A folder a test made read-only is removed all the same.
    await Process.run('chmod', ['-R', 'u+rwx', folder.path]);
    await folder.delete(recursive: true);
  });
  return folder.path;
}

/// A folder on another disk than [folder]'s, to make a [scratchFolder] in:
/// memory's, or, where [folder] is there itself, as a guarded run's
/// temporary files are (S592), the disk's own. Null with one disk alone in
/// reach.
String? onAnotherDisk(String folder) {
  final disk = _diskOf(folder);
  return const [
    '/dev/shm',
    '/var/tmp',
  ].where((other) => ![null, disk].contains(_diskOf(other))).firstOrNull;
}

/// The number of the device [path] is on, which no rename crosses; null for
/// a path that isn't there.
String? _diskOf(String path) {
  final said = Process.runSync('stat', [
    if (Platform.isMacOS) ...['-f', '%d'] else ...['-c', '%d'],
    path,
  ]);
  return said.exitCode == 0 ? '${said.stdout}'.trim() : null;
}

/// Writes [files] in [folder], each by its path there, holding its text.
Future<void> writeFiles(String folder, Map<String, String> files) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('$folder/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }
}

/// Makes the SQLite database [path] with a table `note`, whose rows hold
/// [notes] in turn.
void makeDatabase(String path, List<String> notes) {
  final db = sqlite3.open(path);
  try {
    db.execute('CREATE TABLE note (id INTEGER PRIMARY KEY, text TEXT)');
    for (final note in notes) {
      db.execute('INSERT INTO note (text) VALUES (?)', [note]);
    }
  } finally {
    db.close();
  }
}

/// A pipe at [path], whose reader waits for one who writes it.
Future<void> pipeAt(String path) async {
  final made = await Process.run('mkfifo', [path]);
  if (made.exitCode != 0) throw StateError('mkfifo: ${made.stderr}');
}

/// Grows the SQLite database [path] by [megabytes] of random bytes, which gzip
/// can't shrink, so tar takes a while to archive it.
void growDatabase(String path, int megabytes) {
  final db = sqlite3.open(path);
  try {
    db.execute('CREATE TABLE grown (bytes BLOB)');
    for (var n = 0; n < megabytes; n++) {
      db.execute('INSERT INTO grown VALUES (randomblob(1048576))');
    }
  } finally {
    db.close();
  }
}

/// The text of each row of the table [table]'s column [column] in the
/// SQLite database [path], by its id.
List<String> rowsOf(String path, String table, String column) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    return [
      for (final row in db.select(
        'SELECT "$column" FROM "$table" ORDER BY id',
      ))
        '${row.values.first}',
    ];
  } finally {
    db.close();
  }
}

/// What `PRAGMA integrity_check` says of the SQLite database [path], a line
/// each.
List<String> integrityOf(String path) {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    return [
      for (final row in db.select('PRAGMA integrity_check'))
        '${row.values.first}',
    ];
  } finally {
    db.close();
  }
}

/// What `diff -r` says apart between the folders [one] and [other].
Future<String> apart(String one, String other) async {
  final told = await Process.run('diff', ['-r', one, other]);
  return '${told.stdout}${told.stderr}';
}

/// The files kept once beside the backups in [folder], each by its path,
/// sorted; none with no such folder.
List<String> keptIn(String folder) {
  final kept = Directory('$folder/${KeptOnce.folderName}');
  if (!kept.existsSync()) return const [];
  return [for (final entity in kept.listSync()) entity.path]..sort();
}

/// Turns the byte [at] of the file [path] into another, as a disk's bad
/// sector would.
void damageByte(String path, {required int at}) {
  final bytes = File(path).readAsBytesSync();
  bytes[at] ^= 0xff;
  File(path).writeAsBytesSync(bytes);
}

/// Every file the archive [archive] holds, by its path in it, sorted; its
/// folders left out.
Future<List<String>> filesIn(String archive) async {
  final listed = await Process.run('tar', ['-tzf', archive]);
  if (listed.exitCode != 0) {
    throw StateError('tar couldn\'t read $archive: ${listed.stderr}');
  }
  return [
    for (final line in '${listed.stdout}'.split('\n'))
      if (line.isNotEmpty && !line.endsWith('/')) line,
  ]..sort();
}

/// Unpacks the backup [archive] into a scratch folder, its database by its own
/// name and the files it keeps beside it put back there, as restore.sh has
/// them ([putKeptBack]), linked by [link], and gives that folder.
Future<String> unpack(String archive, {LinkFile link = hardLink}) async {
  final into = await scratchFolder('unpacked');
  final unpacked = await Process.run('tar', ['-xzf', archive, '-C', into]);
  if (unpacked.exitCode != 0) {
    throw StateError('tar couldn\'t unpack $archive: ${unpacked.stderr}');
  }
  final list = File('$into/${KeptList.fileName}');
  if (!list.existsSync()) return into;
  final why = await putKeptBack(
    unpacked: into,
    backups: File(archive).parent.path,
    link: link,
  );
  if (why != null) throw StateError('unpacking $archive failed: $why');
  await list.delete();
  await File('$into/${KeptList.databaseName}').rename('$into/ruddr.db');
  return into;
}

/// The names in [folder], dot names too, sorted.
List<String> namesIn(String folder) => [
  for (final entity in Directory(folder).listSync())
    entity.path.substring(folder.length + 1),
]..sort();

/// Writes [megabytes] of random bytes in the file [path], which gzip can't
/// shrink.
Future<void> writeRandom(String path, int megabytes) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await File(
    '/dev/urandom',
  ).openRead(0, megabytes << 20).pipe(file.openWrite());
}

/// Overwrites the SQLite database [path] with text SQLite can't read.
void makeDatabaseUnreadable(String path) =>
    File(path).writeAsStringSync('no database' * 1000);

/// Overwrites the page [page] of the SQLite database [path], counted from
/// 1, with bytes no page holds, as a disk's fault would.
Future<void> corruptPage(String path, int page) async {
  final db = sqlite3.open(path, mode: OpenMode.readOnly);
  final int size;
  try {
    size = db.select('PRAGMA page_size').single.values.first! as int;
  } finally {
    db.close();
  }
  final file = await File(path).open(mode: FileMode.append);
  try {
    await file.setPosition((page - 1) * size);
    await file.writeFrom(List.filled(size, 0xff));
  } finally {
    await file.close();
  }
}
