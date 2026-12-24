part of 'decision_service.dart';

/// A project's open pull requests, as its PRs view lists them in their
/// lanes (S556; github.md, *PR lanes and a project's PRs*; the GitHub
/// page's Collaborators): each row's tag, lane, review load, CI, the
/// issues it closes, your review pending and its pin, streamed as they're
/// read (`pullRequests.watch`), one stream's reads per project.
///
/// **Reads.** The project's repository on GitHub is its folder's remote
/// ([ProjectService.gitHubOf]). While a device watches it, its open PRs
/// are read as the first watch opens and again every
/// [DecisionService.pullEvery], conditionally, so an unchanged list costs
/// a 304 (github.md, *When*; the coordinator's answer 4, S556). A PR new
/// to the list, or whose `updated_at` or head moved, has its parts read
/// again: its timeline, for whose move it is ([moveOf]); its files, for
/// its review load; its head's check runs and commit statuses, for its CI
/// ([checksOf]); its reviews, for yours pending; and the issues its body
/// closes ([closedBy]). Every open PR's head has its check runs and
/// statuses read again each time, and so have the issues it closes,
/// conditionally, as a check that starts, ends or runs again, or an issue
/// that closes, is commented or labelled, moves no PR's `updated_at`; and
/// a PR whose load was counted without git, as its fetch failed, is
/// fetched and counted again until git counts it. Each part of a read
/// goes alone: the list, your login, each moved PR's timeline, reviews,
/// files and CI, each held PR's CI and load, each linked issue. What the
/// list no longer holds goes as soon as the list is read, its pins with
/// it; what a part last read well stands until it reads well again, and
/// the next read reads it again (S556, round 3): a PR new to the list
/// waits for a read that gives each of its parts, and with your login
/// never read the PRs read as no one's, nothing your move ([PullYou]).
/// Only the list's own read refuses a watch, for what no retry changes
/// ([_lasting]): gh with no login, GitHub's 401, 403 or 404, as the
/// server's refusal ([AgentException]). One GitHub gets over by itself, as
/// a 503, leaves the watch on what it has, or loading, until a read goes
/// through. Nothing is written to GitHub.
///
/// **Review load.** Each read PR's head and its base branch are fetched
/// into the repository's clone its review reads ([ReviewService._cloneOf]),
/// once for all the PRs that moved, and its files are set apart as its
/// review sets them ([ReviewService._apartIn]: S160's rules and its
/// `.gitattributes`), so a row's load and its review's count the same.
/// Files GitHub left uncounted, past its diff's limit, are counted with
/// `git diff --numstat` there, and its row says so with a +.
///
/// **Lanes.** A PR stands in Collaborators or Community by its author's
/// association and your Collaborators list ([laneOf]), whose moves are
/// kept in the database ([CollaboratorLogin]). A project whose open PRs
/// all stand in Collaborators tells the view so by its rows alone: none
/// stands in Community.
///
/// **Pins** are kept in the database ([PullRequestPin]), in the order you
/// pinned them; a PR's goes once a read of the list finds it closed.
///
/// **The copy** (S672). Each PR is kept in the database as it's read, by
/// repository, beside its issues ([PullCopy]; [_IssueLists.keepPulls]), so
/// a watch sends a project's rows at once after a restart too, stale or
/// none, then reads GitHub behind them and says `read` once done. What
/// stood unchanged isn't read again, a restart between or not. While
/// GitHub is out of reach the rows stand, and each watch is told since
/// when, as the issues' are ([_reached]). Leaving the last watch stops the
/// project's reads and keeps its rows.
///
/// **A move** (S673): once the project reads another repository, by your
/// pick, GitHub's answer or its folder's remotes
/// ([ProjectService.gitHubMoves]), the rows held go, and each watch is
/// sent the new repository's rows whole, as its copy holds them (S672),
/// none for one never read, then what its reading brings, and `read` once
/// that ends. Each repository keeps its own pins; the Collaborators list
/// stays the project's.
final class _PullLanes {
  _PullLanes(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// Each project's PRs as last read, by its id.
  final _projects = <int, _ProjectPulls>{};

  /// How many streams watch each project.
  final _watchers = <int, int>{};

  /// Each watched project's first reading since its first watch, or since
  /// its repository moved ([_movedTo]).
  final _readings = <int, _FirstReading>{};

  /// Each watched project's reads again, every [DecisionService.pullEvery].
  final _polls = <int, Timer>{};

  /// Each project's reads, one after another.
  final _reads = KeyedSerial<int>('PR reads');

  /// Each project's pins and list moves, one after another.
  final _moves = KeyedSerial<int>('PR pins and moves');

  /// The projects whose read waits to start: a poll while one waits asks
  /// for none more.
  final _queued = <int>{};

  /// How many PRs' parts are read at once.
  static const _partsAtOnce = 4;

  /// The rules a PR's parts are read by, kept with it ([PullCopy.rules]):
  /// whose move it is ([moveOf]), its load ([loadOf]; S160's generated
  /// files) and the issues it closes ([closedBy]). Count one more as any of
  /// them answers otherwise, so that an update reads each PR again once,
  /// behind the rows it shows, in place of leaving the old answer until the
  /// PR moves.
  static const _rules = 1;

  /// What each project's watches are told.
  final _feed = ProjectFeed<PullRequestEvent>();

  /// What each project's Collaborators list's watches are told.
  final _lists = ProjectFeed<CollaboratorsEvent>();

  /// The projects' moves to another repository on GitHub
  /// ([ProjectService.gitHubMoves]), followed from the first watch.
  StreamSubscription<({int projectId, String? gitHub})>? _repositoryMoves;

  /// The watched projects that moved, whose watches aren't sent the new
  /// repository's rows yet ([_ready]).
  final _unsent = <int>{};

  /// The watched projects that moved since their last read went through: one
  /// GitHub refused for good ends every watch, as it does those that wait
  /// for a first reading.
  final _rereading = <int>{};

  var _closed = false;

  /// Project [projectId]'s open PRs, as `pullRequests.watch` streams them:
  /// a snapshot of the rows its repository's copy holds, at once, then each
  /// row as it changes, comes or goes, a reach as each read of GitHub ends,
  /// and `read` once a reading since the first watch went through. A
  /// project with no repository on GitHub, or a server that reads no
  /// GitHub, is refused; so is a first reading whose list GitHub refused
  /// for good, as with no gh login, with none in the copy from before: on
  /// the stream, which ends ([_read]).
  Stream<PullRequestEvent> watch(int projectId) {
    var watching = false;
    // Left before its snapshot, while [before] still ran: it never watches.
    var gone = false;
    // The first reading as it stood at its snapshot, and whether it ended.
    late _FirstReading reading;
    late bool ended;
    return _feed.watch(
      projectId,
      before: () async {
        await _decisions._read.future;
        if (_decisions.github == null) {
          throw DecisionService._invalid(
            'the server reads no GitHub: a project\'s PRs need gh',
          );
        }
        await _ready(projectId);
        if (gone) return;
        watching = true;
        if ((_watchers[projectId] = (_watchers[projectId] ?? 0) + 1) == 1) {
          _readings[projectId] = _FirstReading();
          unawaited(_read(projectId));
          _polls[projectId] = Timer.periodic(
            _decisions.pullEvery,
            (_) => unawaited(_read(projectId)),
          );
        }
      },
      snapshot: () {
        reading = _readings[projectId]!;
        ended = reading.ended.isCompleted;
        return _snapshotOf(projectId);
      },
      after: () async {
        // One that ends from now on tells each watch so ([_read]); its
        // refusal goes on the streams that wait for it here.
        await reading.ended.future;
        return ended ? PullRequestEvent(kind: PullRequestEventKind.read) : null;
      },
      left: () async {
        gone = true;
        if (!watching) return;
        if ((_watchers[projectId] = _watchers[projectId]! - 1) == 0) {
          _watchers.remove(projectId);
          _readings.remove(projectId);
          _unsent.remove(projectId);
          _rereading.remove(projectId);
          _polls.remove(projectId)?.cancel();
        }
      },
    );
  }

  /// Project [projectId]'s rows as held, whole, with when their copy last
  /// matched GitHub.
  PullRequestEvent _snapshotOf(int projectId) {
    final project = _projects[projectId]!;
    return PullRequestEvent(
      kind: PullRequestEventKind.snapshot,
      repository: project.repository,
      rows: [
        for (final pull in project.pulls.values)
          _rowOf(projectId, project, pull),
      ],
      readAt: project.readAt,
      reached: project.reached,
    );
  }

  /// Follows the projects' moves to another repository on GitHub, once, from
  /// the first ask of one's ([_repositoryOf]): the PRs', the issues at a
  /// glance ([_IssueGlances.repositoryMoved]) and the open issues'
  /// ([_IssueLists._readsNow]; S579), whose rows name the PRs that close
  /// each.
  void _followMoves() {
    if (_closed) return;
    _repositoryMoves ??= _decisions.projects?.gitHubMoves.listen((moved) {
      if (_closed) return;
      final (:projectId, :gitHub) = moved;
      if (gitHub != null) {
        _movedTo(projectId, gitHub);
        _reviews._glances.repositoryMoved(projectId, gitHub);
        _reviews._issueLists._readsNow(projectId, gitHub);
      }
      if (_watchers.containsKey(projectId) ||
          _reviews._issueLists._watchers.containsKey(projectId)) {
        // Its rows at once, whatever read of the one it left is under way.
        unawaited(
          _ready(projectId).then<void>(
            (_) {},
            onError: (Object error) => _decisions._log(
              'project $projectId\'s PRs: not held as it moved: $error',
            ),
          ),
        );
        unawaited(_read(projectId));
      }
    });
  }

  /// Project [projectId] reads [repository] now, another than its PRs held
  /// (S673): they go, its watches are sent the new one's, as its copy holds
  /// them, once they're read from the database ([_ready]; S672), and the
  /// next read that goes through says `read` to them, or one GitHub refused
  /// for good ends them with its refusal ([_read]). Its pins, its list's
  /// moves and its PRs with a draft are read again with its rows. A read of
  /// the one it left, under way, tells none of its rows ([_tell]).
  void _movedTo(int projectId, String repository) {
    final held = _projects[projectId];
    if (held == null || held.repository == repository) return;
    _projects.remove(projectId);
    for (final pull in held.pulls.values) {
      if (pull.reviewPending) _unpostedMoved(projectId, held, pull.number);
    }
    if (_watchers.containsKey(projectId)) {
      _unsent.add(projectId);
      _rereading.add(projectId);
      _readings[projectId] = _FirstReading();
    }
  }

  /// Pins project [projectId]'s open PR [number] after those pinned, or
  /// with [pinned] false unpins it, and tells every watch its row.
  ///
  /// Throws [AgentException] `notFound` for a PR the project's PRs don't
  /// hold open.
  Future<void> pin(int projectId, int number, {required bool pinned}) =>
      _moves.run(projectId, () async {
        await _decisions._read.future;
        final project = _projects[projectId];
        final pull = project?.pulls[number];
        if (project == null || pull == null) {
          throw DecisionService._notFound(
            'project $projectId holds no open PR #$number',
          );
        }
        if (pinned == project.pins.containsKey(number)) return;
        await _decisions.withSession((session) async {
          if (pinned) {
            final place =
                project.pins.values.fold(
                  0,
                  (last, at) => at > last ? at : last,
                ) +
                1;
            await PullRequestPin.db.insertRow(
              session,
              PullRequestPin(
                projectId: projectId,
                repository: project.repository,
                number: number,
                place: place,
              ),
            );
            project.pins[number] = place;
          } else {
            await PullRequestPin.db.deleteWhere(
              session,
              where: (t) =>
                  t.projectId.equals(projectId) &
                  t.repository.equals(project.repository) &
                  t.number.equals(number),
            );
            project.pins.remove(number);
          }
        });
        // A read that found it closed meanwhile told it gone: nothing more.
        if (project.pulls[number] case final now?) {
          _tellRow(projectId, project, now);
        }
      });

  /// Project [projectId]'s Collaborators list, as `pullRequests.collaborators`
  /// streams it (S556; A385): each login on it, where it stands and its
  /// face, at once, then again as one comes, goes or moves, its members
  /// from GitHub as its PRs were last read. Watched before they were ever
  /// read, with no PRs view open, it reads them once, and its watches are
  /// told the list again as that read ends.
  Stream<CollaboratorsEvent> collaborators(int projectId) => _lists.watch(
    projectId,
    before: () async {
      await _decisions._read.future;
      final project = await _ready(projectId);
      if (!project.read && _decisions.github != null) {
        unawaited(_read(projectId));
      }
    },
    snapshot: () => _listOf(projectId),
  );

  /// Adds [login] to project [projectId]'s Collaborators list, under Added
  /// by you, whoever it is, a member from GitHub taken off before
  /// included: its PRs stand in Collaborators.
  ///
  /// Throws [AgentException] `invalid` for no GitHub login.
  Future<void> addLogin(int projectId, String login) =>
      _standLogin(projectId, login, (_) => CollaboratorStanding.added);

  /// Takes [login] off project [projectId]'s Collaborators list: a member
  /// from GitHub, or dependabot, stays off, and one you added goes back to
  /// where its association stands it; either way its PRs stand in
  /// Community unless its association is a member's.
  ///
  /// Throws [AgentException] `invalid` for no GitHub login.
  Future<void> removeLogin(int projectId, String login) => _standLogin(
    projectId,
    login,
    (project) => login.toLowerCase() == dependabot || _isMember(project, login)
        ? CollaboratorStanding.community
        : null,
  );

  /// GitHub's logins: letters, digits and hyphens, an app's with `[bot]`.
  static final _login = RegExp(r'^[A-Za-z0-9][A-Za-z0-9-]{0,38}(\[bot\])?$');

  /// Moves [login] on project [projectId]'s list to where [standing] says,
  /// none for back to where GitHub's association and dependabot's start
  /// stand it, and tells every watch its list, and the rows of its PRs
  /// whose lane moved.
  Future<void> _standLogin(
    int projectId,
    String login,
    CollaboratorStanding? Function(_ProjectPulls project) standing,
  ) => _moves.run(projectId, () async {
    if (!_login.hasMatch(login)) {
      throw DecisionService._invalid('not a GitHub login: $login');
    }
    await _decisions._read.future;
    final project = await _loaded(projectId, await _repositoryOf(projectId));
    final key = login.toLowerCase();
    final stands = standing(project);
    final before = {
      for (final pull in project.pulls.values)
        pull.number: _laneOfPull(project, pull),
    };
    final at = serverNow().toUtc();
    await _decisions.withSession((session) async {
      final kept = await CollaboratorLogin.db.find(
        session,
        where: (t) => t.projectId.equals(projectId),
      );
      await CollaboratorLogin.db.delete(session, [
        for (final row in kept)
          if (row.login.toLowerCase() == key) row,
      ]);
      if (stands != null) {
        await CollaboratorLogin.db.insertRow(
          session,
          CollaboratorLogin(
            projectId: projectId,
            login: login,
            standing: stands,
            movedAt: at,
          ),
        );
      }
    });
    project.standings.remove(key);
    if (stands != null) {
      project.standings[key] = (login: login, standing: stands, at: at);
    }
    for (final pull in project.pulls.values) {
      if (_laneOfPull(project, pull) != before[pull.number]) {
        _tellRow(projectId, project, pull);
      }
    }
    _tellList(projectId);
  });

  /// Whether [login] is a member from GitHub on [project]'s list: the
  /// author of one of its open PRs, a MEMBER, OWNER or COLLABORATOR.
  static bool _isMember(_ProjectPulls project, String login) =>
      project.pulls.values.any(
        (pull) =>
            pull.author.toLowerCase() == login.toLowerCase() &&
            isMember(pull.association),
      );

  /// Project [projectId]'s list as its watches are told it: under From
  /// GitHub, the members with open PRs not taken off, by their logins;
  /// under Added by you, dependabot unless taken off, then those you added,
  /// in the order you added them.
  CollaboratorsEvent _listOf(int projectId) {
    final project = _projects[projectId]!;
    final you = (project.you ?? project.copiedYou)?.toLowerCase();
    final faces = <String, String>{
      for (final pull in project.pulls.values)
        if (pull.avatarUrl.isNotEmpty)
          pull.author.toLowerCase(): pull.avatarUrl,
    };
    Collaborator row(String login, CollaboratorPlace place) => Collaborator(
      login: login,
      avatarUrl:
          faces[login.toLowerCase()] ??
          'https://github.com/${login.replaceAll('[bot]', '')}.png',
      you: login.toLowerCase() == you,
      place: place,
    );
    final members = <String, String>{
      for (final pull in project.pulls.values)
        if (isMember(pull.association) &&
            !project.standings.containsKey(pull.author.toLowerCase()))
          pull.author.toLowerCase(): pull.author,
    };
    final added = [
      for (final entry in project.standings.values)
        if (entry.standing == CollaboratorStanding.added) entry,
    ]..sort((a, b) => a.at.compareTo(b.at));
    return CollaboratorsEvent(
      kind: CollaboratorsEventKind.list,
      collaborators: [
        for (final key in members.keys.toList()..sort())
          row(members[key]!, CollaboratorPlace.fromGitHub),
        if (!project.standings.containsKey(dependabot))
          row(dependabot, CollaboratorPlace.added),
        for (final entry in added) row(entry.login, CollaboratorPlace.added),
      ],
    );
  }

  /// Tells project [projectId]'s list's watches the list as it stands, and
  /// its Issues view's rows, whose groups go by it (S579).
  void _tellList(int projectId) {
    if (_projects.containsKey(projectId)) {
      _lists.tell(projectId, _listOf(projectId));
      _reviews._issueLists.lanesMoved(projectId);
    }
  }

  /// The reads under way, waited for as the reviews close; no read starts
  /// from then on.
  Future<void> close() async {
    _closed = true;
    await _repositoryMoves?.cancel();
    for (final poll in _polls.values) {
      poll.cancel();
    }
    _polls.clear();
    await _reads.idle;
    await _moves.idle;
    await _feed.close();
    await _lists.close();
  }

  /// Project [projectId]'s repository on GitHub, as `owner/name`, its moves
  /// to another followed from then on ([_followMoves]).
  ///
  /// Throws [AgentException] `invalid` for a project with none, and
  /// `notFound` for no such project.
  Future<String> _repositoryOf(int projectId) async {
    _followMoves();
    final projects = _decisions.projects;
    final repository = projects == null
        ? null
        : await projects.gitHubOf(projectId);
    if (repository == null) {
      throw DecisionService._invalid(
        'project $projectId has no repository on GitHub',
      );
    }
    return repository;
  }

  /// Project [projectId]'s PRs as held of the repository it reads now, with
  /// its pins, its list's moves and its PRs with a draft ([_readDrafted]).
  /// One that moves meanwhile to another repository ([_movedTo]) is held
  /// anew, so what this gives is what's held; the watches that its move
  /// found open are sent its rows whole, once.
  ///
  /// Throws [AgentException] as [_repositoryOf] does.
  Future<_ProjectPulls> _ready(int projectId) async {
    while (true) {
      final repository = await _repositoryOf(projectId);
      _movedTo(projectId, repository);
      final project = await _loaded(projectId, repository);
      if (project.drafted == null) {
        await _moves.run(projectId, () => _readDrafted(projectId, project));
      }
      if (!_holds(projectId, project)) continue;
      if (_unsent.remove(projectId)) {
        _feed.tell(projectId, _snapshotOf(projectId));
        _tellList(projectId);
      }
      return project;
    }
  }

  /// Project [projectId]'s PRs as held: [repository]'s, as `owner/name`, as
  /// its copy keeps them (S672), with the project's pins there and its
  /// list's moves, read from the database once, as its first watch or move
  /// asks.
  Future<_ProjectPulls> _loaded(int projectId, String repository) async {
    if (_projects[projectId] case final held?) return held;
    final (pins, logins, copy) = await _decisions.withSession(
      (session) async => (
        await PullRequestPin.db.find(
          session,
          where: (t) =>
              t.projectId.equals(projectId) & t.repository.equals(repository),
        ),
        await CollaboratorLogin.db.find(
          session,
          where: (t) => t.projectId.equals(projectId),
        ),
        await _reviews._issueLists.pullsOf(session, repository.toLowerCase()),
      ),
    );
    final project = _projects[projectId] ??=
        _ProjectPulls(
            repository,
            copiedYou: copy.read?.login,
            readAt: copy.read?.pullsReadAt,
          )
          ..pulls.addAll({for (final pull in copy.pulls) pull.number: pull})
          ..pins.addAll({for (final pin in pins) pin.number: pin.place})
          ..standings.addAll({
            for (final login in logins)
              login.login.toLowerCase(): (
                login: login.login,
                standing: login.standing,
                at: login.movedAt,
              ),
          });
    // Your reviews begun there, as the copy keeps them (S709).
    for (final pull in project.pulls.values) {
      if (pull.reviewPending) _unpostedMoved(projectId, project, pull.number);
    }
    return project;
  }

  /// Reads project [projectId]'s PRs again, after the read under way, once
  /// for all asked meanwhile. A read that went through ends the watches'
  /// first reading ([_readings]), which each is told, and the log says how
  /// long it took; one GitHub refused for good fails it, and the watches
  /// waiting for it are refused. One GitHub fails to give now, out of
  /// reach, its rate limit or a 5xx, is logged: the watches stay on what
  /// they have, and the next poll reads again. Never throws.
  Future<void> _read(int projectId) {
    if (_closed) return Future.value();
    if (!_queued.add(projectId)) return _reads.idleOf(projectId);
    return _reads.run(projectId, () async {
      _queued.remove(projectId);
      if (_closed) return;
      var first = _readings[projectId];
      final calls = GitHubCalls();
      try {
        final project = await _ready(projectId);
        // Begun again when its repository moved.
        first = _readings[projectId];
        await _readAll(projectId, project, calls);
        // Its repository moved as it was read: that one's own read follows.
        if (!_holds(projectId, project)) return;
        // Not that of a watch opened since this read began.
        if (first != null &&
            identical(first, _readings[projectId]) &&
            !first.ended.isCompleted) {
          _rereading.remove(projectId);
          _feed.tell(
            projectId,
            PullRequestEvent(kind: PullRequestEventKind.read),
          );
          first.ended.complete();
          first.calls.add(calls);
          _decisions._log(
            'project $projectId\'s PRs: first reading took ${first.took}, '
            '${project.pulls.length} open',
          );
        }
        // The issues its PRs close, on the Issues view's rows (S579).
        _reviews._issueLists.lanesMoved(projectId);
      } on GitHubException catch (error) {
        first?.calls.add(calls);
        _decisions._log('project $projectId\'s PRs: not read now: $error');
      } on Object catch (error, stack) {
        _decisions._log('project $projectId\'s PRs: not read: $error');
        // Its repository moved as it was read: this was the one it left.
        if (!identical(_readings[projectId], first)) return;
        if (first != null && !first.ended.isCompleted) {
          first.ended.completeError(error, stack);
        }
        // The watches its move found open wait for this end too.
        if (_rereading.remove(projectId)) {
          _feed.refuse(projectId, error, stack);
        }
      }
    });
  }

  /// Whether GitHub's refusal [error] of a project's list lasts until you
  /// mend it, as no retry changes it: gh with no login, GitHub's 401, or
  /// its 403 or 404, as for a repository it doesn't let you read. Never
  /// GitHub out of reach, a timeout, a lost connection, its rate limit or
  /// a 5xx, which GitHub gets over by itself.
  static bool _lasting(GitHubException error) => switch (error.failure) {
    GitHubFailure.noLogin || GitHubFailure.unauthorized => true,
    GitHubFailure.refused => error.status == 403 || error.status == 404,
    GitHubFailure.rateLimited || GitHubFailure.unreachable => false,
  };

  /// Reads project [projectId]'s open PRs, [project]'s, its calls counted
  /// in [calls], and each one's parts that moved; keeps each PR in its
  /// repository's copy as it's read, and tells every watch each row that
  /// changed, came or went, then its reach. What a part last read well
  /// stands until it reads well again; only the list's own read stops the
  /// read.
  ///
  /// Throws [AgentException] `invalid` as GitHub refused its list for good,
  /// gh's missing login included ([_lasting]), its words as GitHub's client
  /// said them, so a watch takes the server's refusal; and
  /// [GitHubException] for a list GitHub fails to give now, which the next
  /// read reads again, or refuses with a copy of it to show.
  Future<void> _readAll(
    int projectId,
    _ProjectPulls project,
    GitHubCalls calls,
  ) async {
    final repository = project.repository;
    final copies = _reviews._issueLists;
    final github = _PullReads(_decisions.github!, repository, calls);
    final GitHubPages list;
    try {
      list = await github.readPages('pulls?state=open&per_page=100');
    } on GitHubException catch (error) {
      // Its repository moved as it was read: that one's own read follows.
      if (!_holds(projectId, project)) return;
      _reached(projectId, project, false);
      if (project.readAt != null || !_lasting(error)) rethrow;
      throw DecisionService._invalid(
        'GitHub can\'t read project $projectId\'s PRs: ${error.message}',
      );
    }
    final you = await _youIn(projectId, project, github);
    project.you = you.login;
    final open = <int, Map<String, Object?>>{
      for (final item in list.items.whereType<Map<String, Object?>>())
        if (item['number'] case final int number) number: item,
    };
    // New to the list, or its `updated_at` or head moved, or a part of it
    // last read as it stood before, or as someone else than you are now.
    bool held(Map<String, Object?> item) =>
        switch (project.pulls[item['number']]) {
          final held? =>
            held.whole &&
                held.rules == _rules &&
                held.readAs == you.login &&
                held.updatedAt == item['updated_at'] &&
                held.head == _headOf(item),
          null => false,
        };
    final moved = [
      for (final item in open.values)
        if (!held(item)) item,
    ];
    // Held, but its load counted without git: fetched and counted again.
    final recounted = [
      for (final item in open.values)
        if (held(item) && !project.pulls[item['number']]!.countedByGit) item,
    ];
    if (moved.isNotEmpty || recounted.isNotEmpty) {
      await _fetch(repository, [...moved, ...recounted]);
    }
    // What the list no longer holds goes first: a PR's part that GitHub
    // fails to give keeps no closed row, nor its pin.
    final gone = [
      for (final number in project.pulls.keys)
        if (!open.containsKey(number)) number,
    ];
    for (final number in gone) {
      project.pulls.remove(number);
      _tell(
        projectId,
        project,
        PullRequestEvent(kind: PullRequestEventKind.removed, number: number),
      );
    }
    if (gone.isNotEmpty) {
      await copies.dropPulls(repository.toLowerCase(), open: {...open.keys});
    }
    final unpinned = [
      for (final number in project.pins.keys)
        if (!open.containsKey(number)) number,
    ];
    if (unpinned.isNotEmpty) {
      await _decisions.withSession(
        (session) => PullRequestPin.db.deleteWhere(
          session,
          where: (t) =>
              t.projectId.equals(projectId) &
              t.repository.equals(repository) &
              t.number.inSet(unpinned.toSet()),
        ),
      );
      unpinned.forEach(project.pins.remove);
    }
    // Each part of the read goes alone: a moved PR, a held PR's CI, its
    // load, a linked issue. One GitHub fails to give stands as it was
    // last read, one new to the list not yet, and the next read reads it
    // again; the others go on, and so does the read's end. None is read
    // once its project's repository moved.
    Future<void> part(String what, Future<void> Function() read) async {
      if (!_holds(projectId, project)) return;
      try {
        await read();
      } on GitHubException catch (error) {
        _decisions._log('project $projectId\'s $what: not read now: $error');
      }
    }

    final kept = [
      for (final pull in [...project.pulls.values])
        if (open.containsKey(pull.number) &&
            !moved.any((item) => item['number'] == pull.number))
          pull,
    ];
    // The kept PRs whose row a part moved, told once all are read.
    final changed = <PullCopy>{};
    // The cards of the issues the kept PRs close, each read once.
    final cards = <int, PullRequestIssue?>{};
    final pool = Pool(_partsAtOnce);
    await Future.wait([
      for (final item in moved)
        pool.withResource(
          () => part('PR #${item['number']}', () async {
            final pull = await _pullOf(
              github,
              item,
              you,
              held: project.pulls[item['number']],
            );
            if (_closed) return;
            project.pulls[pull.number] = pull;
            _tellRow(projectId, project, pull);
            await copies.keepPulls([pull]);
          }),
        ),
      for (final pull in kept)
        pool.withResource(
          () => part('PR #${pull.number}\'s CI', () async {
            final ci = await _checksOf(github, pull.head);
            if (ci == _ciOf(pull)) return;
            _takeChecks(pull, ci);
            changed.add(pull);
          }),
        ),
      for (final pull in kept)
        if (!pull.countedByGit)
          pool.withResource(
            () => part('PR #${pull.number}\'s load', () async {
              final (:load, :withGit) = await _loadOf(
                github,
                pull.number,
                pull.head,
              );
              if (!withGit) return;
              pull
                ..lines = load.lines
                ..files = load.files
                ..generatedLines = load.generatedLines
                ..uncounted = load.uncounted
                ..countedByGit = true;
              changed.add(pull);
            }),
          ),
      for (final number in {
        for (final pull in kept) ...pull.closing,
      })
        pool.withResource(
          () => part('issue #$number', () async {
            cards[number] = await _issueOf(github, number);
          }),
        ),
    ]);
    for (final pull in kept) {
      final closes = _cardsOf(pull.closing, cards, held: pull.closes);
      if (_sameIssues(closes, pull.closes)) continue;
      pull.closes = closes;
      changed.add(pull);
    }
    if (!_closed) {
      for (final pull in changed) {
        if (project.pulls[pull.number] == pull) {
          _tellRow(projectId, project, pull);
        }
      }
      await copies.keepPulls([...changed]);
    }
    await pool.close();
    // Left partway, as the server closes or the repository moved.
    if (_closed || !_holds(projectId, project)) return;
    // GitHub answered all the way: the copy matches it.
    if (!calls.lost) {
      project.readAt = await copies.pullsRead(
        repository.toLowerCase(),
        you.login,
      );
    }
    project.read = true;
    _reached(projectId, project, !calls.lost);
    _tellList(projectId);
  }

  /// A read of [project], project [projectId]'s PRs, ended, [reached]
  /// GitHub or not: each watch is told, with when the copy last matched it.
  void _reached(int projectId, _ProjectPulls project, bool reached) {
    project.reached = reached;
    _tell(
      projectId,
      project,
      PullRequestEvent(
        kind: PullRequestEventKind.reach,
        readAt: project.readAt,
        reached: reached,
      ),
    );
  }

  /// You, as project [projectId]'s PRs read you: gh's login, and the name
  /// and email git commits as in its folder. A login GitHub fails to give
  /// now stands as [project]'s PRs last read it, before a restart too; with
  /// none, they're read as no one's, nothing yours nor your move
  /// ([PullYou.login]), and read again once it reads ([PullCopy.readAs]).
  Future<PullYou> _youIn(
    int projectId,
    _ProjectPulls project,
    _PullReads github,
  ) async {
    String? login;
    try {
      login = await github.login();
    } on GitHubException catch (error) {
      _decisions._log(
        'project $projectId\'s PRs: your login not read now: '
        '$error',
      );
      login = project.you ?? project.copiedYou;
    }
    final folder = (await _decisions.projects!.project(projectId)).folder;
    final git = _reviews._git;
    return PullYou(
      login: login,
      names: [?await git.userName(folder)],
      emails: [?await git.userEmail(folder)],
    );
  }

  /// [item]'s head commit, as the list gives it.
  static String? _headOf(Map<String, Object?> item) => switch (item['head']) {
    {'sha': final String sha} => sha,
    _ => null,
  };

  /// Fetches the heads and base branches of [pulls], items of
  /// [repository]'s list, into the clone its reviews read, at once; what
  /// git refuses is said in the log, and their loads count without it.
  Future<void> _fetch(
    String repository,
    List<Map<String, Object?>> pulls,
  ) async {
    final folder = _cloneOf(repository);
    final url = switch (pulls.first['base']) {
      {'repo': {'clone_url': final String url}} => url,
      _ => 'https://github.com/$repository.git',
    };
    try {
      await _reviews._inClone(folder, () async {
        await _reviews._clone.init(folder);
        await _reviews._clone.fetch(folder, url, [
          for (final item in pulls)
            if (item case {
              'number': final int number,
              'base': {'ref': final String base},
            }) ...[
              '+refs/pull/$number/head:refs/ruddr/pull/$number/head',
              '+refs/heads/$base:refs/ruddr/pull/$number/base',
            ],
        ], gh: _decisions.github?.gh ?? 'gh');
      });
    } on ReviewGitException catch (error) {
      _decisions._log('$repository\'s PRs can\'t be fetched: $error');
    }
  }

  /// The folder of the clone [repository]'s reviews read, as `owner/name`.
  String _cloneOf(String repository) {
    final [owner, name] = repository.split('/');
    return _reviews._cloneOf((
      owner: owner,
      repository: name,
      number: 0,
      url: 'https://github.com/$repository',
    ));
  }

  /// PR [item] of its repository's list, its parts read by [github]: its
  /// timeline, for whose move it is; its reviews, for yours pending; its
  /// files, for its load; its head's CI; and the issues it closes
  /// ([_issuesOf]). A part GitHub fails to give now stands as [held], the
  /// PR as last read, had it, and the next read reads the PR again
  /// ([PullCopy.whole]); with none held, as the PR is new to the list, it
  /// waits for a read that gives each part, but for the issues', whose
  /// cards come as they read.
  ///
  /// Throws [GitHubException] as GitHub's client does, for a part of a PR
  /// none held.
  Future<PullCopy> _pullOf(
    _PullReads github,
    Map<String, Object?> item,
    PullYou you, {
    required PullCopy? held,
  }) async {
    final repository = github.repository;
    final number = item['number']! as int;
    final head = _headOf(item) ?? '';
    final author = switch (item['user']) {
      {'login': final String login} => login,
      _ => 'ghost',
    };
    var whole = true;
    Future<T> part<T>(
      String what,
      Future<T> Function() read,
      T Function(PullCopy held) had,
    ) async {
      try {
        return await read();
      } on GitHubException catch (error) {
        if (held == null) rethrow;
        _decisions._log(
          '$repository#$number\'s $what: not read now, as last read: $error',
        );
        whole = false;
        return had(held);
      }
    }

    final move = await part('timeline', () async {
      final timeline = await github.readPages(
        'issues/$number/timeline?per_page=100',
      );
      return moveOf(
        author: author,
        events: eventsOf(timeline.items),
        you: you,
        requested: [
          for (final reviewer in item['requested_reviewers'] as List? ?? [])
            if (reviewer case {'login': final String login}) login,
        ],
        teams: [
          for (final team in item['requested_teams'] as List? ?? [])
            if (team case {'slug': final String slug}) slug,
        ],
        head: head,
        draft: item['draft'] == true,
      );
    }, _moveOn);
    final reviewPending = await part('reviews', () async {
      final reviews = await github.readPages(
        'pulls/$number/reviews?per_page=100',
      );
      return reviews.items.any(
        (review) =>
            review is Map<String, Object?> &&
            review['state'] == 'PENDING' &&
            switch (review['user']) {
              {'login': final String login} => login == you.login,
              _ => false,
            },
      );
    }, (held) => held.reviewPending);
    final (:load, :withGit) = await part(
      'files',
      () => _loadOf(github, number, head),
      (held) => (load: _loadOn(held), withGit: held.countedByGit),
    );
    final ci = await part('CI', () => _checksOf(github, head), _ciOf);
    final closing = closedBy(item['body'] as String?, repository);
    return PullCopy(
      repository: repository.toLowerCase(),
      number: number,
      title: item['title'] as String? ?? '',
      author: author,
      avatarUrl: switch (item['user']) {
        {'avatar_url': final String url} => url,
        _ => '',
      },
      association: item['author_association'] as String?,
      draft: item['draft'] == true,
      closing: closing,
      closes: await _issuesOf(
        github,
        closing,
        held: held?.closes ?? const [],
      ),
      openedAt: switch (item['created_at']) {
        final String at => DateTime.parse(at).toUtc(),
        _ => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      },
      updatedAt: item['updated_at'] as String?,
      head: head,
      move: move.words,
      onYou: move.onYou,
      requestedAgain: move.requestedAgain,
      lines: load.lines,
      files: load.files,
      generatedLines: load.generatedLines,
      uncounted: load.uncounted,
      countedByGit: withGit,
      checks: ci.checks,
      doneChecks: ci.done,
      failedChecks: ci.failed,
      failingCheck: ci.failing,
      reviewPending: reviewPending,
      pendingComments: reviewPending ? held?.pendingComments : null,
      whole: whole,
      readAs: you.login,
      rules: _rules,
    );
  }

  /// [pull]'s tag, load and CI, as last read, in the shapes their rules
  /// give them.
  static PullMove _moveOn(PullCopy pull) => (
    words: pull.move,
    onYou: pull.onYou,
    requestedAgain: pull.requestedAgain,
  );

  static _PullLoad _loadOn(PullCopy pull) => (
    lines: pull.lines,
    files: pull.files,
    generatedLines: pull.generatedLines,
    uncounted: pull.uncounted,
  );

  static PullChecks _ciOf(PullCopy pull) => (
    checks: pull.checks,
    done: pull.doneChecks,
    failed: pull.failedChecks,
    failing: pull.failingCheck,
  );

  /// [pull] takes [checks] as its CI.
  static void _takeChecks(PullCopy pull, PullChecks checks) => pull
    ..checks = checks.checks
    ..doneChecks = checks.done
    ..failedChecks = checks.failed
    ..failingCheck = checks.failing;

  /// PR [number]'s review load at [head]: the files [github] lists, set
  /// apart as its review sets them, those GitHub left uncounted counted
  /// with git, in its repository's clone; all of them with git once
  /// GitHub's list stops at its most. Without git, as its head isn't
  /// fetched, GitHub's files alone, by the rules that need no git, and
  /// [withGit] false, so the next read counts it again.
  Future<({_PullLoad load, bool withGit})> _loadOf(
    _PullReads github,
    int number,
    String head,
  ) async {
    final repository = github.repository;
    final listed = await github.readPages('pulls/$number/files?per_page=100');
    var files = filesOf(listed.items);
    final folder = _cloneOf(repository);
    final git = _reviews._git;
    try {
      return await _reviews._inClone(folder, () async {
        final tip = await git.commitOf(folder, 'refs/ruddr/pull/$number/base');
        final base = tip == null
            ? null
            : await git.mergeBase(folder, tip, head);
        if (base == null) {
          throw ReviewGitException('PR #$number\'s head isn\'t fetched');
        }
        final capped = listed.items.length >= filesListedAtMost;
        if (capped) {
          files = [
            for (final file in await git.numstat(folder, base, head))
              (
                path: file.path,
                from: file.from,
                lines: file.added + file.removed,
                uncounted: false,
              ),
          ];
        }
        final (generated: _, :apart) = await _reviews._apartIn(
          folder,
          base: base,
          at: head,
          paths: [for (final file in files) file.path],
          others: [for (final file in files) ?file.from],
        );
        final uncounted = [
          for (final file in files)
            if (file.uncounted) file.path,
        ];
        final counted = uncounted.isEmpty
            ? const <String, int>{}
            : {
                for (final file in await git.numstat(
                  folder,
                  base,
                  head,
                  paths: [for (final path in uncounted) ':(top,literal)$path'],
                ))
                  file.path: file.added + file.removed,
              };
        final load = loadOf(files, generated: apart, counted: counted);
        return (
          load: capped
              ? (
                  lines: load.lines,
                  files: load.files,
                  generatedLines: load.generatedLines,
                  uncounted: true,
                )
              : load,
          withGit: true,
        );
      });
    } on ReviewGitException catch (error) {
      _decisions._log(
        '$repository#$number: its load counts without git: $error',
      );
      return (
        load: loadOf(
          files,
          generated: {
            for (final file in files)
              if (GeneratedCode.always.holds(file.path)) file.path,
          },
          counted: const {},
        ),
        withGit: false,
      );
    }
  }

  /// [head]'s CI in [github]'s repository, as its PR's review reads its
  /// checks ([_PullChecks.readHead]).
  Future<PullChecks> _checksOf(_PullReads github, String head) async =>
      checksOf(
        await _reviews._checks.readHead(
          github.repository,
          head,
          calls: github.calls,
        ),
      );

  /// Whether issue cards [a] and [b] read the same, in the same order.
  static bool _sameIssues(List<PullRequestIssue> a, List<PullRequestIssue> b) =>
      jsonEncode([for (final card in a) card.toJson()]) ==
      jsonEncode([for (final card in b) card.toJson()]);

  /// [numbers], issues of [github]'s repository, as their badges' cards
  /// show them, by [_cardsOf]: each read now, one GitHub can't give now as
  /// [held] had it, and the next read reads it again.
  Future<List<PullRequestIssue>> _issuesOf(
    _PullReads github,
    List<int> numbers, {
    required List<PullRequestIssue> held,
  }) async {
    final cards = <int, PullRequestIssue?>{};
    for (final number in numbers) {
      try {
        cards[number] = await _issueOf(github, number);
      } on GitHubException catch (error) {
        _decisions._log('${github.repository}#$number: not read now: $error');
      }
    }
    return _cardsOf(numbers, cards, held: held);
  }

  /// The cards of the issues [numbers], in their order: each as [cards],
  /// those read now, give it, none for a PR; one not read now, as GitHub
  /// failed to give it, as [held], the cards last read, had it, none for
  /// one never read. A read that fails keeps what it had (S556, round 3).
  static List<PullRequestIssue> _cardsOf(
    List<int> numbers,
    Map<int, PullRequestIssue?> cards, {
    required List<PullRequestIssue> held,
  }) => [
    for (final number in numbers)
      if (cards.containsKey(number))
        ?cards[number]
      else
        ...held.where((card) => card.number == number),
  ];

  /// Issue [number] of [github]'s repository, as its badge's card shows
  /// it; null for a PR.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<PullRequestIssue?> _issueOf(_PullReads github, int number) async {
    final issue = (await github.read('issues/$number')).json;
    // Its glance, while one is watched, is read again once it moved
    // (S569).
    if (issue case final Map<String, Object?> read) {
      _reviews._glances.issueRead(github.repository, number, read);
    }
    if (issue case {
      'title': final String title,
      'state': final String state,
      'created_at': final String at,
    } when !issue.containsKey('pull_request')) {
      return PullRequestIssue(
        number: number,
        title: title,
        open: state == 'open',
        comments: issue['comments'] as int? ?? 0,
        labels: [
          for (final label in issue['labels'] as List? ?? [])
            if (label case {'name': final String name}) name,
        ],
        openedAt: DateTime.parse(at).toUtc(),
      );
    }
    return null;
  }

