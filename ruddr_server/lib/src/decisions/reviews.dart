part of 'decision_service.dart';

/// The reviews (S115; SPEC §27, D15; review.md, Built in Ruddr): Ruddr's
/// own, read from git and gh, no knot run.
///
/// A review is a page of its chat, of the review kind ([PageKind.review]):
/// no file and no versions, its thread the page's, so its notes on lines,
/// their threads, Send notes and Resolve go as every page's do, and its
/// agent answers with `ruddr note reply`. Its row ([Review]) says what it
/// reads: a chat's branch against its repository's default branch, read in
/// the chat's own folder, where nothing is written; or a PR, its head, base
/// and commits through gh ([GitHubClient]), its code fetched into a clone
/// the server keeps under its data directory, one per repository, as
/// `reviews/github.com/acme/rocket-sled`, with a worktree per review at
/// its head ([ReviewWorktrees.prepareAt]).
///
/// What it shows is read again from git each time its head moves, never
/// kept: each changed file with its changes, a hunk each, both ends' line
/// numbers on each line ([ReviewGit.diff]), and its commits, oldest first,
/// each line naming the commit that wrote it or removed it, by blame over
/// the review's commits ([ReviewGit.blame]), so a commit's changes are the
/// review's own it wrote lines in. Your marks are kept in the database by
/// each change's file and content ([ReviewMark]): a new head keeps marked
/// the changes it didn't touch, and those it touched lose theirs.
///
/// A branch's head is followed by a watch on its ref and its base
/// branch's ([RefFollow]), a PR's by reading it every
/// [DecisionService.pullEvery]; a new head adds its line to the chat,
/// `Commit <sha> <subject>`, and a new head or base has every device's
/// [get] take the review read again, in place.
///
/// Each review's reads and writes go one at a time ([_inReview]); none of
/// them waits inside the decisions' writes, which may wait for git.
final class ReviewService {
  ReviewService._(this._decisions);

  final DecisionService _decisions;

  /// The rows, by their pages' ids.
  final _rows = <int, Review>{};

  /// Each review as last read from git, by its page's id.
  final _read = <int, _ReadReview>{};

  /// Each review's work, one at a time, by its page's id.
  final _queues = <int, Future<void>>{};

  /// Each review's events, as [get] streams them.
  final _views = StreamController<({int pageId, ReviewEvent event})>.broadcast(
    sync: true,
  );

  /// The reviews whose head is followed, by their pages' ids: those their
  /// chats hold.
  final _follows = <int, _HeadFollow>{};

  /// The reviews whose state waits to be told again, by their pages' ids.
  final _stateQueued = <int>{};

  /// Each clone's git work, one at a time, by its folder.
  final _clones = <String, Future<void>>{};

  /// Whether each note's lines changed since its commit, by its page's id,
  /// then by `<note>@<head>`.
  final _changedSince = <int, Map<String, bool>>{};

  /// The commits each note is on ([_commitsOfNote]), by its page's id,
  /// then by `<note>@<base>..<its commit>`.
  final _noteCommits = <int, Map<String, Set<String>>>{};

  var _closed = false;

  late final _git = ReviewGit(
    git: _decisions.git,
    environment: _decisions.environment,
  );

  late final _worktrees = ReviewWorktrees(
    git: _decisions.git,
    environment: _decisions.environment,
  );

  PageService get _pages => _decisions.pages;

  /// How many files' blames run at once.
  static const _blamesAtOnce = 4;

  /// The most of a note's lines its watch line shows.
  static const _shownLines = 20;

  /// A PR's URL on GitHub: its owner, repository and number.
  static final _pullUrl = RegExp(
    r'^https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)/pull/'
    r'([1-9][0-9]*)(?:[/?#].*)?$',
  );

  /// Takes the rows kept, [rows], as the decisions' start reads them.
  void _take(List<Review> rows) {
    _rows
      ..clear()
      ..addEntries([for (final row in rows) MapEntry(row.pageId, row)]);
  }

  /// Follows the head of each review its chat holds, once the rows were
  /// read: each reads its head as it starts, as it may have moved while
  /// the server was stopped.
  void _start() {
    for (final pageId in _rows.keys.toList()) {
      if (_pages._rows[pageId]?.droppedAt == null) _follow(pageId);
    }
  }

  Future<void> _close() async {
    _closed = true;
    for (final follow in _follows.values) {
      await follow.stop();
    }
    _follows.clear();
    await _views.close();
  }

  /// Opens the review of chat [chatId]'s branch on it, as Review in its
  /// header does (`reviews.open`): its branch against its repository's
  /// default branch, read in its folder, once the branch has a commit
  /// beyond where it left it. One open already is the same review, brought
  /// back or moved to the chat as a page's open does. Returns its page.
  ///
  /// Throws [AgentException]: `notFound` for no such chat; `invalid` for a
  /// chat of no project, a folder in no repository or on no branch, the
  /// default branch itself, a branch with no commit beyond it, or a topic
  /// another page or review holds.
  Future<Page> openForChat(int chatId) async {
    await _decisions._read.future;
    final chat = await _decisions.withSession(
      (session) => Chat.db.findById(session, chatId),
    );
    if (chat == null || chat.deletedAt != null) {
      throw DecisionService._notFound('no chat $chatId');
    }
    final projectId = chat.projectId;
    if (projectId == null) {
      throw DecisionService._invalid('chat $chatId belongs to no project');
    }
    final opened = await _openBranch((
      chatId: chatId,
      projectId: projectId,
      folder: chat.cwd,
      member: chat.coordinatorChatId != null,
    ));
    return _pages._pageOf(projectId, opened.topic)!;
  }

