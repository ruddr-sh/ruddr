part of 'decision_service.dart';

/// What's known of each PR on GitHub, whoever read it (S1022; review.md, *A
/// PR's card in the chat says how it stands*): how it stands, the checks of its
/// last commit and whose move it is. Its reviews, their cards and their rows in
/// Work, and its row in its project's list say it from here, so that no two of
/// them say two things of one check.
///
/// **Three readers write here, and none asks what another was just told:**
/// - **A review open on a device** reads each check with its times
///   ([_PullChecks]), and the timeline, which says whose move it is
///   ([timelineRead]).
/// - **A list open on one** ([_PullLanes]) reads the counts of its PRs' checks,
///   and every part of one that moved.
/// - **The cards' own** ([_askOf]), of the PRs neither reads, and only while a
///   device shows the chat of a card, or its project's Work: one question a
///   repository, a project's or not, every [DecisionService.pullEvery], and at
///   once as either comes in front ([cameInFront]). It holds each PR's counts,
///   and the timeline of one that moved since whose move it is was read. What
///   else shows rides it (S1027): the issues that each PR closes, those of a
///   review a device looks at too, which no other reader asks with their cards
///   ([_KnownPull.isClosingDue]); and what else the chats in front are on
///   ([_ChatOns]), their PRs that no review here is of, the issues that none of
///   them closes, and what their agents' `gh` printed; and the issues that a list's
///   PRs close in this repository from another (S1034).
///
/// Each open review's own minute says the rest, whatever a device shows: how
/// its PR stands, its last commit, and when it last moved ([read]).
///
/// **Their answers cross,** so each says when GitHub was asked for it
/// ([_PullActs.asks]), as an act of yours does: of the PR's state, its checks
/// and its timeline, what's known is what was asked for last
/// ([_KnownPull._isLater]).
///
/// The cards' question spares GitHub's hour, as a list's do (S720): with a
/// fifth of it left, it waits for the next. What GitHub doesn't give, that or
/// out of reach, stands as it was last known.
final class _KnownPulls {
  _KnownPulls(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// What's known of each PR, by its key ([_PullActs._keyOf]).
  final _pulls = <String, _KnownPull>{};

  /// The reviews whose card, as it was kept, was taken for what's known of
  /// their PR as the server started, by their pages' ids.
  final _begun = <int>{};

  /// The open reviews whose PR merged or closed while your words on them wait
  /// for their agent, by their pages' ids.
  final _over = <int>{};

  /// What asks every [DecisionService.pullEvery], from the first [follows] on, and
  /// when it last did, or began.
  Timer? _ticks;
  late DateTime _ticked;

  /// The questions of each repository's PRs, one after another, and those that
  /// wait to be asked, each with the time after which a PR read since is left
  /// out of it.
  final _asks = KeyedSerial<String>('questions of the cards\' pull requests');
  final _queued = <String, DateTime>{};

  /// How many PRs' timelines a question holds at most, as a question of every
  /// part does: the others' come with the next.
  static const _timelinesAtOnce = pullPartsAtOnce;

  _KnownPull _at(_PullAddress address) =>
      _pulls[_PullActs._keyOf(address)] ??= _KnownPull();

  /// How review [row]'s PR stands, as its card and its row in Work say it: one
  /// that closed has how it did alone. An open one says that its PR merged or
  /// closed once it stays open for all that, as its agent opened it since, or
  /// your words on it wait: any other closes with it, and says both at once.
  /// Null for a review of none, or before any read.
  ReviewPull? of(Review row) {
    if (row.source != ReviewSource.pr) return null;
    if (row.closed case final how?) return _endedAs(how);
    final known = _pulls[_PullActs._keyOf(ReviewService._addressOf(row.url!)!)];
    final draft = known?.draft;
    if (known == null || draft == null) return row.card?.pull;
    if (known.over case final over?
        when _over.contains(row.pageId) ||
            (row.pullClosedAt?.isAtSameMomentAs(over.at) ?? false)) {
      return _endedAs(over.how);
    }
    return _openAs(known, draft: draft);
  }

  /// How the PR at [address] stands, whether it has a review here or not (S1027);
  /// null before any read.
  ReviewPull? standingOf(_PullAddress address) {
    final known = _pulls[_PullActs._keyOf(address)];
    return switch ((known?.over, known?.draft)) {
      (final over?, _) => _endedAs(over.how),
      (_, final draft?) => _openAs(known!, draft: draft),
      _ => null,
    };
  }

  static ReviewPull _openAs(_KnownPull known, {required bool draft}) {
    final checks = known.checks;
    final move = known.move;
    return ReviewPull(
      state: draft ? PullRequestState.draft : PullRequestState.open,
      checks: checks?.checks,
      runningChecks: checks == null ? null : checks.checks - checks.done,
      failedChecks: checks?.failed,
      cancelledChecks: checks?.cancelled,
      failingCheck: checks?.failing,
      move: move?.words,
      onYou: move?.onYou ?? false,
      approved: move != null && saysApproved(move.words),
    );
  }

  static ReviewPull _endedAs(ReviewClose how) => ReviewPull(
    state: how == ReviewClose.merged
        ? PullRequestState.merged
        : PullRequestState.closed,
    onYou: false,
    approved: false,
  );

  // ---- What each reader found.

  // Each tells nothing by itself: who read it does, once its own part of it is
  // in ([tell]).

  /// [pull], as GitHub gave it: how it stands, its last commit, whose checks
  /// aren't known yet when it's a new one, and when it last moved. With [row],
  /// the review it was read for, what its card said before the server started
  /// stands until it's read again.
  void read(_Pull pull, {Review? row}) {
    if (row != null && _begun.add(row.pageId)) {
      _at(pull.address).beginAs(row.card);
    }
    _sees(
      pull.address,
      asked: pull.asked,
      at: pull.updatedAt,
      head: pull.headSha,
      draft: pull.draft,
      over: (pull.closed,),
      title: pull.title,
      from: switch (pull.byYou) {
        final isYours? => (headBranch: pull.headBranch, isYours: isYours),
        null => null,
      },
    );
  }

  /// The PR at [address] stands so, as GitHub was [asked] for it then
  /// ([_KnownPull.sees]), but where that says how it stood before what you did
  /// to it ([_PullActs._actedSince]).
  void _sees(
    _PullAddress address, {
    required int asked,
    required String? at,
    String? head,
    bool? draft,
    (_PullClose?,)? over,
    String? title,
    _Written? from,
  }) {
    if (_reviews._acts._actedSince(address, asked: asked, at: at) != null) {
      return;
    }
    _at(address).sees(
      asked: asked,
      at: at,
      head: head,
      draft: draft,
      over: over,
      title: title,
      from: from,
    );
  }

  /// Review [pageId] was read with its PR ([read]), which [stays] open though
  /// that merged or closed, or not: what moved of the PR is told.
  void stood(int pageId, _PullAddress address, {required bool stays}) {
    stays ? _over.add(pageId) : _over.remove(pageId);
    tell(address);
  }

  /// The PR at [address] [stands] so, as your act on it was answered, or as
  /// GitHub was [asked] for it with its review's threads. A draft is on nobody
  /// from then on, and one made ready on whoever it was.
  void stands(_PullAddress address, PullStands stands, {required int asked}) {
    final state = stands.standing.state;
    if (state == PullRequestState.unknown) return;
    _sees(
      address,
      asked: asked,
      at: stands.updatedAt,
      draft: state == PullRequestState.draft,
      over: (
        switch ((state, stands.closedAt)) {
          (PullRequestState.merged, final at?) => (
            how: ReviewClose.merged,
            at: at,
          ),
          (PullRequestState.closed, final at?) => (
            how: ReviewClose.closed,
            at: at,
          ),
          _ => null,
        },
      ),
    );
  }

  /// The checks of [head], the last commit of the PR at [address], are [checks],
  /// as GitHub was [asked] for them then. Whether that's what's known of them
  /// from then on: not, where someone asked for them since, or the PR has
  /// another commit.
  bool checksRead(
    _PullAddress address,
    String head,
    PullChecks checks, {
    required int asked,
  }) {
    final known = _pulls[_PullActs._keyOf(address)];
    // One nobody reads but its list.
    if (known?.head == null) return true;
    return known!.head == head &&
        known.takeChecks(checks, asked: asked, at: _decisions._now());
  }

  /// As [checksRead], of each PR of [repository], as `owner/name`, whose last
  /// commit is [head], told where it did.
  void headRead(
    String repository,
    String head,
    PullChecks checks, {
    required int asked,
  }) {
    final its = '${repository.toLowerCase()}#';
    for (final MapEntry(:key, value: known) in [..._pulls.entries]) {
      if (known.head != head || !key.startsWith(its)) continue;
      final number = int.parse(key.substring(its.length));
      final address = _PullLanes._addressOf(repository, number);
      if (checksRead(address, head, checks, asked: asked)) tell(address);
    }
  }

  /// Review [pageId]'s PR's [timeline] was read after [pull], as GitHub was
  /// [asked] for it then, for [login], you: whose move it is, told where either
  /// moved since that was last read.
  Future<void> timelineRead(
    int pageId,
    _Pull pull,
    GitHubPages timeline, {
    required int asked,
    required String login,
  }) async {
    final known = _at(pull.address);
    final page = _reviews._pages._rows[pageId];
    if (page == null || known.isMoveOf(pull.updatedAt) && !timeline.changed) {
      return;
    }
    final PullYou you;
    try {
      you = await _reviews._lanes.youAs(page.projectId, login);
    } on Object catch (error) {
      // Its review reads on.
      _decisions._log.couldNot('tell whose move ${pull.address.url} is', error);
      return;
    }
    known.takeMove(
      moveOf(
        author: pull.description.who ?? 'ghost',
        events: eventsOf(timeline.items),
        you: you,
        requested: pull.people,
        teams: pull.teams,
        head: pull.headSha,
        draft: false,
      ),
      asked: asked,
      at: pull.updatedAt,
    );
    tell(pull.address);
  }

  /// [pull], an open PR of a list's, as GitHub was [asked] then for every part
  /// of it: how it stands, and, where the list was given them, the issues it's
  /// [closing] ([closingOf]), its [checks] and whose [move] it is once it's no
  /// draft. The list reads the cards of its own repository's issues alone: one of
  /// another is asked with the cards' next question ([_PullCloses.due]).
  void listed(
    PullCopy pull, {
    required int asked,
    required List<({String repository, int number, Map<String, Object?> card})>?
    closing,
    required PullChecks? checks,
    required PullMove? move,
  }) {
    final address = _PullLanes._addressOf(pull.repository, pull.number);
    _sees(
      address,
      asked: asked,
      at: pull.updatedAt,
      head: pull.head,
      draft: pull.draft,
      title: pull.title,
      from: _WorkRows.writtenAs(pull),
    );
    if (closing != null) {
      _at(address).takeClosing(
        [
          for (final (:repository, :number, card: _) in closing)
            (repository: repository, number: number),
        ],
        asked: asked,
        at: _decisions._now(),
        moved: pull.updatedAt,
        isWhole: closing.every(
          (issue) => issue.repository.toLowerCase() == pull.repository,
        ),
        hasOpen: true,
      );
    }
    if (checks != null) checksRead(address, pull.head, checks, asked: asked);
    // As no one's, it says nothing of whose move it is to you.
    if (move != null && pull.readAs != null) {
      _at(address).takeMove(move, asked: asked, at: pull.updatedAt);
    }
  }

  /// [pull], as its list holds it, from before the server started where nobody
  /// read it since: whose move it is, unless it moved since then, or was a
  /// draft, whose words alone it kept.
  void _held(PullCopy pull) {
    final known = _at(_PullLanes._addressOf(pull.repository, pull.number));
    if (pull.readAs == null ||
        pull.draft ||
        pull.updatedAt != known.updatedAt) {
      return;
    }
    known.takeMove(
      _PullLanes._moveOn(pull),
      asked: _KnownPull.keptBefore,
      at: pull.updatedAt,
    );
  }

  /// Puts what's known of [pull], a list's, in it, as someone asked GitHub since
  /// the server started: its checks, whose move it is, and the issues it closes
  /// ([_PullCloses.putIn]; S1034). Returns whether that moved it.
  bool putIn(PullCopy pull) {
    final known = _pulls['${pull.repository}#${pull.number}'.toLowerCase()];
    var moved = _reviews._closes.putIn(pull, known?.closing);
    if (known == null) return moved;
    if (known.checks case final checks?
        when known.checksAsked > _KnownPull.keptBefore &&
            known.head == pull.head &&
            _PullLanes._ciOf(pull) != checks) {
      _PullLanes._takeChecks(pull, checks);
      moved = true;
    }
    if (known.moveOf(draft: pull.draft) case final move?
        when known.moveAsked > _KnownPull.keptBefore &&
            _PullLanes._moveOn(pull) != move) {
      pull
        ..move = move.words
        ..onYou = move.onYou
        ..requestedAgain = move.requestedAgain;
      moved = true;
    }
    return moved;
  }

  /// What's known of the PR at [address] moved, or may have: its reviews' cards
  /// and rows in Work, and its rows in its projects' lists, are told where it
  /// did.
  void tell(_PullAddress address) {
    if (_reviews._closed) return;
    for (final row in _reviewsOf(address)) {
      _reviews._cardSays.tell(row.pageId);
    }
    _reviews._lanes.knownMoved(address);
    _reviews._ons.moved();
  }

  /// The open reviews of the PR at [address].
  List<Review> _reviewsOf(_PullAddress address) => [
    for (final row in _reviews._rows.values)
      if (row.source == ReviewSource.pr &&
          row.closed == null &&
          ReviewService._samePull(row.url, address))
        row,
  ];

  /// Whether the checks of [held], a review's of the PR at [address], are
  /// counted as they're known now: another reader read them since otherwise.
  bool areStill(_PullAddress address, ReviewChecks held) {
    final known = _pulls[_PullActs._keyOf(address)];
    final checks = known?.checks;
    return checks == null ||
        known!.head != held.head ||
        checks == checksOf(held.rows);
  }

  /// What's known of the PR at [address]; null for nothing.
  _KnownPull? knownOf(_PullAddress address) =>
      _pulls[_PullActs._keyOf(address)];

  /// Whether GitHub is to be asked for the issues that the PR at [address] closes,
  /// where that shows; and whether it ever was, answering or not, since the server
  /// started.
  bool isClosingDue(_PullAddress address) =>
      knownOf(address)?.isClosingDue(_decisions._now()) ?? true;

  bool wasClosingAsked(_PullAddress address) =>
      knownOf(address)?.wasClosingAsked ?? false;

  /// Whether the cards' question just read the checks of [head], the PR at
  /// [address]'s: a list that opens needn't.
  bool justAsked(_PullAddress address, String head) {
    final known = _pulls[_PullActs._keyOf(address)];
    return known != null &&
        known.head == head &&
        known.byCards &&
        !_decisions._isDue(known.checkedAt);
  }

  /// The PR at [address] left its project's list: nothing is held of it, unless
  /// a review of it is open, or a chat in front is on it.
  void left(_PullAddress address) {
    _reviews._ons.left(address);
    if (_reviewsOf(address).isEmpty && !_reviews._ons.holds(address)) {
      _pulls.remove(_PullActs._keyOf(address));
    }
  }

  // ---- The cards' own question.

  /// A PR's review is followed, a chat is in front, or a PR of a list open on a
  /// device closes an issue of another repository (S1034): what shows them is kept
  /// up from now on.
  void follows() {
    if (_reviews._closed || _decisions.github == null || _ticks != null) return;
    _ticked = _decisions._now();
    // What was read since the tick before is left to the next: its own
    // question's PRs are of that tick, so they're asked at each.
    _ticks = Timer.periodic(_decisions.pullEvery, (_) {
      final before = _ticked;
      _ask(since: before, at: _ticked = _decisions._now());
    });
  }

  /// A device shows a chat, or a project's Work, that it didn't: the PRs of
  /// their cards that nobody read within [DecisionService.pullEvery] are asked
  /// now.
  void cameInFront() {
    final now = _decisions._now();
    _ask(since: now.subtract(_decisions.pullEvery), at: now);
  }

  /// Asks each repository's PRs whose cards are in front of a device but those
  /// read [since], as of [at], after the question under way of the same
  /// repository, once for all asked meanwhile.
  void _ask({required DateTime since, required DateTime at}) {
    if (_reviews._closed || _decisions.github == null) return;
    for (final repository in _inFront().keys) {
      final waiting = _queued[repository];
      if (waiting == null || since.isAfter(waiting)) {
        _queued[repository] = since;
      }
      if (waiting != null) continue;
      unawaited(
        _asks.run(repository, () async {
          final since = _queued.remove(repository)!;
          if (_reviews._closed) return;
          try {
            await _askOf(repository, since: since, at: at);
          } on GitHubException catch (error) {
            _decisions._log(
              'the reviews\' PRs in $repository: not read now: $error',
            );
          } on Object catch (error) {
            _decisions._log(
              'the reviews\' PRs in $repository: not read: $error',
            );
          }
        }),
      );
    }
  }

  /// The PRs whose reviews' cards, or rows in Work, a device has in front of it
  /// now, those whose review it looks at, and those a chat in front is on (S1027),
  /// by their repository, as `owner/name`, and their number, each with the project
  /// of one of those reviews or chats, null for a chat of none; and a repository with
  /// none, where something else that a chat is on is of it, or an issue that a PR of
  /// a list open on a device closes from another repository (S1034).
  /// A review no chat holds has neither card nor row (S567).
  Map<String, Map<int, int?>> _inFront() {
    final shown = {...?_decisions.chatsShown?.call()};
    final found = <String, Map<int, int?>>{};
    for (final row in _reviews._rows.values) {
      if (row.source != ReviewSource.pr) continue;
      // One closed today with its PR has its row there still, and GitHub closes
      // what it closes after it.
      if (row.closed != null && !_reviews._ons._endedToday(row)) continue;
      final page = _reviews._pages._rows[row.pageId];
      if (page == null ||
          page.droppedAt != null ||
          !shown.contains(page.holder) &&
              !_reviews._work.shows(row.pageId) &&
              !_reviews._checks._looksAt(row.pageId)) {
        continue;
      }
      final (:owner, :repository, :number, url: _) = ReviewService._addressOf(
        row.url!,
      )!;
      (found['$owner/$repository'.toLowerCase()] ??= {})[number] =
          page.projectId;
    }
    _reviews._ons.addTo(found);
    for (final repository in {
      ..._reviews._ons.repositories,
      ..._reviews._closes.repositories,
    }) {
      found[repository] ??= {};
    }
    return found;
  }

  /// Whether a device has a review of the PR at [address] open, or its
  /// project's list: that one reads it.
  bool _isRead(_PullAddress address) =>
      _reviewsOf(address).any((row) => _reviews._isFollowed(row.pageId)) ||
      _reviews._lanes.reads(address);

  /// Asks GitHub of [repository]'s PRs in front of a device that no other
  /// reader reads, as of [at]: the counts of each one's checks, those read
  /// [since] left out; and whose move each is that moved since that was read.
  /// Each is told once with both. And in the same question (S1027), of what shows
  /// besides: the issues that each PR closes, whoever reads it; what the chats in
  /// front are on by no PR; and the issues here that a list's PRs close from another
  /// repository.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<void> _askOf(
    String repository, {
    required DateTime since,
    required DateTime at,
  }) async {
    final projectOf = _inFront()[repository] ?? const {};
    final cards = <int>{};
    final closing = <int>{};
    for (final number in projectOf.keys) {
      final address = _PullLanes._addressOf(repository, number);
      _reviews._lanes.copiesOf(address).forEach(_held);
      tell(address);
      final known = _at(address);
      if (known.isClosingDue(at)) closing.add(number);
      if (_isRead(address)) continue;
      // Nothing moves one that merged but what it closes.
      if (known.over?.how == ReviewClose.merged && known.title != null) {
        continue;
      }
      if (known.isMoveDue || !(known.checkedAt?.isAfter(since) ?? false)) {
        cards.add(number);
      }
    }
    final issues = {..._reviews._closes.due(repository, at: at)};
    final waiting = _reviews._ons.waitingIn(repository);
    if (cards.isEmpty &&
        closing.isEmpty &&
        issues.isEmpty &&
        !_reviews._ons.isWaitingDue(repository, at: at)) {
      return;
    }
    // What a chat's `gh` printed goes with any question of its repository, whole, so
    // that one it opened comes with how it stands.
    cards.addAll(waiting.pulls);
    closing.addAll(waiting.pulls);
    issues
      ..addAll(waiting.issues)
      ..removeAll(cards)
      ..removeAll(closing);
    for (final number in closing) {
      _at(_PullLanes._addressOf(repository, number)).asksClosing(at);
    }
    try {
      await _askFor(
        repository,
        cards: cards,
        closing: closing,
        issues: issues,
        printed: waiting.pulls,
        projectOf: projectOf,
        at: at,
      );
    } finally {
      _reviews._closes.askedFor(repository, issues, at: at);
      _reviews._ons.askedFor(
        repository,
        {...cards, ...closing, ...issues},
        at: at,
      );
    }
  }

