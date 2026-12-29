import 'dart:async';
import 'dart:convert';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../projects/kept_reads.dart';
import '../projects/project_feed.dart';
import '../projects/project_pages.dart';
import 'record_cards.dart';

/// Every chat's artifacts, kept as its record told them (S171), for each
/// project's Pages and the fold of the project's others under a chat's
/// Pages: read from the chat's links ([links]; S103, S113), each chat once,
/// then again only as its record may tell more, which [read] and [grew] are
/// called for, and moved with their chat as it joins a project or leaves it.
/// A chat's own Pages is answered from that same read ([linksOf]; S808). A
/// watch of a project sends them all at once, with the project's [pages]
/// (S173), then each chat's change, and each of its pages' and their
/// questions'. A restart builds them once from what each chat's links
/// reading kept on disk, reading on only what was added since.
final class ChatArtifacts {
  ChatArtifacts({
    required this.agents,
    required this.links,
    required this.isFollowed,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final AgentService agents;

  /// Chat `chatId`'s artifacts and links, as its Pages reads them.
  final Future<ChatLinks> Function(int chatId) links;

  /// Whether chat `chatId`'s record is followed as its agent writes it, so
  /// that [grew] is told of all it may tell.
  final bool Function(int chatId) isFollowed;

  final void Function(String message) _log;

  /// Each chat's artifacts as last read, and the project they were told
  /// in, by its id.
  final _kept = <int, ({int? projectId, List<ArtifactLink> artifacts})>{};

  /// Each chat's reads, one after another.
  late final _reads = KeptReads<int, ChatLinks?>(_readNow);

  /// Each chat's newest read, under way or done; none for one that failed.
  final _newest = <int, Future<ChatLinks?>>{};
  StreamSubscription<int>? _removed;

  final _feed = ProjectFeed<ArtifactsEvent>();

  /// Every project's pages, which its watch sends beside its artifacts
  /// (S173), as `run` wires them, before any watch; none without: their
  /// questions as their cards read them, for a watch that takes cards, and
  /// [wholePages]' whole, with their commits, for one that takes none, each
  /// read apart (S545).
  ProjectPages? pages;
  ProjectPages? wholePages;

  StreamSubscription<ChatChange>? _chats;
  var _closed = false;

  /// Follows the chats, which move their artifacts with them.
  void start() {
    _chats = agents.chatChanges.listen(_moved);
    _removed = agents.linksRemoved.listen(grew);
  }

  /// Stops following the chats, once the reads under way end, and ends
  /// every watch.
  Future<void> close() async {
    _closed = true;
    await _chats?.cancel();
    await _removed?.cancel();
    await _reads.ended;
    await _feed.close();
  }

  /// Reads chat [chatId]'s artifacts again, after its read under way, one
  /// for all that ask meanwhile, and tells its project's watches when they
  /// changed: its artifacts as they are now, or null for a chat this
  /// server doesn't have, or whose read failed, which is logged.
  Future<List<ArtifactLink>?> read(int chatId) async =>
      (await _next(chatId))?.artifacts;

  Future<ChatLinks?> _next(int chatId) {
    final read = _newest[chatId] = _reads.next(chatId);
    unawaited(
      read.then((links) {
        if (links == null && identical(_newest[chatId], read)) {
          _newest.remove(chatId);
        }
      }),
    );
    return read;
  }

  /// Whether chat [chatId]'s record was read, or is, as [linksOf] answers
  /// from.
  bool isHeld(int chatId) => _newest.containsKey(chatId);

  /// Chat [chatId]'s record may tell another link or artifact, as its
  /// agent's turn ended, its last words holding its links, or you took one
  /// off its Pages: it's read again, once it was read at all, so that none
  /// waits for it as its Pages opens (S808).
  void grew(int chatId) {
    if (isHeld(chatId)) unawaited(_next(chatId));
  }

  /// Chat [chatId]'s artifacts and links, as its Pages lists them (S103):
  /// from its last read while its record is followed ([isFollowed]), which
  /// is read again as it tells more ([grew]); read now for any other, whose
  /// record another program may write.
  Future<ChatLinks> linksOf(int chatId) async {
    final read = isFollowed(chatId)
        ? await (_newest[chatId] ?? _next(chatId))
        : null;
    return read ?? links(chatId);
  }

  Future<ChatLinks?> _readNow(int chatId) async {
    if (_closed || agents.chat(chatId) == null) return null;
    final ChatLinks read;
    try {
      read = await links(chatId);
    } on Object catch (error) {
      _log('could not read chat $chatId\'s artifacts: $error');
      return null;
    }
    // The project as the chat is in it now, which a move meanwhile told.
    final chat = agents.chat(chatId);
    if (chat == null) return null;
    _keep(chatId, chat.projectId, read.artifacts);
    return read;
  }

  /// Keeps [artifacts] as chat [chatId]'s, in project [projectId], and
  /// tells each project whose artifacts that changes.
  void _keep(int chatId, int? projectId, List<ArtifactLink> artifacts) {
    final was = _kept[chatId];
    _kept[chatId] = (projectId: projectId, artifacts: artifacts);
    if (was == null) {
      if (artifacts.isNotEmpty) _tell(projectId, chatId, artifacts);
    } else if (was.projectId != projectId) {
      if (was.artifacts.isNotEmpty) _tell(was.projectId, chatId, []);
      if (artifacts.isNotEmpty) _tell(projectId, chatId, artifacts);
    } else if (!_same(was.artifacts, artifacts)) {
      _tell(projectId, chatId, artifacts);
    }
  }

  /// Chat [change]'s artifacts go with it: into its project as it joins
  /// one, out of the one it leaves, and out as it's deleted. A chat never
  /// read is read once asked.
  void _moved(ChatChange change) {
    final chatId = change.chat.id!;
    if (change.gone) _newest.remove(chatId);
    final was = _kept[chatId];
    if (was == null) return;
    if (change.gone) {
      _kept.remove(chatId);
      if (was.artifacts.isNotEmpty) _tell(was.projectId, chatId, []);
      return;
    }
    _keep(chatId, change.chat.projectId, was.artifacts);
  }

  void _tell(int? projectId, int chatId, List<ArtifactLink> artifacts) {
    if (projectId == null) return;
    _feed.tell(
      projectId,
      ArtifactsEvent(
        kind: ArtifactsEventKind.changed,
        chatId: chatId,
        artifacts: artifacts,
      ),
    );
  }

  static bool _same(List<ArtifactLink> a, List<ArtifactLink> b) =>
      jsonEncode(a) == jsonEncode(b);

  /// Project [projectId]'s artifacts (S113; pages.md, The rows keep their
  /// groups): every one of its chats', each naming its chat, the newest
  /// first, from what's kept, a chat never read read first. An artifact
  /// two chats tell comes once for each. None for a project with no chat
  /// here. While the server starts, it waits for the chat rows.
  Future<List<ArtifactLink>> of(int projectId) async {
    await _read(projectId);
    return _listOf(projectId);
  }

  /// Project [projectId]'s kept list as `projects.watchArtifacts` streams
  /// it (S171, S173): all of it at once, its artifacts as [of] gives them
  /// and its pages as [pages] keeps them, with their questions, then each
  /// chat's whose change, its artifacts in the project whole, and each
  /// page and question as it moves. With [cards], each page and question
  /// as its card reads it, then what moved of it (S527; RecordCards),
  /// else each question whole, as [wholePages] keep them (S545).
  Stream<ArtifactsEvent> watch(int projectId, {bool cards = false}) {
    final pages = cards ? this.pages : wholePages;
    final watched = _feed.watch(
      projectId,
      before: () async {
        await Future.wait([_read(projectId), ?pages?.read(projectId)]);
      },
      snapshot: () => ArtifactsEvent(
        kind: ArtifactsEventKind.snapshot,
        artifacts: _listOf(projectId),
        pages: pages?.pagesOf(projectId) ?? const [],
        questions: pages?.questionsOf(projectId) ?? const [],
      ),
      beside: pages?.feed,
    );
    if (!cards) return watched;
    final told = CardsTold();
    return watched
        .map((event) => _asCards(event, told))
        .where((event) => event != null)
        .cast<ArtifactsEvent>();
  }

  /// [event] as a watch that names cards takes it, [told] holding what it
  /// told of each page and question (S527): a page or a question it holds
  /// not yet as its card, else as what moved of it, none when nothing did;
  /// a page its agent dropped, told once more, is held no more.
  static ArtifactsEvent? _asCards(ArtifactsEvent event, CardsTold told) {
    switch (event.kind) {
      case ArtifactsEventKind.snapshot:
        return event.copyWith(
          pages: [
            for (final page in event.pages ?? const <ChatPageState>[])
              told.page(page, again: true).card!,
          ],
          questions: [
            for (final question in event.questions ?? const <ChatDecision>[])
              told.decision(question, again: true).card!,
          ],
        );
      case ArtifactsEventKind.page:
        final page = event.page!;
        final (:card, :move) = told.page(page);
        if (page.page.droppedAt != null) told.forgetPage(page.page.id!);
        if (card != null) return event.copyWith(page: card);
        if (move == null) return null;
        return ArtifactsEvent(
          kind: ArtifactsEventKind.pageMoved,
          pageMove: move,
        );
      case ArtifactsEventKind.question:
        final (:card, :move) = told.decision(event.question!);
        if (card != null) return event.copyWith(question: card);
        if (move == null) return null;
        return ArtifactsEvent(
          kind: ArtifactsEventKind.questionMoved,
          questionMove: move,
        );
      case ArtifactsEventKind.changed ||
          ArtifactsEventKind.pageMoved ||
          ArtifactsEventKind.questionMoved ||
          ArtifactsEventKind.unknown:
        return event;
    }
  }

  /// Reads each chat of project [projectId] never read, once the chat
  /// rows are.
  Future<void> _read(int projectId) async {
    if (!agents.isLoaded) await agents.loaded;
    await Future.wait([
      for (final chat in agents.chats.values)
        if (chat.projectId == projectId && !_kept.containsKey(chat.id))
          read(chat.id!),
    ]);
  }

  List<ArtifactLink> _listOf(int projectId) =>
      [
        for (final chat in agents.chats.values)
          if (chat.projectId == projectId) ...?_kept[chat.id]?.artifacts,
      ]..sort((a, b) {
        final byTime = b.at.compareTo(a.at);
        if (byTime != 0) return byTime;
        final byUrl = a.url.compareTo(b.url);
        return byUrl != 0 ? byUrl : (a.chatId ?? 0).compareTo(b.chatId ?? 0);
      });
}
