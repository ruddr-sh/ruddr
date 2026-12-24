part of 'decision_service.dart';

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
/// Your reply is kept in the database, by project and issue alone
/// (`issue_reply_draft`), so it outlives the server, and nothing of it
/// reaches GitHub before Post: Post sends it as your comment on the issue
/// (github.md, *What Post sends*), once.
final class _IssueGlances {
  _IssueGlances(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// Each glance's issue as last read from GitHub, by its project and its
  /// number.
  final _read = <(int, int), _IssueRead>{};

  /// Your reply to each issue as the database keeps it, by its project
  /// and its number, once read: null for none.
  final _replies = <(int, int), IssueReplyDraft?>{};

  /// How many streams watch each glance.
  final _watchers = <(int, int), int>{};

  /// Each issue's reads, replies and Posts, one after another.
  final _turns = KeyedSerial<(int, int)>('issue glances');

  /// Each Post whose answer GitHub lost, by its project and its number:
  /// the issue's comments before it, its words, and when the draft it sent
  /// was written, which tells it from one written since. GitHub may have
  /// taken it, whatever a read right after shows, so each later sheet and
  /// Post looks for it first, until one finds it or a Post sends again, as
  /// the review's Post keeps its own (S258's rulings; [_settle]).
  final _unanswered =
      UnansweredWrites<
        (int, int),
        ({Set<int> before, String words, DateTime writtenAt}),
        int
      >();

  /// What each project's glances' watches are told.
  final _feed = ProjectFeed<IssueGlance>();

  /// Project [projectId]'s issue [number] at a glance, as `issues.watch`
  /// streams it: as GitHub has it, read as the first watch opens, your
  /// reply with it, then again each time it or your reply moves.
  ///
  /// Refused on the stream, which ends: a project with no repository on
  /// GitHub, a server that reads no GitHub, and a first read GitHub
  /// refused, in its words.
  Stream<IssueGlance> watch(int projectId, int number) {
    final key = (projectId, number);
    var watching = false;
    // Left before its snapshot, while [before] still ran: it never watches.
    var gone = false;
    return _feed
        .watch(
          projectId,
          before: () async {
            final repository = await _repositoryOf(projectId);
            await _turns.run(key, () async {
              await _replyOf(projectId, number);
              // Read as its first watch opens, its comments only when
              // they moved since; a later one takes what's held, which the
              // lanes keep fresh. GitHub's refusal of a first read goes on
              // the stream in its words.
              if ((_watchers[key] ?? 0) == 0 || _read[key] == null) {
                await _gitHub(
                  'read #$number',
                  () => _readNow(projectId, repository, number),
                );
              }
            });
            if (gone) return;
            watching = true;
            _watchers[key] = (_watchers[key] ?? 0) + 1;
          },
          snapshot: () => _glanceOf(key),
          left: () async {
            gone = true;
            if (!watching) return;
            if ((_watchers[key] = _watchers[key]! - 1) == 0) {
              _watchers.remove(key);
            }
          },
        )
        .where((glance) => glance.number == number);
  }

  /// Keeps [words] as your reply to project [projectId]'s issue [number],
  /// its one draft, in place of one that stands, and tells each watch of
  /// it. Nothing reaches GitHub. The words that stand already leave it as
  /// it is: the same draft, written when it was, so one whose Post's
  /// answer was lost is still the one GitHub took ([_settle]).
  ///
  /// Throws [AgentException] `invalid` for blank words, or a project with
  /// no repository on GitHub.
  Future<void> reply(int projectId, int number, String words) async {
    final kept = words.trim();
    if (kept.isEmpty) {
      throw DecisionService._invalid('a reply needs its words');
    }
    await _repositoryOf(projectId);
    final key = (projectId, number);
    await _turns.run(key, () async {
      final held = await _replyOf(projectId, number);
      if (held?.words == kept) return;
      final at = _decisions._now().toUtc();
      _replies[key] = await _decisions.withSession(
        (session) => held == null
            ? IssueReplyDraft.db.insertRow(
                session,
                IssueReplyDraft(
                  projectId: projectId,
                  number: number,
                  words: kept,
                  writtenAt: at,
                ),
              )
            : IssueReplyDraft.db.updateRow(
                session,
                held.copyWith(words: kept, writtenAt: at),
              ),
      );
      _tell(key);
    });
  }

  /// Discards your reply to project [projectId]'s issue [number], and
  /// tells each watch: it never reaches GitHub. One with none does
  /// nothing.
  Future<void> discard(int projectId, int number) async {
    final key = (projectId, number);
    await _turns.run(key, () async {
      if (await _replyOf(projectId, number) == null) return;
      await _dropReply(key);
      _tell(key);
    });
  }

  /// Post's sheet for your reply to project [projectId]'s issue [number],
  /// read again as it opens (github.md, *Post shows what leaves*): as your
  /// gh login, to the project's repository, whom GitHub notifies, the
  /// issue's author and each who commented, and your reply's words.
  ///
  /// Throws [AgentException] `invalid` with no reply waiting, as when
  /// GitHub had taken the last one, whose answer was lost, and `failed`
  /// when GitHub can't be read or tell your login now.
  Future<IssuePostSheet> sheet(int projectId, int number) async {
    final repository = await _repositoryOf(projectId);
    final key = (projectId, number);
    return _turns.run(key, () async {
      if (await _replyOf(projectId, number) == null) throw _noReply();
      final github = _decisions.github!;
      await _gitHub(
        'read #$number',
        () => _readNow(projectId, repository, number, forPost: true),
      );
      await _settle(key);
      final draft = _replies[key] ?? (throw _noReply());
      final login = await _gitHub('tell your login', github.login);
      final read = _read[key]!;
      return IssuePostSheet(
        login: login,
        repository: repository,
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
  }) async {
    final repository = await _repositoryOf(projectId);
    final key = (projectId, number);
    await _turns.run(key, () async {
      if (await _replyOf(projectId, number) == null) throw _noReply();
      final github = _decisions.github!;
      await _gitHub(
        'read #$number',
        () => _readNow(projectId, repository, number, forPost: true),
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
          '/repos/$repository/issues/$number/comments',
          {'body': draft.words},
        );
      } on GitHubException catch (error) {
        if (error.failure == GitHubFailure.unreachable) {
          _unanswered.lost(key, (
            before: before,
            words: draft.words,
            writtenAt: draft.writtenAt,
          ));
          _decisions._log(
            '$repository#$number: GitHub didn\'t answer whether it took your '
            'reply: ${error.message}',
          );
          throw AgentException(
            kind: AgentErrorKind.failed,
            message:
                'GitHub didn\'t answer, so it may have taken your reply. Your '
                'next Post looks for it first',
          );
        }
        throw AgentException(
          kind: AgentErrorKind.failed,
          message:
              'GitHub didn\'t take your reply: ${error.message}. It stays '
              'your draft',
        );
      }
      await _dropReply(key);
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
    for (final MapEntry(key: key, value: read) in [..._read.entries]) {
      if (key.$2 != number ||
          read.repository.toLowerCase() != repository.toLowerCase() ||
          (_watchers[key] ?? 0) == 0 ||
          (read.issue['comments'] == issue['comments'] &&
              read.issue['updated_at'] == issue['updated_at'])) {
        continue;
      }
      unawaited(
        _turns
            .run(
              key,
              () => _readNow(key.$1, read.repository, number, issue: issue),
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

  /// Reads [repository]'s issue [number], project [projectId]'s, or takes
  /// [issue], the lanes' read of it, and its comments when they moved
  /// since the last read, by its `comments` count or `updated_at`
  /// (github.md, *Reads and refresh*), or [forPost], for Post's sheet and
  /// Post, which read them as they stand; then tells each watch of its
  /// glance. One GitHub fails to give stands as last read, and the
  /// failure is logged; with none held, or [forPost], it's thrown.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<void> _readNow(
    int projectId,
    String repository,
    int number, {
    bool forPost = false,
    Map<String, Object?>? issue,
  }) async {
    final key = (projectId, number);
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
    final List<Object?> comments;
    try {
      if (fromCopy) {
        now = copied.issue;
        comments = copied.comments;
      } else {
        now = issue ?? (await github.read(path)).json! as Map<String, Object?>;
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
    _read[key] = _IssueRead(
      repository: repository,
      issue: now,
      comments: [...comments.whereType<Map<String, Object?>>()],
      login: login,
    );
    _tell(key);
  }

  /// The copy of [repository]'s issues moved issue [number] (S579): each
  /// glance of it watched now takes it from there again, and its watches
  /// are told.
  void copyMoved(String repository, int number) {
    for (final MapEntry(key: key, value: read) in [..._read.entries]) {
      if (key.$2 != number ||
          read.repository.toLowerCase() != repository.toLowerCase() ||
          (_watchers[key] ?? 0) == 0) {
        continue;
      }
      unawaited(
        _turns
            .run(key, () => _readNow(key.$1, read.repository, number))
            .catchError((Object error) {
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
  Future<bool> _settle((int, int) key) async {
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
      confirmed: (lost, _) async {
        if (_replies[key]?.writtenAt != lost.writtenAt) return;
        await _dropReply(key);
        _tell(key);
        sent = true;
      },
    );
    return sent;
  }

  /// Your reply to project [projectId]'s issue [number], read from the
  /// database once; null for none.
  Future<IssueReplyDraft?> _replyOf(int projectId, int number) async {
    final key = (projectId, number);
    if (_replies.containsKey(key)) return _replies[key];
    return _replies[key] = await _decisions.withSession(
      (session) => IssueReplyDraft.db.findFirstRow(
        session,
        where: (t) => t.projectId.equals(projectId) & t.number.equals(number),
      ),
    );
  }

  /// Takes issue [key]'s reply out of the database.
  Future<void> _dropReply((int, int) key) async {
    await _decisions.withSession(
      (session) => IssueReplyDraft.db.deleteWhere(
        session,
        where: (t) => t.projectId.equals(key.$1) & t.number.equals(key.$2),
      ),
    );
    _replies[key] = null;
  }

  /// Tells each watch of issue [key] its glance, once it was read.
  void _tell((int, int) key) {
    if (_read.containsKey(key)) _feed.tell(key.$1, _glanceOf(key));
  }

  /// Issue [key] at a glance, as last read, with your reply.
  IssueGlance _glanceOf((int, int) key) {
    final read = _read[key]!;
    final issue = read.issue;
    return IssueGlance(
      number: key.$2,
      title: issue['title'] as String? ?? '',
      open: issue['state'] == 'open',
      labels: [
        for (final label in issue['labels'] as List? ?? [])
          if (label case {'name': final String name}) name,
      ],
      url:
          issue['html_url'] as String? ??
          'https://github.com/${read.repository}/issues/${key.$2}',
      post: _commentOf(issue),
      comments: [for (final comment in read.comments) _commentOf(comment)],
      reply: switch (_replies[key]) {
        final draft? => IssueReply(words: draft.words, at: draft.writtenAt),
        null => null,
      },
      login: read.login,
    );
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

  /// Project [projectId]'s repository on GitHub, once the decisions are
  /// read.
  ///
  /// Throws [AgentException] `invalid` for a server that reads no GitHub,
  /// or a project with no repository there.
  Future<String> _repositoryOf(int projectId) async {
    await _decisions._read.future;
    if (_decisions.github == null) {
      throw DecisionService._invalid(
        'the server reads no GitHub: an issue needs gh',
      );
    }
    return _reviews._lanes._repositoryOf(projectId);
  }

  /// What [call] gives; GitHub's failure as `failed`, in its words, as the
  /// sheet and Post say why GitHub can't [what] now.
  static Future<T> _gitHub<T>(String what, Future<T> Function() call) async {
    try {
      return await call();
    } on GitHubException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message: 'GitHub can\'t $what now: ${error.message}',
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

/// An issue as a glance last read it from GitHub (S569): its repository,
/// the issue, its comments, oldest first, and your login then.
final class _IssueRead {
  const _IssueRead({
    required this.repository,
    required this.issue,
    required this.comments,
    required this.login,
  });

  final String repository;
  final Map<String, Object?> issue;
  final List<Map<String, Object?>> comments;
  final String login;

  /// It with [comment], yours just posted, after its comments, as GitHub
  /// answered it, until the next read gives them.
  _IssueRead withComment(Map<String, Object?> comment) => _IssueRead(
    repository: repository,
    issue: issue,
    comments: [
      ...comments.where((each) => each['id'] != comment['id']),
      comment,
    ],
    login: login,
  );
}
