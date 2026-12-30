import 'dart:async';
import 'dart:convert';

import '../chats/chat_models.dart' show ChatModels;
import '../chats/record_cards.dart';
import '../decisions/decision_service.dart';
import '../decisions/held_page.dart';
import '../generated/protocol.dart';
import 'kept_reads.dart';
import 'project_feed.dart';

/// Every page of the projects watched (S173), archived chats' pages too, for
/// the fold of a project's others under a chat's Pages and Projects' Pages
/// count, which read them from the project's kept list alone
/// (`projects.watchArtifacts`): each page as [PageService.standing] has it,
/// and the questions asked on it as [DecisionService.standing] does. A
/// project's are read once its first watch asks for them ([read]), then
/// again as each moves ([PageService.moved], [DecisionService.moved]), and
/// told to its watches as they do ([feed]).
final class ProjectPages {
  ProjectPages(
    this.decisions, {
    required this.cards,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final DecisionService decisions;

  /// Whether it keeps them as a list of pages reads them, for the watches that
  /// take cards (S527, S1007): each page as its card ([HeldPage.card]), no
  /// review, as no list of pages shows one (A156), and of their questions those
  /// their pages count ([HeldPage.counted]), as their cards read them, waiting
  /// for no read of their commits (S545). Each is kept as it was made: a watch
  /// that begins is sent those, and every watch the same moves. Else each page
  /// and question whole, for the watches that take none, which wait for the
  /// questions' commits while they're read. Each way is kept apart, so that
  /// neither waits for the other's reads.
  final bool cards;

  final void Function(String message) _log;

  /// What each project's watches are told of its pages, beside its
  /// artifacts: each page as it moves, and each question asked on one,
  /// before the page that first lists it.
  final feed = ProjectFeed<ArtifactsEvent>();

  /// Each project whose pages are kept, by id: their first read.
  final _projects = <int, Future<void>>{};

  /// The pages kept, by id, none its agent dropped.
  final _pages = <int, HeldPage>{};

  /// The questions asked on the pages kept, by id, each as it's sent.
  final _questions = <int, ChatDecision>{};

  /// What every watch that takes cards was told of each, its snapshot being
  /// the cards kept: what moves of one is worked out once for them all.
  final _told = CardsTold();

  late final _pageReads = KeptReads<int, void>(_readPage);
  late final _questionReads = KeptReads<int, void>(_readQuestion);

  final _follows = <StreamSubscription<int>>[];
  var _closed = false;

  /// How long pages are read one after another before others go first
  /// (S1007): all of them are held, and reading them waits for nothing.
  static const _slice = Duration(milliseconds: 8);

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
    if (!cards) {
      await Future.wait([for (final id in ids) _pageReads.next(id)]);
      return;
    }
    final since = Stopwatch()..start();
    for (final id in ids) {
      if (!_lists(decisions.pages.rowOf(id))) continue;
      await _pageReads.next(id);
      if (since.elapsed < _slice) continue;
      await Future<void>.delayed(Duration.zero);
      since.reset();
    }
  }

  /// Whether page [row] is one it keeps: any, or, with [cards], one with a
  /// file, never a review.
  bool _lists(Page? row) => row != null && (!cards || row.hasFile);

  /// Project [projectId]'s pages kept, in the order they were opened, each as
  /// it's sent.
  List<ChatPageState> pagesOf(int projectId) => [
    for (final page in _keptOf(projectId)) ?page.sent(cards: cards),
  ];

  List<HeldPage> _keptOf(int projectId) => [
    for (final page in _pages.values)
      if (page.page.projectId == projectId) page,
  ]..sort((a, b) => a.page.id!.compareTo(b.page.id!));

  /// The questions asked on project [projectId]'s pages kept, in their
  /// pages' order.
  List<ChatDecision> questionsOf(int projectId) => [
    for (final page in _keptOf(projectId))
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
    if (!_lists(row) || !_projects.containsKey(row!.projectId)) return;
    unawaited(_pageReads.next(pageId));
  }

  /// A decision of a project kept moved: one asked on a page is read
  /// again, then its page, while the page doesn't list it yet.
  void _questionMoved(int decisionId) {
    final row = decisions.rowOf(decisionId);
    if (row == null || !_projects.containsKey(row.projectId)) return;
    final asks = decisions.pages.pageAsking(row);
    if (asks == null || !_lists(decisions.pages.rowOf(asks))) return;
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
      if (page?.sent(cards: cards) == null || _closed) return;
      final projectId = page!.page.projectId;
      if (!_projects.containsKey(projectId)) return;
      // A review no chat holds (S567) is no chat's page, and an app before
      // it reads none with no chat: it leaves the kept list untold. An
      // issue's page (S591) is never on it, as no chat's model holds one:
      // an app before it would read its kind as a file's.
      if (!ChatModels.shows(page, holdsNone: false)) {
        if (_pages.remove(pageId) case final was?) {
          was.questions.forEach(_forgetQuestion);
          _told.forgetPage(pageId);
        }
        return;
      }
      if (page.page.droppedAt != null) {
        final was = _pages.remove(pageId);
        if (was == null) return;
        page.questions.forEach(_forgetQuestion);
        _tellPage(was, page);
        _told.forgetPage(pageId);
        return;
      }
      for (final id in page.questionsFor(cards: cards)) {
        if (!_questions.containsKey(id)) await _questionReads.next(id);
      }
      if (_closed) return;
      final was = _pages[pageId];
      _pages[pageId] = page;
      _tellPage(was, page);
    } on Object catch (error) {
      _log('could not read page $pageId for its project: $error');
    }
  }

