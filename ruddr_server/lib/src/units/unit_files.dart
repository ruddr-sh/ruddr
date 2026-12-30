import 'dart:io';

import 'package:crypto/crypto.dart';

import '../server_clock.dart';
import 'packed_patches.dart';

/// A coordinator's units' files in the server's folder (S79; design page
/// 10, Where units live): `units/<chat>/`, by the coordinator's chat, holds
/// each unit's brief, `<unit>.md`, its text alone, which the coordinator
/// may edit and any worktree can read, landed or not; and each done's patch
/// as the server copied it, `<unit>.r<round>.patch`, and beside it a pass's
/// with its reviewer's tests (S513), `<unit>.r<round>-tests.patch`, and
/// the patch it lands as with them, `<unit>.r<round>-passed.patch`, with
/// the tree its review worktree was laid out as,
/// `<unit>.r<round>-review.tree`; each done's report (S794),
/// `reports/<unit>.r<round>.md`, in a folder of their own, which Files
/// reads; and `<unit>.log`, what the tool that last failed its hand-in or
/// its review printed (L540). What a unit is and where it stands are the
/// database's, and no file copies them (team/p7 C).
/// The decisions a brief names are kept as its unit is added, and read
/// again as the units start (S613), as a brief changes only through Ruddr.
///
/// A patch nobody works on any more is packed beside where it was (S863;
/// [PackedPatches]).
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

  /// The folder of coordinator [chatId]'s units' reports (S794).
  String reportsOf(int chatId) => '${folderOf(chatId)}/reports';

  /// The report of coordinator [chatId]'s unit [unit]'s done of [round]
  /// (S794).
  String reportOf(int chatId, String unit, int round) =>
      '${reportsOf(chatId)}/$unit.r$round.md';

  /// The tests patch its reviewer passed coordinator [chatId]'s unit
  /// [unit]'s [round] with (S513), as [keepPassed] copied it.
  String testsPatchOf(int chatId, String unit, int round) =>
      '${folderOf(chatId)}/$unit.r$round-tests.patch';

  /// The patch coordinator [chatId]'s unit [unit]'s [round] passed with,
  /// with its reviewer's tests (S513), as [keepPassed] wrote it.
  String passedPatchOf(int chatId, String unit, int round) =>
      '${folderOf(chatId)}/$unit.r$round-passed.patch';

  /// The tree coordinator [chatId]'s unit [unit]'s [round] was laid out as
  /// in its reviewer's worktree, and the commit it was made at, as
  /// [keepReviewTree] wrote them (S513).
  String reviewTreeOf(int chatId, String unit, int round) =>
      '${folderOf(chatId)}/$unit.r$round-review.tree';

  /// The log of coordinator [chatId]'s unit [unit], as [keepLog] wrote it.
  String logOf(int chatId, String unit) => '${folderOf(chatId)}/$unit.log';

  /// Keeps [output], what the tool that failed unit [unit]'s hand-in, its
  /// pass or its review's worktree printed, whole (L540), in place of the
  /// one before it, and returns where.
  Future<String> keepLog(int chatId, String unit, String output) async {
    await Directory(folderOf(chatId)).create(recursive: true);
    final path = logOf(chatId, unit);
    await _writeWhole(path, output);
    return path;
  }

  /// Keeps [laidOut], the tree unit [unit]'s [round] was laid out as in
  /// its reviewer's worktree, the units under it and its own patch applied,
  /// and the commit, its `head`, they were applied at (S513), in place of
  /// one kept before: what its reviewer's tests changed is read against
  /// them.
  Future<void> keepReviewTree(
    int chatId,
    String unit,
    int round,
    ({String tree, String head}) laidOut,
  ) async {
    final path = reviewTreeOf(chatId, unit, round);
    await Directory(folderOf(chatId)).create(recursive: true);
    await _writeWhole(path, '${laidOut.tree} ${laidOut.head}\n');
  }

  /// The tree and the commit [keepReviewTree] kept for unit [unit]'s
  /// [round]; null for none.
  Future<({String tree, String head})?> readReviewTree(
    int chatId,
    String unit,
    int round,
  ) async {
    try {
      final words = (await File(
        reviewTreeOf(chatId, unit, round),
      ).readAsString()).trim().split(' ');
      return words.length == 2 ? (tree: words[0], head: words[1]) : null;
    } on FileSystemException {
      return null;
    }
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

  /// Writes [bytes] whole in coordinator [chatId]'s units' folder, under a
  /// name no other copy takes, and returns where (S599): a brief, a patch
  /// or a pass's, written before the units' lock, then kept where it goes
  /// within it, a rename ([keep]), or deleted once the lock refused what
  /// it was for ([drop]).
  Future<String> stage(int chatId, List<int> bytes) async {
    await Directory(folderOf(chatId)).create(recursive: true);
    final staged = File(
      '${folderOf(chatId)}/staged.'
      '${serverNow().microsecondsSinceEpoch}.${_staged++}.part',
    );
    await staged.writeAsBytes(bytes, flush: true);
    return staged.path;
  }

  /// [stage]s the patch or the report at [source], and returns where, with
  /// its sha256.
  ///
  /// Throws [FileSystemException] for a [source] it can't read.
  Future<({String staged, String sha})> stageFile(
    int chatId,
    String source,
  ) async {
    final bytes = await File(source).readAsBytes();
    return (
      staged: await stage(chatId, bytes),
      sha: sha256.convert(bytes).toString(),
    );
  }

  /// Keeps the copy at [staged] ([stage]) at [path] at once, in place of
  /// what [path] held.
  Future<void> keep(String staged, String path) async {
    await Directory(path).parent.create(recursive: true);
    await File(staged).rename(path);
  }

  /// Deletes the copy at [staged] ([stage]); one gone already is no error.
  Future<void> drop(String staged) async {
    try {
      await File(staged).delete();
    } on FileSystemException {
      // Gone already.
    }
  }

  /// How many copies [stage] made in this process, so two in the same
  /// microsecond take names of their own.
  static var _staged = 0;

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

  /// The sha256 of the patch at [path], as [keepPatch] gave it, packed away or
  /// not; null when it can't be read.
  Future<String?> shaOf(String path) async {
    try {
      final bytes = await PackedPatches.bytesOf(path);
      return bytes == null ? null : sha256.convert(bytes).toString();
    } on FileSystemException {
      return null;
    }
  }

  /// A patch's name: its unit's, for a round's as its member handed it in, as
  /// it passed or as its land made it again; or its coordinator's own
  /// commit's.
  static final _patchName = RegExp(
    r'^(?:commit-[^/]+?|(.+?)\.r\d+(?:-tests|-passed)?)(?:\.(?:generated|migration)-[^/]+)?\.patch$',
  );

  /// Coordinator [chatId]'s patches that stand [packed] away, or those that
  /// stand plain, by the paths they're read by: each with the name of its unit,
  /// null for a commit of its own.
  Future<Map<String, String?>> patchesIn(
    int chatId, {
    required bool packed,
  }) async {
    final folder = Directory(folderOf(chatId));
    if (!await folder.exists()) return const {};
    final found = <String, String?>{};
    await for (final entry in folder.list(followLinks: false)) {
      if (entry is! File) continue;
      final path = packed
          ? PackedPatches.patchPackedIn(entry.path)
          : entry.path;
      if (path == null) continue;
      final name = _patchName.firstMatch(
        path.substring(folder.path.length + 1),
      );
      if (name != null) found[path] = name[1];
    }
    return found;
  }

  static Future<void> _writeWhole(String path, String text) async {
    final part = File('$path.part');
    await part.writeAsString(text, flush: true);
    await part.rename(path);
  }
}