  /// [_askOf]'s question of [repository]: of its PRs [cards], each with a project of
  /// [projectOf], those [printed] among them; of the issues that its PRs [closing]
  /// close; and of its [issues].
  Future<void> _askFor(
    String repository, {
    required Set<int> cards,
    required Set<int> closing,
    required Set<int> issues,
    required Set<int> printed,
    required Map<int, int?> projectOf,
    required DateTime at,
  }) async {
    final lanes = _reviews._lanes;
    final github = _PullReads(_decisions.github!, repository, GitHubCalls());
    final login = await github.login();
    final asker = (
      whose: 'the reviews\' PRs in $repository',
      goesOn: () => !_reviews._closed,
    );
    var asked = 0;
    var timed = const <int>{};
    var bare = const <int>{};
    await lanes._askEach(
      asker,
      github,
      // GitHub numbers a repository's PRs and issues together.
      [
        ...{...cards, ...closing, ...issues},
      ],
      atOnce: pullChecksAtOnce,
      question: (some) {
        asked = _reviews._acts.asks();
        final its = some.where(cards.contains);
        timed = {
          ...its
              .where(
                (number) =>
                    switch (_at(_PullLanes._addressOf(repository, number))) {
                      final known => known.over == null && known.isMoveDue,
                    },
              )
              .take(_timelinesAtOnce),
        };
        bare = {
          for (final number in its)
            if (printed.contains(number) ||
                _isBare(_PullLanes._addressOf(repository, number)))
              number,
        };
        return pullCardsQuery(
          its,
          timed: timed,
          bare: bare,
          closing: {...some.where(closing.contains)},
          issues: some.where(issues.contains),
        );
      },
      take: (some, data) async {
        for (final number in some.where(issues.contains)) {
          final issue = foundIn(data, 'i$number');
          _reviews._closes.issueRead(repository, number, issue, at: at);
          _reviews._ons.answered(repository, number, issue);
        }
        for (final number in bare) {
          final pull = foundIn(data, 'p$number');
          _takeBare(
            _PullLanes._addressOf(repository, number),
            pull,
            asked: asked,
            at: at,
          );
          _reviews._ons.answered(repository, number, pull);
        }
        for (final number in some.where(closing.contains)) {
          await _takeClosing(
            _PullLanes._addressOf(repository, number),
            foundIn(data, 'p$number'),
            asked: asked,
            at: at,
          );
        }
        // One closed since is its review's own minute's to say.
        final open = {
          for (final number in some.where(cards.contains))
            if (foundIn(data, 'p$number') case final pull?
                when isOpenPull(pull))
              number: pull,
        };
        final counted = {
          for (final MapEntry(key: number, value: pull) in open.entries)
            number: countedChecksOf(pull),
        };
        bool namesNew(int number) {
          final counts = counted[number]!;
          final known = _at(_PullLanes._addressOf(repository, number));
          return _PullLanes._namesOne(counts) &&
              (known.head != open[number]!['headRefOid'] ||
                  known.checks?.failing == null ||
                  _PullLanes._countsIn(known.checks!) != counts);
        }

        final failures = await lanes._failuresOf(asker, github, [
          for (final MapEntry(key: number, value: pull) in open.entries)
            if (namesNew(number)) '${pull['headRefOid']}',
        ]);
        for (final MapEntry(key: number, value: pull) in open.entries) {
          await _take(
            _PullLanes._addressOf(repository, number),
            pull,
            counted[number]!,
            asked: asked,
            readAt: at,
            failures: failures,
            move: timed.contains(number)
                ? await _moveIn(
                    github,
                    pull,
                    you: await lanes.youAs(projectOf[number], login),
                  )
                : null,
          );
        }
        return true;
      },
    );
  }