  /// The lane [pull] stands in, by its author's association and
  /// [project]'s list.
  PullRequestLane _laneOfPull(_ProjectPulls project, PullCopy pull) => laneOf(
    pull.author.toLowerCase(),
    pull.association,
    added: {
      for (final MapEntry(key: login, value: entry)
          in project.standings.entries)
        if (entry.standing == CollaboratorStanding.added) login,
    },
    community: {
      for (final MapEntry(key: login, value: entry)
          in project.standings.entries)
        if (entry.standing == CollaboratorStanding.community) login,
    },
  );

  /// [pull]'s row, in project [projectId]'s lanes, [project], with its pin,
  /// and your review pending, begun on GitHub or here
  /// ([_ProjectPulls.drafted]).
  PullRequestRow _rowOf(
    int projectId,
    _ProjectPulls project,
    PullCopy pull,
  ) => PullRequestRow(
    number: pull.number,
    title: pull.title,
    author: pull.author,
    avatarUrl: pull.avatarUrl,
    byYou: pull.author == pull.readAs,
    closes: pull.closes,
    lane: _laneOfPull(project, pull),
    draft: pull.draft,
    dependabot: pull.author == dependabot,
    move: pull.move,
    onYou: pull.onYou,
    requestedAgain: pull.requestedAgain,
    lines: pull.lines,
    files: pull.files,
    generatedLines: pull.generatedLines,
    uncounted: pull.uncounted,
    checks: pull.checks,
    runningChecks: pull.checks - pull.doneChecks,
    failedChecks: pull.failedChecks,
    failingCheck: pull.failingCheck,
    openedAt: pull.openedAt,
    pin: project.pins[pull.number],
    reviewPending:
        pull.reviewPending || (project.drafted?.contains(pull.number) ?? false),
  );

