part of 'decision_service.dart';

/// What Delete took of an issue ([_IssueGlances.take]): your reply, and what
/// its box held, as they stood; null each for one it didn't take.
typedef _ReplyTaken = ({IssueReplyDraft? reply, ChatDraft? box});

/// The issues a project's pull requests close, at a glance (S569;
/// github-prs/p4 A; github.md, *Pull requests, Collaborators*): each one's
/// head, its opening post and its comments as a thread, and your reply,
/// kept as its one draft until Post sends it, as every write to GitHub
/// waits for Post (AGENTS.md, *GitHub*).
///
/// A glance is read from GitHub as its first watch opens, then again as
/// the lanes read its issue and find it moved, its comments or its last
/// update (github.md, *Reads and refresh*: "An issue's comments are
/// re-read when its `comments` count or `updated_at` moves"), so it's
/// fresh when the lane is. What it last read well stands until it reads
/// well again. Post's sheet reads it again as it opens.
///
/// Your reply is kept in the database, by project, repository and issue
/// (`issue_reply_draft`), so it outlives the server, and nothing of it
/// reaches GitHub before Post: Post sends it as your comment on the issue
/// (github.md, *What Post sends*), once.
///
/// Everything held of an issue is held with its repository ([_IssueKey]):
/// a project can read another one from now on (S673), whose issue of the
/// same number is another issue. As it does, each watch of the one it left
/// ends ([repositoryMoved]), and an app opens it again on the one it reads.
final class _IssueGlances {
  _IssueGlances(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// Each glance's issue as last read from GitHub.
  final _read = <_IssueKey, _IssueRead>{};

  /// Your reply to each issue as the database keeps it, once read: null for
  /// none.
  final _replies = <_IssueKey, IssueReplyDraft?>{};

  /// What you posted on each issue read now, in any project, since that read
  /// began, for it to take in, as GitHub may have answered it before
  /// ([_said]; S985).
  final _postedMeanwhile = <_IssueKey, List<Map<String, Object?>>>{};

  /// How many streams watch each glance.
  final _watchers = <_IssueKey, int>{};

  /// Each issue's reads, replies and Posts, one after another.
  final _turns = KeyedSerial<_IssueKey>('issue glances');

  /// Each Post whose answer GitHub lost, by its issue: the issue's comments
  /// before it, its words, and when the draft it sent was written, which
  /// tells it from one written since. GitHub may have taken it, whatever a
  /// read right after shows, so each later sheet and Post looks for it
  /// first, until one finds it or a Post sends again, as the review's Post
  /// keeps its own (S258's rulings; [_settle]).
  final _unanswered =
      UnansweredWrites<
        _IssueKey,
        ({Set<int> before, String words, DateTime writtenAt}),
        int
      >();

  /// What each project's glances' watches are told: an issue's glance, or
  /// none as the project reads that repository from now on
  /// ([repositoryMoved]).
  final _feed = ProjectFeed<({String repository, IssueGlance? glance})>();

  /// Project [projectId]'s issue [number] at a glance, as `issues.watch`
  /// streams it: as GitHub has it, read as the first watch opens, your
  /// reply with it, then again each time it or your reply moves.
  ///
  /// It ends as the project reads another repository on GitHub
  /// ([repositoryMoved]); opened again, it's that one's issue [number]. One
  /// given its [repository] stays on it, whichever the project reads (S709).
  ///
  /// Refused on the stream, which ends: a project with no repository on
  /// GitHub, a server that reads no GitHub, and a first read GitHub
  /// refused, in its words.
  Stream<IssueGlance> watch(
    int projectId,
    int number, {
    String? repository,
  }) {
    late _IssueKey key;
    var watching = false;
    // Left before its snapshot, while [before] still ran: it never watches.
    var gone = false;
    return _feed
        .watch(
          projectId,
          before: () async {
            var reads = await _repositoryOf(projectId, named: repository);
            while (true) {
              key = _keyOf(projectId, reads, number);
              await _turns.run(key, () async {
                await _replyOf(key);
                // Read as its first watch opens, its comments only when
                // they moved since; a later one takes what's held, which
                // the lanes keep fresh. GitHub's refusal of a first read
                // goes on the stream in its words.
                if ((_watchers[key] ?? 0) == 0 || _read[key] == null) {
                  await _gitHub(
                    'read #$number',
                    () => _readNow(key, reads),
                  );
                }
              });
              if (repository != null) break;
              // The project moved as it read: the one it reads now.
              final now = await _repositoryOf(projectId);
              if (_keyOf(projectId, now, number) == key) break;
              reads = now;
            }
            if (gone) return;
            watching = true;
            _watchers[key] = (_watchers[key] ?? 0) + 1;
          },
          snapshot: () => (repository: key.repository, glance: _glanceOf(key)),
          left: () async {
            gone = true;
            if (!watching) return;
            if ((_watchers[key] = _watchers[key]! - 1) == 0) {
              _watchers.remove(key);
            }
          },
        )
        .takeWhile(
          (told) =>
              told.glance != null ||
              told.repository == key.repository ||
              repository != null,
        )
        .where(
          (told) =>
              told.repository == key.repository &&
              told.glance?.number == number,
        )
        .map((told) => told.glance!);
  }

  /// Project [projectId] reads [repository] now (S673): each watch of an
  /// issue of the one it left ends ([watch]). Your replies there stay with
  /// their issues, for when it reads that one again.
  void repositoryMoved(int projectId, String repository) => _feed.tell(
    projectId,
    (repository: repository.toLowerCase(), glance: null),
  );

  /// Keeps [words] as your reply to project [projectId]'s issue [number],
  /// its one draft, in place of one that stands, as your edit of that, or with
  /// [joins] under it, as another comment of yours (A620; [joinedWords]), and
  /// tells each watch of it. Nothing reaches GitHub. The words that stand
  /// already leave it as it is: the same draft, written when it was, so one
  /// whose Post's answer was lost is still the one GitHub took ([_settle]). An
  /// edit of one an agent drafted, or a comment under it, makes it yours
  /// (S591).
  ///
  /// With its [repository], it's that one's issue, whichever the project
  /// reads now (S709), as every call of an issue here.
  ///
  /// Throws [AgentException] `invalid` for blank words, or a project with
  /// no repository on GitHub.
  Future<void> reply(
    int projectId,
    int number,
    String words, {
    String? repository,
    bool joins = false,
  }) async {
    final kept = words.trim();
    if (kept.isEmpty) {
      throw DecisionService._invalid('a reply needs its words');
    }
    await _keepReply(
      await keyOf(projectId, number, repository: repository),
      kept,
      by: null,
      joins: (_) => joins,
    );
  }

  /// The words on the Reply side of project [projectId]'s issue [number]'s
  /// box become your reply to it, written when they were, under one that
  /// stands (A620), or in its place where they're your edit of it, and leave
  /// the box, as its own Post reply does (S709). With none there and a reply
  /// that waits, that one stays, as after the same call before.
  ///
  /// Throws [AgentException] `invalid` with neither, for a box that holds a
  /// picture too, which GitHub takes none of (S516), or as [reply] does.
  Future<void> replyFromBox(
    int projectId,
    int number, {
    String? repository,
  }) async {
    final key = await keyOf(projectId, number, repository: repository);
    final typed = await _reviews._issueBoxes.replyTyped(key);
    if (typed == null) {
      if (await replyWaiting(key) == null) throw _noReply();
      return;
    }
    if (typed.pictures) {
      throw DecisionService._invalid(wordsAloneOnGitHub);
    }
    await _keepReply(
      key,
      typed.words,
      by: null,
      at: typed.at,
      joins: (held) =>
          !(typed.edits?.isAtSameMomentAs(held.writtenAt) ?? false),
      box: typed.draft,
    );
    await _reviews._issueBoxes.posted(key, typed.words);
  }

  /// Keeps [words], which chat [by]'s agent drafted (S591), as your reply
  /// to issue [key], in place of one an agent drafted: there's never a second.
  /// Nothing reaches GitHub. Returns when it was written.
  ///
  /// Nothing you wrote gives way to it (A620): neither what you have in the
  /// issue's box, nor a reply of yours that waits, but where you asked for that
  /// one to be written again, which reads as it did then, [again].
  ///
  /// Throws [AgentException] `invalid` while yours stands.
  Future<DateTime> drafted(
    _IssueKey key,
    String words, {
    required int by,
    String? again,
  }) async {
    if (await _reviews._issueBoxes.holds(key)) {
      throw _yours('the owner is writing on #${key.number}');
    }
    return _keepReply(
      key,
      words,
      by: by,
      over: (held) {
        if (held.byChatId == null && held.words != again) {
          throw _yours(
            'the owner\'s own reply to #${key.number} waits for Post',
          );
        }
      },
    );
  }

  /// What refuses an agent's draft while the owner's own words stand, [what]
  /// says where.
  static AgentException _yours(String what) => DecisionService._invalid(
    '$what, and no draft replaces that: say yours in your chat',
  );

  /// The words of your reply to issue [key] that waits for Post, yours or
  /// an agent's draft; null for none.
  Future<String?> replyWaiting(_IssueKey key) =>
      _turns.run(key, () async => (await _replyOf(key))?.words);

  /// Issue [key] as last read, read from GitHub now when it never was.
  ///
  /// Throws [AgentException]: `notFound` for no such issue; `failed` for one
  /// GitHub can't read now.
  Future<_IssueRead> held(_IssueKey key) async {
    if (_read[key] case final read?) return read;
    return _turns.run(key, () async {
      if (_read[key] case final read?) return read;
      try {
        await _readNow(key, key.repository);
      } on GitHubException catch (error) {
        if (error.status == HttpStatus.notFound) {
          throw DecisionService._notFound(
            '${key.repository} has no issue #${key.number}',
          );
        }
        throw refusal(
          AgentErrorKind.failed,
          'GitHub can\'t read #${key.number} now: ${error.message}',
          says: error.says,
          at: error.until,
        );
      }
      return _read[key]!;
    });
  }

  /// Keeps [said], as GitHub gets it ([DecisionService._gitHubWordsOf];
  /// L645), as the one reply to issue [key], drafted by chat [by]'s
  /// agent, or yours with none, as [reply] says, written now, or [at]: in
  /// place of the one [held], which [over] is asked first, or under it where it
  /// [joins] that. One from the issue's box keeps the number of the draft it
  /// took there, [box], joined or not ([_IssueBoxes._went]). An agent's that
  /// yours takes the place of stays beside it, for its agent to read what you
  /// changed (S979; [_NoteReads]). Returns when it was written.
  Future<DateTime> _keepReply(
    _IssueKey key,
    String said, {
    required int? by,
    DateTime? at,
    void Function(IssueReplyDraft held)? over,
    bool Function(IssueReplyDraft held)? joins,
    int? box,
  }) => _turns.run(key, () async {
    final held = await _replyOf(key);
    if (held != null) over?.call(held);
    final alone = await _decisions._gitHubWordsOf(key.projectId)(said);
    final kept = held != null && (joins?.call(held) ?? false)
        ? joinedWords(held.words, alone)
        : alone;
    final same =
        held != null &&
        held.words == kept &&
        (by == null || held.byChatId == by);
    if (same && (box == null || held.draftVersion == box)) {
      return held.writtenAt;
    }
    // The same words from the box: their draft's number alone is new.
    final written = same ? held.writtenAt : at ?? _decisions._now().toUtc();
    _replies[key] = await _decisions.withSession(
      (session) => held == null
          ? IssueReplyDraft.db.insertRow(
              session,
              IssueReplyDraft(
                projectId: key.projectId,
                repository: key.repository,
                number: key.number,
                words: kept,
                writtenAt: written,
                byChatId: by,
                draftVersion: box,
              ),
            )
          : IssueReplyDraft.db.updateRow(
              session,
              (same || by == null && held.byChatId == null
                      ? held
                      : held.copyWith(
                          agentWords: by == null ? held.words : null,
                          agentWroteAt: by == null ? held.writtenAt : null,
                          agentChatId: by == null ? held.byChatId : null,
                        ))
                  .copyWith(
                    words: kept,
                    writtenAt: written,
                    byChatId: same ? held.byChatId : by,
                    draftVersion: box,
                  ),
            ),
    );
    _tell(key);
    await _reviews._issueBoxes.waits(key);
    return written;
  });

  /// Discards your reply to project [projectId]'s issue [number], and
  /// tells each watch: it never reaches GitHub. One with none does
  /// nothing.
  ///
  /// Throws [AgentException] `invalid` for a project with no repository on
  /// GitHub.
  Future<void> discard(
    int projectId,
    int number, {
    String? repository,
  }) async {
    await take(
      await keyOf(projectId, number, repository: repository),
      box: false,
    );
  }

  /// Post's sheet for your reply to project [projectId]'s issue [number],
  /// read again as it opens (github.md, *Post shows what leaves*): as your
  /// gh login, to the project's repository, whom GitHub notifies, the
  /// issue's author and each who commented, and your reply's words.
  ///
  /// Throws [AgentException] `invalid` with no reply waiting, as when
  /// GitHub had taken the last one, whose answer was lost, and `failed`
  /// when GitHub can't be read or tell your login now.
  Future<IssuePostSheet> sheet(
    int projectId,
    int number, {
    String? repository,
  }) async {
    final to = await _repositoryOf(projectId, named: repository);
    final key = _keyOf(projectId, to, number);
    return _turns.run(key, () async {
      if (await _replyOf(key) == null) throw _noReply();
      final github = _decisions.github!;
      await _gitHub(
        'read #$number',
        () => _readNow(key, to, forPost: true),
      );
      await _settle(key);
      final draft = _replies[key] ?? (throw _noReply());
      final login = await _gitHub('tell your login', github.login);
      final read = _read[key]!;
      return IssuePostSheet(
        login: login,
        repository: to,
        notifies: notifiedOf(login, [
          _loginOf(read.issue),
          for (final comment in read.comments) _loginOf(comment),
        ]),
        words: draft.words,
      );
    });
  }

  /// Post, on your click on its sheet: your reply to project [projectId]'s
  /// issue [number] goes to GitHub as your comment on it, once, while it
  /// reads [words], the sheet's; then no draft stands, and each watch reads
  /// it among the issue's comments.
  ///
  /// Throws [AgentException]: `invalid` with no reply waiting, or one that
  /// no longer reads [words]; `failed` when GitHub refused it, which
  /// leaves it your draft, or lost its answer, as it may have taken it,
  /// which the next sheet or Post looks for first ([_settle]).
  Future<void> post(
    int projectId,
    int number, {
    required String words,
    String? repository,
  }) async {
    final to = await _repositoryOf(projectId, named: repository);
    final key = _keyOf(projectId, to, number);
    await _turns.run(key, () async {
      if (await _replyOf(key) == null) throw _noReply();
      final github = _decisions.github!;
      await _gitHub(
        'read #$number',
        () => _readNow(key, to, forPost: true),
      );
      // One GitHub took already, its answer lost: it went, once.
      if (await _settle(key)) return;
      final draft = _replies[key] ?? (throw _noReply());
      if (draft.words != words) {
        throw DecisionService._invalid(
          'your reply changed since its sheet read it: open Post again',
        );
      }
      final before = {
        for (final comment in _read[key]!.comments)
          if (comment['id'] case final int id) id,
      };
      // This one takes the place of any still waiting.
      _unanswered.resent(key, (_) => true);
      final Object? answer;
      try {
        answer = await github.post(
          '/repos/$to/issues/$number/comments',
          {'body': draft.words},
          words: _decisions._gitHubWordsOf(projectId),
        );
      } on GitHubException catch (error) {
        if (error.failure == GitHubFailure.unreachable) {
          _unanswered.lost(key, (
            before: before,
            words: draft.words,
            writtenAt: draft.writtenAt,
          ));
          _decisions._log(
            '$to#$number: GitHub didn\'t answer whether it took your '
            'reply: ${error.message}',
          );
          throw AgentException(
            kind: AgentErrorKind.failed,
            message:
                'GitHub didn\'t answer, so it may have taken your reply. Your '
                'next Post looks for it first',
          );
        }
        throw refusal(
          AgentErrorKind.failed,
          'GitHub didn\'t take your reply: ${error.message}. It stays '
          'your draft',
          says: '${error.says} Your reply stays a draft.',
          at: error.until,
        );
      }
      await _dropReply(key);
      await _replied(key, answer, draft.words);
      await _reviews._issueBoxes.posted(key, draft.words);
      if (answer case final Map<String, Object?> comment) {
        _read[key] = _read[key]!.withComment(comment);
      }
      _tell(key);
    });
  }

  /// The lanes read [repository]'s issue [number] as [issue] (github.md,
  /// *Reads and refresh*): each glance of it watched now whose comments or
  /// last update moved since it read them is read again, and its watches
  /// told.
  void issueRead(String repository, int number, Map<String, Object?> issue) {
    _reviews._issueBoxes.issuesRead(repository, read: {number: issue});
    for (final MapEntry(key: key, value: read) in [..._read.entries]) {
      if (key.number != number ||
          key.repository != repository.toLowerCase() ||
          (_watchers[key] ?? 0) == 0 ||
          (read.issue['comments'] == issue['comments'] &&
              read.issue['updated_at'] == issue['updated_at'])) {
        continue;
      }
      unawaited(
        _turns
            .run(
              key,
              () => _readNow(key, read.repository, issue: issue),
            )
            .catchError((Object error) {
              _decisions._log(
                '$repository#$number: its glance not read now, as last '
                'read: $error',
              );
            }),
      );
    }
  }

  /// Reads issue [key], [repository] as its remote writes it, or takes
  /// [issue], the lanes' read of it, and its comments when they moved
  /// since the last read, by its `comments` count or `updated_at`
  /// (github.md, *Reads and refresh*), or [forPost], for Post's sheet and
  /// Post, which read them as they stand; then tells each watch of its
  /// glance. One GitHub fails to give stands as last read, and the
  /// failure is logged; with none held, or [forPost], it's thrown.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<void> _readNow(
    _IssueKey key,
    String repository, {
    bool forPost = false,
    Map<String, Object?>? issue,
  }) async {
    final posted = _postedMeanwhile[key] = [];
    try {
      await _readWith(
        posted,
        key,
        repository,
        forPost: forPost,
        issue: issue,
      );
    } finally {
      _postedMeanwhile.remove(key);
    }
  }

