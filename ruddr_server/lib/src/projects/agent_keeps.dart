import 'dart:io';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../machine/folder_paths.dart';
import '../process_tree.dart';
import '../refusals.dart';
import '../serial.dart';
import '../starts/limits.dart';
import 'folder_moves.dart';
import 'repositories.dart';

/// A folder an agent keeps by a folder's path, from where it is to where a
/// rename moves it (S129).
typedef FolderMove = ({String from, String to, bool joins});

/// What a rename of [from] to [to] moves of the agents' (S129): each
/// agent's folders for a folder inside [from], as Claude's sessions' and
/// memories' under its `projects/` and its scratchpads' under its
/// temporary folder, each from where it is to where it goes.
typedef KeepsPlan = ({String from, String to, List<FolderMove> moves});

/// What a path's size is, in bytes, as the disk's walk measures it; null
/// when it can't be.
typedef SizeOf = Future<int?> Function(String path);

/// What the agents keep by a folder's path, which a project's rename moves
/// with its folder (S129; agents.md, Rename), and which the disk's walk
/// counts as the project's (S144): each agent's, as its program says
/// (AgentProgram.folderKeepsIn; S180), Claude's and Codex's as Claude
/// 2.1.328 and Codex 0.169 keep them (ClaudeKeeps, CodexKeeps), Grok's and
/// Antigravity's as grok 2.0.9 and agy 1.5.26 do (GrokKeeps,
/// AntigravityKeeps; S388), whose sessions a rename leaves where they are.
/// Their trust of a folder a chat runs in is added there too ([trust];
/// S353, S604).
final class AgentKeeps {
  AgentKeeps({this.agents = const [], this.home, Repositories? repositories})
    : repositories = repositories ?? Repositories();

  /// The server's, as each agent finds its own in [environment], the
  /// server's [home] for none, the server's user of id [userId].
  /// [repositories] says which repository a folder is in.
  factory AgentKeeps.of(
    Map<String, String> environment,
    String? home, {
    int? userId,
    Repositories? repositories,
    void Function(String message)? log,
  }) => AgentKeeps(
    agents: [
      for (final program in agentPrograms)
        ?program.folderKeepsIn(environment, home, userId: userId, log: log),
    ],
    home: home,
    repositories: repositories,
  );

  /// Each agent's, in the registry's order.
  final List<FolderKeeps> agents;

  /// Your home, never trusted for a folder inside it, nor by an agent whose
  /// trust reaches inside ([FolderKeeps.trustsInside]); none, and nothing is
  /// held back for it.
  final String? home;

  /// What git says of the folders' repositories.
  final Repositories repositories;

  /// What a rename of [from] to [to] moves: each agent's folders for each
  /// of [folders], those inside [from] its agents ran in, [from] included,
  /// and any other inside [from] its transcripts say it ran in. Nothing
  /// moves yet.
  ///
  /// Throws [AgentException] `invalid` when what it would move to is
  /// taken: an agent's folder for a new path is there already. With [joins],
  /// as for a folder you moved yourself and may have run an agent in since
  /// (S837), what's kept for the old path joins it.
  Future<KeepsPlan> plan(
    String from,
    String to,
    Iterable<String> folders, {
    bool joins = false,
  }) async => (
    from: from,
    to: to,
    moves: [
      for (final agent in agents)
        ...await agent.movesFor(from, to, folders, joins: joins),
    ],
  );

  /// Moves and carries what [plan] says, each step kept in [undos]: each
  /// agent's folders, each old name a link to the new; then each agent's
  /// trust of the folders, in its own files, Claude's then Codex's.
  Future<void> apply(KeepsPlan plan, Undos undos) async {
    for (final move in plan.moves) {
      await (move.joins ? joinLinked : moveLinked)(move.from, move.to, undos);
    }
    for (final agent in agents) {
      await agent.carry(plan.from, plan.to, undos);
    }
  }

  /// Trusts [folder], one a chat's agent of [kind] is about to run in, in
  /// that agent's own files, so it doesn't ask its own trust question there
  /// (S353, S604; other-agents.md): you asked for it. Another agent's trust
  /// goes in as that one starts there, so nobody who runs none of it has
  /// anything of its made (S952). It goes where its Yes saves it
  /// ([_savedAt]). One that fails is logged, and the agent asks. Your home
  /// itself isn't trusted for an agent whose trust reaches inside
  /// ([FolderKeeps.trustsInside]): it asks there, and is answered for that
  /// session ([asksIn]).
  Future<void> trust(String folder, AgentKind kind) async {
    final runsIn = await Repositories.realPath(folder);
    final savedAt = await _savedAt(runsIn);
    final home = await _isHome(runsIn);
    for (final agent in agents.where((agent) => agent.kind == kind)) {
      if (home && agent.trustsInside) continue;
      try {
        await agent.trust(runsIn, savedAt: savedAt);
      } on Object catch (error) {
        agent.log('could not trust $savedAt for ${agent.kind.name}: $error');
      }
    }
  }

  /// Whether an agent of [kind] asks its own trust question in [folder],
  /// one a chat of yours runs in, as [trust] saves none there (S612): your
  /// home, for one whose trust reaches inside it.
  Future<bool> asksIn(String folder, AgentKind kind) async =>
      agents.any((agent) => agent.kind == kind && agent.trustsInside) &&
      await _isHome(await Repositories.realPath(folder));

