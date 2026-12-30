part of 'decision_service.dart';

/// What you haven't posted on GitHub (S709; github.md, *What you haven't
/// posted*): a row for each PR and each issue that holds something of yours
/// to post, whatever waits there, streamed to every device
/// (`unposted.watch`), for a project or for all of them.
///
/// **It holds nothing of its own:** each row is read of what's kept already,
/// with no call to GitHub, and read again as that moves:
/// - a review's drafts, in its page's thread ([_PullGitHub.draftsIn]), and
///   how the review closed;
/// - your review begun on GitHub, as the project's PRs were last read
///   ([_PullLanes]), those it stopped watching among them;
/// - your reply to an issue ([IssueReplyDraft]), and the words in the
///   issue's box on its Reply side ([IssueYours]), with the issue's title,
///   author and state kept beside them; a PR's Conversation's box is kept as
///   an issue's, and is its PR's row's (A784; [_isPull]).
///
/// The rows are read as the first watch opens, then held.
///
/// **A review that closed with its PR** stays while a draft of yours is on
/// it. An agent's drafts alone go with its page
/// ([PageService._closeReview]). One its agent dropped is out of it until
/// its PR's row brings it back.
///
/// **Delete** takes all that's kept here of one row ([drop]), or, from where
/// you wrote it, one draft of a review ([dropDraft]) or an issue's reply
/// ([dropReply]; A670). Each gives its Undo, which puts back each draft whole,
/// its words, its author and its time ([restore]), whatever happened to the
/// server since: it's all in what the app holds. What's begun on GitHub is
/// GitHub's: none of them touches it.
final class _Unposted {
  _Unposted(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  PageService get _pages => _reviews._pages;

  /// The rows, by their keys, once read ([_loaded]).
  final _rows = <String, UnpostedRow>{};

  /// The review's page of each PR that has one, once seen: a PR has one
  /// review in a project, by its topic.
  final _pageOf = <_IssueKey, int>{};

  /// The first read of the rows; null before it, or once it failed.
  Future<void>? _loading;

  /// Each row's reads, one after another.
  final _turns = KeyedSerial<String>('unposted rows');

  final _told = TellsInOrder<({int projectId, UnpostedEvent event})>();

  /// Your login as gh names it, with no call to GitHub, as the rows were
  /// first read.
  String? _you;

  var _closed = false;

  /// The most of a row's words, in characters.
  static const _wordsMost = 200;

  /// Project [projectId]'s rows, or every project's with none, as
  /// `unposted.watch` streams them: a snapshot, then each row as it
  /// changes, comes or goes.
  ///
  /// An error on the stream, which ends: `notFound` for no such project.
  Stream<UnpostedEvent> watch(int? projectId) => keptThenTold(
    before: () async {
      if (projectId != null) await _decisions.projects?.project(projectId);
      await _loaded();
    },
    snapshot: () => UnpostedEvent(
      kind: UnpostedEventKind.snapshot,
      rows: [
        for (final row in _rows.values)
          if (projectId == null || row.projectId == projectId) row,
      ],
    ),
    told: [
      _told.stream
          .where((told) => projectId == null || told.projectId == projectId)
          .map((told) => told.event),
    ],
  );

  // ---- Its rows, read again as what they're read of moves.

  /// The rows, read once: what moves meanwhile is read again after it
  /// ([_again]).
  Future<void> _loaded() {
    if (_loading case final loading?) return loading;
    final loading = _loading = _load();
    loading.then(
      (_) {},
      onError: (Object _) {
        if (identical(_loading, loading)) _loading = null;
      },
    );
    return loading;
  }

  Future<void> _load() async {
    await _decisions._read.future;
    _you = await _decisions.github?.loginHere();
    for (final page in _pages._rows.values) {
      if (_pullOf(page) case final key?) _pageOf[key] = page.id!;
    }
    final replies = <_IssueKey>{
      ...await _reviews._glances.repliesKept(),
      ...await _reviews._issueBoxes.repliesTyped(),
    };
    final pulls = {
      ..._pageOf.keys,
      ..._reviews._lanes.begun,
      ...replies.where(_isPull),
    };
    for (final key in pulls) {
      if (await _reviewRow(key) case final row?) _rows[row.key] = row;
    }
    for (final key in replies.difference(pulls)) {
      if (await _replyRow(key) case final row?) _rows[row.key] = row;
    }
  }

  /// Drops project [projectId]'s rows, as it's deleted (S837), and tells the
  /// watches.
  void _forgetProject(int projectId) {
    _pageOf.removeWhere((key, _) => key.projectId == projectId);
    for (final UnpostedRow(:key) in [
      for (final row in _rows.values)
        if (row.projectId == projectId) row,
    ]) {
      _rows.remove(key);
      if (_closed) continue;
      _told.add((
        projectId: projectId,
        event: UnpostedEvent(kind: UnpostedEventKind.removed, key: key),
      ));
    }
  }

  /// Page [pageId] moved, its thread, its row or its review: its PR's row is
  /// read again. Nothing for a page of no PR.
  void pageMoved(int pageId) {
    final page = _pages._rows[pageId];
    if (page == null) return;
    if (_pullOf(page) case final key?) {
      _pageOf[key] = pageId;
      pullMoved(key);
    }
  }

  /// What the project's PRs know of PR [key] moved: its row is read again.
  void pullMoved(_IssueKey key) =>
      _again(key.projectId, _reviewKey(key), () => _reviewRow(key));

  /// Your reply to issue [key], its box, or what's kept of the issue moved:
  /// its row is read again, a PR's its review's.
  void issueMoved(_IssueKey key) => _isPull(key)
      ? pullMoved(key)
      : _again(key.projectId, _replyKey(key), () => _replyRow(key));

  /// Whether [key] is a PR, which GitHub numbers with its repository's issues
  /// (A784): one with a review here, one its project's PRs hold, or one GitHub
  /// said is as it was last read.
  bool _isPull(_IssueKey key) =>
      _reviewOf(key) != null ||
      _reviews._lanes.heldOf(key) != null ||
      _reviews._glances._read[key]?.issue['pull_request'] != null;

  /// The page of PR [key]'s review; null for none.
  Page? _reviewOf(_IssueKey key) =>
      _pages._rows[_pageOf[key]] ??
      _pages._rows.values.where((page) => _pullOf(page) == key).firstOrNull;

  /// Reads row [key] again, once what was given before it ended, and tells
  /// the watches when it moved: at once for every device. Nothing before
  /// the first read, which reads it too.
  void _again(int projectId, String key, Future<UnpostedRow?> Function() read) {
    final loading = _loading;
    if (loading == null || _closed) return;
    unawaited(
      _turns
          .run(key, () async {
            await loading;
            final now = await read();
            final before = _rows[key];
            if (_closed || _same(before, now)) return;
            if (now == null) {
              _rows.remove(key);
            } else {
              _rows[key] = now;
            }
            _told.add((
              projectId: projectId,
              event: now == null
                  ? UnpostedEvent(kind: UnpostedEventKind.removed, key: key)
                  : UnpostedEvent(kind: UnpostedEventKind.changed, row: now),
            ));
          })
          .catchError((Object error) {
            _decisions._log('what waits to be posted, $key: not read: $error');
          }),
    );
  }

  static bool _same(UnpostedRow? a, UnpostedRow? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());

  static String _reviewKey(_IssueKey key) => 'review:${_named(key)}';

  static String _replyKey(_IssueKey key) => 'reply:${_named(key)}';

  static String _named(_IssueKey key) =>
      '${key.projectId}:${key.repository}#${key.number}';

  // ---- A PR's review.

  /// The PR [page], a review's, is of, in its project; null for any other
  /// page.
  _IssueKey? _pullOf(Page page) {
    final review = _reviews._rows[page.id];
    if (review?.source != ReviewSource.pr) return null;
    final address = ReviewService._addressOf(review!.url ?? '');
    return address == null
        ? null
        : _IssueGlances._keyOf(
            page.projectId,
            '${address.owner}/${address.repository}',
            address.number,
          );
  }

  /// PR [key]'s row, as its review and the project's PRs stand; null while
  /// nothing of yours waits there.
  Future<UnpostedRow?> _reviewRow(_IssueKey key) async {
    final page = _reviewOf(key);
    final review = _reviews._rows[page?.id];
    final thread = page == null || page.droppedAt != null
        ? const <Map<String, Object?>>[]
        : await _pages._threadOf(page);
    var drafts = _PullGitHub.draftsIn(thread);
    // Its agent's alone go with its PR.
    if (review?.closed != null &&
        !drafts.values.any((draft) => draft['yours'] == true)) {
      drafts = const {};
    }
    final pull = _reviews._lanes.heldOf(key);
    final begun = pull?.reviewPending ?? false;
    final waits = await _replyIn(key);
    // So does its agent's comment in the Conversation. One you wrote or
    // changed stays, as GitHub takes it still.
    final comment = review?.closed != null && waits?.by != null ? null : waits;
    // What's begun on GitHub alone, on a PR that closed, can't be posted, nor
    // is there anything here to delete.
    if (drafts.isEmpty &&
        comment == null &&
        (!begun || review?.closed != null)) {
      return null;
    }
    final on = [
      for (final note in thread)
        if (drafts.containsKey(note['id']) &&
            (note['kind'] == 'note' || note['kind'] == 'agentNote'))
          _PullGitHub.draftOf(note, thread),
    ];
    Map<String, Object?>? newest;
    for (final draft in drafts.values) {
      if (newest == null || !_atOf(draft).isBefore(_atOf(newest))) {
        newest = draft;
      }
    }
    // Your comment in its Conversation, written last of all that waits.
    final last =
        comment != null &&
            (newest == null || !comment.at.isBefore(_atOf(newest)))
        ? comment
        : null;
    final writers = {
      if (begun) null,
      if (comment != null) comment.by,
      for (final draft in drafts.values)
        draft['yours'] == true
            ? null
            : PageService._writerOf(page!, thread, draft),
    };
    final by = writers.length == 1 ? writers.single : null;
    final author = pull?.author ?? review?.author ?? '';
    final you = _reviews._lanes.youIn(key.projectId) ?? _you;
    return UnpostedRow(
      key: _reviewKey(key),
      kind: UnpostedKind.review,
      projectId: key.projectId,
      repository: switch (ReviewService._addressOf(review?.url ?? '')) {
        final address? => '${address.owner}/${address.repository}',
        null => key.repository,
      },
      number: key.number,
      title: pull?.title ?? review?.title ?? '',
      author: author,
      avatarUrl: switch (pull?.avatarUrl) {
        final url? when url.isNotEmpty => url,
        _ => review?.avatarUrl ?? '',
      },
      byYou: _isYou(author, you),
      state: switch (review?.closed) {
        null => UnpostedState.open,
        ReviewClose.merged => UnpostedState.merged,
        _ => UnpostedState.closed,
      },
      // GitHub takes a comment on a PR that closed.
      posts: review?.closed == null || comment != null,
      pageId: drafts.isEmpty && (comment == null || page?.droppedAt != null)
          ? null
          : page?.id,
      comments: on.where((each) => each == 'line').length,
      replies: on.where((each) => each == 'reply').length,
      summary: on.contains('summary'),
      begun: begun,
      begunComments: begun ? pull?.pendingComments : null,
      words: switch ((last, newest)) {
        (final last?, _) => await _shown(key, last.words),
        (_, final newest?) => await _shown(key, '${newest['text'] ?? ''}'),
        _ => '',
      },
      writtenAt: last?.at ?? (newest == null ? null : _atOf(newest)),
      byChatId: by,
      by: by == null ? null : _decisions.chatName?.call(by),
      inBox: comment?.inBox ?? false,
      comment: comment != null,
    );
  }

  static DateTime _atOf(Map<String, Object?> entry) =>
      DateTime.parse(entry['at']! as String).toUtc();

  /// [words] as [key]'s row holds them: their first [_wordsMost]
  /// characters, as GitHub gets them ([DecisionService._gitHubWordsOf]).
  Future<String> _shown(_IssueKey key, String words) async {
    final kept = (await _decisions._gitHubWordsOf(key.projectId)(
      words,
    )).trim();
    return startOf(kept, _wordsMost);
  }

  static bool _isYou(String author, String? you) =>
      you != null && author.toLowerCase() == you.toLowerCase();

  // ---- Your reply to an issue.

  /// What waits of your reply to [key], an issue's or a PR's, as the database
  /// keeps it and its box: the words written last, whether those are the
  /// box's, and the chat whose agent drafted it, none for yours; null while
  /// neither holds words for GitHub.
  Future<({String words, DateTime at, bool inBox, int? by})?> _replyIn(
    _IssueKey key,
  ) async {
    final reply = await _reviews._glances.replyKept(key);
    final typed = await _reviews._issueBoxes.replyTyped(key);
    // The box's, unless the reply was kept since.
    if (typed != null && (reply == null || typed.at.isAfter(reply.writtenAt))) {
      return (words: typed.words, at: typed.at, inBox: true, by: null);
    }
    if (reply == null) return null;
    return (
      words: reply.words,
      at: reply.writtenAt,
      inBox: false,
      // Words of yours in the box beside it make what waits yours.
      by: typed == null ? reply.byChatId : null,
    );
  }

  /// Issue [key]'s row, as [_replyIn] reads what waits there; null for none.
  Future<UnpostedRow?> _replyRow(_IssueKey key) async {
    final reply = await _replyIn(key);
    if (reply == null) return null;
    final yours = await _reviews._issueBoxes.subjectOf(key);
    final by = reply.by;
    final author = yours?.author ?? '';
    return UnpostedRow(
      key: _replyKey(key),
      kind: UnpostedKind.reply,
      projectId: key.projectId,
      repository: key.repository,
      number: key.number,
      title: yours?.title ?? '',
      author: author,
      avatarUrl: yours?.avatarUrl ?? '',
      byYou: _isYou(author, _reviews._issueLists._you ?? _you),
      state: switch (yours?.closed) {
        true => UnpostedState.closed,
        false => UnpostedState.open,
        null => UnpostedState.unknown,
      },
      posts: true,
      comments: 0,
      replies: 0,
      summary: false,
      begun: false,
      words: await _shown(key, reply.words),
      writtenAt: reply.at,
      byChatId: by,
      by: by == null ? null : _decisions.chatName?.call(by),
      inBox: reply.inBox,
      comment: false,
    );
  }

  // ---- Delete, and its Undo.

  /// Delete: takes away all that's kept here of row [key]: a review's
  /// comments, replies and summary, and your comment in its PR's Conversation
  /// (A784), or a reply; each with its box's Reply side.
  /// What's begun on GitHub is left as it is, and so is its row. Returns
  /// what [restore] takes.
  ///
  /// Throws [AgentException]: `notFound` for a row that's gone, as one
  /// posted meanwhile; `invalid` for a review begun on GitHub alone.
  Future<String> drop(String key) async {
    await _loaded();
    final row = _rows[key] ?? (throw _gone());
    final issue = _IssueGlances._keyOf(
      row.projectId!,
      row.repository,
      row.number,
    );
    if (row.kind == UnpostedKind.reply) return _dropIssue(issue, box: true);
    final drafts = row.comments + row.replies > 0 || row.summary;
    if (!drafts && row.comment != true) {
      throw DecisionService._invalid(
        'your review of #${row.number} is begun on GitHub, and is deleted '
        'there',
      );
    }
    final review = drafts ? await _reviewTaken(row.pageId!) : null;
    final comment = row.comment == true
        ? await _replyTaken(issue, box: true)
        : null;
    if (review == null && comment == null) throw _gone();
    return jsonEncode({...?review, ...?comment});
  }

  /// Delete, on a draft in review [pageId] (A670): takes the one in note
  /// [note]'s thread alone. Returns what [restore] takes.
  ///
  /// Throws [AgentException]: `notFound` for no such review or note, or a
  /// draft that's gone; `invalid` for a review of no PR, or a page its agent
  /// dropped.
  Future<String> dropDraft(int pageId, String note) =>
      _dropReview(pageId, note: note);

  /// Delete, on your reply to project [projectId]'s issue [number] (A670):
  /// takes it alone, its box as it is. Returns what [restore] takes.
  ///
  /// Throws [AgentException]: `notFound` for a reply that's gone; `invalid`
  /// for a project with no repository on GitHub.
  Future<String> dropReply(
    int projectId,
    int number, {
    String? repository,
  }) async => _dropIssue(
    await _reviews._glances.keyOf(projectId, number, repository: repository),
    box: false,
  );

  Future<String> _dropReview(int pageId, {String? note}) async =>
      jsonEncode(await _reviewTaken(pageId, note: note) ?? (throw _gone()));

  Future<String> _dropIssue(_IssueKey key, {required bool box}) async =>
      jsonEncode(await _replyTaken(key, box: box) ?? (throw _gone()));

  /// Takes review [pageId]'s drafts, or the one in [note]'s thread alone; null
  /// for none. What its Undo takes names them: a page's thread keeps every
  /// entry, so they're read there.
  Future<Map<String, Object?>?> _reviewTaken(int pageId, {String? note}) async {
    final taken = await _reviews._github.discarded(pageId, note: note);
    if (taken == null) return null;
    return {'page': pageId, 'drafts': taken.drafts};
  }

  /// Takes your reply to issue [key], and with [box] what's in its box; null
  /// for neither. What its Undo takes holds them, as nothing here keeps them
  /// any more.
  Future<Map<String, Object?>?> _replyTaken(
    _IssueKey key, {
    required bool box,
  }) async {
    final taken = await _reviews._glances.take(key, box: box);
    if (taken == null) return null;
    return {
      'undo': const Uuid().v4(),
      'project': key.projectId,
      'repository': key.repository,
      'number': key.number,
      'reply': taken.reply,
      'box': taken.box,
    };
  }

  /// Undo of the Delete that returned [dropped]: each draft it took is back as
  /// it stood, once, however often it's asked, and whatever you deleted again
  /// since. Where something newer was written meanwhile, that stays.
  ///
  /// Throws [AgentException] `notFound` for one it can't read, as an older
  /// server gave it, whose drafts only that one knew.
  Future<void> restore(String dropped) async {
    await _decisions._read.future;
    final took = _read(dropped);
    var known = false;
    // Your comment first: nothing else keeps it, where a review's thread keeps
    // its drafts, though its agent dropped that since.
    if (took case {
      'undo': final String undo,
      'project': final int projectId,
      'repository': final String repository,
      'number': final int number,
      'reply': final Map<String, Object?>? reply,
      'box': final Map<String, Object?>? box,
    }) {
      known = true;
      await _reviews._glances.putBack(
        _IssueGlances._keyOf(projectId, repository, number),
        undo,
        (
          reply: reply == null ? null : IssueReplyDraft.fromJson(reply),
          box: box == null ? null : ChatDraft.fromJson(box),
        ),
      );
    }
    if (took case {
      'page': final int pageId,
      'drafts': final List<Object?> drafts,
    }) {
      known = true;
      await _restoreReview(pageId, {...drafts.cast<String>()});
    }
    if (known) return;
    throw refusal(
      AgentErrorKind.notFound,
      'this can\'t be undone any more',
      says: 'This can\'t be undone any more.',
    );
  }

  static Object? _read(String dropped) {
    try {
      return jsonDecode(dropped);
    } on FormatException {
      return null;
    }
  }

  /// Puts [drafts], by their ids, back in review [pageId]'s thread, in the
  /// order they were written: each as it was, by whom and when, and as whose
  /// word its thread stood ([_wasYourWord]). Never one that's back already,
  /// one whose note was deleted or holds a newer draft, nor one a Post under
  /// way as it was discarded sent.
  Future<void> _restoreReview(int pageId, Set<String> drafts) =>
      _decisions._write(() async {
        final page = PageService._undropped(await _pages._pageById(pageId));
        final thread = await _pages._threadOf(page);
        final standing = _PullGitHub.draftsIn(thread);
        final gone = deletedIn(thread);
        final done = {
          for (final entry in thread) ...[
            if (entry['kind'] == 'posted') entry['sent'],
            ?entry['restores'],
          ],
        };
        final back = <Map<String, Object?>>[];
        for (final draft in thread) {
          final note = draft['note'];
          if (draft['kind'] != 'draft' ||
              !drafts.contains(draft['id']) ||
              done.contains(draft['id']) ||
              standing.containsKey(note) ||
              gone.contains(note)) {
            continue;
          }
          back.add({
            for (final MapEntry(:key, :value) in draft.entries)
              if (key != 'sendId') key: value,
            'id': 'n${nextEntryNumber(thread) + back.length}',
            'restores': draft['id'],
            'yourWord': _wasYourWord(thread, draft),
          });
        }
        if (back.isNotEmpty) await _pages._addAllToThread(page, back);
      });

  /// Whether the last word where [draft] stood was yours as you discarded it
  /// (A717): what [thread] held until then says it.
  static bool _wasYourWord(
    List<Map<String, Object?>> thread,
    Map<String, Object?> draft,
  ) {
    final note = draft['note'];
    final discarded = thread.indexWhere(
      (entry) => entry['kind'] == 'discard' && entry['note'] == note,
      thread.indexOf(draft),
    );
    final before = discarded < 0 ? thread : thread.sublist(0, discarded);
    return !(standsIn(before)[note]?.agentsLast ?? false);
  }

  static AgentException _gone() => refusal(
    AgentErrorKind.notFound,
    'nothing waits there any more: it was posted or deleted',
    says: 'It was posted or deleted already.',
  );

  /// Ends every watch, once each read under way ended.
  Future<void> close() async {
    _closed = true;
    await _loading?.then((_) {}, onError: (Object _) {});
    await _turns.idle;
    await _told.close();
  }
}
