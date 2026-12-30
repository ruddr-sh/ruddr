import 'dart:io';

import '../agents/credential_files.dart' show onlyYours;

/// Closes each of [folders], which Ruddr keeps your words in, to every other
/// account of this machine (S952; SPEC §15): 700, as the server starts, so a
/// folder from an install before it closes too, and with it all that's in it,
/// whatever its own mode. One that isn't there is none.
///
/// One that can't be closed, as another account's or on a drive that keeps no
/// modes, stays as it is, and [log] says so: the server runs on. A drive may
/// take the mode and keep its own, so what it has after is read again.
Future<void> closeToOthers(
  Iterable<String> folders, {
  required void Function(String message) log,
}) async {
  for (final folder in folders) {
    if (!await _openToOthers(folder)) continue;
    var why = 'its drive keeps no modes';
    try {
      await onlyYours('700', folder);
      if (!await _openToOthers(folder)) continue;
    } on FileSystemException catch (error) {
      why = error.osError?.message ?? error.message;
    }
    log('other accounts of this computer can open $folder: $why');
  }
}

/// Whether [folder] is one that another account may read, write or enter.
Future<bool> _openToOthers(String folder) async {
  final stat = await FileStat.stat(folder);
  return stat.type == FileSystemEntityType.directory && stat.mode & 0x3f != 0;
}