  /// Reads which PRs of [project], project [projectId]'s, its reviews hold
  /// a draft for ([_ProjectPulls.drafted]), once. One of its moves
  /// ([_moves]), so a thread's move told meanwhile comes after it.
  Future<void> _readDrafted(int projectId, _ProjectPulls project) async {
    if (project.drafted != null) return;
    final drafted = <int>{};
    for (final page in [..._decisions.pages._rows.values]) {
      if (page.projectId != projectId) continue;
      final number = _numberIn(page.id!, project.repository);
      if (number != null && await _holdsDraft(page)) drafted.add(number);
    }
    project.drafted = drafted;
  }

  /// Review [pageId]'s thread moved (S567): once its project's PRs are held,
  /// whether it holds a draft waiting for Post is read again, and its PR's
  /// row told again on every device when that moved, with no wait for the
  /// next read of GitHub.
  void draftsMoved(int pageId) {
    final page = _decisions.pages._rows[pageId];
    if (page == null || !_projects.containsKey(page.projectId)) return;
    final projectId = page.projectId;
    unawaited(
      _moves
          .run(projectId, () async {
            final project = _projects[projectId];
            // None before they're read, which reads this one with them.
            final drafted = project?.drafted;
            final now = _decisions.pages._rows[pageId];
            if (project == null || drafted == null || now == null) return;
            final number = _numberIn(pageId, project.repository);
            if (number == null) return;
            final moved = await _holdsDraft(now)
                ? drafted.add(number)
                : drafted.remove(number);
            if (!moved) return;
            if (project.pulls[number] case final pull?) {
              _tellRow(projectId, project, pull);
            }
          })
          .catchError((Object error) {
            _decisions._log(
              'review $pageId\'s drafts: its PR\'s row not told: $error',
            );
          }),
    );
  }

