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
///   author and state kept beside them.
///
/// The rows are read as the first watch opens, then held.
///
/// **A review that closed with its PR** stays while a draft of yours is on
/// it. An agent's drafts alone go with its page
/// ([PageService._closeReview]). One its agent dropped is out of it until
/// its PR's row brings it back.
///
/// **Delete** takes all that's kept here of one row ([drop]), and its Undo
/// puts back each draft as it stood, its words, its author and its time
/// ([restore]). What's begun on GitHub is GitHub's: neither touches it.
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

  /// What each of the last [_dropsKept] drops took, by its Undo.
  final _drops = <String, Future<void> Function()>{};

  static const _dropsKept = 100;

  /// How many drops there were since the server started, whose start tells
  /// their Undos from an earlier one's.
  var _dropped = 0;

  final _started = DateTime.now().microsecondsSinceEpoch.toRadixString(36);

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
    for (final key in {..._pageOf.keys, ..._reviews._lanes.begun}) {
      if (await _reviewRow(key) case final row?) _rows[row.key] = row;
    }
    final issues = <_IssueKey>{
      ...await _reviews._glances.repliesKept(),
      ...await _reviews._issueBoxes.repliesTyped(),
    };
    for (final key in issues) {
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
  /// its row is read again.
  void issueMoved(_IssueKey key) =>
      _again(key.projectId, _replyKey(key), () => _replyRow(key));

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
    final page = _pages._rows[_pageOf[key]];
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
    // What's begun on GitHub alone, on a PR that closed, can't be posted, nor
    // is there anything here to delete.
    if (drafts.isEmpty && (!begun || review?.closed != null)) return null;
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
    final writers = {
      if (begun) null,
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
      posts: review?.closed == null,
      pageId: drafts.isEmpty ? null : page?.id,
      comments: on.where((each) => each == 'line').length,
      replies: on.where((each) => each == 'reply').length,
      summary: on.contains('summary'),
      begun: begun,
      begunComments: begun ? pull?.pendingComments : null,
      words: newest == null ? '' : await _shown(key, '${newest['text'] ?? ''}'),
      writtenAt: newest == null ? null : _atOf(newest),
      byChatId: by,
      by: by == null ? null : _decisions.chatName?.call(by),
      inBox: false,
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
    return kept.length <= _wordsMost
        ? kept
        : String.fromCharCodes(kept.runes.take(_wordsMost));
  }

  static bool _isYou(String author, String? you) =>
      you != null && author.toLowerCase() == you.toLowerCase();

  // ---- Your reply to an issue.

  /// Issue [key]'s row, as the database keeps your reply and its box; null
  /// while neither holds words for GitHub.
  Future<UnpostedRow?> _replyRow(_IssueKey key) async {
    final reply = await _reviews._glances.replyKept(key);
    final typed = await _reviews._issueBoxes.replyTyped(key);
    if (reply == null && typed == null) return null;
    final yours = await _reviews._issueBoxes.subjectOf(key);
    // The box's, unless the reply was kept since.
    final inBox =
        typed != null && (reply == null || typed.at.isAfter(reply.writtenAt));
    // Words of yours in the box beside it make what waits yours.
    final by = typed == null ? reply?.byChatId : null;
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
      words: await _shown(key, inBox ? typed.words : reply!.words),
      writtenAt: inBox ? typed.at : reply!.writtenAt,
      byChatId: by,
      by: by == null ? null : _decisions.chatName?.call(by),
      inBox: inBox,
    );
  }

  // ---- Delete, and its Undo.

  /// Delete: takes away all that's kept here of row [key]: a review's
  /// comments, replies and summary, or a reply and its box's Reply side.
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
    final restore = switch (row.kind) {
      UnpostedKind.reply => await _reviews._glances.dropped(issue),
      _ => await _dropReview(row),
    };
    final dropped = '$_started-${_dropped += 1}';
    _drops[dropped] = restore;
    if (_drops.length > _dropsKept) _drops.remove(_drops.keys.first);
    return dropped;
  }

  /// Undo of the [drop] that returned [dropped]: each draft it took is back
  /// as it stood. Where something newer was written meanwhile, that stays,
  /// so the same Undo again changes nothing.
  ///
  /// Throws [AgentException] `notFound` for one the server forgot, as after
  /// its restart.
  Future<void> restore(String dropped) async {
    final restore = _drops[dropped];
    if (restore == null) {
      throw refusal(
        AgentErrorKind.notFound,
        'this can\'t be undone any more',
        says: 'This can\'t be undone any more.',
      );
    }
    await restore();
  }

  /// Discards every draft of review row [row], in one write of its thread.
  /// Returns its Undo, which puts each back as the last word its thread had,
  /// yours or its agent's (A717).
  Future<Future<void> Function()> _dropReview(UnpostedRow row) async {
    final pageId = row.pageId;
    if (pageId == null) {
      throw DecisionService._invalid(
        'your review of #${row.number} is begun on GitHub, and is deleted '
        'there',
      );
    }
    final drafts = await _decisions._write(() async {
      final page = PageService._undropped(await _pages._pageById(pageId));
      final thread = await _pages._threadOf(page);
      final stands = PageService._standsIn(thread);
      final drafts = {
        for (final MapEntry(key: note, value: draft) in _PullGitHub.draftsIn(
          thread,
        ).entries)
          note: {
            ...draft,
            'yourWord': !(stands[note]?.agentsLast ?? false),
          },
      };
      if (drafts.isEmpty) throw _gone();
      await _pages._addAllToThread(page, [
        for (final note in drafts.keys) {'kind': 'discard', 'note': note},
      ]);
      return drafts;
    });
    return () => _restoreReview(pageId, drafts);
  }

  /// Puts [drafts], discarded together, back in review [pageId]'s thread,
  /// by their notes: each as it was written, by whom and when, and as whose
  /// word its thread stood ([_dropReview]). Never one
  /// whose note was deleted or holds a newer draft, nor one a Post under way
  /// as it was discarded sent.
  Future<void> _restoreReview(
    int pageId,
    Map<String, Map<String, Object?>> drafts,
  ) => _decisions._write(() async {
    final page = PageService._undropped(await _pages._pageById(pageId));
    final thread = await _pages._threadOf(page);
    final standing = _PullGitHub.draftsIn(thread);
    final gone = PageService._deletedIn(thread);
    final sent = {
      for (final entry in thread)
        if (entry['kind'] == 'posted') entry['sent'],
    };
    final back = <Map<String, Object?>>[];
    for (final MapEntry(key: note, value: draft) in drafts.entries) {
      if (standing.containsKey(note) ||
          gone.contains(note) ||
          sent.contains(draft['id'])) {
        continue;
      }
      back.add({
        for (final MapEntry(:key, :value) in draft.entries)
          if (key != 'sendId') key: value,
        'id': 'n${PageService._nextNumber([...thread, ...back])}',
        'restores': draft['id'],
      });
    }
    if (back.isNotEmpty) await _pages._addAllToThread(page, back);
  });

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
