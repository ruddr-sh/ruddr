part of 'decision_service.dart';

/// What each chat is on, on GitHub (S1027; review.md, *What a chat is on*): its
/// pull requests and its issues, each once, as `chat.watchOn` streams them to
/// the door and the chat's own Work.
///
/// **Six ways put one there** ([_listOf]), none of them a number its agent
/// mentions:
/// - a PR its agent opened: one of its folders is on that branch, by the rule of
///   Code's Work ([_WorkRows.whoseOf]), read for it here, as Work may stand
///   closed ([_readBranches]); or a call of its with `gh pr create` printed its
///   address, which tells of it before the project's list is read again. A
///   coordinator's chat has its members' too, by the folder each runs in;
/// - a PR under review in it;
/// - an issue you gave it ([_IssueLists]);
/// - an issue that one of those PRs closes, which hangs from it;
/// - one you linked, by its address in a message of yours, until you take it off
///   ([unlink]);
/// - an issue its agent opened, by the address that a call of its with
///   `gh issue create` printed.
///
/// **What such a call printed** may be another's, which it read beside its own, or
/// where its own failed: nothing in the words tells. So GitHub does, asked for each
/// address once ([waitingIn], [answered]): it's its agent's where you opened it, as
/// your agents write to GitHub as you, no earlier than that call began. Until then
/// it doesn't show. Two chats that opened and read one within [_clocks] may both have
/// it: GitHub knows your login, and not which chat used it.
///
/// **How each stands** is what its keeper says: [_KnownPulls] of a PR,
/// [_PullCloses] of an issue, and of which issues a PR closes. What neither knows
/// rides the one question that the cards ask of a repository ([addTo],
/// [issues]): none is asked beside it.
/// One that only your words name is told once GitHub was asked for it, answering or
/// not, so that an old address whose PR merged long ago never shows and goes.
///
/// **One that merged or closed** stays for the day it did, by this computer's
/// clock, then goes ([_isOver]). Its folder may have left the branch by then, and
/// its list dropped it: it stays by what the chat was last told.
///
/// **Only a chat in front of a device is read,** and any move of what it rests on
/// reads it again ([moved]), from memory but for a few rows of the issues' copy.
/// It's told where that changed, whole, and kept ([ChatOnKept]), so that a
/// restart opens it as it stood. Its words are read beside the rest ([_readWords]):
/// those of a long record take a while the first time (S1050).
final class _ChatOns {
  _ChatOns(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// The chats a device has in front, by their ids.
  final _fronts = <int, _Front>{};

  /// What each one's watches are told.
  final _feed = ProjectFeed<ChatOn>();

  /// Each one's reads, one after another, and those that wait to start.
  final _reads = KeyedSerial<int>('what the chats are on');
  final _queued = <int>{};

  /// The reads of each one's words, one after another, and those that wait to start.
  final _wordReads = KeyedSerial<int>('what the chats\' words name');
  final _wordsQueued = <int>{};

  /// How far GitHub's clock and this computer's may be apart.
  static const _clocks = Duration(minutes: 2);

  /// When GitHub was last asked for each PR here, and for each address that a call
  /// printed, answering or not, by its [gitHubKey].
  final _tried = <String, DateTime>{};

  /// The PRs that left their project's list with a chat in front on them, until
  /// GitHub is asked for each again: they may have ended ([_mayHaveEnded]).
  final _left = <String>{};

  /// What reads them again as the day turns ([_isOver]); null while none waits.
  Timer? _dayTurn;

  /// Chat [chatId]'s list, first as it stands, then whole as it moves.
  Stream<ChatOn> watch(int chatId) {
    _Front? front;
    // Left before its first read, while [before] still ran: it never watches.
    var gone = false;
    return _feed.watch(
      chatId,
      before: () async {
        await _decisions._read.future;
        await _reviews._issueLists.untilChats();
        final chat = _decisions.agents?.chat(chatId);
        if (chat == null || chat.deletedAt != null) {
          throw DecisionService._notFound('no chat $chatId');
        }
        if (gone) return;
        final now = front = _fronts[chatId] ??= _Front();
        now.watchers++;
        _reviews._known.follows();
        try {
          await (now.begun ??= _begin(chatId, now));
        } on Object {
          now.begun = null;
          rethrow;
        }
      },
      snapshot: () => front!.told,
      left: () async {
        gone = true;
        if (front case final front? when --front.watchers == 0) {
          _fronts.remove(chatId);
        }
      },
    );
  }

  /// Reads chat [chatId], which came in front, as [front]: as it was kept, with
  /// what's known since, at once; then its folders, its words and GitHub behind
  /// it.
  Future<void> _begin(int chatId, _Front front) => _reads.run(chatId, () async {
    final kept = await _decisions.withSession(
      (session) => ChatOnKept.db.findFirstRow(
        session,
        where: (t) => t.chatId.equals(chatId),
      ),
    );
    if (kept != null) {
      front
        ..told = kept.told
        ..off = {...kept.off}
        ..ended = {...kept.ended}
        ..opened = {...kept.opened};
    }
    if (_decisions.agents?.chat(chatId)?.projectId case final projectId?) {
      try {
        await _reviews._lanes._ready(projectId);
      } on AgentException {
        // A project with no repository on GitHub: it may be on another's.
      }
      await _reviews._issueLists._linksOf(projectId);
      await _reviews._work._loaded(projectId);
    }
    front
      ..told = await _listOf(chatId, front)
      ..isRead = true;
    _readAgain(chatId, words: true);
  });

  /// Something that a chat's list rests on moved, or may have: those in front are
  /// read again.
  void moved() => _fronts.keys.toList().forEach(_readAgain);

  /// A line that may name a PR or an issue came into chat [chatId].
  void said(int chatId) => _readAgain(chatId, words: true);

  /// Chat [chatId]'s agent ended a turn, in which it may have moved to another
  /// branch: its own list is read again, and its coordinator's.
  void turned(int chatId) {
    said(chatId);
    final chat = _decisions.agents?.chat(chatId);
    // Work reads its members' branches itself while it's open.
    if (chat == null ||
        !_fronts.containsKey(chat.coordinatorChatId) ||
        _reviews._work.isWatched(chat.projectId ?? -1)) {
      return;
    }
    unawaited(_reviews._work._readMember(chat));
  }

  /// Reads chat [chatId]'s list again, once for all asked meanwhile, with its
  /// folders, and then its [words], where they may have moved.
  void _readAgain(int chatId, {bool words = false}) {
    final front = _fronts[chatId];
    if (_reviews._closed || front == null) return;
    if (words) front.wordsDue = true;
    if (!_queued.add(chatId)) return;
    unawaited(
      _reads
          .run(chatId, () async {
            _queued.remove(chatId);
            await _readNow(chatId);
          })
          .catchError((Object error) {
            _decisions._log.couldNot('read what chat $chatId is on', error);
          }),
    );
  }

  /// [_readAgain]'s read: it's kept where it moved, or when it [keeps] it anyway.
  Future<void> _readNow(int chatId, {bool keeps = false}) async {
    final front = _fronts[chatId];
    // One whose first read failed is read as it's watched again.
    if (_reviews._closed || front == null || !front.isRead) return;
    final words = front.wordsDue;
    if (words) {
      front.wordsDue = false;
      try {
        await _readBranches(chatId, front);
      } on Object catch (error) {
        _decisions._log.couldNot('read chat $chatId\'s branches', error);
      }
    }
    final (told, ended) = (jsonEncode(front.told), '${front.ended}');
    final was = {...front.pulls.keys, ...front.issues.keys};
    final now = await _listOf(chatId, front);
    // What it's on now that it wasn't, or that nobody read, is asked at once, as a
    // card that comes in front is.
    if (words ||
        !was.containsAll(front.pulls.keys) ||
        !was.containsAll(front.issues.keys) ||
        _lacksAny(front)) {
      _reviews._known.cameInFront();
    }
    final moved = jsonEncode(now) != told;
    front.told = now;
    if (moved) _feed.tell(chatId, now);
    if (keeps || moved || front.isAnswered || '${front.ended}' != ended) {
      front.isAnswered = false;
      await _keep(chatId, front);
    }
    if (words) _readWords(chatId);
  }

  /// Reads what chat [chatId]'s words name, once for all asked meanwhile, beside the
  /// reads of its list, which is read again with them: what its branches are on is
  /// told before, and × answers meanwhile (S1050).
  void _readWords(int chatId) {
    if (!_wordsQueued.add(chatId)) return;
    unawaited(
      _wordReads.run(chatId, () async {
        _wordsQueued.remove(chatId);
        final front = _fronts[chatId];
        if (_reviews._closed || front == null) return;
        try {
          front.named =
              await _decisions.chatAddresses?.call(chatId) ?? namesNothing;
          _readAgain(chatId);
        } on Object catch (error) {
          _decisions._log.couldNot('read what chat $chatId names', error);
        }
      }),
    );
  }

  /// Whether GitHub was never asked for one of what [front]'s chat is on, or may be.
  bool _lacksAny(_Front front) =>
      _reviews._closes.lacksAny(front.issues.values) ||
      front.waiting.any((thing) => !_wasAsked(_keyIn(thing))) ||
      front.pulls.entries.any(
        (pull) =>
            !_hasEnded(front, pull.key) &&
            !_reviews._known.wasClosingAsked(
              _PullLanes._addressOf(pull.value.repository, pull.value.number),
            ),
      );

  Future<void> _keep(int chatId, _Front front) async {
    await _decisions.withSession(
      (session) => ChatOnKept.db.upsertRow(
        session,
        ChatOnKept(
          chatId: chatId,
          told: front.told,
          off: {...front.off},
          ended: {...front.ended},
          opened: {...front.opened},
        ),
        conflictColumns: (t) => [t.chatId],
        updateColumns: (t) => [t.told, t.off, t.ended, t.opened],
      ),
    );
  }

  /// × on PR or issue [number] of [repository], as `owner/name`, that you linked
  /// in chat [chatId]: it's on it no more by that, until you link it after now.
  ///
  /// Throws [AgentException] `notFound` for a chat the server doesn't have.
  Future<void> unlink(int chatId, String repository, int number) async {
    await _decisions._read.future;
    await _reviews._issueLists.untilChats();
    final chat = _decisions.agents?.chat(chatId);
    if (chat == null || chat.deletedAt != null) {
      throw DecisionService._notFound('no chat $chatId');
    }
    await _takenOff(chatId, repository, number);
  }

  /// Chat [chatId] is no more on [number] of [repository] by a message until now.
  Future<void> _takenOff(int chatId, String repository, int number) =>
      _reads.run(chatId, () async {
        final off = {gitHubKey(repository, number): _decisions._now().toUtc()};
        if (_fronts[chatId] case final front? when front.isRead) {
          front.off.addAll(off);
          return _readNow(chatId, keeps: true);
        }
        await _decisions.withSession((session) async {
          final kept = await ChatOnKept.db.findFirstRow(
            session,
            where: (t) => t.chatId.equals(chatId),
          );
          await ChatOnKept.db.upsertRow(
            session,
            ChatOnKept(
              chatId: chatId,
              told: kept?.told ?? ChatOn(pulls: [], issues: []),
              off: {...?kept?.off, ...off},
              ended: {...?kept?.ended},
              opened: {...?kept?.opened},
            ),
            conflictColumns: (t) => [t.chatId],
            updateColumns: (t) => [t.told, t.off, t.ended],
          );
        });
      });

  /// Reads the branches on GitHub that chat [chatId]'s folders may be into
  /// [front], where those moved since: the folders its row in Work names, which
  /// hold a change of its own ([ReviewService._foldersOf]); a coordinator's, the
  /// one it runs in, and first its members'.
  Future<void> _readBranches(int chatId, _Front front) async {
    final chat = _decisions.agents?.chat(chatId);
    if (chat == null) return;
    final work = _reviews._work;
    final members = work._membersOf(chatId);
    if (members.isNotEmpty) {
      if (front.branches == null) await work._readTeam(members);
      front.branches = {...await work._headsAt(chat.cwd)};
      return;
    }
    final worked = await _decisions.chatWork?.call(chatId) ?? ChatWork.none();
    if (front.branches != null &&
        !await _reviews._workMovedSince(chatId, front.seen, worked)) {
      return;
    }
    final seen = _WorkRead();
    final folders = await _reviews._foldersOf(
      chatId,
      anchor: await _reviews._topOf(chat.cwd) ?? chat.cwd,
      read: seen,
    );
    front
      ..seen = seen
      ..branches = {
        ...await work._headsOf([
          for (final folder in folders)
            (folder: folder.folder, branch: folder.branch),
        ]),
      };
  }

  // ---- The list.

  /// Chat [chatId]'s list as it stands, from what's known now.
  Future<ChatOn> _listOf(int chatId, _Front front) async {
    final projectId = _decisions.agents?.chat(chatId)?.projectId;
    final pulls = {
      for (final pull in _pullsOf(chatId, projectId, front)) pull.key: pull,
    };
    final issues = {
      for (final issue in _issuesOf(chatId, projectId, front)) issue.key: issue,
    };
    front.pulls = {
      for (final MapEntry(:key, value: pull) in pulls.entries)
        key: (repository: pull.repository, number: pull.number),
    };
    final wasIssues = {
      for (final was in [
        ...front.told.issues,
        for (final pull in front.told.pulls) ...pull.issues,
      ])
        _keyOf(was): was,
    };
    // Those that hang from a PR, of the latest first: each once.
    final shown = <ChatPull>[];
    final hung = <String>{};
    final sorted = pulls.values.toList()
      ..sort((a, b) => _newestFirst(a.at, a.number, b.at, b.number));
    for (final on in sorted) {
      final read = await _pullRead(projectId, on, front);
      if (read == null) continue;
      final closes = <ChatIssue>[];
      for (final (:repository, :number) in read.closes) {
        final key = gitHubKey(repository, number);
        if (!hung.add(key)) continue;
        closes.add(
          _issueRead(
            projectId,
            issues[key] ??
                _IssueOn(repository: repository, number: number, at: on.at),
            chatId: chatId,
            hangsFrom: on,
            was: wasIssues[key],
          ),
        );
      }
      shown.add(read.pull.copyWith(issues: closes));
    }
    final alone = <ChatIssue>[];
    final standing = [
      for (final on in issues.values)
        if (!hung.contains(on.key) && !pulls.containsKey(on.key)) on,
    ]..sort((a, b) => _newestFirst(a.at, a.number, b.at, b.number));
    await _reviews._closes.readAll(
      [
        for (final on in standing)
          (repository: on.repository, number: on.number),
      ],
      opened: {
        for (final on in standing)
          if (on.given) on.key,
      },
    );
    final wanted = <String, _Address>{};
    for (final on in standing) {
      final was = wasIssues[on.key];
      final issue = _issueRead(projectId, on, chatId: chatId, was: was);
      if (_hasEnded(front, on.key) && !(issue.open ?? false)) continue;
      wanted[on.key] = (repository: on.repository, number: on.number);
      // One you gave it comes at once with its title, unless a copy read since
      // says that it closed.
      final wasAsked = _reviews._closes.wasAsked(on.key);
      if (was == null &&
          issue.endedAt == null &&
          !(issue.open ?? on.given) &&
          !wasAsked) {
        continue;
      }
      final (isOver, :endedAt) = _isOver(
        front,
        on.key,
        open: issue.open,
        endedAt: issue.endedAt,
        linkedAt: on.linkedAt,
        wasAsked: wasAsked,
      );
      if (!isOver) alone.add(issue.copyWith(endedAt: endedAt));
    }
    front.issues = wanted;
    final leads = _leads(shown);
    return ChatOn(
      pulls: [
        for (final pull in shown) pull.copyWith(leads: identical(pull, leads)),
      ],
      issues: alone,
    );
  }

  /// The PR the door wears the ring of: the first that waits on you, else the
  /// first that's open or a draft; null for none.
  static ChatPull? _leads(List<ChatPull> pulls) =>
      pulls.where((pull) => pull.waitsOnYou).firstOrNull ??
      pulls
          .where(
            (pull) => switch (pull.pull?.state) {
              PullRequestState.open || PullRequestState.draft => true,
              _ => false,
            },
          )
          .firstOrNull;

  /// The later first, the higher number first of two as late.
  static int _newestFirst(DateTime a, int aNumber, DateTime b, int bNumber) {
    final byTime = b.compareTo(a);
    return byTime != 0 ? byTime : bNumber.compareTo(aNumber);
  }

  /// The PRs that chat [chatId], of project [projectId], is on, each once.
  Iterable<_PullOn> _pullsOf(int chatId, int? projectId, _Front front) {
    final found = <String, _PullOn>{};
    _PullOn on(String repository, int number, DateTime at) {
      final pull = found[gitHubKey(repository, number)] ??= _PullOn(
        repository: repository,
        number: number,
        at: at,
      );
      if (at.isBefore(pull.at)) pull.at = at;
      return pull;
    }

    // Under review in it.
    for (final row in _reviews._rows.values) {
      if (row.source != ReviewSource.pr) continue;
      final page = _reviews._pages._rows[row.pageId];
      if (page == null || page.holder != chatId) continue;
      // One its agent closed with its PR open is under review no more.
      if (row.closed != null && row.pullClosedAt == null) continue;
      // Its PR's end drops the page of one with no words of yours: it's on the
      // chat for that day still.
      if (page.droppedAt != null && !_endedToday(row)) continue;
      final address = ReviewService._addressOf(row.url!)!;
      on(
        _PullCloses._repositoryOf(address),
        address.number,
        page.heldSince,
      ).isElse = true;
    }
    // Its agent's, and its team's.
    final work = _reviews._work;
    final project = _reviews._lanes._projects[projectId];
    for (final pull in [...?project?.pulls.values]) {
      // By its row, as Work last read it, until its folders are read here.
      final (:own, :member) = work.whoseOf(
        chatId,
        projectId,
        _WorkRows.writtenAs(pull),
        heads: front.branches,
      );
      if (!own && member == null) continue;
      on(project!.repository, pull.number, pull.openedAt).isElse = true;
    }
    for (final (:thing, :since) in front.openedByAgent) {
      if (thing.isPull) on(thing.repository, thing.number, since).isElse = true;
    }
    // Yours, by your words; as last told until those are read.
    final linked = switch (front.named) {
      final named? => {
        for (final MapEntry(:key, value: link) in named.linked.entries)
          if (link.thing.isPull) link.thing: ?_linkedAt(front, key, link),
      },
      null => {
        for (final pull in front.told.pulls)
          if (pull.linked &&
              !_isOff(front, pull.repository, pull.number, pull.at))
            (repository: pull.repository, number: pull.number, isPull: true):
                pull.at,
      },
    };
    for (final MapEntry(key: thing, value: at) in linked.entries) {
      on(thing.repository, thing.number, at)
        ..linked = true
        ..linkedAt = switch (front.named?.linked[_keyIn(thing)]) {
          final link? => link.last,
          null => at,
        };
    }
    // One that ended may have left its list, and its folder the branch.
    for (final was in front.told.pulls) {
      final key = gitHubKey(was.repository, was.number);
      if (found[key] case final pull?) {
        pull.was = was;
        continue;
      }
      if (was.linked) continue;
      final address = _PullLanes._addressOf(was.repository, was.number);
      // Till its words and its folders are read, it's as last told.
      if (front.named != null &&
          front.branches != null &&
          !_mayHaveEnded(address)) {
        continue;
      }
      on(was.repository, was.number, was.at)
        ..isElse = true
        ..was = was;
    }
    for (final pull in found.values) {
      pull.member = work.memberOf(
        chatId,
        projectId,
        _PullLanes._addressOf(pull.repository, pull.number),
        was: pull.was?.memberChatId,
        heads: front.branches,
      );
    }
    return found.values;
  }

  /// The issues that chat [chatId], of project [projectId], is on but by a PR of
  /// its, each once.
  Iterable<_IssueOn> _issuesOf(int chatId, int? projectId, _Front front) {
    final found = <String, _IssueOn>{};
    _IssueOn on(String repository, int number, DateTime at) {
      final issue = found[gitHubKey(repository, number)] ??= _IssueOn(
        repository: repository,
        number: number,
        at: at,
      );
      if (at.isBefore(issue.at)) issue.at = at;
      return issue;
    }

    final lists = _reviews._issueLists;
    for (final link in [...?lists._links[projectId]?.values]) {
      if (link.chatId != chatId) continue;
      on(lists.nameOf(projectId!, link.repository), link.number, link.at)
        ..given = true
        ..title = link.title;
    }
    if (front.named case final named?) {
      for (final MapEntry(:key, value: link) in named.linked.entries) {
        if (link.thing.isPull) continue;
        if (_linkedAt(front, key, link) case final at?) {
          on(link.thing.repository, link.thing.number, at)
            ..linked = true
            ..linkedAt = link.last;
        }
      }
      for (final (:thing, :since) in front.openedByAgent) {
        if (!thing.isPull) {
          on(thing.repository, thing.number, since).opened = true;
        }
      }
    } else {
      // As last told, until its words are read.
      for (final was in [
        ...front.told.issues,
        for (final pull in front.told.pulls) ...pull.issues,
      ]) {
        if (!was.openedHere &&
            (!was.linked ||
                _isOff(front, was.repository, was.number, was.at))) {
          continue;
        }
        on(was.repository, was.number, was.at)
          ..linked = was.linked
          ..linkedAt = was.linked ? was.at : null
          ..opened = was.openedHere;
      }
    }
    return found.values;
  }

  /// Since when [link], of [key], has its chat on it: its first time, or its last
  /// where you took it off between the two; null for one you took off since.
  static DateTime? _linkedAt(_Front front, String key, LinkedByYou link) =>
      switch (front.off[key]) {
        final off? when !link.first.isAfter(off) =>
          link.last.isAfter(off) ? link.last : null,
        _ => link.first,
      };

  /// Whether you took number [number] of [repository], linked [at] a time, off
  /// [front]'s chat since.
  static bool _isOff(
    _Front front,
    String repository,
    int number,
    DateTime at,
  ) => switch (front.off[gitHubKey(repository, number)]) {
    final off? => !at.isAfter(off),
    null => false,
  };

  static String _keyIn(GitHubThing thing) =>
      gitHubKey(thing.repository, thing.number);

  static String _keyOf(ChatIssue issue) =>
      gitHubKey(issue.repository, issue.number);

  /// [on] as it stands now, with the issues it closes, but for them and whether
  /// it leads; null for one that's over ([_isOver]), or that your words alone name
  /// and GitHub wasn't asked for yet.
  Future<({ChatPull pull, List<_Address> closes})?> _pullRead(
    int? projectId,
    _PullOn on,
    _Front front,
  ) async {
    final address = _PullLanes._addressOf(on.repository, on.number);
    final page = projectId == null
        ? null
        : _reviews._pages._pageOf(
            projectId,
            ReviewService._pullTopicOf(address),
          );
    final row = switch (_reviews._rows[page?.id]) {
      final row?
          when (page!.droppedAt == null || _endedToday(row)) &&
              ReviewService._samePull(row.url, address) =>
        row,
      _ => null,
    };
    final isOpen = row != null && row.closed == null;
    // One its agent closed with its PR open says nothing of the PR.
    final says = isOpen || row?.pullClosedAt != null;
    final copy = _reviews._lanes.copiesOf(address).firstOrNull;
    final known = _reviews._known.knownOf(address);
    final pull =
        (says ? _reviews._known.of(row!) : null) ??
        _reviews._known.standingOf(address) ??
        (copy == null ? null : _asCopied(copy)) ??
        on.was?.pull;
    if (pull == null && !_wasAsked(on.key)) return null;
    final open = switch (pull?.state) {
      PullRequestState.open || PullRequestState.draft => true,
      PullRequestState.merged || PullRequestState.closed => false,
      _ => null,
    };
    final (isOver, :endedAt) = _isOver(
      front,
      on.key,
      open: open,
      endedAt: open == false
          ? (isOpen ? null : row?.pullClosedAt) ??
                known?.over?.at ??
                on.was?.endedAt
          : null,
      linkedAt: on.linkedAt,
      wasAsked: _wasAsked(on.key),
    );
    if (isOver) return null;
    // As it was last told until GitHub gives them, as its list's copy may be older.
    await _reviews._closes.again(address);
    final closes =
        known?.closing ??
        switch (on.was) {
          final was? => [
            for (final (:repository, :number) in was.issues.map(_addressOf))
              (repository: repository, number: number),
          ],
          null =>
            copy == null ? const <_Address>[] : _PullCloses.closingIn(copy),
        };
    return (
      pull: ChatPull(
        repository: on.repository,
        number: on.number,
        title: row?.title ?? known?.title ?? copy?.title ?? on.was?.title,
        pageId: page?.droppedAt == null ? row?.pageId : null,
        pull: pull,
        waitsOnYou: isOpen && page!.holder != null
            ? _reviews._cardSays.groupOf(row) == ReviewGroup.waitingOnYou
            : pull?.onYou ?? false,
        leads: false,
        memberChatId: on.member,
        linked: on.linked && !on.isElse,
        issues: const [],
        at: on.at,
        endedAt: endedAt,
      ),
      closes: closes,
    );
  }

  /// How [copy], a PR of a list's, stands, before anyone read it since the server
  /// started.
  static ReviewPull _asCopied(PullCopy copy) => ReviewPull(
    state: copy.draft ? PullRequestState.draft : PullRequestState.open,
    checks: copy.checks,
    runningChecks: copy.checks - copy.doneChecks,
    failedChecks: copy.failedChecks,
    cancelledChecks: copy.cancelledChecks,
    failingCheck: copy.failingCheck,
    move: copy.move,
    onYou: copy.onYou,
    approved: saysApproved(copy.move),
  );

  static _Address _addressOf(ChatIssue issue) =>
      (repository: issue.repository, number: issue.number);

  /// [on] as it stands now: alone, or hung from the PR it [hangsFrom], where it
  /// [was] so told before.
  ChatIssue _issueRead(
    int? projectId,
    _IssueOn on, {
    required int chatId,
    _PullOn? hangsFrom,
    ChatIssue? was,
  }) {
    final known = _reviews._closes.issueOf((
      repository: on.repository,
      number: on.number,
    ));
    final open = switch (known) {
      null => was?.open,
      (closed: true, at: _, card: _, closedAt: _) => false,
      _ => known.card?.open,
    };
    final agents = projectId == null
        ? const <int>[]
        : [
            for (final agent in _reviews._issueLists.agentsOn(
              projectId,
              on.repository,
              on.number,
            ))
              agent.chatId,
          ];
    final isOwn =
        on.given ||
        agents.contains(chatId) ||
        hangsFrom != null && hangsFrom.isElse && hangsFrom.member == null;
    return ChatIssue(
      repository: on.repository,
      number: on.number,
      title: known?.card?.title ?? was?.title ?? on.title,
      open: open,
      onChatId: isOwn ? chatId : hangsFrom?.member ?? agents.firstOrNull,
      openedHere: on.opened,
      linked: on.linked && !on.given && !on.opened && hangsFrom == null,
      at: on.at,
      endedAt: open == false ? known?.closedAt ?? was?.endedAt : null,
    );
  }

  // ---- What's over.

  /// Whether what [front]'s chat is on by [key] is over, and when it ended: it
  /// [endedAt] a day before this one, as GitHub says or as it was kept, unless it's
  /// [open]. One that nobody read yet is as it was kept, till you link it again; one
  /// that closed, and [wasAsked], ends now where GitHub doesn't say when.
  (bool, {DateTime? endedAt}) _isOver(
    _Front front,
    String key, {
    required bool? open,
    required DateTime? endedAt,
    required DateTime? linkedAt,
    required bool wasAsked,
  }) {
    if (open ?? false) {
      front.ended.remove(key);
      return (false, endedAt: null);
    }
    final kept = front.ended[key];
    if (open == null && (kept == null || (linkedAt?.isAfter(kept) ?? false))) {
      return (false, endedAt: null);
    }
    final at = endedAt ?? kept;
    // Closed, and nobody says when yet: now, unless GitHub is asked first.
    if (at == null && !wasAsked) return (false, endedAt: null);
    final ended = front.ended[key] = at ?? _decisions._now().toUtc();
    if (!_isToday(ended)) return (true, endedAt: ended);
    _turnDay();
    return (false, endedAt: ended);
  }

  /// Whether review [row] closed with its PR, which ended today.
  bool _endedToday(Review row) => switch (row.pullClosedAt) {
    final at? => row.closed != null && _isToday(at),
    null => false,
  };

  bool _isToday(DateTime at) {
    final (now, then) = (_decisions._now().toLocal(), at.toLocal());
    return now.year == then.year &&
        now.month == then.month &&
        now.day == then.day;
  }

  /// Reads the chats in front again as the day turns: set once, as one of theirs
  /// that ended today is told.
  void _turnDay() {
    if (_reviews._closed || _dayTurn != null) return;
    final now = _decisions._now().toLocal();
    _dayTurn = _decisions._timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        _dayTurn = null;
        moved();
      },
    );
  }

  // ---- What rides the cards' question.

  bool _wasAsked(String key) =>
      _decisions.github == null || _tried.containsKey(key);

  /// Whether GitHub was asked for the PR at [address], answering or not.
  bool wasAsked(_PullAddress address) => _wasAsked(_PullActs._keyOf(address));

  /// Whether the PR at [address], which a chat is on by nothing it does now, merged
  /// or closed, as far as is known: one that its project's list let go of may have,
  /// and one nobody read, until GitHub is asked for it.
  bool _mayHaveEnded(_PullAddress address) {
    final key = _PullActs._keyOf(address);
    return switch (_reviews._known.standingOf(address)?.state) {
      PullRequestState.merged || PullRequestState.closed => true,
      final standing =>
        _reviews._lanes.copiesOf(address).isEmpty &&
            (standing == null || _left.contains(key)) &&
            !_wasAsked(key),
    };
  }

  /// The PR at [address] left its project's list, as one that ended does: GitHub is
  /// to be asked how it stands.
  void left(_PullAddress address) {
    final key = _PullActs._keyOf(address);
    _tried.remove(key);
    if (holds(address)) _left.add(key);
  }

  /// Whether a chat in front is on the PR at [address].
  bool holds(_PullAddress address) {
    final key = _PullActs._keyOf(address);
    return _fronts.values.any((front) => front.pulls.containsKey(key));
  }

  /// The issues that they're on by no PR of theirs, but what ended a day before this
  /// one.
  Iterable<_Address> get issues => [
    for (final front in _fronts.values)
      for (final MapEntry(:key, value: issue) in front.issues.entries)
        if (!_hasEnded(front, key)) issue,
  ];

  /// What their agents' calls printed of [repository], in lower case, that GitHub
  /// didn't say yet who opened, by their numbers.
  ({Set<int> pulls, Set<int> issues}) waitingIn(String repository) {
    final pulls = <int>{};
    final issues = <int>{};
    for (final front in _fronts.values) {
      for (final thing in front.waiting) {
        if (thing.repository.toLowerCase() != repository) continue;
        (thing.isPull ? pulls : issues).add(thing.number);
      }
    }
    return (pulls: pulls, issues: issues);
  }

  /// Whether one of [waitingIn] is worth a question of its own as of [at]: nobody
  /// asked for it yet, or in [_PullCloses._again]. It goes with any other.
  bool isWaitingDue(String repository, {required DateTime at}) {
    final (:pulls, :issues) = waitingIn(repository);
    return {...pulls, ...issues}.any((number) {
      final tried = _tried[gitHubKey(repository, number)];
      return tried == null || !tried.isAfter(at.subtract(_PullCloses._again));
    });
  }

  /// GitHub gave [thing], the PR or issue [number] of [repository], null for one it
  /// didn't find: each chat whose agent's call printed its address learns whether
  /// that call opened it. An answer that doesn't say leaves it to the next one.
  void answered(
    String repository,
    int number,
    Map<String, Object?>? thing,
  ) {
    final opening = thing == null ? null : openingOf(thing);
    if (opening == null) return;
    final key = gitHubKey(repository, number);
    for (final front in _fronts.values) {
      final printed = front.named?.printed[key];
      if (printed == null || front.opened.containsKey(key)) continue;
      front
        ..opened[key] =
            opening.byYou &&
            !opening.at.isBefore(printed.since.subtract(_clocks))
        ..isAnswered = true;
    }
  }

  /// The repositories, in lower case, of what they're on, or may be, by no PR of
  /// theirs.
  Set<String> get repositories => {
    for (final issue in issues) issue.repository.toLowerCase(),
    for (final front in _fronts.values)
      for (final thing in front.waiting) thing.repository.toLowerCase(),
  };

  /// Adds the PRs that the chats in front are on to [found], as
  /// [_KnownPulls._inFront] has them.
  void addTo(Map<String, Map<int, int?>> found) {
    for (final MapEntry(key: chatId, value: front) in _fronts.entries) {
      final projectId = _decisions.agents?.chat(chatId)?.projectId;
      for (final MapEntry(:key, value: (:repository, :number))
          in front.pulls.entries) {
        if (_hasEnded(front, key)) continue;
        final its = found[repository.toLowerCase()] ??= {};
        its[number] ??= projectId;
      }
    }
  }

  /// Whether [key] ended a day before this one, as [front] keeps it, and wasn't
  /// linked again since.
  bool _hasEnded(_Front front, String key) => switch (front.ended[key]) {
    final at? =>
      !_isToday(at) && !(front.named?.linked[key]?.last.isAfter(at) ?? false),
    null => false,
  };

  /// GitHub was asked for the PRs and issues [numbers] of [repository], as of [at],
  /// answering or not: what waited for that is told.
  void askedFor(
    String repository,
    Set<int> numbers, {
    required DateTime at,
  }) {
    for (final number in numbers) {
      final key = gitHubKey(repository, number);
      _tried[key] = at;
      _left.remove(key);
    }
    moved();
  }

  /// The chats [chatIds] were deleted: their rows went with theirs.
  void forgetChats(List<int> chatIds) => chatIds.forEach(_fronts.remove);

  Future<void> close() async {
    _dayTurn?.cancel();
    await _reads.idle;
    await _wordReads.idle;
    await _feed.close();
  }
}