  /// GitHub was read for your review begun on the PR at [address], as its
  /// review reads it (S567; [_PullGitHub._pendingOf]), [pending] whether
  /// one waits there unsubmitted: the PR's row, in each project of its
  /// repository, takes it as its own read of the PR would, and is told
  /// again on every device when it moved, with no wait for the next read
  /// of the list, and its copy keeps it. So Post review clears "your
  /// review, pending" as it goes. It holds [comments] there, as that read
  /// told (S709).
  void pendingRead(
    _PullAddress address, {
    required bool pending,
    int? comments,
  }) {
    final repository = '${address.owner}/${address.repository}'.toLowerCase();
    for (final MapEntry(key: projectId, value: project) in _projects.entries) {
      if (project.repository.toLowerCase() != repository) continue;
      final pull = project.pulls[address.number];
      if (pull == null ||
          (pull.reviewPending == pending && pull.pendingComments == comments)) {
        continue;
      }
      final moved = pull.reviewPending != pending;
      pull
        ..reviewPending = pending
        ..pendingComments = comments;
      if (moved) {
        _tellRow(projectId, project, pull);
      } else {
        _unpostedMoved(projectId, project, pull.number);
      }
      _keepMoved(projectId, project, pull);
    }
  }

  /// The checks of [head], a PR's in [repository], were read for its
  /// review (S698; [_PullChecks.read]): the PR's row, in each project of
  /// its repository, takes [checks] as its own read of them would, and is
  /// told again on every device when they moved, so a row and its review
  /// count alike, and its copy keeps them.
  void checksRead(String repository, String head, PullChecks checks) {
    for (final MapEntry(key: projectId, value: project) in _projects.entries) {
      if (project.repository.toLowerCase() != repository.toLowerCase()) {
        continue;
      }
      for (final pull in project.pulls.values) {
        if (pull.head != head || _ciOf(pull) == checks) continue;
        _takeChecks(pull, checks);
        _tellRow(projectId, project, pull);
        _keepMoved(projectId, project, pull);
      }
    }
  }

