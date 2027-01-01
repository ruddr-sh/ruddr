part of 'decision_service.dart';

/// Which of a review's commits aren't on GitHub yet (S793; review.md,
/// *Commits as they land*): those of a chat's work's folders, or of a local
/// branch, that no branch there holds, by commit, as `git rev-list` tells
/// them, so a branch rewritten here lacks each commit it wrote anew. A PR's
/// own review is read from GitHub, and lacks none.
///
/// **What's on GitHub is what the repository keeps of it**: the branches of
/// each of its remotes that is GitHub's, as git last fetched or pushed them,
/// so nothing is asked of GitHub. A branch not there itself ([_keptOf]), as
/// before its first push, says nothing.
///
/// **It turns by itself:** while a device views a review, what its commits
/// were counted by is followed ([follow]): the folders the repository keeps
/// those branches in ([_foldersOf]), as any of them may take a commit, and
/// its config, which says what the branch follows and names the remotes. One
/// that moves counts them again, and tells its state where that changed
/// ([_moved]).
final class _OnGitHub {
  _OnGitHub(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  ReviewGit get _git => _reviews._git;

  /// What's followed for each review a device views, by its page's id.
  final _follows = <int, Map<_CountedBy, RefFollow>>{};

  /// Each review's counts as what they're counted by moves, and its follows'
  /// starts and stops, one after another.
  final _following = KeyedSerial<int>('refs on GitHub');

  /// The reviews whose commits wait to be counted again.
  final _countQueued = <int>{};

  var _closed = false;

  bool _viewed(int pageId) => _reviews._viewers.containsKey(pageId);

  /// The commits of [read], review [pageId]'s, that GitHub lacks, by their
  /// keys, oldest first: counted once a read while a device views it, and
  /// again as a ref they were counted by moves; for one none views yet, as
  /// it opens, now, as none followed those refs meanwhile.
  Future<List<String>> lackedIn(int pageId, _ReadReview read) async {
    if (!_viewed(pageId)) read.lacked = null;
    final lacked = await (read.lacked ??= _count(pageId, read));
    if (_viewed(pageId)) follow(pageId);
    return lacked.commits;
  }

  Future<_Lacked> _count(int pageId, _ReadReview read) async {
    final since = DateTime.now();
    final lacked = <String>[];
    final by = <_CountedBy>{};
    final kind = _reviews._rows[pageId]?.source;
    if (kind == ReviewSource.branch || kind == ReviewSource.local) {
      for (final source in read.sources) {
        final own = [
          for (final commit in read.view.commits)
            if (commit.folder == source.key && !commit.uncommitted) commit.sha,
        ];
        if (own.isEmpty) continue;
        // A local branch checked out nowhere is read in the server's clone,
        // which has none of its repository's remotes.
        final folder = source.yours;
        try {
          final gitDir = await _git.commonDirOf(folder);
          final (:pushed, :remotes) = await _keptOf(folder, source);
          by.addAll([
            (gitDir: gitDir, path: '$gitDir/config', folder: false),
            for (final path in await _foldersOf(gitDir, remotes))
              (gitDir: gitDir, path: path, folder: true),
          ]);
          if (!pushed) continue;
          lacked.addAll(
            (await _git.notOnRemotes(
              folder,
              remotes,
              own,
            )).map(source.commitKey),
          );
        } on ReviewGitException catch (error) {
          _decisions._log(
            'review $pageId: what GitHub lacks of $folder not read: $error',
          );
        }
      }
    }
    return (commits: lacked, by: by, since: since);
  }

  /// The [remotes] of the repository at [folder] that are GitHub's, and
  /// whether [source]'s branch was [pushed] there, as the repository keeps
  /// it: by the remote branch it follows, or by the one of its name on any of
  /// them, as a push that sets no upstream leaves it following the one it was
  /// cut from. That one, any remote's default branch or its base, says
  /// nothing of it.
  Future<({bool pushed, List<String> remotes})> _keptOf(
    String folder,
    _Source source,
  ) async {
    final (:branch, :baseBranch) = (
      branch: source.branch,
      baseBranch: source.baseBranch,
    );
    final all = await _git.refsOf(folder);
    final followed = all.upstreamOf(branch);
    final bases = {
      ...all.defaultRefs(baseBranch),
      'refs/remotes/$baseBranch',
    };
    final remotes = [...?(await _remotesOf(folder))?.keys];
    final refs = {
      for (final name in remotes) ...[
        'refs/remotes/$name/$branch',
        if (followed != null &&
            followed.startsWith('refs/remotes/$name/') &&
            followed != 'refs/remotes/$name/$baseBranch' &&
            !bases.contains(followed))
          followed,
      ],
    };
    return (
      pushed: refs.any((ref) => all.commitOf(ref) != null),
      remotes: remotes,
    );
  }

  /// The remotes of the repository at [folder] that are GitHub's, each name with
  /// its repository there, as `owner/name`; null where git can't read them now.
  Future<Map<String, String>?> _remotesOf(String folder) async {
    const onGitHub = RepositoryMarks.onGitHub;
    final named = await _reviews._pages._repositories.remotesByName(folder);
    if (named == null) return null;
    return {
      for (final MapEntry(key: name, value: [address, ...]) in named.entries)
        if (address.startsWith(onGitHub))
          name: address.substring(onGitHub.length),
    };
  }

  /// [branch] of [repository] on GitHub, as [branchesOf] and a PR's head name one
  /// ([PullCopy.headBranch]; S1020): `owner/name:branch`, its repository in lower
  /// case, as GitHub takes it in any.
  static String branchOn(String repository, String branch) =>
      '${repository.toLowerCase()}:$branch';

  /// The branches on GitHub that [branch] of the repository at [folder] may be
  /// (S1020), each as [branchOn] names it: the one of its name that it follows
  /// there, else the one of its name in each remote that's GitHub's, as one not
  /// pushed yet, or pushed with no upstream set, tells no more of where it goes.
  /// None for a repository with no remote there. Nothing is asked of GitHub, and
  /// git reads what the repository's config says of it once each time that
  /// changed.
  Future<List<String>> branchesOf(String folder, String branch) async {
    final gitDir = (await _reviews._repositoryAt(folder))?.gitDir;
    if (gitDir == null) return const [];
    final stat = await FileStat.stat('$gitDir/config');
    final stamp = '${stat.modified.microsecondsSinceEpoch} ${stat.size}';
    var said = _said[gitDir];
    if (said == null || said.stamp != stamp) {
      final remotes = await _remotesOf(folder);
      if (remotes == null) return const [];
      final follows = (await _git.refsOf(folder)).upstreams;
      said = _said[gitDir] = (stamp: stamp, remotes: remotes, follows: follows);
    }
    final (stamp: _, :remotes, :follows) = said;
    final followed = [
      for (final name in remotes.keys)
        if (follows[branch] == 'refs/remotes/$name/$branch') name,
    ];
    return [
      for (final name in followed.isEmpty ? remotes.keys : followed)
        branchOn(remotes[name]!, branch),
    ];
  }

  /// What each repository's config says of its branches on GitHub, by its common
  /// git folder, as last read, with how the config stood then ([branchesOf]).
  final _said =
      <
        String,
        ({
          String stamp,
          Map<String, String> remotes,
          Map<String, String> follows,
        })
      >{};

  /// The folders the repository whose common git folder is [gitDir] keeps the
  /// branches of its [remotes] in, one of which moves as any of them does:
  /// each remote's, with those its branches' names make in it, as
  /// `refs/remotes/origin/feat`, or, while a remote's isn't there, as before
  /// its first fetch, the one it will come in. A repository that keeps its
  /// refs in a reftable has that one alone.
  static Future<Set<String>> _foldersOf(
    String gitDir,
    List<String> remotes,
  ) async {
    final tables = Directory('$gitDir/reftable');
    if (await tables.exists()) return {tables.path};
    final folders = <String>{};
    for (final remote in remotes) {
      final kept = Directory('$gitDir/refs/remotes/$remote');
      var at = kept;
      while (at.path != gitDir && !await at.exists()) {
        at = at.parent;
      }
      folders.add(at.path);
      if (at.path != kept.path) continue;
      // One that goes as it's listed moves the one it was in.
      final within = kept
          .list(recursive: true, followLinks: false)
          .handleError((_) {}, test: (error) => error is FileSystemException);
      await for (final entry in within) {
        if (entry is Directory) folders.add(entry.path);
      }
    }
    return folders;
  }

  /// Follows what review [pageId]'s commits were last counted by, while a
  /// device views it, and stops following the others: one that moves
  /// counts them again, one that moved since that count too.
  void follow(int pageId) => unawaited(
    _following
        .run(pageId, () async {
          final counted = _reviews._read[pageId]?.lacked;
          if (_closed || counted == null || !_viewed(pageId)) return;
          final (:by, :since, commits: _) = await counted;
          final held = _follows[pageId] ??= {};
          for (final gone in [
            for (final each in held.keys)
              if (!by.contains(each)) each,
          ]) {
            await held.remove(gone)!.stop();
          }
          final fresh = [
            for (final each in by)
              if (!held.containsKey(each)) each,
          ];
          var started = false;
          for (final kept in fresh) {
            held[kept] =
                await (kept.folder ? RefFollow.folder : RefFollow.file)(
                  path: kept.path,
                  every: _decisions.mainEvery,
                  moved: () {
                    if (started) _moved(pageId);
                  },
                  failed: (error) => _decisions._log(
                    'could not watch ${kept.path} for review $pageId: $error',
                  ),
                  watch: _decisions.folderWatch,
                );
          }
          started = true;
          for (final kept in fresh) {
            if (await ReviewService._writtenSince(
              [kept.path],
              kept.gitDir,
              since,
            )) {
              return _moved(pageId);
            }
          }
        })
        .catchError((Object error) {
          _decisions._log(
            'review $pageId: its refs on GitHub not followed: $error',
          );
        }),
  );

  /// What review [pageId]'s commits were counted by moved: they're counted
  /// again, once for all that moves meanwhile, as a fetch writes each of its
  /// branches in turn, and its state told where that changed.
  void _moved(int pageId) {
    if (_closed || !_countQueued.add(pageId)) return;
    unawaited(
      _following
          .run(pageId, () async {
            _countQueued.remove(pageId);
            final read = _reviews._read[pageId];
            if (_closed || read == null || !_viewed(pageId)) return;
            final before = read.lacked;
            final now = read.lacked = _count(pageId, read);
            final (had, has) = ((await before)?.commits, (await now).commits);
            if (_closed || !identical(_reviews._read[pageId], read)) return;
            if (had == null || !_IssueLists._sameList(had, has)) {
              return _reviews._stateMoved(pageId);
            }
            follow(pageId);
          })
          .catchError((Object error) {
            _decisions._log(
              'review $pageId: what GitHub lacks not counted again: $error',
            );
          }),
    );
  }

  /// No device views review [pageId] any more: its refs are followed no
  /// more, and the next to open it counts its commits again.
  void left(int pageId) => unawaited(
    _following.run(pageId, () async {
      if (!_viewed(pageId)) await _stop(pageId);
    }),
  );

  Future<void> _stop(int pageId) async {
    for (final ref in [...?_follows.remove(pageId)?.values]) {
      await ref.stop();
    }
  }

  Future<void> close() async {
    _closed = true;
    while (!_following.isIdle) {
      await _following.idle;
    }
    for (final pageId in [..._follows.keys]) {
      await _stop(pageId);
    }
  }
}

/// What a review's commits are counted by, at [path] in a repository's
/// common git folder, [gitDir]: a [folder] it keeps branches on GitHub in
/// ([_OnGitHub._foldersOf]), or its `config`.
typedef _CountedBy = ({String gitDir, String path, bool folder});

/// What GitHub lacks of a review, as it was counted ([_OnGitHub._count]):
/// the [commits], by their keys, what they were counted [by], and when that
/// was read.
typedef _Lacked = ({
  List<String> commits,
  Set<_CountedBy> by,
  DateTime since,
});
