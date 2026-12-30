part of 'decision_service.dart';

/// A check of a PR opened in its review (S970; design page 149): what's in it
/// ([ReviewCheck]), read from GitHub as you open it, beside its row, which
/// [_PullChecks] reads.
///
/// **What GitHub is asked** for one opened, each once for all who look at it:
///
/// | The check | The calls |
/// |---|---|
/// | A job of Actions that ended | 2: its job, for its steps, and its log |
/// | One that runs | its job, with each read of its row; its log as it ends |
/// | One whose log GitHub deleted | 3: those two, and how long its repository keeps logs, once |
/// | Another app's | 1: its run, for its summary |
/// | A commit status | none |
///
/// A job read before answers with a 304, which GitHub counts for nothing. The
/// first that failed of a head also asks how the base branch's checks ended
/// ([_baseOf]): a question of GraphQL's, a point, then the pages of that
/// commit's checks, a hundred on each, and its statuses.
///
/// **A log is kept once it's read** ([KeptLog]), beside the review's other
/// folders, as `reviews/checks/<page>/<job>.log.gz`: it never changes, and
/// GitHub deletes it after some months. It's read there from then on, by a
/// server started again too, until the review closes ([forget]).
final class _OpenedChecks {
  _OpenedChecks(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// How many lines of a log are told with the check at first, at most, how
  /// many a call is given, and how many it finds.
  static const _toldFirst = 200;
  static const _givenAtOnce = 1000;
  static const _foundAtOnce = 5000;

  /// How many bytes of a log go at once, at most, whatever its lines: a phone
  /// may be on mobile data.
  static const _bytesAtOnce = 100 << 10;

  /// How long your ask of an agent waits for a log to be read, for its path
  /// ([logFor]): what reads it goes on, and the ask goes without.
  static const _askWaits = Duration(seconds: 10);

  /// What each check was last read as, by its row's id, by its review's page's
  /// id.
  final _read = <int, Map<String, _CheckRead>>{};

  /// Each check's reads, one after another, by its review's page's id and its
  /// row's: two who open one at once share one read, and one's first event and
  /// the ones after it miss nothing.
  final _reads = KeyedSerial<(int, String)>('reads of a check');

  /// Each review's writes of its logs, and their removal, by its page's id.
  final _files = KeyedSerial<int>('logs of a review\'s checks');

  /// The streams that follow each check ([watch]).
  final _watchers = <(int, String), Set<StreamController<ReviewCheckEvent>>>{};

  /// How each check of the base branch ended, by its name, as it was read for
  /// a review's head, by its page's id ([_baseOf]).
  final _bases = <int, _BaseRead>{};

  /// For how many days each repository keeps its logs, by its name; null where
  /// GitHub doesn't let you read it.
  final _keptDays = <String, int?>{};

  /// Whether a device looks at a check of review [pageId].
  bool isWatched(int pageId) => _watchers.keys.any((key) => key.$1 == pageId);

  /// Check [id] of review [pageId], as `reviews.watchCheck` streams it: whole
  /// first, once it's read, with the last lines of its log for one that failed
  /// or was cancelled ([ReviewCheckEvent.lines]); then again each time it
  /// moves: its steps while it runs, read as its row is, its log as it ends,
  /// and how it stands on the base branch once that's read. It ends as the
  /// review closes.
  ///
  /// The stream fails with [AgentException]: `notFound` for no such review;
  /// `invalid` for one of no PR, or a closed one; `failed` for a check GitHub
  /// doesn't let you read, or a disk that keeps nothing; and `unavailable` for
  /// what another go may read.
  Stream<ReviewCheckEvent> watch(int pageId, String id) {
    final key = (pageId, id);
    var cancelled = false;
    late final StreamController<ReviewCheckEvent> controller;
    controller = StreamController<ReviewCheckEvent>(
      onListen: () async {
        try {
          await _openPullOf(pageId);
          await _reads.run(key, () async {
            while (true) {
              final read = await _readTold(pageId, id);
              final lines = await _endOf(pageId, read);
              if (cancelled) return;
              if (_isOpen(pageId) && identical(_read[pageId]?[id], read)) {
                // Those already looking are told what this one is.
                _tellBase(pageId);
                (_watchers[key] ??= {}).add(controller);
                controller.add(_told(read, lines: lines));
                return;
              }
              // Its review closed as its lines were read ([forget]), and is
              // open again when this goes on.
              _refuseGone(pageId);
            }
          });
          _askBase(pageId, id);
        } on Object catch (error, stack) {
          if (cancelled) return;
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        _leave(key, controller);
      },
    );
    return controller.stream;
  }

  void _leave(
    (int, String) key,
    StreamController<ReviewCheckEvent> controller,
  ) {
    final watching = _watchers[key];
    if (watching == null || !watching.remove(controller)) return;
    if (watching.isEmpty) _watchers.remove(key);
  }

  /// Lines [from] to [to] of check [id]'s log, of review [pageId], by their
  /// numbers, from 1: those of them it has, from the first, a thousand and
  /// [_bytesAtOnce] at most (`reviews.checkLines`).
  ///
  /// Throws [AgentException] as [watch] fails, and `notFound` for a check with
  /// no log kept.
  Future<ReviewCheckLines> lines(
    int pageId,
    String id,
    int from,
    int to,
  ) async {
    final log = await _logOf(pageId, id);
    return _reading(
      pageId,
      id,
      () => log.lines(
        from,
        math.min(to, from + _givenAtOnce - 1),
        most: _bytesAtOnce,
      ),
    );
  }

  /// The lines of check [id]'s log, of review [pageId], that hold [words]
  /// (`reviews.checkFind`; [KeptLog.find]), the first [_foundAtOnce] by their
  /// numbers.
  ///
  /// Throws [AgentException] as [lines] does.
  Future<ReviewCheckFound> find(int pageId, String id, String words) async {
    final log = await _logOf(pageId, id);
    return _reading(
      pageId,
      id,
      () => log.find(words, most: _foundAtOnce),
    );
  }

  /// The file each of [paths] names, as the log of check [id] of review
  /// [pageId] has them, by its path from the repository's top at the commit the
  /// check ran on ([ReviewCheck.commit]), whatever was pushed since
  /// (`reviews.checkFiles`; [LinkedFiles.writtenBy]): null for none, and where
  /// two would do.
  ///
  /// Throws [AgentException] as [watch] fails, and `unavailable` while its code
  /// isn't in.
  Future<List<String?>> filesNamed(
    int pageId,
    String id,
    List<String> paths,
  ) async {
    await _openPullOf(pageId);
    final row = _reviews._rows[pageId]!;
    if (ReviewService._awaitsCode(row)) {
      throw refusal(
        AgentErrorKind.unavailable,
        'review $pageId\'s code isn\'t in yet',
        says: 'This review\'s code is still coming. Try again in a moment.',
      );
    }
    final read = await _reads.run((pageId, id), () => _readTold(pageId, id));
    final commit = read.check.commit ?? row.head;
    try {
      final files = await _reviews._linkedFilesOf(row.folder, commit);
      final repository = _repositoryOf(pageId).split('/').last;
      final named = [
        for (final path in paths)
          await files.writtenBy(path, repository: repository),
      ];
      _refuseGone(pageId);
      return named;
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'the files of $commit can\'t be read for review $pageId: $error',
        says: 'This review\'s code couldn\'t be read. Try again.',
      );
    }
  }

  /// The log of check [id] of review [pageId], kept, or read now.
  Future<KeptLog> _logOf(int pageId, String id) async {
    await _openPullOf(pageId);
    final read = await _reads.run((pageId, id), () => _readTold(pageId, id));
    if (read.kept case final kept?) return kept;
    throw refusal(
      AgentErrorKind.notFound,
      'check $id of review $pageId has no log kept',
      says: 'This check has no log.',
    );
  }

  /// What [read] gives of check [id]'s log, of review [pageId]. One that can't
  /// be read here is read from GitHub again at the next go.
  Future<T> _reading<T>(
    int pageId,
    String id,
    Future<T> Function() read,
  ) async {
    try {
      final given = await read();
      // A file that's open is read to its end, though its review closed and it
      // went meanwhile.
      _refuseGone(pageId);
      return given;
    } on FileSystemException catch (error) {
      _refuseGone(pageId);
      _read[pageId]?.remove(id);
      throw refusal(
        AgentErrorKind.unavailable,
        'check $id\'s log of review $pageId can\'t be read here: $error',
        says: 'This log couldn\'t be read. Try again.',
      );
    }
  }

  /// Where check [id]'s log of review [pageId] is kept, and the check's name,
  /// for an agent to read it there and ask GitHub nothing; read now where it
  /// wasn't yet. Null for one with none, and for one that can't be read within
  /// [_askWaits], logged: your ask waits for no more than that.
  Future<({String name, String path})?> logFor(int pageId, String id) async {
    try {
      final read = await _reads
          .run((pageId, id), () => _readTold(pageId, id))
          .timeout(_askWaits);
      return switch (read.kept) {
        final kept? => (name: kept.name, path: kept.path),
        null => null,
      };
    } on Object catch (error) {
      _decisions._log.couldNot(
        'read check $id\'s log, of review $pageId',
        error,
      );
      return null;
    }
  }

  /// Reads each check of review [pageId] that a device looks at again, that
  /// still runs, or whose log hadn't come, and tells what moved; and how the
  /// base branch's stand, where that wasn't read. Never throws.
  Future<void> readWatched(int pageId) => Future.wait([
    for (final key in [..._watchers.keys])
      if (key.$1 == pageId) _readAgain(pageId, key.$2),
  ]);

  Future<void> _readAgain(int pageId, String id) async {
    // One slow to come is read already.
    if (!_reads.isIdleOf((pageId, id))) return;
    try {
      await _reads.run((pageId, id), () async {
        if (_read[pageId]?[id]?.isLast ?? false) return;
        await _readTold(pageId, id);
      });
      _askBase(pageId, id);
    } on Object catch (error) {
      _decisions._log.couldNot('read check $id of review $pageId now', error);
    }
  }

  /// Check [id] of review [pageId], read now ([_readNow]), the devices that
  /// look at it already told where it moved, whoever had it read. Runs in its
  /// turn of [_reads].
  Future<_CheckRead> _readTold(int pageId, String id) async {
    final before = _read[pageId]?[id];
    final now = await _readNow(pageId, id);
    if (!_watchers.containsKey((pageId, id)) ||
        jsonEncode(before?.check.toJson()) == jsonEncode(now.check.toJson()) &&
            before?.onBase == now.onBase) {
      return now;
    }
    final lines = await _endOf(pageId, now);
    final told = _told(now, lines: lines);
    for (final watching in [...?_watchers[(pageId, id)]]) {
      watching.add(told);
    }
    return now;
  }

  /// The logs of review [pageId]'s checks go, and what was read of them, as it
  /// closes, or is dropped or deleted; the streams that follow them end.
  Future<void> forget(int pageId) async {
    _read.remove(pageId);
    _bases.remove(pageId);
    _endWatches((key) => key.$1 == pageId);
    await _files.run(pageId, () async {
      try {
        final folder = Directory(_folderOf(pageId));
        if (await folder.exists()) await folder.delete(recursive: true);
      } on FileSystemException catch (error) {
        // The server's next start takes them ([clearLeftovers]).
        _decisions._log('review $pageId: its checks\' logs not gone: $error');
      }
    });
  }

  /// Ends the streams that follow the checks [of] says.
  void _endWatches(bool Function((int, String) key) of) {
    for (final key in [..._watchers.keys.where(of)]) {
      for (final watching in _watchers.remove(key)!) {
        unawaited(watching.close());
      }
    }
  }

  /// The logs of the reviews that closed, or were dropped or deleted, go as
  /// the server starts, where its stop cut their removal off.
  Future<void> clearLeftovers() async {
    final kept = Directory(_folder);
    if (!await kept.exists()) return;
    await for (final entry in kept.list(followLinks: false)) {
      final pageId = int.tryParse(entry.path.substring(kept.path.length + 1));
      if (_reviews._closed) return;
      if (pageId != null && !_isOpen(pageId)) await forget(pageId);
    }
  }

  /// Ends what follows them, then waits for the reads and the writes under way,
  /// as the reviews close.
  Future<void> close() async {
    _endWatches((_) => true);
    await _reads.idle;
    await _files.idle;
  }

  String get _folder => '${_decisions.directory}/reviews/checks';

  String _folderOf(int pageId) => '$_folder/$pageId';

  /// Whether review [pageId] is there, and neither closed nor dropped.
  bool _isOpen(int pageId) =>
      _reviews._rows[pageId] != null &&
      !_reviews._isClosed(pageId) &&
      _decisions.pages._rows[pageId]?.droppedAt == null;

  /// Throws [AgentException] once review [pageId] is gone, `invalid` for one
  /// that closed and `notFound` for one dropped or deleted: what was read of
  /// its checks meanwhile isn't kept.
  void _refuseGone(int pageId) {
    if (_isOpen(pageId)) return;
    _reviews._refuseClosed(pageId);
    throw DecisionService._notFound('no review $pageId');
  }

  /// Review [pageId], a PR's that's open: refused else, as [watch] says.
  Future<void> _openPullOf(int pageId) async {
    final row = await _reviews._reviewOf(pageId);
    _refuseGone(pageId);
    if (row.source != ReviewSource.pr) {
      throw refusal(
        AgentErrorKind.invalid,
        'review $pageId is of no pull request: it has no checks',
        says: 'This review has no pull request, so it has no checks.',
      );
    }
  }

  /// The repository of review [pageId]'s PR, as `owner/name`.
  String _repositoryOf(int pageId) {
    final address = ReviewService._addressOf(_reviews._rows[pageId]!.url!)!;
    return '${address.owner}/${address.repository}';
  }

  /// The row check [id] of review [pageId] was last read with; null before a
  /// read, and for one of a commit before the PR's last.
  ReviewChecksRow? _rowOf(int pageId, String id) => _reviews._checks
      .readOf(pageId)
      ?.rows
      .where((row) => row.id == id)
      .firstOrNull;

  /// [read] as its review's devices are told it, with how it stands on the base
  /// branch.
  static ReviewCheckEvent _told(_CheckRead read, {ReviewCheckLines? lines}) =>
      ReviewCheckEvent(
        kind: ReviewCheckEventKind.check,
        check: read.check.copyWith(onBase: read.onBase),
        lines: lines,
      );

  /// Tells the devices that look at a check of review [pageId] how that one
  /// stands on the base branch, where it isn't what they were told: as the base
  /// branch's checks come, or the PR's own, which say whether its name is its
  /// alone, and as the PR goes into another branch.
  void _tellBase(int pageId) {
    for (final read in [...?_read[pageId]?.values]) {
      final onBase = _onBaseOf(pageId, read);
      if (onBase == read.onBase) continue;
      read.onBase = onBase;
      for (final watching in [...?_watchers[(pageId, read.check.id)]]) {
        watching.add(_told(read));
      }
    }
  }

  /// How [read], a check of review [pageId], stands on the branch the PR goes
  /// into now: null for one that didn't fail, until that branch's checks are
  /// read, and where its name isn't known to be its alone, there ([endsByName])
  /// and among its own commit's checks. What those said stands once a push took
  /// their place.
  ReviewCheckOnBase? _onBaseOf(int pageId, _CheckRead read) {
    final name = read.name;
    if (read.state != ReviewChecksState.failed || name == null) return null;
    if (_rowOf(pageId, read.check.id) != null) {
      read.isAlone =
          _reviews._checks
              .readOf(pageId)!
              .rows
              .where((row) => row.name == name)
              .length ==
          1;
    }
    final base = _bases[pageId];
    return read.isAlone && base?.branch == _baseBranchOf(pageId)
        ? base?.of(name)
        : null;
  }

  /// The branch review [pageId]'s PR goes into, as GitHub last said.
  String _baseBranchOf(int pageId) =>
      _reviews._github._pulls[pageId]?.baseRef ??
      _reviews._rows[pageId]!.baseBranch;

  /// The last lines of the step that [read], a check that failed or was
  /// cancelled, ended at, [_toldFirst] at most, else of its log; null for any
  /// other, and with no log kept.
  Future<ReviewCheckLines?> _endOf(int pageId, _CheckRead read) async {
    final log = read.kept;
    if (log == null ||
        read.state != ReviewChecksState.failed &&
            read.state != ReviewChecksState.cancelled) {
      return null;
    }
    final step = endedAtStep(read.check.steps);
    final last = step?.lastLine ?? log.lastLine;
    final first = step?.firstLine ?? log.firstLine;
    return _reading(
      pageId,
      read.check.id,
      () => log.lines(
        math.max(first, last - _toldFirst + 1),
        last,
        most: _bytesAtOnce,
        fromLast: true,
      ),
    );
  }

  /// Check [id] of review [pageId]: as it was last read, where it ended and its
  /// log came, or is kept; else as GitHub has it now. Runs in its turn of
  /// [_reads].
  ///
  /// Throws [AgentException] as [watch] fails.
  Future<_CheckRead> _readNow(int pageId, String id) async {
    if (_read[pageId]?[id] case final read? when read.isLast) return read;
    final row = _rowOf(pageId, id);
    final _CheckRead read;
    try {
      read = await _keptOf(pageId, id) ?? await _fromGitHub(pageId, id, row);
    } on GitHubException catch (error) {
      throw refusal(
        _PullLanes._lasting(error)
            ? AgentErrorKind.failed
            : AgentErrorKind.unavailable,
        'check $id of review $pageId can\'t be read: ${error.message}',
        says: error.says,
        at: error.until,
      );
    } on FileSystemException catch (error) {
      final full = DiskWrites.fullIn(error);
      if (full == null) rethrow;
      throw DiskWrites.refusal(full: full);
    }
    _refuseGone(pageId);
    read.onBase = _onBaseOf(pageId, read);
    return (_read[pageId] ??= {})[id] = read;
  }

  /// The number GitHub gives the check run whose row is [id], which is its
  /// job's too for one of Actions; null for a commit status.
  static int? _numberOf(String id) =>
      id.startsWith('run/') ? int.tryParse(id.substring('run/'.length)) : null;

  String _pathOf(int pageId, int job) => '${_folderOf(pageId)}/$job.log.gz';

  /// Check [id] of review [pageId] as its log was kept; null for none kept.
  Future<_CheckRead?> _keptOf(int pageId, String id) async {
    final job = _numberOf(id);
    if (job == null) return null;
    return switch (await KeptLog.at(_pathOf(pageId, job))) {
      final kept? => _withLog(id, kept),
      null => null,
    };
  }

  static _CheckRead _withLog(String id, KeptLog kept) => _CheckRead(
    check: ReviewCheck(
      id: id,
      commit: kept.commit,
      steps: kept.steps,
      log: ReviewCheckLog(
        state: ReviewCheckLogState.kept,
        firstLine: kept.firstLine,
        lastLine: kept.lastLine,
        missingBytes: kept.missingBytes == 0 ? null : kept.missingBytes,
      ),
    ),
    name: kept.name,
    state: kept.state,
    kept: kept,
    isLast: true,
  );

  /// Check [id] of review [pageId] as GitHub has it now, its [row] as last
  /// read; its log kept, where GitHub gives one.
  ///
  /// Throws [GitHubException], and [FileSystemException] where the disk keeps
  /// nothing.
  Future<_CheckRead> _fromGitHub(
    int pageId,
    String id,
    ReviewChecksRow? row,
  ) async {
    final github = _decisions.github;
    if (github == null) {
      throw const GitHubException(
        GitHubFailure.noLogin,
        'this server reads no GitHub',
      );
    }
    final number = _numberOf(id);
    if (number == null) {
      return _CheckRead(
        check: ReviewCheck(
          id: id,
          commit: row == null ? null : _reviews._checks.readOf(pageId)?.head,
          steps: const [],
          log: _noLog,
        ),
        name: row?.name,
        state: row?.state,
        kept: null,
        isLast: true,
      );
    }
    final repository = _repositoryOf(pageId);
    // One whose row wasn't read, as after the server's start, names its app
    // itself.
    if (!_reviews._checks.isJob(pageId, id)) {
      final run =
          (await github.read(
                '/repos/$repository/check-runs/$number',
              )).json!
              as Map<String, Object?>;
      if (run case {
        'app': {'slug': != 'github-actions'},
      }) {
        return _CheckRead(
          check: ReviewCheck(
            id: id,
            commit: run['head_sha'] as String?,
            steps: const [],
            log: _noLog,
            summary: switch (run) {
              {'output': {'summary': final String summary}}
                  when summary.trim().isNotEmpty =>
                summary,
              _ => null,
            },
          ),
          name: run['name'] as String?,
          state: _stateOf(run),
          kept: null,
          isLast: run['status'] == 'completed',
        );
      }
    }
    final job =
        (await github.read(
              '/repos/$repository/actions/jobs/$number',
            )).json!
            as Map<String, Object?>;
    final steps = stepsOf(job);
    final name = row?.name ?? '${job['name'] ?? id}';
    final commit = job['head_sha'] as String?;
    _CheckRead having(
      ReviewCheckLog log, {
      required bool isLast,
    }) => _CheckRead(
      check: ReviewCheck(id: id, commit: commit, steps: steps, log: log),
      name: name,
      state: _stateOf(job),
      kept: null,
      isLast: isLast,
    );
    if (job['status'] != 'completed') return having(_comes, isLast: false);
    final LogRead read;
    try {
      final log = await github.open(
        '/repos/$repository/actions/jobs/$number/logs',
      );
      read = await LogRead.of(
        log.map((bytes) {
          if (_reviews._closed) throw ReadsOver();
          _refuseGone(pageId);
          return bytes;
        }),
        steps: steps,
      );
    } on GitHubException catch (error) {
      return switch (error.status) {
        HttpStatus.gone => having(
          ReviewCheckLog(
            state: ReviewCheckLogState.gone,
            keptDays: await _daysOf(github, repository),
          ),
          isLast: true,
        ),
        // GitHub may name it a moment after its job's end.
        HttpStatus.notFound when steps.any(ranOf) => having(
          _comes,
          isLast: false,
        ),
        HttpStatus.notFound => having(_noLog, isLast: true),
        _ => throw error,
      };
    }
    final kept = await _files.run(pageId, () async {
      // Its close's removal of them came first.
      _refuseGone(pageId);
      return read.keep(
        _pathOf(pageId, number),
        name: name,
        commit: commit,
        state: _stateOf(job),
      );
    });
    return _withLog(id, kept);
  }

  static final _noLog = ReviewCheckLog(state: ReviewCheckLogState.none);
  static final _comes = ReviewCheckLog(state: ReviewCheckLogState.coming);

  /// How [read], a check run or a job as GitHub gives it, stands.
  static ReviewChecksState _stateOf(Map<String, Object?> read) =>
      read['status'] == 'completed'
      ? CheckEnd.of(read['conclusion'])?.stands ?? ReviewChecksState.neutral
      : ReviewChecksState.running;

  /// For how many days [repository] keeps its logs, as it's set now, read once
  /// while the server runs; null where GitHub doesn't let you read it, as it
  /// lets those who run the repository alone, or can't be read now.
  Future<int?> _daysOf(GitHubClient github, String repository) async {
    final name = repository.toLowerCase();
    if (_keptDays.containsKey(name)) return _keptDays[name];
    try {
      final read = await github.read(
        '/repos/$repository/actions/permissions/artifact-and-log-retention',
      );
      return _keptDays[name] = switch (read.json) {
        {'days': final int days} => days,
        _ => null,
      };
    } on GitHubException catch (error) {
      if (_PullLanes._lasting(error)) _keptDays[name] = null;
      return null;
    }
  }

  /// Asks how the base branch's checks stand, for check [id] of review
  /// [pageId], where it failed, once for the PR's head and the branch it goes
  /// into, and all that failed of it; then tells the devices that look at one
  /// ([_tellBase]). While a new head's is asked, what the same branch's last said
  /// stands. One GitHub fails to give now is logged, and asked again with the
  /// next read of a check that failed.
  void _askBase(int pageId, String id) {
    if (_reviews._closed ||
        _read[pageId]?[id]?.state != ReviewChecksState.failed) {
      return;
    }
    final row = _reviews._rows[pageId];
    if (row == null) return;
    final head = _reviews._github._pulls[pageId]?.headSha ?? row.head;
    final branch = _baseBranchOf(pageId);
    final last = _bases[pageId];
    if (last?.head != head || last?.branch != branch) {
      final before = last?.branch == branch && last?.ends != null ? last : null;
      final base = _BaseRead(head, branch, ends: before?.ends);
      _bases[pageId] = base;
      unawaited(_readBase(pageId, base, before: before));
    }
    _tellBase(pageId);
  }

  /// Reads [base], how review [pageId]'s base branch stands, for all that
  /// failed; where it can't be read now, [before], the same branch's last, is
  /// back in its place, to be asked again. Never throws.
  Future<void> _readBase(
    int pageId,
    _BaseRead base, {
    required _BaseRead? before,
  }) async {
    Map<String, ReviewCheckOnBase?>? ends;
    try {
      ends = await _baseOf(_repositoryOf(pageId), base.branch);
    } on Object catch (error) {
      _decisions._log(
        'review $pageId: its base branch\'s checks not read: $error',
      );
    }
    if (!identical(_bases[pageId], base)) return;
    if (ends != null) {
      base.ends = ends;
    } else if (before != null) {
      _bases[pageId] = before;
    } else {
      _bases.remove(pageId);
    }
    _tellBase(pageId);
  }

  /// How each check ended on [repository]'s branch [branch], by its name, at
  /// the newest commit there whose checks all did ([lastCheckedIn]): none for
  /// a branch with no checks, and null while each commit that has some still
  /// runs them.
  Future<Map<String, ReviewCheckOnBase?>?> _baseOf(
    String repository,
    String branch,
  ) async {
    final [owner, name] = repository.split('/');
    final (:sha, :runs) = lastCheckedIn(
      await _decisions.github!.graphql(
        baseChecksQuery,
        variables: {
          'owner': owner,
          'name': name,
          'branch': 'refs/heads/$branch',
        },
        nullsMissing: true,
      ),
    );
    if (sha == null) return runs ? null : const {};
    return endsByName(await _reviews._checks.readHead(repository, sha));
  }
}

/// A check as it was last read ([_OpenedChecks]).
final class _CheckRead {
  _CheckRead({
    required this.check,
    required this.name,
    required this.state,
    required this.kept,
    required this.isLast,
  });

  /// As its devices are told it, but for how it stands on the base branch.
  final ReviewCheck check;

  /// As GitHub names it; null where that isn't known.
  final String? name;

  /// How it stands; null where that isn't known.
  final ReviewChecksState? state;

  /// Its log, once it's kept.
  final KeptLog? kept;

  /// Whether it moves no more: it ended, and its log came, or won't.
  final bool isLast;

  /// Whether no other check of its commit has its [name], as that commit's
  /// checks last said; false until they did.
  var isAlone = false;

  /// How it stands on the base branch, as the devices that look at it were last
  /// told ([_OpenedChecks._tellBase]).
  ReviewCheckOnBase? onBase;
}

/// How the checks of [branch] stand, that a PR goes into, read for its [head]:
/// [ends] by their names, once they're read.
final class _BaseRead {
  _BaseRead(this.head, this.branch, {this.ends});

  final String head;
  final String branch;
  Map<String, ReviewCheckOnBase?>? ends;

  /// How the check named [name] stands there; null until it's read, and where
  /// the name doesn't tell.
  ReviewCheckOnBase? of(String name) => switch (ends) {
    final ends? when ends.containsKey(name) => ends[name],
    final _? => ReviewCheckOnBase.notThere,
    null => null,
  };
}
