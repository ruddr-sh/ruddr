import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../machine/libc.dart';
import '../serial.dart';

/// The files the pages' versions keep, each one's bytes once on disk
/// (S788; SPEC §25). A file whose bytes a version keeps already, of any
/// page of any chat, is kept by the next as one more name of that same file
/// ([hardLink]), so every version has all its files at their own paths, and
/// only the first of them takes room.
///
/// That holds because a version's files are written once, as it's made, and
/// never again: whoever changed one in place would change it in every
/// version that has it. What's written beside them later, as a version's
/// pictures, is a file of its own, renamed into its place. And a page that
/// goes takes its own names alone: a file goes with the last of its names,
/// so nothing counts who has it.
///
/// A file's bytes are found again by its size, by their sum where several
/// are of that size, and then compared, so a file is never taken for
/// another, and nothing of this is kept on disk but the links. The names
/// are read from the disk once ([_files]), and a sum the first time it
/// tells two files apart. On a disk that takes no links, every version has
/// its own copy of each file.
///
/// The disk's work goes on isolates ([_Disk]), so no comparison holds the
/// server's loop.
final class KeptFiles {
  KeptFiles(
    this.folder, {
    this.link = hardLink,
    KeyedSerial<int>? turns,
    void Function(String message)? log,
  }) : _turns = turns ?? KeyedSerial('kept files'),
       _log = log ?? ((_) {});

  /// The pages' folder, `pages/` in the data folder.
  final String folder;

  /// Gives a file one more name: a function of no object's, as it runs on
  /// isolates.
  final LinkFile link;

  final void Function(String message) _log;

  /// The files the versions keep, by their size: read from the disk once,
  /// then each added as it's kept. A name that went since is passed over.
  late final Future<Map<int, List<_Kept>>> _files = _read();

  /// What's kept and what's joined, one at a time for each size: of two
  /// versions made at once with the same new file, the second finds the
  /// first's.
  final KeyedSerial<int> _turns;

  /// Whether the disk takes links, as far as it's known.
  var _takesLinks = true;

  var _closed = false;

  /// The join under way, or done ([join]).
  Future<void>? _joining;

  /// The empty file in [folder] that says the versions from before S788 are
  /// joined.
  static const joinedName = '.joined';

  /// Keeps a version in the folder [version], which isn't there yet: each
  /// of [files] at its path in the version, from the file it's at now; each
  /// of [texts] too, from its text; and `version.json`, holding [json].
  /// They're put in a part folder, then renamed, so a version is whole or
  /// none.
  ///
  /// A file whose bytes are kept already is linked, never copied: read once,
  /// beside what's kept, so what was read is what the version has, whatever
  /// is saved there next. The others are copied, and each copy joined by the
  /// bytes it has, which no save changes any more. One saved between, whose
  /// copy is of another size than its turn, is joined once the version is
  /// there.
  Future<void> keep(
    String version, {
    required Map<String, String> files,
    required Map<String, String> texts,
    required String json,
  }) async {
    final kept = await _files;
    final part = Directory('$version.part');
    if (await part.exists()) await part.delete(recursive: true);
    final named = Map.fromIterables(
      files.keys,
      await Future.wait([
        for (final from in files.values) File(from).length(),
      ]),
    );
    final written = {
      for (final MapEntry(key: path, value: text) in texts.entries)
        path: utf8.encode(text),
    };
    final turns = {
      ...named.values,
      for (final bytes in written.values) bytes.length,
    };
    final late = await _turns.runAll(turns, () async {
      final linked = _told(
        await _linkAside(_linking, part.path, files, named, {
          for (final size in turns) size: kept[size] ?? <_Kept>[],
        }),
      );
      Future<(String, int)> put(
        String path,
        Future<File> Function(File to) how,
      ) async {
        final to = File('${part.path}/$path');
        await to.parent.create(recursive: true);
        return (path, await (await how(to)).length());
      }

      final sizes = {
        for (final (path, size) in await Future.wait([
          for (final MapEntry(key: path, value: from) in files.entries)
            if (!linked.paths.contains(path))
              put(path, (to) => File(from).copy(to.path)),
          for (final MapEntry(key: path, value: bytes) in written.entries)
            put(path, (to) => to.writeAsBytes(bytes, flush: true)),
          put('version.json', (to) => to.writeAsString(json, flush: true)),
        ]))
          path: size,
      }..remove('version.json');
      final done = _told(
        await _keepAside(_linking, version, part.path, sizes, linked.ofSizes),
      );
      kept.addAll(done.ofSizes);
      return done.late;
    });
    for (final MapEntry(key: path, value: size) in late.entries) {
      await _turns.run(size, () async {
        final ofSize = [...?kept[size], _Kept('$version/$path')];
        kept[size] = _told(
          await _joinAside(
            _linking,
            ofSize,
            ofSize.length - 1,
            beside: '$version/.joining',
          ),
        );
      });
    }
  }

