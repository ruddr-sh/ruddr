import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../file_bytes.dart';
import '../serial.dart';

/// The units' patches once nobody works on them (S863): each stands packed
/// beside where it was, as `<its name>.gz`, a fifth as long, and the plain one
/// is gone. Whoever reads one reads it as before, by the path it always had.
///
/// **One patch's states:**
///
///     plain ─► packing (`.gz.part`) ─► both ─► packed ─► plain again
///
/// - **Packing**: the packed one is written aside and read back, and takes its
///   name whole. Cut off before, the plain one stands, and the next packing
///   writes over what it left.
/// - **Both**: the plain one is the one read, until it goes.
/// - **Plain again** ([putBack]): as somebody asks for its path, for what reads
///   it there, git or a member. It's packed again [after] that.
abstract final class PackedPatches {
  /// How long a patch stands plain once nobody works on it, and once it was
  /// put back.
  static const after = Duration(days: 7);

  static const _packed = '.gz';

  /// How long a patch is, at least, to be packed: the disk gives a shorter one
  /// as much room either way.
  static const leastPacked = 4096;

  /// Each patch's packing and putting back, one at a time.
  static final _turns = KeyedSerial<String>('patches');

  /// The path of the patch that [name], a file's path or its name, holds
  /// packed; null for any other.
  static String? patchPackedIn(String name) => name.endsWith('.patch$_packed')
      ? name.substring(0, name.length - _packed.length)
      : null;

  /// What the patch at [path] holds, packed or not; null for none there.
  static Future<Uint8List?> bytesOf(String path) async {
    // Put back between the two looks, it's plain at the third.
    for (final read in [_plainOf, _packedOf, _plainOf]) {
      if (await read(path) case final bytes?) return bytes;
    }
    return null;
  }

  static Future<Uint8List?> _plainOf(String path) async {
    try {
      return await File(path).readAsBytes();
    } on PathNotFoundException {
      return null;
    }
  }

  static Future<Uint8List?> _packedOf(String path) async {
    final Uint8List packed;
    try {
      packed = await File('$path$_packed').readAsBytes();
    } on PathNotFoundException {
      return null;
    }
    return _unpacked(packed);
  }

  static Uint8List _unpacked(Uint8List packed) => switch (gzip.decode(packed)) {
    final Uint8List bytes => bytes,
    final bytes => Uint8List.fromList(bytes),
  };

  /// Has the patch at [path] stand there plain, for [after] from now: whether
  /// it was packed away. One that stands there stays as long from this ask, and
  /// one that's nowhere stays so.
  static Future<bool> putBack(String path) => _turns.run(path, () async {
    final plain = File(path);
    if (await plain.exists()) {
      await plain.setLastModified(DateTime.now());
      return false;
    }
    final bytes = await _packedOf(path);
    if (bytes == null) return false;
    final part = File('$path.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(path);
    return true;
  });

  /// What [read] makes of the patches at [paths], packed or not, each at a path
  /// where it stands plain until [read] is done, whatever is packed meanwhile: a
  /// copy of it in a scratch folder. One that's nowhere keeps its own path.
  static Future<T> reading<T>(
    List<String> paths,
    Future<T> Function(List<String> plain) read,
  ) async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-patches.');
    try {
      final plain = <String>[];
      for (final (at, path) in paths.indexed) {
        final bytes = await bytesOf(path);
        if (bytes == null) {
          plain.add(path);
          continue;
        }
        final copy = File('${scratch.path}/$at.patch');
        await copy.writeAsBytes(bytes);
        plain.add(copy.path);
      }
      return await read(plain);
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// Packs the patch at [path], unless it was written since [before] or is
  /// shorter than [least], off the server's loop; gives why it couldn't, or
  /// null.
  static Future<String?> pack(
    String path, {
    required DateTime before,
    int least = leastPacked,
  }) => _turns.run(path, () => Isolate.run(() => _pack(path, before, least)));

  static String? _pack(String path, DateTime before, int least) {
    final plain = File(path);
    try {
      final stat = plain.statSync();
      if (stat.type != FileSystemEntityType.file ||
          stat.size < least ||
          !stat.modified.isBefore(before)) {
        return null;
      }
      final bytes = plain.readAsBytesSync();
      final part = File('$path$_packed.part')
        ..writeAsBytesSync(gzip.encode(bytes), flush: true);
      if (!FileBytes.areSame(_unpacked(part.readAsBytesSync()), bytes)) {
        part.deleteSync();
        return 'it read back wrong once packed';
      }
      part
        ..setLastModifiedSync(stat.modified)
        ..renameSync('$path$_packed');
      plain.deleteSync();
      return null;
    } on FileSystemException catch (error) {
      return error.osError?.message ?? error.message;
    }
  }
}
