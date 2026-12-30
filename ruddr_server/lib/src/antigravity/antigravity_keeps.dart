import 'dart:io';

import '../generated/protocol.dart';
import '../machine/folder_paths.dart';
import '../projects/agent_keeps.dart';
import '../projects/folder_moves.dart';
import 'antigravity_sessions.dart';

/// What Antigravity keeps by a folder's path (S388; agents.md, Rename),
/// as agy 1.5.26 keeps it: each conversation by its id, its steps in its
/// brain, `brain/<id>/`, its store `conversations/<id>.db`, with the
/// files SQLite keeps beside it, and its title `annotations/<id>.pbtxt`,
/// its summary naming the folder it was started in
/// (AntigravitySessions.namedIn), which the disk's walk counts as theirs.
///
/// Antigravity resumes a conversation in the folder it's launched in,
/// whatever its summary names, with all it said before (S388's probe: a
/// conversation resumed from its folder's new name, the old one gone,
/// ran there and answered from its first turn), so nothing of its moves
/// or is rewritten. Its trust of a folder needs nothing either: its
/// launch's settings trust the folder it runs in, `trustedWorkspaces`.
final class AntigravityKeeps extends FolderKeeps {
  AntigravityKeeps({this.home, super.log});

  /// Antigravity's home, `~/.gemini/antigravity-cli`; none, and nothing
  /// there is measured.
  final String? home;

  @override
  AgentKind get kind => AgentKind.antigravity;

  @override
  Future<List<FolderMove>> movesFor(
    String from,
    String to,
    Iterable<String> folders, {
    bool joins = false,
  }) async => const [];

  @override
  Future<void> carry(String from, String to, Undos undos) async {}

  @override
  Future<void> trust(String folder, {required String savedAt}) async {}

  /// Its conversations now, each with the folder its summary names.
  @override
  Future<SessionsOnDisk> onDisk() async {
    final home = this.home;
    if (home == null) return _AntigravityOnDisk(null, []);
    return _AntigravityOnDisk(home, [
      for (final MapEntry(key: id, value: (:folder, title: _))
          in (await AntigravitySessions.namedIn(home)).entries)
        (id: id, folder: FolderPaths.plain(folder)),
    ]);
  }
}

/// Antigravity's conversations as one walk of the disk read them (S388);
/// none for no home.
final class _AntigravityOnDisk implements SessionsOnDisk {
  _AntigravityOnDisk(this.home, this.conversations);

  final String? home;

  /// Each conversation, and the folder it was started in.
  final List<({String id, String folder})> conversations;

  final _ranIn = RanIn();

  /// What its conversations keep, whose folder, as their summaries name
  /// it, is one of [folders] or inside one, through a rename's link too
  /// ([RanIn]): each one's brain, measured by
  /// [sizeOf], and its store, the files SQLite keeps beside it and its
  /// title, by their lengths.
  @override
  Future<int?> bytesFor(List<String> folders, SizeOf sizeOf) async {
    final home = this.home;
    if (home == null) return null;
    var antigravity = 0;
    for (final (:id, :folder) in conversations) {
      if (!_ranIn.heldBy(folders, folder)) continue;
      antigravity += await sizeOf('$home/brain/$id') ?? 0;
      for (final file in [
        '$home/conversations/$id.db',
        '$home/conversations/$id.db-wal',
        '$home/conversations/$id.db-shm',
        '$home/annotations/$id.pbtxt',
      ]) {
        try {
          antigravity += await File(file).length();
        } on FileSystemException {
          // One that isn't there holds nothing.
        }
      }
    }
    return antigravity;
  }

  @override
  Future<({int size, int count})?> scratchpadsFor(
    List<String> folders,
    SizeOf sizeOf,
  ) async => null;
}