  /// [_readNow], what it read taken with [posted], yours since it began.
  Future<void> _readWith(
    List<Map<String, Object?>> posted,
    _IssueKey key,
    String repository, {
    required bool forPost,
    required Map<String, Object?>? issue,
  }) async {
    final number = key.number;
    final github = _decisions.github!;
    final path = '/repos/$repository/issues/$number';
    final held = _read[key];
    // The project's copy of its issues holds it as fresh as the lanes'
    // read, or fresher (S579): taken from there, as its reads keep it.
    final copied = forPost
        ? null
        : _reviews._issueLists.copiedOf(repository, number);
    final fromCopy =
        copied != null &&
        (issue == null ||
            !_updatedOf(copied.issue).isBefore(_updatedOf(issue)));
    final Map<String, Object?> now;
    final DateTime at;
    final List<Object?> comments;
    try {
      if (fromCopy) {
        now = copied.issue;
        at = _decisions._now().toUtc();
        comments = copied.comments;
      } else {
        now = issue ?? (await github.read(path)).json! as Map<String, Object?>;
        at = _decisions._now().toUtc();
        comments =
            forPost ||
                held == null ||
                held.issue['comments'] != now['comments'] ||
                held.issue['updated_at'] != now['updated_at']
            ? (await github.readPages('$path/comments?per_page=100')).items
            : held.comments;
      }
    } on GitHubException catch (error) {
      if (forPost || held == null) rethrow;
      _decisions._log(
        '$repository#$number: not read now, as last read: $error',
      );
      return;
    }
    String login;
    try {
      login = await github.login();
    } on GitHubException catch (error) {
      _decisions._log('your login not read now: $error');
      login = _read[key]?.login ?? '';
    }
    // What's yours in it, which its glance tells with it (S591).
    await _replyOf(key);
    await _reviews._issueBoxes.of(key);
    await _reviews._issueBoxes.known(key, now, waits: _replies[key] != null);
    final read = _read[key] = posted.fold(
      _IssueRead(
        at: at,
        repository: repository,
        issue: now,
        comments: [...comments.whereType<Map<String, Object?>>()],
        login: login,
      ),
      (read, comment) => read.withComment(comment),
    );
    _tell(key);
    _reviews._issuePages.issueRead(key, read);
  }