  /// Whether [folder], by its own path, is your home.
  Future<bool> _isHome(String folder) async => switch (home) {
    final home? => folder == await Repositories.realPath(home),
    null => false,
  };

  /// Where Claude 2.1.356's and Codex 0.179's Yes in [folder] saves its
  /// trust (S604's probe): the top of its repository's main checkout, which
  /// trusts each of its worktrees, wherever it stands; [folder] itself in no
  /// repository. A repository that is your home, or holds it, as one for
  /// your dotfiles is, trusts [folder] alone, which both read as well: you
  /// asked for that one, not for all you keep.
  Future<String> _savedAt(String folder) async {
    final top = (await repositories.of(folder))?.top;
    if (top == null) return folder;
    final home = this.home;
    final holdsHome =
        home != null && holds(top, await Repositories.realPath(home));
    return holdsHome ? folder : top;
  }
}

/// What one agent keeps by a folder's path (S129, S144; S180): the folders
/// a rename moves, the entries it carries, and what the disk's walk counts
/// as a project's.
abstract base class FolderKeeps {
  FolderKeeps({void Function(String message)? log}) : _log = log ?? ((_) {});

  final void Function(String message) _log;

  /// Logs [message].
  void log(String message) => _log(message);

  /// Its agent.
  AgentKind get kind;

  /// The moves of its folders a rename of [from] to [to] makes, for each of
  /// [folders] inside [from] and [from] itself.
  ///
  /// Throws [AgentException] `invalid` when what it would move to is taken,
  /// unless it [joins] it.
  Future<List<FolderMove>> movesFor(
    String from,
    String to,
    Iterable<String> folders, {
    bool joins = false,
  });

  /// Carries its entries of each folder inside [from] to its path under
  /// [to], each step kept in [undos].
  Future<void> carry(String from, String to, Undos undos);

  /// Whether its trust of a folder reaches the folders inside it, in no
  /// repository, which you didn't ask for (S612).
  bool get trustsInside => false;

  /// Trusts [folder], where a chat runs, in its own files, at [savedAt], as
  /// its own trust question's Yes would (S353, S604), every other entry left
  /// as it is. What it keeps of either already stands: one trusted writes
  /// nothing, and one you refused stays refused.
  Future<void> trust(String folder, {required String savedAt});

  /// Runs [write], a read of the agent's config at [config] and its write
  /// back, once the server's writes of that file before it ended (S353):
  /// two chats starting in no project at once, or a start and a rename's
  /// carry, each keep what the other wrote. An agent's own write of it,
  /// under its own lock, isn't waited for.
  static Future<T> writing<T>(String config, Future<T> Function() write) =>
      _writes.run(config, write);
  static final _writes = KeyedSerial<String>('agent settings');

  /// Makes [file], an agent's config, holding [text], readable by its user
  /// alone, as Claude and Codex keep theirs, with the folders it's in
  /// (S353): a home where its agent hasn't run yet.
  static Future<void> make(File file, String text) async {
    await file.parent.create(recursive: true);
    await file.writeAsString(text, flush: true);
    final own = ['600', file.path];
    final chmod = await ranWithin(
      await Process.start('chmod', own),
      answersWithin,
      executable: 'chmod',
      arguments: own,
    );
    if (chmod.exitCode != 0) {
      throw refusal(
        AgentErrorKind.failed,
        'could not make ${file.path} its user\'s alone: '
        '${chmod.stderr}',
        says: 'One of its agents\' own files couldn\'t be written.',
      );
    }
  }

  /// What it keeps on the disk, read for one walk of the disk (S144).
  Future<SessionsOnDisk> onDisk();
}

/// The folders an agent's sessions ran in, as one walk of the disk
/// compares them with a project's (S144, S388): as their records name
/// them, and with their links resolved, each once a walk. A session
/// recorded at a renamed project's old path, which the rename's link
/// reaches (moveLinked), so counts as its new folder's, where its agent
/// still reaches it, as Codex's rollouts, Grok's sessions and
/// Antigravity's conversations name the path they ran in for good.
final class RanIn {
  /// Each path with its links resolved, by the path, for this walk.
  final _real = <String, String>{};

  /// Whether one of [folders], a project's, is [ran] or holds it, as
  /// named, or with the links of both resolved.
  bool heldBy(List<String> folders, String ran) {
    if (folders.any((folder) => holds(folder, ran))) return true;
    final real = _realOf(ran);
    return folders.any((folder) => holds(_realOf(folder), real));
  }

  /// [path] with its links resolved ([FolderPaths.real]), once a walk.
  String _realOf(String path) => _real[path] ??= FolderPaths.real(path);
}

/// What an agent keeps on the disk for a project's folders, as one walk of
/// the disk read it (S144).
abstract interface class SessionsOnDisk {
  /// What its sessions for [folders] take, together, measured by [sizeOf]
  /// where it keeps a folder for each; null when it measures none, as with
  /// no home.
  Future<int?> bytesFor(List<String> folders, SizeOf sizeOf);

  /// Its scratchpads for [folders], together, and how many folders hold
  /// them, as Claude's under its temporary folder; null for none.
  Future<({int size, int count})?> scratchpadsFor(
    List<String> folders,
    SizeOf sizeOf,
  );
}
