part of 'decision_service.dart';

/// The server's own clones once nobody reviews in them (S863): a repository's
/// each, `reviews/github.com/<owner>/<repository>` for PRs and
/// `reviews/local/<key>/<repository>` for local branches checked out nowhere,
/// with a folder of its files for each of its reviews ([_HeadFolders]), which
/// takes nearly all of its room.
///
/// **Nothing goes but what git brings back.** Whose a file in a review's folder
/// is can't be told: preparing its packages writes there, and so do you, at the
/// same time. So nothing is ever removed as Ruddr's.
///
/// **One folder's states:**
///
///     needed ─► unneeded, since when its note holds ─► [after] that: at rest
///       ▲            │                                      │
///       └────────────┘ its review opens again               │
///       └────────── laid out again, as its review opens ◄───┘
///
/// - **Needed** while its review is open, neither closed nor dropped.
/// - **At rest** ([ReviewGit.takeOut]): its head's files are taken out of it,
///   and every other stays where it was, as `.dart_tool`, a few hundred KB, or
///   your `.env`. With none, the folder goes too. One with a file changed or
///   added, on a branch, or at a commit of yours isn't touched ([_isSpare]).
/// - **Laid out again**: its review is read from its clone at once, and its
///   files come back beside what stayed ([_HeadFolders.rest]; S875).
///
/// **A clone's:** needed while a review in it is open, or holds a draft, and
/// needed again by each fetch into it, a review's or the PRs list's
/// ([neededAgain]). [after] that it goes, unless it holds a folder still, or a
/// branch, a tag or a stash somebody made there. One whose review took a force
/// push stays for good: the commits that push replaced are nowhere else, and
/// History shows them. It's set aside in one step, in [_going], where no clone
/// is ever made, then removed. Its reviews bring their code in as new ones do,
/// told on its way ([ReviewService._awaitsCode]; S712).
///
/// What a stop leaves halfway, the next look ends. A clone that stays has its
/// loose objects and its small packs made one, once it holds [loose] of the
/// first or [packs] of the second, whatever no ref reaches among them, as git
/// never tidies there by itself ([ReviewGit.fetch]). The loose ones of the
/// server's own store of what the chats' folders didn't commit
/// ([ReviewService._store]) are packed so too.
///
/// It looks at one clone at a time, every [every], a step at a time: one folder
/// put at rest, or one clone removed or packed, each its own turn with a backup
/// and a land ([DiskTurns]), which wait for no more than it. The look ends where
/// one of them runs. A clone's line holds the look alone, which a review that
/// opens may wait for: a clone set aside is removed after it, and git packs
/// beside whatever fetches. No step waits for that line, which a fetch may hold
/// long.
final class _ClonesAtRest {
  _ClonesAtRest(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// How long what nothing needs stays.
  static const after = Duration(days: 30);

  static const every = Duration(hours: 1);

  /// How many loose objects a clone holds before they're packed.
  static const loose = 2000;

  /// How many packs a clone holds, one a fetch, before they're made one.
  static const packs = 20;

  /// Where a folder's note is, which says since when nothing needs it: beside a
  /// review's folder, and in a clone's own `.git`.
  static File _noteOf(String folder) => Directory('$folder/.git').existsSync()
      ? File('$folder/.git/ruddr-unneeded')
      : File('$folder.unneeded');

  /// Where what goes is set aside, each in a folder of its own: beside
  /// `github.com` and `local`, which hold every clone.
  Directory get _going => Directory('${_decisions.directory}/reviews/going');

  Timer? _timer;
  Future<void> _looks = Future.value();

  /// Looks at every clone from now on, the first time [every] from now, as the
  /// server's start has its own work.
  void start() {
    if (_decisions._closed) return;
    _timer = _decisions._timer(every, () {
      unawaited(look().whenComplete(start));
    });
  }

  /// Ends the looks, once the one under way did what it's at.
  Future<void> close() async {
    _timer?.cancel();
    await _looks;
  }

  /// Runs [step], unless the look is to end: whether it did.
  Future<bool> _took(Future<void> Function() step) async =>
      !_decisions._closed && await _decisions.disk.tidy(step);

  /// Looks at every clone now, after the look under way.
  Future<void> look() => _looks = _looks.then((_) async {
    try {
      // What a stop left set aside.
      if (!await _removed()) return;
      for (final kind in const ['github.com', 'local']) {
        final holders = await _in('${_decisions.directory}/reviews/$kind');
        for (final holder in holders) {
          for (final clone in await _in(holder)) {
            try {
              final looked = await _reviews._inClone(
                clone,
                () => _seeTo(clone),
              );
              if (!looked || !await _removed()) return;
              if (!await Directory(clone).exists()) continue;
              final pieces = await _reviews._clone.piecesIn(clone);
              if (pieces.loose < loose && pieces.packs < packs) continue;
              if (!await _took(() => _reviews._clone.pack(clone))) return;
            } on Object catch (error) {
              _decisions._log('$clone not seen to at rest: $error');
            }
          }
        }
      }
      await _took(
        () => _reviews._clone.packStore(_reviews._store, atLeast: loose),
      );
    } on Object catch (error) {
      _decisions._log('the reviews\' clones not seen to at rest: $error');
    }
  });

  /// The folders in [folder], by their paths.
  Future<List<String>> _in(String folder) async {
    final root = Directory(folder);
    if (!await root.exists()) return const [];
    return [
      await for (final entry in root.list(followLinks: false))
        if (entry is Directory) entry.path,
    ];
  }

  /// Removes what was set aside, one after another: whether nothing is left.
  Future<bool> _removed() async {
    for (final gone in await _in(_going.path)) {
      if (!await _took(() => Directory(gone).delete(recursive: true))) {
        return false;
      }
    }
    return true;
  }

  /// [folder], a review's or a clone, is needed again: what a look noted of it
  /// goes, and it stays [after] from the next.
  static void neededAgain(String folder) {
    final note = _noteOf(folder);
    if (note.existsSync()) note.deleteSync();
  }

  /// Puts at rest what [clone] holds that nothing needed for [after], or sets it
  /// aside: whether the look goes on.
  Future<bool> _seeTo(String clone) async {
    for (final folder in await _in('$clone/${ReviewWorktrees.folder}')) {
      final looked = await _took(() async {
        final goes = await _whenUnneeded(
          folder,
          isNeeded: () async =>
              !(_reviews._heads[folder]?.ended ?? true) ||
              _reviewsWhere((row) => row.worktree == folder).any(_isOpen),
          mayGo: () => _isSpare(folder),
          go: () async {
            await _reviews._heads.leave(folder);
            await _reviews._heads.rest(
              folder,
              (await _reviews._clone.commitOf(folder, 'HEAD'))!,
            );
          },
        );
        if (goes) await _rests(clone, folder);
      });
      if (!looked) return false;
    }
    return _took(
      () => _whenUnneeded(
        clone,
        isNeeded: () => _isCloneNeeded(clone),
        mayGo: () => _isSpareClone(clone),
        go: () async {
          for (final row in _reviewsWhere((row) => row.folder == clone)) {
            if (row.worktree == null) continue;
            _reviews._rows[row.pageId] = await _reviews._updated(
              row.copyWith(worktree: null),
              (t) => [t.worktree],
            );
          }
          await _going.create(recursive: true);
          final aside = await _going.createTemp();
          await Directory(clone).rename('${aside.path}/clone');
          _decisions._log('$clone went: nothing needed it for $after');
        },
      ),
    );
  }

  /// Takes out of [folder], [clone]'s, what git brings back, and the folder too
  /// once nothing else is in it.
  Future<void> _rests(String clone, String folder) async {
    final took = await _reviews._clone.takeOut(folder);
    neededAgain(folder);
    // Changed since it was looked at: it's as it was.
    if (!took) return _reviews._heads.leave(folder, forgets: true);
    final others = await Directory(folder)
        .list(followLinks: false)
        .where((entry) => !entry.path.endsWith('/.git'))
        .length;
    if (others == 0) {
      await _reviews._worktrees.removeAt(
        clone,
        folder.substring(folder.lastIndexOf('/') + 1),
        what: ReviewWorktrees.reviewOf(const []),
      );
      await _reviews._heads.leave(folder, forgets: true);
    }
    _decisions._log('$folder at rest: nothing needed it for $after');
  }

  /// Runs [go] once nothing needed [folder] for [after], [mayGo], asked then,
  /// letting it: whether it ran. Else what the folder is now, needed or not, is
  /// in its note.
  Future<bool> _whenUnneeded(
    String folder, {
    required Future<bool> Function() isNeeded,
    required Future<bool> Function() mayGo,
    required Future<void> Function() go,
  }) async {
    final note = _noteOf(folder);
    final now = _decisions._now().toUtc();
    final since = await note.exists()
        ? DateTime.tryParse((await note.readAsString()).trim())
        : null;
    if (since != null && now.difference(since) >= after && !await mayGo()) {
      return false;
    }
    // Within the decisions' writes, as a review opens again: it finds its code
    // there, or to be brought again, never half of each.
    return _decisions._write(() async {
      if (await isNeeded()) {
        if (since != null) await note.delete();
        return false;
      }
      if (since == null) {
        await note.writeAsString('${now.toIso8601String()}\n', flush: true);
        return false;
      }
      if (now.difference(since) < after) return false;
      await go();
      return true;
    });
  }

  List<Review> _reviewsWhere(bool Function(Review row) test) => [
    for (final row in _reviews._rows.values)
      if (test(row) && _reviews._pages._rows[row.pageId] != null) row,
  ];

  bool _isOpen(Review row) =>
      row.closed == null &&
      _reviews._pages._rows[row.pageId]?.droppedAt == null;

  /// Whether git brings back what [folder], a review's, holds but for what it
  /// ignores: its head's files, none changed or added, at a commit a review read
  /// or one fetched, on no branch. So is one that a look before began on.
  Future<bool> _isSpare(String folder) async {
    if (await _reviews._heads.isUnlaid(folder)) return true;
    final git = _reviews._clone;
    if (await git.branchOf(folder) != null) return false;
    final head = await git.commitOf(folder, 'HEAD');
    return (_reviewsWhere((row) => row.head == head).isNotEmpty ||
            await git.isAtFetched(folder)) &&
        await git.isClean(folder);
  }

  /// Whether [clone] holds nothing but what GitHub brings back: no folder left,
  /// no ref of anybody else's, and no other file.
  Future<bool> _isSpareClone(String clone) async {
    final folders = await _in('$clone/${ReviewWorktrees.folder}');
    if (folders.isNotEmpty) return false;
    await for (final entry in Directory(clone).list(followLinks: false)) {
      final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
      if (name != '.git' && name != ReviewWorktrees.folder) return false;
    }
    return !await _reviews._clone.hasOthersRefs(clone);
  }

  Future<bool> _isCloneNeeded(String clone) async {
    final its = _reviewsWhere((row) => row.folder == clone);
    if (its.any(_isOpen)) return true;
    for (final row in its) {
      final page = _reviews._pages._rows[row.pageId]!;
      if (page.droppedAt != null) continue;
      final thread = await _reviews._pages._threadOf(page);
      if (_PullGitHub.draftsIn(thread).isNotEmpty) return true;
    }
    final pages = {for (final row in its) row.pageId};
    if (pages.isEmpty) return false;
    final pushes = await _decisions.withSession(
      (session) => ReviewPush.db.count(
        session,
        where: (t) => t.pageId.inSet(pages),
      ),
    );
    return pushes > 0;
  }
}