  void _forgetQuestion(int decisionId) {
    _questions.remove(decisionId);
    _told.forgetDecision(decisionId);
  }

  /// Tells page [now]'s project's watches of it, kept as [was] before, null
  /// for one not kept yet: what moved of its card, with [cards], else it whole
  /// once it changed.
  void _tellPage(HeldPage? was, HeldPage now) {
    final ({ChatPageState? card, ChatPageMove? move}) told;
    if (cards) {
      told = _told.page(now);
    } else {
      if (was != null && _same(was.whole, now.whole!)) return;
      told = (card: now.whole, move: null);
    }
    _tell(now.page.projectId, switch (told) {
      (:final card?, move: _) => ArtifactsEvent(
        kind: ArtifactsEventKind.page,
        page: card,
      ),
      (card: _, :final move?) => ArtifactsEvent(
        kind: ArtifactsEventKind.pageMoved,
        pageMove: move,
      ),
      _ => null,
    });
  }

  /// Reads question [decisionId] as a chat's model holds it, and keeps it,
  /// telling its project's watches when it changed. One that can't be read
  /// stays as it was, logged. With [cards], as its card reads it, without its
  /// commits, and only while its page counts it
  /// ([DecisionService.isCounted]): one that settles is told so, then kept no
  /// more, and comes as its card once it's counted again.
  Future<void> _readQuestion(int decisionId) async {
    try {
      final question = await decisions.standing(
        decisionId,
        commits: !cards,
      );
      if (question == null || _closed) return;
      final projectId = question.decision.projectId;
      if (!_projects.containsKey(projectId)) return;
      if (cards) return _keepCard(projectId, question);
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

  void _keepCard(int projectId, ChatDecision question) {
    final id = question.decision.id!;
    final counted = decisions.isCounted(question.decision);
    if (!counted && !_questions.containsKey(id)) return;
    final (:card, :move) = _told.decision(question);
    if (counted) {
      if (card != null || move != null) {
        _questions[id] = card ?? RecordCards.decision(question);
      }
    } else {
      _forgetQuestion(id);
    }
    _tell(projectId, switch ((card, move)) {
      (final card?, _) => ArtifactsEvent(
        kind: ArtifactsEventKind.question,
        question: card,
      ),
      (_, final move?) => ArtifactsEvent(
        kind: ArtifactsEventKind.questionMoved,
        questionMove: move,
      ),
      _ => null,
    });
  }

  void _tell(int projectId, ArtifactsEvent? event) {
    if (event != null) feed.tell(projectId, event);
  }

  static bool _same(Object? was, Object now) =>
      was != null && jsonEncode(was) == jsonEncode(now);
}
