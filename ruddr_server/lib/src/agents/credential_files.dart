import 'dart:io';
import 'dart:math';

import '../machine/libc.dart';

/// The files that carry a token of one of Claude's subscriptions other
/// than Main to a process hc starts (S203; subscriptions.md, A credential
/// per process): each written in [folder], the server's own, readable by
/// you alone, for the launch's login shell to read into its process and
/// remove (LoginShell.credential), so a token is never in a
/// command line or hc's records. A chat's launch writes one, and so does
/// a subscription's read with no message (S223; TokenReads).
final class CredentialFiles {
  CredentialFiles(this.folder);

  /// The folder they're written in, swept as the server starts ([sweep]).
  final String folder;

  final _secure = Random.secure();

  /// Writes [token] into a new file of [folder], named [name], a dot and
  /// 16 random hex digits, the folder and the file readable by you alone;
  /// its path. A file it couldn't write whole goes.
  ///
  /// Throws what failed, as a [FileSystemException] for the folder or the
  /// file.
  Future<String> write(String name, String token) async {
    final random = [
      for (var i = 0; i < 8; i++)
        _secure.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    final file = File('$folder/$name.$random');
    try {
      await Directory(folder).create(recursive: true);
      await onlyYours('700', folder);
      await file.create(exclusive: true);
      await onlyYours('600', file.path);
      await file.writeAsString(token, flush: true);
    } on Object {
      try {
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        // It goes with the next start's sweep.
      }
      rethrow;
    }
    return file.path;
  }

  /// Removes the file at [path], as hc ran nothing of it, or the read or
  /// launch it was for ended; nothing for one its shell read and removed.
  ///
  /// Throws [FileSystemException] for one that couldn't be removed.
  Future<void> drop(String path) async {
    try {
      await File(path).delete();
    } on PathNotFoundException {
      // Its shell read it and removed it.
    }
  }

  /// Removes every file in [folder], as the server starts: a token's file
  /// is a launch's until its shell reads it, and none from before runs
  /// now. Each one that couldn't be removed is told to [log].
  Future<void> sweep(void Function(String message) log) async {
    if (!await Directory(folder).exists()) return;
    await for (final entry in Directory(folder).list()) {
      try {
        await entry.delete(recursive: true);
      } on FileSystemException catch (error) {
        log('a token file couldn\'t be removed: ${error.message}');
      }
    }
  }
}

/// Makes [path] readable by you alone, as [mode] says: a token's file and
/// its folder (CredentialFiles), and a subscription's login folder
/// (LoginFolders).
///
/// [mode] is octal, as `chmod`'s, and set through libc's own (S471's map:
/// a `chmod` process for each cost the server's checks 469 starts).
///
/// Throws [FileSystemException] naming [path] when `chmod` fails, with
/// its `errno`.
Future<void> onlyYours(String mode, String path) async {
  chmod(path, int.parse(mode, radix: 8));
}
