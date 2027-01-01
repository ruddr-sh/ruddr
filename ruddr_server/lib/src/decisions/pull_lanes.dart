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
/// [DecisionService.pullEvery] ([_readAll]). What a reading costs goes by
/// what moved, never by how many PRs stand still (S720;
/// `docs/probes/s720-prs-in-the-hour.md`):
///
/// - **What moved** is one conditional call, the repository's issues and PRs
///   updated since the copy's last ([IssueCopyRead.pullsSince]): a push, a
///   word, a label or a close each moves its `updated_at`. The first reading
///   lists the open PRs whole, and so does one whose count GitHub's own
///   doesn't match twice ([_countOf]).
/// - **A PR new to the copy, or that moved,** has its parts read again, many
///   PRs a question of GraphQL's ([pullPartsQuery]): its timeline, for whose
///   move it is ([moveOf]); its files, for its review load; its head's
///   checks, for its CI; and its reviews, for yours pending. What a question
///   doesn't hold whole, a longer timeline or list of files, is read by
///   REST.
/// - **CI** moves with no sign of it, so the heads that stand still are asked
///   by turns, a question of them a reading ([_ciDue]), each head once as
///   the view opens. One whose review a device looks at isn't: its review
///   reads it. Nor is one the reviews' cards just asked. Whoever reads a head's
///   checks, its row, its review and its card count them alike ([_KnownPulls]).
/// - **The issues it closes** ([closingOf]) are read as it's read, then taken
///   from what moved. One of another repository has its card by the cards'
///   question of that one ([_PullCloses]; S1034).
///
/// Each reading spares GitHub's hour: with a fifth of it left, the reading
/// waits for the next, as one GitHub is out of reach for. Each question goes
/// alone, one after another. One that GitHub fails leaves its PRs as they
/// were last read, and the next reading asks them again: how far the copy
/// has read moves only once all that moved was taken (S556, round 3). A PR
/// new to the list waits for a read that gives each of its parts, and with
/// your login never read the PRs read as no one's, nothing your move
/// ([PullYou]). What's closed goes as soon as it's read, its pins with it.
/// Only the first call's refusal refuses a watch, for what no retry changes
/// ([_lasting]): gh with no login, GitHub's 401, 403 or 404, as the
/// server's refusal ([AgentException]). One GitHub gets over by itself, as
/// a 503, leaves the watch on what it has, or loading, until a read goes
/// through. A reading writes nothing to GitHub; what you do to a PR there from
/// its row ([_PullActs]) moves the row at once ([stands]).
///
/// **Review load.** Each read PR's head and its base branch are fetched
/// into the repository's clone its review reads ([ReviewService._cloneOf]),
/// once for each question's PRs, and its files are set apart as its
/// review sets them ([ReviewService._apartIn]: S160's rules and its
/// `.gitattributes`), so a row's load and its review's count the same.
/// So a PR you open has its code there, which its review shows at once
/// ([ReviewService._bringCodeIn]; S911); and one that hasn't goes before the
/// next step of a reading there ([ReviewService._inClone]).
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
/// **Ignored** (S876; prs-open/p2 A). One you ignore is kept in the database
/// with when you did ([PullRequestIgnore]), and goes as a pin does. A request
/// of your review since brings it back, for good, and so does its being
/// opened again: by GitHub's own time of each, kept with the PR's copy
/// ([PullCopy.backAt], [PullCopy.teamsAsked]), however late it's read. A row
/// tells a request of you as it's read ([_ignoredIn]); one of a team waits,
/// once every row was told, for GitHub to say whether you're in it
/// ([_endIgnores]). A PR is pinned or ignored, the last you gave it.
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

  /// The logins each project's Collaborators list moved, by its id, read once
  /// as the decisions start: whose code runs by itself goes by them before its
  /// PRs are ever read ([_WhoseCode]; S961).
  final _standings = <int, _Standings>{};

  /// Takes the [rows] kept, as the decisions' start reads them.
  void _take(List<CollaboratorLogin> rows) {
    _standings.clear();
    for (final row in rows) {
      (_standings[row.projectId] ??= {})[row.login.toLowerCase()] = (
        login: row.login,
        standing: row.standing,
        at: row.movedAt,
      );
    }
  }

  /// How many streams watch each project.
  final _watchers = <int, int>{};

  /// Each watched project's first reading since its first watch, or since
  /// its repository moved ([_movedTo]).
  final _readings = <int, _FirstReading>{};

  /// Each watched project's reads again, every [DecisionService.pullEvery].
  final _polls = <int, Timer>{};

  /// Each project's reads, one after another.
  final _reads = KeyedSerial<int>('PR reads');

  /// Each project's pins, ignores and list moves, one after another.
  final _moves = KeyedSerial<int>('PR pins and moves');

  /// The projects whose read waits to start: a poll while one waits asks
  /// for none more.
  final _queued = <int>{};

  /// How many PRs' loads are counted at once, in the clone.
  static const _loadsAtOnce = 4;

  /// How many heads that stand still have their CI asked in a reading: a
  /// question of them ([pullChecksAtOnce]). Up to half of them are those
  /// whose checks run, or whose PR moved within [_justMoved].
  static const _liveAtMost = pullChecksAtOnce ~/ 2;
  static const _justMoved = Duration(hours: 1);

  /// The rules a PR's parts are read by, kept with it ([PullCopy.rules]):
  /// whose move it is ([moveOf]), its load ([loadOf]; S160's generated
  /// files), the issues it closes ([closingOf]) and how it stands ([standsOf];
  /// S1006). Count one more as any of
  /// them answers otherwise, so that an update reads each PR again once,
  /// behind the rows it shows, in place of leaving the old answer until the
  /// PR moves.
  static const _rules = 2;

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

  /// What a question about project [projectId]'s PRs, [project]'s, is asked for
  /// ([_askEach]).
  _Asker _askerOf(int projectId, _ProjectPulls project) => (
    whose: 'project $projectId\'s PRs',
    goesOn: () => !_closed && _holds(projectId, project),
  );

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
          throw DecisionService._noGitHub(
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
  /// with [pinned] false unpins it, and tells every watch its row. One you
  /// ignored comes back as it's pinned.
  ///
  /// Throws [AgentException] as [_mark] does.
  Future<void> pin(int projectId, int number, {required bool pinned}) =>
      _mark(projectId, number, (project, _) async {
        if (pinned == project.pins.containsKey(number)) return false;
        await _keepMark(
          projectId,
          project,
          number,
          place: pinned ? project.pins.values.fold(0, math.max) + 1 : null,
        );
        return true;
      });

  /// Ignores project [projectId]'s open PR [number], its pin taken away, or
  /// with [ignored] false brings it back, and tells every watch its row
  /// (S876). One that's ignored already keeps the time it was.
  ///
  /// Throws [AgentException] as [_mark] does.
  Future<void> ignore(int projectId, int number, {required bool ignored}) =>
      _mark(projectId, number, (project, pull) async {
        if (ignored == _ignoredIn(project, pull)) return false;
        // What it was ignored with never brings it back, whatever this
        // computer's clock says.
        final since = [
          _decisions._now().toUtc(),
          ?pull.backAt,
          ...?pull.teamsAsked?.values,
        ].reduce((last, at) => at.isAfter(last) ? at : last);
        await _keepMark(
          projectId,
          project,
          number,
          ignoredAt: ignored ? since : null,
        );
        return true;
      });

  /// Whether [pull], one of [project]'s, stays aside: you ignored it, and
  /// since then your review wasn't asked for by your login, nor was it opened
  /// again ([PullCopy.backAt]).
  static bool _ignoredIn(_ProjectPulls project, PullCopy pull) =>
      switch (project.ignores[pull.number]) {
        final at? => !(pull.backAt?.isAfter(at) ?? false),
        null => false,
      };

  /// Ends the ignore of each of project [projectId]'s PRs, [project]'s, that
  /// something since brought back: what [_ignoredIn] reads, or a request of a
  /// team that you're in, as GitHub says now. For good: leaving that team
  /// after, or GitHub no longer telling it, puts none aside again.
  ///
  /// GitHub is asked your teams once, in [calls], and only for an ignored PR
  /// with a team's request since that it hasn't answered for yet. Where it
  /// doesn't say, or says only some, the PR stays aside, and the next reading
  /// asks again.
  Future<void> _endIgnores(
    int projectId,
    _ProjectPulls project,
    GitHubCalls calls,
  ) async {
    // Each that came back, by its number, with the ignore it ends.
    final back = <int, DateTime>{};
    final asked = <int, ({DateTime ignoredAt, Map<String, DateTime> teams})>{};
    for (final MapEntry(key: number, value: at) in project.ignores.entries) {
      final pull = project.pulls[number];
      if (pull == null) continue;
      if (!_ignoredIn(project, pull)) {
        back[number] = at;
        continue;
      }
      final teams = {
        for (final MapEntry(key: team, value: askedAt)
            in (pull.teamsAsked ?? const <String, DateTime>{}).entries)
          if (askedAt.isAfter(at)) team: askedAt,
      };
      final judged = project.judged[number];
      if (teams.entries.any((each) => judged?[each.key] != each.value)) {
        asked[number] = (ignoredAt: at, teams: teams);
      }
    }
    if (project.you case final login? when asked.isNotEmpty) {
      try {
        final (slugs: yours, :whole) = await _PullReads(
          _decisions.github!,
          project.repository,
          calls,
        ).teamsOf(login);
        for (final MapEntry(key: number, value: (:ignoredAt, :teams))
            in asked.entries) {
          if (teams.keys.any(yours.contains)) {
            back[number] = ignoredAt;
          } else if (whole && project.ignores[number] == ignoredAt) {
            project.judged[number] = teams;
          }
        }
      } on GitHubException catch (error) {
        _decisions._log(
          'project $projectId\'s PRs: your teams not read now: $error',
        );
      }
    }
    if (back.isEmpty) return;
    await _moves.run(projectId, () async {
      // Its repository moved meanwhile, and maybe back: what's held anew has
      // its own, which its next reading ends.
      if (!_holds(projectId, project)) return;
      for (final MapEntry(key: number, value: ignoredAt) in back.entries) {
        // Ignored again meanwhile, that one stands.
        if (project.ignores[number] != ignoredAt) continue;
        final pull = project.pulls[number];
        final told = pull != null && !_ignoredIn(project, pull);
        await _keepMark(projectId, project, number);
        if (project.pulls[number] case final now? when !told) {
          _tellRow(projectId, project, now);
        }
      }
    });
  }

  /// Has [mark] pin or ignore project [projectId]'s open PR [number], after
  /// those under way, and tells every watch its row when it moved, as [mark]
  /// says.
  ///
  /// Throws [AgentException] `notFound` for a PR the project's PRs don't
  /// hold open.
  Future<void> _mark(
    int projectId,
    int number,
    Future<bool> Function(_ProjectPulls project, PullCopy pull) mark,
  ) => _moves.run(projectId, () async {
    await _decisions._read.future;
    final project = _projects[projectId];
    final pull = project?.pulls[number];
    if (project == null || pull == null) {
      throw refusal(
        AgentErrorKind.notFound,
        'project $projectId holds no open PR #$number',
        says: '#$number is no longer an open pull request.',
      );
    }
    if (!await mark(project, pull)) return;
    // A read that found it closed meanwhile told it gone: nothing more.
    if (project.pulls[number] case final now?) {
      _tellRow(projectId, project, now);
    }
  });

  /// Keeps what you did last with PR [number] of [project], project
  /// [projectId]'s, in place of what was kept of it: pinned it, at [place];
  /// ignored it, at [ignoredAt]; or neither.
  Future<void> _keepMark(
    int projectId,
    _ProjectPulls project,
    int number, {
    int? place,
    DateTime? ignoredAt,
  }) async {
    final repository = project.repository;
    await _decisions.withSession(
      (session) => session.db.transaction((tx) async {
        await _dropMarks(session, tx, projectId, repository, {number});
        if (place != null) {
          await PullRequestPin.db.insertRow(
            session,
            PullRequestPin(
              projectId: projectId,
              repository: repository,
              number: number,
              place: place,
            ),
            transaction: tx,
          );
        }
        if (ignoredAt != null) {
          await PullRequestIgnore.db.insertRow(
            session,
            PullRequestIgnore(
              projectId: projectId,
              repository: repository,
              number: number,
              ignoredAt: ignoredAt,
            ),
            transaction: tx,
          );
        }
      }),
    );
    project.unmark(number);
    if (place != null) project.pins[number] = place;
    if (ignoredAt != null) project.ignores[number] = ignoredAt;
  }

  /// Deletes the pins and the ignores of PRs [numbers] of [repository] in
  /// project [projectId], in [transaction].
  static Future<void> _dropMarks(
    Session session,
    Transaction transaction,
    int projectId,
    String repository,
    Set<int> numbers,
  ) async {
    await PullRequestPin.db.deleteWhere(
      session,
      where: (t) =>
          t.projectId.equals(projectId) &
          t.repository.equals(repository) &
          t.number.inSet(numbers),
      transaction: transaction,
    );
    await PullRequestIgnore.db.deleteWhere(
      session,
      where: (t) =>
          t.projectId.equals(projectId) &
          t.repository.equals(repository) &
          t.number.inSet(numbers),
      transaction: transaction,
    );
  }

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
    _reviews._whose.moved();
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
      throw refusal(
        AgentErrorKind.invalid,
        'project $projectId has no repository on GitHub',
        says: 'This project has no repository on GitHub.',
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
  /// its copy keeps them (S672), with the project's pins and ignores there
  /// and its list's moves, read from the database once, as its first watch
  /// or move asks.
  Future<_ProjectPulls> _loaded(int projectId, String repository) async {
    if (_projects[projectId] case final held?) return held;
    final (pins, ignores, copy) = await _decisions.withSession(
      (session) async => (
        await PullRequestPin.db.find(
          session,
          where: (t) =>
              t.projectId.equals(projectId) & t.repository.equals(repository),
        ),
        await PullRequestIgnore.db.find(
          session,
          where: (t) =>
              t.projectId.equals(projectId) & t.repository.equals(repository),
        ),
        await _reviews._issueLists.pullsOf(session, repository.toLowerCase()),
      ),
    );
    final project = _projects[projectId] ??=
        _ProjectPulls(
            repository,
            copiedYou: copy.read?.login,
            readAt: copy.read?.pullsReadAt,
            since: copy.read?.pullsSince,
            standings: _standings[projectId] ??= {},
          )
          ..pulls.addAll({for (final pull in copy.pulls) pull.number: pull})
          ..pins.addAll({for (final pin in pins) pin.number: pin.place})
          ..ignores.addAll({
            for (final ignore in ignores) ignore.number: ignore.ignoredAt,
          });
    for (final pull in project.pulls.values) {
      // As its review or its card read it before its list opened (S1022).
      if (_reviews._known.putIn(pull)) _keepMoved(projectId, project, pull);
      // Your reviews begun there, as the copy keeps them (S709).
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
        await _readAll(
          projectId,
          project,
          calls,
          opening: first != null && !first.ended.isCompleted,
        );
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
        // And on their reviews (S980).
        _reviews._closes.copyRead(project.repository);
        // Last, so that none of it waits for GitHub to say your teams.
        await _endIgnores(projectId, project, calls);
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
  /// in [calls]: what moved ([_movedOf]), then the parts of each PR that did,
  /// or isn't held as it stands ([_readParts]), the issues' cards, and the CI
  /// of the heads that stand still, by turns, of each as the view is
  /// [opening] ([_readChecks]). Keeps each PR in its repository's copy as
  /// it's read, and tells every watch each row that changed, came or went,
  /// then its reach. One GitHub is out of reach for, its hour nearly spent
  /// among that, ends the reading where it is; one it refuses leaves out
  /// what it was asked of. What a part last read well stands until it reads
  /// well again.
  ///
  /// Throws [AgentException] `invalid` as GitHub refused what moved for good,
  /// gh's missing login included ([_lasting]), its words as GitHub's client
  /// said them, so a watch takes the server's refusal; and
  /// [GitHubException] for one GitHub fails to give now, which the next
  /// read reads again, or refuses with a copy of it to show.
  Future<void> _readAll(
    int projectId,
    _ProjectPulls project,
    GitHubCalls calls, {
    required bool opening,
  }) async {
    final repository = project.repository;
    final copies = _reviews._issueLists;
    final github = _PullReads(_decisions.github!, repository, calls);
    final _MovedPulls moved;
    try {
      moved = await _movedOf(project, github);
    } on GitHubException catch (error) {
      // Its repository moved as it was read: that one's own read follows.
      if (!_holds(projectId, project)) return;
      _reached(projectId, project, false);
      if (project.readAt != null || !_lasting(error)) rethrow;
      throw refusal(
        AgentErrorKind.invalid,
        'GitHub can\'t read project $projectId\'s PRs: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
    final you = await _youIn(projectId, project, github);
    project.you = you.login;
    if (!_holds(projectId, project)) return;
    // What closed goes first: a PR's part that GitHub fails to give keeps no
    // closed row, nor its pin or that you ignored it.
    await _close(projectId, project, {
      for (final number in {
        ...project.pulls.keys,
        ...project.pins.keys,
        ...project.ignores.keys,
      })
        if ((moved.closed.containsKey(number) ||
                (moved.whole && !moved.pulls.containsKey(number))) &&
            !_isOpenNow(
              project,
              number,
              read: false,
              asked: moved.asked,
              at: moved.closed[number],
            ))
          number,
    });
    final due = _partsDue(project, moved, you);
    // Whether all that moved was taken, so the copy reads on from there.
    var all = true;
    try {
      all = await _readParts(projectId, project, github, due, you);
      all =
          await _readCards(
            projectId,
            project,
            github,
            moved,
            read: due.toSet(),
          ) &&
          all;
      final count = await _readChecks(
        projectId,
        project,
        github,
        read: due.toSet(),
        opening: opening,
      );
      if (all && count != null) _countOf(project, count, whole: moved.whole);
    } on GitHubException catch (error) {
      all = false;
      _decisions._log(
        'project $projectId\'s PRs: not all of them read now: $error',
      );
    }
    // Left partway, as the server closes or the repository moved.
    if (_closed || !_holds(projectId, project)) return;
    if (all) project.since = moved.since;
    // GitHub answered all the way: the copy matches it.
    if (!calls.lost) {
      project.readAt = await copies.pullsRead(
        repository.toLowerCase(),
        login: you.login,
        since: project.since,
      );
    }
    project.read = true;
    _reached(projectId, project, !calls.lost);
    _tellList(projectId);
  }

  /// What moved of [project]'s PRs, and of its repository's issues, since
  /// the copy's last reading, in one conditional call: those updated since,
  /// the PRs among them. The open PRs whole, by GraphQL, a page at a time,
  /// for a copy never read, one that holds none, or whose count doesn't
  /// match GitHub's ([_countOf]).
  ///
  /// Throws [GitHubException] as GitHub's client does, and a 404's for a
  /// repository GitHub doesn't let you read.
  Future<_MovedPulls> _movedOf(_ProjectPulls project, _PullReads github) async {
    final since = project.since;
    final whole = since == null || project.pulls.isEmpty || project.recount;
    final pulls = <int, ({String? updatedAt, String? head})>{};
    final closed = <int, String?>{};
    final issues = <int, Map<String, Object?>>{};
    final asked = _reviews._acts.asks();
    var latest = since;
    void later(String? at) {
      if (at != null && (latest == null || at.compareTo(latest!) > 0)) {
        latest = at;
      }
    }

    if (since != null) {
      final listed = await github.readPages(
        'issues?state=all&sort=updated&direction=asc'
        '&since=${Uri.encodeQueryComponent(since)}&per_page=100',
      );
      for (final item in listed.items.whereType<Map<String, Object?>>()) {
        final number = item['number'];
        if (number is! int) continue;
        final at = item['updated_at'] as String?;
        later(at);
        if (!item.containsKey('pull_request')) {
          issues[number] = item;
        } else if (item['state'] == 'open') {
          pulls[number] = (updatedAt: at, head: null);
        } else {
          closed[number] = at;
        }
      }
    }
    if (whole) {
      pulls.clear();
      String? after;
      do {
        final page = standingIn(
          await github.ask(standingPullsQuery, variables: {'after': after}),
        );
        if (page == null) {
          throw GitHubException(
            GitHubFailure.refused,
            'GitHub has no repository ${github.repository} you can read',
            status: HttpStatus.notFound,
          );
        }
        pulls.addAll(page.pulls);
        after = page.after;
      } while (after != null);
      if (since == null) {
        for (final each in pulls.values) {
          later(each.updatedAt);
        }
      }
      project.recount = false;
    }
    return (
      pulls: pulls,
      whole: whole,
      closed: closed,
      issues: issues,
      since: latest,
      asked: asked,
    );
  }

  /// The PRs of [project] whose parts a reading asks, the latest moved
  /// first: those of [moved] new to it, or whose `updated_at` or head isn't
  /// the one held; those held whose part last read as it stood before, or as
  /// someone else than [you] are now, or that another question saw moved;
  /// and, a question of them by turns, those whose load counts without git,
  /// as their fetch failed, until git counts it.
  static List<int> _partsDue(
    _ProjectPulls project,
    _MovedPulls moved,
    PullYou you,
  ) {
    final uncounted = [
      for (final pull in project.pulls.values)
        if (!pull.countedByGit) pull.number,
    ]..sort(project.byTurn);
    final due = <int>{
      for (final MapEntry(key: number, value: now) in moved.pulls.entries)
        if (switch (project.pulls[number]) {
          final held? =>
            held.updatedAt != now.updatedAt ||
                (now.head != null && held.head != now.head),
          null => true,
        })
          number,
      for (final pull in project.pulls.values)
        if (!pull.whole ||
            pull.rules != _rules ||
            pull.readAs != you.login ||
            project.behind.contains(pull.number))
          pull.number,
      ...uncounted.take(pullPartsAtOnce),
    };
    String movedAt(int number) =>
        moved.pulls[number]?.updatedAt ??
        project.pulls[number]?.updatedAt ??
        '';
    return due.toList()..sort((a, b) => movedAt(b).compareTo(movedAt(a)));
  }

  /// Asks GitHub [question] of [things], [atOnce] of them at a time, one
  /// question after another, and gives [take] each answer with those it's
  /// about; whether each was answered, and taken as it says. A question that
  /// GitHub refuses, as one too large for it is, is asked again of half as
  /// many, so one thing it can't give keeps no other; that one alone is left
  /// out, and three in a row end it, as GitHub fails them all. None is asked
  /// once [asker] doesn't go on, as a project whose repository moved.
  ///
  /// Throws [GitHubException] once GitHub is out of reach.
  Future<bool> _askEach<T>(
    _Asker asker,
    _PullReads github,
    List<T> things, {
    required int atOnce,
    required String Function(List<T> some) question,
    required Future<bool> Function(List<T> some, Map<String, Object?> data)
    take,
  }) async {
    var all = true;
    var size = atOnce;
    var refused = 0;
    for (var at = 0; at < things.length;) {
      if (!asker.goesOn()) return false;
      final some = things.skip(at).take(size).toList();
      final Map<String, Object?> data;
      try {
        data = await github.ask(question(some));
      } on GitHubException catch (error) {
        if (error.failure != GitHubFailure.refused) rethrow;
        _decisions._log(
          '${asker.whose}: a question about ${some.length} refused: $error',
        );
        if (some.length > 1) {
          size = some.length ~/ 2;
          continue;
        }
        all = false;
        if (++refused == 3) return false;
        at++;
        continue;
      }
      refused = 0;
      at += some.length;
      size = math.min(size * 2, atOnce);
      if (!await take(some, data)) all = false;
    }
    return all;
  }

  /// Reads the parts of the PRs [due] of [project], as [you]: a page of them
  /// a question, their heads fetched, the first failures of those that fail
  /// and the cards of the issues they close read, then each kept and told;
  /// whether each was read whole.
  Future<bool> _readParts(
    int projectId,
    _ProjectPulls project,
    _PullReads github,
    List<int> due,
    PullYou you,
  ) {
    var asked = 0;
    final asker = _askerOf(projectId, project);
    return _askEach(
      asker,
      github,
      due,
      atOnce: pullPartsAtOnce,
      question: (some) {
        asked = _reviews._acts.asks();
        return pullPartsQuery(some);
      },
      take: (some, data) async {
        final open = <int, Map<String, Object?>>{};
        final closed = <int>{};
        var all = true;
        for (final number in some) {
          final pull = foundIn(data, 'p$number');
          final read = pull != null && isOpenPull(pull);
          if (!_isOpenNow(
            project,
            number,
            read: read,
            asked: asked,
            at: pull?['updatedAt'] as String?,
          )) {
            closed.add(number);
          } else if (read) {
            open[number] = pull;
          } else {
            all = false;
          }
        }
        // Closed since what moved was read.
        await _close(projectId, project, closed);
        if (open.isEmpty) return all;
        final items = {
          for (final MapEntry(key: number, value: pull) in open.entries)
            number: listedPullOf(pull),
        };
        await _fetch(github.repository, [...items.values]);
        final failures = await _failuresOf(asker, github, [
          for (final MapEntry(key: number, value: pull) in open.entries)
            if (_namesOne(countedChecksOf(pull))) ?_headOf(items[number]!),
        ]);
        final cards = await _cardsAsked(projectId, project, github, {
          for (final pull in open.values)
            ..._closingIn(pull, github.repository),
        });
        final read = <PullCopy>[];
        final pool = Pool(_loadsAtOnce);
        await Future.wait([
          for (final MapEntry(key: number, value: pull) in open.entries)
            pool.withResource(() async {
              if (!_holds(projectId, project)) return;
              try {
                final (pull: now, :checks, :move) = await _pullOf(
                  github,
                  items[number]!,
                  pull,
                  you,
                  held: project.pulls[number],
                  failures: failures,
                  cards: cards,
                  asked: asked,
                );
                if (_closed) return;
                // What you did to it while the rest of it was read stands, and
                // what else that moved is read again after this.
                final acted = _reviews._acts._actedSince(
                  _addressOf(github.repository, number),
                  asked: asked,
                  at: now.updatedAt,
                );
                if (acted != null && !_isOpen(acted.standing)) {
                  await _close(projectId, project, {number});
                  return;
                }
                if (acted == null) {
                  project.behind.remove(number);
                } else {
                  now
                    ..draft = acted.standing.state == PullRequestState.draft
                    ..standing = acted.standing;
                  project.behind.add(number);
                }
                project
                  ..pulls[number] = now
                  ..asked(number);
                read.add(now);
                if (!now.whole) all = false;
                // What someone asked for since stands in it.
                _reviews._known
                  ..listed(
                    now,
                    asked: asked,
                    closing: closingOf(pull),
                    checks: checks,
                    move: move,
                  )
                  ..putIn(now);
                _tellRow(projectId, project, now);
                _reviews._known.tell(_addressOf(github.repository, number));
              } on GitHubException catch (error) {
                if (error.failure != GitHubFailure.refused) rethrow;
                all = false;
                _decisions._log(
                  'project $projectId\'s PR #$number: not read now: $error',
                );
              }
            }),
        ]);
        await pool.close();
        if (_holds(projectId, project)) {
          await _reviews._issueLists.keepPulls([
            // But one closed since it was read.
            for (final pull in read)
              if (identical(project.pulls[pull.number], pull)) pull,
          ]);
        }
        return all;
      },
    );
  }

  /// Whether PR [number] of [project] is open: as [read] says, GitHub's answer
  /// to what it was [asked] then, with the PR last moved [at]; or as your act on
  /// it left it since ([_PullActs._actedSince]). One that it opened is due for
  /// another read, as this one's says nothing of how it stands.
  bool _isOpenNow(
    _ProjectPulls project,
    int number, {
    required bool read,
    required int asked,
    required String? at,
  }) {
    final acted = _reviews._acts._actedSince(
      _addressOf(project.repository, number),
      asked: asked,
      at: at,
    );
    if (acted == null) return read;
    final isOpen = _isOpen(acted.standing);
    if (isOpen && !read) project.behind.add(number);
    return isOpen;
  }

  static bool _isOpen(PullRequestStanding standing) =>
      standing.state == PullRequestState.open ||
      standing.state == PullRequestState.draft;

  /// PR [number] of [repository], as `owner/name`, as GitHub names it.
  static _PullAddress _addressOf(String repository, int number) =>
      ReviewService._addressOf('https://github.com/$repository/pull/$number')!;

  /// The first check that failed, else the first cancelled (S897), of each of
  /// [heads], by its commit, a
  /// question of them at a time; by REST for one with more suites than a
  /// question reads. None for one GitHub refuses to give now.
  ///
  /// Throws [GitHubException] once GitHub is out of reach.
  Future<Map<String, String?>> _failuresOf(
    _Asker asker,
    _PullReads github,
    List<String> heads,
  ) async {
    final failures = <String, String?>{};
    await _askEach(
      asker,
      github,
      {...heads}.toList(),
      atOnce: firstFailuresAtOnce,
      question: firstFailuresQuery,
      take: (some, data) async {
        for (final (at, head) in some.indexed) {
          final commit = foundIn(data, 'c$at');
          if (commit == null) continue;
          final (:name, :whole) = failuresIn(commit);
          failures[head] = whole
              ? name
              : (await _checksOf(github, head)).failing;
        }
        return true;
      },
    );
    return failures;
  }

  /// The issues of [repository] itself, its own, that [pull] closes ([closingOf]), by
  /// their numbers.
  static List<int> _closingIn(Map<String, Object?> pull, String repository) => [
    for (final issue in [...?closingOf(pull)])
      if (issue.repository.toLowerCase() == repository.toLowerCase())
        issue.number,
  ];

  /// The cards of the issues [numbers], a question of them at a time: null
  /// for a PR's number, or one that's none's, and none for one GitHub
  /// refuses to give now.
  ///
  /// Throws [GitHubException] once GitHub is out of reach.
  Future<Map<int, PullRequestIssue?>> _cardsAsked(
    int projectId,
    _ProjectPulls project,
    _PullReads github,
    Set<int> numbers,
  ) async {
    final cards = <int, PullRequestIssue?>{};
    await _askEach(
      _askerOf(projectId, project),
      github,
      numbers.toList(),
      atOnce: issueCardsAtOnce,
      question: issueCardsQuery,
      take: (some, data) async {
        for (final number in some) {
          cards[number] = _cardOf(issueIn(foundIn(data, 'i$number')));
        }
        return true;
      },
    );
    return cards;
  }

  /// Takes the issues that [moved] in the cards of [project]'s PRs but those
  /// just [read], whose own reading asked them, and in the glances of them
  /// watched now (S569); each card asked, for a copy whose cards were never
  /// followed. Tells and keeps each PR whose cards moved; whether each card
  /// was read.
  ///
  /// Throws [GitHubException] once GitHub is out of reach.
  Future<bool> _readCards(
    int projectId,
    _ProjectPulls project,
    _PullReads github,
    _MovedPulls moved, {
    required Set<int> read,
  }) async {
    final cards = <int, PullRequestIssue?>{};
    for (final MapEntry(key: number, value: issue) in moved.issues.entries) {
      cards[number] = _cardOf(issue);
      _reviews._glances.issueRead(github.repository, number, issue);
    }
    final kept = [
      for (final pull in project.pulls.values)
        if (!read.contains(pull.number)) pull,
    ];
    var all = true;
    if (project.since == null) {
      final asked = {for (final pull in kept) ...pull.closing};
      cards.addAll(await _cardsAsked(projectId, project, github, asked));
      all = asked.every(cards.containsKey);
    }
    if (_closed || !_holds(projectId, project)) return false;
    await _took(projectId, project, [
      for (final pull in kept)
        if (_cardsOf(pull.closing, cards, held: pull.closes) case final closes
            when !_sameIssues(closes, pull.closes))
          pull..closes = closes,
    ]);
    return all;
  }

  /// Reads the CI of [project]'s heads whose turn it is ([_ciDue]), but
  /// those just [read], a question of them at a time, and the first failure
  /// of those that fail and moved; tells and keeps each PR whose CI did. One
  /// that the question shows moved past what's held, its head or its
  /// `updated_at`, has its parts asked by the next reading. How many PRs the
  /// repository has open, as GitHub counts them; null when nothing was
  /// asked.
  ///
  /// Throws [GitHubException] once GitHub is out of reach.
  Future<int?> _readChecks(
    int projectId,
    _ProjectPulls project,
    _PullReads github, {
    required Set<int> read,
    required bool opening,
  }) async {
    int? count;
    var asked = 0;
    final asker = _askerOf(projectId, project);
    await _askEach(
      asker,
      github,
      _ciDue(project, read: read, opening: opening),
      atOnce: pullChecksAtOnce,
      question: (some) {
        asked = _reviews._acts.asks();
        return pullChecksQuery(some);
      },
      take: (some, data) async {
        count = openCountIn(data) ?? count;
        final closed = <int>{};
        final still = <PullCopy>[];
        final moved = <PullCopy, CountedChecks>{};
        for (final number in some) {
          project.asked(number);
          final pull = project.pulls[number];
          final now = foundIn(data, 'p$number');
          if (pull == null) continue;
          if (now == null || !isOpenPull(now)) {
            if (!_isOpenNow(
              project,
              number,
              read: false,
              asked: asked,
              at: now?['updatedAt'] as String?,
            )) {
              closed.add(number);
            }
          } else if (now['headRefOid'] != pull.head ||
              now['updatedAt'] != pull.updatedAt) {
            project.behind.add(number);
          } else {
            final counts = countedChecksOf(now);
            if (counts != _countsOf(pull) ||
                (_namesOne(counts) && pull.failingCheck == null)) {
              moved[pull] = counts;
            } else {
              still.add(pull);
            }
          }
        }
        await _close(projectId, project, closed);
        final failures = await _failuresOf(asker, github, [
          for (final MapEntry(key: pull, value: counts) in moved.entries)
            if (_namesOne(counts)) pull.head,
        ]);
        // Whether they're known so from now on: not, where its review or its
        // card asked for them since.
        bool takes(PullCopy pull, PullChecks checks) =>
            _reviews._known.checksRead(
              _addressOf(github.repository, pull.number),
              pull.head,
              checks,
              asked: asked,
            );
        final took = <PullCopy>[
          for (final pull in still)
            if (takes(pull, _ciOf(pull))) pull,
        ];
        final told = <PullCopy>[];
        for (final MapEntry(key: pull, value: counts) in moved.entries) {
          // One whose failure GitHub didn't give stands as it was: its next
          // turn asks it.
          if (_namesOne(counts) && !failures.containsKey(pull.head)) continue;
          final checks = (
            checks: counts.checks,
            done: counts.done,
            failed: counts.failed,
            cancelled: counts.cancelled,
            failing: _namesOne(counts) ? failures[pull.head] : null,
          );
          if (!takes(pull, checks)) continue;
          _takeChecks(pull, checks);
          told.add(pull);
        }
        await _took(projectId, project, told);
        for (final pull in [...took, ...told]) {
          _reviews._known.tell(_addressOf(github.repository, pull.number));
        }
        return true;
      },
    );
    return count;
  }

  /// The PRs of [project] whose head's CI a reading asks, those just [read],
  /// those whose review reads it and those their card just asked left out: each
  /// as the view is [opening], else a question of them, those whose checks run
  /// or that moved within [_justMoved] first, up to half of it, then those asked
  /// longest ago.
  List<int> _ciDue(
    _ProjectPulls project, {
    required Set<int> read,
    required bool opening,
  }) {
    final since = _decisions._now().toUtc().subtract(_justMoved);
    final live = <int>[];
    final still = <int>[];
    for (final pull in project.pulls.values) {
      if (read.contains(pull.number) ||
          _reviews._checks.looksAtHead(project.repository, pull.head) ||
          _reviews._known.justAsked(
            _addressOf(project.repository, pull.number),
            pull.head,
          )) {
        continue;
      }
      final moves =
          pull.doneChecks < pull.checks ||
          (DateTime.tryParse(pull.updatedAt ?? '')?.isAfter(since) ?? false);
      (moves ? live : still).add(pull.number);
    }
    live.sort(project.byTurn);
    still.sort(project.byTurn);
    if (opening) return [...live, ...still];
    final turn = [
      ...live.take(_liveAtMost),
      ...still.take(pullChecksAtOnce - math.min(live.length, _liveAtMost)),
    ];
    return [
      ...turn,
      ...live.skip(_liveAtMost).take(pullChecksAtOnce - turn.length),
    ];
  }

  /// Notes that GitHub counts [count] open PRs in [project]'s repository, by
  /// a reading that took all that moved, of the open PRs [whole] or not.
  /// It counts as many past those held as when they were last listed whole;
  /// two readings in a row that find it otherwise, as one PR's move never
  /// reached the copy, have the next list them whole again.
  static void _countOf(
    _ProjectPulls project,
    int count, {
    required bool whole,
  }) {
    final past = count - project.pulls.length;
    if (whole) {
      project.past = past;
    } else if (past != project.past && past == project.miscounted) {
      project.recount = true;
    }
    project.miscounted = past == project.past ? null : past;
  }

  /// Drops [numbers], closed, from project [projectId]'s PRs, [project]'s,
  /// their pins and ignores with them, and from its repository's copy, each
  /// row told gone.
  Future<void> _close(
    int projectId,
    _ProjectPulls project,
    Set<int> numbers,
  ) async {
    final repository = project.repository;
    final gone = {
      for (final number in numbers)
        if (project.pulls.remove(number) != null) number,
    };
    for (final number in gone) {
      project
        ..behind.remove(number)
        ..turns.remove(number);
      _reviews._known.left(_addressOf(repository, number));
      _tell(
        projectId,
        project,
        PullRequestEvent(kind: PullRequestEventKind.removed, number: number),
      );
    }
    if (gone.isNotEmpty) {
      await _reviews._issueLists.dropPulls(repository.toLowerCase(), gone);
    }
    if (numbers.isEmpty) return;
    // After a press under way, so that what it kept goes too.
    await _moves.run(projectId, () async {
      final marked = numbers.where(project.marked).toSet();
      if (marked.isEmpty) return;
      await _decisions.withSession(
        (session) => session.db.transaction(
          (tx) => _dropMarks(session, tx, projectId, repository, marked),
        ),
      );
      marked.forEach(project.unmark);
    });
  }

  /// Tells project [projectId]'s watches the rows of [pulls], held of
  /// [project], that moved with no reading of their parts, and keeps them.
  Future<void> _took(
    int projectId,
    _ProjectPulls project,
    List<PullCopy> pulls,
  ) async {
    final held = [
      for (final pull in pulls)
        if (identical(project.pulls[pull.number], pull)) pull,
    ];
    if (_closed || !_holds(projectId, project)) return;
    for (final pull in held) {
      _tellRow(projectId, project, pull);
    }
    await _reviews._issueLists.keepPulls(held);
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
    return youAs(projectId, login);
  }

  /// You as [login] on GitHub, with the name and email git commits as in project
  /// [projectId]'s folder.
  Future<PullYou> youAs(int? projectId, String? login) async {
    final project = projectId == null
        ? null
        : await _decisions.projects?.project(projectId);
    final git = _reviews._git;
    return PullYou(
      login: login,
      names: [if (project != null) ?await git.userName(project.folder)],
      emails: [if (project != null) ?await git.userEmail(project.folder)],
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
        _ClonesAtRest.neededAgain(folder);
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

  /// PR [pull], as [pullPartsQuery] gives its parts, [item] as REST lists
  /// it: its timeline, for whose move it is; its reviews, for yours pending;
  /// its files, for its load; its head's CI, by its checks' counts and
  /// [failures], or by its review's own read while a device looks at it; and
  /// the issues it closes, by [cards] ([_cardsOf]). What the question didn't
  /// hold whole is read by [github]'s REST. A part GitHub refuses to give
  /// now stands as [held], the PR as last read, had it, and the next reading
  /// reads the PR again ([PullCopy.whole]); with none held, as the PR is new
  /// to the list, it waits for a read that gives each part, but for the
  /// issues', whose cards come as they read.
  ///
  /// With it come its checks and whose move it is once it's no draft, as they
  /// were read now, null for one that wasn't.
  ///
  /// Throws [GitHubException] as GitHub's client does, for a part of a PR
  /// none held, and for each once GitHub is out of reach.
  Future<({PullCopy pull, PullChecks? checks, PullMove? move})> _pullOf(
    _PullReads github,
    Map<String, Object?> item,
    Map<String, Object?> pull,
    PullYou you, {
    required PullCopy? held,
    required Map<String, String?> failures,
    required Map<int, PullRequestIssue?> cards,
    required int asked,
  }) async {
    final repository = github.repository;
    final number = item['number']! as int;
    final head = _headOf(item) ?? '';
    final author = switch (item['user']) {
      {'login': final String login} => login,
      _ => 'ghost',
    };
    var whole = true;
    PullMove? moveNow;
    PullChecks? checksNow;
    Future<T> part<T>(
      String what,
      Future<T> Function() read,
      T Function(PullCopy held) had,
    ) async {
      try {
        return await read();
      } on GitHubException catch (error) {
        if (held == null || error.failure != GitHubFailure.refused) rethrow;
        _decisions._log(
          '$repository#$number\'s $what: not read now, as last read: $error',
        );
        whole = false;
        return had(held);
      }
    }

    // As your act on it left it, where that came since the question.
    PullRequestStanding standsBy(List<Object?> timeline) => _reviews._acts
        .laterOf(
          _addressOf(repository, number),
          standsOf(pull, login: you.login, timeline: timeline),
          asked: asked,
        )
        .standing;
    final (:move, :backAt, :teamsAsked, :standing) = await part(
      'timeline',
      () async {
        final last = timelineOf(pull);
        final timeline = last.whole
            ? last.events
            : (await github.readPages(
                'issues/$number/timeline?per_page=100',
              )).items;
        final events = eventsOf(timeline);
        final back = bringsBackIn(events, login: you.login);
        final standing = standsBy(timeline);
        final move = moveNow = moveOf(
          author: author,
          events: events,
          you: you,
          requested: _peopleAsked(item),
          teams: _teamsAsked(item),
          head: head,
          draft: false,
        );
        return (
          move: standing.state == PullRequestState.draft
              ? onNobody(move)
              : move,
          backAt: back.at,
          teamsAsked: back.teams,
          standing: standing,
        );
      },
      (held) => (
        move: _moveOn(held),
        backAt: held.backAt,
        teamsAsked: held.teamsAsked,
        standing: standsBy(timelineOf(pull).events),
      ),
    );
    final (:load, :withGit) = await part('files', () async {
      final first = filesListedOf(pull);
      return _loadOf(
        repository,
        number,
        head,
        first.whole
            ? first.files
            : (await github.readPages(
                'pulls/$number/files?per_page=100',
              )).items,
      );
    }, (held) => (load: _loadOn(held), withGit: held.countedByGit));
    final ci = await part('CI', () async {
      // Known so by its own read.
      if (_reviews._checks.looksAtHead(repository, head)) {
        return _checksOf(github, head);
      }
      final counts = countedChecksOf(pull);
      if (_namesOne(counts) && !failures.containsKey(head)) {
        throw const GitHubException(
          GitHubFailure.refused,
          'which check failed first wasn\'t given',
        );
      }
      return checksNow = (
        checks: counts.checks,
        done: counts.done,
        failed: counts.failed,
        cancelled: counts.cancelled,
        failing: _namesOne(counts) ? failures[head] : null,
      );
    }, _ciOf);
    final closing = _closingIn(pull, repository);
    if (!closing.every(cards.containsKey)) whole = false;
    final begun = pendingIn(pull, login: you.login);
    final now = PullCopy(
      repository: repository.toLowerCase(),
      number: number,
      title: item['title'] as String? ?? '',
      author: author,
      avatarUrl: switch (item['user']) {
        {'avatar_url': final String url} => url,
        _ => '',
      },
      association: item['author_association'] as String?,
      draft: standing.state == PullRequestState.draft,
      standing: standing,
      closing: closing,
      closes: _cardsOf(closing, cards, held: held?.closes ?? const []),
      // Then as this reading has them ([_KnownPulls.putIn]).
      closingElsewhere: held?.closingElsewhere,
      closesElsewhere: held?.closesElsewhere,
      openedAt: switch (item['created_at']) {
        final String at => DateTime.parse(at).toUtc(),
        _ => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      },
      updatedAt: item['updated_at'] as String?,
      head: head,
      move: move.words,
      onYou: move.onYou,
      requestedAgain: move.requestedAgain,
      backAt: backAt,
      teamsAsked: teamsAsked,
      lines: load.lines,
      files: load.files,
      generatedLines: load.generatedLines,
      uncounted: load.uncounted,
      countedByGit: withGit,
      checks: ci.checks,
      doneChecks: ci.done,
      failedChecks: ci.failed,
      cancelledChecks: ci.cancelled,
      failingCheck: ci.failing,
      reviewPending: begun,
      // How many it holds, only its own read tells (S709).
      pendingComments: begun ? held?.pendingComments : null,
      whole: whole,
      readAs: you.login,
      rules: _rules,
      headBranch: _headBranchOf(repository, item),
    );
    return (pull: now, checks: checksNow, move: moveNow);
  }

  /// The branch that PR [item] of [repository] comes from, in its own repository
  /// or a fork ([_OnGitHub.branchOn]), by which the chat that wrote it is known
  /// (S1020; [_WorkRows.writersOf]). Null for one named as the branch it goes
  /// into, or as its repository's default one, as a PR from a fork's own `main`
  /// is: every chat that works on `main` would have written it; and for one whose
  /// fork is gone.
  static String? _headBranchOf(String repository, Map<String, Object?> item) {
    final (from, branch) = switch (item['head']) {
      {'ref': final String ref, 'repo': {'full_name': final String name}} => (
        name,
        ref,
      ),
      _ => (null, null),
    };
    final (of, into, main) = switch (item['base']) {
      {
        'ref': final into,
        'repo': {'full_name': final of, 'default_branch': final main},
      } =>
        (of, into, main),
      _ => (null, null, null),
    };
    if (from == null || branch == null || branch == into || branch == main) {
      return null;
    }
    // Its own by the name the project's remotes have, which GitHub may have
    // renamed since.
    return _OnGitHub.branchOn(from == of ? repository : from, branch);
  }

  /// The logins whose review of [pull], as REST gives it, is asked for, and the
  /// slugs of the teams.
  static List<String> _peopleAsked(Map<String, Object?> pull) => [
    for (final reviewer in pull['requested_reviewers'] as List? ?? const [])
      if (reviewer case {'login': final String login}) login,
  ];

  static List<String> _teamsAsked(Map<String, Object?> pull) => [
    for (final team in pull['requested_teams'] as List? ?? const [])
      if (team case {'slug': final String slug}) slug,
  ];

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

  static CountedChecks _countsOf(PullCopy pull) => (
    checks: pull.checks,
    done: pull.doneChecks,
    failed: pull.failedChecks,
    cancelled: pull.cancelledChecks ?? 0,
  );

  /// [checks] but for the name of the one it names.
  static CountedChecks _countsIn(PullChecks checks) => (
    checks: checks.checks,
    done: checks.done,
    failed: checks.failed,
    cancelled: checks.cancelled,
  );

  /// Whether a row whose checks count so names one of them: the first that
  /// failed, else the first cancelled.
  static bool _namesOne(CountedChecks counts) =>
      counts.failed > 0 || counts.cancelled > 0;

  static PullChecks _ciOf(PullCopy pull) => (
    checks: pull.checks,
    done: pull.doneChecks,
    failed: pull.failedChecks,
    cancelled: pull.cancelledChecks ?? 0,
    failing: pull.failingCheck,
  );

  /// [pull] takes [checks] as its CI.
  static void _takeChecks(PullCopy pull, PullChecks checks) => pull
    ..checks = checks.checks
    ..doneChecks = checks.done
    ..failedChecks = checks.failed
    ..cancelledChecks = checks.cancelled
    ..failingCheck = checks.failing;

  /// The review load of [repository]'s PR [number] at [head]: the files
  /// GitHub [listed], set apart as its review sets them, those it left
  /// uncounted counted with git, in the repository's clone; all of them with
  /// git once GitHub's list stops at its most. Without git, as its head
  /// isn't fetched, GitHub's files alone, by the rules that need no git, and
  /// [withGit] false, so a later read counts it again.
  Future<({_PullLoad load, bool withGit})> _loadOf(
    String repository,
    int number,
    String head,
    List<Object?> listed,
  ) async {
    var files = filesOf(listed);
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
        final capped = listed.length >= filesListedAtMost;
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

  /// [issue], as GitHub gives one, as its badge's card shows it; null for
  /// a PR, or none.
  static PullRequestIssue? _cardOf(Map<String, Object?>? issue) =>
      switch (issue) {
        {
          'number': final int number,
          'title': final String title,
          'state': final String state,
          'created_at': final String at,
        }
            when !issue.containsKey('pull_request') =>
          PullRequestIssue(
            number: number,
            title: title,
            open: state == 'open',
            comments: issue['comments'] as int? ?? 0,
            labels: [
              for (final label in issue['labels'] as List? ?? [])
                if (label case {'name': final String name}) name,
            ],
            openedAt: DateTime.parse(at).toUtc(),
          ),
        _ => null,
      };

  /// The lane [pull] stands in, by its author's association and
  /// [project]'s list.
  static PullRequestLane _laneOfPull(_ProjectPulls project, PullCopy pull) =>
      _laneIn(project.standings, pull.author, pull.association);

  /// The lane a PR of [login]'s to project [projectId]'s repository stands in,
  /// whose [association] there is GitHub's, by the project's list, whether its
  /// PRs were ever read or not.
  PullRequestLane laneIn(int projectId, String login, String? association) =>
      _laneIn(_standings[projectId] ?? const {}, login, association);

  static PullRequestLane _laneIn(
    _Standings standings,
    String login,
    String? association,
  ) => laneOf(
    login.toLowerCase(),
    association,
    added: {
      for (final MapEntry(key: login, value: entry) in standings.entries)
        if (entry.standing == CollaboratorStanding.added) login,
    },
    community: {
      for (final MapEntry(key: login, value: entry) in standings.entries)
        if (entry.standing == CollaboratorStanding.community) login,
    },
  );

  /// [pull]'s row, in project [projectId]'s lanes, [project], with its pin,
  /// whether it's ignored, and your review pending, begun on GitHub or here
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
    closesElsewhere: pull.closesElsewhere,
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
    cancelledChecks: pull.cancelledChecks,
    failingCheck: pull.failingCheck,
    openedAt: pull.openedAt,
    pin: project.pins[pull.number],
    ignored: _ignoredIn(project, pull),
    reviewPending:
        pull.reviewPending || (project.drafted?.contains(pull.number) ?? false),
    standing: pull.standing,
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

  /// How the PR at [address] stands (S1006), as the PRs held of its repository
  /// have it, a project's with none of its watches open among them; null for
  /// one they don't hold.
  PullRequestStanding? standingOf(_PullAddress address) {
    for (final (_, project) in _of(address)) {
      if (project.pulls[address.number]?.standing case final standing?) {
        return standing;
      }
    }
    return null;
  }

  /// The PR at [address] [stands] so, as GitHub answered what you did to it, or
  /// how it stood before that ([_PullActs._took]; S1006): its row, in each
  /// project of its repository, takes it, and is told on every device, one
  /// that's closed leaving the list; its copy keeps it. Once you [acted] on it,
  /// each list a device looks at is read again at once, for what else that
  /// moved, as whose move it is.
  void stands(
    _PullAddress address,
    PullStands stands, {
    required bool acted,
  }) {
    final standing = stands.standing;
    final isOpen = _isOpen(standing);
    for (final (projectId, project) in _of(address)) {
      final pull = project.pulls[address.number];
      if (pull != null && !isOpen) {
        unawaited(
          _close(projectId, project, {address.number}).catchError((
            Object error,
          ) {
            _decisions._log(
              '${project.repository}#${address.number}: its close not kept: '
              '$error',
            );
          }),
        );
      } else if (pull != null && !_PullActs._isSame(pull.standing, standing)) {
        pull
          ..draft = standing.state == PullRequestState.draft
          ..standing = standing;
        // A draft is on nobody.
        _reviews._known.putIn(pull);
        _tellRow(projectId, project, pull);
        _keepMoved(projectId, project, pull);
      }
      if (!acted || !_watchers.containsKey(projectId)) continue;
      if (isOpen && pull != null) project.behind.add(address.number);
      unawaited(_read(projectId));
    }
  }

  /// The projects whose PRs are held, of [address]'s repository.
  List<(int, _ProjectPulls)> _of(_PullAddress address) {
    final repository = '${address.owner}/${address.repository}'.toLowerCase();
    return [
      for (final MapEntry(key: projectId, value: project) in _projects.entries)
        if (project.repository.toLowerCase() == repository)
          (projectId, project),
    ];
  }

  /// What's known of the PR at [address] moved, or may have (S1022;
  /// [_KnownPulls]): its row, in each project of its repository, takes its
  /// checks and whose move it is, and is told again on every device where they
  /// moved, so a row, its review and its card count alike, and its copy keeps
  /// them.
  void knownMoved(_PullAddress address) {
    for (final (projectId, project) in _of(address)) {
      final pull = project.pulls[address.number];
      if (pull == null || !_reviews._known.putIn(pull)) continue;
      _tellRow(projectId, project, pull);
      _keepMoved(projectId, project, pull);
    }
  }

  /// The copies held of the PR at [address], each part of which read well.
  List<PullCopy> copiesOf(_PullAddress address) => [
    for (final (_, project) in _of(address))
      if (project.pulls[address.number] case final pull? when pull.whole) pull,
  ];

  /// Whether a device has a list that holds the PR at [address] open, its
  /// project's PRs or its Issues, which reads it.
  bool reads(_PullAddress address) => _of(address).any((each) {
    final (projectId, project) = each;
    return project.pulls.containsKey(address.number) &&
        (_watchers.containsKey(projectId) ||
            _reviews._issueLists._watchers.containsKey(projectId));
  });

  /// The PRs of the lists open on a device that close an issue of another
  /// repository (S1034).
  Iterable<PullCopy> get closingElsewhere => [
    for (final projectId in _watchers.keys)
      for (final pull
          in _projects[projectId]?.pulls.values ?? const <PullCopy>[])
        if (pull.closingElsewhere?.isNotEmpty ?? false) pull,
  ];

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
  /// What you haven't posted on the PR it's of is read again (S709), and the
  /// issues it closes take it at once (S1020).
  void _tell(int projectId, _ProjectPulls project, PullRequestEvent event) {
    if (!_holds(projectId, project)) return;
    if (event.row?.number ?? event.number case final number?) {
      _unpostedMoved(projectId, project, number);
      _reviews._issueLists.pullMoved(projectId, number);
      _reviews._ons.moved();
    }
    _feed.tell(projectId, event);
  }

  /// Whether project [projectId]'s PRs are [project]'s still, its
  /// repository not moved since.
  bool _holds(int projectId, _ProjectPulls project) =>
      identical(_projects[projectId], project);
}

/// What asks GitHub about many PRs ([_PullLanes._askEach]): [whose] they are, as
/// the log says it, and whether it [goesOn].
typedef _Asker = ({String whose, bool Function() goesOn});

/// A PR's review load, as its row counts it ([loadOf]).
typedef _PullLoad = ({
  int lines,
  int files,
  int generatedLines,
  bool uncounted,
});

/// What moved of a repository's PRs and issues since its copy's last reading
/// (S720; [_PullLanes._movedOf]): its open [pulls], each with when it last
/// moved, and its head when they're listed [whole], every open one; the PRs
/// [closed], each with when it last moved; the [issues], as REST gives each;
/// how far it read, the latest `updated_at` of them all; and when it was
/// [asked] ([_PullActs.asks]).
typedef _MovedPulls = ({
  Map<int, ({String? updatedAt, String? head})> pulls,
  bool whole,
  Map<int, String?> closed,
  Map<int, Map<String, Object?>> issues,
  String? since,
  int asked,
});

/// A read's calls of GitHub about the PRs of [repository], as `owner/name`,
/// each path under it, counted in [calls] (S672), and each sparing GitHub's
/// hour (S720), as they go by themselves.
final class _PullReads {
  _PullReads(this._github, this.repository, this.calls);

  final GitHubClient _github;
  final String repository;
  final GitHubCalls calls;

  Future<GitHubPages> readPages(String path) => _github.readPages(
    '/repos/$repository/$path',
    calls: calls,
    sparing: true,
  );

  /// GraphQL's answer to [question] about the repository, `\$owner` and
  /// `\$name` its own: null for each thing in it that GitHub doesn't find.
  Future<Map<String, Object?>> ask(
    String question, {
    Map<String, Object?> variables = const {},
  }) {
    final [owner, name] = repository.split('/');
    return _github.graphql(
      question,
      variables: {'owner': owner, 'name': name, ...variables},
      nullsMissing: true,
      calls: calls,
      sparing: true,
    );
  }

  Future<String> login() => _github.login(calls: calls, sparing: true);

  /// The slugs of the teams of the repository's organization that [login],
  /// you, is in, those above each among them, and whether GitHub gave them
  /// [whole] ([yourTeamsQuery]; S876). An organization that GitHub doesn't
  /// find is no answer: it fails as any error does.
  Future<({Set<String> slugs, bool whole})> teamsOf(String login) async =>
      teamsIn(
        await _github.graphql(
          yourTeamsQuery,
          variables: {'owner': repository.split('/').first, 'you': login},
          calls: calls,
          sparing: true,
        ),
      );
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

/// The logins a project's Collaborators list moved, by their logins in lower
/// case, as GitHub compares them: each as you wrote it, where it stands and
/// since when.
typedef _Standings =
    Map<String, ({String login, CollaboratorStanding standing, DateTime at})>;

/// A project's PRs as held: its repository on GitHub, each open PR as last
/// read by its number, its pins' places by their PRs' numbers, when you
/// ignored those you did, its PRs with a draft, and the logins its
/// Collaborators list moved, with where. A project that moves to another
/// repository is held anew ([_PullLanes._movedTo]), so what goes by a PR's
/// number stands here.
final class _ProjectPulls {
  _ProjectPulls(
    this.repository, {
    required this.copiedYou,
    required this.readAt,
    required this.since,
    required this.standings,
  });

  final String repository;

  /// Each open PR as the repository's copy keeps it.
  final pulls = <int, PullCopy>{};
  final pins = <int, int>{};

  /// When you ignored each PR you did, by its number (S876); never one of
  /// [pins].
  final ignores = <int, DateTime>{};

  /// The teams' requests that GitHub said bring none of [ignores] back, as
  /// you're in none of them, each by its team's slug with its time, by the
  /// PR's number, since the server started ([_PullLanes._endIgnores]).
  final judged = <int, Map<String, DateTime>>{};

  /// Whether PR [number] is pinned, or was ignored.
  bool marked(int number) =>
      pins.containsKey(number) || ignores.containsKey(number);

  /// PR [number] is neither any more.
  void unmark(int number) {
    pins.remove(number);
    ignores.remove(number);
    judged.remove(number);
  }

  /// The PRs whose review holds a draft waiting for Post (S567; github.md:
  /// "Left unposted, the row reads 'your review, pending'"), whether a chat
  /// holds the review or not: their numbers, read from their reviews'
  /// threads once ([_PullLanes._readDrafted]), then kept as each thread
  /// moves ([_PullLanes.draftsMoved]). Null before that.
  Set<int>? drafted;

  /// The logins its project's Collaborators list moved
  /// ([_PullLanes._standings]).
  final _Standings standings;

  /// Your login, as its last read since the server started took it.
  String? you;

  /// Your login, as the copy kept it before.
  final String? copiedYou;

  /// When the copy last matched GitHub; null before its first read ended.
  DateTime? readAt;

  /// How far the copy has read what moved ([IssueCopyRead.pullsSince]).
  String? since;

  /// The PRs whose parts the next reading asks, as another question showed
  /// them moved past what's held (S720).
  final behind = <int>{};

  /// When each PR's head had its CI asked last, by its number, in turns
  /// counted since the server started; none for one not asked yet.
  final turns = <int, int>{};
  var _turn = 0;

  /// Notes that PR [number]'s head had its CI asked now.
  void asked(int number) => turns[number] = ++_turn;

  /// Orders PRs by their turn: the one asked longest ago first.
  int byTurn(int a, int b) => (turns[a] ?? 0).compareTo(turns[b] ?? 0);

  /// How many more open PRs GitHub counts than it lists, as they were last
  /// listed whole; and than are held, as the last reading found, null when
  /// that's the same ([_PullLanes._countOf]).
  var past = 0;
  int? miscounted;

  /// Whether the next reading lists the open PRs whole.
  var recount = false;

  /// Whether its last read since the server started reached GitHub; null
  /// before one.
  bool? reached;

  /// Whether its PRs were read from GitHub since the server started.
  var read = false;
}