  /// Whether the cards' question asks what the PR at [address] is called, and how
  /// it ended: no open review here is of it, whose own minute says so, or none was
  /// read since the server started.
  bool _isBare(_PullAddress address) =>
      _at(address).title == null || _reviewsOf(address).isEmpty;

  /// Takes the issues that [pull], the PR at [address], closes, as GitHub was
  /// [asked] for them then, as of [at], each with its card, which stands wherever it
  /// shows. As they were for one GitHub gave none of.
  Future<void> _takeClosing(
    _PullAddress address,
    Map<String, Object?>? pull, {
    required int asked,
    required DateTime at,
  }) async {
    final closing = pull == null ? null : closingOf(pull);
    if (closing == null) return;
    for (final (:repository, :number, :card) in closing) {
      _reviews._closes.issueRead(repository, number, card, at: at);
    }
    _at(address).takeClosing(
      [
        for (final (:repository, :number, card: _) in closing)
          (repository: repository, number: number),
      ],
      asked: asked,
      at: at,
      moved: pull!['updatedAt'] as String?,
      isWhole: true,
      hasOpen: closing.any((issue) => issue.card['state'] == 'OPEN'),
    );
    await _reviews._closes.again(address);
  }

  /// Takes what the cards' question gave of [pull] beside its checks, the PR at
  /// [address], [asked] then, as of [at]: its title, and, once it ended, how and
  /// when. Null for one GitHub doesn't find, which is asked
  /// again a minute later, as any.
  void _takeBare(
    _PullAddress address,
    Map<String, Object?>? pull, {
    required int asked,
    required DateTime at,
  }) {
    if (pull == null) {
      _at(address).checkedAt = at;
      return;
    }
    _sees(
      address,
      asked: asked,
      at: pull['updatedAt'] as String?,
      draft: pull['isDraft'] as bool?,
      over: switch (closedAtIn(pull)) {
        _ when isOpenPull(pull) => (null,),
        final closedAt? => (
          (
            how: pull['state'] == 'MERGED'
                ? ReviewClose.merged
                : ReviewClose.closed,
            at: closedAt,
          ),
        ),
        null => null,
      },
      title: pull['title'] as String?,
    );
    final known = _at(address);
    // Its checks move no more.
    if (known.over != null) known.checkedAt = at;
  }