  /// Keeps [pull], one of project [projectId]'s held in [project] that
  /// moved with no read of the list, in its repository's copy, after the
  /// moves under way. One that can't be kept is said in the log: the next
  /// read that finds it moved keeps it.
  void _keepMoved(int projectId, _ProjectPulls project, PullCopy pull) =>
      unawaited(
        _moves
            .run(projectId, () async {
              // One read again meanwhile is kept by that read.
              if (!identical(project.pulls[pull.number], pull)) return;
              await _reviews._issueLists.keepPulls([pull]);
            })
            .catchError((Object error) {
              _decisions._log(
                '${project.repository}#${pull.number}: its move not kept: '
                '$error',
              );
            }),
      );

  // ---- What you haven't posted (S709; [_Unposted]).

  /// The PRs your review is begun on, on GitHub, as each project's were last
  /// read.
  Iterable<_IssueKey> get begun => [
    for (final MapEntry(key: projectId, value: project) in _projects.entries)
      for (final pull in project.pulls.values)
        if (pull.reviewPending)
          _IssueGlances._keyOf(projectId, project.repository, pull.number),
  ];

  /// PR [key] as its project's PRs were last read; null for one they don't
  /// hold open, or of a repository the project doesn't read now.
  PullCopy? heldOf(_IssueKey key) => switch (_projects[key.projectId]) {
    final project? when project.repository.toLowerCase() == key.repository =>
      project.pulls[key.number],
    _ => null,
  };

