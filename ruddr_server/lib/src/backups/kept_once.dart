import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show min;
import 'dart:typed_data';

import '../file_bytes.dart';
import '../machine/libc.dart';

/// The files the backups keep once, in [folderName] beside them (S841): each
/// file of [least] bytes or more, by what it holds, so that one that never
/// changes once it's written, as a page's version, a unit's patch or a
/// picture, is written there once, however many hours it stands. Each backup
/// names those it needs in its own list ([KeptList]), and holds the rest of
/// the data folder itself: a smaller file takes less there, where many go as
/// one, than by itself on Windows' disk, which WSL reaches a file at a time.
///
/// A file there is named by what it holds, its size and its sum as the pages'
/// versions tell theirs apart ([FileBytes]), its bytes packed in it. It comes
/// in under that name whole, read back and found right, and is never written
/// again: the next that holds the same bytes, compared with it, is that one,
/// and another of its size and sum has a number after them. It goes once no
/// backup names it ([keepOnly]).
///
/// Everything here holds the isolate it runs on: a backup's and a restore's
/// own.
final class KeptOnce {
  KeptOnce(this.backups);

  /// The backups' folder. What it keeps once goes with them wherever they're
  /// copied: nothing in either names a place outside it.
  final String backups;

  static const folderName = 'kept';

  /// How many bytes a file has, at least, to be kept once.
  static const least = 16 * 1024;

  /// The most bytes read or written there at once. WSL reaches Windows' disk
  /// over 9p, which takes one stretch of memory for each: Linux keeps trying
  /// for one of up to 32 KB, the message's header in it, and gives up on a
  /// larger one when none is free, with "Cannot allocate memory" (S817).
  static const piece = 28 * 1024;

  static final _name = RegExp(r'^([0-9a-f]+-[0-9a-f]{16}(?:-\d+)?)\.gz$');
  static final _partName = RegExp(r'^\..+\.gz\.part$');

  String get folder => '$backups/$folderName';

  String _at(String name) => '$folder/$name.gz';

  /// What [bytes] are named by: their size, then their sum, in hex.
  static String _nameOf(Uint8List bytes) {
    final sum = FileBytes.sumIn(bytes);
    String half(int value) => value.toRadixString(16).padLeft(8, '0');
    return '${bytes.length.toRadixString(16)}-'
        '${half(sum >>> 32)}${half(sum & 0xffffffff)}';
  }

  /// The names of the files kept, once the copies one cut off left are
  /// cleared.
  Set<String> names() {
    if (!Directory(folder).existsSync()) return {};
    final names = <String>{};
    for (final entity in Directory(folder).listSync(followLinks: false)) {
      final name = entity.path.substring(folder.length + 1);
      if (_partName.hasMatch(name)) {
        entity.deleteSync();
      } else if (_name.firstMatch(name) case final match?) {
        names.add(match[1]!);
      }
    }
    return names;
  }

  /// Keeps [bytes], unless a file [there], of those kept, holds them: gives
  /// its name, and whether it was written. One of that name that isn't whole
  /// is written again in its place, and [readWrong] says so.
  ///
  /// Throws [FileSystemException] when the disk refuses it, as with no room
  /// left, or gives back something else; nothing of it stays then.
  ({String name, bool wrote, bool readWrong}) keep(
    Uint8List bytes,
    Set<String> there,
  ) {
    final own = _nameOf(bytes);
    for (var n = 1; ; n++) {
      final name = n == 1 ? own : '$own-$n';
      final stood = there.contains(name);
      if (stood) {
        final held = read(name);
        if (held != null && FileBytes.areSame(held, bytes)) {
          return (name: name, wrote: false, readWrong: false);
        }
        if (held != null) continue;
      }
      _write(name, bytes);
      return (name: name, wrote: true, readWrong: stood);
    }
  }

  void _write(String name, Uint8List bytes) {
    Directory(folder).createSync(recursive: true);
    final part = File('$folder/.$name.gz.part');
    try {
      final packed = gzip.encode(bytes);
      final out = part.openSync(mode: FileMode.writeOnly);
      try {
        for (var at = 0; at < packed.length; at += piece) {
          out.writeFromSync(packed, at, min(at + piece, packed.length));
        }
      } finally {
        out.closeSync();
      }
      if (!FileBytes.areSame(_read(part), bytes)) {
        throw FileSystemException('it read back wrong', part.path);
      }
      part.renameSync(_at(name));
    } on Object {
      try {
        if (part.existsSync()) part.deleteSync();
      } on FileSystemException {
        // The next backup clears it ([names]).
      }
      rethrow;
    }
  }

