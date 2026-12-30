import 'dart:io';

import '../git_runs.dart';
import '../starts/starts.dart';

/// A folder's git repository: its common git directory, by which each of
/// its worktrees finds it wherever that directory is kept; the top of its
/// main worktree; and the top of the folder's own worktree, the main one's
/// in it.
typedef Repository = ({String gitDir, String top, String worktree});

/// Which repository a chat's folder is in, as the projects have it
/// (ProjectService.repositoryIn; S845), [read] what git says of a folder:
/// each that asks it for a chat gives its own git's.
typedef RepositoryIn =
    Future<Repository?> Function(
      String folder, {
      Future<Repository?> Function(String folder)? read,
    });

/// What git says of folders' repositories (SPEC §19; S100): which one a
/// folder is in, and the remotes by which a clone finds the repository it
/// was cloned from. Read with [git] in [environment]; nothing is written.
///
/// A test may answer for git in its place, as FoundAgents takes any.
interface class Repositories {
  Repositories({
    this.git = 'git',
    this.environment,
    void Function(String message)? log,
    Starts? starts,
  }) : _log = log ?? ((_) {}),
       _starts = starts ?? Starts.here;

  /// The git executable, and the environment it runs in.
  final String git;
  final Map<String, String>? environment;

  /// What starts its git runs (S546): the server's own spawner unless
  /// given.
  final Starts _starts;

  /// Its git (S895).
  late final _runs = GitRuns(
    git: git,
    environment: environment,
    starts: _starts,
  );

  final void Function(String message) _log;

  /// The git repository [folder] is in, or null for a folder in none, or a
  /// bare repository. In the main worktree, its top is the main top,
  /// wherever its git directory is kept; in another, the main top is its
  /// `.git`'s parent, else, as with a git directory kept apart (`git init
  /// --separate-git-dir`), which git can't place, its own top: the git
  /// directory still finds a project its main worktree made.
  ///
  /// It says what git does: which repository a chat's folder is in is the
  /// projects' ([RepositoryIn]), as your home's holds itself alone.
  Future<Repository?> of(String folder) async {
    final said = await _git(folder, asks);
    return said == null ? null : await read(said);
  }

  /// [of], its [ProcessException] thrown where git can't run at all: for a
  /// caller that keeps what it's told.
  Future<Repository?> saidOf(String folder) async {
    final said = await _runs.run(folder, asks);
    return said.exitCode == 0 ? await read('${said.stdout}') : null;
  }

  /// What [of] asks of git, whose answer [read] takes.
  static const asks = [
    'rev-parse',
    '--path-format=absolute',
    '--git-common-dir',
    '--git-dir',
    '--show-toplevel',
  ];