  /// Your login as project [projectId]'s PRs were last read by it.
  String? youIn(int projectId) => switch (_projects[projectId]) {
    final project? => project.you ?? project.copiedYou,
    null => null,
  };

  void _unpostedMoved(int projectId, _ProjectPulls project, int number) =>
      _reviews._unposted.pullMoved(
        _IssueGlances._keyOf(projectId, project.repository, number),
      );

  /// The number of the PR of [repository] that review [pageId] is of;
  /// null for a review of none, or of another repository's.
  int? _numberIn(int pageId, String repository) {
    final review = _reviews._rows[pageId];
    if (review == null || review.source != ReviewSource.pr) return null;
    final address = ReviewService._addressOf(review.url ?? '');
    if (address == null ||
        '${address.owner}/${address.repository}'.toLowerCase() !=
            repository.toLowerCase()) {
      return null;
    }
    return address.number;
  }

  /// Whether review [page]'s thread holds a draft waiting for Post.
  Future<bool> _holdsDraft(Page page) async =>
      _PullGitHub.draftsIn(await _decisions.pages._threadOf(page)).isNotEmpty;

  void _tellRow(int projectId, _ProjectPulls project, PullCopy pull) => _tell(
    projectId,
    project,
    PullRequestEvent(
      kind: PullRequestEventKind.changed,
      row: _rowOf(projectId, project, pull),
    ),
  );