  /// The copy of [repository]'s issues moved issue [number] (S579): each
  /// glance of it watched now takes it from there again, and its watches
  /// are told. One nobody watches takes it at once, as an agent reads that
  /// next ([held]; S985), but where the issue left the copy.
  void copyMoved(String repository, int number) {
    final copied = _reviews._issueLists.copiedOf(repository, number);
    for (final MapEntry(key: key, value: read) in [..._read.entries]) {
      if (key.number != number || key.repository != repository.toLowerCase()) {
        continue;
      }
      if ((_watchers[key] ?? 0) == 0) {
        // Post's own read may be from after the copy's.
        if (copied != null &&
            !_updatedOf(copied.issue).isBefore(_updatedOf(read.issue))) {
          _read[key] = _IssueRead(
            at: _decisions._now().toUtc(),
            repository: read.repository,
            issue: copied.issue,
            comments: copied.comments,
            login: read.login,
          );
        }
        continue;
      }
      unawaited(
        _turns.run(key, () => _readNow(key, read.repository)).catchError((
          Object error,
        ) {
          _decisions._log(
            '$repository#$number: its glance not read now, as last '
            'read: $error',
          );
        }),
      );
    }
  }

  /// When [issue], as REST gives one, was last updated.
  static DateTime _updatedOf(Map<String, Object?> issue) =>
      DateTime.tryParse(issue['updated_at'] as String? ?? '')?.toUtc() ??
      DateTime.utc(1970);

