part of 'decision_service.dart';

/// Whose code the server runs anything of (S961; github.md, *Whose code your
/// PC prepares*): the one rule asked by all that would, a review's packages'
/// preparing ([_HeadFolders]) and its languages' servers
/// ([ReviewService._asking]).
///
/// A pull request is read with git alone. What a name's card and its
/// definition read takes `pub get` and a language's server, and either runs
/// what the code brings, as you: a package's own analyzer plugin ran four
/// seconds after one of its files was opened. So the code of a pull request
/// waits, nothing of it run, until you press Prepare ([prepare]), unless you
/// work with who wrote it ([_worksWithYou]). Every other review's code is
/// yours: a chat's work, a team's, a branch of your own repository's.
///
/// The rule is asked as something would run, and its answer kept nowhere. What
/// it goes by moves, as a login comes to your Collaborators list, or a project
/// to another repository: then what waited goes on, and what may run no more
/// stops ([moved]).
final class _WhoseCode {
  _WhoseCode(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// The pull requests you pressed Prepare on ([PullRequestPrepared]).
  final _prepared = <_PullNamed>{};

  /// The repository on GitHub that each of your projects is on, in lower case,
  /// by the project's id: the one its view names ([ProjectView.gitHub]), as the
  /// projects tell it from the first ask on ([learn]).
  final _repositories = <int, String>{};

  /// Done once [_repositories] were read, or couldn't be; null before the first
  /// ask, and after one that failed, which the next asks again.
  Completer<void>? _learned;

  StreamSubscription<ProjectEvent>? _projects;

  /// Reads which repositories your projects are on, once, and follows them.
  /// Until it's done, a pull request that isn't yours waits.
  Future<void> learn() {
    if (_learned case final learned?) return learned.future;
    final learned = _learned = Completer<void>();
    final projects = _decisions.projects;
    if (projects == null || _reviews._closed) {
      learned.complete();
      return learned.future;
    }
    _projects = projects.watch().listen(
      (event) {
        _took(event);
        if (!learned.isCompleted) learned.complete();
      },
      onError: (Object error) => _decisions._log(
        'your projects\' repositories not read, so their collaborators\' pull '
        'requests wait for Prepare: $error',
      ),
      onDone: () {
        _learned = null;
        if (!learned.isCompleted) learned.complete();
      },
    );
    return learned.future;
  }

  /// Takes what the projects tell: all of them, or one that moved.
  void _took(ProjectEvent event) {
    final told = {
      if (event.projects == null)
        for (final MapEntry(:key, :value) in _repositories.entries)
          if (key != event.project?.id) key: value,
      for (final project in [...?event.projects, ?event.project])
        if (project.gitHub case final repository?)
          project.id: repository.toLowerCase(),
    };
    if (told.length == _repositories.length &&
        told.entries.every((each) => _repositories[each.key] == each.value)) {
      return;
    }
    _repositories
      ..clear()
      ..addAll(told);
    moved();
  }

  /// Follows the projects no more, as the reviews close.
  Future<void> close() async {
    await _projects?.cancel();
    if (_learned case final learned? when !learned.isCompleted) {
      learned.complete();
    }
  }

  /// Takes the [rows] kept, as the decisions' start reads them.
  void _take(List<PullRequestPrepared> rows) => _prepared
    ..clear()
    ..addAll([
      for (final row in rows) (repository: row.repository, number: row.number),
    ]);

  /// **Whose code is prepared by itself** (`their-code/p1` A): yours, an
  /// agent's of yours too, as it writes to GitHub by your login; and a
  /// collaborator's, as the PRs view of the project on the pull request's own
  /// repository counts them ([_PullLanes.laneIn]), whichever chat or link
  /// opened its review. On a repository that none of your projects is on, no
  /// list counts: its own members, and its owner, are nobody you work with.
  bool _worksWithYou(Review pull) {
    if (pull.byYou ?? false) return true;
    final (:repository, number: _) = _pullOf(pull);
    return _repositories.entries.any(
      (project) =>
          project.value == repository &&
          _reviews._lanes.laneIn(
                project.key,
                pull.author ?? '',
                pull.association,
              ) ==
              PullRequestLane.collaborators,
    );
  }

  /// Whether anything of review [pageId]'s code may be run, once what that
  /// goes by was read.
  Future<bool> letsRun(int pageId) async {
    if (!mayRun(pageId)) await learn();
    return mayRun(pageId);
  }

  /// [letsRun], as what was read by now has it: no, while your projects'
  /// repositories weren't.
  bool mayRun(int pageId) => switch (_reviews._rows[pageId]) {
    final row? => _mayRun(row),
    null => false,
  };

  /// Whether anything in [folder], one the languages read a review in, may be
  /// run: a pull request's reviews read it in one, and a team's unit's is of no
  /// review's row.
  bool mayRunIn(String folder) {
    for (final row in _reviews._rows.values) {
      if (row.worktree == folder) return _mayRun(row);
    }
    return true;
  }

  /// A pull request's reviews share its folder, so what lets one's code run
  /// there, by its last reading, lets another's.
  bool _mayRun(Review row) {
    if (row.source != ReviewSource.pr) return true;
    final pull = _pullOf(row);
    return _prepared.contains(pull) ||
        _worksWithYou(row) ||
        _reviews._rows.values.any(
          (each) =>
              each.source == ReviewSource.pr &&
              each.folder == row.folder &&
              _pullOf(each) == pull &&
              _worksWithYou(each),
        );
  }

  /// The pull request [row] reviews.
  static _PullNamed _pullOf(Review row) {
    final address = ReviewService._addressOf(row.url!)!;
    return (
      repository: '${address.owner}/${address.repository}'.toLowerCase(),
      number: address.number,
    );
  }

  /// Who wrote the pull request of review [pageId], as read last, while its
  /// code waits for you ([ReviewComing.waitsFor]); null for one that waits for
  /// nothing, as one with no file that a language's server here would read.
  String? waitsFor(int pageId) {
    if (mayRun(pageId)) return null;
    final languages = _decisions.languages;
    final files = _reviews._read[pageId]?.view.files ?? const <ReviewFile>[];
    final reads = files.any(
      (file) =>
          [file.path, ?file.from].any((path) => languages.of(path) != null),
    );
    return reads ? _reviews._rows[pageId]?.author ?? _ghost : null;
  }

  /// Whom GitHub names in place of an account that's gone.
  static const _ghost = 'ghost';

  /// What a hover, or a click for a name's definition, is refused with in
  /// review [pageId] while its code waits for you.
  AgentException refused(int pageId) => refusal(
    AgentErrorKind.unprepared,
    '${_reviews._rows[pageId]?.url} is from somebody the owner doesn\'t work '
    'with: nothing of it runs until they press Prepare',
    says: 'Its packages aren\'t prepared.',
  );

  /// Prepare, pressed on review [pageId]: its pull request's code may run from
  /// here on, across restarts, its later commits too, whichever review reads
  /// it. Nothing for one that may already.
  Future<void> prepare(int pageId) async {
    await _decisions._read.future;
    final pressed = await _decisions._write(() async {
      final row = _reviews._rows[pageId];
      if (row == null || _mayRun(row)) return false;
      final pull = _pullOf(row);
      await _decisions.withSession(
        (session) => PullRequestPrepared.db.insertRow(
          session,
          PullRequestPrepared(
            repository: pull.repository,
            number: pull.number,
            preparedAt: _decisions._now().toUtc(),
          ),
        ),
      );
      _prepared.add(pull);
      return true;
    });
    if (pressed) moved();
  }

  /// What the rule goes by moved: the packages that waited for it go on, the
  /// servers of a review whose code may run no more stop, and the devices hear
  /// what each pull request they show waits for.
  void moved() {
    _reviews._heads.letGo();
    for (final pageId in {
      for (final pages in _reviews._askedBy.values) ...pages,
    }) {
      if (_reviews._rows.containsKey(pageId) && !mayRun(pageId)) {
        unawaited(
          _reviews._servers
              .pause(ReviewService._serversHolderOf(pageId))
              .catchError((Object error) {
                _decisions._log(
                  'could not stop review $pageId\'s language servers: $error',
                );
              }),
        );
      }
    }
    for (final pageId in {
      ..._reviews._viewers.keys,
      ..._reviews._awaited.keys,
    }) {
      if (_reviews._rows[pageId]?.source == ReviewSource.pr) {
        _reviews._tellComing(pageId);
      }
    }
  }
}

/// A pull request by its repository, `owner/name` in lower case, and its
/// number.
typedef _PullNamed = ({String repository, int number});