  /// Reads the names the versions keep, for the first version made, then
  /// joins, once, the files that those from before S788 keep more than
  /// once: each name of one whose bytes another has becomes that one's,
  /// linked beside it and renamed over it, so a file is at its path all the
  /// while. In the background: a stop leaves the rest to the next start.
  /// Once it's done, [joinedName] says so, and no start looks again.
  Future<void> join() => _joining ??= _join();

  Future<void> _join() async {
    final kept = await _files;
    final joined = File('$folder/$joinedName');
    if (kept.isEmpty || await joined.exists()) return;
    var count = 0;
    var bytes = 0;
    try {
      for (final size in kept.keys.toList()) {
        // Those before [at] differ from each other. What's kept meanwhile
        // comes at the end.
        for (var at = 1; at < kept[size]!.length;) {
          if (_closed || !_takesLinks) return;
          final joined = await _turns.run(size, () async {
            // Counted in its turn: a version may be kept before it.
            final before = kept[size]!.length;
            final files = _told(
              await _joinAside(
                _linking,
                kept[size]!,
                at,
                beside: '$folder/.joining',
              ),
            );
            kept[size] = files;
            return files.length < before;
          });
          if (joined) {
            count++;
            bytes += size;
          } else {
            at++;
          }
        }
      }
      if (_closed) return;
      await joined.create();
    } on FileSystemException catch (error) {
      _log('pages: joining their files stopped: $error');
      return;
    }
    if (count > 0) _log('pages: $count copies joined, ${bytes >> 20} MB freed');
  }

  /// What links a file, while the disk takes links.
  LinkFile? get _linking => _takesLinks ? link : null;

  /// The files [done] tells, once what it tells of the disk's links is
  /// taken: one that takes none isn't asked again.
  T _told<T>(({T files, String? refused}) done) {
    if (done.refused case final why? when _takesLinks) {
      _takesLinks = false;
      _log('pages: each version keeps its own files: $why');
    }
    return done.files;
  }

  Future<Map<int, List<_Kept>>> _read() async {
    try {
      return await _readAside(folder);
    } on FileSystemException catch (error) {
      _log('pages: the files they keep can\'t be read: $error');
      return {};
    }
  }

  // Each of these sends its isolate what it's given alone, and gives back
  // what the isolate made of it.

  static Future<Map<int, List<_Kept>>> _readAside(String folder) =>
      Isolate.run(() => _filesIn(folder));

  static Future<({_Linked files, String? refused})> _linkAside(
    LinkFile? link,
    String part,
    Map<String, String> files,
    Map<String, int> sizes,
    Map<int, List<_Kept>> ofSizes,
  ) => Isolate.run(() {
    final disk = _Disk(link);
    final paths = disk.linkAll(part, files, sizes, ofSizes);
    return (files: (paths: paths, ofSizes: ofSizes), refused: disk.refused);
  });

  static Future<({_Placed files, String? refused})> _keepAside(
    LinkFile? link,
    String version,
    String part,
    Map<String, int> sizes,
    Map<int, List<_Kept>> ofSizes,
  ) => Isolate.run(() {
    final disk = _Disk(link);
    final late = disk.keep(version, part, sizes, ofSizes);
    return (files: (late: late, ofSizes: ofSizes), refused: disk.refused);
  });

  static Future<({List<_Kept> files, String? refused})> _joinAside(
    LinkFile? link,
    List<_Kept> ofSize,
    int at, {
    required String beside,
  }) => Isolate.run(() {
    final disk = _Disk(link)..join(ofSize, at, beside: beside);
    return (files: ofSize, refused: disk.refused);
  });

  /// Stops the join where it stands: the next start goes on with it.
  Future<void> close() async {
    _closed = true;
    await _joining;
  }
}

/// A file on disk that versions keep.
final class _Kept {
  _Kept(String name) : names = [name];

  /// Its paths, one for each version that keeps it.
  final List<String> names;

  /// The sum of its bytes, once it was read ([_Disk._sumOf]).
  int? sum;
}

