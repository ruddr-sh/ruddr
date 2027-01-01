part of 'decision_service.dart';

/// A head's checks as GitHub gave them: a row each, and the jobs of
/// Actions among them, by their rows' ids ([jobsOf]).
typedef _HeadChecks = ({List<ReviewChecksRow> rows, Map<String, int> jobs});

/// The checks of the PRs' heads (S698; github.md, *PR lanes and a
/// project's PRs*), each with its name and its end, as a review draws them
/// ([readHead]). Its counts are what's known of its PR from then on
/// ([_KnownPulls]; S1022), so its review, its row in its lane, its card and its
/// row in Work count alike. While no device looks at it, they're counted by a
/// question about many heads (S720; [_PullLanes._readChecks]).
///
/// **A review's** are read while a device looks at it ([read]): as it
/// opens, and with each read of its PR, every [DecisionService.pullEvery],
/// as its row is. GitHub's conditional reads answer those that didn't move,
/// which costs none of the rate limit. Never for a review nobody has open,
/// nor a closed one's, its PR's a click away on GitHub (S291).
///
/// **They're told whole** once first read, and once a new commit's are;
/// then what moved ([checksMoveOf]). A read under way, or one GitHub fails
/// to give, tells nothing: what was last read stands.
///
/// **The step a failed job of Actions failed at** is one call each, so it's
/// read after the failures are told, for the first [_stepsRead] that
/// failed, and once: a job that ended never changes.
final class _PullChecks {
  _PullChecks(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// How many failed jobs' steps are read, of one head.
  static const _stepsRead = 10;

  /// Each PR's review's checks, as last read, by its page's id.
  final _held = <int, ReviewChecks>{};

  /// The steps read of a review's failed jobs, by their rows' ids, by its
  /// page's id: null for a job GitHub names no failed step of, or refuses.
  final _steps = <int, Map<String, String?>>{};

  /// The jobs of Actions among the checks each review last took, by their
  /// rows' ids, by its page's id.
  final _jobs = <int, Map<String, int>>{};

  /// The reads of each head's checks, one after another, by its
  /// repository and its commit: a row's and a review's land in the order
  /// GitHub answered them.
  final _heads = KeyedSerial<String>('reads of a PR\'s checks');

  /// Each review's reads, one after another, by its page's id.
  final _reads = KeyedSerial<int>('reads of a review\'s checks');

  /// The reviews whose read waits to start, by their pages' ids.
  final _queued = <int>{};

  /// Review [pageId]'s checks, as last read; null before a read.
  ReviewChecks? readOf(int pageId) => _held[pageId];

  /// Review [pageId]'s checks as a device that opens it is sent them: none
  /// where they were counted otherwise since, by its card's reader or a list's
  /// (S1022), as it reads each of them again then, and tells them whole.
  ReviewChecks? openedOf(int pageId) {
    final held = _held[pageId];
    final pull = _reviews._github._pulls[pageId];
    if (held == null || pull == null) return held;
    if (_reviews._known.areStill(pull.address, held)) return held;
    _held.remove(pageId);
    return null;
  }

  /// Whether check [id] of review [pageId] is a job of Actions, as its row was
  /// last read; false before a read.
  bool isJob(int pageId, String id) => _jobs[pageId]?.containsKey(id) ?? false;

  /// [head]'s checks in [repository], as `owner/name`: its check runs, the
  /// latest of each, and its commit statuses, the calls counted in
  /// [calls]. Each review of it a device looks at takes them.
  ///
  /// Throws [GitHubException] as GitHub's client does.
  Future<List<ReviewChecksRow>> readHead(
    String repository,
    String head, {
    GitHubCalls? calls,
  }) => _heads.run('${repository.toLowerCase()} $head', () async {
    final github = _decisions.github!;
    final asked = _reviews._acts.asks();
    final runs = await github.readPages(
      '/repos/$repository/commits/$head/check-runs?per_page=100',
      listOf: 'check_runs',
      calls: calls,
    );
    final status = await github.read(
      '/repos/$repository/commits/$head/status?per_page=100',
      calls: calls,
    );
    final _HeadChecks read = (
      rows: checkRowsOf(runs.items, switch (status.json) {
        {'statuses': final List<Object?> statuses} => statuses,
        _ => const [],
      }),
      jobs: jobsOf(runs.items),
    );
    // Before its reviews say each of them, so that no card counts otherwise.
    _reviews._known.headRead(
      repository,
      head,
      checksOf(read.rows),
      asked: asked,
    );
    for (final MapEntry(key: pageId, value: pull) in [
      ..._reviews._github._pulls.entries,
    ]) {
      if (pull.headSha == head &&
          '${pull.address.owner}/${pull.address.repository}'.toLowerCase() ==
              repository.toLowerCase()) {
        _took(pageId, head, read);
      }
    }
    return read.rows;
  });

  /// Reads review [pageId]'s PR's checks again, after the read under way,
  /// once for all asked meanwhile, then the steps its failed jobs failed at
  /// ([_readSteps]), and those a device opened ([_OpenedChecks.readWatched]).
  /// One GitHub fails to give now is said in the log, and the next read reads
  /// it again. Never throws.
  void read(int pageId) {
    if (_reviews._closed || !_queued.add(pageId)) return;
    unawaited(
      _reads.run(pageId, () async {
        _queued.remove(pageId);
        final pull = _reviews._github._pulls[pageId];
        if (!_looksAt(pageId) || pull == null || _decisions.github == null) {
          return;
        }
        final repository = '${pull.address.owner}/${pull.address.repository}';
        try {
          await readHead(repository, pull.headSha);
          await _readSteps(pageId, repository);
          // A log may take long: the next read of the rows doesn't wait.
          unawaited(_reviews._opened.readWatched(pageId));
        } on GitHubException catch (error) {
          _decisions._log('review $pageId: its checks not read now: $error');
        } on Object catch (error) {
          _decisions._log('review $pageId: its checks not read: $error');
        }
      }),
    );
  }

  /// The reads under way, waited for as the reviews close.
  Future<void> close() async {
    await _reads.idle;
    await _heads.idle;
  }

  /// Whether a device looks at an open review of the PR in [repository], as
  /// `owner/name`, whose head it reads is [head]: its own read tells the
  /// PR's row its checks, so the lanes leave them to it (S720).
  bool looksAtHead(String repository, String head) =>
      _reviews._github._pulls.entries.any(
        (entry) =>
            entry.value.headSha == head &&
            '${entry.value.address.owner}/${entry.value.address.repository}'
                    .toLowerCase() ==
                repository.toLowerCase() &&
            _looksAt(entry.key),
      );

  /// Whether a device looks at review [pageId], still open.
  bool _looksAt(int pageId) =>
      !_reviews._closed &&
      _reviews._isFollowed(pageId) &&
      !_reviews._isClosed(pageId);

  /// Review [pageId], when a device looks at it, takes [read], its [head]'s
  /// checks, with the steps read of them before.
  void _took(int pageId, String head, _HeadChecks read) {
    if (!_looksAt(pageId)) return;
    final steps = _steps[pageId] ??= {};
    final ids = {for (final row in read.rows) row.id};
    steps.removeWhere((id, _) => !ids.contains(id));
    _jobs[pageId] = read.jobs;
    _keep(pageId, head, [
      for (final row in read.rows)
        steps[row.id] == null ? row : row.copyWith(step: steps[row.id]),
    ]);
  }

  /// Keeps [rows] as review [pageId]'s checks, those of [head], and tells
  /// its devices: whole when they had none of it, else what moved, if any
  /// did.
  void _keep(int pageId, String head, List<ReviewChecksRow> rows) {
    final counts = checksOf(rows);
    final now = ReviewChecks(
      head: head,
      checks: counts.checks,
      runningChecks: counts.checks - counts.done,
      waitingChecks: rows.where((row) => row.waits ?? false).length,
      failedChecks: counts.failed,
      cancelledChecks: counts.cancelled,
      failingCheck: counts.failing,
      rows: rows,
    );
    final before = _held[pageId];
    if (before == null || before.head != head) {
      _held[pageId] = now;
      _reviews._tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.checks, checks: now),
      );
      return;
    }
    final move = checksMoveOf(before, now);
    if (move == null) return;
    _held[pageId] = now;
    _reviews._tell(
      pageId,
      ReviewEvent(kind: ReviewEventKind.checksMoved, checksMove: move),
    );
  }

  /// Reads the step each of review [pageId]'s first [_stepsRead] checks
  /// that failed ([failedFirst]) failed at, those that are a job of Actions
  /// in [repository] and weren't read yet, at once, and tells them. One
  /// GitHub refuses for good has none; one it fails to give now is read
  /// again at the next read.
  Future<void> _readSteps(int pageId, String repository) async {
    final held = _held[pageId];
    final steps = _steps[pageId];
    if (held == null || steps == null || !_looksAt(pageId)) return;
    final github = _decisions.github!;
    final jobs = _jobs[pageId] ?? const <String, int>{};
    await Future.wait([
      for (final row in failedFirst(held.rows).take(_stepsRead))
        if (jobs[row.id] case final job? when !steps.containsKey(row.id))
          () async {
            try {
              final read = await github.read(
                '/repos/$repository/actions/jobs/$job',
              );
              steps[row.id] = failedStepOf(read.json);
            } on GitHubException catch (error) {
              if (_PullLanes._lasting(error)) steps[row.id] = null;
              _decisions._log(
                'review $pageId: the step ${row.name} failed at not read: '
                '$error',
              );
            }
          }(),
    ]);
    // What was taken meanwhile stands, its steps with it.
    final now = _held[pageId]!;
    if (!_looksAt(pageId)) return;
    _keep(pageId, now.head, [
      for (final row in now.rows)
        steps[row.id] == null ? row : row.copyWith(step: steps[row.id]),
    ]);
  }
}