  /// Takes [pull], the PR at [address] as the cards' question was answered,
  /// [asked] then, as of [readAt]: its checks, [counts], the first that failed as
  /// [failures] name it by its commit, none where GitHub didn't give it, and they
  /// stand as they were; and its [move], where that was asked.
  Future<void> _take(
    _PullAddress address,
    Map<String, Object?> pull,
    CountedChecks counts, {
    required int asked,
    required DateTime readAt,
    required Map<String, String?> failures,
    required PullMove? move,
  }) async {
    final known = _at(address);
    final head = '${pull['headRefOid']}';
    final at = pull['updatedAt'] as String?;
    _sees(
      address,
      asked: asked,
      at: at,
      head: head,
      draft: pull['isDraft'] as bool?,
    );
    if (known.head == head) {
      final names = _PullLanes._namesOne(counts);
      final held = known.checks;
      final stands = held != null && _PullLanes._countsIn(held) == counts;
      if (!names || failures.containsKey(head) || stands) {
        known.takeChecks(
          (
            checks: counts.checks,
            done: counts.done,
            failed: counts.failed,
            cancelled: counts.cancelled,
            failing: names ? failures[head] ?? held?.failing : null,
          ),
          asked: asked,
          at: readAt,
          byCards: true,
        );
      }
    }
    if (move != null) known.takeMove(move, asked: asked, at: at);
    tell(address);
  }

