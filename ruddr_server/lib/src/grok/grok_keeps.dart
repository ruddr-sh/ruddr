import '../generated/protocol.dart';
import '../machine/folder_paths.dart';
import '../projects/agent_keeps.dart';
import '../projects/folder_moves.dart';
import 'grok_sessions.dart';

/// What Grok keeps by a folder's path (S388; agents.md, Rename), as grok
/// 2.0.9 keeps it: each session in a folder of its own, by its id
/// (grokSessionFolder), its record naming the folders it was started in
/// (GrokSessions.recordOf), which the disk's walk counts as theirs.
///
/// Grok runs a session in the folders it was started in, whatever folder
/// it's resumed from, as its own daemon's catalog and its store name them
/// beside its record (S388's probe; its 14-headless-mode.md: "a resumed
/// session keeps the folders it was created with"): its record rewritten
/// alone, a resume still runs in the old folder, and one whose folder is
/// gone runs nothing, "This session's folder no longer exists, so nothing
/// ran". So nothing of Grok's moves or is rewritten: the rename's link at
/// the old path reaches the new folder, where a resume through it runs
/// (the same probe). Its trust of a folder needs nothing either: its
/// launch's `--trust` trusts the folder it runs in (grok/p1 B).
final class GrokKeeps extends FolderKeeps {
  GrokKeeps({this.home, super.log});

  /// Grok's home, `GROK_HOME` or `~/.grok`, whose
  /// `agent-host/sessions/` holds its sessions; none, and nothing there is
  /// measured.
  final String? home;

  @override
  AgentKind get kind => AgentKind.grok;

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

  /// Its sessions now, each with the folder its record names, an
  /// archived one too: its folder stays on the disk.
  @override
  Future<SessionsOnDisk> onDisk() async {
    final home = this.home;
    if (home == null) return _GrokOnDisk(null);
    return _GrokOnDisk([
      for (final MapEntry(key: id, value: (:folder, title: _))
          in (await GrokSessions.namedIn(home, archived: true)).entries)
        (
          path: grokSessionFolder(home, id),
          folder: FolderPaths.plain(folder),
        ),
    ]);
  }
}

/// Grok's sessions as one walk of the disk read them (S388); none for no
/// home.
final class _GrokOnDisk implements SessionsOnDisk {
  _GrokOnDisk(this.sessions);

  /// Each session's folder of its own, and the folder it ran in.
  final List<({String path, String folder})>? sessions;

  final _ranIn = RanIn();

  /// Its sessions' folders, each measured by [sizeOf], whose folder, as
  /// their records name it, is one of [folders] or inside one, through
  /// a rename's link too ([RanIn]).
  @override
  Future<int?> bytesFor(List<String> folders, SizeOf sizeOf) async {
    final sessions = this.sessions;
    if (sessions == null) return null;
    var grok = 0;
    for (final (:path, :folder) in sessions) {
      if (!_ranIn.heldBy(folders, folder)) continue;
      grok += await sizeOf(path) ?? 0;
    }
    return grok;
  }

  @override
  Future<({int size, int count})?> scratchpadsFor(
    List<String> folders,
    SizeOf sizeOf,
  ) async => null;
}
