import 'dart:io';
import 'dart:typed_data';

import 'machine/libc.dart' show LinkFile;

/// How a file's bytes are told from another's wherever the server keeps the
/// same bytes once: the pages' versions on their own disk (S788; KeptFiles),
/// and the backups beside themselves (S841; KeptOnce). By a sum that tells
/// two files apart at a glance, and byte by byte where it doesn't, so one is
/// never taken for another.
///
/// It reads into places of its own, so one of it serves one isolate, whose
/// calls hold it.
final class FileBytes {
  /// How much of a file is read at a time.
  static const _chunk = 1 << 16;

  /// What a sum is multiplied by at each step: FNV-1a's, for 64 bits.
  static const _prime = 0x100000001b3;

  // What the files are read into, a part at a time, two of them side by
  // side as they're compared; and each as its words of eight bytes.
  final _read = Uint8List(_chunk);
  final _beside = Uint8List(_chunk);
  late final _readWords = _read.buffer.asUint64List();
  late final _besideWords = _beside.buffer.asUint64List();

  /// Whether the files [one] and [other] hold the same bytes, compared
  /// eight at a time.
  bool same(String one, String other) {
    final a = File(one).openSync();
    try {
      final b = File(other).openSync();
      try {
        while (true) {
          final read = a.readIntoSync(_read);
          if (b.readIntoSync(_beside) != read) return false;
          if (!_alike(_read, _readWords, _beside, _besideWords, read)) {
            return false;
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
  int sumOf(String name) {
    final file = File(name).openSync();
    try {
      var sum = 0;
      while (true) {
        final read = file.readIntoSync(_read);
        sum = _summed(sum, _read, _readWords, read);
        if (read < _chunk) return sum;
      }
    } finally {
      file.closeSync();
    }
  }

  /// The sum of [bytes], as [sumOf] gives a file's that holds them.
  static int sumIn(Uint8List bytes) =>
      _summed(0, bytes, _wordsOf(bytes), bytes.length);

  /// Whether [one] and [other] are the same bytes.
  static bool areSame(Uint8List one, Uint8List other) =>
      one.length == other.length &&
      _alike(one, _wordsOf(one), other, _wordsOf(other), one.length);

  static bool _alike(
    Uint8List one,
    Uint64List itsWords,
    Uint8List other,
    Uint64List othersWords,
    int length,
  ) {
    final words = length >> 3;
    for (var at = 0; at < words; at++) {
      if (itsWords[at] != othersWords[at]) return false;
    }
    for (var at = words << 3; at < length; at++) {
      if (one[at] != other[at]) return false;
    }
    return true;
  }

  static int _summed(int from, Uint8List bytes, Uint64List its, int length) {
    var sum = from;
    final words = length >> 3;
    for (var at = 0; at < words; at++) {
      sum = (sum ^ its[at]) * _prime;
      sum ^= sum >>> 32;
    }
    for (var at = words << 3; at < length; at++) {
      sum = (sum ^ bytes[at]) * _prime;
    }
    return sum;
  }

  /// The whole words of eight bytes [bytes] holds, where they are, or a copy
  /// of them for bytes that don't start at one.
  static Uint64List _wordsOf(Uint8List bytes) {
    final at = bytes.offsetInBytes % 8 == 0 ? bytes : Uint8List.fromList(bytes);
    return at.buffer.asUint64List(at.offsetInBytes, bytes.length >> 3);
  }
}

/// The files of a walk of the disk, each known under the first of its names:
/// those of one file tell the same size and times, so only they are asked
/// whether they're one.
final class FilesOnce<T> {
  final _known = <Object, List<(String, T)>>{};

  /// What the file that [path] is one more name of was known as; null for a
  /// file not known yet. [told] is what every name of it tells, as its size
  /// and its times.
  T? of(String path, Object told) {
    for (final (name, known) in _known[told] ?? const <Never>[]) {
      try {
        if (FileSystemEntity.identicalSync(name, path)) return known;
      } on FileSystemException {
        // One of them went meanwhile.
      }
    }
    return null;
  }

  /// Knows the file at [path] as [known].
  void add(String path, Object told, T known) =>
      (_known[told] ??= []).add((path, known));
}

/// A file on disk that several hold, each by a name of its own, a path: the
/// pages' versions (S788; KeptFiles), and your messages, drafts and notes
/// their pictures (S795; ChatImages). It's there as long as one of them is,
/// so nothing counts who has it.
final class HeldFile {
  HeldFile(String name) : names = [name];

  /// Its names, as far as they're known: one that went is passed over.
  final List<String> names;

  /// The sum of its bytes, once it was read ([FileBytes.sumOf]).
  int? sum;

  /// Knows it by [name] too.
  void know(String name) {
    if (!names.contains(name)) names.add(name);
  }

  /// The first of its names, those that went forgotten; null for one that
  /// went with the last of them.
  String? get there {
    names.removeWhere((name) => !File(name).existsSync());
    return names.firstOrNull;
  }

  /// What [look] tells of it by the first of its names that's there; null
  /// for one that went, or can't be read.
  T? read<T>(T Function(String name) look) {
    for (final name in names) {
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
}

/// Gives files more names, as long as the disk takes them.
final class FileLinks {
  FileLinks(this._link);

  /// Gives the file at a path one more name; null once the disk takes none.
  LinkFile? _link;

  /// Whether the disk takes links, as far as it said.
  bool get taken => _link != null;

  /// Why the disk takes no links, once it said so.
  String? refused;

  /// The system's errors for a name that isn't there (ENOENT) and a file
  /// that takes no more names (EMLINK), on Linux and macOS alike.
  static const _notThere = 2;
  static const _tooManyNames = 31;

  /// Gives [file] the name [to] too; false where it can take no more, or
  /// the disk takes no links.
  bool give(HeldFile file, String to) {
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
}
