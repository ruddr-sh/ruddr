import 'dart:async';
import 'dart:convert';

import '../chats/chat_models.dart' show ChatModels;
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import 'kept_reads.dart';
import 'project_feed.dart';

/// Every page of the projects watched, as a chat's model holds it (S173),
/// archived chats' pages too, for the fold of a project's others under a
/// chat's Pages and Projects' Pages count, which read them from the
/// project's kept list alone (`projects.watchArtifacts`): each page as
/// [PageService.standing] writes it for a chat's model, and each question
/// asked on it as [DecisionService.standing] does. A project's are read
/// once its first watch asks for them ([read]), then again as each moves
/// ([PageService.moved], [DecisionService.moved]), and told to its
/// watches as they do ([feed]).
final class ProjectPages {
  ProjectPages(
    this.decisions, {
    required this.commits,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final DecisionService decisions;

  /// Whether its questions are whole, with their commits, for the watches
  /// that take no cards, which wait for them while they're read; else as
  /// their cards read them, waiting for no read of their commits (S545).
  /// Each way is kept apart, so that neither waits for the other's reads.
  final bool commits;

  final void Function(String message) _log;

  /// What each project's watches are told of its pages, beside its
  /// artifacts: each page as it moves, and each question asked on one,
  /// before the page that first lists it.
  final feed = ProjectFeed<ArtifactsEvent>();

  /// Each project whose pages are kept, by id: their first read.
  final _projects = <int, Future<void>>{};

  /// The pages kept, by id, none its agent dropped.
  final _pages = <int, ChatPageState>{};

  /// The questions asked on the pages kept, by id.
  final _questions = <int, ChatDecision>{};

  late final _pageReads = KeptReads<int, void>(_readPage);
  late final _questionReads = KeptReads<int, void>(_readQuestion);

  final _follows = <StreamSubscription<int>>[];
  var _closed = false;

  /// Reads project [projectId]'s pages, the first time it's asked, and
  /// keeps them as they move from then on.
  Future<void> read(int projectId) =>
      _projects[projectId] ??= _readProject(projectId);

  Future<void> _readProject(int projectId) async {
    if (_follows.isEmpty) {
      _follows
        ..add(decisions.pages.moved.listen(_pageMoved))
        ..add(decisions.moved.listen(_questionMoved));
    }
    final ids = await decisions.pages.ofProject(projectId);
    await Future.wait([for (final id in ids) _pageReads.next(id)]);
  }

  /// Project [projectId]'s pages kept, in the order they were opened.
  List<ChatPageState> pagesOf(int projectId) => [
    for (final page in _pages.values)
      if (page.page.projectId == projectId) page,
  ]..sort((a, b) => a.page.id!.compareTo(b.page.id!));

  /// The questions asked on project [projectId]'s pages kept, in their
  /// pages' order.
  List<ChatDecision> questionsOf(int projectId) => [
    for (final page in pagesOf(projectId))
      for (final id in page.questions) ?_questions[id],
  ];

  /// Stops following the pages, once the reads under way end, and ends
  /// every watch.
  Future<void> close() async {
    _closed = true;
    for (final follow in _follows) {
      await follow.cancel();
    }
    await _pageReads.ended;
    await _questionReads.ended;
    await feed.close();
  }

  /// A page of a project kept moved: it's read again.
  void _pageMoved(int pageId) {
    final row = decisions.pages.rowOf(pageId);
    if (row == null || !_projects.containsKey(row.projectId)) return;
    unawaited(_pageReads.next(pageId));
  }

  /// A decision of a project kept moved: one asked on a page is read
  /// again, then its page, while the page doesn't list it yet.
  void _questionMoved(int decisionId) {
    final row = decisions.rowOf(decisionId);
    if (row == null || !_projects.containsKey(row.projectId)) return;
    final asks = decisions.pages.pageAsking(row);
    if (asks == null) return;
    unawaited(() async {
      await _questionReads.next(decisionId);
      if (!(_pages[asks]?.questions.contains(decisionId) ?? false)) {
        await _pageReads.next(asks);
      }
    }());
  }

  /// Reads page [pageId] as a chat's model holds it, then each question it
  /// lists that isn't kept, and keeps it, telling its project's watches
  /// when it changed: one its agent dropped leaves, told once more, its
  /// row saying so. One that can't be read stays as it was, logged.
  Future<void> _readPage(int pageId) async {
    try {
      final page = await decisions.pages.standing(pageId);
      if (page == null || _closed) return;
      final projectId = page.page.projectId;
      if (!_projects.containsKey(projectId)) return;
      // A review no chat holds (S567) is no chat's page, and an app before
      // it reads none with no chat: it leaves the kept list untold. An
      // issue's page (S591) is never on it, as no chat's model holds one:
      // an app before it would read its kind as a file's.
      if (!ChatModels.shows(page, holdsNone: false)) {
        if (_pages.remove(pageId) case final was?) {
          was.questions.forEach(_questions.remove);
        }
        return;
      }
      if (page.page.droppedAt != null) {
        if (_pages.remove(pageId) == null) return;
        page.questions.forEach(_questions.remove);
        _tell(
          projectId,
          ArtifactsEvent(kind: ArtifactsEventKind.page, page: page),
        );
        return;
      }
      for (final id in page.questions) {
        if (!_questions.containsKey(id)) await _questionReads.next(id);
      }
      if (_closed) return;
      final was = _pages[pageId];
      _pages[pageId] = page;
      if (_same(was, page)) return;
      _tell(
        projectId,
        ArtifactsEvent(kind: ArtifactsEventKind.page, page: page),
      );
    } on Object catch (error) {
      _log('could not read page $pageId for its project: $error');
    }
  }

  /// Reads question [decisionId] as a chat's model holds it, and keeps it,
  /// telling its project's watches when it changed. One that can't be read stays as it
  /// was, logged. With its commits only with [commits].
  Future<void> _readQuestion(int decisionId) async {
    try {
      final question = await decisions.standing(
        decisionId,
        commits: commits,
      );
      if (question == null || _closed) return;
      final projectId = question.decision.projectId;
      if (!_projects.containsKey(projectId)) return;
      final was = _questions[decisionId];
      _questions[decisionId] = question;
      if (_same(was, question)) return;
      _tell(
        projectId,
        ArtifactsEvent(kind: ArtifactsEventKind.question, question: question),
      );
    } on Object catch (error) {
      _log('could not read decision $decisionId for its project: $error');
    }
  }

  void _tell(int projectId, ArtifactsEvent event) =>
      feed.tell(projectId, event);

  static bool _same(Object? was, Object now) =>
      was != null && jsonEncode(was) == jsonEncode(now);
}