/// The paths of a version's files that were linked, and the files of their
/// sizes since ([_Disk.linkAll]).
typedef _Linked = ({Set<String> paths, Map<int, List<_Kept>> ofSizes});

/// The files of a version's sizes since it's there, and the size of each of
/// its files that's of none of them, by its path ([_Disk.keep]).
typedef _Placed = ({Map<String, int> late, Map<int, List<_Kept>> ofSizes});

/// A version's file, by its path from the pages' folder.
final _ofVersion = RegExp(r'^/[^/]+/[^/]+/v[1-9][0-9]*/files/');

/// The files the versions in [folder] keep, by their size, each with all
/// its names: those of one file tell the same times too, so only they are
/// asked whether they're one.
Map<int, List<_Kept>> _filesIn(String folder) {
  final files = <int, List<_Kept>>{};
  final alike = <(int, DateTime, DateTime), List<_Kept>>{};
  final pages = Directory(folder);
  if (!pages.existsSync()) return files;
  // By path, so a join that was stopped goes on to the same files.
  final entities = pages.listSync(recursive: true, followLinks: false)
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final entity in entities) {
    final name = entity.path;
    if (entity is! File) continue;
    if (!_ofVersion.hasMatch(name.substring(folder.length))) continue;
    final FileStat(:type, :size, :modified, :changed) = entity.statSync();
    if (type == FileSystemEntityType.notFound) continue;
    final ofTimes = alike[(size, modified, changed)] ??= [];
    final known = ofTimes.where(
      (file) => FileSystemEntity.identicalSync(file.names.first, name),
    );
    if (known.firstOrNull case final file?) {
      file.names.add(name);
    } else {
      final file = _Kept(name);
      ofTimes.add(file);
      (files[size] ??= []).add(file);
    }
  }
  return files;
}

/// What [KeptFiles] does on the disk, on an isolate of its own, whose calls
/// wait for it.
final class _Disk {
  _Disk(this._link);

  /// Gives a file one more name; null once the disk takes none.
  LinkFile? _link;

  /// Why the disk takes no links, once it said so.
  String? refused;

  /// How much of a file is read at a time.
  static const _chunk = 1 << 16;

  /// What a sum is multiplied by at each step: FNV-1a's, for 64 bits.
  static const _prime = 0x100000001b3;

  /// The system's errors for a name that isn't there (ENOENT) and a file
  /// that takes no more names (EMLINK), on Linux and macOS alike.
  static const _notThere = 2;
  static const _tooManyNames = 31;

  /// Links each of [files], a file by its path in a version, at that path in
  /// the folder [part], to the one of [ofSizes] of its size, which [sizes]
  /// tells, with its bytes. Gives the paths of those it linked.
  Set<String> linkAll(
    String part,
    Map<String, String> files,
    Map<String, int> sizes,
    Map<int, List<_Kept>> ofSizes,
  ) {
    final linked = <String>{};
    for (final MapEntry(key: path, value: from) in files.entries) {
      final ofSize = ofSizes[sizes[path]]!;
      if (ofSize.isEmpty || _link == null) continue;
      final int place;
      try {
        place = _placeOf(from, ofSize, () => _sumOf(from));
      } on FileSystemException {
        // Its copy says why it can't be read.
        continue;
      }
      if (place == -1) continue;
      final name = '$part/$path';
      File(name).parent.createSync(recursive: true);
      if (!_named(ofSize[place], name)) continue;
      ofSize[place].names.add(name);
      linked.add(path);
    }
    return linked;
  }

  /// Makes the folder [version] of its [part]: each file written there, of
  /// [sizes] by its path, becomes a name of the one of [ofSizes] of its size
  /// with its bytes, or else is added to them. Gives those of a size
  /// [ofSizes] hasn't, which stay as they are.
  Map<String, int> keep(
    String version,
    String part,
    Map<String, int> sizes,
    Map<int, List<_Kept>> ofSizes,
  ) {
    final late = <String, int>{};
    for (final MapEntry(key: path, value: size) in sizes.entries) {
      if (ofSizes[size] case final ofSize?) {
        ofSize.add(_Kept('$part/$path'));
        join(ofSize, ofSize.length - 1, beside: '$part/.joining');
      } else {
        late[path] = size;
      }
    }
    Directory(part).renameSync(version);
    for (final file in ofSizes.values.expand((ofSize) => ofSize)) {
      for (final (at, name) in file.names.indexed) {
        if (name.startsWith('$part/')) {
          file.names[at] = '$version${name.substring(part.length)}';
        }
      }
    }
    return late;
  }

