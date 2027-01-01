part of 'decision_service.dart';

/// What's known of an issue: its [card] as GitHub had it [at] a time, null for a
/// PR's number, or one that's none's, and when it [closedAt], where that was
/// asked; and whether it [closed] since, as the copy of the open issues, read
/// later, no longer holds it. That says nothing else of it, so [at] stays when its
/// card was read.
typedef _KnownIssue = ({
  DateTime at,
  PullRequestIssue? card,
  DateTime? closedAt,
  bool closed,
});

/// A PR or an issue by its repository, as `owner/name`, and its number.
typedef _Address = ({String repository, int number});

/// The issues that PRs close (S980; github.md, *Pull requests, Collaborators*),
/// read in this one place for all that show them (S1027): a PR's review, its row in
/// Code's Work, and the chats that are on it, with the issues they're on besides.
/// Each has its badge as the PR's row shows it ([PullRequestRow.closes]), by the
/// same rule ([_PullLanes._cardOf]), and its own repository, which may be another
/// than the PR's.
///
/// **Which they are** is what GitHub says that the PR closes ([closingOf]), those
/// linked by hand among them, as last read ([_KnownPull.closing]): nothing here reads
/// a description for them. Before one read, as after a restart, or with GitHub out of
/// reach, it's what the PR's row had ([closingIn]). Its row takes them from here too
/// ([putIn]; S1034), so it says those that everything else does.
///
/// **What each is now** is the latest of what's known of it ([_latestOf]): its
/// card, as it came with its PR; the PR's row; and the copy of its repository's open
/// issues, which one that closes leaves. The last two move while a device looks at
/// the project's PRs or its issues, and each read of them tells what shows them what
/// moved ([copyRead]), with no call to GitHub.
///
/// **GitHub is asked** in the cards' question alone ([_KnownPulls]), each once for
/// all that show it: for those of a PR that shows, with their cards, as it does and
/// then every [_again], or as it moves ([_KnownPull.isClosingDue]); and for an issue
/// that a chat in front is on by no PR, or that a list's PR closes in another
/// repository, whose cards the list's own questions don't have ([due]).
final class _PullCloses {
  _PullCloses(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// How long what's known of an issue stands before GitHub is asked: a badge
  /// that says open some minutes late misleads nobody.
  static const _again = Duration(minutes: 5);

  /// The latest known of each issue, by its [gitHubKey]: what GitHub answered here
  /// among it.
  final _issues = <String, _KnownIssue>{};

  /// When GitHub was last asked for each issue, answering or not, by its
  /// [gitHubKey].
  final _tried = <String, DateTime>{};

  /// Each PR's issues, as last read, as GitHub lists them, by the PR's [gitHubKey].
  final _named = <String, List<_Address>>{};

  /// Each PR's issues' badges, as last told, by the PR's [gitHubKey].
  final _held = <String, List<PullRequestIssue>>{};

  /// Each review's reads, one after another, by its page's id.
  final _reads = KeyedSerial<int>('reads of the issues a PR closes');

  /// The reviews whose read waits to start, by their pages' ids.
  final _queued = <int>{};

  /// The issues the PR at [address] closes, as last known; null before any were.
  List<PullRequestIssue>? readOf(_PullAddress address) =>
      _held[_PullActs._keyOf(address)];

  /// Those of review [pageId]'s PR's issues that are its own repository's, and
  /// those of another ([ReviewEvent.closesElsewhere]); null before any were known.
  List<PullRequestIssue>? ownOf(int pageId) => _ofReview(
    pageId,
  )?.where((issue) => issue.repository == null).toList();

  List<PullRequestIssue>? elsewhereOf(int pageId) => _ofReview(
    pageId,
  )?.where((issue) => issue.repository != null).toList();

  List<PullRequestIssue>? _ofReview(int pageId) =>
      switch (_addressOf(_reviews._rows[pageId])) {
        final address? => readOf(address),
        null => null,
      };

  /// What's known now of issue [number] of [repository]; null for nothing.
  _KnownIssue? issueOf(_Address issue) =>
      _issues[gitHubKey(issue.repository, issue.number)];

  /// Whether GitHub was asked for the issue of [key], or there's none to ask.
  bool wasAsked(String key) =>
      _decisions.github == null || _tried.containsKey(key);

  /// Takes what the server knows of review [pageId]'s issues, once, for its
  /// first snapshot, asking GitHub nothing. Never throws.
  Future<void> known(int pageId) async {
    final address = _addressOf(_reviews._rows[pageId]);
    if (address != null && readOf(address) == null) await again(address);
  }

  /// Takes what the server knows now of the issues that the PR at [address]
  /// closes, asking GitHub nothing. Never throws.
  Future<void> again(_PullAddress address) async {
    if (_reviews._closed) return;
    try {
      _keep(address, await _namedBy(address));
    } on Object catch (error) {
      _decisions._log('${address.url}: the issues it closes not read: $error');
    }
  }

  /// Takes what the server knows now of [issues], which a chat is on by no PR of
  /// its, asking GitHub nothing. Those of [opened], by their [gitHubKey]s, were
  /// open as the chat came to them: one of which nothing else is known closed, once
  /// a copy was read that doesn't hold it.
  Future<void> readAll(
    Iterable<_Address> issues, {
    required Set<String> opened,
  }) async {
    for (final MapEntry(key: repository, value: numbers) in _byRepository(
      issues,
    ).entries) {
      final copy = await _reviews._issueLists.openIn(repository, numbers);
      for (final number in numbers) {
        final key = gitHubKey(repository, number);
        final latest = _latestOf(
          number,
          _issues[key],
          open: copy.open[number],
          openAt: copy.at,
        );
        if (latest != null) {
          _issues[key] = latest;
        } else if (opened.contains(key) &&
            copy.at.isAfter(_IssueLists._never)) {
          _issues[key] = (
            at: _IssueLists._never,
            card: null,
            closedAt: null,
            closed: true,
          );
        }
      }
    }
  }

  /// Reads the issues review [pageId]'s PR closes, as a device comes to look at it,
  /// once for all asked meanwhile: from what the server knows, then from GitHub, in
  /// the cards' question, where they're due. Never throws.
  void read(int pageId) {
    if (_reviews._closed || !_queued.add(pageId)) return;
    unawaited(
      _reads.run(pageId, () async {
        _queued.remove(pageId);
        final address = _addressOf(_reviews._rows[pageId]);
        if (address == null || !_reviews._checks._looksAt(pageId)) return;
        await again(address);
        if (_reviews._known.isClosingDue(address)) {
          _reviews._known.cameInFront();
        }
      }),
    );
  }

  /// The copy of [repository], as `owner/name`, was read again, its PRs or its
  /// issues: each PR shown, of it or closing an issue of it, takes what moved.
  void copyRead(String repository) {
    final its = repository.toLowerCase();
    _shownAgain(
      (address, named) =>
          _repositoryOf(address).toLowerCase() == its ||
          named.any((issue) => issue.repository.toLowerCase() == its),
    );
    _reviews._ons.moved();
    unawaited(_listsAgain(its));
  }

  // ---- The rows of a project's PRs (S1034).

  /// The issues that [pull], a list's, closes as the list last kept it: its own
  /// repository's, then those of others.
  static List<_Address> closingIn(PullCopy pull) => [
    for (final number in pull.closing)
      (repository: pull.repository, number: number),
    ..._elsewhereIn(pull),
  ];

  static List<_Address> _elsewhereIn(PullCopy pull) => [
    for (final name in pull.closingElsewhere ?? const <String>[])
      if (name.split('#') case [final repository, final number])
        (repository: repository, number: int.parse(number)),
  ];

  /// Puts in [pull], a list's, the issues it closes: as they were [read] last,
  /// whoever did, else as it kept them. The list reads its own repository's cards
  /// itself, so only one it lacks comes from here; each of another repository is as
  /// it's known now, else as the list kept it. One that a server before S1034 kept
  /// stands as it is until they're read. Returns whether that moved it.
  bool putIn(PullCopy pull, List<_Address>? read) {
    if (read == null && (pull.closingElsewhere?.isEmpty ?? true)) return false;
    final its = pull.repository;
    final own = <int>[];
    final others = <_Address>[];
    for (final issue in read ?? closingIn(pull)) {
      issue.repository.toLowerCase() == its
          ? own.add(issue.number)
          : others.add(issue);
    }
    final held = {for (final card in pull.closes) card.number};
    final kept = {
      for (final card in pull.closesElsewhere ?? const <PullRequestIssue>[])
        gitHubKey(card.repository!, card.number): card,
    };
    String said() => jsonEncode([
      pull.closing,
      for (final card in pull.closes) card.toJson(),
      pull.closingElsewhere,
      for (final card in pull.closesElsewhere ?? const <PullRequestIssue>[])
        card.toJson(),
    ]);
    final before = said();
    pull
      ..closing = own
      ..closes = _PullLanes._cardsOf(own, {
        for (final number in own)
          if (!held.contains(number))
            number: ?_badgeOf((repository: its, number: number), of: its),
      }, held: pull.closes)
      ..closingElsewhere = [
        for (final (:repository, :number) in others) '$repository#$number',
      ]
      ..closesElsewhere = [
        for (final issue in others)
          ?(issueOf(issue) == null
              ? kept[gitHubKey(issue.repository, issue.number)]
              : _badgeOf(issue, of: its)),
      ];
    return said() != before;
  }

  /// The issues of other repositories that the PRs of the lists open on a device
  /// close.
  Iterable<_Address> get _elsewhere =>
      _reviews._lanes.closingElsewhere.expand(_elsewhereIn);

  /// Their repositories, in lower case.
  Set<String> get repositories => {
    for (final issue in _elsewhere) issue.repository.toLowerCase(),
  };

  /// The copy of [repository], in lower case, was read again: the rows of the lists
  /// open on a device take what it says of the issues that they close in another
  /// repository than theirs, those of its own rows and those that are of it. Those
  /// due wait for their repository's next question, and have a number alone till
  /// then: none is asked for by itself. Never throws.
  Future<void> _listsAgain(String repository) async {
    bool isOf(_Address issue) => issue.repository.toLowerCase() == repository;
    try {
      final issues = {
        for (final pull in _reviews._lanes.closingElsewhere)
          for (final issue in _elsewhereIn(pull))
            if (pull.repository == repository || isOf(issue)) issue,
      };
      if (issues.isEmpty) return;
      await readAll(issues, opened: const {});
      if (_reviews._closed) return;
      _rowsTake(issues);
      _reviews._known.follows();
    } on Object catch (error) {
      _decisions._log(
        '$repository: the issues its PRs close in other repositories not read: '
        '$error',
      );
    }
  }

  /// The rows of the lists open on a device whose PRs close one of [issues] in
  /// another repository take what's known of them now.
  void _rowsTake(Iterable<_Address> issues) {
    final keys = {
      for (final (:repository, :number) in issues)
        gitHubKey(repository, number),
    };
    for (final pull in _reviews._lanes.closingElsewhere) {
      if (_elsewhereIn(pull).any(
        (issue) => keys.contains(gitHubKey(issue.repository, issue.number)),
      )) {
        _reviews._lanes.knownMoved(
          _PullLanes._addressOf(pull.repository, pull.number),
        );
      }
    }
  }

  /// The reads under way, waited for as the reviews close.
  Future<void> close() => _reads.idle;

  // ---- What shows them.

  /// Whether the PR at [address] is before a device: by its review, its row in
  /// Work, or a chat that's on it (S1027).
  bool _isShown(_PullAddress address) =>
      _reviews._ons.holds(address) ||
      _reviewsAt(address).any(
        (row) =>
            _reviews._checks._looksAt(row.pageId) ||
            _reviews._work.shows(row.pageId),
      );

  /// The reviews of the PR at [address], those closed among them, whose rows in
  /// Work keep what it closes.
  List<Review> _reviewsAt(_PullAddress address) => [
    for (final row in _reviews._rows.values)
      if (row.source == ReviewSource.pr &&
          ReviewService._samePull(row.url, address))
        row,
  ];

  /// Takes again what the server knows of each PR shown whose address, or whose
  /// issues, [asked] says.
  void _shownAgain(
    bool Function(_PullAddress address, List<_Address> named) asked,
  ) {
    final shown = <String, _PullAddress>{};
    for (final row in _reviews._rows.values) {
      final address = _addressOf(row);
      if (address == null) continue;
      final key = _PullActs._keyOf(address);
      if (shown.containsKey(key) || !asked(address, _named[key] ?? const [])) {
        continue;
      }
      if (_isShown(address)) shown[key] = address;
    }
    for (final address in shown.values) {
      unawaited(again(address));
    }
  }

  // ---- What the server knows.

  /// The PR of [row]; null for a review of none.
  static _PullAddress? _addressOf(Review? row) =>
      ReviewService._addressOf(row?.url ?? '');

  static String _repositoryOf(_PullAddress address) =>
      '${address.owner}/${address.repository}';

  static Map<String, Set<int>> _byRepository(Iterable<_Address> issues) {
    final numbers = <String, Set<int>>{};
    for (final (:repository, :number) in issues) {
      (numbers[repository.toLowerCase()] ??= {}).add(number);
    }
    return numbers;
  }

  /// The issues that the PR at [address] closes, as GitHub lists them, what the
  /// server knows now of each kept as the latest. Null while
  /// it doesn't know which they are.
  Future<List<_Address>?> _namedBy(_PullAddress address) async {
    final repository = _repositoryOf(address);
    final (:pull, at: pullsAt) = await _reviews._issueLists.pullIn(
      repository,
      address.number,
    );
    final named =
        _reviews._known.knownOf(address)?.closing ??
        (pull == null ? null : closingIn(pull));
    if (named == null) return null;
    final kept = {
      for (final card in pull?.closesElsewhere ?? const <PullRequestIssue>[])
        // As its list last asked for it, [_again] before its own reading at most.
        gitHubKey(card.repository!, card.number): (
          at: pullsAt.subtract(_again),
          card: card,
          closedAt: null,
          closed: false,
        ),
    };
    for (final MapEntry(key: of, value: numbers) in _byRepository(
      named,
    ).entries) {
      final (:open, at: openAt) = await _reviews._issueLists.openIn(
        of,
        numbers,
      );
      for (final number in numbers) {
        final key = gitHubKey(of, number);
        final latest = _latestOf(
          number,
          _issues[key] ?? kept[key],
          pull: of == repository.toLowerCase() ? pull : null,
          pullsAt: pullsAt,
          open: open[number],
          openAt: openAt,
        );
        if (latest != null) _issues[key] = latest;
      }
    }
    return named;
  }

  /// The latest of what's known of issue [number]: what was [before]; its card
  /// in the row of a PR that closes it, [pull], read at [pullsAt]; and its
  /// repository's open issues, whose row it is, [open], or which, read later than
  /// its card was, at [openAt], say that it closed. Null for nothing.
  static _KnownIssue? _latestOf(
    int number,
    _KnownIssue? before, {
    PullCopy? pull,
    DateTime? pullsAt,
    required IssueCopy? open,
    required DateTime openAt,
  }) {
    var known = before;
    if (pull != null && pull.closing.contains(number)) {
      final card = pull.closes
          .where((each) => each.number == number)
          .firstOrNull;
      // A row read in part says nothing of the one it lacks.
      if ((card != null || pull.whole) &&
          (known == null || !pullsAt!.isBefore(known.at))) {
        known = (
          at: pullsAt!,
          card: card,
          closedAt: card?.open ?? true ? null : known?.closedAt,
          closed: false,
        );
      }
    }
    if (open != null && (known == null || openAt.isAfter(known.at))) {
      return (
        at: openAt,
        card: _PullLanes._cardOf(_CopiedIssue(open).asGitHub(open.repository)),
        closedAt: null,
        closed: false,
      );
    }
    return known == null
        ? null
        : (
            at: known.at,
            card: known.card,
            closedAt: known.closedAt,
            closed: open == null && openAt.isAfter(known.at),
          );
  }

  /// [issue]'s badge on a PR of the repository [of], as it's known now, with its own
  /// repository where that's another, as GitHub writes it; null for nothing known.
  PullRequestIssue? _badgeOf(_Address issue, {required String of}) =>
      switch (issueOf(issue)) {
        (:final card?, :final closed, at: _, closedAt: _) => card.copyWith(
          open: card.open && !closed,
          // An address may be in any case.
          repository: issue.repository.toLowerCase() == of.toLowerCase()
              ? null
              : issue.repository,
        ),
        _ => null,
      };

  /// Keeps [named] as the issues that the PR at [address] closes, and tells what
  /// shows them once any of their badges moved. Nothing while it isn't known which
  /// they are.
  void _keep(_PullAddress address, List<_Address>? named) {
    if (named == null) return;
    final key = _PullActs._keyOf(address);
    _named[key] = named;
    final its = _repositoryOf(address);
    final now = [for (final issue in named) ?_badgeOf(issue, of: its)];
    final before = _held[key];
    _held[key] = now;
    // Its row had them of a reading of its own, or of none.
    _reviews._lanes.knownMoved(address);
    if (before != null && _PullLanes._sameIssues(before, now)) return;
    for (final row in _reviewsAt(address)) {
      _reviews._work.said(row.pageId);
      if (row.closed != null || before == null && now.isEmpty) continue;
      _reviews._tell(
        row.pageId,
        ReviewEvent(
          kind: ReviewEventKind.closes,
          closes: ownOf(row.pageId),
          closesElsewhere: elsewhereOf(row.pageId),
        ),
      );
    }
    _reviews._ons.moved();
  }

  // ---- What GitHub is asked.

  /// Whether nothing is known of any of [issues], and GitHub is to be asked for it,
  /// as nobody did.
  bool lacksAny(Iterable<_Address> issues) => issues.any((issue) {
    final key = gitHubKey(issue.repository, issue.number);
    return _issues[key]?.card == null &&
        !wasAsked(key) &&
        _isDue(key, _decisions._now());
  });

  /// Whether the issue of [key] is due to be asked as of [now]: what's known of it
  /// is older than [_again], and it wasn't asked for in that time either.
  bool _isDue(String key, DateTime now) {
    bool isRecent(DateTime? at) =>
        at != null && at.isAfter(now.subtract(_again));
    return !isRecent(_issues[key]?.at) && !isRecent(_tried[key]);
  }

  /// The issues of [repository], in lower case, that the cards' question asks as
  /// of [at] (S1027), by their numbers.
  Set<int> due(String repository, {required DateTime at}) => {
    for (final issue in [..._reviews._ons.issues, ..._elsewhere])
      if (issue.repository.toLowerCase() == repository &&
          _isDue(gitHubKey(repository, issue.number), at))
        issue.number,
  };

  /// Issue [number] of [repository] as GitHub gave it [at] a time; null in [issue]
  /// for one it doesn't find, and for a PR's number.
  void issueRead(
    String repository,
    int number,
    Map<String, Object?>? issue, {
    required DateTime at,
  }) {
    _issues[gitHubKey(repository, number)] = (
      at: at.toUtc(),
      card: _PullLanes._cardOf(issueIn(issue)),
      closedAt: issue == null ? null : closedAtIn(issue),
      closed: false,
    );
  }

  /// GitHub was asked for the issues [numbers] of [repository], in lower case, as
  /// of [at], answering or not: what shows them takes them.
  void askedFor(
    String repository,
    Set<int> numbers, {
    required DateTime at,
  }) {
    if (numbers.isEmpty) return;
    final keys = {
      for (final number in numbers) gitHubKey(repository, number),
    };
    for (final key in keys) {
      _tried[key] = at;
    }
    _shownAgain(
      (_, named) => named.any(
        (issue) => keys.contains(gitHubKey(issue.repository, issue.number)),
      ),
    );
    _reviews._ons.moved();
    _rowsTake([
      for (final number in numbers) (repository: repository, number: number),
    ]);
  }
}
