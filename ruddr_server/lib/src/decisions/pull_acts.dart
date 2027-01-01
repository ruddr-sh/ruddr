part of 'decision_service.dart';

/// How a PR stands on GitHub, in its review and in its project's list, and
/// what you do to it there, by your click alone (S1006; review.md, *A pull
/// request's own actions stand where each shows*).
///
/// **What it says** is one rule's ([standsOf]), whichever question of GitHub's
/// it came with: the list's, of a PR's parts ([pullPartsQuery]); a review's,
/// of its threads, which is asked as its comments move or the PR does
/// ([pullThreadsQuery]); and the one an act asks first ([pullStandingQuery]).
///
/// **An act** ([act], [ask], [takeBack]) comes from the app alone, as Post
/// does: `OwnerVoice` refused any other before it's here. One PR's go one
/// after another. Each asks GitHub how the PR stands, so that one that stands
/// so already is done, whoever did it, and one GitHub doesn't let you do is
/// refused with nothing sent. GitHub's answer says how it stands then; one
/// that fails, or is lost on its way, is done all the same where GitHub says
/// so as it's asked again.
///
/// **Close with a word** posts it first, as your comment on the PR's
/// Conversation, and closes nothing when GitHub doesn't take it. The word that
/// went with a close that failed after it waits for the next one ([_words]), so
/// clicking again never sends it twice.
///
/// **Each device is told at once** ([_took]): the PR's reviews, and its row in
/// each project of its repository, which leaves the list as it closes. A
/// review closes with its PR, and opens again with one opened from it
/// ([ReviewService._broughtBack]). What GitHub was asked before your act was
/// answered, and what it gives from before it, brings none of it back
/// ([laterOf]).
final class _PullActs {
  _PullActs(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// The acts on each PR, one after another, by its key ([_keyOf]).
  final _turns = KeyedSerial<String>('acts on a pull request');

  /// Counts what's asked of GitHub about how PRs stand, and your acts'
  /// answers, in the order they come.
  var _asked = 0;
  int asks() => ++_asked;

  /// How each PR stood as GitHub answered your last act on it, and when that
  /// came ([asks]), by its key.
  final _done = <String, ({int came, PullStands stands})>{};

  /// How each review's PR stands, as last read, by its page's id.
  final _standing = <int, PullRequestStanding>{};

  /// The word that went to GitHub with a close that failed after it, by the
  /// PR's key: the same close, clicked again, sends it no more, whatever was
  /// said there since. It goes with the next act there that's done ([_took]).
  final _words = <String, String>{};

  /// Those words whose answer was lost: GitHub may have taken each, so it's
  /// looked for among your comments that weren't there [before], before one is
  /// sent again.
  final _unanswered =
      UnansweredWrites<String, ({Set<int> before, String body}), int>();

  static String _keyOf(_PullAddress address) =>
      '${address.owner}/${address.repository}#${address.number}'.toLowerCase();

  // ---- What GitHub says of it.

  /// How the PR at [address] stands: [read], what GitHub was [asked] for then;
  /// or as your last act on it left it, where that came after, or is of a
  /// later move of the PR.
  PullStands laterOf(
    _PullAddress address,
    PullStands read, {
    required int asked,
  }) => _actedSince(address, asked: asked, at: read.updatedAt) ?? read;

  /// How the PR at [address] stood as your last act on it was answered, unless
  /// what was [asked] of GitHub, and says it last moved [at] a time, came after.
  PullStands? _actedSince(
    _PullAddress address, {
    required int asked,
    required String? at,
  }) {
    final done = _done[_keyOf(address)];
    if (done == null) return null;
    // GitHub writes each in UTC, to the second: they compare as they're written.
    final moved = done.stands.updatedAt;
    return asked < done.came ||
            at != null && moved != null && at.compareTo(moved) < 0
        ? done.stands
        : null;
  }

  /// How the PR at [address] merged or closed, by [read], what GitHub was
  /// [asked] for then, last moved [at]; null while it's open. Your act on it
  /// stands over an earlier read ([laterOf]).
  _PullClose? closeOf(
    _PullAddress address,
    _PullClose? read, {
    required int asked,
    required String? at,
  }) {
    final acted = _actedSince(address, asked: asked, at: at);
    if (acted == null) return read;
    return switch ((acted.standing.state, acted.closedAt)) {
      (PullRequestState.open || PullRequestState.draft, _) => null,
      (PullRequestState.closed, final at?) => (how: ReviewClose.closed, at: at),
      // Merged since, which no act of yours does: as it was read.
      _ => read,
    };
  }

  /// How review [pageId]'s PR stands, as last known, for its snapshot: as it
  /// was read; for a closed review, as it closed; else as its project's list
  /// has it, what's told next being told from that. Null for a review of none,
  /// or before any read.
  PullRequestStanding? known(int pageId) {
    final row = _reviews._rows[pageId];
    if (row == null || row.source != ReviewSource.pr) return null;
    final held =
        _standing[pageId] ??
        switch (row.closed) {
          ReviewClose.merged => _closedAs(PullRequestState.merged),
          ReviewClose.closed => _closedAs(PullRequestState.closed),
          _ => _reviews._lanes.standingOf(
            ReviewService._addressOf(row.url!)!,
          ),
        };
    if (held != null) _standing[pageId] = held;
    return held;
  }

  static PullRequestStanding _closedAs(PullRequestState state) =>
      PullRequestStanding(state: state, may: const [], reviewers: const []);

  /// Takes [stands] as how review [pageId]'s PR at [address] stands, as GitHub
  /// was [asked] for it, and tells its devices once it moved.
  void read(
    int pageId,
    _PullAddress address,
    PullStands stands, {
    required int asked,
  }) {
    _reviews._known
      ..stands(address, stands, asked: asked)
      ..tell(address);
    _keep(pageId, laterOf(address, stands, asked: asked).standing);
  }

  void _keep(int pageId, PullRequestStanding now) {
    final before = _standing[pageId];
    _standing[pageId] = now;
    if (_reviews._closed || _isSame(before, now)) return;
    _reviews._tell(
      pageId,
      ReviewEvent(kind: ReviewEventKind.standing, standing: now),
    );
  }

  static bool _isSame(PullRequestStanding? a, PullRequestStanding? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());

  /// Review [pageId] closed with its PR, [how]: it stands so on its devices,
  /// but where your act closed it, whose answer says more; and a device that
  /// looks at it is told what you can do to it still ([look]).
  void reviewClosed(int pageId, ReviewClose how) {
    final now = switch (how) {
      ReviewClose.merged => PullRequestState.merged,
      _ => PullRequestState.closed,
    };
    if (_reviews._rows[pageId]?.source != ReviewSource.pr ||
        _standing[pageId]?.state == now) {
      return;
    }
    _keep(pageId, _closedAs(now));
    if (_reviews._isFollowed(pageId)) look(pageId);
  }

  /// Reads how closed review [pageId]'s PR stands, as a device opens it, so
  /// that one closed, not merged, can be opened again from it. A merged one's
  /// stays so, and an open review's is read with its threads. Never throws.
  void look(int pageId) {
    final row = _reviews._rows[pageId];
    if (_decisions.github == null ||
        row == null ||
        row.source != ReviewSource.pr ||
        row.closed == null ||
        row.closed == ReviewClose.merged) {
      return;
    }
    final address = ReviewService._addressOf(row.url!)!;
    unawaited(() async {
      try {
        final asked = asks();
        read(pageId, address, await _readNow(address), asked: asked);
      } on GitHubException catch (error) {
        _decisions._log(
          'review $pageId: how its pull request stands not read: '
          '${error.message}',
        );
      } on Object catch (error) {
        _decisions._log(
          'review $pageId: how its pull request stands not read: $error',
        );
      }
    }());
  }

  /// How the PR at [address] stands, as GitHub says now.
  ///
  /// Throws [GitHubException] as GitHub's client does, with a 404's for one it
  /// doesn't find.
  Future<PullStands> _readNow(_PullAddress address) async {
    final github = _decisions.github!;
    final login = await github.login();
    final data = await github.graphql(
      pullStandingQuery,
      variables: _named(address),
      nullsMissing: true,
    );
    final pull = pullIn(data) ?? (throw _none(address));
    return _standsAs(address, pull, login: login);
  }

  /// How [pull], the PR at [address] as GitHub gives it to [login], you,
  /// stands. One with more events than come with it is read by all of them, as
  /// its project's list reads it: by its [timeline] where that's been read,
  /// else by REST; and where GitHub doesn't give it, by those that came.
  Future<PullStands> _standsAs(
    _PullAddress address,
    Map<String, Object?> pull, {
    required String login,
    List<Object?>? timeline,
  }) async {
    final last = timelineOf(pull);
    var events = last.whole ? last.events : timeline;
    if (events == null) {
      try {
        events = (await _decisions.github!.readPages(
          '${_issueOf(address)}/timeline?per_page=100',
        )).items;
      } on GitHubException catch (error) {
        _decisions._log(
          '${address.url}: its older reviews not read: ${error.message}',
        );
      }
    }
    return standsOf(pull, login: login, timeline: events ?? last.events);
  }

  static GitHubException _none(_PullAddress address) => GitHubException(
    GitHubFailure.refused,
    'GitHub has no pull request ${address.url} you can read',
    status: HttpStatus.notFound,
  );

  static Map<String, Object?> _named(_PullAddress address) => {
    'owner': address.owner,
    'name': address.repository,
    'number': address.number,
  };

  // ---- What you do to it.

  /// Does [act] to the PR at [on], a close with its [word] first, as your
  /// comment. Returns how it stands then.
  ///
  /// Throws [AgentException]: `notFound` for no such review, or a PR GitHub
  /// doesn't find; `invalid` for a review of no PR, a project with no
  /// repository there, an [act] that isn't one of these, or one GitHub doesn't
  /// let you do as the PR stands; `unavailable` with GitHub off on this server;
  /// and `failed` for what GitHub refused, in its own words, or didn't answer.
  Future<PullRequestStanding> act(
    PullRequestPlace on,
    PullRequestAct act, {
    String? word,
  }) async {
    final mutation = pullActMutations[act];
    if (mutation == null) {
      throw refusal(
        AgentErrorKind.invalid,
        '${act.name} is nothing `pullRequests.act` does',
        says: 'This server can\'t do that. Update Ruddr on your computer.',
      );
    }
    final says = act == PullRequestAct.close && (word ?? '').trim().isNotEmpty
        ? word!
        : null;
    return _on(on, (pull) async {
      final now = await _stands(pull, 'nothing changed there');

      /// It [stands] as you asked, by your act or by someone's before it.
      Future<PullRequestStanding> done(PullStands stands) async {
        final standing = _took(pull, stands, acted: true);
        if (act == PullRequestAct.reopen) {
          if (on.pageId case final pageId?) await _reviews._broughtBack(pageId);
        }
        return standing;
      }

      if (_isDone(act, now.standing.state)) {
        if (says != null && !await _went(pull, says)) {
          _took(pull, now, acted: true);
          throw refusal(
            AgentErrorKind.invalid,
            '#${pull.address.number} is closed already, so nothing was sent '
            'now',
            says:
                '#${pull.address.number} is closed already, so nothing was '
                'sent now.',
          );
        }
        return done(now);
      }
      if (!now.standing.may.contains(act)) {
        _took(pull, now);
        throw _notYours(pull, now.standing.state, act);
      }
      if (says != null) await _comment(pull, says);
      final unless = says == null
          ? '#${pull.address.number} stands as it did'
          : 'Your comment is on GitHub, and #${pull.address.number} is still '
                'open';
      final then = await _does(
        pull,
        mutation,
        {'id': now.id},
        done: (stands) => _isDone(act, stands.standing.state),
        unless: unless,
      );
      if (_isDone(act, then.standing.state)) return done(then);
      _took(pull, then);
      throw _notDone(unless);
    });
  }

  /// Asks [people] and [teams] for their review of the PR at [on], beside those
  /// asked already. Returns how it stands then.
  ///
  /// Throws [AgentException] as [act] does.
  Future<PullRequestStanding> ask(
    PullRequestPlace on, {
    required List<String> people,
    required List<String> teams,
  }) => _asks(on, people, teams, (pull, now) {
    final bots = people.where(_isBot);
    return _does(
      pull,
      askForReviewMutation,
      {
        'id': now.id,
        'people': [...people.where((name) => !_isBot(name))],
        'bots': [...bots.map(_botOf)],
        // GitHub names a team by its organization's too.
        'teams': [for (final team in teams) '${pull.address.owner}/$team'],
      },
      done: (stands) => _areAsked(stands, people, teams),
      unless: 'Nobody was asked',
    );
  });

  /// Takes back the ask for a review of the PR at [on] from [people] and
  /// [teams]. Returns how it stands then.
  ///
  /// It goes by REST, which takes those named off: GraphQL has the whole list
  /// put in place of the one there, so one asked on GitHub meanwhile would go
  /// too.
  ///
  /// Throws [AgentException] as [act] does.
  Future<PullRequestStanding> takeBack(
    PullRequestPlace on, {
    required List<String> people,
    required List<String> teams,
  }) => _asks(on, people, teams, (pull, now) async {
    final (:owner, :repository, :number, url: _) = pull.address;
    try {
      await _decisions.github!.delete(
        '/repos/$owner/$repository/pulls/$number/requested_reviewers',
        {
          'reviewers': [
            for (final name in people) _isBot(name) ? _botOf(name) : name,
          ],
          'team_reviewers': teams,
        },
      );
    } on GitHubException catch (error) {
      return _afterAll(
        pull,
        error,
        done: (stands) => !_areAsked(stands, people, teams, any: true),
        unless: 'They\'re still asked',
      );
    }
    return _stands(pull, 'the ask was taken back');
  });

  /// Whose review of the PR at [on] you can ask for: with [find] blank, whom
  /// GitHub suggests; else who it finds with access to the repository, and of
  /// its organization's teams.
  ///
  /// Throws [AgentException] as [act] does, but for what GitHub lets you do.
  Future<List<PullRequestPerson>> people(
    PullRequestPlace on,
    String find,
  ) async {
    final pull = await _pullAt(on);
    final words = find.trim();
    try {
      final data = await _decisions.github!.graphql(
        words.isEmpty ? suggestedPeopleQuery : foundPeopleQuery,
        variables: {
          ..._named(pull.address),
          if (words.isNotEmpty) 'find': words,
        },
        // An organization that doesn't let you read its teams still has people.
        nullsRefused: true,
      );
      if (foundIn(data, 'pullRequest') == null) throw _none(pull.address);
      return peopleIn(data);
    } on GitHubException catch (error) {
      throw _refused(error, 'who can review it wasn\'t read');
    }
  }

  // ---- How each goes.

  /// The PR at [on]: a review's, or one of a project's repository; with the
  /// project it's of, whose files your comment names.
  ///
  /// Throws [AgentException] as [act] does.
  Future<_ActedPull> _pullAt(PullRequestPlace on) async {
    if (_decisions.github == null) {
      throw DecisionService._noGitHub(
        'the server reads no GitHub: what you do to a PR needs gh',
      );
    }
    await _decisions._read.future;
    final (int projectId, String url) = switch (on) {
      PullRequestPlace(:final pageId?) => (
        (await _reviews._pages._pageById(pageId)).projectId,
        _reviews._github._pullReviewOf(pageId).url!,
      ),
      PullRequestPlace(:final projectId?, :final number?) => (
        projectId,
        'https://github.com/${await _reviews._lanes._repositoryOf(projectId)}'
            '/pull/$number',
      ),
      _ => throw DecisionService._invalid(
        'a pull request is a review\'s, or a project\'s by its number',
      ),
    };
    final address = ReviewService._addressOf(url)!;
    return (address: address, key: _keyOf(address), projectId: projectId);
  }

  /// Runs [act] on the PR at [on], after the acts on it before.
  Future<PullRequestStanding> _on(
    PullRequestPlace on,
    Future<PullRequestStanding> Function(_ActedPull pull) act,
  ) async {
    final pull = await _pullAt(on);
    return _turns.run(pull.key, () => act(pull));
  }

  /// [ask]'s and [takeBack]'s: [does] it for [people] and [teams], once GitHub
  /// says you may.
  Future<PullRequestStanding> _asks(
    PullRequestPlace on,
    List<String> people,
    List<String> teams,
    Future<PullStands> Function(_ActedPull pull, PullStands now) does,
  ) => _on(on, (pull) async {
    if (people.isEmpty && teams.isEmpty) {
      throw DecisionService._invalid('an ask for a review names who');
    }
    final now = await _stands(pull, 'nothing changed there');
    if (!now.standing.may.contains(PullRequestAct.ask)) {
      _took(pull, now);
      throw _notYours(pull, now.standing.state, PullRequestAct.ask);
    }
    return _took(pull, await does(pull, now), acted: true);
  });

  /// How [pull] stands, as GitHub says now.
  ///
  /// Throws [AgentException] as [act] does, saying [unless].
  Future<PullStands> _stands(_ActedPull pull, String unless) async {
    try {
      return await _readNow(pull.address);
    } on GitHubException catch (error) {
      if (error.status == HttpStatus.notFound) {
        throw refusal(
          AgentErrorKind.notFound,
          error.message,
          says: error.says,
        );
      }
      throw _refused(error, unless);
    }
  }

  /// Has GitHub do [mutation] to [pull], with its [variables], and returns how
  /// it stands then, as GitHub answers: whether that's as you asked is its
  /// caller's to say.
  ///
  /// Throws [AgentException] as [_afterAll] does.
  Future<PullStands> _does(
    _ActedPull pull,
    String mutation,
    Map<String, Object?> variables, {
    required bool Function(PullStands stands) done,
    required String unless,
  }) async {
    try {
      final github = _decisions.github!;
      final data = await github.change(mutation, variables: variables);
      return switch (pullIn(data)) {
        final now? => await _standsAs(
          pull.address,
          now,
          login: await github.login(),
        ),
        null => await _readNow(pull.address),
      };
    } on GitHubException catch (error) {
      return _afterAll(pull, error, done: done, unless: unless);
    }
  }

  /// How [pull] stands where it's [done] after all, though GitHub answered your
  /// act with [error], or its answer was lost: it took it, or someone did the
  /// same there first.
  ///
  /// Throws [AgentException] `failed` where it isn't, or GitHub can't say, with
  /// what stands [unless] it was done.
  Future<PullStands> _afterAll(
    _ActedPull pull,
    GitHubException error, {
    required bool Function(PullStands stands) done,
    required String unless,
  }) async {
    final PullStands now;
    try {
      now = await _readNow(pull.address);
    } on GitHubException {
      throw _refused(error, unless);
    }
    if (done(now)) return now;
    _took(pull, now);
    throw _refused(error, unless);
  }

  /// Posts [word] as your comment on [pull], before it's closed, unless it
  /// went already ([_went]). It's in the PR's Conversation at once, as your
  /// comment from there is ([_IssueGlances._said]).
  ///
  /// Throws [AgentException] `failed` when GitHub doesn't take it, or doesn't
  /// answer, and nothing is closed.
  Future<void> _comment(_ActedPull pull, String word) async {
    if (await _went(pull, word)) return;
    final words = _decisions._gitHubWordsOf(pull.projectId);
    ({Set<int> before, String body})? sent;
    try {
      final before = {
        for (final comment in await _commentsOf(pull))
          if (comment['id'] case final int id) id,
      };
      sent = (before: before, body: await words(word));
      // This one takes the place of any still waiting.
      _unanswered.resent(pull.key, (_) => true);
      final comment = await _decisions.github!.post(
        '${_issueOf(pull.address)}/comments',
        {'body': word},
        words: words,
      );
      await _said(pull, sent.body, comment);
    } on GitHubException catch (error) {
      if (sent != null && error.failure == GitHubFailure.unreachable) {
        _unanswered.lost(pull.key, sent);
      }
      throw _refused(error, 'nothing was closed');
    }
  }

  /// Whether [word] went to GitHub already, by this close clicked before
  /// ([_words]), one whose answer was lost looked for there first.
  ///
  /// Throws [AgentException] `failed` when GitHub can't be read, and nothing is
  /// closed.
  Future<bool> _went(_ActedPull pull, String word) async {
    try {
      final body = await _decisions._gitHubWordsOf(pull.projectId)(word);
      if (_words[pull.key] != body) {
        final me = (await _decisions.github!.login()).toLowerCase();
        await _unanswered.settle<Map<String, Object?>>(
          pull.key,
          find: (lost, wrote) async => [
            for (final comment in await _commentsOf(pull))
              if (comment['id'] case final int id
                  when !lost.before.contains(id) &&
                      !wrote.contains(id) &&
                      comment['body'] == lost.body &&
                      _PullGitHub._loginOf(comment['user'])?.toLowerCase() ==
                          me)
                comment,
          ].firstOrNull,
          wroteOf: (_, comment) => comment['id']! as int,
          confirmed: (lost, comment) => _said(pull, lost.body, comment),
        );
      }
      return _words[pull.key] == body;
    } on GitHubException catch (error) {
      throw _refused(error, 'nothing was closed');
    }
  }

  /// GitHub took [body], a close's word, as [comment], as its API gives one.
  Future<void> _said(_ActedPull pull, String body, Object? comment) async {
    _words[pull.key] = body;
    if (comment is! Map<String, Object?>) return;
    final (:owner, :repository, :number, url: _) = pull.address;
    await _reviews._glances._said((
      projectId: pull.projectId,
      repository: '$owner/$repository'.toLowerCase(),
      number: number,
    ), comment);
  }

  /// The comments of [pull]'s Conversation, as GitHub has them now.
  Future<List<Map<String, Object?>>> _commentsOf(_ActedPull pull) async => [
    ...(await _decisions.github!.readPages(
      '${_issueOf(pull.address)}/comments?per_page=100',
    )).items.whereType<Map<String, Object?>>(),
  ];

  /// Where REST has what a PR shares with issues.
  static String _issueOf(_PullAddress address) =>
      '/repos/${address.owner}/${address.repository}/issues/${address.number}';

  /// Takes [now], how [pull] stands as GitHub answers, as you [acted] on it or
  /// not: its row in each project of its repository and its reviews show it, and
  /// what waited of a close before it goes. Returns it.
  PullRequestStanding _took(
    _ActedPull pull,
    PullStands now, {
    bool acted = false,
  }) {
    final came = asks();
    _done[pull.key] = (came: came, stands: now);
    if (acted) {
      _words.remove(pull.key);
      _unanswered.resent(pull.key, (_) => true);
    }
    _reviews._known.stands(pull.address, now, asked: came);
    _reviews._lanes.stands(pull.address, now, acted: acted);
    _reviews._known.tell(pull.address);
    for (final row in [..._reviews._rows.values]) {
      if (row.source != ReviewSource.pr ||
          !ReviewService._samePull(row.url, pull.address)) {
        continue;
      }
      _keep(row.pageId, now.standing);
      // Its close, which its follow takes ([ReviewService._readHead]).
      if (acted) _reviews._moved(row.pageId);
    }
    // Whose move that makes it, where nothing else reads it.
    if (acted) _reviews._known.cameInFront();
    return now.standing;
  }

  static bool _isDone(PullRequestAct act, PullRequestState state) =>
      switch (act) {
        PullRequestAct.ready => state == PullRequestState.open,
        PullRequestAct.draft => state == PullRequestState.draft,
        PullRequestAct.close => state == PullRequestState.closed,
        PullRequestAct.reopen =>
          state == PullRequestState.open || state == PullRequestState.draft,
        PullRequestAct.ask || PullRequestAct.unknown => false,
      };

  /// Whether the review of each of [people] and [teams] is asked for as [now]
  /// stands, or, [any], of one of them.
  static bool _areAsked(
    PullStands now,
    List<String> people,
    List<String> teams, {
    bool any = false,
  }) {
    bool isAsked(String name, {required bool team}) =>
        now.standing.reviewers.any(
          (each) =>
              each.asked &&
              each.team == team &&
              each.name.toLowerCase() == name.toLowerCase(),
        );
    final asked = [
      for (final name in people) isAsked(name, team: false),
      for (final name in teams) isAsked(name, team: true),
    ];
    return any ? asked.contains(true) : !asked.contains(false);
  }

  /// Whether [name], a reviewer's as [PullRequestReviewer.name] has it, is a
  /// bot's, which GitHub asks apart; and its login as it asks it. Copilot is
  /// one by the name REST gives it.
  static bool _isBot(String name) =>
      name.endsWith('[bot]') || name == 'Copilot';

  static String _botOf(String name) =>
      name == 'Copilot' ? 'copilot-pull-request-reviewer[bot]' : name;

  /// What refuses [act] on [pull], which stands as [state] and GitHub doesn't
  /// let you do.
  static AgentException _notYours(
    _ActedPull pull,
    PullRequestState state,
    PullRequestAct act,
  ) {
    final number = '#${pull.address.number}';
    final why = switch ((state, act)) {
      (PullRequestState.merged, _) => '$number is merged',
      (PullRequestState.closed, PullRequestAct.ready) ||
      (PullRequestState.closed, PullRequestAct.draft) ||
      (PullRequestState.closed, PullRequestAct.ask) => '$number is closed',
      (_, PullRequestAct.ready || PullRequestAct.draft) =>
        'GitHub doesn\'t let your account change whether $number is a draft',
      (_, PullRequestAct.close) =>
        'GitHub doesn\'t let your account close $number',
      (_, PullRequestAct.reopen) =>
        'GitHub doesn\'t let your account open $number again',
      (_, PullRequestAct.ask) =>
        'GitHub doesn\'t let your account ask for a review of $number',
      (_, PullRequestAct.unknown) => '$number can\'t be changed so',
    };
    return refusal(AgentErrorKind.invalid, why, says: '$why.');
  }

  /// What says that GitHub answered an act of yours with nothing changed, and
  /// what stands [unless] it was done.
  static AgentException _notDone(String unless) {
    final stands = sentenceOf(unless);
    return refusal(
      AgentErrorKind.failed,
      'GitHub answered, and didn\'t do this. $stands',
      says: 'GitHub didn\'t do this. $stands',
    );
  }

  /// What says that GitHub refused, or didn't answer, by [error]: in its own
  /// words where it gave some, then what stands [unless] it had.
  static AgentException _refused(GitHubException error, String unless) {
    final stands = sentenceOf(unless);
    return refusal(
      AgentErrorKind.failed,
      '${error.message}. $stands',
      says: switch (error.said) {
        final said? => 'GitHub refused this: “${onOneLine(said)}” $stands',
        null => '${error.says} $stands',
      },
      at: error.until,
    );
  }
}

/// A PR you act on: where it is, its key ([_PullActs._keyOf]), and the project
/// you act on it from.
typedef _ActedPull = ({_PullAddress address, String key, int projectId});
