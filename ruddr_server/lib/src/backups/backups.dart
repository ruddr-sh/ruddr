import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show max;

import 'package:sqlite3/sqlite3.dart' show OpenMode, sqlite3;

import '../disk_turns.dart';
import '../machine/libc.dart';
import '../process_tree.dart';
import '../reads_aside.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../starts/limits.dart';
import 'backup_stage.dart';
import 'kept_once.dart';

/// Ruddr's own data, backed up every hour while the installed server runs
/// (S176; backup/p1 A), outside WSL's disk.
///
/// A backup is one archive, `ruddr-<UTC time>.tar.gz`, and the files it
/// names in `kept/` beside it, which hold what tool/restore.sh puts back in
/// the data folder:
///
/// - **The database,** `ruddr.db`: a consistent copy through SQLite's online
///   backup, never a copy of its file, which a write-ahead log keeps
///   changing, and checked with `PRAGMA integrity_check` before it's
///   archived. The copy is one file, with no log of its own.
/// - **What only Ruddr holds** ([entries]), each one the data folder has.
///   What git or a build brings back stays out. Files that are one on disk,
///   as the pages' versions keep theirs (KeptFiles), are one in it too, and
///   one again once restored (S788).
///
/// What takes room is written once (S841): a file of [KeptOnce.least] bytes
/// or more goes into `kept/` by what it holds, read back there before it
/// counts, and each later backup names it for as long as it stands. So an
/// hour writes what's new in it, the database and the small files. A backup
/// with files there needs them, so its archive alone is none: to copy one
/// aside, copy the folder. Its database goes by [KeptList.databaseName], which
/// an older restore.sh refuses. Those in
/// `kept/` are read back a part each hour, all of them in [every]'s day of
/// backups; one that no longer holds what it did is said, and written again.
///
/// The rest is made in [stageName] in the data folder, on WSL's disk: the
/// database's copy, then each entry's, each file copied whole while the
/// server writes on, then archived from there, where nothing writes, and
/// checked whole: the archive must read back to its end, holding the
/// database and each entry. Only then does it go into [folder]: moved in
/// whole, or, on another disk such as Windows', copied in beside its name
/// first and renamed once its size is the archive's, so the folder never
/// holds half of one under its name. Then the oldest of them goes, so the
/// folder keeps [keeps], the newest and the one before, and with it each file
/// in `kept/` that no backup named since the one before that: a restore that
/// reads the one that goes has an hour to end. A backup cut off anywhere
/// leaves the two before it as they were; the next one clears what it left.
///
/// A failure, no room, a folder gone, a database that fails its check, a
/// file that keeps changing as it's copied, Windows' folder not found,
/// keeps the last good backup in place, and is said where the server says
/// its own failures: its log ([log]), the service's journal.
///
/// The first one is due [every] after the newest the folder holds, so the
/// server's restarts make none more often, and a [settle] after the start
/// at the soonest; each after it [every] after the one before.
///
/// The server's stop cuts one under way where it stands, whichever step
/// it's at, and starts nothing more of it ([close]; L613): what takes long
/// on a disk is another program's, which is stopped, or a call no stop can
/// cut, which isn't waited for. So the next start takes it, as one that's
/// due.
final class Backups {
  Backups({
    required String dataFolder,
    required String database,
    required this.folder,
    this.every = const Duration(hours: 1),
    this.settle = const Duration(minutes: 1),
    DateTime Function()? now,
    void Function(String message)? log,
    this.link = hardLink,
    this.within = hourlyWithin,
    DiskTurns? turns,
  }) : dataFolder = Directory(dataFolder).absolute.path,
       database = File(database).absolute.path,
       turns = turns ?? DiskTurns(),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// How long each program of a backup may take.
  final Duration within;

  /// The server's data folder.
  final String dataFolder;

  /// The database's file, `ruddr.db` in the data folder.
  final String database;

  /// Finds where the backups go ([backupFolder]), or throws: asked until
  /// it finds it, then never again.
  final Future<String> Function() folder;