  /// The repository git's answer to [asks], [said], tells.
  static Future<Repository?> read(String said) async {
    final lines = [
      for (final line in said.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    // A bare repository has no worktree top.
    if (lines.length != 3) return null;
    final gitDir = await realPath(lines[0]);
    final worktree = await realPath(lines[2]);
    if (await realPath(lines[1]) == gitDir) {
      return (gitDir: gitDir, top: worktree, worktree: worktree);
    }
    return (
      gitDir: gitDir,
      top: gitDir.endsWith('/.git') ? Directory(gitDir).parent.path : worktree,
      worktree: worktree,
    );
  }

  /// The first commit of [folder]'s repository, the oldest where several begin
  /// it; null for one with none yet, or a folder git can't read.
  Future<String?> firstCommitOf(String folder) async => (await _git(folder, [
    'rev-list',
    '--max-parents=0',
    'HEAD',
  ]))?.trim().split('\n').last;

  /// Whether [commit] is in the history [folder]'s repository is on, and not
  /// merely among what it fetched.
  Future<bool> isOn(String folder, String commit) async =>
      await _git(folder, ['merge-base', '--is-ancestor', commit, 'HEAD']) !=
      null;

  /// The addresses of [folder]'s repository's remotes, each as
  /// [remoteKey] reads it: none for a folder in no repository, or a
  /// repository with no remote. Null when git couldn't read them, as for a
  /// folder that isn't there now, or a git that doesn't start, which says
  /// nothing of what the repository holds (S673).
  Future<Set<String>?> remotesOf(String folder) async =>
      (await remotesByName(folder))?.values.expand((urls) => urls).toSet();

  /// [folder]'s repository's remotes by their names, each with its
  /// addresses as [remotesOf] gives them, the one it fetches from first.
  Future<Map<String, List<String>>?> remotesByName(String folder) async {
    final read = await _git(
      folder,
      ['config', '--get-regexp', r'^remote\..*\.url$'],
      quiet: true,
      // What git config exits with when nothing matches.
      noneAt: 1,
    );
    if (read == null) return null;
    final remotes = <String, List<String>>{};
    for (final line in read.split('\n')) {
      if (_remoteUrl.firstMatch(line.trim()) case final match?) {
        (remotes[match[1]!] ??= []).add(remoteKey(match[2]!));
      }
    }
    return remotes;
  }

  /// A remote's address as `git config --get-regexp` lists it: its name,
  /// then the address.
  static final _remoteUrl = RegExp(r'^remote\.(.+)\.url\s+(\S+)');

  /// [folder]'s repository on GitHub, as `owner/name` (S150), as gh would
  /// take it: the one `gh repo set-default` chose, kept on a remote as
  /// `gh-resolved`, `base` for the remote's own repository, or the
  /// `owner/name` it chose when no remote is that one; else the remote
  /// named `upstream`, `github`, then `origin`, then the others by name,
  /// the first of them on github.com. Null for a folder in no repository,
  /// or one with no remote on GitHub.
  Future<String?> gitHubOf(String folder) async {
    final read = await _git(folder, [
      'config',
      '--get-regexp',
      r'^remote\..*\.(url|gh-resolved)$',
    ], quiet: true);
    if (read == null) return null;
    final urls = <String, String>{};
    final chosen = <String, String>{};
    for (final line in read.split('\n')) {
      final match = RegExp(
        r'^remote\.(.+)\.(url|gh-resolved)\s+(\S.*)$',
      ).firstMatch(line.trim());
      if (match == null) continue;
      final (name, key, value) = (match[1]!, match[2]!, match[3]!.trim());
      if (key == 'url') {
        urls.putIfAbsent(name, () => value);
      } else {
        chosen.putIfAbsent(name, () => value);
      }
    }
    int rank(String name) => chosen.containsKey(name)
        ? 0
        : switch (name) {
            'upstream' => 1,
            'github' => 2,
            'origin' => 3,
            _ => 4,
          };
    final names = urls.keys.toList()
      ..sort((a, b) {
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.compareTo(b);
      });
    final ownerName = RegExp(r'^[^/\s]+/[^/\s]+$');
    for (final name in names) {
      final key = remoteKey(urls[name]!);
      if (!key.startsWith('github.com/')) continue;
      final repository = switch (chosen[name]) {
        final chose? when chose != 'base' => chose,
        _ => key.substring('github.com/'.length),
      };
      if (ownerName.hasMatch(repository)) return repository;
    }
    return null;
  }

  /// [url], a remote's address, as one key for every way of writing it:
  /// `git@github.com:me/app.git`, `ssh://git@github.com/me/app` and
  /// `https://github.com/me/app.git/` all read `github.com/me/app`; a
  /// local repository's path reads as its path, with no `.git` at its end
  /// and no trailing `/`, as its folder does.
  static String remoteKey(String url) {
    var key = url.trim();
    final scheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').firstMatch(key);
    if (scheme != null) {
      key = key.substring(scheme.end);
      final at = key.indexOf('@');
      final slash = key.indexOf('/');
      if (at >= 0 && (slash < 0 || at < slash)) key = key.substring(at + 1);
    } else if (RegExp(r'^[^/@:]+@[^/:]+:').hasMatch(key)) {
      // scp-like: `user@host:path`.
      key = key.substring(key.indexOf('@') + 1).replaceFirst(':', '/');
    }
    if (key.startsWith('file:')) key = key.substring('file:'.length);
    while (key.length > 1 && key.endsWith('/')) {
      key = key.substring(0, key.length - 1);
    }
    if (key.endsWith('/.git')) {
      key = key.substring(0, key.length - '/.git'.length);
    } else if (key.endsWith('.git')) {
      key = key.substring(0, key.length - '.git'.length);
    }
    final slash = key.indexOf('/');
    // The host in lower case, as hosts are.
    return slash > 0 && !key.startsWith('/')
        ? '${key.substring(0, slash).toLowerCase()}${key.substring(slash)}'
        : key;
  }

  /// [folder] as its real path: `..` and symbolic links read, so a folder
  /// holds another as it does on disk; as written, trimmed, when it can't
  /// be read.
  static Future<String> realPath(String folder) async {
    try {
      return trimmed(await Directory(folder).resolveSymbolicLinks());
    } on FileSystemException {
      return trimmed(folder);
    }
  }

  /// [folder] with a leading `~` read as the server's [home], as a shell
  /// reads it: a launch's folder, a member's, Bring in's and New project's
  /// (S106). Any other folder, or with no [home], as it is.
  static String withHome(String folder, String? home) {
    if (home == null || !(folder == '~' || folder.startsWith('~/'))) {
      return folder;
    }
    final base = home.length > 1 && home.endsWith('/')
        ? home.substring(0, home.length - 1)
        : home;
    final rest = folder.substring(1);
    return base == '/' && rest.isNotEmpty ? rest : '$base$rest';
  }

  /// [folder], an absolute one, as you'd write it: from `~` where it's the
  /// server's [home] or in it, as [withHome] reads it back.
  static String fromHome(String folder, String? home) {
    final base = home == null ? '/' : trimmed(home);
    if (base == '/') return folder;
    return folder == base || folder.startsWith('$base/')
        ? '~${folder.substring(base.length)}'
        : folder;
  }

  /// [folder] without a trailing slash.
  static String trimmed(String folder) =>
      folder.length > 1 && folder.endsWith('/')
      ? folder.substring(0, folder.length - 1)
      : folder;

  /// What git printed for [args] in [folder], or null when it failed: a
  /// failure to run git at all is logged, unless [quiet]. With [noneAt], the
  /// exit code it says it found nothing with, that's what it printed.
  Future<String?> _git(
    String folder,
    List<String> args, {
    bool quiet = false,
    int noneAt = 0,
  }) async {
    final ProcessResult read;
    try {
      read = await _runs.run(folder, args);
    } on ProcessException catch (error) {
      if (!quiet) _log('could not run git in $folder: ${error.message}');
      return null;
    }
    if (read.exitCode != 0 && read.exitCode != noneAt) return null;
    return read.stdout as String;
  }
}
