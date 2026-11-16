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
/// Its code is read by its languages' servers (S116; [ReviewServers]),
/// through one [LanguageServer] whichever the language: while a device
/// follows it, each file's tokens at both ends and its changes' enclosing
/// symbols at each head, and a position's definition and hover as asked.
/// They serve its head's folder and its base's, written for them under the
/// data directory ([_baseFolder]), and stop as its chat rests, the last
/// device closes it, or it's dropped.
///
/// Each review's reads and writes go one at a time ([_inReview]); none of
/// them waits inside the decisions' writes, which may wait for git. Its
/// code is read beside them, never in their turn.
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
  /// then by `<note>@<head>`, or for a note at an older base, by
  /// `<note>@<base>`.
  final _changedSince = <int, Map<String, bool>>{};

  /// The commits each note is on ([_commitsOfNote]), by its page's id,
  /// then by `<note>@<base>..<its commit>`, or for a note at an older base,
  /// `<note>@<base>:<its commit>..<head>`.
  final _noteCommits = <int, Map<String, Set<String>>>{};

  /// Whether each note's commit is one an older base of its review was at
  /// ([_atOlderBase]), by the review's page's id, then by
  /// `<its commit>@<base>`.
  final _olderBases = <int, Map<String, bool>>{};

  /// The language servers the reviews ask (S116), each review's its own.
  late final _servers = ReviewServers(languages: _decisions.languages);

  /// Each review's code as read at a head (S116), by its page's id.
  final _codes = <int, _Codes>{};

  /// Each review's read of its code going on, by its page's id: one at a
  /// time, ended by a new head's, its chat's pause or its drop.
  final _coding = <int, _CodeRead>{};

  /// How many of [get]'s streams follow each review, by its page's id.
  final _viewers = <int, int>{};

  /// Whether each chat rests, paused or ended, as last told, by its id.
  final _resting = <int, bool>{};

  /// Each review's base folder's work, one at a time, by its page's id
  /// ([_baseFolder]).
  final _bases = <int, Future<void>>{};

  /// The reads under way in each base folder, by its path ([_baseFolder]):
  /// one no longer its review's base goes once its last read ends.
  final _baseReads = <String, int>{};

  /// Each review's last keep of its head's documents, as its head moved
  /// ([_keepHead]): its readers wait for it.
  final _keeping = <int, Future<void>>{};

  /// The chats' moves, as their agents tell them: a review's language
  /// servers stop as its chat rests (S116).
  StreamSubscription<Chat>? _chatMoves;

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
    if (_decisions.agents case final agents?) {
      for (final chat in agents.chats.values) {
        _resting[chat.id!] = _rests(chat);
      }
      _chatMoves = agents.chatChanges.listen(_chatMoved);
    }
  }

  Future<void> _close() async {
    _closed = true;
    await _chatMoves?.cancel();
    // Taken first: a drop's stop may take its own while these end.
    final follows = [..._follows.values];
    _follows.clear();
    for (final follow in follows) {
      await follow.stop();
    }
    for (final read in _coding.values) {
      read.stopped = true;
    }
    _coding.clear();
    await _servers.close();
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
  /// Each file's code of a language follows its head's view (S116): read
  /// by its language's server, started for it as it's first needed, its
  /// files' codes told as each is read, and those read at that head
  /// already told at once. Once no device follows it, as × closed it, its
  /// servers stop.
  ///
  /// The stream fails with [AgentException] `notFound` for no such review,
  /// or `invalid` for one git can't read.
  Stream<ReviewEvent> get(int pageId) {
    StreamSubscription<ReviewEvent>? changes;
    var cancelled = false;
    var viewing = false;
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
            viewing = true;
            _viewers[pageId] = (_viewers[pageId] ?? 0) + 1;
            if (_codes[pageId] case final codes?
                when codes.range == _rangeOf(read.view)) {
              for (final code in codes.files.values) {
                controller.add(
                  ReviewEvent(kind: ReviewEventKind.code, code: code),
                );
              }
            }
            _readCode(pageId);
          });
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        if (viewing) {
          viewing = false;
          // The last device to close it stops its language servers.
          if ((_viewers[pageId] = _viewers[pageId]! - 1) == 0) {
            _viewers.remove(pageId);
            unawaited(
              _quiet(pageId).catchError((Object error) {
                _decisions._log(
                  'could not stop review $pageId\'s language servers: $error',
                );
              }),
            );
          }
        }
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// is defined, at the review's [side]: as its language's server says,
  /// started for it when none runs. None for a file of no language, or
  /// one that end doesn't have.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<List<ReviewPlace>> definition(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start,
  ) async {
    try {
      final asked = await _askingAt(
        pageId,
        path,
        side,
        (server, uri) =>
            server.definitionAt(uri, (line: line - 1, character: start)),
      );
      if (asked == null) return const [];
      return [
        for (final place in asked.answer)
          ?await _placeOf(asked.row, asked.folders, place),
      ];
    } on LspException catch (error) {
      _decisions._log(
        'review $pageId: no definition in $path: ${error.message}',
      );
      return const [];
    }
  }

  /// What the language server of the file at [path] says of what's at
  /// [start] of its line [line], from 1, at the review's [side], as
  /// Markdown, as [definition] asks it; null for nothing.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<String?> hover(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start,
  ) async {
    try {
      final asked = await _askingAt(
        pageId,
        path,
        side,
        (server, uri) =>
            server.hoverAt(uri, (line: line - 1, character: start)),
      );
      return asked?.answer;
    } on LspException catch (error) {
      _decisions._log('review $pageId: no hover in $path: ${error.message}');
      return null;
    }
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

  /// Stops following review [pageId]'s head, as its agent dropped it, and
  /// stops its language servers, its base's folder removed after them.
  Future<void> _unfollow(int pageId) async {
    _codes.remove(pageId);
    await _quiet(pageId);
    await _follows.remove(pageId)?.stop();
    await _inBase(pageId, () async {
      final bases = Directory(_basesOf(pageId));
      if (await bases.exists()) await bases.delete(recursive: true);
    });
  }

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
    if (head != row.head) _keepHead(pageId);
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
    // Its code at the new head, while it's viewed; else once it is.
    if ((_viewers[pageId] ?? 0) > 0) {
      _readCode(pageId);
    } else {
      _coding.remove(pageId)?.stopped = true;
    }
  }

  /// Reads review [pageId]'s code at its base and head (S116), unless it
  /// was read there or is being read: each file of a language, by that
  /// language's server, its code told to every device as it's read. A
  /// read at another base or head ends.
  void _readCode(int pageId) {
    final read = _read[pageId];
    if (_closed || read == null || _decisions.languages.all.isEmpty) return;
    final range = _rangeOf(read.view);
    final going = _coding[pageId];
    if (going != null && going.range == range) return;
    going?.stopped = true;
    var codes = _codes[pageId];
    if (codes != null && codes.range == range && codes.done) {
      _coding.remove(pageId);
      return;
    }
    if (codes == null || codes.range != range) {
      codes = _codes[pageId] = _Codes(range);
    }
    final reading = _coding[pageId] = _CodeRead(range);
    unawaited(
      _codeRead(pageId, read.view, codes, reading)
          .catchError((Object error) {
            _decisions._log('could not read review $pageId\'s code: $error');
          })
          .whenComplete(() {
            if (_coding[pageId] == reading) _coding.remove(pageId);
          }),
    );
  }

  /// What a review's code is read at: its view's base and head.
  static String _rangeOf(ReviewView view) => '${view.base}..${view.head}';

  /// Reads the code of [view]'s files into [codes], those not read yet,
  /// one at a time, until [reading] is stopped. A binary or generated file
  /// has none, nor one of no language. A file its server can't read is
  /// left out, and read at the next need.
  Future<void> _codeRead(
    int pageId,
    ReviewView view,
    _Codes codes,
    _CodeRead reading,
  ) async {
    await _keeping[pageId];
    final row = _rows[pageId];
    if (row == null) return;
    final files = [
      for (final file in view.files)
        if (!file.binary &&
            !file.generated &&
            _decisions.languages.of(file.path) != null)
          file,
    ];
    // Its head's folder, a PR's worktree or the chat's folder, and its
    // base's, written for it.
    final root = row.worktree ?? row.folder;
    final String base;
    try {
      base = await _baseFolder(pageId, row, view.base, [
        for (final file in files) file.from ?? file.path,
      ]);
    } on Exception catch (error) {
      if (!reading.stopped) {
        _decisions._log('review $pageId: its base can\'t be read: $error');
      }
      return;
    }
    try {
      var failed = false;
      for (final file in files) {
        if (reading.stopped || _closed) return;
        if (codes.files.containsKey(file.path)) continue;
        final server = await _servers.of(
          pageId,
          file.path,
          root: root,
          also: [base],
        );
        if (reading.stopped || _closed) return;
        if (server == null) continue;
        try {
          final code = await _codeOf(
            pageId,
            row.folder,
            view,
            file,
            server,
            (head: root, base: base),
          );
          // Null at a view no longer the review's: its next read follows.
          if (code == null || reading.stopped || _closed) return;
          codes.files[file.path] = code;
          _tell(pageId, ReviewEvent(kind: ReviewEventKind.code, code: code));
        } on Exception catch (error) {
          if (reading.stopped || _closed) return;
          failed = true;
          _decisions._log(
            'review $pageId: ${file.path}\'s code can\'t be read: $error',
          );
        }
      }
      codes.done = !failed;
    } finally {
      _leftBase(pageId, base);
    }
  }

  /// [file]'s code at both ends of [view], read in [folder] and by
  /// [server] for review [pageId], each end's text read at its path in
  /// that end's folder of [folders] ([LanguageServer.reading]), so a read
  /// at another base or head meanwhile leaves it its own, and it leaves
  /// that end's text now ([_leftAt]): the tokens of the lines its changes
  /// show, by their numbers at each end, and each change's enclosing
  /// symbol. Null once [view]'s base or head is no longer the review's,
  /// asked as each text would go in ([LanguageServer.reading]'s
  /// `current`), so an older head's text never goes in its head's folder
  /// after a newer head's.
  Future<ReviewCode?> _codeOf(
    int pageId,
    String folder,
    ReviewView view,
    ReviewFile file,
    LanguageServer server,
    _Folders folders,
  ) async {
    final basePath = file.from ?? file.path;
    final atBase = file.status == ReviewFileStatus.added
        ? null
        : await _git.show(folder, view.base, basePath);
    final atHead = file.status == ReviewFileStatus.removed
        ? null
        : await _git.show(folder, view.head, file.path);
    bool adds(ReviewChange change) =>
        change.lines.any((line) => line.kind == ReviewLineKind.added);
    const none = (tokens: <CodeToken>[], symbols: <CodeSymbol>[]);
    Future<({List<CodeToken> tokens, List<CodeSymbol> symbols})?> read(
      ReviewSide side,
      String path,
      String text, {
      required bool symbols,
    }) {
      final atBase = side == ReviewSide.base;
      final uri = Uri.file(
        '${atBase ? folders.base : folders.head}/$path',
      ).toString();
      return server.reading(
        uri,
        text,
        () async => (
          tokens: await server.tokensOf(uri),
          symbols: symbols ? await server.symbolsOf(uri) : const <CodeSymbol>[],
        ),
        leaving: () => _leftAt(
          pageId,
          side,
          path,
          atBase ? view.base : view.head,
          text,
        ),
        current: () => _isNow(pageId, view.base, view.head),
      );
    }

    final atOld = atBase == null
        ? none
        : await read(
            ReviewSide.base,
            basePath,
            atBase,
            symbols: !file.changes.every(adds),
          );
    if (atOld == null) return null;
    final atNew = atHead == null
        ? none
        : await read(
            ReviewSide.head,
            file.path,
            atHead,
            symbols: file.changes.any(adds),
          );
    if (atNew == null) return null;
    final (tokens: oldTokens, symbols: oldSymbols) = atOld;
    final (tokens: newTokens, symbols: newSymbols) = atNew;
    final oldComments = _commentLines(oldTokens);
    final newComments = _commentLines(newTokens);
    final symbols = <String, String>{};
    for (final change in file.changes) {
      final onHead = adds(change);
      final symbol = _symbolOf(
        change,
        onHead: onHead,
        symbols: onHead ? newSymbols : oldSymbols,
        comments: onHead ? newComments : oldComments,
      );
      if (symbol != null) symbols[change.id] = symbol;
    }
    return ReviewCode(
      base: view.base,
      head: view.head,
      path: file.path,
      oldTokens: _tokensIn(oldTokens, {
        for (final change in file.changes)
          for (final line in change.lines) ?line.oldLine,
      }),
      newTokens: _tokensIn(newTokens, {
        for (final change in file.changes)
          for (final line in change.lines) ?line.newLine,
      }),
      symbols: symbols,
    );
  }

  /// The lines [from] to [to], from 1, of the file at [path] in review
  /// [pageId]'s repository, from its top, at its [side] (S117): its text
  /// there as git holds it, never the working tree's, a range past its end
  /// cut there; a renamed file's base by its path there, as
  /// [ReviewFile.from]. Their tokens are [ReviewCode]'s, from its
  /// language's server, started for it when none runs; none for a file of
  /// no language, one its server can't read, or one read at a base or
  /// head the review left as it waited. It names the base and head
  /// it was read at. A definition outside the repository, as the SDK's,
  /// has none: its [ReviewPlace.text] is its one line.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a path outside the repository, absolute or through `..`, a file that
  /// end doesn't hold, or lines that aren't a range.
  Future<ReviewLines> lines(
    int pageId,
    String path,
    ReviewSide side,
    int from,
    int to,
  ) async {
    final row = await _reviewOf(pageId);
    if (side == ReviewSide.unknown) {
      throw DecisionService._invalid('a review\'s end is its base or its head');
    }
    if (from < 1 || to < from) {
      throw DecisionService._invalid(
        'lines $from to $to aren\'t a file\'s: its first is 1, and a range '
        'ends no sooner than it starts',
      );
    }
    final parts = path.split('/');
    if (path.startsWith('/') ||
        parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw DecisionService._invalid(
        '"$path" isn\'t a path in the review\'s repository: a file is named '
        'from its top, as lib/main.dart, never absolute or through ..',
      );
    }
    final atBase = side == ReviewSide.base;
    final commit = atBase ? row.base : row.head;
    final text = await _git.show(row.folder, commit, path);
    if (text == null) {
      throw DecisionService._invalid(
        '$path isn\'t a file at the review\'s ${side.name}, ${_short(commit)}',
      );
    }
    // An empty file has no line, not one empty line.
    final all = text.isEmpty ? const <String>[] : _linesIn(text);
    final last = to < all.length ? to : all.length;
    final shown = from <= last ? all.sublist(from - 1, last) : <String>[];
    var tokens = const <ReviewToken>[];
    if (shown.isNotEmpty && _decisions.languages.of(path) != null) {
      try {
        final read = await _readingAt(
          pageId,
          row,
          path,
          side,
          text,
          (server, uri) => server.tokensOf(uri),
        );
        if (read != null) {
          tokens = _tokensIn(read.answer, {
            for (var line = from; line <= last; line++) line,
          });
        }
      } on LspException catch (error) {
        _decisions._log('review $pageId: no tokens in $path: ${error.message}');
      }
    }
    return ReviewLines(
      base: row.base,
      head: row.head,
      path: path,
      side: side,
      first: from,
      lines: shown,
      tokens: tokens,
    );
  }

  /// What [ask] asks, for [definition] and [hover], of the file at [path]
  /// at [side], its text there read in its server at its path in that
  /// end's folder ([_readingAt]), a renamed file's base by its old path;
  /// with the row and the folders it was read in. Null for a file of no
  /// language, or one that end doesn't have.
  ///
  /// Throws [LspException] when its server can't answer.
  Future<({Review row, _Folders folders, T answer})?> _askingAt<T>(
    int pageId,
    String path,
    ReviewSide side,
    Future<T> Function(LanguageServer server, String uri) ask,
  ) async {
    final row = await _reviewOf(pageId);
    final atBase = side == ReviewSide.base;
    final named = atBase
        ? _read[pageId]?.view.files
                  .where((file) => file.path == path)
                  .firstOrNull
                  ?.from ??
              path
        : path;
    if (_decisions.languages.of(named) == null) return null;
    final String? text;
    try {
      text = await _git.show(row.folder, atBase ? row.base : row.head, named);
    } on ReviewGitException {
      return null;
    }
    if (text == null) return null;
    final read = await _readingAt(pageId, row, named, side, text, ask);
    if (read == null) return null;
    return (row: row, folders: read.folders, answer: read.answer);
  }

  /// What [ask] asks of [text], the file at [path] at [row]'s [side], in
  /// review [pageId]'s server of its language, started for it when none
  /// runs: the document at its path in that end's folder holds [text]
  /// while it asks ([LanguageServer.reading]), so a read at another head
  /// meanwhile, as the code's, keeps its own, and it leaves that end's
  /// text now ([_leftAt]); with the folders. Null for a file of no
  /// language, a base git can't write, or a [row] no longer the review's,
  /// its base or head moved since: what's read at it is never put in its
  /// servers, whose documents the current one's resolve through. That's
  /// asked in the document's turn, as its text would go in, whatever the
  /// read awaited before ([LanguageServer.reading]'s `current`); asked
  /// first too, the base folder's guard, so a read at a base that moved
  /// before it began exports none ([_baseFolder]).
  ///
  /// Throws [LspException] when its server can't read it or answer.
  Future<({_Folders folders, T answer})?> _readingAt<T>(
    int pageId,
    Review row,
    String path,
    ReviewSide side,
    String text,
    Future<T> Function(LanguageServer server, String uri) ask,
  ) async {
    await _keeping[pageId];
    if (!_isNow(pageId, row.base, row.head)) return null;
    final _Folders folders;
    try {
      folders = (
        head: row.worktree ?? row.folder,
        base: await _baseFolder(pageId, row, row.base, [path]),
      );
    } on Exception catch (error) {
      _decisions._log('review $pageId: its base can\'t be read: $error');
      return null;
    }
    try {
      final server = await _servers.of(
        pageId,
        path,
        root: folders.head,
        also: [folders.base],
      );
      if (server == null) return null;
      final uri = Uri.file(
        '${side == ReviewSide.base ? folders.base : folders.head}/$path',
      ).toString();
      final commit = side == ReviewSide.base ? row.base : row.head;
      var current = true;
      final answer = await server.reading(
        uri,
        text,
        () => ask(server, uri),
        leaving: () => _leftAt(pageId, side, path, commit, text),
        current: () => current = _isNow(pageId, row.base, row.head),
      );
      if (!current) return null;
      return (folders: folders, answer: answer as T);
    } finally {
      _leftBase(pageId, folders.base);
    }
  }

  /// Whether [base] and [head] are review [pageId]'s now.
  bool _isNow(int pageId, String base, String head) {
    final now = _rows[pageId];
    return now != null && now.base == base && now.head == head;
  }

  /// What the document of [path] at [side], read at [commit] holding
  /// [text], holds once its read ends: [text] while [commit] is that
  /// end's still; else the head's text now, or none, closed, for a file
  /// the head lacks, or at a base no longer the review's, whose folder
  /// goes.
  Future<String?> _leftAt(
    int pageId,
    ReviewSide side,
    String path,
    String commit,
    String text,
  ) async {
    final now = _rows[pageId];
    if (now == null) return null;
    if (side == ReviewSide.base) return now.base == commit ? text : null;
    if (now.head == commit) return text;
    return _headTextNow(pageId, path);
  }

  /// The text of [path] at review [pageId]'s head now; null for a file
  /// it lacks.
  Future<String?> _headTextNow(int pageId, String path) async {
    final row = _rows[pageId];
    if (row == null) return null;
    try {
      return await _git.show(row.folder, row.head, path);
    } on ReviewGitException {
      return null;
    }
  }

  /// Review [pageId]'s head moved: each document its servers hold in its
  /// head's folder is given the head's text now, or closed for a file it
  /// lacks ([LanguageServer.keep]), once the reads of it before ended, so
  /// the documents of the new head resolve through it, never through an
  /// older head's. Its readers wait for it.
  void _keepHead(int pageId) {
    Future<void> keep() async {
      final row = _rows[pageId];
      if (row == null) return;
      final root = row.worktree ?? row.folder;
      for (final server in _servers.heldOf(pageId)) {
        for (final uri in server.opened) {
          final file = Uri.parse(uri).toFilePath();
          if (!file.startsWith('$root/')) continue;
          final path = file.substring(root.length + 1);
          try {
            await server.keep(uri, () => _headTextNow(pageId, path));
          } on Exception catch (error) {
            _decisions._log(
              'review $pageId: $path not kept at its head: $error',
            );
          }
        }
      }
    }

    _keeping[pageId] = (_keeping[pageId] ?? Future<void>.value()).then(
      (_) => keep(),
    );
  }

  /// [place] as the app shows it: one in [folders]' base as its file at
  /// the base, one in their head as its file at the head, each by its path
  /// from there; one outside both, as an SDK's, by its full path. Its
  /// line's text is its file's at that end, else on disk. Null for no
  /// file's.
  Future<ReviewPlace?> _placeOf(
    Review row,
    _Folders folders,
    CodePlace place,
  ) async {
    final uri = Uri.tryParse(place.uri);
    if (uri == null || !uri.isScheme('file')) return null;
    final full = uri.toFilePath();
    final atBase = full.startsWith('${folders.base}/');
    final atHead = !atBase && full.startsWith('${folders.head}/');
    final path = atBase
        ? full.substring(folders.base.length + 1)
        : atHead
        ? full.substring(folders.head.length + 1)
        : full;
    String? text;
    if (atHead) {
      try {
        text = await _git.show(row.folder, row.head, path);
      } on ReviewGitException {
        text = null;
      }
    }
    if (text == null) {
      try {
        text = await File(full).readAsString();
      } on FileSystemException {
        text = null;
      }
    }
    final side = atBase ? ReviewSide.base : ReviewSide.head;
    final lines = text == null ? const <String>[] : _linesIn(text);
    final (:start, :end) = place.range;
    return ReviewPlace(
      path: path,
      side: side,
      line: start.line + 1,
      start: start.character,
      length: end.line == start.line ? end.character - start.character : 0,
      text: start.line < lines.length ? lines[start.line] : '',
    );
  }

  /// The folder of review [pageId]'s bases' files, in the server's data
  /// directory (S116).
  String _basesOf(int pageId) =>
      '${_decisions.directory}/reviews/bases/$pageId';

  /// The folder review [pageId]'s base [base] is read from (S116), so its
  /// files' imports are the base's: its files as git has them, written as
  /// `reviews/bases/<page>/<base>` in the server's data directory the first
  /// time it's needed ([ReviewGit.exportTo]), the folders of its other
  /// bases removed then: all but the review's base as it is at that
  /// moment, whichever [base] the read carried in, and those a read is
  /// under way in, each of which goes once its last read ends
  /// ([_leftBase]). For each of [paths], what its language's server
  /// reads in its folder or one above it that git keeps none of
  /// ([Language.untracked]) is taken from [row]'s head's folder when
  /// there, as its language moves it. Nothing is written in the review's
  /// repository. One review's at a time. Its read is under way until its
  /// reader calls [_leftBase].
  ///
  /// Throws [ReviewGitException] when git can't write it.
  Future<String> _baseFolder(
    int pageId,
    Review row,
    String base,
    List<String> paths,
  ) => _inBase(pageId, () async {
    final bases = _basesOf(pageId);
    final folder = '$bases/$base';
    if (!await Directory(folder).exists()) {
      final part = Directory('$folder.part');
      if (await part.exists()) await part.delete(recursive: true);
      await _git.exportTo(row.folder, base, part.path);
      await part.rename(folder);
      // The review's base now stays, never the one an older read carried
      // in, and so does a folder a read is under way in.
      final now = _rows[pageId]?.base;
      await for (final other in Directory(bases).list()) {
        if (other.path != folder &&
            other.path != '$bases/$now' &&
            !_baseReads.containsKey(other.path)) {
          await other.delete(recursive: true);
        }
      }
    }
    final head = row.worktree ?? row.folder;
    for (final path in paths) {
      final language = _decisions.languages.of(path);
      if (language == null) continue;
      String up(String path) =>
          path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';
      var dir = up(path);
      while (true) {
        for (final MapEntry(key: name, value: moved)
            in language.untracked.entries) {
          final at = dir.isEmpty ? name : '$dir/$name';
          final from = File('$head/$at');
          final to = File('$folder/$at');
          if (!await to.exists() && await from.exists()) {
            await to.parent.create(recursive: true);
            await to.writeAsString(
              moved(
                await from.readAsString(),
                from: from.path,
                head: head,
                base: folder,
              ),
            );
          }
        }
        if (dir.isEmpty) break;
        dir = up(dir);
      }
    }
    _baseReads[folder] = (_baseReads[folder] ?? 0) + 1;
    return folder;
  });

  /// A read in review [pageId]'s base [folder], given by [_baseFolder],
  /// ended: once none is under way in a folder no longer its base's, it
  /// goes.
  void _leftBase(int pageId, String folder) {
    final left = (_baseReads[folder] ?? 1) - 1;
    if (left > 0) {
      _baseReads[folder] = left;
      return;
    }
    _baseReads.remove(folder);
    unawaited(
      _inBase(pageId, () async {
        final now = _rows[pageId]?.base;
        if (_baseReads.containsKey(folder) ||
            folder == '${_basesOf(pageId)}/$now') {
          return;
        }
        final gone = Directory(folder);
        if (await gone.exists()) await gone.delete(recursive: true);
      }).catchError((Object error) {
        _decisions._log('review $pageId: $folder not removed: $error');
      }),
    );
  }

  /// Runs [work] after review [pageId]'s base's work before it.
  Future<T> _inBase<T>(int pageId, Future<T> Function() work) {
    final done = (_bases[pageId] ?? Future<void>.value()).then((_) => work());
    _bases[pageId] = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// [tokens] of the [shown] lines, numbered from 1, as the app's kinds;
  /// those of no kind of the app's are left out.
  static List<ReviewToken> _tokensIn(List<CodeToken> tokens, Set<int> shown) =>
      [
        for (final token in tokens)
          if (shown.contains(token.line + 1))
            if (_kindOf(token.type) case final kind?)
              ReviewToken(
                line: token.line + 1,
                start: token.start,
                length: token.length,
                kind: kind,
              ),
      ];

  /// The app's kind of a token of LSP's [type], as its servers name them;
  /// null for one the app doesn't highlight.
  static ReviewTokenKind? _kindOf(String type) => switch (type) {
    'keyword' || 'modifier' || 'boolean' => ReviewTokenKind.keyword,
    'class' ||
    'enum' ||
    'interface' ||
    'struct' ||
    'type' ||
    'typeParameter' => ReviewTokenKind.type,
    'function' || 'method' || 'macro' => ReviewTokenKind.method,
    'variable' => ReviewTokenKind.variable,
    'parameter' => ReviewTokenKind.parameter,
    'property' || 'enumMember' || 'event' => ReviewTokenKind.property,
    'namespace' => ReviewTokenKind.namespace,
    'string' || 'regexp' => ReviewTokenKind.string,
    'number' => ReviewTokenKind.number,
    'comment' => ReviewTokenKind.comment,
    'decorator' || 'annotation' => ReviewTokenKind.annotation,
    _ => null,
  };

  /// The lines, from 1, whose tokens are all comments.
  static Set<int> _commentLines(List<CodeToken> tokens) {
    final comments = <int, bool>{};
    for (final token in tokens) {
      comments[token.line + 1] =
          (comments[token.line + 1] ?? true) && token.type == 'comment';
    }
    return {
      for (final MapEntry(key: line, value: comment) in comments.entries)
        if (comment) line,
    };
  }

  /// [change]'s enclosing symbol's name: the innermost of [symbols] that
  /// holds its changed lines, its added lines [onHead], else its removed
  /// ones, leaving out the blank and [comments] lines while it has others.
  static String? _symbolOf(
    ReviewChange change, {
    required bool onHead,
    required List<CodeSymbol> symbols,
    required Set<int> comments,
  }) {
    final kind = onHead ? ReviewLineKind.added : ReviewLineKind.removed;
    final changed = [
      for (final line in change.lines)
        if (line.kind == kind)
          if ((onHead ? line.newLine : line.oldLine) case final number?)
            (number: number, text: line.text),
    ];
    final telling = [
      for (final line in changed)
        if (line.text.trim().isNotEmpty && !comments.contains(line.number))
          line.number,
    ];
    final numbers = telling.isNotEmpty
        ? telling
        : [for (final line in changed) line.number];
    if (numbers.isEmpty) return null;
    return _innermost(symbols, numbers.first, numbers.last)?.name;
  }

  /// The innermost of [symbols], or of those they hold, holding lines
  /// [first] to [last], from 1.
  static CodeSymbol? _innermost(
    List<CodeSymbol> symbols,
    int first,
    int last,
  ) {
    for (final symbol in symbols) {
      final (:start, :end) = symbol.range;
      // A span that ends at a line's start ends with the line before it.
      final endLine = end.character == 0 && end.line > start.line
          ? end.line
          : end.line + 1;
      if (start.line + 1 <= first && last <= endLine) {
        return _innermost(symbol.children, first, last) ?? symbol;
      }
    }
    return null;
  }

  /// Whether [chat] rests: paused, ended, archived or deleted.
  static bool _rests(Chat chat) =>
      chat.pausedAt != null ||
      chat.endedAt != null ||
      chat.archivedAt != null ||
      chat.deletedAt != null;

  /// [chat] moved: as it comes to rest, its reviews' language servers
  /// stop, and their reads of code end.
  void _chatMoved(Chat chat) {
    final chatId = chat.id!;
    final rests = _rests(chat);
    final rested = _resting[chatId] ?? false;
    _resting[chatId] = rests;
    if (!rests || rested) return;
    for (final pageId in _rows.keys.toList()) {
      if (_pages._rows[pageId]?.chatId == chatId) {
        unawaited(
          _quiet(pageId).catchError((Object error) {
            _decisions._log(
              'could not stop review $pageId\'s language servers: $error',
            );
          }),
        );
      }
    }
  }

  /// Ends review [pageId]'s read of code, and stops its language servers,
  /// each by its pid. A later need starts them again.
  Future<void> _quiet(int pageId) async {
    _coding.remove(pageId)?.stopped = true;
    await _servers.stop(pageId);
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
      childOf: childOf,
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
  /// removed, the commits that removed them ([_compute]). A note at an
  /// older base, which the base holds since it moved, is on lines the
  /// review removed too: the commits that removed them are found from its
  /// own commit, by blame in reverse from it to the head (L147).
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
    if (await _atOlderBase(pageId, row, note)) {
      return known['${note.id}@${row.base}:${note.address}..${row.head}'] ??= {
        for (final last in (await _git.blame(
          row.folder,
          '${note.address}..${row.head}',
          note.file,
          reverse: true,
          lines: (first: note.first, last: note.last),
        )).values)
          if (read.childOf[last] case final child? when shas.contains(child))
            child,
      };
    }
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

  /// Whether [note] was written at an older base of review [pageId], [row]:
  /// a commit before the base, which the base holds since it moved past it,
  /// as main taking the review's first commits moves it. Such a note is on
  /// lines at the base's side, as one at the base itself is (L147).
  Future<bool> _atOlderBase(int pageId, Review row, _LinesNote note) async {
    if (note.address == row.base) return false;
    final known = _olderBases[pageId] ??= {};
    return known['${note.address}@${row.base}'] ??= (await _git.notIn(
      row.folder,
      row.base,
      [note.address],
    )).isEmpty;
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
  /// on the head, or on the base, whose lines don't move, has none. One at
  /// an older base, on the base's side as one at the base is, has its lines
  /// changed only where the base changed them since its commit (L147).
  Future<List<String>> _changedIn(
    int pageId,
    Review row,
    List<_LinesNote> notes,
  ) async {
    final known = _changedSince[pageId] ??= {};
    final changed = <String>[];
    for (final note in notes) {
      if (note.address == row.head || note.address == row.base) continue;
      final to = await _atOlderBase(pageId, row, note) ? row.base : row.head;
      final touched = known['${note.id}@$to'] ??= await _touches(
        row,
        note,
        to,
      );
      if (touched) changed.add(note.id);
    }
    return changed;
  }

  /// Whether the diff from [note]'s commit to [to], [row]'s head or its
  /// base, touches its lines; true for one git can't read.
  Future<bool> _touches(Review row, _LinesNote note, String to) async {
    try {
      final files = await _git.diff(
        row.folder,
        note.address,
        to,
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
  _ReadReview({
    required this.view,
    required this.pathOf,
    required this.childOf,
  });

  final ReviewView view;

  /// Each change's file, by the change's id.
  final Map<String, String> pathOf;

  /// The review's first commit after each of its commits' parents: the one
  /// that removed a line, after the last commit the line was in.
  final Map<String, String> childOf;
}

/// A review's code as read at [range], its base and head (S116): its
/// files', by their paths, and whether each was read.
final class _Codes {
  _Codes(this.range);

  final String range;
  final files = <String, ReviewCode>{};
  var done = false;
}

/// A read of a review's code at [range], its base and head (S116), until
/// it's [stopped].
final class _CodeRead {
  _CodeRead(this.range);

  final String range;
  var stopped = false;
}

/// The folders a review's language servers serve (S116): its head's, a
/// PR's worktree or the chat's folder, and its base's, written for it.
typedef _Folders = ({String head, String base});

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