  /// Whose move [pull] is to [you] once it's no draft, as the cards' question
  /// gives its timeline; by REST for one with more events than that holds.
  Future<PullMove> _moveIn(
    _PullReads github,
    Map<String, Object?> pull, {
    required PullYou you,
  }) async {
    final last = timelineOf(pull);
    final item = listedPullOf(pull);
    return moveOf(
      author: switch (item['user']) {
        {'login': final String login} => login,
        _ => 'ghost',
      },
      events: eventsOf(
        last.whole
            ? last.events
            : (await github.readPages(
                'issues/${item['number']}/timeline?per_page=100',
              )).items,
      ),
      you: you,
      requested: _PullLanes._peopleAsked(item),
      teams: _PullLanes._teamsAsked(item),
      head: '${pull['headRefOid']}',
      draft: false,
    );
  }

  /// The questions under way, waited for as the reviews close; none is asked
  /// from then on.
  Future<void> close() async {
    _ticks?.cancel();
    await _asks.idle;
  }
}

/// What's known of one PR ([_KnownPulls]), each part as whoever asked GitHub for
/// it last was given it ([_isLater]).
final class _KnownPull {
  /// Which ask a part that a card or a list kept from before the server started
  /// goes by: before any of [_PullActs.asks].
  static const keptBefore = 0;