  /// Looks among issue [key]'s comments, as last read, for each Post whose
  /// answer was lost ([_unanswered]): one of yours with its words that
  /// wasn't there before it means GitHub took it. The draft it sent goes
  /// then, and true; one written since stays your reply, as GitHub took
  /// the one before it. False for none found, which waits on, as a read
  /// GitHub hasn't caught up on shows none.
  Future<bool> _settle(_IssueKey key) async {
    final read = _read[key];
    if (read == null) return false;
    final me = read.login.toLowerCase();
    var sent = false;
    await _unanswered.settle<Map<String, Object?>>(
      key,
      find: (lost, wrote) async => read.comments
          .where(
            (comment) =>
                comment['id'] is int &&
                !lost.before.contains(comment['id']) &&
                !wrote.contains(comment['id']) &&
                _loginOf(comment)?.toLowerCase() == me &&
                comment['body'] == lost.words,
          )
          .firstOrNull,
      wroteOf: (_, comment) => comment['id']! as int,
      confirmed: (lost, comment) async {
        await _replied(key, comment, lost.words);
        final draft = _replies[key];
        if (draft == null || draft.writtenAt != lost.writtenAt) return;
        await _dropReply(key);
        await _reviews._issueBoxes.posted(key, draft.words);
        _tell(key);
        sent = true;
      },
    );
    return sent;
  }

