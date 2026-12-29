import 'dart:io';
import 'dart:typed_data';

import '../file_bytes.dart';
import '../machine/libc.dart';
import 'kept_once.dart';

/// A backup's failure, in words.
final class BackupFailure implements Exception {
  BackupFailure(String message, {String said = ''})
    : message = said.isEmpty ? message : '$message, $said',
      said = said.isEmpty ? null : said;

  final String message;

  /// The last line the program that failed said; null for none.
  final String? said;

  @override
  String toString() => message;
}

/// What a backup put together before it's archived ([stageFiles]): the files
/// it [keeps] once, the names of those it [wrote] beside the backups, and of
/// those there that [readWrong], written again where the data
/// folder still has them.
typedef StagedFiles = ({
  KeptList keeps,
  List<String> wrote,
  List<String> readWrong,
});

/// Puts [entries] of [dataFolder] together for a backup into [backups], those
/// the folder has: a file of [KeptOnce.least] bytes or more is kept once
/// there, unless it is already, and every other is copied into [stage], with
/// all their folders and links, each as it is there now.
///
/// What [last], the newest backup's list, says of a file that stands as it
/// did then is taken as it is, so an hour reads what changed in it alone;
/// one of [parts] parts of the files kept is read back too, and one that no
/// longer holds what it did is written again. A file that changes each time
/// it's read is read [copies] times at most.
///
/// Holds the isolate it runs on until it's done.
///
/// Throws [BackupFailure], and takes what it wrote beside the backups with
/// it: a backup that fails for want of room leaves none less.
StagedFiles stageFiles({
  required String dataFolder,
  required String stage,
  required String backups,
  required List<String> entries,
  required KeptList? last,
  required int parts,
  required int copies,
  required LinkFile link,
}) {
  final staging = _Staging(
    dataFolder: dataFolder,
    stage: stage,
    kept: KeptOnce(backups),
    last: last ?? KeptList(const []),
    copies: copies,
    link: link,
  );
  try {
    return staging.all(entries, parts: parts);
  } on Object {
    staging.takeBack();
    rethrow;
  }
}

final class _Staging {
  _Staging({
    required this.dataFolder,
    required this.stage,
    required this.kept,
    required this.last,
    required this.copies,
    required this.link,
  });

  final String dataFolder;
  final String stage;
  final KeptOnce kept;
  final KeptList last;
  final LinkFile link;

  /// How long after a file changed another change of it has another time on
  /// the disk, which tells them in seconds.
  static const _settles = Duration(seconds: 2);

  /// How many times a file is read, at most, when it changes each time.
  final int copies;

  /// The files kept beside the backups, whole as far as it's known, and those
  /// found wrong, whichever read found them: the hour's part of them, or one
  /// that a file of the data folder was compared with.
  final _there = <String>{};
  final _readWrong = <String>[];

  /// Those it added there: one it wrote again in its place is named by the
  /// backups that stand, and is never taken back.
  final _wrote = <String>[];
  final _files = <KeptFile>[];

  /// The files copied so far, each with its copy, and those kept, by what a
  /// file tells under each of its names, its size and its time (S788).
  final _copied = FilesOnce<String>();
  final _keptAs = FilesOnce<KeptFile>();

  StagedFiles all(List<String> entries, {required int parts}) {
    _there.addAll(kept.names());
    final read = last.nextToRead(_there, parts: parts);
    _readWrong.addAll(read.where((name) => kept.read(name) == null));
    _there.removeAll(_readWrong);
    for (final entry in entries) {
      _entry(entry);
    }
    return (
      keeps: KeptList(_files, readTo: read.lastOrNull ?? last.readTo),
      wrote: _wrote,
      readWrong: _readWrong,
    );
  }

  void takeBack() {
    try {
      kept.drop(_wrote);
    } on FileSystemException {
      // No backup names them: the next that's taken drops them.
    }
  }

  void _entry(String entry) {
    final from = '$dataFolder/$entry';
    final root = switch (FileSystemEntity.typeSync(from, followLinks: false)) {
      FileSystemEntityType.directory => Directory(from),
      FileSystemEntityType.link => Link(from),
      FileSystemEntityType.notFound => null,
      _ => File(from),
    };
    if (root == null) return;
    _copy(root, entry);
    if (root is! Directory) return;
    for (final entity in root.listSync(recursive: true, followLinks: false)) {
      _copy(entity, '$entry${entity.path.substring(from.length)}');
    }
  }

