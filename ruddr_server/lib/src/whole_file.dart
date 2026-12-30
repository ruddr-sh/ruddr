import 'dart:io';

import 'agents/credential_files.dart' show onlyYours;
import 'machine/disk_writes.dart';

/// Writes [text] to [path] whole, through a part file beside it, its
/// folder made first: a read finds the text that was there or the new
/// one, never part of it (Roles, S337). With [yoursAlone], for a secret
/// (S418), its folder is readable by you alone, and so is the part file
/// before the text goes in, as credential_files.dart's are. With
/// [makesFolder] false its folder must be there: one deleted meanwhile, as its
/// chat's, never comes back. Its part file is [part], where two may write
/// [path] at once, each by its own.
///
/// Throws [FileSystemException] for what failed, once the server's disk is
/// told of it ([DiskWrites.heard]).
Future<void> writeFileWhole(
  String path,
  String text, {
  bool yoursAlone = false,
  bool makesFolder = true,
  String? part,
}) => _writeWhole(
  path,
  (part) => part.writeAsString(text, flush: true),
  yoursAlone: yoursAlone,
  makesFolder: makesFolder,
  partPath: part,
);

/// Writes [bytes] to [path] whole, as [writeFileWhole] writes a text, for
/// a key kept as its bytes (S477; EndpointKey).
///
/// Throws [FileSystemException] for what failed.
Future<void> writeBytesWhole(
  String path,
  List<int> bytes, {
  bool yoursAlone = false,
  bool makesFolder = true,
}) => _writeWhole(
  path,
  (part) => part.writeAsBytes(bytes, flush: true),
  yoursAlone: yoursAlone,
  makesFolder: makesFolder,
);

Future<void> _writeWhole(
  String path,
  Future<void> Function(File part) write, {
  required bool yoursAlone,
  required bool makesFolder,
  String? partPath,
}) async {
  try {
    final file = File(path);
    if (makesFolder) await file.parent.create(recursive: true);
    final part = File(partPath ?? '$path.part');
    if (yoursAlone) {
      await onlyYours('700', file.parent.path);
      await part.writeAsString('');
      await onlyYours('600', part.path);
    }
    await write(part);
    await part.rename(path);
  } on FileSystemException catch (error) {
    DiskWrites.heard(error);
    rethrow;
  }
}