  /// Where the backups go, as [folder] found it.
  Future<String> get _into async => _found ??= await folder();
  String? _found;

  /// How long after a backup the next is due.
  final Duration every;

  /// How long after the start the first is due, at the soonest.
  final Duration settle;

  /// Gives the file at a path one more name.
  final LinkFile link;

  /// Its turn with what the server tidies in the data folder: a backup and a
  /// step of that never run at once (S863).
  final DiskTurns turns;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// What a backup holds beside the database, each one the data folder
  /// has, by its name there (S176's map of the data folder):
  ///
  /// - `decisions/`, `pages/`: each decision's and page's versions, notes
  ///   and captures (§25).
  /// - `units/`: the units' briefs, rounds and patches (§19).
  /// - `state/`: each chat's state, its blocks and their log.
  /// - `images/`: the images of messages, drafts and notes.
  /// - `threads/`: the threads' own records.
  /// - `artifacts/`: the pictures of the artifacts kept as pages (S113).
  /// - `links/`: what each chat's transcripts told of links (S103).
  /// - `roles/` and `roles.shipped`: the roles, yours to change, and the
  ///   install's record of what each was shipped as, so a role restored
  ///   stays yours or the bundle's as it was.
  /// - `teams/`: your team templates (S101).
  /// - `team.yaml` and `after-land/`: the team's workflow, and the scripts
  ///   it runs after a land.
  /// - `settings.yaml`: the server's overrides (ThisMachine).
  /// - `star.json`: your answer to Ruddr's ask for a star (StarAsks), which
  ///   isn't asked twice.
  /// - `config/`: the server's config, as the build it ran installed it.
  /// - `logins/`: the login files of your subscriptions besides Main (S802;
  ///   LoginFolders), as the database holds the tokens of those that are one:
  ///   each folder and file with its own rights, yours alone.
  ///
  /// The rest of the data folder stays out: what git or a build brings
  /// back, the server's caches of what the transcripts tell, and what's
  /// written as the server or an install runs. `reviews/` holds a review's
  /// copies of git's objects, and its checks' logs until it closes (S970);
  /// `github-pictures/` those of the words said there, read from GitHub again
  /// (S1037); `bundle/`, `hooks/` and `migrations/` are
  /// the build's; `maps/`, `work/`, `words/` (S836) and `addresses/` (S1027)
  /// are read again from the transcripts; `call-times/` keeps a day of call times, and
  /// `frame-times/` a week of the devices' frames (S965); `port` is
  /// written at each start; `marks.key` is made anew where a backup or an
  /// update's copy is put back, so that no mark a device holds says anything
  /// of older data (S819; MarkMaker.keyAt); the database's `-wal` and `-shm`
  /// are in its copy; `ruddr.db.before-*` are copies from before a migration,
  /// an update's (WayBack) or by hand; and the scripts, `install.sh`,
  /// `uninstall.sh` and `restore.sh`, are the install's.
  static const entries = [
    'decisions',
    'pages',
    'units',
    'state',
    'images',
    'threads',
    'artifacts',
    'links',
    'roles',
    'roles.shipped',
    'teams',
    'team.yaml',
    'after-land',
    'settings.yaml',
    'star.json',
    'config',
    'logins',
  ];

  /// How many backups the folder keeps: the newest and the one before, in
  /// case a backup is cut off mid-write (backup/p1, n1).
  static const keeps = 2;

  /// The folder a backup is made in, in the data folder: an install's
  /// `*.new` folders, which uninstall.sh clears too.
  static const stageName = 'backup.new';

  /// How many times a file is copied, at most, when it changes each time
  /// as it's copied, before its backup fails.
  static const copies = 3;

  /// A backup's name: `ruddr-2026-11-23T210000Z.tar.gz`, its UTC time.
  static final _name = RegExp(
    r'^ruddr-(\d{4})-(\d{2})-(\d{2})T(\d{2})(\d{2})(\d{2})Z\.tar\.gz$',
  );