  /// Opens a review on the caller's chat, as `ruddr review open` does: of
  /// the PR at [url], or of the caller's branch with none, as
  /// [openForChat]. Returns the CLI's line, as `review-picker · review`,
  /// with `· back` or `· moved here` as `ruddr page open` says them.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` as [openForChat], for a [url] of no PR, a server that
  /// reads no GitHub, or a PR gh or git can't read.
  Future<String> openFor(String token, String? url) async {
    final caller = await _decisions._callerOf(token);
    final pull = url?.trim() ?? '';
    final opened = pull.isEmpty
        ? await _openBranch(caller)
        : await _openPull(caller, pull);
    return opened.line;
  }

  /// Opens the review of [caller]'s branch, on its chat.
  Future<({String topic, String line})> _openBranch(_Caller caller) async {
    final top = await _git.topOf(caller.folder);
    if (top == null) {
      throw DecisionService._invalid(
        '${caller.folder} is in no git repository: a review reads one',
      );
    }
    final branch = await _git.branchOf(top);
    if (branch == null) {
      throw DecisionService._invalid(
        'your folder is on no branch: a review follows one',
      );
    }
    final baseBranch = await _git.defaultBranchOf(top);
    if (branch == baseBranch) {
      throw DecisionService._invalid(
        '$branch is your repository\'s default branch: a review is of a '
        'branch against it',
      );
    }
    final head = await _git.commitOf(top, 'refs/heads/$branch');
    final against = await _git.branchCommitOf(top, baseBranch);
    if (head == null || against == null) {
      throw DecisionService._invalid(
        'no $baseBranch to review $branch against',
      );
    }
    final base = await _git.mergeBase(top, against, head);
    if (base == null) {
      throw DecisionService._invalid(
        '$branch and $baseBranch share no commit',
      );
    }
    if (base == head) {
      throw DecisionService._invalid(
        '$branch has no commit beyond $baseBranch yet: a review opens once '
        'it has one',
      );
    }
    final common = await _git.commonDirOf(top);
    return _openOn(
      caller,
      'review-${_slugOf(branch)}',
      Review(
        pageId: 0,
        source: ReviewSource.branch,
        folder: top,
        branch: branch,
        baseBranch: baseBranch,
        base: base,
        head: head,
      ),
      same: (held) async =>
          held.source == ReviewSource.branch &&
          held.branch == branch &&
          await _inRepository(held.folder, common),
    );
  }

  /// Opens the review of the PR at [url] on [caller]'s chat: read through
  /// gh, its code fetched into the server's clone of its repository, and
  /// its worktree made at its head.
  Future<({String topic, String line})> _openPull(
    _Caller caller,
    String url,
  ) async {
    final address = _addressOf(url);
    if (address == null) {
      throw DecisionService._invalid(
        '"$url" is no PR\'s URL: one is '
        'https://github.com/<owner>/<repository>/pull/<number>',
      );
    }
    final pull = await _pullOf(address);
    final folder = _cloneOf(address);
    final topic = 'pr-${_slugOf(address.repository)}-${address.number}';
    final head = await _fetched(folder, pull);
    final base = await _git.mergeBase(folder, _baseRef(address), head);
    if (base == null) {
      throw DecisionService._invalid(
        '${address.url} shares no commit with ${pull.baseRef}',
      );
    }
    final worktree = await _inClone(
      folder,
      () => _worktrees.prepareAt(folder, 'review-$topic', head),
    );
    return _openOn(
      caller,
      topic,
      Review(
        pageId: 0,
        source: ReviewSource.pr,
        folder: folder,
        branch: pull.headRef,
        baseBranch: pull.baseRef,
        url: address.url,
        title: pull.title,
        worktree: worktree,
        base: base,
        head: head,
      ),
      same: (held) async => held.url == address.url,
    );
  }

  /// Opens [review] under [topic] on [caller]'s chat, as a page's open
  /// does ([PageService._openOrTake]): a new page and its row; else the
  /// topic's review, when [same] says it's this one, brought back or moved
  /// here, a branch's read in the caller's folder from then on. Its head is
  /// followed, and read once more.
  Future<({String topic, String line})> _openOn(
    _Caller caller,
    String topic,
    Review review, {
    required Future<bool> Function(Review held) same,
  }) async {
    await _decisions._read.future;
    // Read before the decisions' write, which never waits on git.
    final held = _pages._pageOf(caller.projectId, topic);
    final heldReview = held == null ? null : _rows[held.id];
    if (heldReview != null && !await same(heldReview)) {
      throw DecisionService._invalid(
        '$topic is another review\'s, of ${heldReview.url ?? heldReview.branch}: '
        'one topic has one page',
      );
    }
    final line = await _pages._openOrTake(
      caller,
      topic,
      fresh: () async {
        await _pages._openReview(
          caller,
          topic,
          beside: (inserted) async {
            _rows[inserted.id!] = await _decisions.withSession(
              (session) => Review.db.insertRow(
                session,
                review.copyWith(pageId: inserted.id!),
              ),
            );
          },
        );
        return '$topic · review';
      },
      check: (held) {
        final kept = _rows[held.id];
        if (held.kind != PageKind.review || kept == null) {
          throw DecisionService._invalid(
            '$topic\'s page is ${held.file}: one topic has one page',
          );
        }
        if (kept.source != review.source ||
            kept.url != review.url ||
            kept.branch != review.branch) {
          throw DecisionService._invalid(
            '$topic is another review\'s, of ${kept.url ?? kept.branch}: '
            'one topic has one page',
          );
        }
      },
      line: (_) => '$topic · review',
      taken: (page) async {
        final kept = _rows[page.id]!;
        if (kept.source == ReviewSource.branch &&
            kept.folder != review.folder) {
          _rows[page.id!] = await _updated(
            kept.copyWith(folder: review.folder),
            (t) => [t.folder],
          );
        }
      },
    );
    final page = _pages._pageOf(caller.projectId, topic)!;
    _follow(page.id!);
    return (topic: topic, line: line);
  }