  /// Joins the file at [at] of [ofSize] to the one before it that has its
  /// bytes: each of its names becomes that one's, linked at [beside] and
  /// renamed over it, but one that names another file by now.
  void join(List<_Kept> ofSize, int at, {required String beside}) {
    final file = ofSize[at];
    if (at == 0 || _link == null) return;
    final own = _of(file, (name) {
      file.sum ??= _sumOf(name);
      return name;
    });
    if (own == null) return;
    final place = _placeOf(own, ofSize.sublist(0, at), () => file.sum!);
    if (place == -1) return;
    final kept = ofSize[place];
    // One a stop left, before it was renamed.
    final linked = File(beside);
    if (linked.existsSync()) linked.deleteSync();
    final names = [
      for (final name in file.names)
        if (_areOne(own, name)) name,
    ];
    for (final name in names) {
      if (!_named(kept, beside)) return;
      try {
        linked.renameSync(name);
        kept.names.add(name);
      } on PathNotFoundException {
        // Its version went meanwhile.
        linked.deleteSync();
      }
    }
    ofSize.removeAt(at);
  }

  /// The place of the one of [files] that has the bytes of the file at
  /// [own], whose sum is [sum]'s, asked only where there are several; -1 for
  /// none.
  int _placeOf(String own, List<_Kept> files, int Function() sum) {
    // One alone is compared at once.
    final int? its = files.length == 1 ? null : sum();
    return files.indexWhere(
      (file) =>
          (its == null || (file.sum ??= _of(file, _sumOf)) == its) &&
          (_of(file, (name) => _same(own, name)) ?? false),
    );
  }

  /// Gives [file] the name [to] too; false where it can take no more, or
  /// the disk takes no links.
  bool _named(_Kept file, String to) {
    for (final name in file.names) {
      final link = _link;
      if (link == null) return false;
      try {
        link(name, to);
        return true;
      } on FileSystemException catch (error) {
        switch (error.osError?.errorCode) {
          case _notThere:
            continue;
          case _tooManyNames:
            return false;
          default:
            _link = null;
            refused = '$error';
        }
      }
    }
    return false;
  }

  /// Whether [one] and [other] name one file.
  static bool _areOne(String one, String other) {
    try {
      return FileSystemEntity.identicalSync(one, other);
    } on FileSystemException {
      return false;
    }
  }

  /// What [look] tells of [file] by the first of its names that's there;
  /// null for one that went, or can't be read.
  static T? _of<T>(_Kept file, T Function(String name) look) {
    for (final name in file.names) {
      try {
        return look(name);
      } on PathNotFoundException {
        continue;
      } on FileSystemException {
        return null;
      }
    }
    return null;
  }

  /// Whether the files [one] and [other] hold the same bytes, compared
  /// eight at a time.
  bool _same(String one, String other) {
    final a = File(one).openSync();
    try {
      final b = File(other).openSync();
      try {
        while (true) {
          final read = a.readIntoSync(_read);
          if (b.readIntoSync(_beside) != read) return false;
          final words = read >> 3;
          for (var at = 0; at < words; at++) {
            if (_readWords[at] != _besideWords[at]) return false;
          }
          for (var at = words << 3; at < read; at++) {
            if (_read[at] != _beside[at]) return false;
          }
          if (read < _chunk) return true;
        }
      } finally {
        b.closeSync();
      }
    } finally {
      a.closeSync();
    }
  }

  /// The sum of the bytes of the file [name]: eight at a time, each mixed
  /// with all before it, so files that differ rarely have the same.
  int _sumOf(String name) {
    final file = File(name).openSync();
    try {
      var sum = 0;
      while (true) {
        final read = file.readIntoSync(_read);
        final words = read >> 3;
        for (var at = 0; at < words; at++) {
          sum = (sum ^ _readWords[at]) * _prime;
          sum ^= sum >>> 32;
        }
        for (var at = words << 3; at < read; at++) {
          sum = (sum ^ _read[at]) * _prime;
        }
        if (read < _chunk) return sum;
      }
    } finally {
      file.closeSync();
    }
  }

  // What the files are read into, a part at a time, two of them side by
  // side as they're compared; and each as its words of eight bytes.
  final _read = Uint8List(_chunk);
  final _beside = Uint8List(_chunk);
  late final _readWords = _read.buffer.asUint64List();
  late final _besideWords = _beside.buffer.asUint64List();
}