  /// Your reply to issue [key], [words], went to GitHub as [comment], as its
  /// API gives one: that, when, and where, is kept for your agent
  /// ([_IssueBoxes.replied]; S979), and it's part of the issue wherever Ruddr
  /// has it ([_said]). It went all the same where that can't be.
  Future<void> _replied(_IssueKey key, Object? comment, String words) async {
    if (comment is Map<String, Object?>) await _said(key, comment);
    final said = comment is Map<String, Object?> ? comment : const {};
    try {
      await _reviews._issueBoxes.replied(
        key,
        at:
            DateTime.tryParse('${said['created_at']}')?.toUtc() ??
            _decisions._now().toUtc(),
        url: said['html_url'] as String?,
        comment: said['id'] as int?,
        words: words,
      );
    } on Object catch (error) {
      _decisions._log('#${key.number}: where your reply went not kept: $error');
    }
  }

  /// Your [comment] is part of issue [key] from here on (S985): of the copy
  /// of its repository's issues, which later reads take it from
  /// ([_IssueLists.posted]), of each other project's glance of it, and of the
  /// first one a read under way makes ([_postedMeanwhile]).
  Future<void> _said(_IssueKey key, Map<String, Object?> comment) async {
    try {
      await _reviews._issueLists.posted(key.repository, key.number, comment);
    } on Object catch (error) {
      _decisions._log(
        '#${key.number}: your reply not in its repository\'s copy: $error',
      );
    }
    bool isElsewhere(_IssueKey other) =>
        other != key &&
        other.number == key.number &&
        other.repository == key.repository;
    for (final MapEntry(key: other, value: posted)
        in _postedMeanwhile.entries) {
      if (isElsewhere(other)) posted.add(comment);
    }
    for (final MapEntry(key: other, value: read) in [..._read.entries]) {
      if (!isElsewhere(other)) continue;
      _read[other] = read.withComment(comment);
      _tell(other);
    }
  }

