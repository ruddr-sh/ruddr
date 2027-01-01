import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import '../process_end.dart';
import '../shell_word.dart';
import '../git_folder.dart';
import '../git_runs.dart';
import '../process_tree.dart';
import '../starts/starts.dart';
import '../units/migration_remake.dart';
import '../units/patch_apply.dart';
import '../units/team_settings.dart' show LandGenerator;
import '../worktree_turns.dart';
import 'blob_text.dart';
import 'git_batch.dart';
import 'review_diff.dart';

/// The files a commit holds, by their paths from the repository's top: the blob
/// of each, and which are [links] of git's, whose blob is the path they lead to.
typedef CommitFiles = ({Map<String, String> blobs, Set<String> links});

/// How many bytes a blob has, and the bytes; null where they're more than were
/// asked for.
typedef BlobBytes = ({int size, Uint8List? bytes});

/// Reads an object by its name, as [GitBatch.read] does.
typedef _ReadsObject = Future<GitObject?> Function(String name, {int? most});

/// A repository's batches ([ReviewGit.hold]) and how many hold them.
final class _Held {
  _Held(this.batches);

  final GitBatches batches;
  var holders = 0;
}

/// A folder's refs as [ReviewGit.refsOf] read them (S205): its branches'
/// and every remote's commits, and its HEAD's branch.
final class GitRefs {
  GitRefs._(
    this._git,
    this._folder,
    this.commits,
    this.branch,
    this._remoteHeads,
    this._upstreams,
  );

  final ReviewGit _git;
  final String _folder;

  /// The commit each of its branches is at, and each of every remote's,
  /// by its ref, as `refs/heads/main` or `refs/remotes/upstream/main`.
  final Map<String, String> commits;

  /// The branch its HEAD has checked out, as [ReviewGit.branchOf] gives
  /// it; null for a detached HEAD.
  final String? branch;

  /// What each remote's HEAD names, as listed, as
  /// `refs/remotes/origin/main`, by the remote's name; those whose HEAD
  /// isn't listed aren't here.
  final Map<String, String> _remoteHeads;

  /// The branch each of its branches follows, by their names, each by its
  /// ref, as `refs/remotes/origin/main`; those that follow none aren't here.
  final Map<String, String> _upstreams;

  /// Whether `origin` has any ref listed.
  bool get _origin =>
      commits.keys.any((ref) => ref.startsWith('refs/remotes/origin/'));

  Future<String>? _default;

  /// The commit its HEAD is at, as [ReviewGit.commitOf] of `HEAD` gives
  /// it, on [branch]; null for none, as a branch with no commit yet, or a
  /// detached HEAD, whose commit [ReviewGit.commitOf] reads.
  String? get head => branch == null ? null : commits['refs/heads/$branch'];

  /// The commit [ref], a branch's full name, is at; null for none.
  String? commitOf(String ref) => commits[ref];

  /// The ref of the branch [branch] follows, its upstream, whether it's
  /// still there or not; null for one that follows none.
  String? upstreamOf(String branch) => _upstreams[branch];

  /// The ref each of its branches that follows one does, by the branch's name
  /// ([upstreamOf]).
  Map<String, String> get upstreams => _upstreams;

  /// Its repository's default branch: the one `origin`'s HEAD names, else
  /// `main` or `master` where it has one, else git's
  /// `init.defaultBranch`, else `main`. An `origin` with refs whose HEAD
  /// isn't listed is asked by a git of its own, as a HEAD naming a branch
  /// that's gone isn't listed.
  Future<String> defaultBranch() => _default ??= () async {
    final named = switch (_remoteHeads['origin']) {
      final symref? when symref.startsWith('refs/remotes/origin/') =>
        symref.substring('refs/remotes/origin/'.length),
      null when _origin => await _git._originHeadOf(_folder),
      _ => null,
    };
    if (named != null) return named;
    for (final name in ['main', 'master']) {
      if (commits['refs/heads/$name'] != null) return name;
    }
    return _git._configuredDefault(_folder);
  }();

  /// Where [head] last met the default branch [baseBranch] (L240;
  /// review.md, A group holds its branch's commits beyond its base), in
  /// any copy the repository holds: its own branch, `origin`'s, and every
  /// other remote's default branch. Of their merge bases with [head], the
  /// one nearest it, as a fork's branch made from its upstream's main left
  /// that one, however far behind it your own main and `origin`'s stand;
  /// with the ref it was read from, the first of [defaultRefs] that gives
  /// it. Null for none, or no common commit.
  Future<({String base, String ref})?> baseOf(
    String head,
    String baseBranch,
  ) async {
    final refs = defaultRefs(baseBranch);
    final met = await Future.wait([
      for (final ref in refs) _git.mergeBase(_folder, commits[ref]!, head),
    ]);
    final refOf = <String, String>{};
    for (final (index, base) in met.indexed) {
      if (base != null) refOf.putIfAbsent(base, () => refs[index]);
    }
    if (refOf.isEmpty) return null;
    final base = await _git._nearest(_folder, head, [...refOf.keys]);
    return (base: base, ref: refOf[base]!);
  }

  /// The ref [baseOf] reads [head]'s base from, of the default branch
  /// [baseBranch]: where one ref alone holds it, that one, with no git
  /// asked; null for none.
  Future<String?> baseRefOf(String head, String baseBranch) async {
    final refs = defaultRefs(baseBranch);
    if (refs.length < 2) return refs.firstOrNull;
    return (await baseOf(head, baseBranch))?.ref;
  }

  /// The refs that hold the default branch [name], each with a commit:
  /// its own branch first, then each remote's default branch, `origin`'s
  /// first and the rest by the remote's name: the branch its HEAD names,
  /// else, as for a HEAD naming a branch that's gone, its [name].
  List<String> defaultRefs(String name) {
    final remotes = {
      for (final ref in commits.keys)
        if (ref.startsWith(_remotes))
          ref.substring(_remotes.length).split('/')[0],
      ..._remoteHeads.keys,
    };
    final ordered = [
      if (remotes.contains('origin')) 'origin',
      ...[...remotes.where((remote) => remote != 'origin')]..sort(),
    ];
    bool held(String? ref) => ref != null && commits[ref] != null;
    return [
      if (held('refs/heads/$name')) 'refs/heads/$name',
      for (final remote in ordered)
        ?[
          _remoteHeads[remote],
          '$_remotes$remote/$name',
        ].firstWhere(held, orElse: () => null),
    ];
  }

  static const _remotes = 'refs/remotes/';
}

/// What git said when a review's read failed.
final class ReviewGitException implements Exception {
  const ReviewGitException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A review's git read that its `stop` ended before git did (S229). Not a
/// [ReviewGitException]: git didn't fail.
typedef ReviewGitStopped = GitStopped;

/// A commit as git's log gives it (S115): its message's first line, and
/// its whole message (S199), as [ReviewGit.messageOf] keeps it; its
/// author by name, and by email (S374).
typedef GitCommit = ({
  String sha,
  List<String> parents,
  String author,
  String email,
  DateTime at,
  String subject,
  String message,
});

/// A commit a file's blame names (S199): who wrote it, when, in UTC, and
/// its message's first line.
typedef GitBlamed = ({String author, DateTime at, String subject});

/// Where a branch stood: the head it had, and since when.
typedef GitStood = ({String head, DateTime at});

/// How many of the objects a fetch brings git received, of all of them.
typedef GitCount = ({int done, int all});

/// A file's blame as git gives it (S115, S199): each line's commit, by its
/// number from 1, and where it was in that commit, its origin: the file's
/// path there, as a rename since leaves it, and its number in it; and each
/// of those commits, by its sha. A line not committed yet is
/// [ReviewGit.notCommittedSha]'s.
typedef GitBlame = ({
  Map<int, String> lines,
  Map<int, ({String path, int line})> origins,
  Map<String, GitBlamed> commits,
});

/// Where a working tree's git keeps what it reads (S205), as one
/// `git rev-parse` gives them, each an absolute path: its top, its
/// repository's common git folder, where its refs and objects are, its
/// index, and its object folder.
typedef GitPaths = ({String common, String index, String objects});

/// A worktree as git lists it: where it stands, its branch and its commit,
/// null for one detached and one with none; whether it's a [bare]
/// repository, and whether its folder is [gone], as git would prune it.
typedef ListedWorktree = ({
  String path,
  String? branch,
  String? head,
  bool bare,
  bool gone,
});

/// The git a review reads (S115), as [GitRuns] runs it: a chat's branch in its
/// own folder, where nothing is written, or a PR's code in the server's clone.
///
/// While a review follows a folder it holds its repository's batches
/// ([hold]; S205): a few `git cat-file --batch` ([GitBatches]) that read
/// the objects named from a commit's id, a file's text at a commit, a
/// commit's tree, its dates and its author, for every review holding them,
/// so those reads start no process each. Names of refs, as `HEAD` and
/// branches, are read by a git of their own each time, as they move, and
/// so is what no review holds.
///
/// A read given a `stop` ends with it (S229): once it completes before git
/// ends, as what the read is for was dropped, the read throws
/// [ReviewGitStopped] at once, and git is ended by its pid as the server
/// ends what it started ([endProcess]).
final class ReviewGit {
  ReviewGit({
    this.git = 'git',
    this.environment,
    this.staysWithin = GitRuns.staysHere,
    Starts? starts,
  }) : _starts = starts ?? Starts.here;

  /// The git to run.
  final String git;

  /// What starts its git runs (S546), and its batches ([GitBatches];
  /// S825): the server's own spawner unless given.
  final Starts _starts;

  /// What git's environment adds to the server's, such as a test's scratch
  /// configuration.
  final Map<String, String>? environment;

  /// How long what git does on this computer may take ([GitRuns.staysWithin]),
  /// and a commit's files on their way to a folder ([exportTo]).
  final Duration staysWithin;

  /// The verdicts on patches' migrations a round's patch is sorted by
  /// (S496): read alone, as the generator never runs here.
  late final _remakes = MigrationRemakes(environment: environment);

  /// Its git (S895).
  late final _runs = GitRuns(
    git: git,
    environment: environment,
    starts: _starts,
    staysWithin: staysWithin,
  );

  /// Has each remote whose password nobody gave asked for it once more, as you
  /// open a review, or try again ([UnansweredRemotes]; S895).
  void askAgain() => _runs.unanswered.askAgain();

  static const _text = GitRuns.text;

  /// The batches the reviews hold, by their repository's common git
  /// folder.
  final _batches = <String, _Held>{};

  /// The common git folder of each folder a review read or holds, as git
  /// last said it: where a read in that folder finds its batch.
  final _commonOf = <String, String>{};

  /// A name from a commit's own id, as `<id>`, `<id>^`, `<id>^{tree}` or
  /// `<id>:<path>`: what the batch reads, as no ref moves it.
  static final _fromId = RegExp(r'^[0-9a-f]{40}(?:[0-9a-f]{24})?(?![0-9a-f])');

