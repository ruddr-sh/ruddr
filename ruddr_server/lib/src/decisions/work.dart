part of 'decision_service.dart';

/// A project's work, as Code's Work lists it (S130; review.md, Round 3): a
/// row for each chat's work, each coordinator's team's and each PR's
/// review a chat holds, each with its faces, its folders or units, what
/// changed, its time and its group, streamed as the rows change
/// (`reviews.work`), one stream's reads per project.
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
/// its row in, as its chat's agent ends a turn having worked in a folder
/// its row doesn't hold, as its chat or a member of its team changes, and
/// as a unit of its team moves (S131).
final class _WorkRows {
  _WorkRows(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// Each followed project's rows, by its id, then by their keys.
  final _rows = <int, Map<String, WorkRow>>{};

  /// How many streams follow each project.
  final _watchers = <int, int>{};

  /// Each followed project's reads, one at a time.
  final _queues = <int, Future<void>>{};

  /// The rows waiting to be read again, by project: their keys.
  final _queued = <int, Set<String>>{};

  /// What each row's chat's work held as its folders were last read, by
  /// the row's key, for a chat with no review: a turn with no new folder
  /// and no write of its tools since reads nothing more.
  final _seenWork = <String, _WorkRead>{};

  /// What of each chat moves its row: its project, its team, and whether
  /// it's archived or deleted, by its id.
  final _shapes = <int, (int?, int?, bool, bool)>{};

  /// Each folder a followed chat worked in, followed once whichever rows
  /// hold it: its refs and index, and the rows it's read again for, by
  /// their keys, a chat's with no row yet among them.
  final _follows =
      <String, ({List<RefFollow> refs, Set<(int, String)> rows})>{};

  final _events =
      StreamController<({int projectId, WorkEvent event})>.broadcast(
        sync: true,
      );

  StreamSubscription<Chat>? _chats;
  StreamSubscription<FleetEvent>? _turns;

  /// Whether the server stops: no read and no follow starts from then on.
  var _closed = false;

  /// Project [projectId]'s work, as `reviews.work` streams it: a snapshot
  /// of its rows, then each row as it changes, and each that goes.
  Stream<WorkEvent> watch(int projectId) {
    StreamSubscription<WorkEvent>? changes;
    var cancelled = false;
    var watching = false;
    late final StreamController<WorkEvent> controller;
    controller = StreamController<WorkEvent>(
      onListen: () async {
        try {
          await _decisions._read.future;
          _listen();
          watching = true;
          _watchers[projectId] = (_watchers[projectId] ?? 0) + 1;
          await _inProject(projectId, () async {
            if (!_rows.containsKey(projectId)) await _readAll(projectId);
            if (cancelled) return;
            controller.add(
              WorkEvent(
                kind: WorkEventKind.snapshot,
                rows: _rows[projectId]!.values.toList(),
              ),
            );
            changes = _events.stream
                .where((told) => told.projectId == projectId)
                .map((told) => told.event)
                .listen(controller.add, onDone: controller.close);
          });
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () async {
        cancelled = true;
        await changes?.cancel();
        if (!watching) return;
        if ((_watchers[projectId] = _watchers[projectId]! - 1) == 0) {
          _watchers.remove(projectId);
          await _inProject(projectId, () => _forget(projectId));
        }
      },
    );
    return controller.stream;
  }

  Future<void> close() async {
    _closed = true;
    await _chats?.cancel();
    await _turns?.cancel();
    // Taken first: a read under way may follow or leave a folder as these
    // end, and a follow starting meanwhile stops its own ([_followKey]).
    final refs = [
      for (final follow in _follows.values) ...follow.refs,
    ];
    _follows.clear();
    for (final ref in refs) {
      await ref.stop();
    }
    await _events.close();
  }

  /// Follows the chats and the agents' turns, once.
  void _listen() {
    final agents = _decisions.agents;
    if (agents == null || _chats != null) return;
    _chats = agents.chatChanges.listen((chat) {
      // Its project, its team, or its archive or delete: its row and its
      // coordinators', before and now.
      final shape = _shapeOf(chat);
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
    _turns = agents.watchFleet().listen((event) {
      final agent = event.agent;
      final state = agent?.status?.state;
      if (event.kind != FleetEventKind.changed ||
          agent == null ||
          (state != AgentState.idle && state != AgentState.done)) {
        return;
      }
      final chat = agents.chat(agent.chatId);
      final projectId = chat?.projectId;
      if (chat == null ||
          projectId == null ||
          !_watchers.containsKey(projectId)) {
        return;
      }
      unawaited(
        _turned(projectId, chat).catchError((Object error) {
          _decisions._log('could not read chat ${chat.id}\'s work: $error');
        }),
      );
    });
  }

  /// Chat [chat]'s agent ended a turn: its row, one with no review, is
  /// read again when its tools wrote a file since, or it worked in a
  /// folder its last read didn't know. A review's row moves with its
  /// review, which reads its turns itself.
  Future<void> _turned(int projectId, Chat chat) async {
    final key = _keyOfChat(chat);
    // A team's row moves with its units and its folder (S131).
    if (key == null ||
        key.startsWith('team:') ||
        _rows[projectId]?[key]?.pageId != null) {
      return;
    }
    final work = await _decisions.chatWork?.call(chat.id!);
    if (work == null) return;
    if (await _reviews._workMovedSince(_seenWork[key], work)) {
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

  static (int?, int?, bool, bool) _shapeOf(Chat chat) => (
    chat.projectId,
    chat.coordinatorChatId,
    chat.archivedAt != null,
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
    final chat = _decisions.agents?.chat(page.chatId);
    _queue(
      projectId,
      chat == null
          ? 'chat:${page.chatId}'
          : _keyOfChat(chat) ?? 'chat:${page.chatId}',
    );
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
    for (final chat in _decisions.agents?.chats.values ?? const <Chat>[])
      if (chat.coordinatorChatId == chatId && chat.deletedAt == null) chat.id!,
  ];

  /// Reads row [key] of project [projectId] again, once for all that came
  /// meanwhile, and tells it.
  void _queue(int projectId, String key) {
    if (_closed || !_watchers.containsKey(projectId)) return;
    if (!(_queued[projectId] ??= {}).add(key)) return;
    unawaited(
      _inProject(projectId, () async {
        _queued[projectId]?.remove(key);
        final rows = _rows[projectId];
        if (rows == null) return;
        final (row: read, :held) = await _readRow(projectId, key);
        // A chat that came to coordinate or left it moves its row's key:
        // the one it had goes, and what it followed under it.
        for (final stale in {key, ..._otherKeys(key)}) {
          if (stale == read?.key) continue;
          if (rows.remove(stale) != null) {
            _tell(
              projectId,
              WorkEvent(kind: WorkEventKind.removed, key: stale),
            );
          }
          if (stale != held) _unfollow(projectId, stale);
        }
        if (read == null) return;
        final was = rows[read.key];
        rows[read.key] = read;
        if (was == null ||
            jsonEncode(was.toJson()) != jsonEncode(read.toJson())) {
          _tell(projectId, WorkEvent(kind: WorkEventKind.changed, row: read));
        }
      }).catchError((Object error) {
        _decisions._log('could not read the work of $key: $error');
      }),
    );
  }

  /// The other key a chat's row may have had: its own and its team's.
  static List<String> _otherKeys(String key) {
    if (key.startsWith('chat:')) return ['team:${key.substring(5)}'];
    if (key.startsWith('team:')) return ['chat:${key.substring(5)}'];
    return const [];
  }

  void _tell(int projectId, WorkEvent event) {
    if (!_events.isClosed) _events.add((projectId: projectId, event: event));
  }

  /// Reads every row of project [projectId].
  Future<void> _readAll(int projectId) async {
    final rows = <String, WorkRow>{};
    final keys = <String>{
      for (final chat in _decisions.agents?.chats.values ?? const <Chat>[])
        if (chat.projectId == projectId) ?_keyOfChat(chat),
      for (final MapEntry(key: pageId, value: review) in _reviews._rows.entries)
        if (review.source == ReviewSource.pr &&
            _reviews._pages._rows[pageId]?.projectId == projectId)
          'pr:$pageId',
    };
    for (final key in keys) {
      if ((await _readRow(projectId, key)).row case final row?) {
        rows[row.key] = row;
      }
    }
    _rows[projectId] = rows;
  }

  /// Stops following the folders of project [projectId]'s chats, those
  /// with no row too, and forgets its rows, once no stream follows it.
  Future<void> _forget(int projectId) async {
    if (_watchers.containsKey(projectId)) return;
    final keys = {
      ...?_rows.remove(projectId)?.keys,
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
    final colon = key.indexOf(':');
    final id = int.tryParse(key.substring(colon + 1));
    if (id == null) return (row: null, held: null);
    if (key.startsWith('pr:')) {
      return (row: await _pullRow(projectId, id), held: null);
    }
    final chat = _decisions.agents?.chat(id);
    final own =
        chat == null ||
            chat.projectId != projectId ||
            chat.archivedAt != null ||
            chat.deletedAt != null
        ? null
        : _keyOfChat(chat);
    final row = own == null ? null : await _chatRow(chat!);
    if (own != null) {
      // A review's row follows nothing itself: its review's moves move it.
      await _followKey(
        projectId,
        own,
        row?.pageId != null ? const {} : {...?_seenWork[own]?.followed},
      );
    }
    return (row: row, held: own);
  }

  /// The row of a PR's review [pageId]; null for one dropped, or not
  /// project [projectId]'s.
  Future<WorkRow?> _pullRow(int projectId, int pageId) async {
    final page = _reviews._pages._rows[pageId];
    final review = _reviews._rows[pageId];
    if (page == null ||
        review == null ||
        page.projectId != projectId ||
        page.droppedAt != null) {
      return null;
    }
    final read = await _reviews._inReview(pageId, () async {
      final read = await _reviews._readOf(pageId);
      return (
        read: read,
        state: await _reviews._stateOf(pageId),
        unread: await _reviews._answerUnread(pageId),
      );
    });
    return _rowOf(
      key: 'pr:$pageId',
      kind: WorkRowKind.pr,
      chatId: page.chatId,
      pageId: pageId,
      faces: [page.chatId],
      folders: [
        WorkFolder(
          name: review.url?.split('/').skip(3).take(2).join('/') ?? '',
          branch: review.branch,
          uncommitted: false,
        ),
      ],
      title: review.title,
      review: review,
      read: read.read,
      state: read.state,
      unread: read.unread,
      at: review.askedAt,
    );
  }

  /// The row of [chat]'s work, or its team's ([_teamRow]); null for a
  /// chat with no review whose folders hold none of its work.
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
      final read = await _reviews._inReview(pageId, () async {
        final read = await _reviews._readOf(pageId);
        return (
          read: read,
          state: await _reviews._stateOf(pageId),
          unread: await _reviews._answerUnread(pageId),
        );
      });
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
        review: review,
        read: read.read,
        state: read.state,
        unread: read.unread,
        at: _latest([
          review.askedAt,
          _lastWrite(work, [for (final folder in folders) folder.folder]),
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
    var files = 0;
    var added = 0;
    var removed = 0;
    for (final folder in folders) {
      final leftOut = await _reviews._leftOutIn(
        chatId,
        chat.projectId,
        folder.folder,
        folder.base,
        work,
      );
      for (final file in await _reviews._git.numstat(
        folder.folder,
        folder.base,
        folder.uncommitted ?? folder.head,
      )) {
        if (leftOut.contains(file.path) ||
            (file.from != null && leftOut.contains(file.from))) {
          continue;
        }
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
    );
  }

  /// The row of coordinator [chat]'s team (S131; review.md, Round 3): its
  /// faces, its [members]' after its own; its units with a patch, not
  /// landed, by name; its folder and its branch; and what changed, its
  /// review's once one is open, else what landed on its branch beyond its
  /// default branch and each unit's latest patch, nothing marked; when its
  /// units were last handed in. With no review, its folder is followed, so
  /// a land moves it.
  Future<WorkRow> _teamRow(Chat chat, List<int> members) async {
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
      final read = await _reviews._inReview(pageId, () async {
        final read = await _reviews._readOf(pageId);
        return (
          read: read,
          state: await _reviews._stateOf(pageId),
          unread: await _reviews._answerUnread(pageId),
        );
      });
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
        units: [
          for (final unit in read.read.view.units ?? const <ReviewUnitView>[])
            unit.name,
        ],
        review: review,
        read: read.read,
        state: read.state,
        unread: read.unread,
        at: _latest([review.askedAt, done]),
      );
    }
    // No review yet: what landed, and each unit's latest patch.
    // Its units' place (S134).
    final top = await _reviews._teamTopOf(chatId, chat.cwd) ?? chat.cwd;
    (_seenWork[key] = _WorkRead()).followed.add(top);
    final landed = await _reviews._landedIn(top);
    var files = 0;
    var added = 0;
    var removed = 0;
    if (landed != null && landed.base != landed.head) {
      for (final file in await _reviews._git.numstat(
        top,
        landed.base,
        landed.head,
      )) {
        files++;
        added += file.added;
        removed += file.removed;
      }
    }
    final names = <String>[];
    for (final unit in units) {
      final patch = teamUnits!.patchOf(unit, unit.round);
      if (!await File(patch).exists()) continue;
      names.add(unit.name);
      try {
        for (final file in await _reviews._git.patchStat(top, patch)) {
          files++;
          added += file.added;
          removed += file.removed;
        }
      } on ReviewGitException catch (error) {
        _decisions._log('${unit.name}\'s patch can\'t be read: $error');
      }
    }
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
    );
  }

  /// A row read from its review: its files and their lines, and its
  /// group. Waiting on you, its agent's ask later than your last open, or
  /// a note's answer you haven't read ([unread]), its lines in the review
  /// or not; To review, a change you haven't marked, or a commit since
  /// your review; Reviewed, else.
  WorkRow _rowOf({
    required String key,
    required WorkRowKind kind,
    required int chatId,
    required int pageId,
    required List<int> faces,
    required List<WorkFolder> folders,
    List<String> units = const [],
    String? title,
    required Review review,
    required _ReadReview read,
    required ReviewState state,
    required bool unread,
    required DateTime? at,
  }) {
    var added = 0;
    var removed = 0;
    for (final file in read.view.files) {
      for (final change in file.changes) {
        for (final line in change.lines) {
          if (line.kind == ReviewLineKind.added) added++;
          if (line.kind == ReviewLineKind.removed) removed++;
        }
      }
    }
    final asked =
        review.askedAt != null &&
        (review.openedAt == null || review.askedAt!.isAfter(review.openedAt!));
    // Why it waits on you (A115): its ask first.
    final waits = asked
        ? WorkWaits.ask
        : unread
        ? WorkWaits.answer
        : null;
    final group = waits != null
        ? ReviewGroup.waitingOnYou
        : state.since.isNotEmpty ||
              state.files.any((file) => file.group == ReviewGroup.toReview)
        ? ReviewGroup.toReview
        : ReviewGroup.reviewed;
    return WorkRow(
      key: key,
      kind: kind,
      chatId: chatId,
      pageId: pageId,
      faces: faces,
      folders: folders,
      units: units,
      title: title,
      files: read.view.files.length,
      added: added,
      removed: removed,
      at: at,
      group: group,
      waits: waits,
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
  /// holds. A folder's follow reads its rows again once it starts
  /// ([ReviewService._followOne]); a row that takes one already running
  /// is read again once it holds it, for what moved since its read. None
  /// starts once the server stops ([close]), a read under way then too.
  Future<void> _followKey(
    int projectId,
    String key,
    Set<String> folders,
  ) async {
    if (_closed) return;
    final holder = (projectId, key);
    for (final MapEntry(key: folder, value: follow)
        in _follows.entries.toList()) {
      if (follow.rows.contains(holder) && !folders.contains(folder)) {
        follow.rows.remove(holder);
        if (follow.rows.isEmpty) await _stop(folder);
      }
    }
    var joined = false;
    for (final folder in folders) {
      final known = _follows[folder];
      if (known != null) {
        if (known.rows.add(holder)) joined = true;
        continue;
      }
      final follow = _follows[folder] = (refs: <RefFollow>[], rows: {holder});
      follow.refs.addAll(
        await _reviews._followOne(
          folder,
          moved: () {
            for (final (projectId, key) in [...follow.rows]) {
              _queue(projectId, key);
            }
          },
          failed: (error) =>
              _decisions._log('could not watch $folder for its work: $error'),
        ),
      );
      if (_follows[folder] != follow) {
        for (final ref in follow.refs) {
          await ref.stop();
        }
      }
    }
    if (joined) _queue(projectId, key);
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

  /// Runs [work] after project [projectId]'s reads before it.
  Future<T> _inProject<T>(int projectId, Future<T> Function() work) {
    final done = (_queues[projectId] ?? Future<void>.value()).then(
      (_) => work(),
    );
    _queues[projectId] = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }
}
