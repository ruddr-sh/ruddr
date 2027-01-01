part of 'decision_service.dart';

/// Who may have written a PR (S1020; [_WorkRows.writersOf]): the branch it comes
/// from, with its repository ([PullCopy.headBranch]), and whether you opened it, as
/// your agents write to GitHub as you.
typedef _Written = ({String? headBranch, bool isYours});

/// A project's work, as Code's Work lists it (S130; review.md, Round 3): a
/// row for each chat's work, each coordinator's team's, and each PR's or
/// local branch's (S283) review a chat holds, each with its faces, its
/// folders or units, what changed, its time and its group, streamed as the
/// rows change (`reviews.work`), one stream's reads per project.
///
/// A chat's row is its review's, once one is open: its files, its marks,
/// its agent's ask and your notes' answers. Before that, it's read from
/// its folders as its review would be ([ReviewService._foldersOf]): what
/// changed there that's its own, nothing marked. A coordinator with
/// members has its team's row instead (S131; [_teamRow]), its units on
/// it; a member has no row of its own, its work being its units; a chat
/// detached from its team has its own. Archived and deleted chats have
/// none, ended ones do.
///
/// A row is read again as its review moves ([ReviewService._workMoved]),
/// as a folder its chat worked in moves (its branch, its base branch or
/// its index), a chat with no row yet's too, so its first change brings
/// its row in, as its chat's agent ends a turn whose folders moved since
/// its last read, or having worked in one that read didn't know (S736), as
/// its chat or a member of its team changes, and as a unit of its team
/// moves (S131). A team's row counts its units in flight and those landed
/// today (S374), read again as your day turns ([_turnDay]), and holds three of
/// those with something to read (S1027; [_unitRowsOf]).
///
/// A project's rows are kept from their first read, in memory and in the
/// database ([WorkKept]; S159): a watch sends them at once, stale or none,
/// even the first after a restart, then reads each again behind them, a
/// few at a time, and says `read` once done. Leaving a project stops its
/// folders' follows and keeps its rows. The branches a row's folders are on
/// tell which chat wrote a PR of yours ([writersOf]; S1020), as they were last
/// read, with no read for it. A row's counts come from its
/// diffs and your marks, never from blame ([ReviewService._workCountOf]),
/// generated code left out (S160).
final class _WorkRows {
  _WorkRows(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// Each project's rows, by its id, then by their keys, from when they
  /// were first read or kept ([_loaded]).
  final _rows = <int, Map<String, WorkRow>>{};

  /// Each project's read of its rows as the database kept them, under
  /// way: one that failed goes, so the next watch reads them again.
  final _loads = <int, Future<Map<String, WorkRow>>>{};

  /// How many streams follow each project.
  final _watchers = <int, int>{};

  /// Each followed project's reading of every row, from its first watch
  /// on, under way or done.
  final _readings = <int, Future<void>>{};

  /// Each followed project's reads of its rows, a few at a time.
  final _reads = <int, _Reads>{};

  /// How many rows of a project are read at once.
  static const _readsAtOnce = 4;

  /// Each project's write of its rows to the database under way, and
  /// those to write again once it ends.
  final _saving = <int, Future<void>>{};
  final _unsaved = <int>{};

  /// The projects whose rows the database doesn't hold as they are, their
  /// last write failed: each reading's end writes them again.
  final _unkept = <int>{};

  /// Each pending unit's round as a team's row with no review read it
  /// ([_roundOf]), by its team's folder, its coordinator and its name, with
  /// what it was read at.
  final _rounds = <(String, int, String), ({String at, _RoundRead? read})>{};

  /// What each row's chat's work held as its folders were last read, by
  /// the row's key, for a chat with no review: a turn whose folders stand
  /// as they stood reads nothing more ([ReviewService._workMovedSince]).
  final _seenWork = <String, _WorkRead>{};

  /// What of each chat moves its row: its project, its team, and whether
  /// it's archived or deleted, by its id.
  final _shapes = <int, (int?, int?, bool, bool)>{};

  /// Each folder a followed chat worked in, followed once whichever rows
  /// hold it: its refs and index, the rows it's read again for, by their
  /// keys, a chat's with no row yet among them, and when it last moved.
  final _follows = <String, _Follow>{};

  /// What each project's watches are told: its rows held, then each one
  /// read again (S171's lift of S159's).
  final _feed = ProjectFeed<WorkEvent>();

  /// The branches on GitHub that the folder each member runs in may be
  /// ([_headsAt]; S1027), by its chat: read as its project's work, or its
  /// coordinator's chat, comes in front, and as it ends a turn. By that folder
  /// alone, never its transcripts, which a team's first read would take whole.
  final _memberHeads = <int, Set<String>>{};

  StreamSubscription<ChatChange>? _chats;
  StreamSubscription<int>? _turns;
  StreamSubscription<int>? _lands;

  /// What reads the teams' rows again as your day turns ([_turnDay]), set
  /// by a team's row's read; null while none waits.
  Timer? _dayTurn;

  /// Whether the server stops: no read and no follow starts from then on.
  var _closed = false;

  /// Project [projectId]'s work, as `reviews.work` streams it: a snapshot
  /// of the rows it holds, at once, then each row as it changes or goes,
  /// and `read` once each was read again since the first watch (S159).
  Stream<WorkEvent> watch(int projectId) {
    var watching = false;
    Future<void>? reading;
    late Map<String, WorkRow> rows;
    return _feed.watch(
      projectId,
      before: () async {
        await _decisions._read.future;
        // Its project's repository as its folder holds it now (S212): one
        // that became a repository's top is adopted as Work reads it.
        try {
          await _decisions.projects?.project(projectId);
        } on AgentException {
          // No such project: its work has no rows.
        }
        _listen();
        watching = true;
        if ((_watchers[projectId] = (_watchers[projectId] ?? 0) + 1) == 1) {
          // Its first watch since none: its rows are read again behind
          // what it sends.
          _readings[projectId] = _loaded(projectId)
              .then((_) => _readMembers(projectId))
              .then((_) => _readAll(projectId))
              .catchError((Object error) {
                _decisions._log.couldNot(
                  'read project $projectId\'s work',
                  error,
                );
              });
          // Its PRs' rows say how each stands now (S1022).
          _reviews._known.cameInFront();
        }
        reading = _readings[projectId]!;
        rows = await _loaded(projectId);
      },
      snapshot: () =>
          WorkEvent(kind: WorkEventKind.snapshot, rows: rows.values.toList()),
      after: () async {
        await reading;
        return WorkEvent(kind: WorkEventKind.read);
      },
      left: () async {
        if (!watching) return;
        if ((_watchers[projectId] = _watchers[projectId]! - 1) == 0) {
          _watchers.remove(projectId);
          await _forget(projectId);
        }
      },
    );
  }

  Future<void> close() async {
    _closed = true;
    _dayTurn?.cancel();
    await _chats?.cancel();
    await _turns?.cancel();
    await _lands?.cancel();
    // Taken first: a read under way may follow or leave a folder as these
    // end, and a follow starting meanwhile stops its own ([_followKey]).
    final refs = [
      for (final follow in _follows.values) ...follow.refs,
    ];
    _follows.clear();
    for (final ref in refs) {
      await ref.stop();
    }
    // The rows' reads under way end, and none that waits starts ([_next]).
    _reads.keys.toList().forEach(_next);
    await Future.wait([
      ..._readings.values,
      for (final reads in _reads.values) reads.idle,
    ]);
    // What's kept is written before the database goes.
    await Future.wait([..._saving.values]);
    await _feed.close();
  }

  /// Follows the chats and the agents' turns, once, and never once closed.
  void _listen() {
    final agents = _decisions.agents;
    if (agents == null || _chats != null || _closed) return;
    _chats = agents.chatChanges.listen((change) {
      // A deleted chat's rows stay until its project's next read.
      final chat = change.chat;
      // Its project, its team, or its archive or delete: its row and its
      // coordinators', before and now.
      final shape = _shapeOf(agents, chat);
      final was = _shapes[chat.id!];
      if (was == shape) return;
      _shapes[chat.id!] = shape;
      for (final projectId in {?was?.$1, ?shape.$1}) {
        if (!_watchers.containsKey(projectId)) continue;
        _queue(projectId, 'chat:${chat.id}');
        for (final coordinator in {?was?.$2, ?shape.$2}) {
          _queue(projectId, 'chat:$coordinator');
        }
      }
    });
    _lands = _decisions.teamUnits?.landMoves.listen(_landsMoved);
    _turns = agents.followWhole(agents.turnsEnded, (chatId) {
      final chat = agents.chat(chatId);
      final projectId = chat?.projectId;
      if (chat == null ||
          projectId == null ||
          !_watchers.containsKey(projectId)) {
        return;
      }
      unawaited(
        _turned(projectId, chat).catchError((Object error) {
          _decisions._log.couldNot('read chat ${chat.id}\'s work', error);
        }),
      );
    });
  }

  /// Chat [chat]'s agent ended a turn: its row, one with no review, is
  /// read again where its folders moved since its last read, whatever
  /// wrote there (S736; [ReviewService._workMovedSince]). A review's row
  /// moves with its review, which looks at its folders itself.
  Future<void> _turned(int projectId, Chat chat) async {
    if (chat.coordinatorChatId != null) return _readMember(chat);
    final key = _keyOfChat(chat);
    // A team's row moves with its units and its folder (S131).
    if (key == null ||
        key.startsWith('team:') ||
        _rows[projectId]?[key]?.pageId != null) {
      return;
    }
    final work = await _decisions.chatWork?.call(chat.id!) ?? ChatWork.none();
    if (await _reviews._workMovedSince(chat.id!, _seenWork[key], work)) {
      _queue(projectId, key);
    }
  }

  /// A unit of coordinator [chatId]'s team moved (S131): its team's row
  /// is read again, where its project is followed.
  void unitMoved(int chatId) {
    final chat = _decisions.agents?.chat(chatId);
    final projectId = chat?.projectId;
    if (chat == null ||
        projectId == null ||
        !_watchers.containsKey(projectId)) {
      return;
    }
    if (_keyOfChat(chat) case final key?) _queue(projectId, key);
  }

  static (int?, int?, bool, bool) _shapeOf(AgentService agents, Chat chat) => (
    chat.projectId,
    chat.coordinatorChatId,
    agents.rowOf(chat.id!)?.archivedAt != null,
    chat.deletedAt != null,
  );

  /// Review [pageId] moved: its row is read again, where its project is
  /// followed.
  void moved(int pageId) {
    final page = _reviews._pages._rows[pageId];
    final row = _reviews._rows[pageId];
    if (page == null || row == null) return;
    final projectId = page.projectId;
    if (!_watchers.containsKey(projectId)) return;
    if (row.source == ReviewSource.pr) {
      _queue(projectId, 'pr:$pageId');
      return;
    }
    if (row.source == ReviewSource.local) {
      _queue(projectId, 'branch:$pageId');
      return;
    }
    // A chat's work's and a team's are their chat's, which always holds
    // them: only a PR's is ever held by none (S567).
    final chatId = page.holder;
    if (chatId == null) return;
    final chat = _decisions.agents?.chat(chatId);
    _queue(
      projectId,
      chat == null ? 'chat:$chatId' : _keyOfChat(chat) ?? 'chat:$chatId',
    );
  }

  /// Whether a device has project [projectId]'s work open.
  bool isWatched(int projectId) => _watchers.containsKey(projectId);

  /// Whether a device has open the work that lists review [pageId]'s row
  /// (S1022).
  bool shows(int pageId) {
    final page = _reviews._pages._rows[pageId];
    return page != null &&
        isWatched(page.projectId) &&
        _keyOfReview(pageId) != null;
  }

  /// What review [pageId]'s PR's card says of how it stands moved (S1022), or the
  /// issues it closes did (S1027): its row says it too, with nothing of it counted
  /// again.
  void said(int pageId) {
    final page = _reviews._pages._rows[pageId];
    final review = _reviews._rows[pageId];
    if (page == null || review == null) return;
    final rows = _rows[page.projectId];
    final row = rows?['pr:$pageId'];
    if (rows == null || row == null || !isWatched(page.projectId)) return;
    final now = row.copyWith(
      pull: _reviews._known.of(review),
      closes: _closesOf(review, row),
      memberChatId: _writerIn(page.projectId, row.chatId, review),
    );
    _toldAs(page.projectId, row, now);
  }

  /// Row [was] of project [projectId] is [now], read from what's known with
  /// nothing of it counted again: it's told where that moved it.
  void _toldAs(int projectId, WorkRow was, WorkRow now) {
    if (jsonEncode(was) == jsonEncode(now)) return;
    _rows[projectId]![was.key] = now;
    _tell(projectId, WorkEvent(kind: WorkEventKind.changed, row: now));
  }

  /// The issues that [review]'s PR closes, as its row says them (S1027): as [was],
  /// its row before, had them, until GitHub gives them, as its list's copy has those
  /// of its own repository alone.
  List<PullRequestIssue> _closesOf(Review review, WorkRow? was) {
    final address = ReviewService._addressOf(review.url!)!;
    final read = _reviews._closes.readOf(address);
    final isWhole = _reviews._known.knownOf(address)?.closing != null;
    return (isWhole ? read : was?.closes ?? read) ?? const [];
  }

  /// The lands of coordinator [chatId]'s units moved, as their checks do (S1027):
  /// the units on its team's row say it, with nothing counted again.
  void _landsMoved(int chatId) {
    final projectId = _decisions.agents?.chat(chatId)?.projectId;
    final row = _rows[projectId]?['team:$chatId'];
    final teamUnits = _decisions.teamUnits;
    final shown = row?.unitRows;
    if (projectId == null ||
        row == null ||
        shown == null ||
        teamUnits == null ||
        !isWatched(projectId)) {
      return;
    }
    final units = {
      for (final unit in teamUnits.unitsOf(chatId)) unit.name: unit,
    };
    _toldAs(
      projectId,
      row,
      row.copyWith(
        unitRows: [
          for (final each in shown)
            switch (units[each.name]) {
              final unit? => _checkedAs(each, teamUnits.checksOf(unit)),
              null => each,
            },
        ],
      ),
    );
  }

  static WorkUnit _checkedAs(
    WorkUnit unit,
    ({int checks, int running})? checks,
  ) => unit.copyWith(checks: checks?.checks, runningChecks: checks?.running);

  /// The key of the row of its project's work that review [pageId] is,
  /// as [_keysOf] lists them and [_chatRow] reads them (A188): a PR's
  /// review's own; a chat's work's ([ReviewService._workOf]), its chat's;
  /// a team's ([ReviewService._teamOf]), its team's. Null for one Work
  /// lists no row of: one dropped, a member's, an archived or deleted
  /// chat's, or one its chat's row doesn't read.
  String? _keyOfReview(int pageId) {
    final page = _reviews._pages._rows[pageId];
    final review = _reviews._rows[pageId];
    if (page == null || review == null || page.droppedAt != null) return null;
    final chatId = page.holder;
    if (chatId == null) return null;
    if (review.source == ReviewSource.pr) return 'pr:$pageId';
    final chat = _decisions.agents?.chat(chatId);
    if (chat == null ||
        chat.projectId != page.projectId ||
        !_reviews._stands(chatId)) {
      return null;
    }
    final key = _keyOfChat(chat);
    final read = key == 'team:$chatId'
        ? _reviews._teamOf(chatId)
        : _reviews._workOf(chatId);
    return key != null && read == pageId ? key : null;
  }

  /// Reads every followed project's teams' rows again as your day turns,
  /// by the server's clock in your time zone (S374), so a unit landed
  /// yesterday leaves their count of today's with no step of a unit: set
  /// once, as a team's row is read, and again by those reads. A timer that
  /// fires before the day turned, as a clock set back makes it, only sets
  /// itself again.
  void _turnDay() {
    if (_closed || _dayTurn != null) return;
    final now = _decisions._now().toLocal();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _dayTurn = _decisions._timer(tomorrow.difference(now), () {
      _dayTurn = null;
      for (final MapEntry(key: projectId, value: rows) in _rows.entries) {
        if (!_watchers.containsKey(projectId)) continue;
        for (final key in [...rows.keys]) {
          if (key.startsWith('team:')) _queue(projectId, key);
        }
      }
    });
  }

  /// The key of [chat]'s row: its team's when it coordinates members,
  /// its own else; null for a member's, which has none.
  String? _keyOfChat(Chat chat) {
    if (chat.coordinatorChatId != null) return null;
    return _membersOf(chat.id!).isEmpty ? 'chat:${chat.id}' : 'team:${chat.id}';
  }

  /// The members of chat [chatId]'s team, not deleted, by their chats'
  /// ids.
  List<int> _membersOf(int chatId) => [
    for (final chat in _decisions.agents?.membersOf(chatId) ?? const <Chat>[])
      if (chat.deletedAt == null) chat.id!,
  ];

  /// Reads row [key] of project [projectId] again, once for all that came
  /// meanwhile, a few rows at a time, and tells it.
  void _queue(int projectId, String key) {
    if (_closed || !_watchers.containsKey(projectId)) return;
    (_reads[projectId] ??= _Reads()).waiting.add(key);
    _next(projectId);
  }

  /// Starts project [projectId]'s reads waiting, as many as may run, one
  /// at a time for each chat, whose row may change its key, or review;
  /// none once no stream follows it.
  void _next(int projectId) {
    final reads = _reads[projectId];
    if (reads == null) return;
    if (_closed || !_watchers.containsKey(projectId)) reads.waiting.clear();
    for (final key in [...reads.waiting]) {
      if (reads.running.length >= _readsAtOnce) break;
      final lane = _laneOf(key);
      if (!reads.running.add(lane)) continue;
      reads.waiting.remove(key);
      unawaited(
        _readOne(projectId, key)
            .catchError((Object error) {
              _decisions._log.couldNot('read the work of $key', error);
            })
            .whenComplete(() {
              reads.running.remove(lane);
              _next(projectId);
            }),
      );
    }
    reads.settle();
  }

  /// What row [key]'s reads run one at a time by: its chat's, whichever
  /// key it has ([_otherKeys]), or its review's.
  static String _laneOf(String key) =>
      key.startsWith('team:') ? 'chat:${key.substring(5)}' : key;

  /// Reads row [key] of project [projectId] as it is now, and tells it, and
  /// the one it took the place of.
  Future<void> _readOne(int projectId, String key) async {
    final rows = _rows[projectId];
    if (rows == null) return;
    final (row: read, :held) = await _readRow(projectId, key);
    final before = _headsIn([
      for (final own in {key, ..._otherKeys(key)}) ?rows[own],
    ]);
    // A chat that came to coordinate or left it moves its row's key: the
    // one it had goes, and what it followed under it.
    for (final stale in {key, ..._otherKeys(key)}) {
      if (stale == read?.key) continue;
      if (rows.remove(stale) != null) {
        _tell(projectId, WorkEvent(kind: WorkEventKind.removed, key: stale));
      }
      if (stale != held) _unfollow(projectId, stale);
    }
    final was = rows[read?.key];
    if (read != null) rows[read.key] = read;
    _branchesMoved(projectId, before, _headsIn([?read]));
    if (read == null) return;
    if (was == null || jsonEncode(was.toJson()) != jsonEncode(read.toJson())) {
      _tell(projectId, WorkEvent(kind: WorkEventKind.changed, row: read));
    }
  }

  /// The other key a chat's row may have had: its own and its team's.
  static List<String> _otherKeys(String key) {
    if (key.startsWith('chat:')) return ['team:${key.substring(5)}'];
    if (key.startsWith('team:')) return ['chat:${key.substring(5)}'];
    return const [];
  }

  /// The chats that wrote [pull], an open PR in project [projectId] (S1020;
  /// github.md, *Issues*, *The list*): for one of yours, as your agents write to
  /// GitHub as you, each whose row here has a folder on the PR's branch, in the
  /// repository it comes from ([PullCopy.headBranch]). Somebody else's PR is none
  /// of theirs.
  List<int> writersOf(int projectId, _Written pull) => [
    for (final row in _rows[projectId]?.values ?? const <WorkRow>[])
      if (isWrittenOn(row.heads, pull)) row.chatId,
  ];

  /// Whether a chat whose folders may be the branches [heads] wrote [pull], by the
  /// rule of [writersOf].
  static bool isWrittenOn(Iterable<String>? heads, _Written pull) =>
      pull.isYours &&
      pull.headBranch != null &&
      (heads?.contains(pull.headBranch) ?? false);

  /// Who may have written [pull], as its list's copy has it.
  static _Written writtenAs(PullCopy pull) => (
    headBranch: pull.headBranch,
    isYours: pull.author == pull.readAs,
  );

  /// Whose [pull] is, seen from chat [chatId], of project [projectId], by the rule of
  /// [writersOf] (S1027): its [own], by [heads], the branches its folders may be on,
  /// as its row there has them where none are given; or else a [member]'s of its team,
  /// by the folder that one runs in.
  ({bool own, int? member}) whoseOf(
    int chatId,
    int? projectId,
    _Written pull, {
    Iterable<String>? heads,
  }) {
    final own = heads == null
        ? projectId != null && writersOf(projectId, pull).contains(chatId)
        : isWrittenOn(heads, pull);
    return (
      own: own,
      member: own
          ? null
          : _membersOf(
              chatId,
            ).where((id) => isWrittenOn(_memberHeads[id], pull)).firstOrNull,
    );
  }

  /// The member whose the PR at [address] is, seen from its coordinator's chat
  /// [chatId], by [whoseOf]: for the door, the chat's Work and the project's alike
  /// (S1027). Who wrote it is as its project's list has it, or as its review's read
  /// gave it, whichever there is. As it [was] said to be while neither is, and once it
  /// ended with that member's folder off its branch.
  int? memberOf(
    int chatId,
    int? projectId,
    _PullAddress address, {
    required int? was,
    Iterable<String>? heads,
  }) {
    final known = _reviews._known.knownOf(address);
    final copy = _reviews._lanes.copiesOf(address).firstOrNull;
    final pull = copy == null ? known?.from : writtenAs(copy);
    if (pull == null) return was;
    return whoseOf(chatId, projectId, pull, heads: heads).member ??
        (known?.over == null ? null : was);
  }

  /// The member of coordinator [chatId]'s team whose PR [review] is of, in
  /// project [projectId] (S1027; [memberOf]); as its row said before, once it closed.
  int? _writerIn(int projectId, int chatId, Review review) {
    final was = _rows[projectId]?['pr:${review.pageId}']?.memberChatId;
    if (review.closed != null) return was;
    return memberOf(
      chatId,
      projectId,
      ReviewService._addressOf(review.url!)!,
      was: was,
    );
  }

  /// Reads which branch the folder of each member of project [projectId]'s teams
  /// is on ([_memberHeads]).
  Future<void> _readMembers(int projectId) => _readTeam([
    for (final chat in _decisions.agents?.chats.values ?? const <Chat>[])
      if (chat.projectId == projectId &&
          chat.coordinatorChatId != null &&
          _reviews._stands(chat.id!))
        chat.id!,
  ]);

  /// Reads which branch the folder of each of [members] is on.
  Future<void> _readTeam(List<int> members) => Future.wait([
    for (final id in members)
      if (_decisions.agents?.chat(id) case final chat?) _readMember(chat),
  ]);

  /// Reads which branch the folder of member [chat] is on: where that moved, the
  /// PRs of its coordinator's say whose each is again, and what the chats in front
  /// are on is read.
  Future<void> _readMember(Chat chat) async {
    final Set<String> heads;
    try {
      heads = {...await _headsAt(chat.cwd)};
    } on Object catch (error) {
      _decisions._log.couldNot('read member ${chat.id}\'s branch', error);
      return;
    }
    final before = _memberHeads[chat.id!] ?? const {};
    _memberHeads[chat.id!] = heads;
    if (before.length == heads.length && before.containsAll(heads)) return;
    final rows = _rows[chat.projectId]?.values ?? const <WorkRow>[];
    for (final row in [...rows]) {
      if (row.kind == WorkRowKind.pr && row.chatId == chat.coordinatorChatId) {
        said(row.pageId!);
      }
    }
    _reviews._ons.moved();
  }

  /// The branches on GitHub that [folder]'s own may be ([_headsOf]): none for one
  /// on no branch, or in no repository.
  Future<List<String>> _headsAt(String folder) async {
    final top = await _reviews._topOf(folder);
    if (top == null) return const [];
    final branch = await _reviews._git.branchOf(top);
    return branch == null
        ? const []
        : _headsOf([(folder: top, branch: branch)]);
  }

  /// The branches on GitHub that the folders of [rows] may be ([writersOf]).
  static Set<String> _headsIn(Iterable<WorkRow> rows) => {
    for (final row in rows) ...?row.heads,
  };

  /// The branches on GitHub that [folders]' may be, each a folder with the branch
  /// it's on ([_OnGitHub.branchesOf]; S1020), for a chat's row or its team's.
  Future<List<String>> _headsOf(
    Iterable<({String folder, String branch})> folders,
  ) async => [
    for (final (:folder, :branch) in folders)
      ...await _reviews._onGitHub.branchesOf(folder, branch),
  ];

  /// A row of project [projectId] was on the branches [before], and is on
  /// [now]: the issues whose PR is on one it came to or left are told (S1020), and
  /// the chats in front what they're on (S1027).
  void _branchesMoved(int projectId, Set<String> before, Set<String> now) {
    final moved = {...before.difference(now), ...now.difference(before)};
    if (moved.isEmpty) return;
    _reviews._issueLists.branchesMoved(projectId, moved);
    _reviews._ons.moved();
  }

  /// Tells [event] to the project's streams, and keeps its rows as they
  /// are now.
  void _tell(int projectId, WorkEvent event) {
    _feed.tell(projectId, event);
    _save(projectId);
  }

  /// Project [projectId]'s rows, as the database kept them when none was
  /// read since the server started (S159).
  Future<Map<String, WorkRow>> _loaded(int projectId) async {
    if (_rows[projectId] case final rows?) return rows;
    final load = _loads[projectId] ??= _load(projectId);
    try {
      return _rows[projectId] ??= await load;
    } finally {
      if (identical(_loads[projectId], load)) {
        _loads.remove(projectId)?.ignore();
      }
    }
  }

  Future<Map<String, WorkRow>> _load(int projectId) async {
    final kept = await _decisions.withSession(
      (session) => WorkKept.db.findFirstRow(
        session,
        where: (t) => t.projectId.equals(projectId),
      ),
    );
    return {
      for (final row in kept?.rows ?? const <WorkRow>[])
        // One kept before S1027 says none, till it's read.
        row.key: row.closes == null ? row.copyWith(closes: const []) : row,
    };
  }

  /// Writes project [projectId]'s rows to the database as they are now,
  /// once more for all that changed meanwhile (S159).
  void _save(int projectId) {
    if (_saving.containsKey(projectId)) {
      _unsaved.add(projectId);
      return;
    }
    _saving[projectId] = () async {
      do {
        _unsaved.remove(projectId);
        final rows = [...?_rows[projectId]?.values];
        try {
          await _decisions.withSession(
            (session) => WorkKept.db.upsertRow(
              session,
              WorkKept(projectId: projectId, rows: rows),
              conflictColumns: (t) => [t.projectId],
              updateColumns: (t) => [t.rows],
            ),
          );
          if (!_unsaved.contains(projectId)) _unkept.remove(projectId);
        } on Object catch (error) {
          _unkept.add(projectId);
          _decisions._log('could not keep project $projectId\'s work: $error');
        }
      } while (_unsaved.contains(projectId));
      // This write's own future, done once it returns.
      unawaited(_saving.remove(projectId));
    }();
  }

  /// Reads every row of project [projectId] again, a few at a time, and
  /// drops those whose chat or review went; once no stream follows it, no
  /// more, and its rows stay as they were.
  Future<void> _readAll(int projectId) async {
    for (final key in _keysOf(projectId)) {
      _queue(projectId, key);
    }
    await _reads[projectId]?.idle;
    // Rows the database failed to keep, nothing told since, as rows read
    // again unchanged or as gone leave them, are written now.
    if (_unkept.contains(projectId)) _save(projectId);
    final rows = _rows[projectId];
    if (rows == null || !_watchers.containsKey(projectId)) return;
    final now = _keysOf(projectId);
    for (final key in [...rows.keys]) {
      if (now.contains(key)) continue;
      _branchesMoved(projectId, _headsIn([?rows.remove(key)]), const {});
      _tell(projectId, WorkEvent(kind: WorkEventKind.removed, key: key));
      _unfollow(projectId, key);
    }
  }

  /// The keys of project [projectId]'s rows as its chats and reviews are
  /// now: a chat's or its team's, a PR's review's, and a local branch's
  /// (S283); none of a review no chat holds (S567), which its PR's row
  /// opens, and which an app before it reads as no chat's.
  Set<String> _keysOf(int projectId) => {
    for (final chat in _decisions.agents?.chats.values ?? const <Chat>[])
      if (chat.projectId == projectId && _reviews._stands(chat.id!))
        ?_keyOfChat(chat),
    for (final MapEntry(key: pageId, value: review) in _reviews._rows.entries)
      if (_reviews._pages._rows[pageId] case final page?
          when page.projectId == projectId &&
              page.droppedAt == null &&
              page.holder != null)
        ?switch (review.source) {
          ReviewSource.pr => 'pr:$pageId',
          ReviewSource.local => 'branch:$pageId',
          _ => null,
        },
  };

  /// Stops following the folders of project [projectId]'s chats, those
  /// with no row too, once no stream follows it and its reads under way
  /// end. Its rows stay, kept (S159).
  Future<void> _forget(int projectId) async {
    _next(projectId);
    await _reads[projectId]?.idle;
    if (_watchers.containsKey(projectId)) return;
    final keys = {
      ...?_rows[projectId]?.keys,
      for (final follow in _follows.values)
        for (final (followed, key) in follow.rows)
          if (followed == projectId) key,
    };
    for (final key in keys) {
      _unfollow(projectId, key);
    }
  }

  /// Row [key] of project [projectId] as it is now, null for none, and the
  /// key its chat's folders are followed under ([_followKey]), null for
  /// none: a chat's with no row yet still follows those it worked in, so
  /// its first change brings its row in.
  Future<({WorkRow? row, String? held})> _readRow(
    int projectId,
    String key,
  ) async {
    // What its folders' follows check moves since (S159).
    final since = serverNow();
    final colon = key.indexOf(':');
    final id = int.tryParse(key.substring(colon + 1));
    if (id == null) return (row: null, held: null);
    if (key.startsWith('pr:')) {
      return (row: await _pullRow(projectId, id), held: null);
    }
    if (key.startsWith('branch:')) {
      return (row: await _localRow(projectId, id), held: null);
    }
    final chat = _decisions.agents?.chat(id);
    final own =
        chat == null || chat.projectId != projectId || !_reviews._stands(id)
        ? null
        : _keyOfChat(chat);
    final row = own == null ? null : await _chatRow(chat!);
    if (own != null) {
      // A review's row follows nothing itself: its review's moves move it.
      await _followKey(
        projectId,
        own,
        row?.pageId != null ? const {} : {...?_seenWork[own]?.followed},
        since: since,
      );
    }
    return (row: row, held: own);
  }

  /// The row of a PR's review [pageId]; null for one dropped, held by no
  /// chat (S567), or not project [projectId]'s, and until its code came in
  /// (S712), which its first reading never waits for: it's listed as it
  /// comes ([ReviewService._bringCodeIn]).
  Future<WorkRow?> _pullRow(int projectId, int pageId) async {
    final page = _reviews._pages._rows[pageId];
    final review = _reviews._rows[pageId];
    final chatId = page?.holder;
    if (page == null ||
        review == null ||
        chatId == null ||
        page.projectId != projectId ||
        page.droppedAt != null ||
        ReviewService._awaitsCode(review)) {
      return null;
    }
    final address = ReviewService._addressOf(review.url!)!;
    await _reviews._closes.again(address);
    // What nobody asked yet is asked at once, as a card that comes in front is.
    if (review.closed == null &&
        shows(pageId) &&
        !_reviews._known.wasClosingAsked(address)) {
      _reviews._known.cameInFront();
    }
    final key = 'pr:$pageId';
    return _rowOf(
      key: key,
      kind: WorkRowKind.pr,
      chatId: chatId,
      pageId: pageId,
      faces: [chatId],
      folders: [
        WorkFolder(
          name: review.url?.split('/').skip(3).take(2).join('/') ?? '',
          branch: review.branch,
          uncommitted: false,
        ),
      ],
      title: review.title,
      count: await _reviews._workCountOf(pageId),
      at: review.askedAt,
    ).copyWith(
      closes: _closesOf(review, _rows[projectId]?[key]),
      memberChatId: _writerIn(projectId, chatId, review),
    );
  }

  /// The row of a local branch's review [pageId] (S283), as a chat's work's
  /// is drawn: its chat's face, its repository's folder by its name and
  /// the branch, or that what it holds isn't committed yet; null for one
  /// dropped, held by no chat, or not project [projectId]'s.
  Future<WorkRow?> _localRow(int projectId, int pageId) async {
    final page = _reviews._pages._rows[pageId];
    final review = _reviews._rows[pageId];
    final chatId = page?.holder;
    if (page == null ||
        review == null ||
        chatId == null ||
        page.projectId != projectId ||
        page.droppedAt != null) {
      return null;
    }
    return _rowOf(
      key: 'branch:$pageId',
      kind: WorkRowKind.branch,
      chatId: chatId,
      pageId: pageId,
      faces: [chatId],
      folders: [
        WorkFolder(
          name: ReviewService._repositoryNameOf(review.repository!),
          branch: review.branch,
          uncommitted: review.uncommitted != null,
        ),
      ],
      count: await _reviews._workCountOf(pageId),
      at: review.askedAt,
    );
  }

  /// The row of [chat]'s work, or its team's ([_teamRow]); null for a
  /// chat with no review whose folders hold none of its work, or whose
  /// review closed holding them as they are (S291;
  /// [ReviewService._heldAtClose]).
  Future<WorkRow?> _chatRow(Chat chat) async {
    final chatId = chat.id!;
    final members = _membersOf(chatId);
    if (members.isNotEmpty) return _teamRow(chat, members);
    final key = 'chat:$chatId';
    final faces = [chatId];
    const kind = WorkRowKind.chat;
    final work = await _decisions.chatWork?.call(chatId) ?? ChatWork.none();
    final pageId = _reviews._workOf(chatId);
    if (pageId != null && _reviews._pages._rows[pageId]?.droppedAt == null) {
      final review = _reviews._rows[pageId]!;
      final count = await _reviews._workCountOf(pageId);
      final folders = _reviews._folders[pageId] ?? const <ReviewFolder>[];
      _seenWork.remove(key);
      return _rowOf(
        key: key,
        kind: kind,
        chatId: chatId,
        pageId: pageId,
        faces: faces,
        folders: [
          for (final folder in folders)
            WorkFolder(
              name: ReviewService._nameOf(folder.folder),
              branch: folder.branch,
              uncommitted: folder.uncommitted != null,
            ),
        ],
        count: count,
        at: _latest([
          review.askedAt,
          _lastWrite(work, [for (final folder in folders) folder.folder]),
        ]),
        heads: await _headsOf([
          for (final folder in folders)
            (folder: folder.folder, branch: folder.branch),
        ]),
      );
    }
    // No review yet: its folders as its review would read them.
    final anchor = await _reviews._topOf(chat.cwd) ?? chat.cwd;
    final seen = _seenWork[key] = _WorkRead();
    final folders = await _reviews._foldersOf(
      chatId,
      anchor: anchor,
      read: seen,
    );
    // Its review closed, its work done, until a folder moves (S291).
    if (pageId != null && _reviews._heldAtClose(pageId, folders)) return null;
    var files = 0;
    var added = 0;
    var removed = 0;
    for (final folder in folders) {
      final leftOut = await _reviews._leftOutIn(
        chatId,
        chat.projectId,
        ReviewService._folderEndsOf(folder),
        work,
      );
      final at = folder.uncommitted ?? folder.head;
      final changed = [
        for (final file in await _reviews._numstatOf(
          folder.folder,
          folder.base,
          at,
        ))
          if (!leftOut.contains(file.path) &&
              (file.from == null || !leftOut.contains(file.from)))
            file,
      ];
      // Generated code left out, as its review's counts leave it (S160).
      final (generated: _, :apart) = await _reviews._apartIn(
        folder.folder,
        base: folder.base,
        at: at,
        paths: [for (final file in changed) file.path],
        others: [for (final file in changed) ?file.from],
      );
      for (final file in changed) {
        if (apart.contains(file.path)) continue;
        files++;
        added += file.added;
        removed += file.removed;
      }
    }
    if (files == 0) return null;
    return WorkRow(
      key: key,
      kind: kind,
      chatId: chatId,
      faces: faces,
      folders: [
        for (final folder in folders)
          WorkFolder(
            name: ReviewService._nameOf(folder.folder),
            branch: folder.branch,
            uncommitted: folder.uncommitted != null,
          ),
      ],
      units: const [],
      files: files,
      added: added,
      removed: removed,
      at: _lastWrite(work, [for (final folder in folders) folder.folder]),
      group: ReviewGroup.toReview,
      closes: const [],
      heads: await _headsOf([
        for (final folder in folders)
          (folder: folder.folder, branch: folder.branch),
      ]),
    );
  }

  /// The row of coordinator [chat]'s team (S131; review.md, Round 3): its
  /// faces, its [members]' after its own; its units with a patch, not
  /// landed, by name; how many are in flight and how many landed today
  /// (S374; [_countsOf]); its folder and its branch; and what changed, its
  /// review's once one is open, else what landed on its branch beyond its
  /// default branch and each unit's latest patch, nothing marked; when its
  /// units were last handed in. With no review, its folder is followed, so
  /// a land moves it.
  Future<WorkRow> _teamRow(Chat chat, List<int> members) async {
    await _decisions.teamUnits?.whole;
    final row = await _teamRowRead(chat, members);
    final (:inFlight, :landedToday) = _countsOf(
      _decisions.teamUnits?.unitsOf(chat.id!) ?? const <TeamUnit>[],
    );
    _turnDay();
    return row.copyWith(inFlight: inFlight, landedToday: landedToday);
  }

  /// Of a team's [units], how many are in flight, started and neither
  /// landed nor dropped, and how many landed today, by the server's clock
  /// in your time zone (S374; review.md, Round 3: "a team · 4 units in
  /// flight, 3 landed today"): not one that ended in a report, which landed
  /// nothing (S794).
  ({int inFlight, int landedToday}) _countsOf(List<TeamUnit> units) {
    final now = _decisions._now().toLocal();
    bool today(DateTime at) {
      final local = at.toLocal();
      return local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }

    return (
      inFlight: units
          .where(
            (unit) =>
                unit.startedAt != null &&
                unit.status != UnitStatus.landed &&
                unit.status != UnitStatus.dropped,
          )
          .length,
      landedToday: units
          .where(
            (unit) =>
                unit.status == UnitStatus.landed &&
                !UnitRows.isReport(unit) &&
                switch (unit.landedAt) {
                  final at? => today(at),
                  null => false,
                },
          )
          .length,
    );
  }

  /// [_teamRow]'s row but its counts.
  Future<WorkRow> _teamRowRead(Chat chat, List<int> members) async {
    final chatId = chat.id!;
    final key = 'team:$chatId';
    final faces = [chatId, ...members];
    final teamUnits = _decisions.teamUnits;
    final units = [
      for (final unit in teamUnits?.unitsOf(chatId) ?? const <TeamUnit>[])
        if (unit.status != UnitStatus.landed &&
            unit.status != UnitStatus.dropped &&
            unit.round > 0)
          unit,
    ];
    final done = _latest([for (final unit in units) unit.doneAt]);
    final pageId = _reviews._teamOf(chatId);
    if (pageId != null && _reviews._pages._rows[pageId]?.droppedAt == null) {
      final review = _reviews._rows[pageId]!;
      final count = await _reviews._workCountOf(pageId);
      final waiting = await _reviews._unitsWaitingIn(
        _reviews._pages._rows[pageId]!,
      );
      final read = [
        for (final unit
            in _reviews._unitViews(pageId) ?? const <ReviewUnitView>[])
          unit.name,
      ];
      final (:shown, :more) = _unitRowsOf(
        chatId,
        read.where(
          (name) => count.leftIn.contains(name) || waiting.contains(name),
        ),
        waiting: waiting,
      );
      _seenWork.remove(key);
      return _rowOf(
        key: key,
        kind: WorkRowKind.team,
        chatId: chatId,
        pageId: pageId,
        faces: faces,
        folders: [
          WorkFolder(
            name: ReviewService._nameOf(review.folder),
            branch: review.branch,
            uncommitted: false,
          ),
        ],
        units: read,
        count: count,
        at: _latest([review.askedAt, done]),
        heads: await _headsOf([
          (folder: review.folder, branch: review.branch),
        ]),
      ).copyWith(unitRows: shown, moreUnits: more);
    }
    // No review yet: what landed, and each unit's latest round, as its
    // review reads it. Its units' place (S134).
    final top = await _reviews._teamTopOf(chatId, chat.cwd) ?? chat.cwd;
    (_seenWork[key] = _WorkRead()).followed.add(top);
    final landed = await _reviews._landedIn(top);
    var files = 0;
    var added = 0;
    var removed = 0;
    // Generated code left out, as its review's counts leave it (S160): by
    // what the folder's head sets apart, and a file's header there.
    Future<void> count(
      List<({String path, String? from, int added, int removed})> changed, {
      required String base,
      required String at,
    }) async {
      final (generated: _, :apart) = await _reviews._apartIn(
        top,
        base: base,
        at: at,
        paths: [for (final file in changed) file.path],
        others: [for (final file in changed) ?file.from],
      );
      for (final file in changed) {
        if (apart.contains(file.path)) continue;
        files++;
        added += file.added;
        removed += file.removed;
      }
    }

    if (landed != null && landed.base != landed.head) {
      await count(
        await _reviews._git.numstat(top, landed.base, landed.head),
        base: landed.base,
        at: landed.head,
      );
    }
    final names = <String>[];
    for (final unit in units) {
      final patch = teamUnits!.patchOf(unit, unit.round);
      if (!await File(patch).exists()) continue;
      try {
        // A round whose patches apply nowhere is one its review leaves
        // out too.
        final round = await _roundOf(top, unit, teamUnits, chatId: chatId);
        if (round == null) continue;
        names.add(unit.name);
        await count(
          await _reviews._git.numstat(top, round.base, round.head),
          base: round.base,
          at: round.head,
        );
      } on ReviewGitException catch (error) {
        _decisions._log('${unit.name}\'s round can\'t be read: $error');
      }
    }
    final (:shown, :more) = _unitRowsOf(chatId, names, waiting: const {});
    return WorkRow(
      key: key,
      kind: WorkRowKind.team,
      chatId: chatId,
      faces: faces,
      folders: [
        if (landed != null)
          WorkFolder(
            name: ReviewService._nameOf(top),
            branch: landed.branch,
            uncommitted: false,
          ),
      ],
      units: names,
      files: files,
      added: added,
      removed: removed,
      at: done,
      group: files == 0 ? ReviewGroup.reviewed : ReviewGroup.toReview,
      closes: const [],
      unitRows: shown,
      moreUnits: more,
      heads: await _headsOf([
        if (landed != null) (folder: top, branch: landed.branch),
      ]),
    );
  }

  /// How many units hang from a team's row (review.md, *A team's units hang from
  /// its row*): the rest are a number.
  static const _unitsShown = 3;

  /// Those of coordinator [chatId]'s units [named], which have something to read,
  /// that hang from its team's row (S1027), and how many more there are: those
  /// [waiting] on you first, then the one handed in last.
  ({List<WorkUnit> shown, int more}) _unitRowsOf(
    int chatId,
    Iterable<String> named, {
    required Set<String> waiting,
  }) {
    final teamUnits = _decisions.teamUnits;
    final names = named.toSet();
    final units = [
      for (final unit in teamUnits?.unitsOf(chatId) ?? const <TeamUnit>[])
        if (names.contains(unit.name)) unit,
    ];
    DateTime handedIn(TeamUnit unit) => unit.doneAt ?? unit.addedAt;
    units.sort((a, b) {
      final (first, second) = (
        waiting.contains(a.name),
        waiting.contains(b.name),
      );
      if (first != second) return first ? -1 : 1;
      final byTime = handedIn(b).compareTo(handedIn(a));
      return byTime != 0 ? byTime : b.id!.compareTo(a.id!);
    });
    final members = {
      for (final chat in _decisions.agents?.membersOf(chatId) ?? const <Chat>[])
        if (chat.deletedAt == null) ?chat.memberName: chat.id!,
    };
    return (
      shown: [
        for (final unit in units.take(_unitsShown))
          _checkedAs(
            WorkUnit(
              name: unit.name,
              title: unit.title,
              memberChatId: members[unit.member],
              status: unit.status,
              waits: waiting.contains(unit.name) ? WorkWaits.answer : null,
            ),
            teamUnits!.checksOf(unit),
          ),
      ],
      more: math.max(0, units.length - _unitsShown),
    );
  }

  /// Pending [unit]'s latest round in its team's [folder], as its review
  /// reads it ([ReviewService._roundRead]): its base and head, its patches
  /// applied over HEAD and the units it's built over, so its new files'
  /// headers and its own `.review.yaml` are read as it holds them (S160).
  /// Kept while HEAD, its round and those of the units under it stay,
  /// each as the patch it lands as (S513; [TeamUnit.patchSha]), read again
  /// once one moves. Null when its patches apply nowhere.
  Future<_RoundRead?> _roundOf(
    String folder,
    TeamUnit unit,
    TeamUnits teamUnits, {
    required int chatId,
  }) async {
    final at = [
      await _reviews._git.commitOf(folder, 'HEAD'),
      '${unit.round}:${unit.patchSha}',
      for (final each in teamUnits.overOf(unit))
        '${each.name}:${each.round}:${each.patchSha}',
    ].join(' ');
    // A unit is its coordinator's: two teams may share a folder.
    final key = (folder, chatId, unit.name);
    if (_rounds[key] case (at: final was, :final read) when was == at) {
      return read;
    }
    final read = await _reviews._roundRead(
      folder,
      unit,
      unit.round,
      of: 'chat $chatId\'s work',
    );
    _rounds[key] = (at: at, read: read);
    return read;
  }

  /// A row read from its review, as Code's Work counts it ([count]; S159):
  /// its files and their lines, generated code's left out, and its group.
  /// Waiting on you, as its review's page says it too
  /// ([ReviewService._waitsOf]); To review, a change you haven't marked, or
  /// a commit since your review; Reviewed, else. A review that closed, its
  /// row kept for your words on it, is Reviewed whatever waits, marked
  /// with its close, and carries why its threads wait on you, as a dot on
  /// one with a thread for you (S291; review.md, A PR's review closes with
  /// its PR).
  WorkRow _rowOf({
    required String key,
    required WorkRowKind kind,
    required int chatId,
    required int pageId,
    required List<int> faces,
    required List<WorkFolder> folders,
    List<String> units = const [],
    String? title,
    required _WorkCount count,
    required DateTime? at,
    List<String>? heads,
  }) {
    final review = _reviews._rows[pageId];
    final closed = review?.closed;
    final waits = count.waits?.why;
    final group = _ReviewCards.standsAs(
      closed: closed != null,
      waits: waits != null,
      left: count.left,
    );
    return WorkRow(
      key: key,
      kind: kind,
      chatId: chatId,
      pageId: pageId,
      faces: faces,
      folders: folders,
      units: units,
      title: title,
      files: count.files,
      added: count.added,
      removed: count.removed,
      at: at,
      group: group,
      waits: waits,
      closed: closed,
      heads: heads,
      pull: review == null ? null : _reviews._known.of(review),
      closes: const [],
    );
  }

  /// When [work]'s agent last wrote a file in one of [folders]; null for
  /// none known.
  static DateTime? _lastWrite(ChatWork work, List<String> folders) => _latest([
    for (final MapEntry(key: path, value: at) in work.wrote.entries)
      if (folders.any((folder) => path.startsWith('$folder/'))) at,
  ]);

  static DateTime? _latest(Iterable<DateTime?> times) {
    DateTime? latest;
    for (final at in times) {
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    return latest;
  }

  /// Follows [folders] for row [key] of project [projectId], each once
  /// whichever rows hold it, and stops following those it no longer
  /// holds. A row is read again only for what moved since its read began,
  /// [since] (S159): a follow that starts reads its rows again once it
  /// starts, when its folder's index or refs were written since
  /// ([ReviewService._followOne]); a row that takes one already running,
  /// once it holds it, when it moved since. None starts once the server
  /// stops ([close]), a read under way then too.
  Future<void> _followKey(
    int projectId,
    String key,
    Set<String> folders, {
    required DateTime since,
  }) async {
    if (_closed) return;
    final holder = (projectId, key);
    for (final MapEntry(key: folder, value: follow)
        in _follows.entries.toList()) {
      if (follow.rows.contains(holder) && !folders.contains(folder)) {
        follow.rows.remove(holder);
        if (follow.rows.isEmpty) await _stop(folder);
      }
    }
    var moved = false;
    for (final folder in folders) {
      // Closed while one it left ended, or one before this started (S930).
      if (_closed) return;
      final known = _follows[folder];
      if (known != null) {
        if (known.rows.add(holder) && known.movedSince(since)) moved = true;
        continue;
      }
      final follow = _follows[folder] = _Follow({holder});
      follow.refs.addAll(
        await _reviews._followOne(
          folder,
          moved: () {
            follow.movedAt = serverNow();
            for (final (projectId, key) in [...follow.rows]) {
              _queue(projectId, key);
            }
          },
          failed: (error) =>
              _decisions._log('could not watch $folder for its work: $error'),
          since: since,
        ),
      );
      if (_follows[folder] != follow) {
        for (final ref in follow.refs) {
          await ref.stop();
        }
      }
    }
    if (moved) _queue(projectId, key);
  }

  /// Stops row [key] of project [projectId] holding its folders.
  void _unfollow(int projectId, String key) {
    final holder = (projectId, key);
    for (final MapEntry(key: folder, value: follow)
        in _follows.entries.toList()) {
      if (follow.rows.remove(holder) && follow.rows.isEmpty) {
        unawaited(_stop(folder));
      }
    }
    _seenWork.remove(key);
  }

  Future<void> _stop(String folder) async {
    for (final ref in _follows.remove(folder)?.refs ?? const <RefFollow>[]) {
      await ref.stop();
    }
  }
}

/// A folder of Code's Work followed (S130): its refs and index, the rows
/// it's read again for, by their projects and keys, and when it last moved
/// (S159).
final class _Follow {
  _Follow(this.rows);

  final refs = <RefFollow>[];
  final Set<(int, String)> rows;
  DateTime? movedAt;

  /// Whether it moved at or after [since], to the millisecond.
  bool movedSince(DateTime since) =>
      movedAt != null &&
      !movedAt!.isBefore(
        DateTime.fromMillisecondsSinceEpoch(since.millisecondsSinceEpoch),
      );
}

/// A project's reads of its rows (S159): the keys waiting, in the order
/// they came, and the chats and reviews whose read runs, a few at a time;
/// and what waits for none to be left.
final class _Reads {
  final waiting = <String>{};
  final running = <String>{};
  final _idle = <Completer<void>>[];

  /// Done once nothing waits or runs.
  Future<void> get idle {
    if (waiting.isEmpty && running.isEmpty) return Future.value();
    final done = Completer<void>();
    _idle.add(done);
    return done.future;
  }

  /// Tells those waiting for none to be left, once none is.
  void settle() {
    if (waiting.isNotEmpty || running.isNotEmpty) return;
    for (final done in _idle) {
      done.complete();
    }
    _idle.clear();
  }
}
