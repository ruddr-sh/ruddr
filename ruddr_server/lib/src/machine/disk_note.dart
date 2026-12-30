import 'dart:convert';
import 'dart:io';

import '../serial.dart';

/// What Ruddr knows of a time your PC's disk takes no writes, off that disk
/// (S749), for a server that starts before it's over: from when, what was
/// lost where, and the agents' last words. One small file, in the first of
/// [folders] that takes it: on WSL, Windows' local app data, where the
/// backups go too, which outlives a restart of WSL; else the folder of the
/// system's own memory, `XDG_RUNTIME_DIR`, which outlives the server's. With
/// neither, as on a Mac, it's the server's memory alone.
final class DiskNote {
  DiskNote({
    required String dataFolder,
    required this.folders,
    void Function(String message)? log,
  }) : _name = 'ruddr-disk-${_keyOf(dataFolder)}.json',
       _log = log ?? ((_) {});

  final Future<List<String>> Function() folders;
  final String _name;
  final void Function(String message) _log;

  final _writes = Serial('disk note');
  late final Future<List<File>> _files = folders().then(
    (folders) => [for (final folder in folders) File('$folder/$_name')],
    onError: (Object error) {
      _log('no folder off the disk to note it in: $error');
      return const <File>[];
    },
  );

  /// What tells one server's note from another's on this machine.
  static String _keyOf(String dataFolder) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(dataFolder)) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// The note a server before this one left; null for none.
  Future<Map<String, Object?>?> read() async {
    for (final file in await _files) {
      try {
        if (!await file.exists()) continue;
        if (jsonDecode(await file.readAsString())
            case final Map<String, Object?> note) {
          return note;
        }
      } on Object catch (error) {
        _log('could not read the note of the disk: $error');
      }
    }
    return null;
  }

  /// Notes what [note] gives, once those before it are, as it's then.
  Future<void> write(Map<String, Object?> Function() note) =>
      _writes.run(() async {
        for (final file in await _files) {
          // By hand, not by writeFileWhole, which tells the server's disk of a
          // write that fails: this one is off that disk.
          final part = File('${file.path}.part');
          try {
            await file.parent.create(recursive: true);
            await part.writeAsString(jsonEncode(note()), flush: true);
            await part.rename(file.path);
            return;
          } on FileSystemException catch (error) {
            _log('no note of the disk in ${file.parent.path}: $error');
          }
        }
      });

  /// Once each write and [clear] given so far ended.
  Future<void> get settled => _writes.idle;

  /// Lets go of it, as it's over.
  Future<void> clear() => _writes.run(() async {
    for (final file in await _files) {
      try {
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (error) {
        _log('could not let go of the note of the disk: $error');
      }
    }
  });
}