  /// Tells project [projectId]'s watches [event] of [project]'s PRs, but
  /// once its repository moved, when they hold another's rows ([_movedTo]).
  /// What you haven't posted on the PR it's of is read again (S709).
  void _tell(int projectId, _ProjectPulls project, PullRequestEvent event) {
    if (!_holds(projectId, project)) return;
    if (event.row?.number ?? event.number case final number?) {
      _unpostedMoved(projectId, project, number);
    }
    _feed.tell(projectId, event);
  }

  /// Whether project [projectId]'s PRs are [project]'s still, its
  /// repository not moved since.
  bool _holds(int projectId, _ProjectPulls project) =>
      identical(_projects[projectId], project);
}

/// A PR's review load, as its row counts it ([loadOf]).
typedef _PullLoad = ({
  int lines,
  int files,
  int generatedLines,
  bool uncounted,
});

/// A read's calls of GitHub about the PRs of [repository], as `owner/name`,
/// each path under it, counted in [calls] (S672).
final class _PullReads {
  _PullReads(this._github, this.repository, this.calls);

  final GitHubClient _github;
  final String repository;
  final GitHubCalls calls;

  Future<GitHubRead> read(String path) =>
      _github.read('/repos/$repository/$path', calls: calls);

  Future<GitHubPages> readPages(String path, {String? listOf}) => _github
      .readPages('/repos/$repository/$path', listOf: listOf, calls: calls);