  /// Your reply to issue [key], read from the database once; null for none.
  /// Its words are as GitHub gets them, one kept before L645 too.
  ///
  /// One kept before S673 names no repository: it answered the one gh reads
  /// in the project's folder, as every project then did, and is kept with
  /// it from here on.
  Future<IssueReplyDraft?> _replyOf(_IssueKey key) async {
    if (_replies.containsKey(key)) return _replies[key];
    final kept = await _decisions.withSession(
      (session) => IssueReplyDraft.db.find(
        session,
        where: (t) =>
            t.projectId.equals(key.projectId) &
            t.number.equals(key.number) &
            (t.repository.equals(key.repository) | t.repository.equals(null)),
      ),
    );
    IssueReplyDraft? reply;
    for (var draft in kept) {
      if (draft.repository == null) {
        final read = await _decisions.projects!.ghDefaultOf(key.projectId);
        // Git can't read the folder now: the next ask reads it again.
        if (read == null) return null;
        final named = draft.copyWith(repository: read.toLowerCase());
        draft = await _decisions.withSession(
          (session) => IssueReplyDraft.db.updateRow(session, named),
        );
        _reviews._unposted.issueMoved(
          _keyOf(key.projectId, draft.repository!, key.number),
        );
      }
      if (draft.repository == key.repository) reply = await _worded(draft);
    }
    return _replies[key] = reply;
  }

  /// Takes issue [key]'s reply out of the database.
  Future<void> _dropReply(_IssueKey key) async {
    await _decisions.withSession(
      (session) => IssueReplyDraft.db.deleteWhere(
        session,
        where: (t) =>
            t.projectId.equals(key.projectId) &
            t.repository.equals(key.repository) &
            t.number.equals(key.number),
      ),
    );
    _replies[key] = null;
    _reviews._unposted.issueMoved(key);
  }

  /// The issues with a reply that waits for Post, as the database keeps
  /// them (S709).
  Future<List<_IssueKey>> repliesKept() async => [
    for (final draft in await _decisions.withSession(IssueReplyDraft.db.find))
      ?await _answered(draft),
  ];

