import 'dart:io';

import 'package:crypto/crypto.dart';

/// A coordinator's units' files in the server's folder (S79; design page
/// 10, Where units live): `units/<chat>/`, by the coordinator's chat, holds
/// each unit's brief, `<unit>.md`, its text alone, which the coordinator
/// may edit and any worktree can read, landed or not; and each done's patch
/// as the server copied it, `<unit>.r<round>.patch`. What a unit is and
/// where it stands are the database's, and no file copies them (team/p7
/// C).
final class UnitFiles {
  UnitFiles({required this.directory});

  /// The server's data directory: the units' folders are under its
  /// `units/`.
  final String directory;

  /// Coordinator [chatId]'s units' folder.
  String folderOf(int chatId) => '$directory/units/$chatId';

  /// The brief of coordinator [chatId]'s unit [unit].
  String briefOf(int chatId, String unit) => '${folderOf(chatId)}/$unit.md';

  /// The patch of coordinator [chatId]'s unit [unit]'s done of [round].
  String patchOf(int chatId, String unit, int round) =>
      '${folderOf(chatId)}/$unit.r$round.patch';

  /// Writes unit [unit]'s brief [text], whole.
  Future<void> writeBrief(int chatId, String unit, String text) async {
    await Directory(folderOf(chatId)).create(recursive: true);
    await _writeWhole(
      briefOf(chatId, unit),
      text.endsWith('\n') ? text : '$text\n',
    );
  }

  /// Unit [unit]'s brief as its file holds it now; null when it's not
  /// there.
  Future<String?> readBrief(int chatId, String unit) async {
    try {
      return await File(briefOf(chatId, unit)).readAsString();
    } on FileSystemException {
      return null;
    }
  }

  /// Copies the patch at [source] as unit [unit]'s of [round], and returns
  /// its path and its sha256.
  ///
  /// Throws [FileSystemException] for a [source] it can't read.
  Future<({String path, String sha})> keepPatch(
    int chatId,
    String unit,
    int round,
    String source,
  ) async {
    final bytes = await File(source).readAsBytes();
    await Directory(folderOf(chatId)).create(recursive: true);
    final path = patchOf(chatId, unit, round);
    final part = File('$path.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(path);
    return (path: path, sha: sha256.convert(bytes).toString());
  }

  /// The patch of coordinator [chatId]'s own commit [key], as `ruddr unit
  /// commit` kept what it staged (S227).
  String commitPatchOf(int chatId, String key) =>
      '${folderOf(chatId)}/commit-$key.patch';

  /// Keeps [bytes], what coordinator [chatId] staged, as its own commit
  /// [key]'s patch, whole, and returns its path and its sha256 (S227).
  Future<({String path, String sha})> keepCommit(
    int chatId,
    String key,
    List<int> bytes,
  ) async {
    await Directory(folderOf(chatId)).create(recursive: true);
    final path = commitPatchOf(chatId, key);
    final part = File('$path.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(path);
    return (path: path, sha: sha256.convert(bytes).toString());
  }

  /// The sha256 of the patch at [path], as [keepPatch] gave it; null when
  /// it can't be read.
  Future<String?> shaOf(String path) async {
    try {
      return sha256.convert(await File(path).readAsBytes()).toString();
    } on FileSystemException {
      return null;
    }
  }

  static Future<void> _writeWhole(String path, String text) async {
    final part = File('$path.part');
    await part.writeAsString(text, flush: true);
    await part.rename(path);
  }
}