  /// Holds the batches of [folder]'s repository open (S205) until the
  /// returned release is called: the first hold starts the first batch,
  /// and the last release ends them all, so a repository no review follows
  /// keeps no git running. Their gits read from the repository's common
  /// git folder, whichever of its working trees asked, and see what's
  /// written there after they started: git looks again for an object it
  /// doesn't find.
  ///
  /// Throws [ReviewGitException] for a folder in no repository.
  Future<Future<void> Function()> hold(String folder) async {
    final common = _commonOf[folder] ??= await commonDirOf(folder);
    final held = _batches[common] ??= _Held(
      GitBatches(() => _startBatch(common)),
    );
    held.holders++;
    var released = false;
    return () async {
      if (released) return;
      released = true;
      if (--held.holders > 0) return;
      if (identical(_batches[common], held)) _batches.remove(common);
      await held.batches.close();
    };
  }

  Future<Process> _startBatch(String common) async {
    // What it reads as alternates there before it starts, so it finds
    // what's written in them later.
    final alternates = environment?['GIT_ALTERNATE_OBJECT_DIRECTORIES'];
    for (final path in (alternates ?? '').split(':')) {
      if (path.isNotEmpty) await Directory(path).create(recursive: true);
    }
    return _runs.start(common, ['cat-file', '--batch'], isGitDir: true);
  }

  /// The object [name] names, read by the batches [folder]'s repository's
  /// reviews hold ([hold]); [alone] when none holds them, they were closed
  /// as it read, as the last review following the repository stops, or
  /// [name] is no name from a commit's id.
  ///
  /// Throws [ReviewGitException] when the batch can't read it.
  Future<T> _byBatch<T>(
    String folder,
    String name,
    T Function(GitObject? object) take,
    Future<T> Function() alone,
  ) async {
    final common = _commonOf[folder];
    final batches = common == null ? null : _batches[common]?.batches;
    if (batches == null || !_fromId.hasMatch(name) || name.contains('\n')) {
      return alone();
    }
    try {
      return take(await batches.read(name));
    } on GitBatchClosed {
      return alone();
    } on GitBatchException catch (error) {
      throw ReviewGitException(error.message);
    }
  }

  /// Where [folder]'s git keeps what it reads ([GitPaths]), as one
  /// `git rev-parse` says them; null for a folder in no repository.
  Future<GitPaths?> pathsOf(String folder) async {
    final result = await _run(folder, [
      'rev-parse',
      '--path-format=absolute',
      '--git-common-dir',
      '--git-path',
      'index',
      '--git-path',
      'objects',
    ]);
    final lines = '${result.stdout}'.trim().split('\n');
    if (result.exitCode != 0 || lines.length != 3) return null;
    final [common, index, objects] = lines;
    _commonOf[folder] = common;
    return (common: common, index: index, objects: objects);
  }

  /// [folder]'s repository's common git folder, where its refs are, and
  /// its working tree's index, each an absolute path, as one `git
  /// rev-parse` says them (S205): what a follow of the folder watches.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({String common, String index})> watchedOf(String folder) async {
    final said = (await _out(folder, [
      'rev-parse',
      '--path-format=absolute',
      '--git-common-dir',
      '--git-path',
      'index',
    ])).trim().split('\n');
    if (said case [final common, final index]) {
      _commonOf[folder] = common;
      return (common: common, index: index);
    }
    throw ReviewGitException('git rev-parse: ${said.join(' ')}');
  }

  /// [folder]'s branches and every remote's, where they are, and its
  /// HEAD's branch, as one `git for-each-ref` lists them (S205), read
  /// again at each call: what [branchOf] and [commitOf] of `HEAD` and of
  /// each branch read with a git of their own each. Empty for a folder git
  /// can't read, as those say none.
  Future<GitRefs> refsOf(String folder) async {
    final result = await _run(folder, [
      'for-each-ref',
      '--format=%(HEAD)%00%(refname)%00%(objecttype)%00%(objectname)'
          '%00%(*objectname)%00%(symref)%00%(upstream)',
      'refs/heads',
      'refs/remotes',
    ]);
    final commits = <String, String>{};
    String? current;
    final remoteHeads = <String, String>{};
    final upstreams = <String, String>{};
    if (result.exitCode == 0) {
      for (final line in '${result.stdout}'.split('\n')) {
        final fields = line.split('\x00');
        if (fields.length != 7) continue;
        final [mark, ref, type, id, peeled, symref, upstream] = fields;
        if (ref.startsWith('refs/remotes/') &&
            ref.endsWith('/HEAD') &&
            symref.isNotEmpty) {
          remoteHeads[ref.substring(
                'refs/remotes/'.length,
                ref.length - '/HEAD'.length,
              )] =
              symref;
        }
        // As `^{commit}` takes it: a tag's commit.
        final commit = switch (type) {
          'commit' => id,
          'tag' when peeled.isNotEmpty => peeled,
          _ => null,
        };
        if (commit != null) commits[ref] = commit;
        if (mark == '*') current = ref;
        if (upstream.isNotEmpty && ref.startsWith('refs/heads/')) {
          upstreams[ref.substring('refs/heads/'.length)] = upstream;
        }
      }
    }
    return GitRefs._(
      this,
      folder,
      commits,
      // A HEAD on no branch listed, detached or on one with no commit yet,
      // or on another kind of ref, is asked as [branchOf] asks it.
      current != null && current.startsWith('refs/heads/')
          ? current.substring('refs/heads/'.length)
          : await branchOf(folder),
      remoteHeads,
      upstreams,
    );
  }

  /// The branch [folder] has checked out, by its name under `refs/heads/`;
  /// null for a detached HEAD, or one on a ref of another kind. Read from
  /// its full ref, as git's short name of a branch a tag shares its name
  /// with is `heads/<name>` (S283).
  Future<String?> branchOf(String folder) async {
    final result = await _run(folder, ['symbolic-ref', '-q', 'HEAD']);
    final ref = '${result.stdout}'.trim();
    return result.exitCode == 0 && ref.startsWith('refs/heads/')
        ? ref.substring('refs/heads/'.length)
        : null;
  }

  /// The object format of [folder]'s repository, as `sha1` or `sha256`.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<String> objectFormatOf(String folder) async =>
      (await _out(folder, ['rev-parse', '--show-object-format'])).trim();

  /// The commit [rev] names in [folder]'s repository; null for none. One
  /// from a commit's id, as `<id>^`, is read by its batch when a review
  /// holds it ([hold]).
  Future<String?> commitOf(String folder, String rev) => _byBatch(
    folder,
    '$rev^{commit}',
    (object) => object?.type == 'commit' ? object!.id : null,
    () async {
      final result = await _run(folder, [
        'rev-parse',
        '-q',
        '--verify',
        '$rev^{commit}',
      ]);
      final sha = '${result.stdout}'.trim();
      return result.exitCode == 0 && sha.isNotEmpty ? sha : null;
    },
  );

  /// The branch `origin`'s HEAD names in [folder]'s repository, by its
  /// name there, as `main`; null for none.
  Future<String?> _originHeadOf(String folder) async {
    final origin = await _run(folder, [
      'symbolic-ref',
      '-q',
      '--short',
      'refs/remotes/origin/HEAD',
    ]);
    final named = '${origin.stdout}'.trim();
    return origin.exitCode == 0 && named.startsWith('origin/')
        ? named.substring('origin/'.length)
        : null;
  }

  /// git's `init.defaultBranch` in [folder], else `main`.
  Future<String> _configuredDefault(String folder) async {
    final configured = await _run(folder, ['config', 'init.defaultBranch']);
    final name = '${configured.stdout}'.trim();
    return configured.exitCode == 0 && name.isNotEmpty ? name : 'main';
  }

  /// Of [bases], each an ancestor of [head], the one nearest it (L240):
  /// the one none of the others descends from, else, of those, the one the
  /// fewest commits from it; the first of [bases] for a tie.
  Future<String> _nearest(
    String folder,
    String head,
    List<String> bases,
  ) async {
    if (bases.length == 1) return bases.single;
    final independent = await _run(folder, [
      'merge-base',
      '--independent',
      ...bases,
    ]);
    final tips = '${independent.stdout}'.split('\n').toSet();
    final nearest = independent.exitCode == 0
        ? [...bases.where(tips.contains)]
        : bases;
    if (nearest.length < 2) return nearest.firstOrNull ?? bases.first;
    final counts = await Future.wait([
      for (final base in nearest)
        _run(folder, ['rev-list', '--count', '$base..$head']).then(
          (result) => int.tryParse('${result.stdout}'.trim()),
        ),
    ]);
    var best = 0;
    for (final (index, count) in counts.indexed) {
      if (count != null && (counts[best] == null || count < counts[best]!)) {
        best = index;
      }
    }
    return nearest[best];
  }

  /// What landed on the branch of [top], a working tree's top, beyond its
  /// default branch (S131), as a team's review reads it: its branch, the
  /// default one, where it left it and its HEAD; null for a folder on no
  /// branch. Its branch the default one, it left it at its HEAD.
  ///
  /// Throws [ReviewGitException] for a folder git can't read.
  Future<({String branch, String baseBranch, String base, String head})?>
  landedOn(String top) async {
    // Its branches and its HEAD's, in one read (S205).
    final refs = await refsOf(top);
    final (branch, head) = (refs.branch, refs.head);
    if (branch == null || head == null) return null;
    final baseBranch = await refs.defaultBranch();
    final base = branch == baseBranch
        ? head
        : (await refs.baseOf(head, baseBranch))?.base ?? head;
    return (branch: branch, baseBranch: baseBranch, base: base, head: head);
  }

  /// Where [a] and [b] last met; null for no common commit.
  Future<String?> mergeBase(String folder, String a, String b) async {
    final result = await _run(folder, ['merge-base', a, b]);
    final sha = '${result.stdout}'.trim();
    return result.exitCode == 0 && sha.isNotEmpty ? sha : null;
  }