  /// A backup's copy cut off on its way into the folder.
  static final _part = RegExp(r'^\.ruddr-[0-9T:-]+Z\.tar\.gz\.part$');

  /// The name of the backup taken at [at].
  static String nameAt(DateTime at) {
    final utc = at.toUtc();
    String two(int value) => '$value'.padLeft(2, '0');
    return 'ruddr-${utc.year}-${two(utc.month)}-${two(utc.day)}'
        'T${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z.tar.gz';
  }

  /// The time of the backup named [name]; null for any other file.
  static DateTime? timeOf(String name) {
    final match = _name.firstMatch(name);
    if (match == null) return null;
    final [year, month, day, hour, minute, second] = [
      for (var group = 1; group <= 6; group++) int.parse(match[group]!),
    ];
    return DateTime.utc(year, month, day, hour, minute, second);
  }

  Timer? _timer;
  DateTime? _nextAt;
  Future<String?>? _taking;

  /// The program the backup under way runs, tar or dd; null between two.
  Process? _running;

  /// Where the backup under way puts its files together ([stageFiles]); null
  /// between two.
  ReadsAside? _staging;

  /// What each backup that stands keeps once, by its name, read from it once
  /// after a start; null for one whose list can't be read: until it's gone,
  /// nothing in `kept/` goes, as it may need it.
  final _lists = <String, KeptList?>{};

  /// Done as the backups stop ([close]).
  final _stop = Completer<void>();
  bool get _closed => _stop.isCompleted;

  /// How long a stop waits, at most, for what it cut to be gone: tar or dd
  /// to end, and its copy in the folder to go. A disk may hold them longer:
  /// what they leave then, the next backup clears.
  static const _within = Duration(seconds: 1);

  /// When the next backup is due, once [start] has found it.
  DateTime? get nextAt => _nextAt;

  /// Starts the backups: the first due [every] after the newest the folder
  /// holds, or now when it holds none, and a [settle] after now at the
  /// soonest. Once it's scheduled, it says where they go.
  Future<void> start() async {
    if (_closed || _nextAt != null) return;
    String? into;
    try {
      into = await _into;
    } on Object catch (error) {
      _log(
        'every hour, but where they go wasn\'t found yet: ${_why(error)}; '
        'each backup looks again',
      );
    }
    final newest = into == null ? null : (await _backupsIn(into)).firstOrNull;
    final now = _now();
    final due = newest == null ? now : timeOf(newest)!.add(every);
    final soonest = now.add(settle);
    _schedule(due.isAfter(soonest) ? due : soonest);
    if (into != null) _log('every hour into $into');
  }

  void _schedule(DateTime at) {
    if (_closed) return;
    _nextAt = at;
    _timer?.cancel();
    _timer = serverTimer(at.difference(_now()), () async {
      await take();
      _schedule(_now().add(every));
    });
  }

  /// Takes a backup now, or gives the one under way; its path in [folder]
  /// once it's there, whole and checked, or null when it failed.
  Future<String?> take() =>
      _taking ??= turns.undisturbed(_take).whenComplete(() => _taking = null);

  /// What [step] gives, or [_Stopped] once the backups stop: at once, with
  /// [step] not begun, or with what it was at left to end by itself, as
  /// nothing cuts a call SQLite or the disk is in.
  Future<T> _untilStopped<T>(Future<T> Function() step) {
    _goesOn();
    return Future.any([
      step(),
      _stop.future.then((_) => throw const _Stopped()),
    ]);
  }

  /// Throws [_Stopped] once the backups stop: nothing more starts then.
  void _goesOn() {
    if (_closed) throw const _Stopped();
  }