  /// What the file kept as [name] holds; null when it isn't there, or no
  /// longer holds what it's named by.
  Uint8List? read(String name) {
    try {
      final bytes = _read(File(_at(name)));
      return isNamed(name, bytes) ? bytes : null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Whether [bytes] are what the name [name] says.
  static bool isNamed(String name, Uint8List bytes) {
    final own = _nameOf(bytes);
    return name == own || name.startsWith('$own-');
  }

  static Uint8List _read(File file) {
    final packed = BytesBuilder(copy: false);
    final from = file.openSync();
    try {
      while (true) {
        final read = from.readSync(piece);
        if (read.isEmpty) break;
        packed.add(read);
      }
    } finally {
      from.closeSync();
    }
    final bytes = gzip.decode(packed.takeBytes());
    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }

  /// Drops each file kept that isn't among [named].
  void keepOnly(Set<String> named) => drop(names().difference(named));

  void drop(Iterable<String> names) {
    for (final name in names) {
      File(_at(name)).deleteSync();
    }
  }
}

/// A file of the data folder that a backup keeps once ([KeptOnce]).
final class KeptFile {
  const KeptFile({
    required this.path,
    required this.name,
    required this.size,
    required this.modified,
    required this.changed,
    required this.mode,
    this.sameAs,
  });

  /// Its path in the data folder.
  final String path;

  /// The name it's kept by.
  final String name;

  final int size;
  final DateTime modified;

  /// When the disk last changed anything of it, which no program sets, as an
  /// editor may [modified]. Null for one changed as it was read, within the
  /// second these times tell: it may have changed again since.
  final DateTime? changed;

  /// Its rights, as `chmod` takes them.
  final int mode;

  /// The path of the file this is one more name of, on the data folder's
  /// disk, as the pages' versions have theirs (S788); null for the first.
  final String? sameAs;

  /// Whether it stands as [stat] tells it now, so its bytes are the ones it
  /// was kept with.
  bool isStill(FileStat stat) {
    final changed = this.changed;
    return stat.size == size &&
        _areOne(stat.modified, modified) &&
        changed != null &&
        _areOne(stat.changed, changed);
  }

  /// Whether [one] and [other] are one time as a backup's list tells it, in
  /// milliseconds ([toJson]), which a [FileStat] tells more finely.
  static bool _areOne(DateTime one, DateTime other) =>
      one.millisecondsSinceEpoch == other.millisecondsSinceEpoch;

  Map<String, Object?> toJson() => {
    'path': path,
    'name': name,
    'size': size,
    'modified': modified.millisecondsSinceEpoch,
    'changed': ?changed?.millisecondsSinceEpoch,
    'mode': mode.toRadixString(8),
    'sameAs': ?sameAs,
  };

  static KeptFile fromJson(Map<String, Object?> json) => KeptFile(
    path: json['path']! as String,
    name: json['name']! as String,
    size: json['size']! as int,
    modified: DateTime.fromMillisecondsSinceEpoch(json['modified']! as int),
    changed: switch (json['changed']) {
      final int at => DateTime.fromMillisecondsSinceEpoch(at),
      _ => null,
    },
    mode: int.parse(json['mode']! as String, radix: 8),
    sameAs: json['sameAs'] as String?,
  );
}

/// The files one backup keeps once, as its archive names them in [fileName]:
/// a line of JSON for how far their reading back came, then one for each.
final class KeptList {
  KeptList(this.files, {this.readTo});

  /// Its name at the top of an archive.
  static const fileName = '.kept';

  /// The database's name in an archive with a list, which restore.sh gives
  /// its own back: one from before S841, which would put the archive in place
  /// without what it leaves in `kept/` and say it worked, finds no `ruddr.db`
  /// there, and changes nothing.
  static const databaseName = 'ruddr.needs-kept.db';

  final List<KeptFile> files;

  /// The name of the last file the backups read back, of those that stood
  /// already: the next backup goes on after it ([nextToRead]).
  final String? readTo;

  late final Set<String> names = {for (final file in files) file.name};

  late final Map<String, KeptFile> byPath = {
    for (final file in files) file.path: file,
  };

  /// Which of its files that are [there] a backup reads back, one of [parts]
  /// parts of them, in the order of their names and round again: so each is
  /// read once in that many backups, a day of them.
  List<String> nextToRead(Set<String> there, {required int parts}) {
    final all = [...names.intersection(there)]..sort();
    if (all.isEmpty) return const [];
    final after = all.indexWhere((name) => name.compareTo(readTo ?? '') > 0);
    final from = after < 0 ? 0 : after;
    return [
      for (var n = 0; n < (all.length / parts).ceil(); n++)
        all[(from + n) % all.length],
    ];
  }

  String toText() => [
    jsonEncode({'readTo': readTo}),
    for (final file in files) jsonEncode(file.toJson()),
    '',
  ].join('\n');

  /// The list [text] holds.
  ///
  /// Throws [FormatException] for what is none.
  static KeptList parse(String text) {
    try {
      final [first, ...rest] = [
        for (final line in const LineSplitter().convert(text))
          if (line.isNotEmpty) jsonDecode(line) as Map<String, Object?>,
      ];
      return KeptList(
        [for (final json in rest) KeptFile.fromJson(json)],
        readTo: first['readTo'] as String?,
      );
    } on Object catch (error) {
      throw FormatException('no list of the files a backup keeps: $error');
    }
  }
}

/// The argument that runs the server's binary for restore.sh (S841):
/// `bundle/bin/main --put-kept <unpacked> <backups folder>`, which puts the
/// files a backup keeps once where it had them ([putKeptBack]), and prints
/// why it couldn't, ending with 1 then. restore.sh looks for it in the binary
/// first, as one from before it takes no such argument, and would serve.
const putKeptArgument = '--put-kept';

/// Puts each file that the backup unpacked in [unpacked] keeps once, in the
/// folder of the [backups] it's from, at its path there: whole, with its
/// time and its rights, and one file again where it was one under several
/// names. Each is found to hold what it's named by, and read back once it's
/// written. Gives why it couldn't, or null once all of them are in.
Future<String?> putKeptBack({
  required String unpacked,
  required String backups,
  LinkFile link = hardLink,
}) async {
  final KeptList list;
  try {
    list = KeptList.parse(
      File('$unpacked/${KeptList.fileName}').readAsStringSync(),
    );
  } on FormatException {
    return 'its list of the files kept beside it can\'t be read';
  }
  if (!Directory('$backups/${KeptOnce.folderName}').existsSync()) {
    return 'it needs the folder ${KeptOnce.folderName} that was beside it, '
        'so put both in one folder, then run it again';
  }
  final own = [
    for (final file in list.files)
      if (file.sameAs == null) file,
  ];
  // Most of a read from Windows' disk is a wait, so several go at once.
  const atOnce = 4;
  final whys = await Future.wait([
    for (var part = 0; part < atOnce; part++)
      _putAside(unpacked, backups, [
        for (var n = part; n < own.length; n += atOnce) own[n],
      ]),
  ]);
  if (whys.nonNulls.firstOrNull case final why?) return why;
  for (final file in list.files) {
    final first = file.sameAs;
    if (first == null) continue;
    final to = '$unpacked/${file.path}';
    File(to).parent.createSync(recursive: true);
    try {
      link('$unpacked/$first', to);
    } on FileSystemException {
      // A disk that takes no links: a file of its own.
      File('$unpacked/$first').copySync(to);
      File(to).setLastModifiedSync(file.modified);
    }
  }
  return null;
}

/// [_put] on an isolate, sent what it's given alone.
Future<String?> _putAside(
  String unpacked,
  String backups,
  List<KeptFile> files,
) => Isolate.run(() => _put(unpacked, backups, files));

String? _put(String unpacked, String backups, List<KeptFile> files) {
  final kept = KeptOnce(backups);
  for (final file in files) {
    final bytes = kept.read(file.name);
    if (bytes == null) {
      return '${file.path}, kept beside it in ${KeptOnce.folderName}, is '
          'gone or damaged, so run it again with another backup';
    }
    final to = File('$unpacked/${file.path}');
    try {
      to.parent.createSync(recursive: true);
      to.createSync();
      chmod(to.path, file.mode | 0x180);
      to
        ..writeAsBytesSync(bytes)
        ..setLastModifiedSync(file.modified);
      if (!FileBytes.areSame(to.readAsBytesSync(), bytes)) {
        return '${file.path} read back wrong once it was written, so check '
            'your disk, then run it again';
      }
      if (file.mode & 0x180 != 0x180) chmod(to.path, file.mode);
    } on FileSystemException catch (error) {
      return 'writing ${file.path} failed: '
          '${error.osError?.message ?? error.message}';
    }
  }
  return null;
}
