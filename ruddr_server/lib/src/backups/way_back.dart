import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_client/local_server.dart';
import 'package:serverpod_database/serverpod_database.dart'
    show MigrationManager;
import 'package:sqlite3/sqlite3.dart' show OpenMode, SqliteException, sqlite3;

import '../agents/credential_files.dart' show onlyYours;
import '../changes/baked_changes.dart' show BakedChanges;
import '../chats/chat_marks.dart' show MarkMaker;
import '../former_migrations.dart' show formerModule;
import '../generated/protocol.dart' show Protocol;
import '../machine/disk_service.dart';
import '../starts/starts.dart';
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
/// and the copy is [keptName] until the next one is, one at most; or until
/// that one finds no room for both.
///
/// On Linux and in WSL, install.sh puts the build back, and this copy where
/// the new server had migrated and then failed: what it replaces waits in
/// [installName] until the new server says there that it answers, in
/// [answeredName]. From then on what it replaced is the version before, in
/// [beforeName], which goes once this server has run for an hour without a
/// stop ([stands]; S862). A Mac's app is replaced whole, so its server stays ended,
/// saying why in the data folder, where the app reads it ([ends]), until the
/// app's next version.
final class WayBack {
  WayBack({
    required String database,
    required this.server,
    this.freeOn = _freeOn,
    this.takenBackBy = const Duration(seconds: 150),
    this.log = _say,
    this.run = _runHere,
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

  /// Runs a program with its arguments.
  final Future<ProcessResult> Function(String program, List<String> arguments)
  run;

  /// The copy's name after the database's, while the update isn't done.
  static const underWayName = '.way-back';

  /// The copy's name after the database's, once it is.
  static const keptName = '.before-update';

  /// The folder in the data folder where install.sh sets aside what it
  /// replaces, until the new server has answered.
  static const installName = 'build.old';

  /// The file there by which the new server says that the update is done
  /// ([answered]): its being there is the word, whatever is in it (S942).
  static const answeredName = '.answered';

  /// The file there that says this install's copy was made ([_isCopied]), and
  /// whether the server migrates the data: where it doesn't, and fails, your
  /// data stays with what was done in it, and the copy goes.
  static const _copied = '.data';
  static const _asItWas = 'as it was\n';

  /// The folder in the data folder where install.sh keeps the version before
  /// the last update, whole, for `install.sh --back` to put back (S862).
  static const beforeName = 'build.before';

  /// How long a server runs without a stop before the version before it goes.
  static const _standsAfter = Duration(hours: 1);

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

  /// How long this server has run since it kept the data ([keep]).
  final _since = Stopwatch();

  /// Done once the server stops, which ends the ask that waits for its answer
  /// ([answered]).
  final _stops = Completer<void>();

  /// Done once what's written to the data stays, as the update is
  /// ([answered]): until then the copy can come back over it, and a call that
  /// writes would be lost with no word (S871; holdWrites). Null with no copy
  /// that could, as where the server had nothing to migrate. It fails with
  /// [UpdateUndone] once the server stops first ([close]).
  Future<void>? get settled => _comesBack ? _settled.future : null;

  /// Until this server has stood ([stands]).
  Timer? _standing;

  /// Whether an install.sh put this server in and waits for it to answer, or
  /// was cut short there: what it replaced can come back.
  bool get installing => Directory('$_folder/$installName').existsSync();

  /// Whether that install replaces a version, which can come back.
  bool get _replaced => Directory('$_folder/$installName/bundle').existsSync();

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
  /// say. With [installs], as an install asks before it puts this server in.
  Future<String?> room({bool installs = false}) async {
    if (!await _copies(
      replaces: installing
          ? _replaced
          : installs && Directory('$_folder/bundle').existsSync(),
    )) {
      return null;
    }
    final needs = _needs;
    final free = await freeOn(_folder);
    // The copy there now goes first where it has to ([_makeRoom]).
    final has = free == null ? null : free + _sizeOf(_kept);
    if (has == null || has >= needs) return null;
    return 'there\'s no room for the copy of your data that an update keeps: '
        'it takes ${(needs / 1e6).ceil()} MB, and ${has ~/ 1e6} MB are free';
  }

  /// What the copy that [keep] makes takes, in bytes.
  int get _needs => _sizeOf(database) + _sizeOf('$database-wal');

  /// Whether the server copies the database as it starts: it has one to
  /// migrate, and the copy there, if any, isn't of the data as it was before
  /// a migration. One that [replaces] a version, as an install.sh puts it
  /// in, copies it once whatever it migrates (S862), as going back to that
  /// version needs your data as it left it: a newer server may write in it
  /// what an older one can't read, with no migration.
  Future<bool> _copies({required bool replaces}) async {
    if (!File(database).existsSync()) return false;
    if (replaces) return !_isCopied;
    return await migrates() &&
        (!File(_underWay).existsSync() ||
            _versionOf(_underWay) == _versionOf(database));
  }

  /// Whether this install's copy is made, and stands: [_copied] says so, and
  /// it's there still, or the server has answered since. One that went back
  /// over the data ([putBack]) is made again: systemd starts a server whose
  /// migration failed again, until install.sh sees that it ended.
  bool get _isCopied =>
      File('$_folder/$installName/$_copied').existsSync() &&
      (File(_underWay).existsSync() ||
          File('$_folder/$installName/$answeredName').existsSync());

  /// Keeps the database as it is, before a migration changes it: its copy is
  /// whole and checked under [underWayName] before anything else, or there's
  /// none. Gives why it failed, in words, or null.
  Future<String?> keep() async {
    final why = await _keep();
    if (why != null || !underWay) return why;
    // One from an earlier start too, whose update isn't done.
    _comesBack = File(_underWay).existsSync() && !_leftAsItWas;
    _since.start();
    return null;
  }

  /// Whether the copy is of data this install's server didn't migrate, which
  /// stays whatever becomes of it.
  bool get _leftAsItWas {
    final copied = File('$_folder/$installName/$_copied');
    return copied.existsSync() && copied.readAsStringSync() == _asItWas;
  }

  Future<String?> _keep() async {
    if (!await _copies(replaces: _replaced)) return null;
    if (await room() case final why?) return why;
    final migrated = await migrates();
    final part = File('$_underWay.part');
    String? failed;
    try {
      if (await part.exists()) await part.delete();
      await _makeRoom();
      await part.create();
      await onlyYours('600', part.path);
      failed = await _copyAside(database, part.path);
      if (failed == null) {
        await part.rename(_underWay);
        if (_replaced) {
          await writeFileWhole(
            '$_folder/$installName/$_copied',
            migrated ? 'migrated\n' : _asItWas,
          );
        }
      }
    } on FileSystemException catch (error) {
      failed =
          'copying the database failed: '
          '${error.osError?.message ?? error.message}';
    }
    if (failed != null && part.existsSync()) part.deleteSync();
    return failed;
  }

  /// Lets the copy from before the last update go where the disk has no room
  /// for the new one beside it.
  Future<void> _makeRoom() async {
    final kept = File(_kept);
    final free = await freeOn(_folder);
    if (free == null || free >= _needs || !await kept.exists()) return;
    await kept.delete();
    stderr.writeln(
      'update: there\'s no room for two copies of your data, so the one from '
      'before the last update went for this one\'s',
    );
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
  /// update. One ask waits for its answer as long as the update can: a server
  /// that reads every chat is so busy that its own answer takes many seconds to
  /// come round, and one asked anew every other second had none in 120 s (S942).
  ///
  /// One that never answers says nothing while the server before it can still
  /// come back; past [takenBackBy] since it kept the data, and one ask at the
  /// least, nobody brings that one back, and with this one still here the update
  /// is done too (S862), so that no later start takes the copy for one to put
  /// over newer data. With no update under way it asks until it answers. The
  /// wait ends with [close].
  ///
  /// It's the one place that says so, called past the last step that the
  /// server's start awaits (`run`, server.dart): a start that isn't through has
  /// said nothing, however long it takes, so one that fails is taken back. Only
  /// once it's said does what's written stay ([settled]): an install.sh that a
  /// busy machine held up goes by that word alone (S942).
  ///
  /// Throws [FileSystemException] when it couldn't be said.
  Future<void> answered() async {
    final limited = underWay;
    var within = takenBackBy - _since.elapsed;
    if (within < findWithin) within = findWithin;
    var answers = false;
    do {
      answers = await _servesIn(
        _folder,
        within: within,
        unless: _stops.future,
      );
      if (_closed) return;
      if (answers) break;
      await Future<void>.delayed(_askAgain);
      if (_closed) return;
      within = takenBackBy - _since.elapsed;
    } while (!limited || within > Duration.zero);
    await _saysDone();
    if (!answers) {
      log(
        'it isn\'t told as done after ${takenBackBy.inSeconds} s, and the '
        'version before isn\'t back: what you do from here on is kept, and '
        'what waited for it goes on',
      );
    }
    stays();
  }

  /// Says that the update is done, where the next start and an install.sh go by
  /// it. From then on neither puts the copy back over your data.
  ///
  /// Throws [FileSystemException] when it couldn't be said.
  Future<void> _saysDone() async {
    if (installing) {
      await File(
        '$_folder/$installName/$answeredName',
      ).writeAsString('', flush: true);
    } else if (File(_underWay).existsSync()) {
      await File(_underWay).rename(_kept);
    }
    final failed = File('$_folder/$notStartedFileName');
    if (await failed.exists()) await failed.delete();
  }

  /// Has what's written from here on stay ([settled]): the update is done, or
  /// the server goes on though that couldn't be said.
  void stays() {
    if (_settled.isCompleted) return;
    _comesBack = false;
    _settled.complete();
  }

  /// Lets the version before this one go once this server, which answers, has
  /// run for an hour from now without a stop: one that stops, or is stopped,
  /// before that leaves it for the next start's hour. install.sh does it
  /// (`--stood`), which knows whether another install is at work there.
  void stands() {
    if (_closed) return;
    _standing = Timer(_standsAfter, () async {
      if (!Directory('$_folder/$beforeName').existsSync()) return;
      String? failed;
      try {
        final ran = await run('/bin/sh', ['$_folder/install.sh', '--stood']);
        if (ran.exitCode != 0) failed = '${ran.stderr}'.trim();
      } on ProcessException catch (error) {
        failed = error.message;
      }
      if (failed != null) {
        stderr.writeln('update: letting the version before go failed: $failed');
      }
    });
  }

  /// Ends the waits of [answered] and [stands], as the server stops, and with
  /// them that of each call that writes ([settled]), so the stop waits for
  /// none of them.
  void close() {
    _closed = true;
    if (!_stops.isCompleted) _stops.complete();
    _standing?.cancel();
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

  static Future<ProcessResult> _runHere(
    String program,
    List<String> arguments,
  ) => Starts.here.run(program, arguments);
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
/// which ends well once that one answers ([answersIn]), within the seconds
/// that install still waits ([answerWithinVariable]).
const answersArgument = '--answers';

/// The variable that says how many seconds [answersArgument]'s ask may wait for
/// its answer (S942): install.sh's own, with what's left of its time. Not an
/// argument: a server from before it would take one more for a start's own, and
/// start.
const answerWithinVariable = 'ANSWER_WITHIN';

/// How long an ask that [environment] comes with may wait ([answersIn]):
/// [findWithin] where it says none.
Duration answerWithinOf(Map<String, String> environment) =>
    switch (int.tryParse(environment[answerWithinVariable] ?? '')) {
      final said? => Duration(seconds: said),
      null => findWithin,
    };

/// The argument that runs the server's binary as install.sh's look at the
/// room for the copy an update keeps (S814): `bundle/bin/main --update-room
/// <data folder>`, run in the build's folder, whose migrations it reads. It
/// prints why there's none ([WayBack.room]), or nothing.
const updateRoomArgument = '--update-room';

/// The argument that runs the server's binary as install.sh's ask, before it
/// goes back to the version before on your data as it is today (S862):
/// `bundle/bin/main --back-on-data <that version's folder>`. It prints why
/// that one can't live on it ([whyNotBackOnData]), or nothing.
const backOnDataArgument = '--back-on-data';

/// The builds whose servers were started on data this one wrote, and whose
/// lists came whole there, by their numbers (S862): a line each from the
/// release's rehearsal.
///
/// Only that start shows it. The migrations between two builds may all only
/// add, and each enum read a value it doesn't know, and the older server still
/// never come whole: 1.1.0-49's takes connections on the data of the builds
/// after it, and shows no list (S843, the update's rehearsal).
const startedOnThisData = <int>{
  // What the update of 30 December 2026's evening put in.
  4318,
};

/// Why the version whose folder is [build] can't go back on your data as this
/// one has it, in words; null where it can: it's one of [started].
Future<String?> whyNotBackOnData(
  String build, {
  Set<int> started = startedOnThisData,
}) async {
  final baked = await BakedChanges(
    path: '$build/config/changes.json',
  ).read();
  return started.contains(baked.buildNumber)
      ? null
      : 'its server was never started on data that the one after it wrote';
}

/// Whether the server that serves on the data folder [folder] answers
/// ([_servesIn]) within [within]; for one an install put in, whether it said so
/// itself, its whole start gone through ([WayBack.answered]), and nobody asks it.
Future<bool> answersIn(String folder, {Duration within = findWithin}) async {
  final install = '$folder/${WayBack.installName}';
  if (Directory(install).existsSync()) {
    return File('$install/${WayBack.answeredName}').existsSync();
  }
  return _servesIn(folder, within: within);
}

/// Whether a server answers on the port in the data folder [folder] within
/// [within], as the app asks it who it is ([answersAsRuddr]); not once
/// [unless] is done first.
Future<bool> _servesIn(
  String folder, {
  required Duration within,
  Future<void>? unless,
}) async {
  final port = portIn(folder);
  return port != null &&
      await answersAsRuddr(
        Uri.parse('http://localhost:$port/'),
        within: within,
        unless: unless,
      );
}