  Future<String> login() => _github.login(calls: calls);
}

/// A watched project's first reading of its PRs (S556; S672): from its
/// first watch, or its repository's move, until a read of its list goes
/// through, the reads that GitHub failed before it among it.
final class _FirstReading {
  _FirstReading() {
    // Its refusal goes on the streams that wait for it.
    ended.future.ignore();
  }

  /// Done once a read went through, failed once GitHub refused its list for
  /// good.
  final ended = Completer<void>();

  /// The calls its reads made.
  final calls = GitHubCalls();

  final _since = Stopwatch()..start();

  /// How long it took, and the calls it made, as the log says them.
  String get took =>
      '${(_since.elapsedMilliseconds / 1000).toStringAsFixed(1)} s, '
      '${calls.made} calls to GitHub, ${calls.failed} failed';
}

/// A project's PRs as held: its repository on GitHub, each open PR as last
/// read by its number, its pins' places by their PRs' numbers, its PRs with
/// a draft, and the logins its Collaborators list moved, with where. A
/// project that moves to another repository is held anew
/// ([_PullLanes._movedTo]), so what goes by a PR's number stands here.
final class _ProjectPulls {
  _ProjectPulls(
    this.repository, {
    required this.copiedYou,
    required this.readAt,
  });

  final String repository;

  /// Each open PR as the repository's copy keeps it.
  final pulls = <int, PullCopy>{};
  final pins = <int, int>{};

  /// The PRs whose review holds a draft waiting for Post (S567; github.md:
  /// "Left unposted, the row reads 'your review, pending'"), whether a chat
  /// holds the review or not: their numbers, read from their reviews'
  /// threads once ([_PullLanes._readDrafted]), then kept as each thread
  /// moves ([_PullLanes.draftsMoved]). Null before that.
  Set<int>? drafted;

  /// The logins its Collaborators list moved, by their logins in lower
  /// case, as GitHub compares them: each as you wrote it, where it stands
  /// and since when.
  final standings =
      <String, ({String login, CollaboratorStanding standing, DateTime at})>{};

  /// Your login, as its last read since the server started took it.
  String? you;

  /// Your login, as the copy kept it before.
  final String? copiedYou;

  /// When the copy last matched GitHub; null before its first read ended.
  DateTime? readAt;

  /// Whether its last read since the server started reached GitHub; null
  /// before one.
  bool? reached;

  /// Whether its PRs were read from GitHub since the server started.
  var read = false;
}
