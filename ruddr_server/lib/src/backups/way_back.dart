import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_client/local_server.dart';
import 'package:serverpod_database/serverpod_database.dart'
    show MigrationManager;
import 'package:sqlite3/sqlite3.dart' show OpenMode, SqliteException, sqlite3;

import '../agents/credential_files.dart' show onlyYours;
import '../chats/chat_marks.dart' show MarkMaker;
import '../former_migrations.dart' show formerModule;
import '../generated/protocol.dart' show Protocol;
import '../machine/disk_service.dart';
import '../whole_file.dart';
import 'backups.dart' show copyDatabase;

/// The way back from an update (S814): your data as it was, kept before a
/// newer server migrates it, so that the server before it can come back
/// whole while the new one hasn't answered.
///
/// Whoever starts the server, the copy is its own: before it applies a
/// migration ([keep]), it copies the database as a backup does
/// ([copyDatabase]) to [underWayName] beside it, readable by you alone.
/// While that name is there, the update isn't done, and a server that starts
/// again on data an earlier start migrated leaves the copy as it is. One
/// whose migration fails puts the copy back ([putBack]) and ends, so what's
/// on the disk is always whole and of one version. Once the server's whole
/// start has gone through and it answers ([answered]), the update is done,
/// and the copy is [keptName] until the next one, one at most.
///
/// On Linux and in WSL, install.sh puts the build back, and this copy where
/// the new server had migrated and then failed: what it replaces waits in
/// [installName] until the new server says there that it answers, in
/// [answeredName]. A Mac's app is replaced whole, so its server stays ended,
/// saying why in the data folder, where the app reads it ([ends]), until the
/// app's next version.
final class WayBack {
  WayBack({
    required String database,
    required this.server,
    this.freeOn = _freeOn,
    this.takenBackBy = const Duration(seconds: 150),
    this.log = _say,
  }) : database = File(database).absolute.path;

  /// The database's file.
  final String database;

  /// The server's folder, whose `migrations/` it applies.
  final Directory server;

  /// The free space on the disk a folder is on, in bytes; null where it
  /// can't be read.
  final Future<int?> Function(String folder) freeOn;

  /// By when, from the data's copy on, the server before this one is back, if
  /// it comes back: the 120 s an install.sh waits for an answer
  /// (`ANSWER_WITHIN`), and 30 more for it to see that they're over, on a busy
  /// machine too, and end this one.
  final Duration takenBackBy;

  /// Hears that [takenBackBy] passed with the update not done.
  final void Function(String message) log;

  static void _say(String message) => stderr.writeln('update: $message');

  /// The copy's name after the database's, while the update isn't done.
  static const underWayName = '.way-back';

  /// The copy's name after the database's, once it is.
  static const keptName = '.before-update';

  /// The folder in the data folder where install.sh sets aside what it
  /// replaces, until the new server has answered.
  static const installName = 'build.old';

  /// The file there by which the new server says that it answers.
  static const answeredName = '.answered';

  /// How long the server leaves between its asks of itself ([answered]).
  static const _askAgain = Duration(seconds: 1);

  String get _underWay => '$database$underWayName';
  String get _kept => '$database$keptName';
  String get _folder => File(database).parent.path;

  /// Whether the server stops, so it asks itself nothing more ([answered]).
  var _closed = false;

  /// Whether the copy can still come back over the data ([settled]), and done
  /// once it can't.
  var _comesBack = false;
  final _settled = Completer<void>();

  /// Ends the wait for the update once [takenBackBy] passed.
  Timer? _limit;

  /// Done once what's written to the data stays, as the update is
  /// ([answered]): until then the copy can come back over it, and a call that
  /// writes would be lost with no word (S871; holdWrites). Past [takenBackBy]
  /// with this server still here, nobody takes it back, and it's done too, as
  /// for one that can't reach itself, which its log says. Null with no copy
  /// that could, as where the server had nothing to migrate. It fails with
  /// [UpdateUndone] once the server stops first ([close]).
  Future<void>? get settled => _comesBack ? _settled.future : null;

  /// Whether an install.sh put this server in and waits for it to answer, or
  /// was cut short there: what it replaced can come back.
  bool get installing => Directory('$_folder/$installName').existsSync();

  /// Whether an update isn't done yet: an install.sh's ([installing]), or one
  /// whose data an earlier start, or this one, copied to migrate it.
  bool get underWay => installing || File(_underWay).existsSync();