/// A chat a device has in front ([_ChatOns]).
final class _Front {
  /// How many streams watch it, its first read, and whether that ended.
  var watchers = 0;
  Future<void>? begun;
  var isRead = false;

  /// What it was last told.
  var told = ChatOn(pulls: [], issues: []);

  /// When you took off each one you linked, and when each that ended did, by its
  /// [gitHubKey] ([ChatOnKept]).
  var off = <String, DateTime>{};
  var ended = <String, DateTime>{};

  /// Whether its agent opened each address that a call of its printed, by its
  /// [gitHubKey], as GitHub answered ([ChatOnKept.opened]); and whether an answer
  /// came that isn't kept yet.
  var opened = <String, bool>{};
  var isAnswered = false;

  /// What its agent opened, as far as GitHub answered, and what waits for that.
  Iterable<PrintedByAgent> get openedByAgent => [
    for (final MapEntry(:key, value: printed) in _printed)
      if (opened[key] ?? false) printed,
  ];

  Iterable<GitHubThing> get waiting => [
    for (final MapEntry(:key, value: printed) in _printed)
      if (!opened.containsKey(key)) printed.thing,
  ];

  Iterable<MapEntry<String, PrintedByAgent>> get _printed =>
      named?.printed.entries ?? const [];

  /// What its words name, and the branches its folders are on, null before they
  /// were read since it came in front; what that read took of its work; and
  /// whether both are to read again.
  ChatAddresses? named;
  Set<String>? branches;
  _WorkRead? seen;
  var wordsDue = false;

  /// The PRs it's on, and the issues it's on by none of them, those not told yet
  /// among them, by their [gitHubKey].
  var pulls = const <String, _Address>{};
  var issues = const <String, _Address>{};
}

/// A PR as a chat is on it, by whichever ways.
final class _PullOn {
  _PullOn({required this.repository, required this.number, required this.at});

  final String repository;
  final int number;

  /// When the chat came to it, by the first way.
  DateTime at;

  /// The member's whose it is, in its coordinator's chat.
  int? member;

  /// Whether you linked it, and when you last did; and whether another way has
  /// the chat on it.
  var linked = false;
  DateTime? linkedAt;
  var isElse = false;

  /// As it was last told.
  ChatPull? was;

  String get key => gitHubKey(repository, number);
}

/// An issue as a chat is on it, by whichever ways but a PR of its.
final class _IssueOn {
  _IssueOn({required this.repository, required this.number, required this.at});

  final String repository;
  final int number;

  /// When the chat came to it, by the first way.
  DateTime at;

  /// Whether you gave it, with its title then, linked it, with when you last did,
  /// and whether its agent opened it.
  var given = false;
  String? title;
  var linked = false;
  DateTime? linkedAt;
  var opened = false;

  String get key => gitHubKey(repository, number);
}