  /// Where [branch] stood in [folder] (S1001), the newest first: at each head
  /// its reflog tells; then, for before that begins, at each commit beyond
  /// [base] that it held as it was made, or as far back as git kept its reflog,
  /// since that commit was made. What came into it later isn't among those,
  /// however old it is. With no reflog, those of [head], where it is now.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<GitStood>> stoodAs(
    String folder,
    String branch, {
    required String base,
    required String head,
  }) async {
    List<GitStood> stoodIn(String told, RegExp each) => [
      for (final match in each.allMatches(told))
        (
          head: match[1]!,
          at: DateTime.fromMillisecondsSinceEpoch(
            int.parse(match[2]!) * 1000,
            isUtc: true,
          ),
        ),
    ];
    final moves = stoodIn(
      await _out(folder, [
        'log',
        '-g',
        '--format=%H %gd',
        '--date=unix',
        'refs/heads/$branch',
        '--',
      ]),
      _moveOf,
    );
    final first = moves.lastOrNull?.head ?? head;
    return [
      ...moves,
      ...stoodIn(
        await _out(folder, ['log', '--format=%H %ct', '$base..$first', '--']),
        _madeAt,
      ),
    ];
  }

  /// What tells whether [branch]'s reflog moved in [folder]'s repository since
  /// it was read ([stoodAs]), with no read of it: how the file git keeps it in
  /// stands, or the list of its tables, where git keeps its refs in those.
  Future<String> reflogOf(String folder, String branch) async {
    final common = _commonOf[folder] ??= await commonDirOf(folder);
    final files = await Future.wait([
      FileStat.stat('$common/logs/refs/heads/$branch'),
      FileStat.stat('$common/reftable/tables.list'),
    ]);
    return [
      for (final file in files)
        '${file.size} ${file.modified.microsecondsSinceEpoch}',
    ].join(' ');
  }

  /// A move of a branch as its reflog tells it, `<head> <branch>@{<seconds>}`,
  /// and a commit, `<sha> <seconds>`.
  static final _moveOf = RegExp(
    r'^([0-9a-f]+) .*@\{(\d+)\}$',
    multiLine: true,
  );
  static final _madeAt = RegExp(r'^([0-9a-f]+) (\d+)$', multiLine: true);

  /// What [head], a commit of [folder]'s repository, leaves once carried onto
  /// [base], as a clean rebase or a merge does (S1001; [carriedTree]): what to
  /// read it by, and the files that conflict there. As [base] is, where git
  /// can't carry it at all, as with no commit of both. Its objects go in
  /// [store]: nothing is written in the repository.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({String tree, List<String> conflicts})> carriedOnto(
    String folder,
    String base,
    String head, {
    required String store,
  }) async {
    if (await mergeBase(folder, base, head) == base) {
      return (tree: head, conflicts: const <String>[]);
    }
    final writing = await _writingIn(store, folder);
    try {
      final (:tree, :conflicts) = await carriedTree(
        (args, {index}) => _run(
          folder,
          [..._whole, ...args],
          adding: {...writing, 'GIT_INDEX_FILE': ?index},
        ),
        base,
        head,
      );
      return (tree: tree, conflicts: conflicts ?? const []);
    } on PatchConflict {
      return (tree: base, conflicts: const <String>[]);
    }
  }

  /// The commits [head] holds that [base] doesn't, parents before
  /// children, the oldest first, each with its whole message (S199).
  Future<List<GitCommit>> commits(
    String folder,
    String base,
    String head,
  ) async {
    // Each commit ended by a NUL, which no message holds, its message
    // last, so what it holds is its own.
    final out = await _out(folder, [
      'log',
      '--topo-order',
      '--reverse',
      '--format=%H%x1f%P%x1f%an%x1f%ae%x1f%aI%x1f%s%x1f%B%x00',
      '$base..$head',
    ]);
    return [
      for (final record in out.split('\x00'))
        if (_fieldsOf(record.trimLeft(), 7) case [
          final sha,
          final parents,
          final author,
          final email,
          final at,
          final subject,
          final message,
        ])
          (
            sha: sha,
            parents: parents.isEmpty ? const <String>[] : parents.split(' '),
            author: author,
            email: email,
            at: DateTime.parse(at).toUtc(),
            subject: subject,
            message: messageOf(message),
          ),
    ];
  }

  /// A commit's whole message as [raw], git's or GitHub's, holds it, its
  /// ending newlines left out (S199): every other character kept, as the
  /// spaces a message kept verbatim starts its lines with.
  static String messageOf(String raw) => raw.replaceFirst(_endingLines, '');

  static final _endingLines = RegExp(r'[\r\n]+$');

  /// A merge's status in a combined `--name-status`: a letter for each of
  /// its parents, as `MM`, where a commit's is one, a rename's with its
  /// score, as `R100`.
  static final _combined = RegExp(r'^[A-Z]{2,}$');

  /// [record]'s first [count] fields, split by the unit separator, the
  /// last holding the rest whole; fewer for one that holds fewer.
  static List<String> _fieldsOf(String record, int count) {
    final fields = <String>[];
    var from = 0;
    while (fields.length < count - 1) {
      final at = record.indexOf('\x1f', from);
      if (at < 0) break;
      fields.add(record.substring(from, at));
      from = at + 1;
    }
    return [...fields, record.substring(from)];
  }

  /// The commits of [among] that [from] doesn't hold, in [among]'s order;
  /// all of them for a [from] the repository lacks. Ended by [stop].
  Future<List<String>> notIn(
    String folder,
    String from,
    List<String> among, {
    Future<void>? stop,
  }) async {
    if (among.isEmpty) return const [];
    final result = await _run(folder, [
      'rev-list',
      ...among,
      '^$from',
    ], stop: stop);
    if (result.exitCode != 0) return among;
    return _amongIn('${result.stdout}', among);
  }

  /// The commits of [among] that no branch of [folder]'s remotes named
  /// [remotes] holds, as git last fetched them, in [among]'s order (S793).
  ///
  /// Throws [ReviewGitException] where git can't say.
  Future<List<String>> notOnRemotes(
    String folder,
    List<String> remotes,
    List<String> among,
  ) async => _amongIn(
    await _out(folder, [
      'rev-list',
      ...among,
      '--not',
      for (final remote in remotes) '--remotes=$remote',
    ]),
    among,
  );

  /// Those of [among] that [listed], the commits `git rev-list` gave, has.
  static List<String> _amongIn(String listed, List<String> among) {
    final left = listed.split('\n').toSet();
    return [
      for (final sha in among)
        if (left.contains(sha)) sha,
    ];
  }

  /// [commit]'s message's first line.
  Future<String> subjectOf(String folder, String commit) async =>
      (await _out(folder, ['log', '-1', '--format=%s', commit])).trim();

  /// The diff from [from] to [to], its files and their hunks, only of
  /// [paths] when given, pathspecs as git takes them; with [hunks] false,
  /// its files alone, their statuses, paths and blobs, none of their lines
  /// read (S160). With [fileMost], no more than that many bytes of one
  /// file's lines' text are held as it's read ([PatchBlocks]): a file's
  /// past them comes [DiffFile.cut], with no hunks (S202). With [heads], each
  /// hunk comes with none of its lines, only where it stands, however long its
  /// file is (A723). Given [raw], the raw records [listed] gave of the same ends, its files aren't
  /// listed again (S205). Ended by [stop].
  Future<List<DiffFile>> diff(
    String folder,
    String from,
    String to, {
    List<String>? paths,
    int context = 3,
    bool hunks = true,
    bool heads = false,
    int? fileMost,
    String? raw,
    Future<void>? stop,
  }) async {
    final ends = [
      from,
      to,
      if (paths != null) ...['--', ...paths],
    ];
    raw ??= await _out(folder, [
      'diff',
      '--raw',
      '-z',
      '--no-abbrev',
      ...listArguments,
      ...ends,
    ], stop: stop);
    if (!hunks) return parseDiff(raw, '');
    final patch = ['diff', ...patchArguments(context: context), ...ends];
    if (fileMost == null && !heads) {
      return parseDiff(raw, await _out(folder, patch, stop: stop));
    }
    final blocks = heads ? PatchBlocks.heads() : PatchBlocks(most: fileMost!);
    await _streamed(folder, patch, blocks.add, stop: stop);
    return parseDiffBlocks(raw, [
      for (final block in blocks.close())
        block == null ? null : blockLinesOf(_text.decode(block)),
    ]);
  }

  /// The diff from [from] to [to], whole, as one `git diff` lists it
  /// (S205): its files, as [diff] with no hunks gives them, the lines each
  /// adds and removes, as [numstat] counts them, by its path, and their raw
  /// records, which [diff] takes to read their hunks with no list again.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<
    ({
      List<DiffFile> files,
      Map<String, ({int added, int removed})> counted,
      String raw,
    })
  >
  listed(String folder, String from, String to) async {
    final out = await _out(folder, [
      'diff',
      '--raw',
      '--numstat',
      '-z',
      '--no-abbrev',
      ...listArguments,
      from,
      to,
    ]);
    // Its raw records first, then its counts.
    final (:files, :raw, :rest) = parseRawLeading(out);
    return (
      files: files,
      counted: {
        for (final file in _countsOf(rest))
          file.path: (added: file.added, removed: file.removed),
      },
      raw: raw,
    );
  }

  /// The diff from [from] to [to], whole, in one `git diff` (S606): its
  /// files, as [listed] gives them, with the lines each adds and removes,
  /// given to [onListed] as soon as git wrote them, before their patch;
  /// then its patch, each file's blocks of it, in its files' order, given
  /// to [onBlocks] as they come, cut as [PatchBlocks] cuts them past
  /// [fileMost] bytes of a file's text: git waits while [onBlocks] does,
  /// so no more of its patch is held than [onBlocks] holds.
  ///
  /// Throws [ReviewGitException] with what git said, and
  /// [ReviewGitStopped] once [stop] stopped it.
  Future<void> listedPatch(
    String folder,
    String from,
    String to, {
    required int fileMost,
    required void Function(
      List<DiffFile> files,
      Map<String, ({int added, int removed})> counted,
    )
    onListed,
    required FutureOr<void> Function(List<Uint8List?> blocks) onBlocks,
    Future<void>? stop,
  }) async {
    final head = BytesBuilder(copy: false);
    final blocks = PatchBlocks(most: fileMost);
    var told = false;
    // Its records, then its counts, each ended by a NUL; then a NUL alone,
    // once its patch follows: the only two NULs in a row.
    var last = -1;
    void list() {
      final (:files, raw: _, :rest) = parseRawLeading(
        _text.decode(head.takeBytes()),
      );
      told = true;
      onListed(files, {
        for (final file in _countsOf(rest))
          file.path: (added: file.added, removed: file.removed),
      });
    }

    FutureOr<void> patched(List<int> bytes) {
      blocks.add(bytes);
      final ended = blocks.takeEnded();
      if (ended.isNotEmpty) return onBlocks(ended);
    }

    await _streamed(
      folder,
      [
        'diff',
        '--raw',
        '--numstat',
        '--patch',
        '-z',
        '--no-abbrev',
        ...patchArguments(),
        from,
        to,
      ],
      (chunk) {
        if (told) return patched(chunk);
        for (var at = 0; at < chunk.length; at++) {
          final byte = chunk[at];
          if (byte == 0 && last == 0) {
            head.add(chunk.sublist(0, at));
            list();
            return patched(chunk.sublist(at + 1));
          }
          last = byte;
        }
        head.add(chunk);
      },
      stop: stop,
    );
    if (!told) list();
    await onBlocks(blocks.close());
  }

  /// What each commit [range] holds changed, as one `git log` lists them,
  /// renames found as blame finds them (S224): the commits that changed
  /// each path, from the repository's top, the oldest first, a rename's
  /// paths at both ends; and each rename, from its path to the one it
  /// took, so a file's names over the range are known. A merge changed the
  /// files it holds unlike each of its parents, as its resolution writes
  /// lines blame gives it (dense combined): one that only brings in its
  /// other side's changes changed none.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({Map<String, List<String>> touched, List<(String, String)> renamed})>
  changedIn(String folder, String range) async {
    final out = await _out(folder, [
      'log',
      '--topo-order',
      '--reverse',
      '--format=%x1e%H',
      '--name-status',
      '-M',
      '--diff-merges=dense-combined',
      '-z',
      range,
    ]);
    final touched = <String, List<String>>{};
    final renamed = <(String, String)>[];
    // Each commit: its separator, its sha and a NUL, then a newline and
    // its changes, each a status and its path, or a rename's two, each
    // ended by a NUL; a merge's status a letter for each of its parents,
    // as `MM`, and its path alone.
    for (final record in out.split('\x1e')) {
      final [sha, ...fields] = record.split('\x00');
      if (sha.isEmpty) continue;
      void touch(String path) {
        final shas = touched[path] ??= [];
        if (shas.lastOrNull != sha) shas.add(sha);
      }

      for (var at = 0; at < fields.length; at++) {
        final status = fields[at].trim();
        if (status.isEmpty) continue;
        if (_combined.hasMatch(status)) {
          if (at + 1 >= fields.length) break;
          touch(fields[at + 1]);
          at += 1;
        } else if (status.startsWith('R') || status.startsWith('C')) {
          if (at + 2 >= fields.length) break;
          final (from, to) = (fields[at + 1], fields[at + 2]);
          touch(from);
          touch(to);
          if (status.startsWith('R')) renamed.add((from, to));
          at += 2;
        } else {
          if (at + 1 >= fields.length) break;
          touch(fields[at + 1]);
          at += 1;
        }
      }
    }
    return (touched: touched, renamed: renamed);
  }

  /// The paths, each from the repository's top, that any of [others] holds
  /// otherwise than [commit] does, or holds alone, or lacks: a rename's
  /// both (S625). One git for all of [others], and none for none.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> differing(
    String folder,
    String commit,
    Iterable<String> others,
  ) async {
    if (others.isEmpty) return const {};
    // Each line a commit, then the one it's read against, as its parent.
    final out = await _out(
      folder,
      [
        'diff-tree',
        '--stdin',
        '-r',
        '--no-commit-id',
        '--no-renames',
        '--name-only',
        '-z',
      ],
      input: utf8.encode(
        [for (final other in others) '$commit $other\n'].join(),
      ),
    );
    return {
      for (final path in out.split('\x00'))
        if (path.isNotEmpty) path,
    };
  }

  /// The commit each line of [path] at the end of [range] came from, by
  /// its number there, as [blameOf] gives it; with [reverse], each line of
  /// [path] at the range's start, by the last commit it was in; with
  /// [lines], those alone. Empty when git can't blame it. Ended by
  /// [stop].
  Future<Map<int, String>> blame(
    String folder,
    String range,
    String path, {
    bool reverse = false,
    ({int first, int last})? lines,
    Future<void>? stop,
  }) async =>
      (await blameOf(
        folder,
        path,
        at: range,
        reverse: reverse,
        lines: lines,
        stop: stop,
      ))?.lines ??
      const {};

  /// The sha git's blame gives a line not committed yet.
  static const notCommittedSha = '0000000000000000000000000000000000000000';

  /// The blame of the file at [path], from [folder]'s repository's top, as
  /// `git blame --porcelain` gives it (S115, S199): at [at], a commit or
  /// the end of a range, else of [contents], its bytes as they stand, over
  /// the repository's HEAD, a line HEAD lacks [notCommittedSha]'s; with
  /// [reverse] and [lines], as [blame] says. Null when git can't blame it,
  /// as a file the repository doesn't hold. Ended by [stop].
  Future<GitBlame?> blameOf(
    String folder,
    String path, {
    String? at,
    List<int>? contents,
    bool reverse = false,
    ({int first, int last})? lines,
    Future<void>? stop,
  }) => _blameOf(
    folder,
    path,
    at: at,
    contents: contents,
    reverse: reverse,
    lines: lines,
    stop: stop,
  );

  /// [blameOf], git run with [adding] in its environment.
  Future<GitBlame?> _blameOf(
    String folder,
    String path, {
    String? at,
    List<int>? contents,
    bool reverse = false,
    ({int first, int last})? lines,
    Map<String, String>? adding,
    Future<void>? stop,
  }) async {
    final result = await _run(
      folder,
      [
        'blame',
        '--porcelain',
        if (reverse) '--reverse',
        if (lines != null) '-L${lines.first},${lines.last}',
        if (contents != null) ...['--contents', '-'],
        ?at,
        '--',
        path,
      ],
      adding: adding,
      input: contents,
      stop: stop,
    );
    if (result.exitCode != 0) return null;
    final shas = <int, String>{};
    final origins = <int, ({String path, int line})>{};
    final commits = <String, GitBlamed>{};
    // What each commit's first group says of it, as it comes.
    final said = <String, Map<String, String>>{};
    // Each commit's path, as its last group named it: git names it again
    // only where it changes.
    final pathOf = <String, String>{};
    String? sha;
    int? origin;
    int? number;
    for (final line in '${result.stdout}'.split('\n')) {
      if (line.startsWith('\t')) {
        if (sha != null && origin != null && number != null) {
          shas[number] = sha;
          origins[number] = (path: pathOf[sha] ?? path, line: origin);
        }
        continue;
      }
      if (_blameHead.firstMatch(line) case final match?) {
        sha = match.group(1);
        origin = int.parse(match.group(2)!);
        number = int.parse(match.group(3)!);
        continue;
      }
      if (sha != null && line.startsWith('filename ')) {
        pathOf[sha] = line.substring('filename '.length);
      }
      final space = line.indexOf(' ');
      if (sha != null && space > 0) {
        (said[sha] ??= {})[line.substring(0, space)] ??= line.substring(
          space + 1,
        );
      }
    }
    for (final MapEntry(key: sha, value: fields) in said.entries) {
      final time = int.tryParse(fields['author-time'] ?? '');
      commits[sha] = (
        author: fields['author'] ?? '',
        at: DateTime.fromMillisecondsSinceEpoch(
          (time ?? 0) * 1000,
          isUtc: true,
        ),
        subject: fields['summary'] ?? '',
      );
    }
    return (lines: shas, origins: origins, commits: commits);
  }

  static final _blameHead = RegExp(r'^([0-9a-f]{40}) (\d+) (\d+)(?: \d+)?$');

  /// The email you commit with in [folder], its `user.email` as git gives
  /// it there (S374), which tells a land you made from another's; null for
  /// none set.
  Future<String?> userEmail(String folder) async {
    final result = await _run(folder, ['config', '--get', 'user.email']);
    final email = '${result.stdout}'.trim();
    return result.exitCode == 0 && email.isNotEmpty ? email : null;
  }

  /// The name you commit with in [folder], its `user.name` as git gives it
  /// there, by which a PR's timeline tells your commits (S556); null for
  /// none set.
  Future<String?> userName(String folder) async {
    final result = await _run(folder, ['config', '--get', 'user.name']);
    final name = '${result.stdout}'.trim();
    return result.exitCode == 0 && name.isNotEmpty ? name : null;
  }

  /// The email each of [commits] names its author by, by its sha, as the
  /// commit holds it (S374): as `%ae` gives it, and GitHub's lists do,
  /// the folder's `.mailmap` aside, which a blame's `author-mail` follows.
  /// None when git can't read one of them.
  Future<Map<String, String>> authorEmailsOf(
    String folder,
    Iterable<String> commits,
  ) async {
    final asked = {...commits};
    if (asked.isEmpty) return const {};
    final result = await _run(folder, [
      'log',
      '--no-walk=unsorted',
      '--format=%H%x1f%ae',
      ...asked,
    ]);
    if (result.exitCode != 0) return const {};
    return {
      for (final line in '${result.stdout}'.split('\n'))
        if (line.split('\x1f') case [final sha, final email]) sha: email,
    };
  }

  /// The paths of the files the patch at [patch] changes, each from the
  /// top of [folder]'s repository, as git reads it (`git apply --numstat`):
  /// a renamed file's old and new ones. None for one git can't read, as a
  /// patch that's gone.
  Future<Set<String>> pathsOfPatch(String folder, String patch) async {
    final result = await _run(folder, ['apply', '--numstat', '-z', patch]);
    if (result.exitCode != 0) return const {};
    // Each file's counts and its path, a renamed one's path empty and its
    // old and new ones after it.
    final paths = <String>{};
    final fields = '${result.stdout}'.split('\x00');
    for (var at = 0; at < fields.length; at++) {
      final counted = fields[at].split('\t');
      if (counted.length < 3) continue;
      final named = counted.sublist(2).join('\t');
      if (named.isNotEmpty) {
        paths.add(named);
      } else if (at + 2 < fields.length) {
        paths.addAll([fields[at + 1], fields[at + 2]]);
        at += 2;
      }
    }
    return paths;
  }

  /// Which of [patches], applied in order over [commit]'s first parent,
  /// wrote each line of the file at [path] in [commit], by its number there
  /// (S199): the patch's place among them. A land of several units' patches
  /// is applied again so, each patch a commit of its own, as the land
  /// applied them (`git apply --cached`, in order), then blamed over that
  /// parent; a line none wrote isn't named. Its commits go in a scratch
  /// store, gone after: nothing is written in [folder]'s repository. Null
  /// when they can't be applied there, or don't give [commit]'s file again.
  Future<Map<int, int>?> linesByPatch(
    String folder,
    String commit,
    List<String> patches,
    String path,
  ) async {
    final parent = await commitOf(folder, '$commit^');
    if (parent == null || patches.isEmpty) return null;
    final scratch = await Directory.systemTemp.createTemp('ruddr-patches.');
    try {
      final store = '${scratch.path}/objects';
      final made = <String>[];
      var at = parent;
      for (final (index, patch) in patches.indexed) {
        at = await patched(
          folder,
          at,
          [patch],
          store: store,
          message: 'Patch ${index + 1}',
          author: 'Ruddr',
        );
        made.add(at);
      }
      final objects = (await _out(folder, [
        'rev-parse',
        '--path-format=absolute',
        '--git-path',
        'objects',
      ])).trim();
      final reading = {
        'GIT_OBJECT_DIRECTORY': store,
        'GIT_ALTERNATE_OBJECT_DIRECTORIES': objects,
      };
      // The file as applied again, and as the land wrote it.
      final ends = await _run(folder, [
        'rev-parse',
        '$at:$path',
        '$commit:$path',
      ], adding: reading);
      final blobs = '${ends.stdout}'.trim().split('\n');
      if (ends.exitCode != 0 ||
          blobs.length != 2 ||
          blobs.first != blobs.last) {
        return null;
      }
      final blamed = await _blameOf(
        folder,
        path,
        at: '$parent..$at',
        adding: reading,
      );
      if (blamed == null) return null;
      return {
        for (final MapEntry(key: line, value: sha) in blamed.lines.entries)
          if (made.indexOf(sha) case final index when index >= 0) line: index,
      };
    } on ReviewGitException {
      return null;
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// Which of [paths], each from the repository's top, [commit] holds with
  /// a line that [pattern], an extended regular expression, matches among
  /// their first [within] lines, as `git grep` finds them, binary files
  /// left out (S160); or, with no commit, which stand so in [folder] now, one
  /// in no repository too. On one thread: git reads a commit's files one at a
  /// time, however many threads search them (S868).
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> headedAt(
    String folder,
    String? commit,
    List<String> paths, {
    required String pattern,
    required int within,
  }) async {
    final prefix = commit == null ? '' : '$commit:';
    final headed = <String>{};
    // So many at a time that their arguments stay well within the system's
    // room for them.
    for (var start = 0; start < paths.length; start += _pathsAtOnce) {
      final result = await _run(folder, [
        'grep',
        '--threads=1',
        '--full-name',
        '--color=never',
        '-z',
        '-n',
        '-I',
        '-E',
        // The files of these paths, whatever git tracks of them.
        if (commit == null) '--no-index',
        '-e',
        pattern,
        ?commit,
        '--',
        for (final path in paths.skip(start).take(_pathsAtOnce))
          ':(top,literal)$path',
      ]);
      // 1 is none found.
      if (result.exitCode == 1) continue;
      if (result.exitCode != 0) {
        throw ReviewGitException('git grep: ${'${result.stderr}'.trim()}');
      }
      // Each line found: <commit>:<path>, or its path alone with none, NUL,
      // its number, NUL, its text.
      for (final line in '${result.stdout}'.split('\n')) {
        final parts = line.split('\x00');
        if (parts.length < 3 || !parts[0].startsWith(prefix)) continue;
        final number = int.tryParse(parts[1]);
        if (number != null && number <= within) {
          headed.add(parts[0].substring(prefix.length));
        }
      }
    }
    return headed;
  }

  /// Which of [paths], each from the repository's top, [commit]'s
  /// `.gitattributes` mark generated (S556), `linguist-generated` set or
  /// true, as `git check-attr` reads them there, all asked at once, given
  /// to git on its stdin, as GitHub sets such files apart in a PR's diff;
  /// none for a folder in no repository.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> attributedGenerated(
    String folder,
    String commit,
    List<String> paths,
  ) async {
    if (paths.isEmpty) return const {};
    final top = await _topOf(folder);
    if (top == null) return const {};
    final result = await _run(
      top,
      ['check-attr', '-z', '--stdin', '--source=$commit', 'linguist-generated'],
      input: _text.encode('${paths.join('\x00')}\x00'),
    );
    if (result.exitCode != 0) {
      throw ReviewGitException('git check-attr: ${'${result.stderr}'.trim()}');
    }
    // Each path's: its path, NUL, the attribute, NUL, its value, NUL.
    final fields = '${result.stdout}'.split('\x00');
    return {
      for (var at = 0; at + 2 < fields.length; at += 3)
        if (fields[at + 2] == 'set' || fields[at + 2] == 'true') fields[at],
    };
  }

  static const _pathsAtOnce = 2000;

  /// The blob of each file [commit] holds, by its path from the
  /// repository's top (S172), as [filesAt] lists them.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Map<String, String>> blobsAt(String folder, String commit) async =>
      (await filesAt(folder, commit)).blobs;

  /// The files [commit] holds: a submodule's commit and a folder are none.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<CommitFiles> filesAt(String folder, String commit) async {
    final blobs = <String, String>{};
    final links = <String>{};
    // Each entry: <mode> SP <type> SP <object> TAB <path>, NUL.
    for (final entry in (await _out(folder, [
      'ls-tree',
      '-r',
      '-z',
      '--full-tree',
      commit,
    ])).split('\x00')) {
      final tab = entry.indexOf('\t');
      if (tab < 0) continue;
      final fields = entry.substring(0, tab).split(' ');
      if (fields.length == 3 && fields[1] == 'blob') {
        final path = entry.substring(tab + 1);
        blobs[path] = fields[2];
        if (fields[0] == _linkMode) links.add(path);
      }
    }
    return (blobs: blobs, links: links);
  }

  /// What git lists a link as.
  static const _linkMode = '120000';

  /// The texts of [blobs] (S172), by their ids, read by the batches a
  /// review holds for [folder]'s repository (S205; [hold]), else together
  /// by one `git cat-file --batch` of their own, each as UTF-8, a
  /// malformed byte read as U+FFFD, as [show] reads one; one [folder]'s
  /// repository lacks, or that isn't a blob, is left out. A long one is
  /// left on the disk, read by a git of its own ([_longText]).
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<Map<String, BlobText>> blobTexts(
    String folder,
    List<String> blobs,
  ) async {
    if (blobs.isEmpty) return const {};
    return _reading(folder, (read) => _textsBy(folder, read, blobs));
  }

  /// The bytes of [blob], and how many they are: their count alone past [most].
  /// They're read as [blobTexts] reads a text; null for one [folder]'s
  /// repository lacks, or that isn't a blob.
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<BlobBytes?> blobBytes(
    String folder,
    String blob, {
    required int most,
  }) => _reading(folder, (read) async {
    try {
      return switch (await read(blob, most: most)) {
        (id: _, type: 'blob', :final bytes) => (
          size: bytes.length,
          bytes: bytes,
        ),
        _ => null,
      };
    } on GitBlobLong catch (long) {
      return (size: long.size, bytes: null);
    } on GitBatchException catch (error) {
      throw ReviewGitException(error.message);
    }
  });

  /// What [take] makes of the objects it reads, by the batches a review holds for
  /// [folder]'s repository, else by one of its own, for it alone.
  Future<T> _reading<T>(
    String folder,
    Future<T> Function(_ReadsObject read) take,
  ) async {
    final common = _commonOf[folder];
    final held = common == null ? null : _batches[common]?.batches;
    if (held != null) {
      try {
        return await take(held.read);
      } on GitBatchClosed {
        // Closed as it read: read by a batch of its own.
      }
    }
    final own = GitBatch(
      () => _runs.start(folder, ['cat-file', '--batch']),
    );
    try {
      return await take(own.read);
    } finally {
      await own.close();
    }
  }

  /// The texts of [blobs], each a blob's id in [folder]'s repository, as
  /// [read], a batch's, reads them, as [blobTexts] gives them.
  ///
  /// Throws [ReviewGitException] when it can't read them.
  Future<Map<String, BlobText>> _textsBy(
    String folder,
    _ReadsObject read,
    List<String> blobs,
  ) async {
    Future<BlobText?> textOf(String blob) async {
      try {
        return switch (await read(blob, most: longText)) {
          (id: _, type: 'blob', :final bytes) => BlobText(_text.decode(bytes)),
          _ => null,
        };
      } on GitBlobLong {
        return _longText(folder, blob);
      }
    }

    try {
      return {
        for (final blob in blobs)
          if (_fromId.hasMatch(blob) && !blob.contains('\n'))
            blob: ?await textOf(blob),
      };
    } on GitBatchException catch (error) {
      throw ReviewGitException(error.message);
    }
  }

  /// The text of [blob], a long one of [folder]'s repository (S835): git
  /// writes it to a file, so none of its bytes go by the server's loop, and
  /// it's read there ([BlobText.on]). The file is deleted at once, as it's
  /// held open, so none is left behind.
  ///
  /// Throws [ReviewGitException] when it can't be written, or read.
  Future<BlobText> _longText(String folder, String blob) async {
    try {
      final scratch = await Directory.systemTemp.createTemp('ruddr-blob.');
      try {
        final file = File('${scratch.path}/text');
        final written = await _runs.run(folder, [
          'cat-file',
          'blob',
          blob,
        ], into: file.path);
        if (written.exitCode != 0) {
          throw ReviewGitException(
            'git cat-file: ${'${written.stderr}'.trim()}',
          );
        }
        return await BlobText.on(file);
      } finally {
        await scratch.delete(recursive: true);
      }
    } on ProcessException catch (error) {
      throw ReviewGitException('git cat-file: ${error.message}');
    } on FileSystemException catch (error) {
      throw ReviewGitException('git cat-file: ${error.message}');
    }
  }

  /// [path]'s text at [commit]; null for a commit or file it lacks, and
  /// for a folder's path, whose listing `git show` would print.
  Future<String?> show(String folder, String commit, String path) => _byBatch(
    folder,
    '$commit:$path',
    (object) => object?.type == 'blob' ? _text.decode(object!.bytes) : null,
    () async {
      final result = await _run(folder, [
        'cat-file',
        'blob',
        '$commit:$path',
      ]);
      return result.exitCode == 0 ? '${result.stdout}' : null;
    },
  );

  /// The absolute path of [folder]'s repository's common git folder, where
  /// its refs are.
  Future<String> commonDirOf(String folder) async => (await _out(folder, [
    'rev-parse',
    '--path-format=absolute',
    '--git-common-dir',
  ])).trim();

  /// The full path of [folder]'s working tree's index (S130).
  Future<String> indexOf(String folder) async => (await _out(folder, [
    'rev-parse',
    '--path-format=absolute',
    '--git-path',
    'index',
  ])).trim();

  /// The paths [folder]'s working tree changes since commit [base], each
  /// from its top (S162): those git tracks that differ, and those it
  /// doesn't track and doesn't ignore.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> changedSince(String folder, String base) async => {
    for (final listed in [
      await _out(folder, ['diff', '--name-only', '-z', base]),
      await _out(folder, ['ls-files', '-z', '--others', '--exclude-standard']),
    ])
      for (final path in listed.split('\x00'))
        if (path.isNotEmpty) path,
  }.toList();

  /// Puts [folder]'s working tree back as [kept] holds it (S162): a
  /// commit [notCommitted] made of it over [head], in [store], or [head]
  /// itself. What git doesn't ignore and differs from it is written back
  /// from it, or removed where [kept] doesn't hold it; what git ignores
  /// stays. Neither the index nor the repository's objects are written.
  ///
  /// Throws [ReviewGitException] with what git said, or
  /// [FileSystemException] for a file that can't be removed.
  Future<void> putBack(
    String folder,
    String kept,
    String head, {
    required String store,
  }) async {
    final now = await notCommitted(folder, head, store: store) ?? head;
    if (now == kept) return;
    final listed = (await _out(folder, [
      'diff',
      '--name-status',
      '-z',
      '--no-renames',
      kept,
      now,
    ])).split('\x00');
    final restored = <String>[];
    for (var at = 0; at + 1 < listed.length; at += 2) {
      final (status, path) = (listed[at], listed[at + 1]);
      if (status == 'A') {
        await File('$folder/$path').delete();
      } else {
        restored.add(path);
      }
    }
    if (restored.isEmpty) return;
    await _out(
      folder,
      ['restore', '--source=$kept', '--worktree', '--', ...restored],
      // Each path as written, never a pattern.
      adding: {'GIT_LITERAL_PATHSPECS': '1'},
    );
  }

  /// How [folder], a working tree's top, stands now, to tell apart from how
  /// it stood (S736): its branch and its head, and each file that differs
  /// from them, staged or not, or that git doesn't track nor ignore, with
  /// its size and its times, as one `git status` names them, whatever
  /// wrote them. Two looks are the same only where nothing moved between
  /// them; one that moved may still hold the same words, as a file written
  /// again as it was, which a read of the folder tells ([notCommitted]).
  /// Nothing is written.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<String> lookAt(String folder) async {
    final listed = await _out(folder, [
      'status',
      '--porcelain=v2',
      '-z',
      '--branch',
      '--no-ahead-behind',
      '--no-renames',
      '--untracked-files=all',
      '--ignore-submodules=dirty',
    ]);
    // Off the server's own isolate: thousands of files are as many stats.
    return Isolate.run(() => _lookOf(folder, listed));
  }

  /// [lookAt]'s look at [folder], of what git's status [listed] there.
  static String _lookOf(String folder, String listed) {
    final look = StringBuffer();
    for (final record in listed.split('\x00')) {
      final fields = record.split(' ');
      // The fields before its path, by git's porcelain format, version 2.
      final before = switch (fields.first) {
        '1' => 8,
        'u' => 10,
        '?' => 1,
        _ => null,
      };
      if (before != null) {
        final file = FileStat.statSync(
          '$folder/${fields.skip(before).join(' ')}',
        );
        look.writeln(
          '$record ${file.size} ${file.modified.microsecondsSinceEpoch} '
          '${file.changed.microsecondsSinceEpoch}',
        );
      } else if (record.startsWith('# branch.oid ') ||
          record.startsWith('# branch.head ')) {
        look.writeln(record);
      }
    }
    return '${sha256.convert(utf8.encode('$look'))}';
  }

  /// When each of [paths] in [folder], a working tree's top, was last touched
  /// there, by its path, as the disk tells (S1001): written, moved there, or
  /// given another mode. One that's gone, or a link, by when the folder it was
  /// in, or the nearest above it still there, last gained or lost anything.
  /// Null for a folder, as a submodule is, whose own time tells nothing of
  /// what it holds.
  Future<Map<String, DateTime?>> touchedAt(String folder, Set<String> paths) =>
      // Off the server's own isolate, as [lookAt]'s.
      Isolate.run(
        () => {for (final path in paths) path: _touchedAt('$folder/$path')},
      );

  static DateTime? _touchedAt(String path) {
    switch (FileSystemEntity.typeSync(path, followLinks: false)) {
      case FileSystemEntityType.directory:
        return null;
      case FileSystemEntityType.file:
        final file = FileStat.statSync(path);
        // Its status' time, which a file moved or copied with its old date
        // has too; the later, for a disk that keeps none.
        return file.changed.isAfter(file.modified)
            ? file.changed
            : file.modified;
      default:
        var folder = File(path).parent;
        while (!folder.existsSync() && folder.path != folder.parent.path) {
          folder = folder.parent;
        }
        return FileStat.statSync(folder.path).modified;
    }
  }

  /// Whether [folder]'s working tree ignores [path], a path in it (S130),
  /// as its `.gitignore` files and its repository's exclude say.
  Future<bool> ignores(String folder, String path) async =>
      (await _run(folder, ['check-ignore', '-q', '--', path])).exitCode == 0;

  /// The folders of [top]'s working tree that hold no file git tracks and
  /// that it doesn't ignore (S148): empty ones, and ones holding only files
  /// it ignores or doesn't track, those git lists whole as untracked, each
  /// by its path from [top], the outermost of those nested. A repository
  /// or worktree in a folder of it is left out, as git leaves it.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> untrackedFoldersOf(String top) async => [
    for (final path in await untrackedPathsOf(top))
      if (path.length > 1 &&
          path.endsWith('/') &&
          FileSystemEntity.typeSync('$top/$path.git') ==
              FileSystemEntityType.notFound)
        path.substring(0, path.length - 1),
  ];

  /// What [top]'s working tree ignores (S163; machine.md, A worktree's
  /// parts): each folder git ignores whole, with `/` after it, and each
  /// file it ignores outside those, by its path from [top]. A repository
  /// or worktree in a folder of it is left out, as git leaves it.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> ignoredPathsOf(String top) =>
      _othersOf(top, ['--ignored', '--exclude-standard']);

  /// What [top]'s working tree holds that git neither tracks nor ignores
  /// (S148, S163): each folder it holds nothing git tracks in, whole, with
  /// `/` after it, and each file outside those, by its path from [top].
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> untrackedPathsOf(String top) =>
      _othersOf(top, ['--exclude-standard']);

  /// What `git ls-files --others --directory` lists of [top]'s working
  /// tree with [flags], each path by its path from [top], a folder with
  /// `/` after it.
  Future<List<String>> _othersOf(String top, List<String> flags) async {
    final listed = await _out(top, [
      'ls-files',
      '-z',
      '--others',
      ...flags,
      '--directory',
    ]);
    return [
      for (final path in listed.split('\x00'))
        if (path.isNotEmpty) path,
    ];
  }

  /// Which of [paths], each in [folder]'s working tree, it ignores, as
  /// [ignores] says of one, all asked at once (S148), given to git on its
  /// stdin.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> ignoredOf(String folder, List<String> paths) async {
    if (paths.isEmpty) return const {};
    const ask = ['check-ignore', '--stdin', '-z'];
    final read = await _run(
      folder,
      ask,
      input: _text.encode('${paths.join('\x00')}\x00'),
    );
    // 1 when it ignores none of them.
    if (read.exitCode != 1) _said(ask, read);
    return {
      for (final path in '${read.stdout}'.split('\x00'))
        if (path.isNotEmpty) path,
    };
  }

  /// Whether [top], a working tree's top, is in a folder the working tree
  /// around it ignores (S130), as a worktree made under `scratch/` with
  /// `scratch/` in its repository's `.gitignore` is: a review leaves it
  /// out, and Files folds it as a member's check (S132).
  Future<bool> inIgnored(String top) async {
    final cut = top.lastIndexOf('/');
    if (cut <= 0) return false;
    final around = await _topOf(top.substring(0, cut));
    if (around == null || !top.startsWith('$around/')) return false;
    return ignores(around, top.substring(around.length + 1));
  }

  /// The top of the working tree git finds around [folder], for git's own
  /// questions of one; null for a folder in no repository. Which one a chat
  /// works in is the projects' to say (ProjectService.repositoryIn; S845).
  Future<String?> _topOf(String folder) async {
    final result = await _run(folder, ['rev-parse', '--show-toplevel']);
    final top = '${result.stdout}'.trim();
    return result.exitCode == 0 && top.isNotEmpty ? top : null;
  }

  /// The worktrees of [folder]'s repository (S132; review.md, Round 3,
  /// Files), as `git worktree list` gives them, the main one first: each
  /// one's path, its branch, null for a detached HEAD, and its commit,
  /// null for none yet. A bare one, and one whose folder went (prunable),
  /// are left out.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<({String path, String? branch, String? head})>> worktreesOf(
    String folder,
  ) async {
    final out = _said(
      listsWorktrees,
      await WorktreeTurns.here.list(
        folder,
        () => _run(folder, listsWorktrees),
      ),
    );
    return [
      for (final worktree in worktreesListed(out))
        if (!worktree.bare && !worktree.gone)
          (path: worktree.path, branch: worktree.branch, head: worktree.head),
    ];
  }

  /// git's list of a repository's worktrees, as [worktreesListed] reads it.
  static const listsWorktrees = ['worktree', 'list', '--porcelain', '-z'];

  /// Every worktree [out] lists, what git printed for [listsWorktrees], in
  /// its order.
  static List<ListedWorktree> worktreesListed(String out) {
    final worktrees = <ListedWorktree>[];
    String? path;
    String? branch;
    String? head;
    var bare = false;
    var gone = false;
    void take() {
      if (path case final path?) {
        worktrees.add((
          path: path,
          branch: branch,
          head: head,
          bare: bare,
          gone: gone,
        ));
      }
      path = branch = head = null;
      bare = gone = false;
    }

    for (final field in out.split('\x00')) {
      if (field.isEmpty) {
        take();
      } else if (field.startsWith('worktree ')) {
        path = field.substring('worktree '.length);
      } else if (field.startsWith('HEAD ')) {
        final sha = field.substring('HEAD '.length);
        head = RegExp(r'^0+$').hasMatch(sha) ? null : sha;
      } else if (field.startsWith('branch ')) {
        final ref = field.substring('branch '.length);
        branch = ref.startsWith('refs/heads/')
            ? ref.substring('refs/heads/'.length)
            : ref;
      } else if (field == 'bare') {
        bare = true;
      } else if (field.startsWith('prunable')) {
        gone = true;
      }
    }
    take();
    return worktrees;
  }

  /// The files of [top]'s working tree that git doesn't ignore (S132):
  /// those it tracks, still there, and those it doesn't, each by its path
  /// from [top], once, in git's order. A repository or worktree in a
  /// folder of it is left out, as git leaves it.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> filesOf(String top) async {
    final listed = await _out(top, [
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
    ]);
    final gone = {
      for (final path in (await _out(top, [
        'ls-files',
        '-z',
        '--deleted',
      ])).split('\x00'))
        if (path.isNotEmpty) path,
    };
    final seen = <String>{};
    return [
      for (final path in listed.split('\x00'))
        if (path.isNotEmpty &&
            !path.endsWith('/') &&
            !gone.contains(path) &&
            seen.add(path))
          path,
    ];
  }

  /// The lines of [top]'s working tree's files that hold [words], case
  /// aside, as `git grep` finds them (S132): its tracked files' and those
  /// it doesn't track or ignore, binary ones left out; each line's file,
  /// from [top], its number from 1, and its text. At most [most], and
  /// whether more were there, the search stopped by its pid once they
  /// were. With [folder], [top] is a folder in no repository (S212),
  /// searched as it stands, every file but those under a dot-folder.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({List<({String path, int line, String text})> lines, bool more})>
  grep(
    String top,
    String words, {
    required int most,
    bool folder = false,
  }) async {
    final process = await _runs.start(top, [
      'grep',
      if (folder) '--no-index' else '--untracked',
      '-I',
      '-n',
      '-i',
      '-F',
      '--null',
      '-e',
      words,
      '--',
      if (folder) ':(exclude,glob)**/.*/**',
    ]);
    final said = process.stderr.transform(_text.decoder).join();
    final lines = <({String path, int line, String text})>[];
    var more = false;
    await for (final line
        in process.stdout
            .transform(_text.decoder)
            .transform(const LineSplitter())) {
      // Its file, NUL, its number, NUL, its text.
      final file = line.indexOf('\x00');
      final number = file < 0 ? -1 : line.indexOf('\x00', file + 1);
      if (number < 0) continue;
      if (lines.length == most) {
        more = true;
        break;
      }
      lines.add((
        path: line.substring(0, file),
        line: int.parse(line.substring(file + 1, number)),
        text: line.substring(number + 1),
      ));
    }
    if (more) process.kill();
    final code = await process.exitCode;
    final told = (await said).trim();
    // 1 is none found.
    if (!more && code != 0 && code != 1) {
      throw ReviewGitException(
        'git grep: ${told.isEmpty ? 'exit $code' : told}',
      );
    }
    return (lines: lines, more: more);
  }

  /// Makes [folder] an empty repository of its own, with nothing checked
  /// out, when it isn't one, its objects named in [objectFormat] when
  /// given, as `sha256`, else git's default. With [borrows], another
  /// repository's object folder, of that format, it reads that one's
  /// objects as its own (git's alternates), so a commit there needs no
  /// fetch, and nothing is written there (S283). No hook runs there
  /// ([letNoHookRun]).
  Future<void> init(
    String folder, {
    String? borrows,
    String? objectFormat,
  }) async {
    await Directory(folder).create(recursive: true);
    if (!await File('$folder/.git/HEAD').exists()) {
      await _out(folder, [
        'init',
        '-q',
        if (objectFormat != null) '--object-format=$objectFormat',
      ]);
    }
    await letNoHookRun(folder);
    if (borrows == null) return;
    final alternates = File('$folder/.git/objects/info/alternates');
    if (await alternates.exists() &&
        (await alternates.readAsLines()).contains(borrows)) {
      return;
    }
    await alternates.parent.create(recursive: true);
    await alternates.writeAsString('$borrows\n');
  }

  /// Has git run no hook in [folder], a repository of the server's own, nor in
  /// its worktrees (S961): your configuration may name yours by a path of each
  /// repository's, as `.hooks`, and there, those of a pull request's head are
  /// whoever wrote it. Nothing for a folder that's no repository.
  Future<void> letNoHookRun(String folder) async {
    final config = File('$folder/.git/config');
    if (!await config.exists() ||
        (await config.readAsString()).contains('hooksPath = /dev/null')) {
      return;
    }
    await _out(folder, ['config', 'core.hooksPath', '/dev/null']);
  }

  /// Whether [folder], a working tree, holds its head's files alone but for what
  /// git ignores: none changed, staged or added.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<bool> isClean(String folder) async => (await _out(folder, [
    'status',
    '--porcelain',
    '--untracked-files=normal',
  ])).isEmpty;

  /// Takes each file of its head's out of [folder], a working tree, which
  /// `git reset --hard` brings back, and leaves every other there, those git
  /// ignores among them. Returns whether it did: git takes nothing when a file
  /// isn't as its head has it.
  ///
  /// Throws [ReviewGitException] with what git said when it took only some.
  Future<bool> takeOut(String folder) async {
    final empty = (await _out(folder, [
      'hash-object',
      '-t',
      'tree',
      '--stdin',
    ], input: const [])).trim();
    // One whose time alone moved is as its head has it.
    await _run(folder, ['update-index', '-q', '--refresh']);
    final taking = ['read-tree', '-m', '-u', 'HEAD', empty];
    final took = await _run(folder, taking);
    if (took.exitCode != 0 &&
        (await _out(folder, ['ls-files', '--deleted'])).isEmpty) {
      return false;
    }
    _said(taking, took);
    return true;
  }

  /// Whether the commit [folder]'s HEAD is at is one that the server's own refs
  /// in its repository hold (`refs/ruddr/`).
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<bool> isAtFetched(String folder) async => (await _out(folder, [
    'rev-list',
    '--max-count=1',
    'HEAD',
    '--not',
    '--glob=refs/ruddr/*',
  ])).trim().isEmpty;

  /// Whether [folder]'s repository, one of the server's clones, holds a ref the
  /// server didn't make: a branch, a tag or a stash of somebody's.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<bool> hasOthersRefs(String folder) async => (await _out(
    folder,
    [
      'for-each-ref',
      '--format=%(refname)',
    ],
  )).split('\n').any((ref) => ref.isNotEmpty && !ref.startsWith('refs/ruddr/'));

  /// How many objects [folder]'s repository holds loose, a file each, and how
  /// many packs, one a fetch.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({int loose, int packs})> piecesIn(String folder) async {
    final counts = {
      for (final line in (await _out(folder, [
        'count-objects',
        '-v',
      ])).split('\n'))
        if (line.split(': ') case [final what, final count]) what: count,
    };
    return (
      loose: int.parse(counts['count']!),
      packs: int.parse(counts['packs']!),
    );
  }

  /// Packs what [folder]'s repository holds loose, and its small packs into one
  /// (S863), at one core: each object they hold is in it, one no ref reaches
  /// too, so nothing is lost, and what another repository lends it stays there.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<void> pack(String folder) => _out(folder, [
    ...['-c', 'pack.threads=1'],
    ...['repack', '-d', '-l', '-q', '--geometric=2'],
  ]);

  /// Packs what [store] holds loose, an object folder of the server's own
  /// ([notCommitted]), once that's [atLeast] objects (S863): by their names, as
  /// no ref reaches them, at one core. Each goes from where it was once its pack
  /// holds it, so whoever reads or writes there goes on meanwhile. Those named
  /// by sha256 stay as they are.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<void> packStore(String store, {required int atLeast}) async {
    final names = <String>[];
    if (!await Directory(store).exists()) return;
    await for (final part in Directory(store).list(followLinks: false)) {
      final two = part.path.substring(part.path.lastIndexOf('/') + 1);
      if (part is! Directory || two.length != 2) continue;
      await for (final object in part.list(followLinks: false)) {
        final rest = object.path.substring(object.path.lastIndexOf('/') + 1);
        if (rest.length == 38) names.add('$two$rest');
      }
    }
    if (names.length < atLeast) return;
    // Git packs from a repository: an empty one, whose objects are the store's.
    final scratch = await Directory.systemTemp.createTemp('ruddr-store.');
    try {
      await _out(scratch.path, ['init', '-q', '--bare']);
      await Directory('$store/pack').create(recursive: true);
      final of = {'GIT_OBJECT_DIRECTORY': store};
      await _out(
        scratch.path,
        ['-c', 'pack.threads=1', 'pack-objects', '-q', '$store/pack/pack'],
        adding: of,
        input: utf8.encode('${names.join('\n')}\n'),
      );
      await _out(scratch.path, ['prune-packed', '-q'], adding: of);
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// Fetches [refspecs] from [url] into [folder]'s repository, asking
  /// [gh] for GitHub's credentials, never a prompt. With [counted], it's told
  /// each count of the objects git received as git says it (S875).
  ///
  /// Git tidies nothing by itself after it, as it would past 50 packs: that
  /// drops, two weeks on, the commits a force push replaced, which their
  /// review's History shows and no ref holds. [pack] is what tidies there.
  Future<void> fetch(
    String folder,
    String url,
    List<String> refspecs, {
    required String gh,
    void Function(GitCount count)? counted,
  }) async {
    final fetch = [
      '-c',
      'credential.helper=',
      '-c',
      'credential.helper=!${shellWord(gh)} auth git-credential',
      // Git counts what it keeps in a pack, and never the few it would
      // unpack, however large they are.
      if (counted != null) ...['-c', 'fetch.unpackLimit=1'],
      ...['-c', 'gc.auto=0', '-c', 'maintenance.auto=false'],
      'fetch',
      '--progress',
      '--no-tags',
      '--no-write-fetch-head',
      url,
      ...refspecs,
    ];
    _said(
      fetch,
      await WorktreeTurns.here.fetch(
        folder,
        () => _runs.goesOut(
          folder,
          fetch,
          remote: url,
          said: counted == null
              ? null
              : (line) {
                  if (_receivedIn(line) case final count?) counted(count);
                },
        ),
      ),
    );
  }

  /// What [line] of git's progress says it received, as `Receiving objects:
  /// 45% (450/1000), 1.20 MiB | 2.00 MiB/s`; null for any other.
  static GitCount? _receivedIn(String line) {
    final found = _received.firstMatch(line);
    return found == null
        ? null
        : (done: int.parse(found[1]!), all: int.parse(found[2]!));
  }

  static final _received = RegExp(
    r'^Receiving objects: +\d+% \((\d+)/(\d+)\)',
  );

  Future<String> _out(
    String folder,
    List<String> args, {
    Map<String, String>? adding,
    List<int>? input,
    Future<void>? stop,
  }) async => _said(
    args,
    await _run(folder, args, adding: adding, input: input, stop: stop),
  );

  /// What [result], git's run of [args], printed.
  ///
  /// Throws [ReviewGitException] with what git said when it failed.
  static String _said(List<String> args, ProcessResult result) {
    if (result.exitCode != 0) {
      final words = '${result.stderr}'.trim();
      throw ReviewGitException(
        'git ${GitRuns.verbOf(args)}: '
        '${words.isEmpty ? 'exit ${result.exitCode}' : words}',
      );
    }
    return '${result.stdout}';
  }

  /// The commit of what [folder]'s working tree holds that [head], its
  /// branch's commit, doesn't (S130): every change git doesn't ignore,
  /// staged or not, files it doesn't track among them, as one commit
  /// over [head], its dates and author [head]'s, so the same working tree
  /// gives the same commit. Its objects are written in [store], an
  /// object folder of the server's own, the repository's objects read
  /// through it, and its index is a copy of the folder's: nothing is
  /// written in the repository. Null when the working tree holds nothing
  /// more. A reader of it reads [store] as an alternate
  /// (`GIT_ALTERNATE_OBJECT_DIRECTORIES`).
  ///
  /// Throws [ReviewGitException] with what git said.
  ///
  /// Given [paths], [folder]'s as [pathsOf] read them, they aren't read
  /// again (S205); [head]'s tree, dates and author are read by its batch
  /// when a review holds it.
  Future<String?> notCommitted(
    String folder,
    String head, {
    required String store,
    GitPaths? paths,
  }) async {
    final (index, objects) = switch (paths) {
      (:final index, :final objects, common: _) => (index, objects),
      null => await () async {
        final read = (await _out(folder, [
          'rev-parse',
          '--path-format=absolute',
          '--git-path',
          'index',
          '--git-path',
          'objects',
        ])).trim().split('\n');
        return (read.first, read.last);
      }(),
    };
    for (final made in ['info', 'pack']) {
      await Directory('$store/$made').create(recursive: true);
    }
    final copy = File('$store/../indexes/$pid-${_copies++}');
    await copy.parent.create(recursive: true);
    try {
      final writing = {
        'GIT_INDEX_FILE': copy.path,
        'GIT_OBJECT_DIRECTORY': store,
        'GIT_ALTERNATE_OBJECT_DIRECTORIES': objects,
      };
      final tree = await treeOfFolder(
        index: index,
        copy: copy,
        head: head,
        taking: '-A',
        run: (args) => _run(folder, [..._whole, ...args], adding: writing),
        must: (args) => _out(folder, [..._whole, ...args], adding: writing),
      );
      final headTree = await _byBatch(
        folder,
        '$head^{tree}',
        (object) => object?.id,
        () async => (await _out(folder, ['rev-parse', '$head^{tree}'])).trim(),
      );
      if (tree == headTree) return null;
      // As git's log gives them, its names in UTF-8.
      Future<List<String>> logged() async => (await _out(folder, [
        'log',
        '-1',
        '--format=%aI%x1f%cI%x1f%an%x1f%ae',
        head,
      ])).trim().split('\x1f');
      final when =
          await _byBatch<List<String>?>(
            folder,
            '$head^{commit}',
            (object) => switch ((
              _signedOf(object, 'author'),
              _signedOf(object, 'committer'),
            )) {
              // Its names in an encoding its header names, as ISO-8859-1:
              // as git's log gives them.
              _ when !_inUtf8(object) => null,
              // As git's own format gives a date: `<seconds> <zone>`.
              (final author?, final committer?) => [
                '${author.seconds} ${author.zone}',
                '${committer.seconds} ${committer.zone}',
                author.name,
                author.email,
              ],
              _ => throw ReviewGitException(
                'git cat-file: $head is no commit',
              ),
            },
            logged,
          ) ??
          await logged();
      return (await _out(
        folder,
        ['commit-tree', tree, '-p', head, '-m', 'Not committed'],
        adding: {
          ...writing,
          'GIT_AUTHOR_DATE': when[0],
          'GIT_COMMITTER_DATE': when[1],
          'GIT_AUTHOR_NAME': when[2],
          'GIT_AUTHOR_EMAIL': when[3],
          'GIT_COMMITTER_NAME': when[2],
          'GIT_COMMITTER_EMAIL': when[3],
        },
      )).trim();
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  }

  /// A commit in the server's [store] over [at], of [folder]'s
  /// repository, holding [at]'s files with [patches] applied in order,
  /// each three-way as a land applies it ([applyPatch], S298) (S131): a
  /// team's unit's round as its review reads it, with [message],
  /// written by [author], its member. Nothing is written in [folder]'s
  /// repository: its index is a scratch one, and its objects go in
  /// [store]. What [generators], its project's, write that it conflicts in
  /// is left as it was there (S759). [folder] is its working tree's top,
  /// which the patches' paths run from.
  ///
  /// Throws [ReviewGitException] with git's words, as for a patch that
  /// doesn't apply there.
  Future<String> patched(
    String folder,
    String at,
    List<String> patches, {
    List<LandGenerator> generators = const [],
    required String store,
    required String message,
    required String author,
  }) async {
    final copy = File('$store/../indexes/$pid-${_copies++}');
    await copy.parent.create(recursive: true);
    try {
      final writing = {
        ...await _writingIn(store, folder),
        'GIT_INDEX_FILE': copy.path,
      };
      await _out(folder, [..._whole, 'read-tree', at], adding: writing);
      for (final patch in patches) {
        try {
          // Each of its writes with the copy whole, as the rest (S283).
          // One that conflicts in nothing but its migration registry and
          // what its project's generators write, sorted, its own migration
          // as written (S496; S759), as its review's worktree for its code
          // reads it.
          await applyPatch(
            (args, {index}) => _run(
              folder,
              [..._whole, ...args],
              adding: {...writing, 'GIT_INDEX_FILE': ?index},
            ),
            patch,
            index: copy.path,
            cached: true,
            migrations: MigrationRemake.sort,
            generators: generators,
            remakes: _remakes.of(
              Directory(
                _commonOf[folder] ??= await commonDirOf(folder),
              ).parent.path,
            ),
          );
        } on PatchConflict catch (error) {
          throw ReviewGitException('git apply: ${error.message}');
        }
      }
      final tree = (await _out(folder, [
        ..._whole,
        'write-tree',
      ], adding: writing)).trim();
      return (await _out(
        folder,
        ['commit-tree', tree, '-p', at, '-m', message],
        adding: {
          ...writing,
          'GIT_AUTHOR_NAME': author,
          'GIT_AUTHOR_EMAIL': '',
          'GIT_COMMITTER_NAME': author,
          'GIT_COMMITTER_EMAIL': '',
        },
      )).trim();
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  }

  /// What has git write its objects in [store], an object folder of the server's
  /// own, made where it isn't, and read those of [folder]'s repository too.
  Future<Map<String, String>> _writingIn(String store, String folder) async {
    final objects = (await _out(folder, [
      'rev-parse',
      '--path-format=absolute',
      '--git-path',
      'objects',
    ])).trim();
    for (final made in ['info', 'pack']) {
      await Directory('$store/$made').create(recursive: true);
    }
    return {
      'GIT_OBJECT_DIRECTORY': store,
      'GIT_ALTERNATE_OBJECT_DIRECTORIES': objects,
    };
  }

  /// The index copies [notCommitted] and [patched] made, numbered.
  static var _copies = 0;

  /// What a write of one of those copies runs with: the copy whole, as a
  /// split index writes its shared part in the repository's git folder,
  /// where nothing is written (S283).
  static const _whole = ['-c', 'core.splitIndex=false'];

  /// Each file the diff from [from] to [to] changes, renames found, with
  /// its lines added and removed, a binary one's none: by its path at
  /// [to], and a renamed one's at [from]; only of [paths] when given,
  /// pathspecs as git takes them.
  Future<List<({String path, String? from, int added, int removed})>> numstat(
    String folder,
    String from,
    String to, {
    List<String>? paths,
  }) async {
    final out = await _out(folder, [
      'diff',
      '--numstat',
      '-z',
      '--find-renames',
      '--no-ext-diff',
      '--no-textconv',
      from,
      to,
      if (paths != null) ...['--', ...paths],
    ]);
    return _countsOf(out);
  }

  /// The files `git diff --numstat -z` lists in [out], as [numstat] gives
  /// them.
  static List<({String path, String? from, int added, int removed})> _countsOf(
    String out,
  ) {
    final parts = out.split('\x00');
    final files = <({String path, String? from, int added, int removed})>[];
    for (var at = 0; at < parts.length; at++) {
      final record = parts[at];
      if (record.isEmpty) continue;
      final fields = record.split('\t');
      if (fields.length < 3) continue;
      final added = int.tryParse(fields[0]) ?? 0;
      final removed = int.tryParse(fields[1]) ?? 0;
      if (fields[2].isEmpty && at + 2 < parts.length) {
        // A rename: its paths at both ends follow.
        files.add((
          path: parts[at + 2],
          from: parts[at + 1],
          added: added,
          removed: removed,
        ));
        at += 2;
      } else {
        files.add((
          path: fields[2],
          from: null,
          added: added,
          removed: removed,
        ));
      }
    }
    return files;
  }

  /// When [commit] was committed; null for one the repository lacks.
  Future<DateTime?> committedAt(String folder, String commit) => _byBatch(
    folder,
    '$commit^{commit}',
    (object) => switch (_signedOf(object, 'committer')) {
      (:final seconds, zone: _, name: _, email: _) =>
        DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
      null => null,
    },
    () async {
      final result = await _run(folder, ['log', '-1', '--format=%cI', commit]);
      if (result.exitCode != 0) return null;
      return DateTime.tryParse('${result.stdout}'.trim())?.toUtc();
    },
  );

  /// Who [object], a commit, names on its [line], `author` or
  /// `committer`, and when, as its header holds them:
  /// `<name> <<email>> <seconds> <zone>`; null for no commit.
  static ({String name, String email, int seconds, String zone})? _signedOf(
    GitObject? object,
    String line,
  ) {
    final match = switch (_headerOf(object, line)) {
      final signed? => _signed.firstMatch(signed),
      null => null,
    };
    if (match == null) return null;
    return (
      name: match[1]!,
      email: match[2]!,
      seconds: int.parse(match[3]!),
      zone: match[4]!,
    );
  }

  /// What [object], a commit, holds on its first header [name], as
  /// `author`'s; null for none, or no commit.
  static String? _headerOf(GitObject? object, String name) {
    if (object == null || object.type != 'commit') return null;
    for (final header in _text.decode(object.bytes).split('\n')) {
      // Its headers end at its first empty line, its message after.
      if (header.isEmpty) break;
      if (header.startsWith('$name ')) return header.substring(name.length + 1);
    }
    return null;
  }

  /// Whether [object]'s text, a commit's, is UTF-8, as a commit is unless
  /// its `encoding` header names another, as git tells them.
  static bool _inUtf8(GitObject? object) =>
      switch (_headerOf(object, 'encoding')?.toLowerCase()) {
        null || 'utf-8' || 'utf8' => true,
        _ => false,
      };

  static final _signed = RegExp(r'^(.*) <([^>]*)> (-?[0-9]+) ([+-][0-9]{4})$');

  /// Writes [commit]'s files, as `git archive` gives them, into the folder
  /// [into], made for them (S116): nothing is written in [folder]'s
  /// repository.
  ///
  /// Throws [ReviewGitException] with what git or tar said, or that the two
  /// took more than [staysWithin].
  Future<void> exportTo(String folder, String commit, String into) async {
    await Directory(into).create(recursive: true);
    final archive = await _runs.start(folder, [
      'archive',
      '--format=tar',
      commit,
    ]);
    final tar = await Process.start('tar', ['-x', '-C', into]);
    final said = [
      archive.stderr.transform(_text.decoder).join(),
      tar.stderr.transform(_text.decoder).join(),
    ];
    unawaited(tar.stdout.drain<void>());
    final int archived;
    final int extracted;
    try {
      (archived, extracted) = await endedWithin(
        tar,
        staysWithin,
        () async {
          try {
            await archive.stdout.pipe(tar.stdin);
          } on Object {
            // tar ended before the archive did: its exit says why.
            archive.kill();
          }
          return (archive.exitCode, tar.exitCode).wait;
        },
        executable: 'tar',
      );
    } on TookTooLong catch (error) {
      await endProcess(archive);
      throw ReviewGitException('git archive: ${error.message}');
    }
    if (archived != 0 || extracted != 0) {
      final words = (await Future.wait(said)).join(' ').trim();
      throw ReviewGitException(
        'git archive: ${words.isEmpty ? 'exit $archived, tar $extracted' : words}',
      );
    }
  }

  /// Runs git with [args] in [folder], as [_run] does, giving what it
  /// prints to [take] as it comes, none of it held here, and none read on
  /// while [take] waits.
  ///
  /// Throws [ReviewGitException] with what git said, and
  /// [ReviewGitStopped] once [stop] stopped it.
  Future<void> _streamed(
    String folder,
    List<String> args,
    FutureOr<void> Function(List<int> bytes) take, {
    Future<void>? stop,
  }) async {
    final Process process;
    try {
      process = await _runs.start(folder, args);
    } on ProcessException catch (error) {
      throw ReviewGitException('git ${GitRuns.verbOf(args)}: ${error.message}');
    }
    unawaited(process.stdin.close());
    return _unlessStopped(process, args, stop, () async {
      final said = process.stderr.transform(_text.decoder).join();
      // Read no further while [take] waits (S606): git waits with it.
      await for (final bytes in process.stdout) {
        if (take(bytes) case final Future<void> taking) await taking;
      }
      final code = await process.exitCode;
      if (code != 0) {
        final words = (await said).trim();
        throw ReviewGitException(
          'git ${GitRuns.verbOf(args)}: ${words.isEmpty ? 'exit $code' : words}',
        );
      }
    }());
  }

  /// Runs git with [args] in [folder]: what it printed, and how it ended.
  /// Given [input], it's written to git's as it runs.
  ///
  /// Throws [ReviewGitStopped] once [stop] stopped it.
  Future<ProcessResult> _run(
    String folder,
    List<String> args, {
    Map<String, String>? adding,
    List<int>? input,
    Future<void>? stop,
  }) => _runs.run(
    folder,
    args,
    adding: adding,
    input: input == null ? null : Stream.value(input),
    stop: stop,
  );

  /// [read], what [process], the git [args] ran, gives, once it's done
  /// (S229). Once [stop] completes first, [ReviewGitStopped] is thrown at
  /// once, as no one waits for what git reads then, and git is ended by
  /// its pid as the server ends what it started ([endProcess]), SIGKILL
  /// after SIGTERM when it doesn't end on that.
  static Future<T> _unlessStopped<T>(
    Process process,
    List<String> args,
    Future<void>? stop,
    Future<T> read,
  ) {
    if (stop == null) return read;
    final done = Completer<T>();
    // What git reads after a stop, an answer or an error, is no one's.
    unawaited(
      read.then(
        (value) {
          if (!done.isCompleted) done.complete(value);
        },
        onError: (Object error, StackTrace stack) {
          if (!done.isCompleted) done.completeError(error, stack);
        },
      ),
    );
    unawaited(
      stop.then((_) {
        if (done.isCompleted) return;
        done.completeError(
          ReviewGitStopped('git ${GitRuns.verbOf(args)}: stopped'),
        );
        unawaited(endProcess(process));
      }),
    );
    return done.future;
  }
}