  /// Whether the server has a migration to apply to the database, of those
  /// Serverpod lists: to one that isn't there yet too, and to none a newer
  /// server brought past its own last one. A migration is named by its time,
  /// so its name says which is the later.
  Future<bool> migrates() async {
    final versions = await MigrationManager.fromDirectory(
      server,
    ).listAvailableVersions();
    if (versions.isEmpty) return false;
    final version = _versionOf(database);
    return version == null || version.compareTo(versions.last) < 0;
  }

  /// The migration the database at [path] was last brought to; null for one
  /// that isn't there, or that no server migrated.
  static String? _versionOf(String path) {
    if (!File(path).existsSync()) return null;
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      db.execute('PRAGMA busy_timeout = 5000');
      final versions = {
        for (final row in db.select(
          'SELECT module, version FROM serverpod_migrations',
        ))
          row['module']: row['version'] as String,
      };
      return versions[Protocol().getModuleName()] ?? versions[formerModule];
    } on SqliteException {
      // No server's record is in it.
      return null;
    } finally {
      db.close();
    }
  }

  /// Why the disk has no room for the copy that [keep] would make, in words;
  /// null when it has, when there's none to make, and when the disk doesn't
  /// say.
  Future<String?> room() async {
    if (!await _copies()) return null;
    final needs = _sizeOf(database) + _sizeOf('$database-wal');
    final free = await freeOn(_folder);
    // The copies there now go first.
    final has = free == null ? null : free + _sizeOf(_kept);
    if (has == null || has >= needs) return null;
    return 'there\'s no room for the copy of your data that an update keeps: '
        'it takes ${(needs / 1e6).ceil()} MB, and ${has ~/ 1e6} MB are free';
  }

  /// Whether the server copies the database as it starts: it has one to
  /// migrate, and the copy there, if any, isn't of the data as it was before
  /// a migration.
  Future<bool> _copies() async =>
      File(database).existsSync() &&
      await migrates() &&
      (!File(_underWay).existsSync() ||
          _versionOf(_underWay) == _versionOf(database));

  /// Keeps the database as it is, before a migration changes it: its copy is
  /// whole and checked under [underWayName] before anything else, or there's
  /// none. Gives why it failed, in words, or null.
  Future<String?> keep() async {
    final why = await _keep();
    // One from an earlier start too, whose update isn't done.
    _comesBack = why == null && File(_underWay).existsSync();
    if (_comesBack) {
      _limit = Timer(takenBackBy, () {
        log(
          'it isn\'t told as done after ${takenBackBy.inSeconds} s, and the '
          'version before isn\'t back: what you do from here on is kept, and '
          'what waited for it goes on',
        );
        stays();
      });
    }
    return why;
  }

  Future<String?> _keep() async {
    if (!await _copies()) return null;
    if (await room() case final why?) return why;
    final part = File('$_underWay.part');
    String? failed;
    try {
      final kept = File(_kept);
      if (await kept.exists()) await kept.delete();
      if (await part.exists()) await part.delete();
      await part.create();
      await onlyYours('600', part.path);
      failed = await _copyAside(database, part.path);
      if (failed == null) await part.rename(_underWay);
    } on FileSystemException catch (error) {
      failed =
          'copying the database failed: '
          '${error.osError?.message ?? error.message}';
    }
    if (failed != null && part.existsSync()) part.deleteSync();
    return failed;
  }

  /// [copyDatabase] on an isolate of its own, which takes the two paths
  /// alone.
  static Future<String?> _copyAside(String source, String target) =>
      Isolate.run(() => copyDatabase(source, target));

  /// Puts the copy back over the database, once nothing has that open, as a
  /// migration of it failed. The marks' key goes first ([MarkMaker.keyAt]),
  /// so that no mark given since the copy says anything of the older data; one
  /// that can't go is said in the log, and your data comes back all the same.
  ///
  /// Throws [FileSystemException] when the copy couldn't be put back.
  Future<void> putBack() async {
    if (!File(_underWay).existsSync()) return;
    for (final log in ['-wal', '-shm', '-journal']) {
      final file = File('$database$log');
      if (await file.exists()) await file.delete();
    }
    final key = File('$_folder/${MarkMaker.keyFile}');
    try {
      await key.delete();
    } on PathNotFoundException {
      // No server made one yet.
    } on FileSystemException catch (error) {
      stderr.writeln(
        'update: ${key.path} isn\'t deleted: '
        '${error.osError?.message ?? error.message}',
      );
    }
    await File(_underWay).rename(database);
  }

  /// Waits until the server answers as the app asks it who it is, on the
  /// port in its data folder ([_servesIn]), then says so, which ends the
  /// update: to the install.sh that waits for it, or the next start's where
  /// that one was cut short; else the copy becomes the one from before the
  /// update. One that never answers says nothing, so the server before it
  /// can still come back. The wait ends with [close].
  ///
  /// It's asked only past the last step that the server's start awaits (`run`,
  /// server.dart): one that throws before it takes the update back.
  ///
  /// Throws [FileSystemException] when it couldn't be said.
  Future<void> answered() async {
    while (!await _servesIn(_folder)) {
      if (_closed) return;
      await Future<void>.delayed(_askAgain);
    }
    if (installing) {
      await File(
        '$_folder/$installName/$answeredName',
      ).writeAsString('', flush: true);
    } else if (File(_underWay).existsSync()) {
      await File(_underWay).rename(_kept);
    }
    final said = File('$_folder/$notStartedFileName');
    if (await said.exists()) await said.delete();
    stays();
  }

  /// Has what's written from here on stay ([settled]): the update is done, or
  /// the server goes on though that couldn't be said.
  void stays() {
    if (_settled.isCompleted) return;
    _limit?.cancel();
    _comesBack = false;
    _settled.complete();
  }

  /// Ends the wait of [answered], as the server stops, and with it that of
  /// each call that writes ([settled]), so the stop waits for none of them.
  void close() {
    _closed = true;
    _limit?.cancel();
    if (!_settled.isCompleted) {
      _settled
        ..future.ignore()
        ..completeError(const UpdateUndone());
    }
  }

  /// Says in the data folder why the server can't start, [why]
  /// ([sayNotStarted]), and gives the status it ends with:
  ///
  /// - 1 where an install.sh put it in, which takes it back and says [why].
  ///   If that one was cut short, systemd starts the service again, which
  ///   puts back what it replaced.
  /// - 0 elsewhere: launchd and systemd leave a server that ended well
  ///   ended. One that failed, they start over and over, each start copying
  ///   your data anew.
  Future<int> ends(String why) async {
    await sayNotStarted(_folder, why);
    return installing ? 1 : 0;
  }

  static int _sizeOf(String path) {
    final stat = FileStat.statSync(path);
    return stat.type == FileSystemEntityType.notFound ? 0 : stat.size;
  }

  static Future<int?> _freeOn(String folder) async =>
      (await DiskService.diskOf(folder))?.free;
}