  /// Whether a part [asked] for then takes the place of the one held, [held]
  /// its ask: the readers' answers cross, and the last asked for says what is.
  static bool _isLater(int asked, int held) => asked >= held;

  /// Which ask of GitHub said how it stands: the four below.
  int _standsAsked = keptBefore;

  /// When GitHub says it last moved, its `updated_at` as it writes it.
  String? updatedAt;

  /// Whether it's a draft; null before a read said.
  bool? draft;

  /// How it merged or closed, and when; null while it's open.
  _PullClose? over;

  /// Its last commit.
  String? head;

  /// What it's called (S1027); null before a read said.
  String? title;

  /// The issues it closes, as GitHub lists them (S1027), null before a read said,
  /// and which ask did.
  List<_Address>? closing;
  int _closingAsked = keptBefore;

  /// When GitHub was last asked for them with their cards, answering or not, and how
  /// the PR stood then: when it had last moved, null where that wasn't known, and
  /// whether it had ended.
  ({DateTime at, String? moved, bool ended})? _closingTried;

  /// Whether they were read since it merged, none of them open: they stand so.
  var _closingStands = false;

  /// Who wrote it, by its branch (S1027; [_WorkRows.writersOf]); null before a
  /// read said.
  _Written? from;

  /// The checks of [head], null while they aren't known, and which ask said
  /// them; when they were last read, by this computer's clock; and whether the
  /// cards' question read them then.
  PullChecks? checks;
  int checksAsked = keptBefore;
  DateTime? checkedAt;
  var byCards = false;