  Future<String?> _take() async {
    final at = _now().toUtc();
    final name = nameAt(at);
    final stage = Directory('$dataFolder/$stageName');
    final aside = _staging = ReadsAside();
    String? into;
    // What it added to those kept once.
    var wrote = const <String>[];
    try {
      into = await _untilStopped<String>(() => _into);
      await _untilStopped(() => _clear(stage));
      await stage.create(recursive: true);
      final copied = await _untilStopped(
        () => _copyAside(database, '${stage.path}/ruddr.db'),
      );
      if (copied != null) throw BackupFailure(copied);
      final last = await _lastIn(into);
      final done = await _untilStopped(
        () => _stageAside(
          aside,
          dataFolder: dataFolder,
          stage: stage.path,
          backups: into!,
          last: last,
          parts: max(1, Duration.microsecondsPerDay ~/ every.inMicroseconds),
          link: link,
        ),
      );
      wrote = done.wrote;
      final keeps = done.keeps;
      final leavesFiles = keeps.files.isNotEmpty;
      if (leavesFiles) {
        await File(
          '${stage.path}/${KeptList.fileName}',
        ).writeAsString(keeps.toText());
        await File(
          '${stage.path}/ruddr.db',
        ).rename('${stage.path}/${KeptList.databaseName}');
      }
      final held = [
        if (leavesFiles) ...[
          KeptList.databaseName,
          KeptList.fileName,
        ] else
          'ruddr.db',
        for (final entry in entries)
          if (FileSystemEntity.typeSync(
                '${stage.path}/$entry',
                followLinks: false,
              ) !=
              FileSystemEntityType.notFound)
            entry,
      ];
      final archive = File('${stage.path}/$name');
      await _run('archiving', 'tar', [
        '-czf',
        archive.path,
        '-C',
        stage.path,
        ...held,
      ]);
      final listed = await _run('reading it back', 'tar', [
        '-tzf',
        archive.path,
      ]);
      final tops = {
        for (final line in listed.split('\n'))
          if (line.isNotEmpty) line.split('/').first,
      };
      final missing = [
        for (final entry in held)
          if (!tops.contains(entry)) entry,
      ];
      if (missing.isNotEmpty) {
        throw BackupFailure('it read back without ${missing.join(', ')}');
      }
      _goesOn();
      await Directory(into).create(recursive: true);
      await _clearParts(into);
      final placed = await _place(archive, into, name);
      _lists[name] = keeps;
      _sayWrong(into, done);
      await _dropKept(into, aside, stood: await _dropOld(into));
      return placed;
    } on _Stopped {
      return null;
    } on Object catch (error) {
      if (_closed) return null;
      final good = into == null ? null : (await _backupsIn(into)).firstOrNull;
      // It isn't in: what it added goes with it, and leaves the folder the
      // room it had.
      if (into != null && wrote.isNotEmpty && !_lists.containsKey(name)) {
        await _takeBack(aside, into, wrote);
      }
      _log(
        'the backup of ${_shown(at)} failed: ${_why(error)}; '
        '${into == null
            ? 'those taken before stay as they were'
            : good == null
            ? 'there is no good one yet'
            : 'the last good one stays, $into/$good'}',
      );
      return null;
    } finally {
      _staging = null;
      await aside.close();
      // One the stop cut leaves its own for the next to clear.
      if (!_closed) {
        try {
          await _clear(stage);
        } on FileSystemException catch (error) {
          _log(
            'clearing $stageName failed: ${error.osError?.message ?? error}',
          );
        }
      }
    }
  }

  /// [error], a backup's failure, in words.
  static String _why(Object error) => switch (error) {
    BackupFailure(:final message) => message,
    FileSystemException(:final message, :final path, :final osError) =>
      '$message${path == null ? '' : ' ($path)'}'
          '${osError == null ? '' : ': ${osError.message}'}',
    _ => '$error',
  };

  /// [stageFiles] on [aside], which the stop ends where it stands: sent what
  /// it's given alone.
  static Future<StagedFiles> _stageAside(
    ReadsAside aside, {
    required String dataFolder,
    required String stage,
    required String backups,
    required KeptList? last,
    required int parts,
    required LinkFile link,
  }) => aside.run(
    () => stageFiles(
      dataFolder: dataFolder,
      stage: stage,
      backups: backups,
      entries: entries,
      last: last,
      parts: parts,
      copies: copies,
      link: link,
    ),
  );

  /// What the newest backup in [into] keeps once, each one's list there read
  /// first ([_lists]); null with no backup, or for a list that can't be read.
  /// None keeps any where [into] was read and holds no `kept/`: no archive is
  /// read then, as before the first that keeps some.
  Future<KeptList?> _lastIn(String into) async {
    final there = await _listed(into);
    if (there == null) return null;
    for (final name in there.backups) {
      if (_lists.containsKey(name)) continue;
      _lists[name] = there.keeps
          ? await _listIn('$into/$name')
          : KeptList(const []);
    }
    return _lists[there.backups.firstOrNull];
  }

  /// The list of the files the archive [backup] keeps once; null for one that
  /// has none, or can't be read. dd reads it, in the pieces Windows' disk
  /// takes ([KeptOnce.piece]).
  Future<KeptList?> _listIn(String backup) async {
    try {
      return KeptList.parse(
        await _run('reading what it keeps once', 'sh', [
          '-c',
          'dd if="\$1" bs=${KeptOnce.piece} 2> /dev/null | '
              'tar -xzOf - ${KeptList.fileName} 2> /dev/null',
          'sh',
          backup,
        ]),
      );
    } on BackupFailure {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Says which files kept once in [into] a backup read back wrong, as from a
  /// disk with a bad sector.
  void _sayWrong(String into, StagedFiles staged) {
    if (staged.readWrong.isEmpty) return;
    final again = staged.keeps.names.intersection({...staged.readWrong}).length;
    final gone = staged.readWrong.length - again;
    _log(
      '${staged.readWrong.length} of the files in '
      '$into/${KeptOnce.folderName} read back wrong, so check its disk: '
      '$again written again'
      '${gone == 0 ? '' : ', and $gone that only an older backup has'}',
    );
  }

  /// Drops each file kept once in [into] that none of the backups that
  /// [stood] there names, the one that just went among them, which a restore
  /// may be reading. Nothing goes while the folder couldn't be read, now or as
  /// their lists were ([_lastIn]), or one of the lists can't be: a file that
  /// one of them alone needs would go unsaid.
  Future<void> _dropKept(
    String into,
    ReadsAside aside, {
    required List<String>? stood,
  }) async {
    try {
      if (stood != null && stood.every((name) => _lists[name] != null)) {
        await _keepAside(aside, into, {
          for (final list in _lists.values) ...?list?.names,
        });
      }
    } on FileSystemException catch (error) {
      _log(
        'clearing $into/${KeptOnce.folderName} failed: '
        '${error.osError?.message ?? error.message}',
      );
    }
    final standing = (await _listed(into))?.backups;
    if (standing == null) return;
    _lists.removeWhere((name, _) => !standing.contains(name));
  }

  static Future<void> _keepAside(
    ReadsAside aside,
    String into,
    Set<String> named,
  ) => aside.run(() => KeptOnce(into).keepOnly(named));

  static Future<void> _takeBack(
    ReadsAside aside,
    String into,
    List<String> wrote,
  ) => aside
      .run(() => KeptOnce(into).drop(wrote))
      // No backup names them: the next that's taken drops them.
      .onError<Object>((_, _) {});

  /// Runs [program], tar or dd, with [arguments], for [doing], and gives
  /// what it printed: at the lowest CPU priority, as the disk's walks run
  /// (Du), so a backup gives way to everything else, and stopped as the
  /// backups stop ([close]), or once it took [within]. Any exit but 0 fails
  /// it: GNU tar's 1, a file
  /// that changed or shrank as it was read, means an archive with a file
  /// that isn't whole.
  Future<String> _run(
    String doing,
    String program,
    List<String> arguments,
  ) async {
    _goesOn();
    final Process process;
    try {
      process = await Process.start('nice', [
        '-n',
        '19',
        program,
        ...arguments,
      ]);
    } on ProcessException catch (error) {
      throw BackupFailure(
        '$doing failed: $program didn\'t run: ${error.message}',
      );
    }
    _running = process;
    // The stop came as it started.
    if (_closed) process.kill(ProcessSignal.sigkill);
    try {
      final ProcessResult ran;
      try {
        ran = await ranWithin(
          process,
          within,
          executable: program,
          arguments: arguments,
        );
      } on TookTooLong catch (error) {
        throw BackupFailure('$doing failed: $program: ${error.message}');
      }
      final code = ran.exitCode;
      _goesOn();
      final said = '${ran.stderr}'.trim().split('\n');
      if (code == 0) return '${ran.stdout}';
      throw BackupFailure(
        '$doing failed: $program ended with $code',
        // Its own last line: dd counts what it copied after it.
        said: said.lastWhere(
          (line) => line.startsWith('$program: '),
          orElse: () => said.last,
        ),
      );
    } finally {
      _running = null;
    }
  }

  /// Puts [archive] in [into] as [name], whole: moved there, or on another
  /// disk copied in beside it and renamed once it's all there, its copy
  /// dropped where that fails, or the stop cut it. Gives its path.
  Future<String> _place(File archive, String into, String name) async {
    final target = '$into/$name';
    _goesOn();
    try {
      await archive.rename(target);
      return target;
    } on FileSystemException {
      // On another disk, as Windows' is to WSL's.
    }
    final part = File('$into/.$name.part');
    try {
      // dd, which the stop ends as it copies: a copy of the server's own
      // goes on until it's whole.
      await _run('its copy', 'dd', [
        'if=${archive.path}',
        'of=${part.path}',
        'bs=${KeptOnce.piece}',
      ]);
      final size = await archive.length();
      final copied = await part.length();
      if (copied != size) {
        throw BackupFailure(
          'writing it into $into failed: its copy holds $copied bytes of '
          'its $size',
        );
      }
      _goesOn();
      await part.rename(target);
      return target;
    } on Object catch (error) {
      await _dropPart(part);
      final why = switch (error) {
        FileSystemException(:final osError, :final message) =>
          osError?.message ?? message,
        // What dd says ends with the system's words for it.
        BackupFailure(:final said?) => said.split(': ').last,
        _ => null,
      };
      if (why == null) rethrow;
      throw BackupFailure('writing it into $into failed: $why');
    }
  }

  static Future<void> _dropPart(File part) async {
    try {
      if (await part.exists()) await part.delete();
    } on FileSystemException {
      // The next backup clears it ([_clearParts]).
    }
  }

  /// Drops each backup in [into] past the newest [keeps]. Gives those that
  /// stood there before, or null where the folder can't be read.
  Future<List<String>?> _dropOld(String into) async {
    final stood = (await _listed(into))?.backups;
    for (final old in stood?.skip(keeps) ?? const <String>[]) {
      await File('$into/$old').delete();
    }
    return stood;
  }

  /// The backups in [into], by name, the newest first; none for a folder
  /// that isn't there, or can't be read.
  static Future<List<String>> _backupsIn(String into) async =>
      (await _listed(into))?.backups ?? const [];

  /// [_backupsIn], with whether [into] keeps files once beside them; null for a
  /// folder that can't be read: what stands there isn't known.
  static Future<({List<String> backups, bool keeps})?> _listed(
    String into,
  ) async {
    final folder = Directory(into);
    final backups = <String>[];
    var keeps = false;
    try {
      if (await folder.exists()) {
        await for (final entity in folder.list(followLinks: false)) {
          final name = _base(entity.path);
          if (name == KeptOnce.folderName) keeps = true;
          if (entity is File && timeOf(name) != null) backups.add(name);
        }
      }
      return (backups: backups..sort((a, b) => b.compareTo(a)), keeps: keeps);
    } on FileSystemException {
      return null;
    }
  }

  /// Removes the copies into [into] that a backup cut off left.
  static Future<void> _clearParts(String into) async {
    await for (final entity in Directory(into).list(followLinks: false)) {
      if (entity is File && _part.hasMatch(_base(entity.path))) {
        await entity.delete();
      }
    }
  }

  /// [copyDatabase] on an isolate of its own, which takes the two paths
  /// alone.
  static Future<String?> _copyAside(String source, String target) =>
      Isolate.run(() => copyDatabase(source, target));

  static Future<void> _clear(Directory stage) async {
    if (await stage.exists()) await stage.delete(recursive: true);
  }

  static String _base(String path) => path.substring(path.lastIndexOf('/') + 1);

  static String _shown(DateTime at) {
    final iso = at.toUtc().toIso8601String();
    return '${iso.substring(0, 10)} ${iso.substring(11, 16)} UTC';
  }

  /// Stops the backups: the next one won't come, and one under way ends
  /// where it stands (L613), the program it runs stopped, what it was
  /// copying into the folder dropped, and nothing of it started after. It
  /// never waits for the disk, but [_within] at most. The next backup clears
  /// what it staged, and the next start takes it, as one that's due.
  Future<void> close() async {
    if (_closed) return;
    _stop.complete();
    _timer?.cancel();
    _running?.kill(ProcessSignal.sigkill);
    unawaited(_staging?.close());
    await _taking?.timeout(_within, onTimeout: () => null);
  }
}

/// Copies the database [source] into [target] through SQLite's online
/// backup, in one step, so the copy is one moment of it, and checks the
/// copy with `PRAGMA integrity_check`. Gives why it failed, or null. Run on
/// an isolate of its own, as SQLite's calls block.
Future<String?> copyDatabase(String source, String target) async {
  try {
    final from = sqlite3.open(source, mode: OpenMode.readOnly);
    try {
      from.execute('PRAGMA busy_timeout = 5000');
      final to = sqlite3.open(target);
      try {
        await from.backup(to, nPage: -1).drain<void>();
        // One file, with no log of its own beside it.
        to.execute('PRAGMA journal_mode = DELETE');
      } finally {
        to.close();
      }
    } finally {
      from.close();
    }
  } on Object catch (error) {
    return 'copying the database failed: $error';
  }
  try {
    final copy = sqlite3.open(target, mode: OpenMode.readOnly);
    try {
      final said = [
        for (final row in copy.select('PRAGMA integrity_check'))
          '${row.values.first}',
      ];
      if (said.length == 1 && said.single == 'ok') return null;
      return 'the database\'s copy fails SQLite\'s integrity check: '
          '${said.first}';
    } finally {
      copy.close();
    }
  } on Object catch (error) {
    return 'the database\'s copy fails SQLite\'s integrity check: $error';
  }
}

/// The stop of the backups, which cut the one under way ([Backups.close]).
final class _Stopped implements Exception {
  const _Stopped();
}

/// Where the backups go (S176; backup/p1 A): `ruddr/backups` in Windows'
/// local app data, beside the app's own settings there (window.json,
/// rail.json), outside WSL's disk, when the server runs on WSL; with no
/// Windows beside it, as on a Mac or a plain Linux, `backups` in the data
/// folder. [windowsLocalAppData] finds Windows' folder, as WSL reaches it
/// (WslDistro.localAppData), or none.
///
/// Throws, on WSL, when Windows' folder isn't found: backups never go on
/// the disk they're there to outlive.
Future<String> backupFolder({
  required String dataFolder,
  required bool onWsl,
  required Future<String?> Function() windowsLocalAppData,
}) async {
  if (!onWsl) return '$dataFolder/backups';
  final local = await windowsLocalAppData();
  if (local == null) {
    throw BackupFailure(
      'Windows\' local app data wasn\'t found, and backups never go on '
      'WSL\'s disk',
    );
  }
  return '$local/ruddr/backups';
}