  /// Your reply to issue [key] as the database keeps it (S709): never
  /// behind a read of GitHub, which holds the issue's turn. Null for none.
  Future<IssueReplyDraft?> replyKept(_IssueKey key) async {
    final kept = await _decisions.withSession(
      (session) => IssueReplyDraft.db.find(
        session,
        where: (t) =>
            t.projectId.equals(key.projectId) & t.number.equals(key.number),
      ),
    );
    for (final draft in kept) {
      if (await _answered(draft) == key) return _worded(draft);
    }
    return null;
  }

  /// [draft], its words as GitHub gets them
  /// ([DecisionService._gitHubWordsOf]).
  Future<IssueReplyDraft> _worded(IssueReplyDraft draft) async =>
      draft.copyWith(
        words: await _decisions._gitHubWordsOf(draft.projectId)(draft.words),
      );

  /// The issue [draft] answers: one kept before S673 is of the repository
  /// [_replyOf] names it. Null while the project has none.
  Future<_IssueKey?> _answered(IssueReplyDraft draft) async {
    final repository =
        draft.repository ??
        await _decisions.projects?.ghDefaultOf(draft.projectId);
    return repository == null
        ? null
        : _keyOf(draft.projectId, repository, draft.number);
  }

  /// Takes your reply to issue [key] away, and with [box] what's on its box's
  /// Reply side too (S709), and tells each watch. Returns both as they stood,
  /// for [putBack]; null with nothing there.
  Future<_ReplyTaken?> take(_IssueKey key, {required bool box}) =>
      _turns.run(key, () async {
        final boxes = _reviews._issueBoxes;
        final reply = await _replyOf(key);
        final typed = box && await boxes.replyTyped(key) != null
            ? boxes.draftOf(key)
            : null;
        if (reply == null && typed == null) return null;
        if (reply != null) await _dropReply(key);
        if (typed != null) await boxes.cleared(key, typed.version);
        _tell(key);
        return (reply: reply, box: typed);
      });

  /// Undo [id] of the Delete that [taken] came of ([take]): puts it back on
  /// issue [key], each as it stood, but where something newer was written
  /// since. It's taken once, whatever was deleted again since
  /// ([_IssueBoxes.undone]).
  Future<void> putBack(_IssueKey key, String id, _ReplyTaken taken) =>
      _turns.run(key, () async {
        final boxes = _reviews._issueBoxes;
        if (await boxes.isUndone(key, id)) return;
        final (:reply, :box) = taken;
        IssueReplyDraft? back;
        await boxes.undone(
          key,
          id,
          box: box,
          also: reply == null || await _replyOf(key) != null
              ? null
              : (session, tx) async =>
                    back = await IssueReplyDraft.db.insertRow(
                      session,
                      reply.copyWith(id: null),
                      transaction: tx,
                    ),
        );
        if (back != null) _replies[key] = back;
        _tell(key);
        _reviews._unposted.issueMoved(key);
      });

  /// Tells each watch of issue [key] its glance, once it was read.
  void _tell(_IssueKey key) {
    if (!_read.containsKey(key)) return;
    _feed.tell(
      key.projectId,
      (repository: key.repository, glance: _glanceOf(key)),
    );
  }

  /// Issue [key] at a glance, as last read, with your reply.
  IssueGlance _glanceOf(_IssueKey key) {
    final read = _read[key]!;
    final issue = read.issue;
    final yours = _reviews._issueBoxes.heldOf(key);
    return IssueGlance(
      number: key.number,
      title: issue['title'] as String? ?? '',
      open: issue['state'] == 'open',
      labels: [
        for (final label in issue['labels'] as List? ?? [])
          if (label case {'name': final String name}) name,
      ],
      url:
          issue['html_url'] as String? ??
          'https://github.com/${read.repository}/issues/${key.number}',
      post: _commentOf(issue),
      comments: [for (final comment in read.comments) _commentOf(comment)],
      reply: switch (_replies[key]) {
        final draft? => IssueReply(
          words: draft.words,
          at: draft.writtenAt,
          byChatId: draft.byChatId,
          by: switch (draft.byChatId) {
            final by? => _decisions.chatName?.call(by),
            null => null,
          },
          closed: _closedSince(issue, draft.writtenAt),
        ),
        null => null,
      },
      login: read.login,
      seenUpTo: yours?.seenUpTo,
      seenAt: yours?.seenAt,
      chatId: _reviews._issueLists.chatOf(
        key.projectId,
        key.repository,
        key.number,
      ),
      draft: _reviews._issueBoxes.draftOf(key),
      draftNote: yours?.draftNote ?? false,
    );
  }

  /// Whether [issue] is closed on GitHub, and closed since [at] (S591).
  static bool _closedSince(Map<String, Object?> issue, DateTime at) {
    if (issue['state'] == 'open') return false;
    final closed = DateTime.tryParse(issue['closed_at'] as String? ?? '');
    return closed == null || closed.isAfter(at);
  }