  /// Copies [entity], the data folder's at [path], as it is there: one that
  /// went meanwhile is left out, as it's no longer the folder's.
  void _copy(FileSystemEntity entity, String path) {
    final to = '$stage/$path';
    switch (entity) {
      case Directory():
        Directory(to).createSync(recursive: true);
        // Its own rights, as a login's folder is yours alone (S802).
        final mode = entity.statSync().mode & 0x1ff;
        // Gone meanwhile, it has none.
        if (mode != 0) chmod(to, mode | 0x1c0);
      case Link():
        try {
          Link(to).createSync(entity.targetSync());
        } on PathNotFoundException {
          // Gone meanwhile.
        }
      case File():
        final stat = entity.statSync();
        // A socket or a pipe a login's program left holds nothing to keep.
        if (stat.type != FileSystemEntityType.file) return;
        if (stat.size >= KeptOnce.least) {
          _keep(entity, path, stat);
        } else {
          _copyFile(entity, path, stat);
        }
    }
  }

  /// What [read] makes of the file [from] while it stands as it stood
  /// before: again when its size or its time moved meanwhile, as when a store
  /// of the server rewrote it, which a read can catch half written, or when
  /// it was replaced; [copies] times at most, then the backup fails, saying it
  /// by [path]. Null for one that went meanwhile.
  (FileStat, T)? _whole<T>(
    File from,
    String path,
    FileStat stat,
    T Function() read,
  ) {
    var before = stat;
    for (var n = 1; ; n++) {
      if (before.type == FileSystemEntityType.notFound) return null;
      try {
        final made = read();
        final after = from.statSync();
        if (after.size == before.size && after.modified == before.modified) {
          return (before, made);
        }
      } on PathNotFoundException {
        // It went as it was read: the next look leaves it out.
      }
      if (n == copies) {
        throw BackupFailure(
          '$path changed each time it was copied, $copies times',
        );
      }
      before = from.statSync();
    }
  }

  /// Copies the file [from] into the stage, its time kept: one more name of a
  /// file copied already goes to its copy, so tar holds its bytes once, and a
  /// restore makes one file of them again (S788).
  void _copyFile(File from, String path, FileStat stat) {
    final to = File('$stage/$path');
    to.parent.createSync(recursive: true);
    if (_copied.of(from.path, (stat.size, stat.modified)) case final copy?) {
      try {
        link(copy, to.path);
        return;
      } on FileSystemException {
        // The disk takes no links, or no more of that one: a copy of its own.
      }
    }
    final copied = _whole(from, path, stat, () => from.copySync(to.path));
    if (copied == null) {
      if (to.existsSync()) to.deleteSync();
      return;
    }
    final (was, _) = copied;
    to.setLastModifiedSync(was.modified);
    _copied.add(from.path, (was.size, was.modified), to.path);
  }

  /// Names the file [from] among those kept once, kept now unless what it
  /// holds is there.
  void _keep(File from, String path, FileStat stat) {
    if (_keptAs.of(from.path, (stat.size, stat.modified)) case final other?) {
      _files.add(
        _file(
          path,
          other.name,
          stat,
          looked: DateTime.now(),
          sameAs: other.path,
        ),
      );
      return;
    }
    var was = stat;
    final looked = DateTime.now();
    final String name;
    if (last.byPath[path] case final before?
        when before.isStill(stat) && _there.contains(before.name)) {
      name = before.name;
    } else {
      final read = _whole(from, path, stat, from.readAsBytesSync);
      if (read == null) return;
      was = read.$1;
      name = _keptNow(read.$2);
    }
    final file = _file(path, name, was, looked: looked);
    _files.add(file);
    _keptAs.add(from.path, (was.size, was.modified), file);
  }

  /// The name [bytes] are kept by, written now unless they're there.
  String _keptNow(Uint8List bytes) {
    try {
      final (:name, :wrote, :readWrong) = kept.keep(bytes, _there);
      if (readWrong) _readWrong.add(name);
      if (wrote && _there.add(name) && !_readWrong.contains(name)) {
        _wrote.add(name);
      }
      return name;
    } on FileSystemException catch (error) {
      throw BackupFailure(
        'writing it into ${kept.backups} failed: '
        '${error.osError?.message ?? error.message}',
      );
    }
  }

  /// The file at [path], kept by [name], as [stat] told it when it was
  /// [looked] at, before it was read.
  static KeptFile _file(
    String path,
    String name,
    FileStat stat, {
    required DateTime looked,
    String? sameAs,
  }) => KeptFile(
    path: path,
    name: name,
    size: stat.size,
    modified: stat.modified,
    changed: looked.difference(stat.changed) < _settles ? null : stat.changed,
    mode: stat.mode & 0x1ff,
    sameAs: sameAs,
  );
}
