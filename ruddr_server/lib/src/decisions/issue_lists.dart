part of 'decision_service.dart';

/// A project's open issues, as its Issues view lists them (S579;
/// github.md, *Issues*, *The list*, *Reads and refresh*; design page 106,
/// The list): read from the server's copy of its repository's issues,
/// kept in the database, so the list and Find answer at once after a
/// restart, and with GitHub out of reach.
///
/// **The copy.** Every open issue of the repository, with its opening
/// post and its comments ([IssueCopy], [IssueCopyComment]), by
/// repository, so two projects on one repository share it. Its first read
/// takes them all by GraphQL, 100 issues a page, each with its first 100
/// comments, and the rest of an issue's comments by REST. After it, only
/// what changed is read, conditionally: the repository's issues updated
/// since the latest `updated_at` the copy holds, closed ones among them,
/// which leave, and its comments written or edited since. An issue new
/// to the copy, one reopened among them, has its comments read whole,
/// and so has one whose count no longer matches the comments held, as
/// for a comment deleted; no other issue's comments are read again. The
/// copy is read as the first watch opens and every
/// [DecisionService.pullEvery] while one is open, as the PRs are, and behind
/// an issue of it that's open ([readBehind]; S986). What you
/// post from Ruddr is in it from the moment GitHub took it ([posted]; S985).
///
/// **The rows** ([IssueRow]): who spoke last, its group by the PRs' own
/// Collaborators list ([laneOf]), whether it's in Yours (opened by you or
/// assigned to you), the chat it was started in, the open PRs that
/// close it, as the PRs' lanes read their bodies, and the chats on it
/// ([_agentsOn]; S1020): that one, and those that wrote one of these PRs or hold
/// its review, for as long as they stand. An issue's place in the
/// list, and what's new in it, move by what somebody other than you
/// wrote alone ([IssueRow.othersAt]): a label, an edit or your own words
/// move neither.
///
/// **What's new to you** ([IssueLooks]): one look a tab, kept with the
/// copy, so every device and every project on the repository shows the
/// same New. A look moves as you leave its tab, never back
/// ([lookedAt]); the copy's first read sets them all to the latest it
/// holds, so no list starts with every issue new.
///
/// **Start** gives an issue to one of the project's chats, or to a new
/// coordinator named after it, with your ask, as a review's Ask an agent
/// gives one ([_ReviewGives]), and keeps the link ([IssueChat]), which its
/// row and the chat's head show, and which ends with Undo or with the
/// chat. An archived chat lets go of it as it's started anew ([_letGo]; S1020):
/// Start is refused only while the row shows the chat it was started in.
/// Nothing is written to GitHub.
final class _IssueLists {
  _IssueLists(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// Each repository's copy, once read from the database, by its name in
  /// lower case.
  final _copies = <String, _RepoCopy>{};

  /// Each project's repository, in lower case, as last found: as the
  /// decisions start for one with links, as its issues are asked for, then
  /// as it moves to another ([_readsNow]).
  final _repositories = <int, String>{};

  /// The same, as the project itself names it ([ProjectView.gitHub]), which
  /// each snapshot says its rows are of (A493).
  final _names = <int, String>{};

  /// Each project's links from its issues to their chats, by their
  /// repository, in lower case, and their number, as the decisions' start
  /// read them, then as they move.
  final _links = <int, Map<(String, int), IssueChat>>{};

  /// How many streams watch each project.
  final _watchers = <int, int>{};

  /// Each watched project's reads again, every [DecisionService.pullEvery].
  final _polls = <int, Timer>{};

  /// Each repository's reads of GitHub, one after another.
  final _turns = KeyedSerial<String>('issue reads');

  /// Each repository's writes of its copy, its PRs and its looks, one after
  /// another, and its copy's own read from the database among them: short,
  /// so that a look, Find or Start never waits on a read of GitHub, which
  /// writes in one at its end.
  final _writes = KeyedSerial<String>('issue copies');

  /// Each repository's copy while it's read from the database, its first
  /// asker's read the others join.
  final _loading = <String, Future<_RepoCopy>>{};

  /// Each project's Start and Undo, one after another.
  final _starts = KeyedSerial<int>('issue starts');

  /// What each project's watches are told.
  final _feed = ProjectFeed<IssuesEvent>();

  /// Each watched project's rows as every one of its watches holds them: a read
  /// of the lanes tells only those it moved ([_retell]), and one PR, or who's on
  /// it, only the issues it closes ([pullMoved]). A new watch's snapshot
  /// tells the others first what moved since, so none is left with a row
  /// only the new one was given.
  final _shown = <int, _ShownIssues>{};

  /// The chats that are archived or deleted, as each last moved ([chatMoved]),
  /// from when they were read ([chatsLoaded]).
  final _ended = <int>{};

  var _closed = false;

  /// Project [projectId]'s open issues, as `issues.watchOpen` streams them:
  /// a snapshot of the copy's rows, with each tab's look and when the copy
  /// last matched GitHub, then each row as it changes, comes or goes, a
  /// look as a device moves one, and a reach as each read of GitHub ends,
  /// the one its opening starts first among them. A copy never read is
  /// read before its snapshot; one read before, after a restart too, is
  /// read again behind it, as its view opens (github.md, *Reads and
  /// refresh*, When). Once the project reads another repository, by your
  /// pick, GitHub's answer or its folder's remotes (S673), each watch is
  /// given that one's snapshot at once, as its copy holds it, then what its
  /// read brings ([_readsNow], [_readAgain]).
  ///
  /// Refused on the stream, which ends: a project with no repository on
  /// GitHub, a server that reads no GitHub, and a first read GitHub
  /// refused for good, as with no gh login, or a repository it doesn't let
  /// you read, as the PRs' watch is.
  Stream<IssuesEvent> watchOpen(int projectId) {
    var watching = false;
    // Left before its snapshot, while [before] still ran: it never watches.
    var gone = false;
    // Its copy's first read, before its snapshot.
    var first = false;
    late _RepoCopy copy;
    return _feed.watch(
      projectId,
      before: () async {
        while (true) {
          final name = (await _repositoryOf(projectId)).toLowerCase();
          await _held(projectId);
          copy = await _copyOf(name);
          await _youOf();
          first = copy.read.readAt == null;
          if (first) await _readOrRefuse(projectId, copy);
          // The project moved as it read (S673): the one it reads now.
          if ((await _repositoryOf(projectId)).toLowerCase() == name) break;
        }
        if (gone) return;
        watching = true;
        if ((_watchers[projectId] = (_watchers[projectId] ?? 0) + 1) == 1) {
          // The PRs that close each, as the PRs' own read reads them, as
          // the view opens and again with each read of the copy: their
          // read tells the rows they move.
          _polls[projectId] = Timer.periodic(_decisions.pullEvery, (_) {
            unawaited(_readAgain(projectId));
            unawaited(_reviews._lanes._read(projectId));
          });
          unawaited(_reviews._lanes._read(projectId));
        }
      },
      snapshot: () {
        // The project may have moved to another repository as it read.
        copy = _copies[_repositories[projectId]] ?? copy;
        // Told to the watches already open, before this one listens: the
        // rows that moved, or this repository's, where they hold another's.
        if (_shown[projectId] case final shown?) {
          if (shown.repository == copy.repository) {
            _retell(projectId);
          } else {
            _feed.tell(projectId, _snapshotOf(projectId, copy));
          }
        }
        return _snapshotOf(projectId, copy);
      },
      after: () async {
        // Its first read ended before it listened: its reach is told here.
        if (first) return _reachOf(copy);
        await _readAgain(projectId);
        return null;
      },
      left: () async {
        gone = true;
        if (!watching) return;
        if ((_watchers[projectId] = _watchers[projectId]! - 1) == 0) {
          _watchers.remove(projectId);
          _shown.remove(projectId);
          _polls.remove(projectId)?.cancel();
        }
      },
    );
  }

  /// [copy]'s snapshot for project [projectId]'s watches, kept as what they
  /// hold ([_shown]): its repository by the name the project says it by, or
  /// by the copy's own where the project has moved to another meanwhile,
  /// whose name never goes over these rows (A493).
  IssuesEvent _snapshotOf(int projectId, _RepoCopy copy) {
    final closers = _closersIn(projectId, copy.repository);
    final rows = [
      for (final issue in copy.issues.values)
        _rowOf(projectId, issue, closers: closers),
    ];
    _shown[projectId] = _ShownIssues(copy.repository, rows);
    return IssuesEvent(
      kind: IssuesEventKind.snapshot,
      repository: switch (_names[projectId]) {
        final name? when name.toLowerCase() == copy.repository => name,
        _ => copy.repository,
      },
      rows: rows,
      looks: copy.looks,
      readAt: copy.read.readAt,
      reached: copy.reached,
    );
  }

  /// Reads project [projectId]'s issues again while a device watches them,
  /// those of the repository it reads now: another than its watches hold
  /// rows of is given to them whole first, as its copy holds it. What
  /// fails is logged, and the next poll reads again. Never throws.
  Future<void> _readAgain(int projectId) async {
    try {
      final copy = await _copyOf(
        (await _repositoryOf(projectId)).toLowerCase(),
      );
      // Its rows' groups go by its Collaborators list, held with its PRs.
      await _reviews._lanes._ready(projectId);
      final shown = _shown[projectId];
      if (_closed || shown == null) return;
      // It moved again meanwhile, which reads it again itself.
      if (_repositories[projectId] != copy.repository) return;
      if (shown.repository != copy.repository) {
        _feed.tell(projectId, _snapshotOf(projectId, copy));
      }
      // Read behind an issue of it now, or within the interval, it isn't read
      // again: that read is what this one would give (S986).
      final behind = copy.behindNow;
      if (behind != null || !_decisions._isDue(copy.behind)) {
        await behind;
        // The project may have moved to another meanwhile, its rows with it.
        if (_shown[projectId]?.repository == copy.repository) {
          _feed.tell(projectId, _reachOf(copy));
        }
        return;
      }
      await _readNow(copy);
    } on Object catch (error) {
      _decisions._log('project $projectId\'s issues: not read now: $error');
    }
  }

  /// You left [tab] of project [projectId]'s Issues view, shown what came
  /// up to [upTo]: its look moves there, never back, kept with the copy,
  /// and every watch of each project on its repository is told.
  ///
  /// Throws [AgentException] `invalid` for a tab of none of the three, or
  /// a project with no repository on GitHub.
  Future<void> lookedAt(int projectId, IssueTab tab, DateTime upTo) async {
    if (tab == IssueTab.unknown) {
      throw DecisionService._invalid('no such tab of Issues');
    }
    final copy = await _copyOf((await _repositoryOf(projectId)).toLowerCase());
    await _writes.run(copy.repository, () async {
      final at = upTo.toUtc();
      final held = copy.lookOf(tab);
      if (held != null && !at.isAfter(held)) return;
      await _keepRead(copy, copy.withLook(tab, at));
      _tellAll(
        copy,
        (_) => IssuesEvent(kind: IssuesEventKind.looked, looks: copy.looks),
      );
    });
  }

  /// Find in [tab] of project [projectId]'s Issues view, as [findAll], for an
  /// app built before S1020 ([IssuesEndpoint.find]): the issues of that tab,
  /// each with where it matched as one of the places that app knows.
  ///
  /// Throws [AgentException] `invalid` for a project with no repository on
  /// GitHub.
  Future<List<IssueFound>> find(
    int projectId,
    IssueTab tab,
    String words,
  ) async => [
    for (final (:row, :at, shown: _, named: _) in await _matches(
      projectId,
      words,
    ))
      if (_inTab(row, tab))
        switch (at.where) {
          IssueFoundIn.answered => IssueFound(
            number: at.number,
            where: IssueFoundIn.comment,
            comment: at.comment,
          ),
          // Its row says nothing of it.
          IssueFoundIn.assignee ||
          IssueFoundIn.pull ||
          IssueFoundIn.chat => IssueFound(
            number: at.number,
            where: IssueFoundIn.title,
          ),
          _ => at,
        },
  ];

  /// Find in [tab] of project [projectId]'s Issues view (S1020): each issue of
  /// the copy in that tab that holds every one of [words] ([FindWords]), each
  /// by itself, with where those are that its row doesn't show ([_matches]), the
  /// latest first, as the list orders them; and the numbers of those that
  /// match in the other tabs alone. None for blank words.
  ///
  /// Throws [AgentException] `invalid` for a project with no repository on
  /// GitHub.
  Future<IssuesFound> findAll(
    int projectId,
    IssueTab tab,
    String words,
  ) async {
    final matches = await _matches(projectId, words);
    return IssuesFound(
      found: [
        for (final (:row, :at, :shown, :named) in matches)
          if (_inTab(row, tab))
            shown
                ? IssueFound(
                    number: row.number,
                    where: IssueFoundIn.shown,
                    chatId: named,
                  )
                : at,
      ],
      elsewhere: [
        for (final (:row, at: _, shown: _, named: _) in matches)
          if (!_inTab(row, tab)) row.number,
      ],
    );
  }

  /// The copy that Find looks through in project [projectId] (S1020): the one
  /// whose rows its watches hold, as the list it's typed over does, so each word
  /// typed reads memory alone, never the project's folder; with none watching,
  /// the one of the repository the project reads now.
  Future<_RepoCopy> _lookedThrough(int projectId) async {
    if (_copies[_shown[projectId]?.repository] case final watched?) {
      return watched;
    }
    final copy = await _copyOf((await _repositoryOf(projectId)).toLowerCase());
    await _held(projectId);
    return copy;
  }

  /// Each issue of project [projectId]'s copy that holds every one of [words],
  /// in any tab, the latest first: its row, and where those are that the row
  /// doesn't show: together ([_saidTogether]), or else the first of them; or, with
  /// each [shown], where the first is.
  Future<List<_IssueMatch>> _matches(int projectId, String words) async {
    final copy = await _lookedThrough(projectId);
    final looked = FindWords.of(words);
    if (looked.isEmpty) return const [];
    final asked = [
      for (final (at, part) in looked.parts.indexed)
        (
          words: looked.patterns[at],
          number: int.tryParse(part.startsWith('#') ? part.substring(1) : part),
        ),
    ];
    final closers = _closersIn(projectId, copy.repository);
    final matches = <_IssueMatch>[];
    for (final issue in copy.issues.values) {
      final row = _rowOf(projectId, issue, closers: closers);
      final places = <_IssuePlace>[];
      for (final word in asked) {
        final place = _placeOf(issue, row, word);
        if (place == null) break;
        places.add(place);
      }
      if (places.length < asked.length) continue;
      final unseen = [
        for (final (at, place) in places.indexed)
          if (!place.shown) asked[at],
      ];
      final (:at, :shown) =
          (unseen.length > 1 ? _saidTogether(issue, unseen) : null) ??
          places.where((place) => !place.shown).firstOrNull ??
          places.first;
      final named = [
        for (final place in places)
          if (place.shown) ?place.at.chatId,
      ].firstOrNull;
      matches.add((row: row, at: at, shown: shown, named: named));
    }
    return matches..sort((a, b) => b.row.at.compareTo(a.row.at));
  }

  /// Start: gives project [projectId]'s issue [number] to chat [chatId],
  /// one of its chats, as one message ([_messageOf]): [ask], the
  /// issue's number and title, its address, the words by which its pull
  /// request closes it (L593), its opening post as the copy holds it, and
  /// your notes on it no agent was given (S591). The
  /// issue is linked to that chat, which its row and the chat's head show,
  /// and its page is that chat's ([_IssuePages]). A message that went
  /// nowhere takes both back; one that may have gone in, its answer lost, or
  /// that the server's next start types, leaves both
  /// ([SendAttempt.wentNowhere]). Nothing is written to GitHub.
  ///
  /// With the app's [sendId], its message goes once (S591): the same Start
  /// again, as after an answer lost on the way, sends nothing. The skills,
  /// commands and files you picked in [ask], its [chips], are written in
  /// that chat's agent's own form, as a message's are (S757).
  ///
  /// Throws [AgentException]: `notFound` for no such chat, or an issue the
  /// copy doesn't hold open; `invalid` for a chat of another project,
  /// archived or deleted, an issue another chat was started on, which stands
  /// ([_onIt]), and a message its chat refuses.
  Future<void> giveTo(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) => _starts.run(
    projectId,
    () => _give(
      projectId,
      number,
      chatId,
      ask,
      chips: chips,
      sendId: sendId,
    ),
  );

  /// [giveTo], in project [projectId]'s Start and Undo turn.
  Future<void> _give(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    final agents = _decisions.agents;
    if (agents == null) throw DecisionService._notFound('no chat $chatId');
    await agents.sendOnce.send(
      sendId,
      chatId,
      (attempt) => _giveOnce(
        projectId,
        number,
        chatId,
        ask,
        chips,
        attempt,
      ),
      // Its message went already: a note written since is still owed.
      again: (_) {},
    );
  }

  /// [_give]'s give, the first of its id, its message sent as [attempt].
  Future<void> _giveOnce(
    int projectId,
    int number,
    int chatId,
    String ask,
    List<MessageChip> chips,
    SendAttempt attempt,
  ) async {
    final issue = await _issueOf(projectId, number);
    _reviews._gives._checkChat(projectId, chatId, 'an issue');
    final links = await _linksOf(projectId);
    final key = (issue.row.repository, number);
    if (_onIt(links[key]) case final held? when held.chatId != chatId) {
      throw refusal(
        AgentErrorKind.invalid,
        '#$number was started in chat ${held.chatId}: Undo it there first',
        says: 'An agent works on this in another chat. Undo it there first.',
      );
    }
    await _letGo(projectId, key);
    final kept = links[key]?.chatId == chatId
        ? links[key]!
        : await _link(
            projectId,
            key,
            chatId,
            title: issue.row.title,
            started: false,
          );
    try {
      await _hand(kept, issue, ask, chips, attempt);
    } on Object {
      if (attempt.wentNowhere && links[key]?.id == kept.id) {
        await _undone(projectId, key);
      }
      rethrow;
    }
  }

  /// Hands [issue] to the chat [link] links it to: its page, if it has one,
  /// with your notes no agent was given, where they stood kept for Undo
  /// ([IssueChat.givenBefore]); then its one message, [ask] first, with its
  /// [chips], sent as [attempt].
  Future<void> _hand(
    IssueChat link,
    _CopiedIssue issue,
    String ask,
    List<MessageChip> chips,
    SendAttempt attempt,
  ) async {
    final asked = MessageChips.bare(ask, chips);
    final given = await _reviews._issuePages._given(link);
    if (given != null && link.givenBefore == null) {
      final links = await _linksOf(link.projectId);
      links[(link.repository, link.number)] = await _decisions.withSession(
        (session) => IssueChat.db.updateRow(
          session,
          link.copyWith(givenBefore: given.before),
          columns: (t) => [t.givenBefore],
        ),
      );
    }
    final message = _messageOf(
      issue,
      asked.text,
      closes: await _closesOf(link.projectId, issue.row),
      notes: given?.lines ?? const [],
      kept: given?.kept,
    );
    await _decisions.agents!.sendToChat(
      link.chatId,
      message.yours,
      after: message.after,
      chips: message.yours.isEmpty ? const [] : asked.chips,
      keepsDraft: true,
      attempt: attempt,
    );
  }

  /// Start on New coordinator: launches [request] as `agents.launch` takes
  /// it, the card's role, agent, model and effort, in project
  /// [projectId]'s folder, named after its issue [number], then gives the
  /// issue to the new chat as [giveTo] does, with [request]'s task as the
  /// ask and its chips with it (S757): that message is its first. Its agent
  /// starts at once. Undo stops and deletes it ([takeBack]); so does a
  /// message that went nowhere.
  ///
  /// With a [note], your first on the issue (S591), it's kept on the
  /// issue's page and goes in that message, and Undo takes it back too, as
  /// a start that fails does.
  ///
  /// With the app's [sendId], it starts once (S591), its chat's row keeping
  /// the id, as any launch's does (S629; [AgentService.launch]): the same
  /// Start again, as after an answer lost on the way, or a restart, answers
  /// with the agent the first started, for as long as it works on the
  /// issue.
  ///
  /// Returns the agent it started.
  ///
  /// Throws [AgentException]: `notFound` for an issue the copy doesn't hold
  /// open; `invalid` for an issue another chat was started on, which stands
  /// ([_onIt]), a server that starts no agents, a project with no folder, and as
  /// `agents.launch` and [PageService.note].
  Future<AgentView> startCoordinator(
    int projectId,
    int number,
    LaunchRequest request, {
    FirstNote? note,
    String? sendId,
  }) async {
    final box = note == null
        ? null
        : await _reviews._issuePages._boxOf(
            projectId,
            number,
            note.element,
            takes: note.takes,
          );
    final (:started, :failed) = await _starts.run(
      projectId,
      () => _startCoordinator(projectId, number, request, note, sendId, box),
    );
    if (failed == null) return started;
    // Deleted once Start's turn is over, as the chat's deletion forgets
    // its links in a turn of its own ([forgetChats]).
    await _reviews._gives._deleted(started.chatId);
    Error.throwWithStackTrace(failed.error, failed.stack);
  }

  /// [startCoordinator] in project [projectId]'s Start and Undo turn, its note
  /// with the draft [box] it took: the agent it started, and why its message
  /// went nowhere, its link taken back, for the chat to be deleted after the
  /// turn. One whose message may have gone in stands, its failure thrown.
  Future<({AgentView started, ({Object error, StackTrace stack})? failed})>
  _startCoordinator(
    int projectId,
    int number,
    LaunchRequest request,
    FirstNote? note,
    String? sendId,
    int? box,
  ) async {
    final agents = _decisions.agents;
    if (agents == null) {
      throw DecisionService._invalid('the server starts no agents');
    }
    final links = await _linksOf(projectId);
    final key = ((await _repositoryOf(projectId)).toLowerCase(), number);
    final held = _onIt(links[key]);
    if (held != null &&
        sendId != null &&
        agents.chat(held.chatId)?.sendId == sendId) {
      final started = await agents.launch(request, sendId: sendId);
      return (started: started, failed: null);
    }
    final issue = await _issueOf(projectId, number);
    if (held != null) {
      throw refusal(
        AgentErrorKind.invalid,
        '#$number was started in chat ${held.chatId}: Undo it there first',
        says: 'An agent works on this in another chat. Undo it there first.',
      );
    }
    final folder = await _decisions.projects?.folderOf(projectId);
    if (folder == null) throw DecisionService._noFolder(projectId);
    await _letGo(projectId, key);
    final pages = _reviews._issuePages;
    final page = note == null ? null : await pages._opened(projectId, number);
    final noted = page == null
        ? null
        : await pages._firstNote(page, note!, box: box);
    final AgentView started;
    try {
      started = await agents.launch(
        request.copyWith(
          cwd: folder,
          name: startedNameOf(issue.row.title),
          task: null,
          images: null,
          chips: null,
          session: null,
          stop: null,
          coordinatorChatId: null,
        ),
        sendId: sendId,
      );
    } on Object {
      if (noted != null) await pages._unnoted(page!, noted.entry);
      rethrow;
    }
    final attempt = SendAttempt();
    try {
      final link = await _link(
        projectId,
        key,
        started.chatId,
        title: issue.row.title,
        started: true,
        firstNote: noted?.entry.id,
      );
      await _hand(
        link,
        issue,
        request.task ?? '',
        request.chips ?? const [],
        attempt,
      );
      if (noted != null) await pages._boxSent(page!, noted.box);
    } on Object catch (error, stack) {
      // Its message may have gone in: the start stands, its first note with
      // it, and the same Start again finds it.
      if (!attempt.wentNowhere) {
        if (noted != null) await pages._boxSent(page!, noted.box);
        rethrow;
      }
      // Its link, once made, takes its first note back with it.
      if (await _undone(projectId, key) == null && noted != null) {
        await pages._unnoted(page!, noted.entry);
      }
      return (started: started, failed: (error: error, stack: stack));
    }
    return (started: started, failed: null);
  }

  /// Undo of [giveTo] or [startCoordinator]: project [projectId]'s issue
  /// [number] is linked to no chat, its page yours again (S591), and the
  /// message stays sent; a coordinator [startCoordinator] started for it is
  /// stopped and its chat deleted, with the first note it started with,
  /// once the link is taken back: its deletion forgets the links of the
  /// other issues given to it in a turn of its own ([forgetChats]). One
  /// linked to none stays as it is.
  ///
  /// Throws [AgentException] `invalid` for a project with no repository on
  /// GitHub.
  Future<void> takeBack(int projectId, int number) async {
    final link = await _starts.run(projectId, () async {
      final repository = (await _repositoryOf(projectId)).toLowerCase();
      return _undone(projectId, (repository, number));
    });
    if (link != null && link.started) {
      await _reviews._gives._deleted(link.chatId);
    }
  }

  /// Takes back project [projectId]'s issue [key]'s link, and its page from
  /// the chat it linked it to ([_IssuePages._takenBack]), in its Start and
  /// Undo turn. Returns the link, null for none.
  Future<IssueChat?> _undone(int projectId, (String, int) key) async {
    final link = (await _linksOf(projectId))[key];
    if (link == null) return null;
    await _unlink(projectId, key);
    await _reviews._issuePages._takenBack(link, undone: true);
    return link;
  }

  /// Project [projectId]'s issue [key] is started anew: the chat it was started
  /// in lets go of it where it isn't on it any more, archived or deleted ([_onIt];
  /// S1020), its link and its page taken back as by Undo there, so that, brought
  /// back, it has no issue. The note it was started with stays, as you undid
  /// nothing yourself. Nothing for one that stands. Runs in the project's Start
  /// and Undo turn, once nothing refuses the start.
  Future<void> _letGo(int projectId, (String, int) key) async {
    final link = (await _linksOf(projectId))[key];
    if (link == null || _onIt(link) != null) return;
    await _unlink(projectId, key);
    await _reviews._issuePages._takenBack(
      link,
      // A chat deleted takes its notes with it ([forgetChats]).
      undone: _live(link) != null,
      keepsFirst: true,
    );
  }

  /// The chats [chatIds] were deleted: each issue linked to one of them is
  /// linked to none, its row told, and its page is held by no chat.
  Future<void> forgetChats(List<int> chatIds) async {
    final gone = chatIds.toSet();
    for (final MapEntry(key: projectId, value: links) in [..._links.entries]) {
      for (final MapEntry(:key, value: link) in [...links.entries]) {
        if (!gone.contains(link.chatId)) continue;
        await _starts.run(projectId, () async {
          if (links[key]?.id != link.id) return;
          await _unlink(projectId, key);
          await _reviews._issuePages._takenBack(link, undone: false);
        });
      }
    }
  }

  /// The numbers of chat [chatId]'s project's issues started in it, oldest
  /// first, as its row names them ([ChatListRow.issues]): those of the
  /// repository the project reads now, as its row opens them there. None
  /// before the decisions were read, and that repository found.
  List<int> issuesOf(int chatId) {
    final projectId = _decisions.agents?.chat(chatId)?.projectId;
    final links = projectId == null ? null : _links[projectId];
    if (links == null) return const [];
    // Oldest first by the order they were made in, which a time to the
    // millisecond may not tell apart.
    return [
      for (final link in [
        ...links.values,
      ]..sort((a, b) => a.id!.compareTo(b.id!)))
        if (link.chatId == chatId &&
            link.repository == _repositories[projectId])
          link.number,
    ];
  }

  /// The cards of the issues Start gave chat [chatId] (A688): each at the time
  /// you pressed it, for as long as the chat has the issue.
  List<ChatItem> _cardsIn(int chatId) => [
    for (final links in _links.values)
      for (final link in links.values)
        if (link.chatId == chatId) ?_cardOf(link),
  ];

  /// [link]'s card in its chat; null for one made before the server kept its
  /// title, as nothing is made up for a chat from before.
  static ChatItem? _cardOf(IssueChat link) => switch (link.title) {
    final title? => ChatItem(
      id: 'issue:${link.id}',
      kind: ChatItemKind.issueCard,
      truncated: false,
      running: false,
      queued: false,
      issue: IssueGiven(
        projectId: link.projectId,
        repository: link.repository,
        number: link.number,
        title: title,
      ),
      at: link.at,
    ),
    null => null,
  };

  /// The issue last started in chat [chatId], of those its row names
  /// ([issuesOf]), and when, as its row says it until someone writes there
  /// ([ReviewService.givenTo]; S900): its number, and its title while the
  /// copy holds it. Null for none.
  ({DateTime at, String words})? _startedIn(int chatId) {
    final projectId = _decisions.agents?.chat(chatId)?.projectId;
    final number = issuesOf(chatId).lastOrNull;
    if (projectId == null || number == null) return null;
    final repository = _repositories[projectId]!;
    final title = _copies[repository]?.issues[number]?.row.title;
    return (
      at: _links[projectId]![(repository, number)]!.at,
      words: ['Issue #$number', ?title].join(' · '),
    );
  }

  /// The PRs' lanes of project [projectId] read again, or its
  /// Collaborators list moved (S556): each of its rows whose group or the
  /// PRs that close it moved is told again.
  void lanesMoved(int projectId) => _retell(projectId);

  /// PR [number] of project [projectId] moved, came or went, or who wrote it or
  /// holds its review did (S1020): the rows of the issues it closes, or closed as
  /// last told, are told where that moved them, and no other is read.
  void pullMoved(int projectId, int number) {
    final shown = _shown[projectId];
    final copy = _copies[shown?.repository];
    if (_closed || shown == null || copy == null) return;
    final pull = _reviews._lanes._projects[projectId]?.pulls[number];
    for (final closed in {
      ...shown.closedBy(number),
      for (final each in pull?.closes ?? const <PullRequestIssue>[])
        each.number,
    }) {
      if (copy.issues[closed] case final issue?) {
        _tellMoved(projectId, shown, _rowOf(projectId, issue));
      }
    }
  }

  /// Review [pageId]'s page moved, its holder, its drop or its close among that
  /// (S1020): the issues its PR closes are told who's on them ([pullMoved]).
  void reviewMoved(int pageId) {
    final page = _reviews._pages._rows[pageId];
    final shown = _shown[page?.projectId];
    if (page == null || shown == null) return;
    final number = _reviews._lanes._numberIn(pageId, shown.repository);
    if (number != null) pullMoved(page.projectId, number);
  }

  /// Folders of project [projectId]'s chats came to [branches], or left them, as
  /// Code's Work read them (S1020): the issues that a PR from one closes are told
  /// who wrote it ([pullMoved]).
  void branchesMoved(int projectId, Set<String> branches) {
    if (!_shown.containsKey(projectId)) return;
    final pulls = _reviews._lanes._projects[projectId]?.pulls.values;
    for (final pull in [...?pulls]) {
      if (branches.contains(pull.headBranch)) pullMoved(projectId, pull.number);
    }
  }

  /// The chats were read (S1020), as the server starts, which each watch waits
  /// for ([_held]): those archived are known from then on, so that one brought
  /// back is told ([chatMoved]).
  void chatsLoaded() => _ended.addAll([
    for (final chatId in _decisions.agents?.chats.keys ?? const <int>[])
      if (!_reviews._stands(chatId)) chatId,
  ]);

  /// [chat] moved (S1020): once it's archived, brought back or deleted, the
  /// rows of its project's issues it's on, or was on, are told, and the glances of
  /// those it was started in.
  void chatMoved(Chat chat) {
    final chatId = chat.id!;
    final moved = _reviews._stands(chatId)
        ? _ended.remove(chatId)
        : _ended.add(chatId);
    final projectId = chat.projectId;
    if (!moved || projectId == null) return;
    _retell(projectId);
    for (final link in [...?_links[projectId]?.values]) {
      if (link.chatId != chatId) continue;
      _reviews._glances._tell((
        projectId: projectId,
        repository: link.repository,
        number: link.number,
      ));
    }
  }

  /// Project [projectId]'s rows that moved since its watches were last
  /// told them, each told once ([_shown]).
  void _retell(int projectId) {
    final shown = _shown[projectId];
    if (_closed || shown == null) return;
    final copy = _copies[shown.repository];
    if (copy == null) return;
    final closers = _closersIn(projectId, copy.repository);
    for (final issue in copy.issues.values) {
      _tellMoved(projectId, shown, _rowOf(projectId, issue, closers: closers));
    }
  }

  /// Tells project [projectId]'s watches [row] where it isn't as [shown], what
  /// they hold, has it.
  void _tellMoved(int projectId, _ShownIssues shown, IssueRow row) {
    if (!shown.holds(row)) _tellRow(projectId, row);
  }

  /// Tells project [projectId]'s watches [row] as it changed, one of the
  /// repository they hold rows of, kept as they hold it ([_shown]).
  void _tellRow(int projectId, IssueRow row) {
    _shown[projectId]?.take(row);
    _feed.tell(projectId, IssuesEvent(kind: IssuesEventKind.changed, row: row));
  }

  /// Issue [key]'s copy, as a glance takes it in place of reading GitHub
  /// (S569's reads, taken over): its issue as GitHub's REST gives one and
  /// its comments, oldest first; null for one the copy doesn't hold.
  ({Map<String, Object?> issue, List<Map<String, Object?>> comments})? copiedOf(
    String repository,
    int number,
  ) {
    final issue = _copies[repository.toLowerCase()]?.issues[number];
    if (issue == null) return null;
    return (
      issue: issue.asGitHub(repository),
      comments: [for (final each in issue.inOrder) _commentAsGitHub(each)],
    );
  }

  /// The copy that holds issue [key], once it was read from the database
  /// (S986); null where none does.
  _RepoCopy? copyWith(_IssueKey key) => switch (_copies[key.repository]) {
    final copy? when copy.issues.containsKey(key.number) => copy,
    _ => null,
  };

  /// Reads [copy] again behind an issue of it that a device opens, or has open
  /// (S986), as its list's opening does, and your login with it. Those who ask
  /// at once share the one read, a list's own under way too; once it came back,
  /// none is due for [DecisionService.pullEvery], and one that failed counts for
  /// none. GitHub's failure leaves it as it was, its reach told. Never throws.
  Future<void> readBehind(_RepoCopy copy) =>
      copy.behindNow ??= _readBehind(copy).whenComplete(() {
        copy.behindNow = null;
      });

  Future<void> _readBehind(_RepoCopy copy) async {
    if (!_turns.isIdleOf(copy.repository)) {
      return _turns.idleOf(copy.repository);
    }
    if (copy.reached != false && !_decisions._isDue(copy.read.readAt)) return;
    await Future.wait<void>([_youOf(), _readNow(copy)]);
    if (copy.reached ?? false) copy.behind = copy.read.readAt;
  }

  /// GitHub took [comment], yours, on issue [number] of [repository], as it
  /// answered it (S985): it's among the issue's in the copy from here on, once,
  /// by GitHub's id, by which the next read finds it, and each watch is told
  /// the issue's row. An issue the copy doesn't hold is read from GitHub, by its
  /// glance or by the read under way, which takes it with it ([_kept]).
  ///
  /// How far the copy has read GitHub stays as it was, and so does what it says
  /// of the issue itself: what others wrote before your words is still to be read.
  Future<void> posted(
    String repository,
    int number,
    Map<String, Object?> comment,
  ) {
    final name = repository.toLowerCase();
    return _writes.run(name, () async {
      final row = _commentRowOf(name, number, comment);
      final copy = _copies[name]?..posted?[row.commentId] = row;
      final issue = copy?.issues[number];
      if (issue?.comments.containsKey(row.commentId) ?? false) return;
      final kept = await _decisions.withSession<List<IssueCopyComment>>((
        session,
      ) async {
        final held = copy == null
            ? await IssueCopy.db.findFirstRow(
                session,
                where: (t) =>
                    t.repository.equals(name) & t.number.equals(number),
              )
            : issue?.row;
        if (held == null) return const [];
        return IssueCopyComment.db.insert(
          session,
          [row],
          ignoreConflicts: true,
        );
      });
      if (issue == null || kept.isEmpty) return;
      issue.comments[row.commentId] = kept.single;
      issue.moved();
      for (final projectId in _watchedOn(copy!)) {
        _tellRow(projectId, _rowOf(projectId, issue));
      }
    });
  }

  // ---- The copy's reads.

  /// Reads [copy] for project [projectId]'s first watch, its first read:
  /// GitHub's refusal for good refuses the watch, as the PRs' does; one
  /// GitHub gets over by itself leaves the copy as it is, empty, and its
  /// reach says so.
  Future<void> _readOrRefuse(int projectId, _RepoCopy copy) async {
    try {
      await _turns.run(copy.repository, () => _read(copy));
    } on GitHubException catch (error) {
      if (!_PullLanes._lasting(error)) return;
      throw refusal(
        AgentErrorKind.invalid,
        'GitHub can\'t read project $projectId\'s issues: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
  }

  /// Reads [copy] again, one read at a time, a read asked for while one
  /// waits to start joining it; GitHub's failure leaves it as it was,
  /// logged, its reach told.
  Future<void> _readNow(_RepoCopy copy) {
    if (_closed) return Future.value();
    if (_waiting[copy.repository] case final waiting?) return waiting;
    final read = _turns.run(copy.repository, () async {
      // Started: a read asked for from now on waits for the next.
      _waiting.removeWhere((repository, _) => repository == copy.repository);
      try {
        await _read(copy);
      } on GitHubException catch (error) {
        _decisions._log('${copy.repository}\'s issues: not read now: $error');
      } on Object catch (error) {
        _decisions._log('${copy.repository}\'s issues: not read: $error');
      }
    });
    _waiting[copy.repository] = read;
    return read;
  }

  /// Each repository's read that waits to start, by its name.
  final _waiting = <String, Future<void>>{};

  /// Reads [copy] from GitHub: whole the first time, then what changed
  /// since; keeps what it read in the database, and tells each watch of
  /// each project on its repository the rows that changed, came or went,
  /// then its reach. A failure tells the reach, and is rethrown.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<void> _read(_RepoCopy copy) async {
    if (_closed) return;
    final github = _decisions.github!;
    final asked = _reviews._glances.asks();
    copy.posted = {};
    try {
      final _ReadOut out;
      try {
        out = copy.read.since == null
            ? await _readWhole(copy, github)
            : await _readSince(copy, github);
      } on GitHubException {
        _reached(copy, false);
        rethrow;
      }
      await _keep(copy, out, asked);
    } finally {
      copy.posted = null;
    }
    _reached(copy, true);
    _reviews._closes.copyRead(copy.repository);
  }

  /// Every open issue of [copy]'s repository, with its comments, by
  /// GraphQL, 100 issues a page, the rest of an issue's comments past its
  /// first 100 by REST.
  Future<_ReadOut> _readWhole(_RepoCopy copy, GitHubClient github) async {
    final [owner, name] = copy.repository.split('/');
    final issues =
        <int, ({Map<String, Object?> issue, List<Object?> comments})>{};
    String? after;
    do {
      final data = await github.graphql(
        _openIssuesQuery,
        variables: {'owner': owner, 'name': name, 'after': after},
        nullsMissing: true,
      );
      final page = switch (data) {
        {'repository': {'issues': final Map<String, Object?> page}} => page,
        // GitHub's NOT_FOUND, for a repository you can't read, as REST's 404.
        _ => throw GitHubException(
          GitHubFailure.refused,
          'GitHub has no repository ${copy.repository} you can read',
          status: HttpStatus.notFound,
        ),
      };
      for (final node in page['nodes'] as List? ?? const []) {
        if (node is! Map<String, Object?>) continue;
        final issue = _fromGraphql(node);
        final number = issue['number']! as int;
        final comments = switch (node['comments']) {
          {'nodes': final List<Object?> nodes, 'totalCount': final int total}
              when total > nodes.length =>
            (await github.readPages(
              '/repos/${copy.repository}/issues/$number/comments?per_page=100',
            )).items,
          {'nodes': final List<Object?> nodes} => [
            for (final each in nodes)
              if (each is Map<String, Object?>) _commentFromGraphql(each),
          ],
          _ => const <Object?>[],
        };
        issues[number] = (issue: issue, comments: comments);
      }
      after = switch (page['pageInfo']) {
        {'hasNextPage': true, 'endCursor': final String cursor} => cursor,
        _ => null,
      };
    } while (after != null);
    return _ReadOut(
      whole: true,
      open: {
        for (final MapEntry(:key, :value) in issues.entries) key: value.issue,
      },
      comments: {
        for (final MapEntry(:key, :value) in issues.entries)
          key: [...value.comments.whereType<Map<String, Object?>>()],
      },
    );
  }

  /// What changed in [copy]'s repository since the latest `updated_at` it
  /// holds: its issues updated since, conditionally, a closed one among
  /// them leaving, and its comments written or edited since; then the
  /// comments, whole, of each issue new to it, or whose count doesn't
  /// match the comments it holds.
  Future<_ReadOut> _readSince(_RepoCopy copy, GitHubClient github) async {
    final repository = copy.repository;
    final since = Uri.encodeQueryComponent(copy.read.since!);
    final listed = (await github.readPages(
      '/repos/$repository/issues?state=all&sort=updated&direction=asc'
      '&since=$since&per_page=100',
    )).items;
    final open = <int, Map<String, Object?>>{};
    final closed = <int>{};
    for (final item in listed.whereType<Map<String, Object?>>()) {
      // The endpoint lists PRs too (github.md, *Reads and refresh*).
      if (item.containsKey('pull_request')) continue;
      final number = item['number'];
      if (number is! int) continue;
      if (item['state'] == 'open') {
        open[number] = item;
      } else {
        closed.add(number);
      }
    }
    final written = (await github.readPages(
      '/repos/$repository/issues/comments?sort=updated&direction=asc'
      '&since=$since&per_page=100',
    )).items;
    final comments = <int, List<Map<String, Object?>>>{};
    for (final item in written.whereType<Map<String, Object?>>()) {
      final number = _numberIn(item['issue_url']);
      if (number == null || closed.contains(number)) continue;
      if (!open.containsKey(number) && !copy.issues.containsKey(number)) {
        continue;
      }
      (comments[number] ??= []).add(item);
    }
    // An issue new to the copy, or whose comments' count no longer matches
    // what it would hold, is read whole.
    final whole = <int, List<Map<String, Object?>>>{};
    for (final MapEntry(key: number, value: item) in open.entries) {
      final held = copy.issues[number];
      final count = item['comments'] as int? ?? 0;
      final ids = {
        ...?held?.comments.keys,
        for (final each in comments[number] ?? const <Map<String, Object?>>[])
          if (each['id'] case final int id) id,
      };
      if (held == null || ids.length != count) {
        whole[number] = [
          ...(await github.readPages(
            '/repos/$repository/issues/$number/comments?per_page=100',
          )).items.whereType<Map<String, Object?>>(),
        ];
      }
    }
    return _ReadOut(
      whole: false,
      open: open,
      closed: closed,
      comments: comments,
      wholeComments: whole,
    );
  }

  /// Takes [out], a read of [copy], in its writes' turn ([_writes]), so against
  /// what the copy holds as it's written, and writes it ([_write]): the issues
  /// that left the copy, and those that moved in it.
  Future<({Set<int> gone, Set<int> moved})> _kept(
    _RepoCopy copy,
    _ReadOut out,
  ) async {
    final repository = copy.repository;
    final gone = <int>{
      ...out.closed.where(copy.issues.containsKey),
      // A whole read holds every open issue: one it lacks closed.
      if (out.whole) ...copy.issues.keys.where((n) => !out.open.containsKey(n)),
    };
    var since = copy.read.since;
    void later(String? at) {
      if (at != null && (since == null || at.compareTo(since!) > 0)) {
        since = at;
      }
    }

    // What moved of each issue: its row, then its comments.
    final moved = <int>{};
    final issues = <IssueCopy>[];
    for (final MapEntry(key: number, value: item) in out.open.entries) {
      later(item['updated_at'] as String?);
      final held = copy.issues[number]?.row;
      final row = _copyRowOf(repository, item, held: held);
      // Older never takes the place of newer (S986).
      if (held != null &&
          (_sameIssue(held, row) || row.updatedAt.isBefore(held.updatedAt))) {
        continue;
      }
      issues.add(row);
      moved.add(number);
    }
    // Each issue's comments read whole, in place of those held, by GitHub's
    // ids; the others' written or edited since, beside those held.
    final whole = out.whole ? out.comments : out.wholeComments;
    final kept = <int, Set<int>>{
      for (final MapEntry(key: number, value: items) in whole.entries)
        number: {
          for (final item in items)
            if (item['id'] case final int id) id,
        },
    };
    final comments = <IssueCopyComment>[];
    // Yours, posted while it read: GitHub may have given these before it.
    for (final row in copy.posted?.values ?? const <IssueCopyComment>[]) {
      final ids = kept[row.number];
      if (ids == null || !ids.add(row.commentId)) continue;
      if (copy.issues[row.number]?.comments[row.commentId] != null) continue;
      comments.add(row);
      moved.add(row.number);
    }
    void take(int number, Map<String, Object?> item) {
      later(item['updated_at'] as String?);
      final id = item['id'];
      if (id is! int) return;
      final held = copy.issues[number]?.comments[id];
      final row = _commentRowOf(repository, number, item, held: held);
      if (held != null &&
          (_sameComment(held, row) || row.updatedAt.isBefore(held.updatedAt))) {
        return;
      }
      comments.add(row);
      moved.add(number);
    }

    for (final MapEntry(key: number, value: items) in out.comments.entries) {
      if (whole.containsKey(number)) continue;
      for (final item in items) {
        take(number, item);
      }
    }
    for (final MapEntry(key: number, value: items) in whole.entries) {
      final held = copy.issues[number]?.comments.keys ?? const <int>[];
      if (held.any((id) => !kept[number]!.contains(id))) moved.add(number);
      for (final item in items) {
        take(number, item);
      }
    }
    await _write(copy, gone, issues, comments, kept, moved, since);
    return (gone: gone, moved: moved);
  }

  /// Keeps [out], a read of [copy] [asked] for then ([_IssueGlances.asks]), in
  /// the database and in [copy], then tells each watch the rows that changed,
  /// came or went, and the glances what moved.
  Future<void> _keep(_RepoCopy copy, _ReadOut out, int asked) async {
    final repository = copy.repository;
    final (:gone, :moved) = await _writes.run(
      repository,
      () => _kept(copy, out),
    );
    copy.asked = asked;
    _decisions.gitHubPictures?.drop(repository, gone);
    // What's yours in each keeps its title and its state (S709).
    _reviews._issueBoxes.issuesRead(
      repository,
      read: out.open,
      closed: out.closed,
      whole: out.whole,
    );
    for (final number in gone) {
      for (final projectId in _watchedOn(copy)) {
        _shown[projectId]?.drop(number);
      }
      _tellAll(
        copy,
        (_) => IssuesEvent(kind: IssuesEventKind.removed, number: number),
      );
    }
    for (final number in moved) {
      final issue = copy.issues[number];
      if (issue == null) continue;
      for (final projectId in _watchedOn(copy)) {
        _tellRow(projectId, _rowOf(projectId, issue));
      }
    }
    // One that left it closed, as a glance of it says (S591).
    _reviews._glances.copyMoved(repository, {...gone, ...moved});
  }

  /// Writes a read of [copy], in its writes' turn ([_writes]): the issues
  /// [gone], the [issues] and [comments] that moved, the comments [kept]
  /// of each issue read whole, and its read row as far as [since], your
  /// looks as they stand now; then takes them into [copy], [moved] the
  /// issues they touch. The first read sets each look ([_seenAll]).
  Future<void> _write(
    _RepoCopy copy,
    Set<int> gone,
    List<IssueCopy> issues,
    List<IssueCopyComment> comments,
    Map<int, Set<int>> kept,
    Set<int> moved,
    String? since,
  ) async {
    final repository = copy.repository;
    final read = copy.read.copyWith(
      readAt: _decisions._now().toUtc(),
      since: since,
      login: _you ?? copy.read.login,
    );
    final first = copy.read.readAt == null;
    final (keptIssues, keptComments, keptRead) = await _decisions.withSession(
      (session) => session.db.transaction((transaction) async {
        for (final number in gone) {
          await IssueCopy.db.deleteWhere(
            session,
            where: (t) =>
                t.repository.equals(repository) & t.number.equals(number),
            transaction: transaction,
          );
          await IssueCopyComment.db.deleteWhere(
            session,
            where: (t) =>
                t.repository.equals(repository) & t.number.equals(number),
            transaction: transaction,
          );
        }
        for (final MapEntry(key: number, value: ids) in kept.entries) {
          await IssueCopyComment.db.deleteWhere(
            session,
            where: (t) =>
                t.repository.equals(repository) &
                t.number.equals(number) &
                t.commentId.notInSet(ids),
            transaction: transaction,
          );
        }
        // New rows and held ones, each kind in one statement.
        return (
          [
            ...await IssueCopy.db.insert(
              session,
              [...issues.where((row) => row.id == null)],
              transaction: transaction,
            ),
            ...await IssueCopy.db.update(
              session,
              [...issues.where((row) => row.id != null)],
              transaction: transaction,
            ),
          ],
          [
            ...await IssueCopyComment.db.insert(
              session,
              [...comments.where((row) => row.id == null)],
              transaction: transaction,
            ),
            ...await IssueCopyComment.db.update(
              session,
              [...comments.where((row) => row.id != null)],
              transaction: transaction,
            ),
          ],
          read.id == null
              ? await IssueCopyRead.db.insertRow(
                  session,
                  read,
                  transaction: transaction,
                )
              : await IssueCopyRead.db.updateRow(
                  session,
                  read,
                  transaction: transaction,
                ),
        );
      }),
    );
    // Taken into the copy once written.
    for (final number in gone) {
      copy.issues.remove(number);
    }
    for (final row in keptIssues) {
      (copy.issues[row.number] ??= _CopiedIssue(row)).row = row;
    }
    for (final MapEntry(key: number, value: ids) in kept.entries) {
      copy.issues[number]?.comments.removeWhere((id, _) => !ids.contains(id));
    }
    for (final row in keptComments) {
      copy.issues[row.number]?.comments[row.commentId] = row;
    }
    for (final number in moved) {
      copy.issues[number]?.moved();
    }
    copy.read = keptRead;
    // The first read marks every issue seen, in every tab.
    if (first) await _seenAll(copy);
  }

  /// Sets each of [copy]'s looks to the latest that somebody other than
  /// you wrote in any issue it holds, as its first read ends: nothing is
  /// new until something moves after it. Each watch of each project on its
  /// repository is told, as a look a device moves is, as one that opened
  /// while GitHub was out of reach has none yet.
  Future<void> _seenAll(_RepoCopy copy) async {
    final you = await _youOf() ?? copy.read.login;
    DateTime? latest;
    for (final issue in copy.issues.values) {
      final at = issue.othersAt(you);
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    if (latest == null) return;
    var read = copy.read;
    for (final tab in const [
      IssueTab.yours,
      IssueTab.collaborators,
      IssueTab.community,
    ]) {
      if (copy.lookOf(tab) == null) {
        read = _RepoCopy._withLookIn(read, tab, latest);
      }
    }
    await _keepRead(copy, read);
    _tellAll(
      copy,
      (_) => IssuesEvent(kind: IssuesEventKind.looked, looks: copy.looks),
    );
  }

  /// Keeps [read] as [copy]'s read row.
  Future<void> _keepRead(_RepoCopy copy, IssueCopyRead read) async {
    copy.read = await _decisions.withSession(
      (session) => _storeRead(session, read),
    );
  }

  static Future<IssueCopyRead> _storeRead(
    Session session,
    IssueCopyRead read,
  ) => read.id == null
      ? IssueCopyRead.db.insertRow(session, read)
      : IssueCopyRead.db.updateRow(session, read);

  static Future<IssueCopyRead?> _readRowOf(
    Session session,
    String repository,
  ) => IssueCopyRead.db.findFirstRow(
    session,
    where: (t) => t.repository.equals(repository),
  );

  // ---- The copy's open PRs (S672).

  /// [repository]'s open PRs as its copy keeps them, and how far it has
  /// read, for the PRs' lanes: its issues aren't read for them.
  Future<({List<PullCopy> pulls, IssueCopyRead? read})> pullsOf(
    Session session,
    String repository,
  ) async => (
    pulls: await PullCopy.db.find(
      session,
      where: (t) => t.repository.equals(repository),
      orderBy: (t) => t.number,
    ),
    read: await _readRowOf(session, repository),
  );

  /// The row of PR [number] of [repository], as `owner/name`, as its copy keeps
  /// it, which says what it closes (S980), null for none; and when the copy's PRs
  /// last matched GitHub, the epoch before a first read. That is read first, so
  /// nothing written meanwhile is dated later than it is.
  Future<({PullCopy? pull, DateTime at})> pullIn(
    String repository,
    int number,
  ) => _decisions.withSession((session) async {
    final name = repository.toLowerCase();
    final read = await _readRowOf(session, name);
    final pull = await PullCopy.db.findFirstRow(
      session,
      where: (t) => t.repository.equals(name) & t.number.equals(number),
    );
    return (pull: pull, at: read?.pullsReadAt ?? _never);
  });

  /// Those of the issues [numbers] of [repository], as `owner/name`, that its copy
  /// holds open (S980), by their numbers; and when it last matched GitHub, as
  /// [pullIn] has the PRs'.
  Future<({Map<int, IssueCopy> open, DateTime at})> openIn(
    String repository,
    Set<int> numbers,
  ) => _decisions.withSession((session) async {
    final name = repository.toLowerCase();
    final read = await _readRowOf(session, name);
    final open = numbers.isEmpty
        ? const <IssueCopy>[]
        : await IssueCopy.db.find(
            session,
            where: (t) => t.repository.equals(name) & t.number.inSet(numbers),
          );
    return (
      open: {for (final issue in open) issue.number: issue},
      at: read?.readAt ?? _never,
    );
  });

  static final _never = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  /// Keeps [pulls], open PRs of one repository, as they stand when they're
  /// written, each in place of what the copy held of it.
  Future<void> keepPulls(List<PullCopy> pulls) async {
    if (pulls.isEmpty) return;
    await _writes.run(
      pulls.first.repository,
      () => _decisions.withSession(
        (session) => PullCopy.db.upsert(
          session,
          // Another project on the repository may have kept it first.
          [for (final pull in pulls) pull.copyWith(id: null)],
          conflictColumns: (t) => [t.repository, t.number],
          noReturn: true,
        ),
      ),
    );
  }

  /// Drops [repository]'s PRs [closed] from its copy, with the pictures in their
  /// words (S1037).
  Future<void> dropPulls(String repository, Set<int> closed) =>
      _writes.run(repository, () async {
        await _decisions.withSession(
          (session) => PullCopy.db.deleteWhere(
            session,
            where: (t) =>
                t.repository.equals(repository) & t.number.inSet(closed),
          ),
        );
        _decisions.gitHubPictures?.drop(repository, closed);
      });

  /// Keeps that [repository]'s open PRs match GitHub now, what moved read as
  /// far as [since], as [login] when it's known. Returns when, as the copy
  /// keeps it.
  Future<DateTime> pullsRead(
    String repository, {
    required String? login,
    required String? since,
  }) => _writes.run(repository, () async {
    final held = _copies[repository];
    final read = await _decisions.withSession((session) async {
      final now =
          held?.read ??
          await _readRowOf(session, repository) ??
          IssueCopyRead(repository: repository);
      return _storeRead(
        session,
        now.copyWith(
          pullsReadAt: _decisions._now().toUtc(),
          pullsSince: since,
          login: login ?? now.login,
        ),
      );
    });
    held?.read = read;
    return read.pullsReadAt!;
  });

  /// A read of [copy] ended, [reached] GitHub or not: each watch of each
  /// project on its repository is told.
  void _reached(_RepoCopy copy, bool reached) {
    final moved = (copy.reached ?? true) != reached;
    copy.reached = reached;
    _tellAll(copy, (_) => _reachOf(copy));
    if (moved) _reviews._glances.reachMoved(copy.repository);
  }

  /// [copy]'s reach as it stands: when it last matched GitHub, and whether
  /// its last read reached it.
  static IssuesEvent _reachOf(_RepoCopy copy) => IssuesEvent(
    kind: IssuesEventKind.reach,
    readAt: copy.read.readAt,
    reached: copy.reached,
  );

  /// Tells each watched project on [copy]'s repository what [event] gives
  /// it.
  void _tellAll(_RepoCopy copy, IssuesEvent Function(int projectId) event) {
    for (final projectId in _watchedOn(copy)) {
      _feed.tell(projectId, event(projectId));
    }
  }

  /// The projects whose watches hold [copy]'s rows now; none once the lists
  /// close.
  List<int> _watchedOn(_RepoCopy copy) => [
    if (!_closed)
      for (final MapEntry(key: projectId, value: shown) in _shown.entries)
        if (shown.repository == copy.repository) projectId,
  ];

  // ---- The rows.

  /// Once the chats are read, as the server starts: which of them stand, and so
  /// are on an issue, is known from then on (S1020).
  Future<void> untilChats() async {
    if (_decisions.agents case final agents? when !agents.isLoaded) {
      await agents.loaded;
    }
  }

  /// Reads what project [projectId]'s rows rest on beside the copy, each once,
  /// from what the server keeps: its PRs and its Collaborators list, its links,
  /// and Code's Work's rows, as they were last read (S1020). The chats are read
  /// first, as the server starts, so that the first rows told say who's on them.
  Future<void> _held(int projectId) async {
    await untilChats();
    await _reviews._lanes._ready(projectId);
    await _linksOf(projectId);
    await _reviews._work._loaded(projectId);
  }

  /// The open PRs that close each issue of [repository], in lower case, the
  /// lowest first, by the issue's number, as project [projectId] holds them.
  /// None while those are still of the repository it left.
  Map<int, List<PullCopy>> _closersIn(int projectId, String repository) {
    final project = _reviews._lanes._projects[projectId];
    if (project == null || project.repository.toLowerCase() != repository) {
      return const {};
    }
    final closers = <int, List<PullCopy>>{};
    for (final number in project.pulls.keys.toList()..sort()) {
      final pull = project.pulls[number]!;
      for (final issue in {for (final each in pull.closes) each.number}) {
        (closers[issue] ??= []).add(pull);
      }
    }
    return closers;
  }

  /// The chats on issue [number] of [repository], in lower case, in project
  /// [projectId] (S1020; issue-agents/p1 A), each while it stands
  /// ([ReviewService._stands]), the one made last first: that it was started in;
  /// and, of [closers], the open PRs that close it, those that wrote one, as
  /// Code's Work knows them ([_WorkRows.writersOf]), and that hold its review
  /// ([ReviewService._reviewerOf]). Each once, by the first that holds.
  List<IssueAgent> _agentsOn(
    int projectId,
    String repository,
    int number,
    List<PullCopy> closers,
  ) {
    final on = <int, IssueAgent>{};
    void add(int? chatId, IssueAgentHow how, int? pull) {
      if (chatId == null || !_reviews._stands(chatId)) return;
      on[chatId] = IssueAgent(chatId: chatId, how: how, pull: pull);
    }

    // The latest PR's in the place of one before it, and the first way in the
    // place of the others.
    for (final pull in closers) {
      final holder = _reviews._reviewerOf(projectId, repository, pull.number);
      add(holder, IssueAgentHow.reviews, pull.number);
    }
    for (final pull in closers) {
      final written = _WorkRows.writtenAs(pull);
      for (final chatId in _reviews._work.writersOf(projectId, written)) {
        add(chatId, IssueAgentHow.wrote, pull.number);
      }
    }
    if (_onIt(_links[projectId]?[(repository, number)]) case final link?) {
      add(link.chatId, IssueAgentHow.started, on[link.chatId]?.pull);
    }
    return on.values.toList()..sort((a, b) => b.chatId.compareTo(a.chatId));
  }

  /// The chats on issue [number] of [repository] in project [projectId], as its
  /// row there names them ([_agentsOn]), for what a chat is on (S1027).
  List<IssueAgent> agentsOn(int projectId, String repository, int number) {
    final name = repository.toLowerCase();
    return _agentsOn(
      projectId,
      name,
      number,
      _closersIn(projectId, name)[number] ?? const [],
    );
  }

  /// [repository], in lower case, as project [projectId]'s PRs name theirs, where
  /// that's the one.
  String nameOf(int projectId, String repository) =>
      switch (_reviews._lanes._projects[projectId]?.repository) {
        final name? when name.toLowerCase() == repository => name,
        _ => repository,
      };

  /// [issue]'s row in project [projectId]'s Issues view, by the PRs that close
  /// each issue there, [closers], read now where none are given.
  IssueRow _rowOf(
    int projectId,
    _CopiedIssue issue, {
    Map<int, List<PullCopy>>? closers,
  }) {
    final row = issue.row;
    final you =
        _reviews._lanes._projects[projectId]?.you ??
        _you ??
        _copies[row.repository]?.read.login;
    final me = you?.toLowerCase();
    final byYou = me != null && row.author.toLowerCase() == me;
    final last = issue.inOrder.lastOrNull;
    final othersAt = issue.othersAt(you);
    final closing =
        (closers ?? _closersIn(projectId, row.repository))[row.number] ??
        const <PullCopy>[];
    final project = _reviews._lanes._projects[projectId];
    final standings = project?.standings ?? const {};
    final lane = laneOf(
      row.author.toLowerCase(),
      row.association,
      added: {
        for (final MapEntry(key: login, value: entry) in standings.entries)
          if (entry.standing == CollaboratorStanding.added) login,
      },
      community: {
        for (final MapEntry(key: login, value: entry) in standings.entries)
          if (entry.standing == CollaboratorStanding.community) login,
      },
    );
    return IssueRow(
      number: row.number,
      title: row.title,
      author: row.author,
      avatarUrl: row.avatarUrl,
      byYou: byYou,
      yours:
          byYou ||
          (me != null &&
              row.assignees.any((login) => login.toLowerCase() == me)),
      group: switch (lane) {
        PullRequestLane.collaborators => IssueGroup.collaborators,
        _ => IssueGroup.community,
      },
      labels: row.labels,
      openedAt: row.openedAt,
      lastWord: last == null
          ? null
          : IssueWord(
              login: last.author,
              avatarUrl: last.avatarUrl,
              at: last.at,
              byYou: me != null && last.author.toLowerCase() == me,
            ),
      at: othersAt ?? row.openedAt,
      othersAt: othersAt,
      chatId: chatOf(projectId, row.repository, row.number),
      pulls: [for (final pull in closing) pull.number],
      agents: _agentsOn(projectId, row.repository, row.number, closing),
    );
  }

  /// Whether [row] stands in [tab].
  static bool _inTab(IssueRow row, IssueTab tab) => switch (tab) {
    IssueTab.yours => row.yours,
    IssueTab.collaborators => row.group == IssueGroup.collaborators,
    IssueTab.community => row.group == IssueGroup.community,
    IssueTab.unknown => false,
  };

  /// Where [issue] holds [word], as Find looks for it: what its [row] shows
  /// first, its number, its title, its author, who spoke last, the newest PR
  /// that closes it and the newest chat on it, for which the row has nothing to
  /// say; then a label, who answered, who it's assigned to, another PR, another
  /// chat, its post, and a comment, oldest first. Null for nowhere.
  _IssuePlace? _placeOf(_CopiedIssue issue, IssueRow row, _FindWord word) {
    _IssuePlace at(
      IssueFoundIn where, {
      int? comment,
      String? login,
      int? pull,
      int? chatId,
      bool shown = false,
    }) => (
      at: IssueFound(
        number: row.number,
        where: where,
        comment: comment,
        login: login,
        pull: pull,
        chatId: chatId,
      ),
      shown: shown,
    );
    bool holds(String folded) => folded.contains(word.words);
    bool names(IssueAgent agent) =>
        holds(foldedText(_decisions.agents!.nameTold(agent.chatId)));
    final text = issue.text;
    final last = issue.inOrder.lastOrNull;
    final agents = row.agents!;
    if (word.number == row.number) return at(IssueFoundIn.number, shown: true);
    if (text.title.any(holds)) return at(IssueFoundIn.title, shown: true);
    if (holds(text.author)) return at(IssueFoundIn.author, shown: true);
    if (last != null && holds(foldedText(last.author))) {
      return at(
        IssueFoundIn.answered,
        comment: last.commentId,
        login: last.author,
        shown: true,
      );
    }
    if (row.pulls.lastOrNull case final newest? when newest == word.number) {
      return at(IssueFoundIn.pull, pull: newest, shown: true);
    }
    if (agents.firstOrNull case final newest? when names(newest)) {
      return at(IssueFoundIn.chat, chatId: newest.chatId, shown: true);
    }
    if (text.labels.any(holds)) return at(IssueFoundIn.label);
    for (final MapEntry(key: login, value: comment) in text.answered.entries) {
      if (holds(login)) {
        return at(
          IssueFoundIn.answered,
          comment: comment.commentId,
          login: comment.author,
        );
      }
    }
    for (final login in issue.row.assignees) {
      if (holds(foldedText(login))) {
        return at(IssueFoundIn.assignee, login: login);
      }
    }
    for (final pull in row.pulls) {
      if (pull == word.number) return at(IssueFoundIn.pull, pull: pull);
    }
    for (final agent in agents.skip(1)) {
      if (names(agent)) return at(IssueFoundIn.chat, chatId: agent.chatId);
    }
    if (holds(text.body)) return at(IssueFoundIn.post);
    for (final (id, body) in text.comments) {
      if (holds(body)) {
        return at(
          IssueFoundIn.comment,
          comment: id,
          login: issue.comments[id]!.author,
        );
      }
    }
    return null;
  }

  /// The one text of [issue] that holds all of [words], as of a sentence you
  /// remember: its post, or a comment, oldest first. Null for none.
  static _IssuePlace? _saidTogether(_CopiedIssue issue, List<_FindWord> words) {
    bool holds(String folded) =>
        words.every((word) => folded.contains(word.words));
    final number = issue.row.number;
    if (holds(issue.text.body)) {
      return (
        at: IssueFound(number: number, where: IssueFoundIn.post),
        shown: false,
      );
    }
    for (final (id, body) in issue.text.comments) {
      if (!holds(body)) continue;
      return (
        at: IssueFound(
          number: number,
          where: IssueFoundIn.comment,
          comment: id,
          login: issue.comments[id]!.author,
        ),
        shown: false,
      );
    }
    return null;
  }

  // ---- Start's links.

  /// Takes every project's links, [rows], as the decisions start: each
  /// chat's row is told the issues started in it once its project's
  /// repository is found ([_readsNow]).
  void _take(List<IssueChat> rows) {
    _links.clear();
    for (final row in rows) {
      (_links[row.projectId] ??= {})[(row.repository, row.number)] = row;
    }
    for (final projectId in _links.keys) {
      unawaited(_find(projectId));
    }
  }

  /// Finds the repository of project [projectId], which has links, as the
  /// decisions start. One with none now shows none of them.
  Future<void> _find(int projectId) async {
    try {
      await _repositoryOf(projectId);
    } on Object catch (error) {
      _decisions._log(
        'project $projectId\'s issues in its chats: not shown: $error',
      );
    }
  }

  /// Project [projectId] reads the repository it names [name] now. When it's
  /// another than it was, each chat an issue of the project was started in
  /// is told, as its row names those of this one alone ([issuesOf]), and
  /// its watches are given this one's rows ([_readAgain]).
  void _readsNow(int projectId, String name) {
    _names[projectId] = name;
    final repository = name.toLowerCase();
    if (_repositories[projectId] == repository) return;
    _repositories[projectId] = repository;
    final links = _links[projectId]?.values ?? const <IssueChat>[];
    for (final chatId in {for (final link in links) link.chatId}) {
      _decisions.chatIssuesMoved?.call(chatId);
    }
    if (_shown.containsKey(projectId)) unawaited(_readAgain(projectId));
  }

  /// Project [projectId]'s links, once the decisions are read.
  Future<Map<(String, int), IssueChat>> _linksOf(int projectId) async {
    await _decisions._read.future;
    return _links[projectId] ??= {};
  }

  /// The chat project [projectId]'s issue [number] of [repository], in
  /// lower case, was started in, archived or not; null for none.
  int? chatOf(int projectId, String repository, int number) =>
      _live(_links[projectId]?[(repository, number)])?.chatId;

  /// [link] while its chat stands: null for none, or one whose chat was
  /// deleted, which ends it.
  IssueChat? _live(IssueChat? link) {
    if (link == null) return null;
    final chat = _decisions.agents?.chat(link.chatId);
    return chat == null || chat.deletedAt != null ? null : link;
  }

  /// [link] while its chat is on its issue: it stands, neither archived nor
  /// deleted ([ReviewService._stands]; S1020). Its issue's row and Start both go
  /// by it.
  IssueChat? _onIt(IssueChat? link) =>
      link != null && _reviews._stands(link.chatId) ? link : null;

  /// The chat project [projectId]'s issue [number] of [repository], in lower case,
  /// was started in and is on ([_onIt]), as its glance tells it; null for none.
  int? onItFrom(int projectId, String repository, int number) =>
      _onIt(_links[projectId]?[(repository, number)])?.chatId;

  /// Links project [projectId]'s issue [key], its repository, in lower
  /// case, and its number, to chat [chatId], in place of a link that
  /// stands, by its [title] now, [started] when Start made the chat, with the
  /// [firstNote] it started with; its row and the chat's are told, and its card
  /// comes into the chat.
  Future<IssueChat> _link(
    int projectId,
    (String, int) key,
    int chatId, {
    required String title,
    required bool started,
    String? firstNote,
  }) async {
    final links = await _linksOf(projectId);
    final (repository, number) = key;
    final held = links[key];
    final row = await _decisions.withSession(
      (session) async {
        if (held != null) {
          await IssueChat.db.deleteRow(session, held);
        }
        return NumberedRows.insertRow(
          session,
          IssueChat(
            projectId: projectId,
            repository: repository,
            number: number,
            chatId: chatId,
            started: started,
            at: _decisions._now().toUtc(),
            firstNote: firstNote,
            title: title,
          ),
          numbered: (row, id) => row.copyWith(id: id),
        );
      },
    );
    links[key] = row;
    _decisions._tellLine(chatId, _cardOf(row)!);
    _linkMoved(projectId, key, [?held?.chatId, chatId]);
    return row;
  }

  /// Takes project [projectId]'s issue [key]'s link back; its row and its
  /// chat's are told, and its card leaves the chat.
  Future<void> _unlink(int projectId, (String, int) key) async {
    final links = await _linksOf(projectId);
    final held = links.remove(key);
    if (held == null) return;
    await _decisions.withSession(
      (session) => IssueChat.db.deleteRow(session, held),
    );
    if (_cardOf(held) case final card?) {
      _decisions._lineWent(held.chatId, card.id);
    }
    _linkMoved(projectId, key, [held.chatId]);
  }

  /// Project [projectId]'s issue [key]'s link moved: its row is told, where
  /// the project's watches hold its repository's, and its glance, and each
  /// of [chats]' rows is sent again.
  void _linkMoved(int projectId, (String, int) key, List<int> chats) {
    final (repository, number) = key;
    _reviews._glances._tell((
      projectId: projectId,
      repository: repository,
      number: number,
    ));
    final issue = _copies[repository]?.issues[number];
    if (issue != null && _shown[projectId]?.repository == repository) {
      _tellRow(projectId, _rowOf(projectId, issue));
    }
    for (final chatId in {...chats}) {
      _decisions.chatIssuesMoved?.call(chatId);
    }
    _reviews._ons.moved();
  }

  /// How a pull request from project [projectId]'s folder names [issue] to
  /// close it (L593): its number alone where gh opens it on the issue's
  /// own repository, else with that repository, as `owner/name#5`, since
  /// GitHub reads a bare number as one of the repository the pull request
  /// is on. gh keeps its own default (github.md, Which repository a project
  /// reads), which may be the other of your fork and its source.
  Future<String> _closesOf(int projectId, IssueCopy issue) async {
    final opensOn = await _decisions.projects!.ghDefaultOf(projectId);
    return opensOn?.toLowerCase() == issue.repository.toLowerCase()
        ? '#${issue.number}'
        : '${issue.repository}#${issue.number}';
  }

  /// The message Start sends with [issue]: [ask], with no space at either
  /// end, then its number and title, its address, that its pull request closes it, by [closes]
  /// ([_closesOf]), and its opening post as the copy holds it, then your
  /// [notes] on it that go with it (S591) and the line on them, by what its
  /// page [kept], as a review's give has them ([_ReviewGives.withNotes]). What
  /// you wrote, of [ask] and of that line, is yours alone ([askSent]).
  AskSent _messageOf(
    _CopiedIssue issue,
    String ask, {
    required String closes,
    required List<String> notes,
    required String? kept,
  }) {
    final row = issue.row;
    final (:line, :rest) = _ReviewGives.withNotes(notes, kept);
    return askSent(
      ask,
      boxes: {...issueAsks(row.number)},
      line: line,
      rest: [
        '#${row.number} · ${row.title}\n'
            'https://github.com/${row.repository}/issues/${row.number}\n'
            'Its pull request says Closes $closes.',
        if (row.body.trim().isNotEmpty) row.body.trim(),
        ...rest,
      ],
    );
  }

  // ---- What it rests on.

  /// Project [projectId]'s open issue [number], as the copy holds it.
  ///
  /// Throws [AgentException]: `invalid` for a project with no repository
  /// on GitHub; `notFound` for an issue the copy doesn't hold open.
  Future<_CopiedIssue> _issueOf(int projectId, int number) async {
    final copy = await _copyOf((await _repositoryOf(projectId)).toLowerCase());
    final issue = copy.issues[number];
    if (issue == null) {
      throw DecisionService._notFound(
        '${copy.repository} has no open issue #$number',
      );
    }
    return issue;
  }

  /// Project [projectId]'s repository on GitHub, as its remote names it,
  /// once the decisions are read; kept in lower case, its copy's name
  /// ([_readsNow]).
  ///
  /// Throws [AgentException] `invalid` for a server that reads no GitHub,
  /// or a project with no repository there.
  Future<String> _repositoryOf(int projectId) async {
    await _decisions._read.future;
    if (_decisions.github == null) {
      throw DecisionService._noGitHub(
        'the server reads no GitHub: a project\'s issues need gh',
      );
    }
    final repository = await _reviews._lanes._repositoryOf(projectId);
    _readsNow(projectId, repository);
    return repository;
  }

  /// [repository]'s copy, read from the database once, then held: never
  /// behind a read of GitHub, which keeps what it read in it as it ends.
  Future<_RepoCopy> _copyOf(String repository) async {
    if (_copies[repository] case final held?) return held;
    return _loading[repository] ??= _writes
        .run(repository, () => _load(repository))
        .whenComplete(() {
          // Never returned: it's this very read, which would wait for
          // itself.
          _loading.remove(repository);
        });
  }

  /// [repository]'s copy, as the database holds it.
  Future<_RepoCopy> _load(String repository) async {
    final (read, issues, comments) = await _decisions.withSession(
      (session) async => (
        await _readRowOf(session, repository),
        await IssueCopy.db.find(
          session,
          where: (t) => t.repository.equals(repository),
        ),
        await IssueCopyComment.db.find(
          session,
          where: (t) => t.repository.equals(repository),
        ),
      ),
    );
    final copy = _RepoCopy(
      repository,
      read ?? IssueCopyRead(repository: repository),
    );
    for (final row in issues) {
      copy.issues[row.number] = _CopiedIssue(row);
    }
    for (final row in comments) {
      copy.issues[row.number]?.comments[row.commentId] = row;
    }
    return _copies[repository] = copy;
  }

  /// Your login, as GitHub's client last read it since the server
  /// started; null while it can't, when each copy's read row, which keeps
  /// it, stands for it.
  String? _you;

  Future<String?> _youOf() async {
    try {
      return _you = await _decisions.github!.login();
    } on GitHubException catch (error) {
      _decisions._log('your login not read now: $error');
      return _you;
    }
  }

  /// Ends every watch and read.
  Future<void> close() async {
    _closed = true;
    for (final poll in _polls.values) {
      poll.cancel();
    }
    _polls.clear();
    await _feed.close();
  }

  /// The order of an issue's comments, oldest first: by when each was written,
  /// then by GitHub's id.
  static int byTime(
    ({DateTime at, int id}) a,
    ({DateTime at, int id}) b,
  ) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  }

  // ---- GitHub's shapes.

  /// The open issues of a repository, 100 a page, each with what its row,
  /// Find and its glance read, its first 100 comments among them.
  static const _openIssuesQuery = r'''
query($owner: String!, $name: String!, $after: String) {
  repository(owner: $owner, name: $name) {
    issues(states: OPEN, first: 100, after: $after,
        orderBy: {field: UPDATED_AT, direction: DESC}) {
      pageInfo { hasNextPage endCursor }
      nodes {
        number title body createdAt updatedAt authorAssociation url
        author { login avatarUrl }
        labels(first: 50) { nodes { name } }
        assignees(first: 50) { nodes { login } }
        comments(first: 100) {
          totalCount
          nodes {
            databaseId body createdAt updatedAt authorAssociation url
            author { login avatarUrl }
          }
        }
      }
    }
  }
}''';

  /// [node], an issue as GraphQL gives it, in REST's shape.
  static Map<String, Object?> _fromGraphql(Map<String, Object?> node) => {
    'number': node['number'],
    'title': node['title'],
    'body': node['body'],
    'state': 'open',
    'created_at': node['createdAt'],
    'updated_at': node['updatedAt'],
    'author_association': node['authorAssociation'],
    'html_url': node['url'],
    'user': _userFromGraphql(node['author']),
    'labels': [
      for (final label in _nodesOf(node['labels'])) {'name': label['name']},
    ],
    'assignees': [
      for (final user in _nodesOf(node['assignees'])) {'login': user['login']},
    ],
    'comments': switch (node['comments']) {
      {'totalCount': final int total} => total,
      _ => 0,
    },
  };

  /// [node], a comment as GraphQL gives it, in REST's shape.
  static Map<String, Object?> _commentFromGraphql(Map<String, Object?> node) =>
      {
        'id': node['databaseId'],
        'body': node['body'],
        'created_at': node['createdAt'],
        'updated_at': node['updatedAt'],
        'author_association': node['authorAssociation'],
        'html_url': node['url'],
        'user': _userFromGraphql(node['author']),
      };

  static Map<String, Object?>? _userFromGraphql(Object? author) =>
      switch (author) {
        {'login': final String login} => {
          'login': login,
          'avatar_url': switch (author) {
            {'avatarUrl': final String url} => url,
            _ => 'https://github.com/$login.png',
          },
        },
        _ => null,
      };

  static List<Map<String, Object?>> _nodesOf(Object? connection) =>
      switch (connection) {
        {'nodes': final List<Object?> nodes} => [
          ...nodes.whereType<Map<String, Object?>>(),
        ],
        _ => const [],
      };

  /// The issue's number in a comment's `issue_url`.
  static int? _numberIn(Object? url) => switch (url) {
    final String url => int.tryParse(url.substring(url.lastIndexOf('/') + 1)),
    _ => null,
  };

  /// [item], an issue as REST gives it, as the copy keeps it, [held]'s id
  /// kept.
  static IssueCopy _copyRowOf(
    String repository,
    Map<String, Object?> item, {
    IssueCopy? held,
  }) {
    final user = item['user'];
    final login = switch (user) {
      {'login': final String login} => login,
      _ => 'ghost',
    };
    return IssueCopy(
      id: held?.id,
      repository: repository,
      number: item['number']! as int,
      title: item['title'] as String? ?? '',
      author: login,
      avatarUrl: switch (user) {
        {'avatar_url': final String url} => url,
        _ => 'https://github.com/ghost.png',
      },
      association: item['author_association'] as String? ?? 'NONE',
      labels: [
        for (final label in item['labels'] as List? ?? const [])
          if (label case {'name': final String name}) name,
      ],
      assignees: [
        for (final user in item['assignees'] as List? ?? const [])
          if (user case {'login': final String login}) login,
      ],
      body: item['body'] as String? ?? '',
      openedAt: _timeOf(item['created_at']),
      updatedAt: _timeOf(item['updated_at']),
      comments: item['comments'] as int? ?? 0,
    );
  }

  /// [item], a comment of issue [number] as REST gives it, as the copy
  /// keeps it, [held]'s id kept.
  static IssueCopyComment _commentRowOf(
    String repository,
    int number,
    Map<String, Object?> item, {
    IssueCopyComment? held,
  }) {
    final user = item['user'];
    return IssueCopyComment(
      id: held?.id,
      repository: repository,
      number: number,
      commentId: item['id']! as int,
      author: switch (user) {
        {'login': final String login} => login,
        _ => 'ghost',
      },
      avatarUrl: switch (user) {
        {'avatar_url': final String url} => url,
        _ => 'https://github.com/ghost.png',
      },
      association: item['author_association'] as String? ?? 'NONE',
      body: item['body'] as String? ?? '',
      at: _timeOf(item['created_at']),
      updatedAt: _timeOf(item['updated_at']),
    );
  }

  /// [comment] in REST's shape, as a glance reads one.
  static Map<String, Object?> _commentAsGitHub(IssueCopyComment comment) => {
    'id': comment.commentId,
    'body': comment.body,
    'created_at': comment.at.toIso8601String(),
    'updated_at': comment.updatedAt.toIso8601String(),
    'author_association': comment.association,
    'user': {'login': comment.author, 'avatar_url': comment.avatarUrl},
  };

  static DateTime _timeOf(Object? at) => switch (at) {
    final String at => DateTime.parse(at).toUtc(),
    _ => DateTime.utc(1970),
  };

  static bool _sameIssue(IssueCopy a, IssueCopy b) =>
      a.title == b.title &&
      a.author == b.author &&
      a.avatarUrl == b.avatarUrl &&
      a.association == b.association &&
      _sameList(a.labels, b.labels) &&
      _sameList(a.assignees, b.assignees) &&
      a.body == b.body &&
      a.openedAt == b.openedAt &&
      a.updatedAt == b.updatedAt &&
      a.comments == b.comments;

  static bool _sameComment(IssueCopyComment a, IssueCopyComment b) =>
      a.author == b.author &&
      a.avatarUrl == b.avatarUrl &&
      a.association == b.association &&
      a.body == b.body &&
      a.at == b.at &&
      a.updatedAt == b.updatedAt;

  static bool _sameList(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);
}

/// A watched project's issues' rows as each of its watches holds them (S579),
/// of [repository], in lower case: each in JSON, by which one that moved is
/// told from one that didn't ([holds]), and which of them each PR closes
/// ([closedBy]; S1020).
final class _ShownIssues {
  _ShownIssues(this.repository, List<IssueRow> rows) {
    rows.forEach(take);
  }

  final String repository;
  final _rows = <int, ({String json, List<int> pulls})>{};
  final _closedBy = <int, Set<int>>{};

  /// Whether the watches hold [row] as it is.
  bool holds(IssueRow row) => _rows[row.number]?.json == jsonEncode(row);

  /// The numbers of the issues PR [pull] closes, as they hold them.
  Set<int> closedBy(int pull) => _closedBy[pull] ?? const {};

  /// They were told [row].
  void take(IssueRow row) {
    drop(row.number);
    _rows[row.number] = (json: jsonEncode(row), pulls: row.pulls);
    for (final pull in row.pulls) {
      (_closedBy[pull] ??= {}).add(row.number);
    }
  }

  /// They were told that issue [number] left.
  void drop(int number) {
    for (final pull in _rows.remove(number)?.pulls ?? const <int>[]) {
      _closedBy[pull]?.remove(number);
    }
  }
}

/// What Find reads of an issue (S579, S1020), each folded ([foldedText]): its
/// title as it's drawn and as it was typed ([titleTextsOf]), its author's login,
/// its labels, its post, who [answered], each with the last of their comments,
/// and its comments by GitHub's id, oldest first.
typedef _IssueText = ({
  List<String> title,
  String author,
  List<String> labels,
  String body,
  Map<String, IssueCopyComment> answered,
  List<(int, String)> comments,
});

/// One of the words you typed, as Find looks for it in an issue (S1020): what
/// finds it in a text folded already, and the [number] it is, with `#` or not;
/// null for none.
typedef _FindWord = ({Pattern words, int? number});

/// Where an issue holds a word ([_IssueLists._placeOf]), and whether its row
/// shows that already.
typedef _IssuePlace = ({IssueFound at, bool shown});

/// An issue Find matched ([_IssueLists._matches]), with the newest chat on it
/// where one of the words is in its name, and in nothing its row shows before.
typedef _IssueMatch = ({IssueRow row, IssueFound at, bool shown, int? named});

/// What a read of a repository's issues gave (S579): [open] issues, as
/// REST gives one, by number, every open one for a [whole] read; the
/// [closed] ones' numbers; comments by issue, as REST gives one; and
/// [wholeComments], each issue's comments read whole, in place of those
/// held.
final class _ReadOut {
  _ReadOut({
    required this.whole,
    required this.open,
    this.closed = const {},
    required this.comments,
    this.wholeComments = const {},
  });

  final bool whole;
  final Map<int, Map<String, Object?>> open;
  final Set<int> closed;
  final Map<int, List<Map<String, Object?>>> comments;
  final Map<int, List<Map<String, Object?>>> wholeComments;
}

/// A repository's copy, as the server holds it (S579): its read row, its
/// open issues by number, and whether GitHub was reached the last time;
/// null before a read since the server started.
final class _RepoCopy {
  _RepoCopy(this.repository, this.read);

  final String repository;
  IssueCopyRead read;
  final issues = <int, _CopiedIssue>{};
  bool? reached;

  /// Where its last read that came was asked for among the reads of issues
  /// ([_IssueGlances.asks]; S986); 0 for one from before the server started.
  int asked = 0;

  /// Its read behind an issue of it that's open, while it's under way (S986;
  /// [_IssueLists.readBehind]), and when the last one came back.
  Future<void>? behindNow;
  DateTime? behind;

  /// Your comments posted since its read of GitHub under way began, by GitHub's
  /// ids ([_IssueLists.posted]); null while none is.
  Map<int, IssueCopyComment>? posted;

  /// Its looks, as the wire gives them.
  IssueLooks get looks => IssueLooks(
    yours: read.yours,
    collaborators: read.collaborators,
    community: read.community,
  );

  DateTime? lookOf(IssueTab tab) => switch (tab) {
    IssueTab.yours => read.yours,
    IssueTab.collaborators => read.collaborators,
    IssueTab.community => read.community,
    IssueTab.unknown => null,
  };

  IssueCopyRead withLook(IssueTab tab, DateTime at) =>
      _withLookIn(read, tab, at);

  static IssueCopyRead _withLookIn(
    IssueCopyRead read,
    IssueTab tab,
    DateTime at,
  ) => switch (tab) {
    IssueTab.yours => read.copyWith(yours: at),
    IssueTab.collaborators => read.copyWith(collaborators: at),
    IssueTab.community => read.copyWith(community: at),
    IssueTab.unknown => read,
  };
}

/// An issue of a copy (S579): its row and its comments by GitHub's id,
/// with what Find reads of them, folded, worked out once a move.
final class _CopiedIssue {
  _CopiedIssue(this.row);

  IssueCopy row;
  final comments = <int, IssueCopyComment>{};

  List<IssueCopyComment>? _inOrder;
  _IssueText? _text;

  /// Its comments, oldest first.
  List<IssueCopyComment> get inOrder => _inOrder ??= [...comments.values]
    ..sort(
      (a, b) => _IssueLists.byTime(
        (at: a.at, id: a.commentId),
        (at: b.at, id: b.commentId),
      ),
    );

  /// What Find reads of it.
  _IssueText get text => _text ??= (
    title: [for (final words in titleTextsOf(row.title)) foldedText(words)],
    author: foldedText(row.author),
    labels: [for (final label in row.labels) foldedText(label)],
    body: foldedText(row.body),
    answered: {
      for (final comment in inOrder) foldedText(comment.author): comment,
    },
    comments: [
      for (final comment in inOrder)
        (comment.commentId, foldedText(comment.body)),
    ],
  );

  /// It or its comments moved: what's worked out of them goes.
  void moved() {
    _inOrder = null;
    _text = null;
  }

  /// The latest that somebody other than [you] wrote in it: its opening,
  /// by them, or their last comment; null while every word is yours.
  DateTime? othersAt(String? you) {
    final me = you?.toLowerCase();
    DateTime? at = row.author.toLowerCase() == me ? null : row.openedAt;
    for (final comment in comments.values) {
      if (comment.author.toLowerCase() == me) continue;
      if (at == null || comment.at.isAfter(at)) at = comment.at;
    }
    return at;
  }

  /// It in REST's shape, as a glance reads an issue of [repository].
  Map<String, Object?> asGitHub(String repository) => {
    'number': row.number,
    'title': row.title,
    'state': 'open',
    'body': row.body,
    'comments': row.comments,
    'created_at': row.openedAt.toIso8601String(),
    'updated_at': row.updatedAt.toIso8601String(),
    'author_association': row.association,
    'user': {'login': row.author, 'avatar_url': row.avatarUrl},
    'labels': [
      for (final label in row.labels) {'name': label},
    ],
    'html_url': 'https://github.com/$repository/issues/${row.number}',
  };
}