  /// Whose move it is once it's no draft, which ask said it, and the [updatedAt]
  /// that was read at, null for one kept from before the server started.
  PullMove? _move;
  int moveAsked = keptBefore;
  String? _moveAt;

  /// Whose move it is as it stands.
  PullMove? get move => moveOf(draft: draft ?? false);

  /// Whose move it is as a [draft], which is on nobody, or as none.
  PullMove? moveOf({required bool draft}) => switch (_move) {
    final move? when draft => onNobody(move),
    final move => move,
  };

  /// Whether whose move it is was read as it last moved [at].
  bool isMoveOf(String? at) => _moveAt != null && _moveAt == at;

  /// Whether it moved since whose move it is was read. GitHub writes each time
  /// in UTC, to the second: they compare as they're written.
  bool get isMoveDue => switch ((_moveAt, updatedAt)) {
    (final read?, final moved?) => read.compareTo(moved) < 0,
    (final read, _) => read == null,
  };

  bool get wasClosingAsked => _closingTried != null;

  /// Whether the issues it closes are to be asked for as of [now], where they show:
  /// nobody did, or did [_PullCloses._again] ago; or it moved since, as an edit of
  /// its description moves it, or merged, which closes them.
  bool isClosingDue(DateTime now) => switch (_closingTried) {
    null => true,
    _ when _closingStands => false,
    (:final at, :final moved, :final ended) =>
      moved != null && moved != updatedAt ||
          ended != (over != null) ||
          !at.isAfter(now.subtract(_PullCloses._again)),
  };