/// What a call that writes ends with where its server stops before the update
/// that put it in is done ([WayBack.settled]): nothing of it was begun.
final class UpdateUndone implements Exception {
  const UpdateUndone();

  @override
  String toString() =>
      'the server stops before the update that put it in is done: nothing of '
      'this call was begun';
}

/// Says in the data folder [folder] why its server couldn't start, [why]
/// ([whyNotStartedIn]): for the app on a Mac, which else says only that it
/// can't reach it, and for the install.sh that takes the server back. One
/// that can't be said is in the server's log.
Future<void> sayNotStarted(String folder, String why) async {
  try {
    await writeFileWhole('$folder/$notStartedFileName', '$why\n');
  } on FileSystemException catch (error) {
    stderr.writeln(
      'update: $folder/$notStartedFileName isn\'t written: '
      '${error.osError?.message ?? error.message}',
    );
  }
}

/// The argument that runs the server's binary as install.sh's ask of the
/// server it started (S814): `bundle/bin/main --answers <data folder>`,
/// which ends well once that one answers ([answersIn]).
const answersArgument = '--answers';

/// The argument that runs the server's binary as install.sh's look at the
/// room for the copy an update keeps (S814): `bundle/bin/main --update-room
/// <data folder>`, run in the build's folder, whose migrations it reads. It
/// prints why there's none ([WayBack.room]), or nothing.
const updateRoomArgument = '--update-room';

/// Whether the server that serves on the data folder [folder] answers
/// ([_servesIn]); one an install put in, only once it said so itself, its
/// whole start gone through ([WayBack.answered]).
Future<bool> answersIn(String folder) async {
  final install = '$folder/${WayBack.installName}';
  if (Directory(install).existsSync() &&
      !File('$install/${WayBack.answeredName}').existsSync()) {
    return false;
  }
  return _servesIn(folder);
}

/// Whether a server answers on the port in the data folder [folder], as the
/// app asks it who it is ([answersAsRuddr]).
Future<bool> _servesIn(String folder) async {
  final port = portIn(folder);
  return port != null &&
      await answersAsRuddr(Uri.parse('http://localhost:$port/'));
}