  /// Review [pageId] as the app draws it, as `reviews.get` streams it: a
  /// snapshot first, its view and its state, then each new head, read
  /// again in place, and each move of its state: your marks, your Seen, and
  /// its notes and their threads. Taken among the review's work, so the
  /// snapshot and the events after it miss nothing and repeat nothing.
  ///
  /// The stream fails with [AgentException] `notFound` for no such review,
  /// or `invalid` for one git can't read.
  Stream<ReviewEvent> get(int pageId) {
    StreamSubscription<ReviewEvent>? changes;
    var cancelled = false;
    late final StreamController<ReviewEvent> controller;
    controller = StreamController<ReviewEvent>(
      onListen: () async {
        try {
          await _reviewOf(pageId);
          await _inReview(pageId, () async {
            final read = await _readOf(pageId);
            final snapshot = ReviewEvent(
              kind: ReviewEventKind.snapshot,
              view: read.view,
              state: await _stateOf(pageId),
            );
            if (cancelled) return;
            controller.add(snapshot);
            changes = _views.stream
                .where((told) => told.pageId == pageId)
                .map((told) => told.event)
                .listen(controller.add, onDone: controller.close);
          });
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Marks [changes] of review [pageId] reviewed, or with [marked] false
  /// takes their marks back, for every device, by their ids at its head.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a change its head doesn't have.
  Future<void> mark(
    int pageId,
    List<String> changes, {
    required bool marked,
  }) => _marking(pageId, marked, (read) {
    for (final change in changes) {
      if (!read.pathOf.containsKey(change)) {
        throw DecisionService._invalid('the review has no change $change');
      }
    }
    return changes;
  });

  /// Marks each change of [path] in review [pageId], as [mark] does.
  ///
  /// Throws [AgentException] as [mark] does, `invalid` for a file it
  /// doesn't change.
  Future<void> markFile(
    int pageId,
    String path, {
    required bool marked,
  }) => _marking(pageId, marked, (read) {
    final file = read.view.files.where((file) => file.path == path).firstOrNull;
    if (file == null) {
      throw DecisionService._invalid('the review changes no file $path');
    }
    return [for (final change in file.changes) change.id];
  });

  /// Marks each change of review [pageId] that commit [sha] wrote lines
  /// in, as [mark] does; [sha] may be its first 7 characters or more.
  ///
  /// Throws [AgentException] as [mark] does, `invalid` for a commit it
  /// doesn't have.
  Future<void> markCommit(
    int pageId,
    String sha, {
    required bool marked,
  }) => _marking(pageId, marked, (read) {
    final commit = read.view.commits
        .where(
          (commit) =>
              commit.sha == sha ||
              (sha.length >= 7 && commit.sha.startsWith(sha)),
        )
        .firstOrNull;
    if (commit == null) {
      throw DecisionService._invalid('the review has no commit $sha');
    }
    return commit.changes;
  });

  /// Marks the changes [changesOf] names, or with [marked] false takes
  /// their marks back, then tells every device the review's state.
  Future<void> _marking(
    int pageId,
    bool marked,
    List<String> Function(_ReadReview read) changesOf,
  ) async {
    await _reviewOf(pageId);
    await _inReview(pageId, () async {
      final read = await _readOf(pageId);
      final changes = changesOf(read);
      final now = _decisions._now().toUtc();
      await _decisions.withSession((session) async {
        if (marked) {
          await ReviewMark.db.insert(session, [
            for (final change in changes)
              ReviewMark(
                pageId: pageId,
                path: read.pathOf[change]!,
                change: change,
                markedAt: now,
              ),
          ], ignoreConflicts: true);
        } else if (changes.isNotEmpty) {
          await ReviewMark.db.deleteWhere(
            session,
            where: (t) =>
                t.pageId.equals(pageId) & t.change.inSet(changes.toSet()),
          );
        }
      });
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
    });
  }

  /// Seen on review [pageId]: its head is the one you last looked at, for
  /// every device, so what's since your review starts there.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<void> seen(int pageId) async {
    await _reviewOf(pageId);
    await _inReview(pageId, () async {
      final row = _rows[pageId]!;
      if (row.seenHead == row.head) return;
      _rows[pageId] = await _updated(
        row.copyWith(seenHead: row.head),
        (t) => [t.seenHead],
      );
      await _readOf(pageId);
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
    });
  }

  /// The entry's fields of a note on [path], review [page]'s lines at the
  /// commit [address] names, its head when null, as [PageService.note]
  /// keeps them: the file and lines as `lib/picker.dart:58-60`, or `:58`
  /// for one; those lines' text there, as `element`; the commit in full,
  /// as `address`.
  ///
  /// Throws [AgentException] `invalid` for a [path] of no file's lines, a
  /// commit the review's repository lacks, or lines its file doesn't have
  /// there.
  Future<Map<String, Object?>> _linesOf(
    Page page, {
    required String path,
    String? address,
  }) async {
    final review = _rows[page.id];
    if (review == null) {
      throw DecisionService._notFound('no review ${page.id}');
    }
    final named = fileLinesOf(path);
    if (named == null) {
      throw DecisionService._invalid(
        '"$path" names no lines: a review\'s note is on <file>:<first>-<last>, '
        'its first line before its last, as lib/src/sync_streams.dart:58-60',
      );
    }
    final (path: file, :first, :last) = named;
    final at = address == null || address.isEmpty ? review.head : address;
    final commit = await _git.commitOf(review.folder, at);
    if (commit == null) {
      throw DecisionService._invalid('the review has no commit $at');
    }
    final text = await _git.show(review.folder, commit, file);
    if (text == null) {
      throw DecisionService._invalid('$file isn\'t at ${_short(commit)}');
    }
    final lines = _linesIn(text);
    if (last > lines.length) {
      throw DecisionService._invalid(
        '$file has ${lines.length} lines at ${_short(commit)}',
      );
    }
    return {
      'path': first == last ? '$file:$first' : '$file:$first-$last',
      'element': lines.sublist(first - 1, last).join('\n'),
      'address': commit,
    };
  }

  /// [text]'s lines, its last newline ending its last line.
  static List<String> _linesIn(String text) {
    final lines = text.split('\n');
    if (text.endsWith('\n')) lines.removeLast();
    return lines;
  }

  /// [sha] as the CLI's lines print a commit: its first 7 characters.
  static String _short(String sha) =>
      sha.length > 7 ? sha.substring(0, 7) : sha;

  /// The lines a review's note [entry] is on, as its watch line shows them
  /// after its words: a line each, numbered, at most [_shownLines], then
  /// how many more; none for an entry with no lines.
  static String _linesShown(Map<String, Object?> entry) {
    final named = fileLinesOf('${entry['path'] ?? ''}');
    final text = entry['element'];
    if (named == null || text is! String) return '';
    final first = named.first;
    final lines = text.split('\n');
    return [
      '',
      for (final (at, line) in lines.take(_shownLines).indexed)
        '  ${first + at} | $line',
      if (lines.length > _shownLines)
        '  … ${lines.length - _shownLines} more lines',
    ].join('\n');
  }

  /// Review [pageId]'s thread moved: a note, a reply, a read or another
  /// entry came. Its state is told again, once for all that came meanwhile,
  /// to every device that follows it.
  void _threadMoved(int pageId) {
    if (_closed || !_views.hasListener || !_stateQueued.add(pageId)) return;
    unawaited(
      _inReview(pageId, () async {
        _stateQueued.remove(pageId);
        if (_read[pageId] == null || _rows[pageId] == null) return;
        _tell(
          pageId,
          ReviewEvent(
            kind: ReviewEventKind.state,
            state: await _stateOf(pageId),
          ),
        );
      }).catchError((Object error) {
        _decisions._log('could not tell review $pageId\'s state: $error');
      }),
    );
  }

  /// Follows review [pageId]'s head, unless it is followed already; either
  /// way, reads it now.
  void _follow(int pageId) {
    final row = _rows[pageId];
    if (_closed || row == null) return;
    if (_follows.containsKey(pageId)) return _moved(pageId);
    final follow = _follows[pageId] = _HeadFollow();
    if (row.source == ReviewSource.pr) {
      follow.timer = Timer.periodic(
        _decisions.pullEvery,
        (_) => _moved(pageId),
      );
      _moved(pageId);
      return;
    }
    unawaited(() async {
      try {
        final gitDir = await _git.commonDirOf(row.folder);
        // Its base branch's too, as main taking some of its commits moves
        // its base: the ref its base is read from ([ReviewGit.branchCommitOf]).
        final against =
            await _git.commitOf(row.folder, 'refs/heads/${row.baseBranch}') !=
                null
            ? 'refs/heads/${row.baseBranch}'
            : 'refs/remotes/origin/${row.baseBranch}';
        for (final ref in ['refs/heads/${row.branch}', against]) {
          final following = await RefFollow.start(
            gitDir: gitDir,
            ref: ref,
            every: _decisions.mainEvery,
            moved: () => _moved(pageId),
            failed: (error) => _decisions._log(
              'could not watch $ref for review $pageId: $error',
            ),
          );
          if (_follows[pageId] == follow && !_closed) {
            follow.refs.add(following);
          } else {
            await following.stop();
          }
        }
      } on Object catch (error) {
        _decisions._log(
          'could not follow ${row.branch} for review $pageId: $error',
        );
      }
    }());
  }

  /// Stops following review [pageId]'s head, as its agent dropped it.
  Future<void> _unfollow(int pageId) async => _follows.remove(pageId)?.stop();

  /// Review [pageId]'s head may have moved: read once, and once more for
  /// all that came during it.
  void _moved(int pageId) {
    final follow = _follows[pageId];
    if (follow == null || follow.queued) return;
    follow.queued = true;
    unawaited(
      _inReview(pageId, () async {
        follow.queued = false;
        await _readHead(pageId);
      }).catchError((Object error) {
        _decisions._log('could not read review $pageId\'s head: $error');
      }),
    );
  }

  /// Reads review [pageId]'s head and base, and takes them when either
  /// moved ([_headIs]): its branch's ref, and where it leaves its base
  /// branch, which main taking some of its commits moves; or its PR
  /// through gh, fetched, its base retargeted to another branch or moved
  /// under it.
  Future<void> _readHead(int pageId) async {
    final row = _rows[pageId];
    final page = _pages._rows[pageId];
    if (_closed || row == null || page == null || page.droppedAt != null) {
      return;
    }
    if (row.source == ReviewSource.pr) {
      final read = await _pullHead(row);
      if (read == null ||
          (read.head == row.head &&
              read.base == row.base &&
              read.baseBranch == row.baseBranch)) {
        return;
      }
      return _headIs(pageId, read.head, baseBranch: read.baseBranch);
    }
    final head = await _git.commitOf(row.folder, 'refs/heads/${row.branch}');
    if (head == null) return;
    final against = await _git.branchCommitOf(row.folder, row.baseBranch);
    final base =
        (against == null
            ? null
            : await _git.mergeBase(row.folder, against, head)) ??
        row.base;
    if (head == row.head && base == row.base) return;
    await _headIs(pageId, head);
  }

  /// Takes [head] as review [pageId]'s head, a PR's on [baseBranch] when
  /// given: its base read again, a PR's worktree moved to it, the review
  /// read again in place, the marks of changes it no longer has gone, and
  /// every device told; a new head's line in the chat, as
  /// `Commit <sha> <subject>`, and none when its base alone moved.
  Future<void> _headIs(int pageId, String head, {String? baseBranch}) async {
    final row = _rows[pageId]!;
    final against = row.source == ReviewSource.pr
        ? _baseRef(_addressOf(row.url!)!)
        : await _git.branchCommitOf(row.folder, row.baseBranch);
    final base =
        (against == null
            ? null
            : await _git.mergeBase(row.folder, against, head)) ??
        row.base;
    if (row.worktree != null && head != row.head) {
      final page = _pages._rows[pageId]!;
      await _inClone(
        row.folder,
        () => _worktrees.prepareAt(row.folder, 'review-${page.topic}', head),
      );
    }
    final moved = _rows[pageId] = await _updated(
      row.copyWith(
        head: head,
        base: base,
        baseBranch: baseBranch ?? row.baseBranch,
      ),
      (t) => [t.head, t.base, t.baseBranch],
    );
    final read = _read[pageId] = await _compute(moved);
    await _decisions.withSession(
      (session) => ReviewMark.db.deleteWhere(
        session,
        where: (t) =>
            t.pageId.equals(pageId) &
            t.change.notInSet(read.pathOf.keys.toSet()),
      ),
    );
    if (head != row.head) {
      final subject =
          read.view.commits
              .where((commit) => commit.sha == head)
              .firstOrNull
              ?.subject ??
          await _git.subjectOf(row.folder, head);
      await _decisions._write(() async {
        final page = _pages._rows[pageId];
        if (page != null && page.droppedAt == null) {
          await _pages._addCommit(page, head, subject);
        }
      });
    }
    _tell(
      pageId,
      ReviewEvent(
        kind: ReviewEventKind.head,
        view: read.view,
        state: await _stateOf(pageId),
      ),
    );
  }

  /// Review [pageId]'s row, once the rows kept were read.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<Review> _reviewOf(int pageId) async {
    await _decisions._read.future;
    final row = _rows[pageId];
    if (row == null) throw DecisionService._notFound('no review $pageId');
    return row;
  }

  /// Review [pageId] as last read, read now when it wasn't since the
  /// server started.
  Future<_ReadReview> _readOf(int pageId) async =>
      _read[pageId] ??= await _compute(_rows[pageId]!);

  /// [row]'s review read from git: its files and their changes, each line
  /// with the commit that wrote or removed it, and its commits.
  ///
  /// Throws [AgentException] `invalid` when git can't read it.
  Future<_ReadReview> _compute(Review row) async {
    final folder = row.folder;
    final List<DiffFile> files;
    final List<GitCommit> commits;
    try {
      files = await _git.diff(folder, row.base, row.head);
      // A PR's as gh lists them, with its authors' names there, those
      // base..head holds alone: a list from before its base moved keeps
      // commits the base took.
      final told = {
        if (row.source == ReviewSource.pr)
          for (final commit in await _pullCommits(row) ?? const <GitCommit>[])
            commit.sha: commit,
      };
      commits = [
        for (final commit in await _git.commits(folder, row.base, row.head))
          told[commit.sha] ?? commit,
      ];
    } on ReviewGitException catch (error) {
      throw DecisionService._invalid('the review can\'t be read: $error');
    }
    final shas = {for (final commit in commits) commit.sha};
    // A removed line's commit is the one after the last it was in.
    final childOf = <String, String>{};
    for (final commit in commits) {
      for (final parent in commit.parents) {
        childOf.putIfAbsent(parent, () => commit.sha);
      }
    }
    final range = '${row.base}..${row.head}';
    final blamed = <_Blamed>[];
    for (var start = 0; start < files.length; start += _blamesAtOnce) {
      blamed.addAll(
        await Future.wait([
          for (final file in files.skip(start).take(_blamesAtOnce))
            _blameOf(folder, range, file, shas, childOf),
        ]),
      );
    }
    final reviewFiles = <ReviewFile>[];
    final pathOf = <String, String>{};
    for (final (index, file) in files.indexed) {
      final ids = changeIdsOf(
        file,
        lines: hasAlikeChanges(file)
            ? _linesIn(
                await _git.show(
                      folder,
                      file.status == 'D' ? row.base : row.head,
                      file.path,
                    ) ??
                    '',
              )
            : null,
      );
      final blame = blamed[index];
      final changes = <ReviewChange>[];
      if (file.hunks.isEmpty) {
        changes.add(
          ReviewChange(
            id: ids.single,
            oldStart: 0,
            oldCount: 0,
            newStart: 0,
            newCount: 0,
            lines: const [],
            commits: blame.touching,
          ),
        );
      }
      for (final (at, hunk) in file.hunks.indexed) {
        final lines = [
          for (final line in hunk.lines)
            ReviewLine(
              kind: line.kind,
              oldLine: line.oldLine,
              newLine: line.newLine,
              text: line.text,
              commit: switch (line.kind) {
                ReviewLineKind.added => blame.added[line.newLine],
                ReviewLineKind.removed => blame.removed[line.oldLine],
                _ => null,
              },
            ),
        ];
        final by = {for (final line in lines) ?line.commit};
        changes.add(
          ReviewChange(
            id: ids[at],
            oldStart: hunk.oldStart,
            oldCount: hunk.oldCount,
            newStart: hunk.newStart,
            newCount: hunk.newCount,
            lines: lines,
            commits: [
              for (final commit in commits)
                if (by.contains(commit.sha)) commit.sha,
            ],
          ),
        );
      }
      for (final change in changes) {
        pathOf[change.id] = file.path;
      }
      reviewFiles.add(
        ReviewFile(
          path: file.path,
          status: switch (file.status) {
            'A' || 'C' => ReviewFileStatus.added,
            'D' => ReviewFileStatus.removed,
            'R' => ReviewFileStatus.renamed,
            _ => ReviewFileStatus.changed,
          },
          from: file.status == 'R' ? file.from : null,
          generated: isGenerated(file.path),
          binary: file.binary,
          changes: changes,
        ),
      );
    }
    return _ReadReview(
      view: ReviewView(
        pageId: row.pageId,
        source: row.source,
        url: row.url,
        title: row.title,
        branch: row.branch,
        baseBranch: row.baseBranch,
        base: row.base,
        head: row.head,
        files: reviewFiles,
        commits: [
          for (final commit in commits)
            ReviewCommit(
              sha: commit.sha,
              subject: commit.subject,
              author: commit.author,
              at: commit.at,
              files: [
                for (final file in reviewFiles)
                  if (file.changes.any(
                    (change) => change.commits.contains(commit.sha),
                  ))
                    file.path,
              ],
              changes: [
                for (final file in reviewFiles)
                  for (final change in file.changes)
                    if (change.commits.contains(commit.sha)) change.id,
              ],
            ),
        ],
      ),
      pathOf: pathOf,
    );
  }

  /// Which of [shas] wrote [file]'s lines over [range]: its added lines' by
  /// their numbers at the head, by blame; its removed lines' by their
  /// numbers at the base, the commit after the last each was in, by
  /// blame in reverse; a file with no lines', the commits that changed it.
  Future<_Blamed> _blameOf(
    String folder,
    String range,
    DiffFile file,
    Set<String> shas,
    Map<String, String> childOf,
  ) async {
    if (file.hunks.isEmpty) {
      return (
        added: const <int, String>{},
        removed: const <int, String>{},
        touching: await _git.touching(folder, range, [
          file.path,
          ?file.from,
        ], shas),
      );
    }
    bool has(ReviewLineKind kind) =>
        file.hunks.any((hunk) => hunk.lines.any((line) => line.kind == kind));
    final added = <int, String>{};
    if (has(ReviewLineKind.added)) {
      for (final MapEntry(key: line, value: sha) in (await _git.blame(
        folder,
        range,
        file.path,
      )).entries) {
        if (shas.contains(sha)) added[line] = sha;
      }
    }
    final removed = <int, String>{};
    if (has(ReviewLineKind.removed)) {
      for (final MapEntry(key: line, value: last) in (await _git.blame(
        folder,
        range,
        file.from ?? file.path,
        reverse: true,
      )).entries) {
        if (childOf[last] case final child? when shas.contains(child)) {
          removed[line] = child;
        }
      }
    }
    return (added: added, removed: removed, touching: const <String>[]);
  }

  /// Review [pageId]'s state now: your marks on its changes at its head,
  /// the commits since your review, its notes whose lines changed since
  /// their commits, and each file's and commit's group.
  Future<ReviewState> _stateOf(int pageId) async {
    final row = _rows[pageId]!;
    final read = _read[pageId]!;
    final page = _pages._rows[pageId]!;
    final kept = await _decisions.withSession(
      (session) =>
          ReviewMark.db.find(session, where: (t) => t.pageId.equals(pageId)),
    );
    final marked = {
      for (final mark in kept)
        if (read.pathOf.containsKey(mark.change)) mark.change,
    };
    final thread = await _pages._threadOf(page);
    final notes = _notesIn(thread);
    final unread = PageService._unreadIn(thread, page).toSet();
    final waiting = [
      for (final note in notes)
        if (unread.contains(note.id) && _agentSaidLast(thread, note.id)) note,
    ];
    final commits = [for (final commit in read.view.commits) commit.sha];
    final waitingOn = {
      for (final note in waiting)
        ...await _commitsOfNote(pageId, row, read, note, commits.toSet()),
    };
    final since = row.seenHead == null
        ? const <String>[]
        : await _git.notIn(row.folder, row.seenHead!, commits);
    ReviewGroup groupOf(List<String> changes, bool waits) => waits
        ? ReviewGroup.waitingOnYou
        : changes.any((change) => !marked.contains(change))
        ? ReviewGroup.toReview
        : ReviewGroup.reviewed;
    return ReviewState(
      pageId: pageId,
      head: row.head,
      seenHead: row.seenHead,
      marked: [
        for (final file in read.view.files)
          for (final change in file.changes)
            if (marked.contains(change.id)) change.id,
      ],
      since: since,
      files: [
        for (final file in read.view.files)
          if ([for (final change in file.changes) change.id] case final changes)
            ReviewRow(
              key: file.path,
              group: groupOf(
                changes,
                waiting.any(
                  (note) => note.file == file.path || note.file == file.from,
                ),
              ),
              changes: changes.length,
              marked: changes.where(marked.contains).length,
            ),
      ],
      commits: [
        for (final commit in read.view.commits)
          ReviewRow(
            key: commit.sha,
            group: groupOf(commit.changes, waitingOn.contains(commit.sha)),
            changes: commit.changes.length,
            marked: commit.changes.where(marked.contains).length,
          ),
      ],
      changed: await _changedIn(pageId, row, notes),
    );
  }

  /// The notes on lines of a review's [thread], those you deleted aside,
  /// in its order.
  static List<_LinesNote> _notesIn(List<Map<String, Object?>> thread) {
    final gone = PageService._deletedIn(thread);
    return [
      for (final entry in thread)
        if (entry case {
          'kind': 'note',
          'id': final String id,
          'path': final String path,
          'address': final String address,
        } when !gone.contains(id))
          if (fileLinesOf(path) case (
            path: final file,
            :final first,
            :final last,
          ))
            (
              id: id,
              file: file,
              first: first,
              last: last,
              address: address,
            ),
    ];
  }

  /// The commits of [shas], review [pageId]'s, that [note] is on: those
  /// that wrote its lines, as they were at its commit, by blame over the
  /// review's commits to it; for a note at the base, on lines the review
  /// removed, the commits that removed them ([_compute]).
  Future<Set<String>> _commitsOfNote(
    int pageId,
    Review row,
    _ReadReview read,
    _LinesNote note,
    Set<String> shas,
  ) async {
    if (note.address == row.base) {
      return {
        for (final file in read.view.files)
          if ((file.from ?? file.path) == note.file &&
              file.status != ReviewFileStatus.added)
            for (final change in file.changes)
              for (final line in change.lines)
                if (line.kind == ReviewLineKind.removed &&
                    line.oldLine! >= note.first &&
                    line.oldLine! <= note.last)
                  ?line.commit,
      };
    }
    final known = _noteCommits[pageId] ??= {};
    return known['${note.id}@${row.base}..${note.address}'] ??= {
      for (final sha in (await _git.blame(
        row.folder,
        '${row.base}..${note.address}',
        note.file,
        lines: (first: note.first, last: note.last),
      )).values)
        if (shas.contains(sha)) sha,
    };
  }

  /// Whether the last word in [note]'s thread, its note, your writes and
  /// its agent's replies, is its agent's.
  static bool _agentSaidLast(List<Map<String, Object?>> thread, String note) {
    final gone = PageService._deletedIn(thread);
    String? last;
    for (final entry in thread) {
      if (gone.contains(entry['id'])) continue;
      final kind = entry['kind'];
      if ((kind == 'note' && entry['id'] == note) ||
          ((kind == 'write' || kind == 'reply') && entry['note'] == note)) {
        last = kind as String;
      }
    }
    return last == 'reply';
  }

  /// The ids of [notes] whose lines [row]'s head changed since the commit
  /// each was written on: a change of the diff from it to the head, of the
  /// note's file, touches them, its removal or a move too. A note written
  /// on the head, or on the base, whose lines don't move, has none.
  Future<List<String>> _changedIn(
    int pageId,
    Review row,
    List<_LinesNote> notes,
  ) async {
    final known = _changedSince[pageId] ??= {};
    final changed = <String>[];
    for (final note in notes) {
      if (note.address == row.head || note.address == row.base) continue;
      final key = '${note.id}@${row.head}';
      final touched = known[key] ??= await _touches(row, note);
      if (touched) changed.add(note.id);
    }
    return changed;
  }

  /// Whether the diff from [note]'s commit to [row]'s head touches its
  /// lines; true for one git can't read.
  Future<bool> _touches(Review row, _LinesNote note) async {
    try {
      final files = await _git.diff(
        row.folder,
        note.address,
        row.head,
        paths: [note.file],
        context: 0,
      );
      for (final file in files) {
        if (file.status == 'D' || file.path != note.file) return true;
        for (final hunk in file.hunks) {
          final touches = hunk.oldCount == 0
              ? hunk.oldStart >= note.first && hunk.oldStart < note.last
              : hunk.oldStart <= note.last &&
                    hunk.oldStart + hunk.oldCount - 1 >= note.first;
          if (touches) return true;
        }
      }
      return false;
    } on ReviewGitException {
      return true;
    }
  }

  /// Tells [get]'s streams of review [pageId] [event].
  void _tell(int pageId, ReviewEvent event) {
    if (!_views.isClosed) _views.add((pageId: pageId, event: event));
  }

  /// Writes [row]'s [columns] and returns it.
  Future<Review> _updated(
    Review row,
    List<Column> Function(ReviewTable t) columns,
  ) => _decisions.withSession(
    (session) => Review.db.updateRow(session, row, columns: columns),
  );

  /// Runs [work] after review [pageId]'s work before it.
  Future<T> _inReview<T>(int pageId, Future<T> Function() work) {
    final done = (_queues[pageId] ?? Future<void>.value()).then((_) => work());
    _queues[pageId] = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// Runs [work] after the git work before it in the clone at [folder].
  Future<T> _inClone<T>(String folder, Future<T> Function() work) {
    final done = (_clones[folder] ?? Future<void>.value()).then((_) => work());
    _clones[folder] = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// Whether [folder] is in the repository whose common git folder is
  /// [common].
  Future<bool> _inRepository(String folder, String common) async {
    try {
      return await _git.commonDirOf(folder) == common;
    } on ReviewGitException {
      return false;
    }
  }

  /// [name] as a topic's words: lowercase letters and digits, each run of
  /// anything else one `-`, as `feature-picker-2` for `feature/Picker_2`.
  static String _slugOf(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'branch' : slug;
  }

  /// The PR [url] names, as GitHub's URL of it; null for no PR's URL.
  static _PullAddress? _addressOf(String url) {
    final match = _pullUrl.firstMatch(url.trim());
    if (match == null) return null;
    final (owner, repository, number) = (
      match.group(1)!,
      match.group(2)!,
      int.parse(match.group(3)!),
    );
    return (
      owner: owner,
      repository: repository,
      number: number,
      url: 'https://github.com/$owner/$repository/pull/$number',
    );
  }

  /// The folder of the server's clone of [address]'s repository.
  String _cloneOf(_PullAddress address) =>
      '${_decisions.directory}/reviews/github.com/'
      '${address.owner.toLowerCase()}/${address.repository.toLowerCase()}';

  /// The ref the clone keeps [address]'s base branch in.
  static String _baseRef(_PullAddress address) =>
      'refs/ruddr/pull/${address.number}/base';

  /// The PR at [address] as gh reads it: its head, its base branch and
  /// its repository's clone URL, and its title.
  ///
  /// Throws [AgentException] `invalid` with no GitHub, or what GitHub
  /// said.
  Future<_Pull> _pullOf(_PullAddress address) async {
    final github = _decisions.github;
    if (github == null) {
      throw DecisionService._invalid(
        'the server reads no GitHub: a PR\'s review needs gh',
      );
    }
    try {
      final read = await github.read(
        '/repos/${address.owner}/${address.repository}/pulls/${address.number}',
      );
      final pull = read.json as Map<String, Object?>;
      final head = pull['head'] as Map<String, Object?>;
      final base = pull['base'] as Map<String, Object?>;
      final repository = base['repo'] as Map<String, Object?>;
      return (
        address: address,
        headSha: head['sha'] as String,
        headRef: head['ref'] as String,
        baseRef: base['ref'] as String,
        cloneUrl: repository['clone_url'] as String,
        title: pull['title'] as String?,
        changed: read.changed,
      );
    } on GitHubException catch (error) {
      throw DecisionService._invalid(
        'GitHub can\'t read ${address.url}: ${error.message}',
      );
    }
  }

  /// Fetches [pull]'s head and base branch into the clone at [folder], made
  /// as it's first needed, and returns the head's commit.
  ///
  /// Throws [AgentException] `invalid` with what git said.
  Future<String> _fetched(String folder, _Pull pull) => _inClone(
    folder,
    () async {
      final number = pull.address.number;
      try {
        await _git.init(folder);
        await _git.fetch(folder, pull.cloneUrl, [
          '+refs/pull/$number/head:refs/ruddr/pull/$number/head',
          '+refs/heads/${pull.baseRef}:${_baseRef(pull.address)}',
        ], gh: _decisions.github?.gh ?? 'gh');
      } on ReviewGitException catch (error) {
        throw DecisionService._invalid(
          '${pull.address.url} can\'t be fetched: $error',
        );
      }
      final head = await _git.commitOf(folder, 'refs/ruddr/pull/$number/head');
      if (head == null) {
        throw DecisionService._invalid('${pull.address.url} has no head');
      }
      return head;
    },
  );

  /// [row]'s PR's head as gh reads it now, its base branch and its base,
  /// where the head leaves that branch, its new title kept; null when
  /// GitHub can't be read. Its head and base branch are fetched each time
  /// the PR changed, as a new head or a retarget does, or its base
  /// branch's tip on GitHub isn't the one fetched last, as when it took
  /// some of the PR's commits.
  Future<({String head, String baseBranch, String base})?> _pullHead(
    Review row,
  ) async {
    final address = _addressOf(row.url!)!;
    final _Pull pull;
    try {
      pull = await _pullOf(address);
    } on AgentException catch (error) {
      _decisions._log('review ${row.pageId}: ${error.message}');
      return null;
    }
    if (pull.title != row.title) {
      _rows[row.pageId] = await _updated(
        row.copyWith(title: pull.title),
        (t) => [t.title],
      );
      await _decisions._write(() async {
        if (_pages._rows[row.pageId] case final page?) await _pages._told(page);
      });
    }
    // A PR's own read leaves its base branch's moves out: its tip is read
    // too, as GitHub has it now.
    final tip = await _branchTipOf(address, pull.baseRef);
    if (!pull.changed &&
        pull.headSha == row.head &&
        pull.baseRef == row.baseBranch &&
        (tip == null ||
            tip == await _git.commitOf(row.folder, _baseRef(address)))) {
      // Nothing to fetch: its base where the base branch fetched last
      // leaves the head, as a reopen's fetch may have moved it.
      final base =
          await _git.mergeBase(row.folder, _baseRef(address), row.head) ??
          row.base;
      return (head: row.head, baseBranch: row.baseBranch, base: base);
    }
    final String head;
    try {
      head = await _fetched(row.folder, pull);
    } on AgentException catch (error) {
      _decisions._log('review ${row.pageId}: ${error.message}');
      return null;
    }
    final base =
        await _git.mergeBase(row.folder, _baseRef(address), head) ?? row.base;
    return (head: head, baseBranch: pull.baseRef, base: base);
  }

  /// The commit [address]'s repository's branch [branch] is at, as gh
  /// reads it with its ETag, so an unchanged read costs none of the rate
  /// limit; null when GitHub can't be read.
  Future<String?> _branchTipOf(_PullAddress address, String branch) async {
    final github = _decisions.github;
    if (github == null) return null;
    try {
      final read = await github.read(
        '/repos/${address.owner}/${address.repository}/git/ref/heads/$branch',
      );
      return switch (read.json) {
        {'object': {'sha': final String sha}} => sha,
        _ => null,
      };
    } on GitHubException {
      return null;
    }
  }

  /// [row]'s PR's commits as gh lists them, the oldest first; null when
  /// GitHub can't be read, or its list doesn't end at [row]'s head.
  Future<List<GitCommit>?> _pullCommits(Review row) async {
    final github = _decisions.github;
    final address = _addressOf(row.url ?? '');
    if (github == null || address == null) return null;
    try {
      final pages = await github.readPages(
        '/repos/${address.owner}/${address.repository}/pulls/'
        '${address.number}/commits?per_page=100',
      );
      final commits = [
        for (final item in pages.items.cast<Map<String, Object?>>())
          if (item['commit'] case final Map<String, Object?> commit)
            if (commit['author'] case final Map<String, Object?> author)
              (
                sha: item['sha'] as String,
                parents: [
                  for (final parent
                      in (item['parents'] as List? ?? const [])
                          .cast<Map<String, Object?>>())
                    parent['sha'] as String,
                ],
                author: '${author['name'] ?? ''}',
                at: DateTime.parse(author['date'] as String).toUtc(),
                subject: '${commit['message'] ?? ''}'.split('\n').first,
              ),
      ];
      return commits.isNotEmpty && commits.last.sha == row.head
          ? commits
          : null;
    } on GitHubException catch (error) {
      _decisions._log(
        'review ${row.pageId}: GitHub can\'t list its commits: '
        '${error.message}',
      );
      return null;
    }
  }
}

/// A review as last read from git: what the app draws, and what its state
/// reads from it.
final class _ReadReview {
  _ReadReview({required this.view, required this.pathOf});

  final ReviewView view;

  /// Each change's file, by the change's id.
  final Map<String, String> pathOf;
}

/// How a review's head is followed: a branch's ref and its base branch's,
/// or a PR's reads, and whether a read waits to run.
final class _HeadFollow {
  final refs = <RefFollow>[];
  Timer? timer;
  var queued = false;

  Future<void> stop() async {
    timer?.cancel();
    for (final ref in refs) {
      await ref.stop();
    }
  }
}

/// What blame gave of a file's lines: the commit of each added line by its
/// number at the head, and of each removed line by its number at the base;
/// for a file with no lines, the commits that changed it.
typedef _Blamed = ({
  Map<int, String> added,
  Map<int, String> removed,
  List<String> touching,
});

/// A note on a review's lines, as its thread keeps it.
typedef _LinesNote = ({
  String id,
  String file,
  int first,
  int last,
  String address,
});

/// A PR on GitHub, as its URL names it.
typedef _PullAddress = ({
  String owner,
  String repository,
  int number,
  String url,
});

/// A PR as gh reads it, and whether it changed since gh's last read of it.
typedef _Pull = ({
  _PullAddress address,
  String headSha,
  String headRef,
  String baseRef,
  String cloneUrl,
  String? title,
  bool changed,
});