  /// GitHub is asked for the issues it closes, [at] a time of this computer's.
  void asksClosing(DateTime at) =>
      _closingTried = (at: at, moved: updatedAt, ended: over != null);

  /// GitHub was [asked] for the issues it closes then, [at] a time of this
  /// computer's, and gave [closing], as it had last [moved]. Each came with its card
  /// where [isWhole]: else they're asked for again. [hasOpen] says whether one is
  /// still open.
  void takeClosing(
    List<_Address> closing, {
    required int asked,
    required DateTime at,
    required String? moved,
    required bool isWhole,
    required bool hasOpen,
  }) {
    if (!_isLater(asked, _closingAsked)) return;
    _closingAsked = asked;
    this.closing = closing;
    // GitHub closes them a moment after the merge: those that it gave open as it
    // told of one are asked for once more.
    final ended = over != null && (!hasOpen || (_closingTried?.ended ?? false));
    _closingTried = isWhole ? (at: at, moved: moved, ended: ended) : null;
    _closingStands = over?.how == ReviewClose.merged && !hasOpen;
  }

  /// Takes what [card], a review's of it kept before the server started, said:
  /// its checks, unless a new commit came since, and whose move it was.
  void beginAs(ChatReview? card) {
    final pull = card?.pull;
    if (card == null || pull == null) return;
    if (pull.checks case final count? when checks == null) {
      head ??= card.head;
      if (head == card.head) {
        checks = (
          checks: count,
          done: count - (pull.runningChecks ?? 0),
          failed: pull.failedChecks ?? 0,
          cancelled: pull.cancelledChecks ?? 0,
          failing: pull.failingCheck,
        );
      }
    }
    if (pull.move case final words? when _move == null) {
      _move = (words: words, onYou: pull.onYou, requestedAgain: false);
    }
  }

  /// GitHub was [asked] for it then, and gave it as it last moved [at]: its last
  /// commit, whether it's a draft, how it merged or closed, null in [over] for one
  /// open, its [title], and who it's [from]; each left out where that read didn't
  /// say.
  void sees({
    required int asked,
    required String? at,
    String? head,
    bool? draft,
    (_PullClose?,)? over,
    String? title,
    _Written? from,
  }) {
    if (!_isLater(asked, _standsAsked)) return;
    _standsAsked = asked;
    updatedAt = at ?? updatedAt;
    this.draft = draft ?? this.draft;
    this.title = title ?? this.title;
    this.from = from ?? this.from;
    if (over != null) this.over = over.$1;
    if (head != null && head != this.head) {
      // A new commit's checks aren't the one before it's.
      checks = null;
      checksAsked = keptBefore;
      checkedAt = null;
      this.head = head;
    }
  }

  /// GitHub was [asked] for its checks then, and gave them [at] a time of this
  /// computer's. Returns whether they're what's known from then on.
  bool takeChecks(
    PullChecks read, {
    required int asked,
    required DateTime at,
    bool byCards = false,
  }) {
    if (!_isLater(asked, checksAsked)) return false;
    checks = read;
    checksAsked = asked;
    checkedAt = at;
    this.byCards = byCards;
    return true;
  }

  /// GitHub was [asked] for its timeline then, as it last moved [at], which says
  /// whose move it is once it's no draft.
  void takeMove(PullMove read, {required int asked, required String? at}) {
    if (!_isLater(asked, moveAsked)) return;
    _move = read;
    moveAsked = asked;
    _moveAt = at;
  }
}
