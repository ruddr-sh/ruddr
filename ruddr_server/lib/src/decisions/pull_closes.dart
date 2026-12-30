part of 'decision_service.dart';

/// What's known of an issue: its [card] as GitHub had it [at] a time, null for a
/// PR's number, or one that's none's; and whether it [closed] since, as the copy
/// of the open issues, read later, no longer holds it. That says nothing else of
/// it, so [at] stays when its card was read.
typedef _KnownIssue = ({DateTime at, PullRequestIssue? card, bool closed});

/// The issues that the PRs under review close (S980; github.md, *Pull
/// requests, Collaborators*), each as its badge in the PR's row shows it
/// ([PullRequestRow.closes]), by the same rules ([closedBy],
/// [_PullLanes._cardOf]).
///
/// **Which they are** is what the PR's description says, as its review last
/// read it ([_Pull.description]), so an edit of it moves them with the next
/// read. Before one, as after a restart, or with GitHub out of reach, it's
/// what the PR's row had ([PullCopy.closing]).
///
/// **What each is now** is the latest of what's known of it ([_latestOf]): its
/// card in the PR's row; the copy of the repository's open issues, which one
/// that closes leaves; and what was asked here. The first two move while a
/// device looks at the project's PRs or its issues, and each read of them
/// tells the reviews what moved ([copyRead]), with no call to GitHub.
///
/// **Asked here** ([_ask]) is what none of them says, or said no later than
/// [_again] ago: as for a repository none of your projects has, or with no
/// device on either list. It's one question about all of a review's issues, as
/// a device opens the review and then every [_again] while one looks at it,
/// whether GitHub answered the one before or not.
final class _PullCloses {
  _PullCloses(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// How long what's known of an issue stands before GitHub is asked: a badge
  /// that says open some minutes late misleads nobody.
  static const _again = Duration(minutes: 5);

  /// Each PR's review's issues, as last told, by its page's id.
  final _held = <int, List<PullRequestIssue>>{};

  /// The latest known of each review's issues, by their numbers, by its page's
  /// id: what GitHub answered here among it.
  final _known = <int, Map<int, _KnownIssue>>{};

  /// When GitHub was last asked for each of a review's issues, answering or
  /// not, by their numbers, by its page's id.
  final _tried = <int, Map<int, DateTime>>{};

  /// Each review's reads, one after another, by its page's id.
  final _reads = KeyedSerial<int>('reads of the issues a PR closes');

  /// The reviews whose read waits to start, by their pages' ids.
  final _queued = <int>{};

  /// The issues review [pageId]'s PR closes, as last known; null before any
  /// were.
  List<PullRequestIssue>? readOf(int pageId) => _held[pageId];

  /// Takes what the server knows of review [pageId]'s issues, once, for its
  /// first snapshot, asking GitHub nothing. Never throws.
  Future<void> known(int pageId) async {
    if (_held.containsKey(pageId)) return;
    try {
      _keep(pageId, await _knownOf(pageId));
    } on Object catch (error) {
      _decisions._log('review $pageId: the issues it closes not read: $error');
    }
  }

  /// Reads the issues review [pageId]'s PR closes again, after the read under
  /// way, once for all asked meanwhile, while a device looks at it: from what
  /// the server knows, then from GitHub, what's due ([_ask]). One GitHub fails
  /// to give now is said in the log. Never throws.
  void read(int pageId) {
    if (_reviews._closed || !_queued.add(pageId)) return;
    unawaited(
      _reads.run(pageId, () async {
        _queued.remove(pageId);
        if (!_reviews._checks._looksAt(pageId)) return;
        try {
          final known = await _knownOf(pageId);
          _keep(pageId, known);
          if (await _ask(pageId, known)) _keep(pageId, await _knownOf(pageId));
        } on GitHubException catch (error) {
          _decisions._log(
            'review $pageId: the issues it closes not read now: $error',
          );
        } on Object catch (error) {
          _decisions._log(
            'review $pageId: the issues it closes not read: $error',
          );
        }
      }),
    );
  }

  /// The copy of [repository], as `owner/name`, was read again, its PRs or its
  /// issues: each review of a PR of it that a device looks at takes what moved.
  void copyRead(String repository) {
    for (final MapEntry(key: pageId, value: row) in [
      ..._reviews._rows.entries,
    ]) {
      if (_reviews._checks._looksAt(pageId) &&
          _repositoryOf(row)?.toLowerCase() == repository.toLowerCase()) {
        read(pageId);
      }
    }
  }

  /// The reads under way, waited for as the reviews close.
  Future<void> close() => _reads.idle;

  /// The repository of [row]'s PR, as `owner/name`; null for a review of none.
  static String? _repositoryOf(Review row) =>
      switch (ReviewService._addressOf(row.url ?? '')) {
        final address? => '${address.owner}/${address.repository}',
        null => null,
      };

  /// What the server knows now of each issue that review [pageId]'s PR closes,
  /// by its number, in the order its description names them, kept as the latest
  /// known: null for one it knows nothing of. Null while it doesn't know which
  /// they are, or for a review of no PR.
  Future<Map<int, _KnownIssue?>?> _knownOf(int pageId) async {
    final address = ReviewService._addressOf(
      _reviews._rows[pageId]?.url ?? '',
    );
    if (address == null) return null;
    final repository = '${address.owner}/${address.repository}';
    final copy = await _reviews._issueLists.closedIn(
      repository,
      address.number,
      named: switch (_reviews._github._pulls[pageId]) {
        final pull? => closedBy(pull.description.body, repository),
        null => null,
      },
    );
    if (copy == null) return null;
    final known = _known[pageId] ??= {};
    return {
      for (final number in copy.closing)
        number: switch (_latestOf(number, copy, known[number])) {
          final latest? => known[number] = latest,
          null => null,
        },
    };
  }

  /// The latest of what's known of issue [number]: what was [before]; its card
  /// in the PR's row in [copy]; and [copy]'s open issues, which hold it or, read
  /// later than its card was, say that it closed. Null for nothing.
  static _KnownIssue? _latestOf(
    int number,
    _ClosedIn copy,
    _KnownIssue? before,
  ) {
    var known = before;
    final (:pull, :pullsAt, :open, :issuesAt, closing: _) = copy;
    if (pull != null && pull.closing.contains(number)) {
      final card = pull.closes
          .where((each) => each.number == number)
          .firstOrNull;
      // A row read in part says nothing of the one it lacks.
      if ((card != null || pull.whole) &&
          (known == null || !pullsAt.isBefore(known.at))) {
        known = (at: pullsAt, card: card, closed: false);
      }
    }
    final row = open[number];
    if (row != null && (known == null || issuesAt.isAfter(known.at))) {
      return (
        at: issuesAt,
        card: _PullLanes._cardOf(_CopiedIssue(row).asGitHub(row.repository)),
        closed: false,
      );
    }
    return known == null
        ? null
        : (
            at: known.at,
            card: known.card,
            closed: row == null && issuesAt.isAfter(known.at),
          );
  }

  /// Asks GitHub, in one question, for those of review [pageId]'s issues,
  /// [known] so far, that it's due for: no card of them is of the last [_again],
  /// and it wasn't asked for them in that time either. Whether it answered.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<bool> _ask(int pageId, Map<int, _KnownIssue?>? known) async {
    final github = _decisions.github;
    final row = _reviews._rows[pageId];
    if (github == null || row == null || known == null) return false;
    final now = _decisions._now().toUtc();
    final tried = _tried[pageId] ??= {};
    bool isRecent(DateTime? at) =>
        at != null && at.isAfter(now.subtract(_again));
    final due = [
      for (final MapEntry(key: number, value: issue) in known.entries)
        if (!isRecent(issue?.at) && !isRecent(tried[number])) number,
    ].take(issueCardsAtOnce).toList();
    if (due.isEmpty) return false;
    tried.addAll({for (final number in due) number: now});
    final data = await _PullReads(
      github,
      _repositoryOf(row)!,
      GitHubCalls(),
    ).ask(issueCardsQuery(due));
    final at = _decisions._now().toUtc();
    for (final number in due) {
      _known[pageId]![number] = (
        at: at,
        card: _PullLanes._cardOf(issueIn(foundIn(data, 'i$number'))),
        closed: false,
      );
    }
    return true;
  }

  /// Keeps the cards of [known] as review [pageId]'s issues, and tells its
  /// devices once any moved. Nothing while it isn't known which they are.
  void _keep(int pageId, Map<int, _KnownIssue?>? known) {
    if (known == null) return;
    final now = [
      for (final issue in known.values)
        if (issue case (:final card?, :final closed, at: _))
          closed ? card.copyWith(open: false) : card,
    ];
    final before = _held[pageId] ?? const [];
    _held[pageId] = now;
    if (_PullLanes._sameIssues(before, now) || _reviews._isClosed(pageId)) {
      return;
    }
    _reviews._tell(
      pageId,
      ReviewEvent(kind: ReviewEventKind.closes, closes: now),
    );
  }
}