  /// [item], an issue or one of its comments as GitHub gives it, as the
  /// glance draws it.
  static IssueComment _commentOf(Map<String, Object?> item) {
    final user = item['user'];
    return IssueComment(
      id: item['id'] as int? ?? 0,
      login: _loginOf(item) ?? 'ghost',
      avatarUrl: switch (user) {
        {'avatar_url': final String url} => url,
        _ => 'https://github.com/ghost.png',
      },
      association: item['author_association'] as String? ?? 'NONE',
      at: DateTime.parse(
        item['created_at'] as String? ?? '1970-01-01T00:00:00Z',
      ).toUtc(),
      body: item['body'] as String? ?? '',
    );
  }

  /// The login of [item]'s author, as GitHub gives it; null for none, as
  /// for a deleted account.
  static String? _loginOf(Map<String, Object?> item) => switch (item['user']) {
    {'login': final String login} => login,
    _ => null,
  };

  /// Issue [number] of [repository], `owner/name` in any case, as project
  /// [projectId] reads it.
  static _IssueKey _keyOf(int projectId, String repository, int number) => (
    projectId: projectId,
    repository: repository.toLowerCase(),
    number: number,
  );

  /// Issue [number] of the repository project [projectId] reads now, or of
  /// [repository] when given.
  ///
  /// Throws [AgentException] `invalid` as [_repositoryOf] does.
  Future<_IssueKey> keyOf(
    int projectId,
    int number, {
    String? repository,
  }) async => _keyOf(
    projectId,
    await _repositoryOf(projectId, named: repository),
    number,
  );

  /// An `owner/name` on GitHub.
  static final _repositoryName = RegExp(r'^[\w.-]+/[\w.-]+$');

  /// Project [projectId]'s repository on GitHub, once the decisions are
  /// read; [named], when a call names the one its issue is in: one the
  /// project left keeps what you wrote there (S709).
  ///
  /// Throws [AgentException] `invalid` for a server that reads no GitHub,
  /// a project with no repository there, or a [named] that's none.
  Future<String> _repositoryOf(int projectId, {String? named}) async {
    await _decisions._read.future;
    if (_decisions.github == null) {
      throw DecisionService._noGitHub(
        'the server reads no GitHub: an issue needs gh',
      );
    }
    if (named == null) return _reviews._lanes._repositoryOf(projectId);
    await _decisions.projects?.project(projectId);
    if (!_repositoryName.hasMatch(named)) {
      throw DecisionService._invalid(
        '"$named" is no repository on GitHub: one is <owner>/<name>',
      );
    }
    return named;
  }

  /// What [call] gives; GitHub's failure as `failed`, in its words, as the
  /// sheet and Post say why GitHub can't [what] now.
  static Future<T> _gitHub<T>(String what, Future<T> Function() call) async {
    try {
      return await call();
    } on GitHubException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'GitHub can\'t $what now: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
  }

  static AgentException _noReply() =>
      DecisionService._invalid('no reply waits for Post');

  /// Ends every watch, once each issue's read, reply or Post under way
  /// ends, as the lanes wait for theirs.
  Future<void> close() async {
    await _turns.idle;
    await _feed.close();
  }
}

/// An issue as a project reads it: its number in a repository on GitHub,
/// `owner/name` in lower case, as GitHub compares them (S673).
typedef _IssueKey = ({int projectId, String repository, int number});

/// An issue as a glance last read it from GitHub (S569), and when: its
/// repository, the issue, its comments, oldest first, and your login then.
final class _IssueRead {
  const _IssueRead({
    required this.at,
    required this.repository,
    required this.issue,
    required this.comments,
    required this.login,
  });

  final DateTime at;
  final String repository;
  final Map<String, Object?> issue;
  final List<Map<String, Object?>> comments;
  final String login;

  /// It with [comment], yours just posted, as GitHub answered it, among its
  /// comments, oldest first ([_IssueLists.byTime]), until the next read gives
  /// them; as it is where it was read since.
  _IssueRead withComment(Map<String, Object?> comment) {
    if (comments.any((each) => each['id'] == comment['id'])) return this;
    return _IssueRead(
      at: at,
      repository: repository,
      issue: issue,
      comments: [...comments, comment]
        ..sort((a, b) {
          final (said, other) = (
            _IssueGlances._commentOf(a),
            _IssueGlances._commentOf(b),
          );
          return _IssueLists.byTime(
            (at: said.at, id: said.id),
            (at: other.at, id: other.id),
          );
        }),
      login: login,
    );
  }
}
