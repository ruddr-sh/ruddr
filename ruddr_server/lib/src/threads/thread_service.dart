import 'dart:async';

import '../agents/agent_machine.dart' show ForYouKind;
import '../agents/agent_service.dart';
import '../agents/send_once.dart' show SendAttempt;
import '../chats/chat_list.dart';
import '../decisions/code_lines.dart' show linesShown;
import '../decisions/decision_service.dart' show DecisionService;
import '../decisions/thread_file.dart';
import '../generated/protocol.dart';
import '../team/team_service.dart';
import '../transcripts/adapter.dart' show oneLine;
import '../transcripts/answered.dart' show isAgentWords;
import '../transcripts/chat_tail.dart';
import '../transcripts/thread_routing.dart';
import '../transcripts/transcript_service.dart';
import 'words_quoted.dart';
import '../serial.dart';

/// The place Files' note on lines is on (S132): its worktree, by its full
/// path, its file from there, its first and last line, from 1, and their
/// text then.
typedef ThreadPlace = ({
  String folder,
  String path,
  int first,
  int last,
  List<String> lines,
});

/// A chat's threads (S94; docs/features/threads.md): a topic, started from
/// one of the chat's messages or from nothing, by you or its agent, its
/// messages, and who resolved it and when; or one on a file's lines, as
/// Files' note is (S132).
///
/// Your message in a thread goes to the chat's agent tagged with it
/// ([threadTag]), as the chat's box sends one, the chat's draft kept; the
/// turn it starts answers in the thread, and one taken mid-turn is the
/// thread's alone ([ThreadRouting]). The rows and their spans, the bytes of
/// their lines in the chat's transcripts, are in the database; never their
/// words (SPEC §6). Its agent's messages through `ruddr thread`, which no
/// transcript holds as its words, are in the server's data directory,
/// `threads/<chat>/t<number>.jsonl`: a JSON line for each, as a page's
/// thread is kept, after the words of its message it started on, when you
/// selected some (S409): a message's words, never the database's either.
///
/// The chat shows a thread's line alone ([chatLinesOf]); its pages leave
/// its lines out, and [page] reads them. Its row says whether it waits on
/// you, as the Threads door counts it, and whether a message of its agent's
/// is unread; the chat's row names the thread with its news, its list's
/// dot told for an agent's message in a thread you wrote in, or one it
/// started (p4 B), and says whether it has threads and how many wait on
/// you, which its Threads door stands on until its stream brings them
/// (S377).
final class ThreadService implements ThreadIndex {
  ThreadService({
    required this.directory,
    required this.withSession,
    required this.agents,
    required this.transcripts,
    required this.team,
    required this.list,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// The server's data directory, where `threads/` is.
  final String directory;
  final WithSession withSession;
  final AgentService agents;
  final TranscriptService transcripts;

  /// Who calls `ruddr thread`, by its token.
  final TeamService team;

  /// The rail's rows: their tails tell the threads' lines, and each row
  /// names its chat's thread with news and how its threads stand.
  final ChatList list;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Every thread, by its row's id.
  final _threads = <int, ChatThread>{};

  /// Each thread's id by its chat and number.
  final _ids = <({int chatId, int number}), int>{};

  /// Each chat's threads' spans.
  final _spans = <int, List<ThreadSpan>>{};

  /// The words of its message each thread started on (S409), by its row's
  /// id, as its file keeps them: none for one started from a whole
  /// message or from nothing.
  final _words = <int, QuotedWords>{};

  final _changes =
      StreamController<({int chatId, ChatThread thread})>.broadcast(
        sync: true,
      );
  final _chatLines = StreamController<({int chatId, ChatItem line})>.broadcast(
    sync: true,
  );

  /// The worktrees whose anchored threads went with their chats
  /// ([forgetChats]), for Files' margins ([watchAt]).
  final _gone = StreamController<Set<String>>.broadcast(sync: true);
  final _read = Completer<void>();
  StreamSubscription<({int chatId, TailEvent event})>? _tail;
  final _writes = Serial();

  /// Reads the threads and their spans, then follows the chats' tails.
  /// Call it after the chats load and before the rail's rows start: a
  /// tail's first lines find their threads.
  Future<void> start() async {
    final (rows, spans) = await withSession(
      (session) async => (
        await ChatThread.db.find(session, orderBy: (t) => t.id),
        await ThreadSpan.db.find(session, orderBy: (t) => t.id),
      ),
    );
    for (final row in rows) {
      _keep(row);
    }
    for (final span in spans) {
      (_spans[span.chatId] ??= []).add(span);
    }
    await _readWords(rows);
    if (!_read.isCompleted) _read.complete();
    transcripts.threads = this;
    agents.threads = this;
    _tail = list.tailEvents.listen(_onTail);
    for (final chatId in {for (final row in rows) row.chatId}) {
      _tellRow(chatId);
    }
    // The runs whose lines, or end, came while the server was away.
    _inTurn(_settleOpen);
  }

  /// Forgets the threads of [chatIds], deleted (S101; agents.md, Delete):
  /// their rows and spans, and what's kept of them here. A Files margin
  /// that showed one of them is told its worktree's threads again
  /// ([watchAt]; S132).
  Future<void> forgetChats(Iterable<int> chatIds) async {
    await _read.future;
    final ids = chatIds.toSet();
    if (ids.isEmpty) return;
    await withSession((session) async {
      await ThreadSpan.db.deleteWhere(
        session,
        where: (t) => t.chatId.inSet(ids),
      );
      await ChatThread.db.deleteWhere(
        session,
        where: (t) => t.chatId.inSet(ids),
      );
    });
    final folders = {
      for (final thread in _threads.values)
        if (ids.contains(thread.chatId)) ?thread.folder,
    };
    _words.removeWhere((id, _) => ids.contains(_threads[id]?.chatId));
    _threads.removeWhere((_, thread) => ids.contains(thread.chatId));
    _ids.removeWhere((key, _) => ids.contains(key.chatId));
    _spans.removeWhere((chatId, _) => ids.contains(chatId));
    if (folders.isNotEmpty && !_gone.isClosed) _gone.add(folders);
  }

  /// Completes once what the threads were told so far is kept: the tails'
  /// spans and their agent's words, and the calls under way.
  Future<void> get written => _writes.idle;

  Future<void> close() async {
    await _tail?.cancel();
    await _writes.idle;
    await _changes.close();
    await _chatLines.close();
    await _gone.close();
  }

  /// Chat [chatId]'s thread of [number], as `t4` names it, by its row's
  /// id; null for none.
  int? threadIdOf(int chatId, int number) =>
      _ids[(chatId: chatId, number: number)];

  @override
  TaggedThread? taggedOf(int chatId, int number) =>
      switch (threadIdOf(chatId, number)) {
        final id? => (id: id, words: _words[id]),
        null => null,
      };

  @override
  List<ThreadSpan> spansOf(int chatId) => _spans[chatId] ?? const [];

  /// Chat [chatId]'s threads in the order they were started, then each
  /// change to one, a new one included (threads.watch). The stream ends
  /// with no error when the server stops.
  Stream<ThreadEvent> watch(int chatId) {
    StreamSubscription<({int chatId, ChatThread thread})>? changes;
    var cancelled = false;
    late final StreamController<ThreadEvent> controller;
    controller = StreamController<ThreadEvent>(
      onListen: () async {
        await _read.future;
        if (cancelled) return;
        controller.add(
          ThreadEvent(
            kind: ThreadEventKind.snapshot,
            threads: threadsOf(chatId),
          ),
        );
        changes = _changes.stream
            .where((change) => change.chatId == chatId)
            .listen(
              (change) => controller.add(
                ThreadEvent(
                  kind: ThreadEventKind.changed,
                  thread: _view(change.thread),
                ),
              ),
              onDone: controller.close,
            );
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// The threads on lines of the files of worktree [folder] (S132; Files'
  /// margin), each chat's, in the order they were started, then each
  /// change to one, a new one included; and a snapshot again once some
  /// went with their chat, deleted ([forgetChats]). The stream ends with
  /// no error when the server stops.
  Stream<ThreadEvent> watchAt(String folder) {
    StreamSubscription<({int chatId, ChatThread thread})>? changes;
    StreamSubscription<Set<String>>? gone;
    var cancelled = false;
    late final StreamController<ThreadEvent> controller;
    ThreadEvent snapshot() => ThreadEvent(
      kind: ThreadEventKind.snapshot,
      threads: [
        for (final row
            in _threads.values.toList()..sort((a, b) => a.id!.compareTo(b.id!)))
          if (row.folder == folder) _view(row),
      ],
    );
    controller = StreamController<ThreadEvent>(
      onListen: () async {
        await _read.future;
        if (cancelled) return;
        controller.add(snapshot());
        gone = _gone.stream
            .where((folders) => folders.contains(folder))
            .listen((_) => controller.add(snapshot()));
        changes = _changes.stream
            .where((change) => change.thread.folder == folder)
            .listen(
              (change) => controller.add(
                ThreadEvent(
                  kind: ThreadEventKind.changed,
                  thread: _view(change.thread),
                ),
              ),
              onDone: controller.close,
            );
      },
      onCancel: () async {
        cancelled = true;
        await gone?.cancel();
        await changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Moves the threads on lines of files in [from], that folder or one in
  /// it, to the same place in [to] (S132), as a project's rename moves its
  /// folder (ProjectRenames); with [only], those of its ids alone. All or
  /// none: one transaction writes them, as [AgentService.moveFolder]
  /// writes the chats', and a failure leaves each where it was, so a
  /// rename's undo, which takes back what this returns, has nothing else
  /// to take back. Once written, each moved is told as a change, and a
  /// Files margin following a folder they left is told its threads again.
  /// Returns their ids.
  Future<List<int>> moveFolder(
    String from,
    String to, {
    Set<int>? only,
  }) async {
    await _read.future;
    return _write(() async {
      final left = <String>{};
      final moving = <ChatThread>[];
      for (final row in _threads.values) {
        final folder = row.folder;
        if (folder == null ||
            (folder != from && !folder.startsWith('$from/')) ||
            !(only?.contains(row.id) ?? true)) {
          continue;
        }
        moving.add(row.copyWith(folder: '$to${folder.substring(from.length)}'));
        left.add(folder);
      }
      if (moving.isEmpty) return const <int>[];
      await withSession(
        (session) => session.db.transaction((transaction) async {
          for (final row in moving) {
            await ChatThread.db.updateRow(
              session,
              row,
              columns: (t) => [t.folder],
              transaction: transaction,
            );
          }
        }),
      );
      for (final row in moving) {
        _keep(row);
        _tell(row);
      }
      if (!_gone.isClosed) _gone.add(left);
      return [for (final row in moving) row.id!];
    });
  }

  /// Done once the threads were read, as [threadsOf] needs them (S154).
  Future<void> get ready => _read.future;

  /// Each chat whose [threadsOf] moved, as one of its threads changes or
  /// comes (S154).
  Stream<int> get moved => _changes.stream.map((change) => change.chatId);

  /// Chat [chatId]'s threads now, in the order they were started.
  List<ChatThread> threadsOf(int chatId) => [
    for (final row
        in _threads.values.toList()
          ..sort((a, b) => a.number.compareTo(b.number)))
      if (row.chatId == chatId) _view(row),
  ];

  /// The page of thread [threadId]'s messages ending at the cursor
  /// [before], or its newest (threads.page), as a chat's pages read: the
  /// message it started from, yours, the turns they started and its
  /// agent's messages through `ruddr thread`, each item marked with it;
  /// and the chat's lines of its switches at a limit met in those turns
  /// (S549; AgentService.switchLinesIn), a limit's in place of the agent's
  /// own line of it, and of its runs of tries of a lost connection or
  /// capacity whose tries those turns hold (AgentService
  /// .lostConnectionLinesOf), in place of what they drew, as the chat's
  /// pages hold them; a limit no thread was recorded for, as one kept
  /// before S549, its line in the place of its item there, with the lines
  /// of its wait, its switch and its answer after it (AgentService
  /// .unplacedLimitsOf).
  ///
  /// Throws [AgentException]: `notFound` for no such thread, `invalid` for
  /// a cursor the server didn't make.
  Future<ChatPage> page(int threadId, {String? before}) async {
    await _read.future;
    final row = _rowOf(threadId);
    try {
      return await transcripts.threadPage(
        row.chatId,
        threadId,
        recorded: [
          ...await _messagesOf(row),
          ...agents.switchLinesIn(row.chatId, threadId),
        ],
        runs: agents.lostConnectionLinesOf(row.chatId),
        unplaced: agents.unplacedLimitsOf(row.chatId),
        before: before,
      );
    } on FormatException catch (error) {
      throw _invalid('not a page cursor of thread $threadId: ${error.message}');
    }
  }

  /// The lines chat [chatId]'s pages take for its threads: each one's
  /// line, under the message it started from, else where it started.
  List<ChatItem> chatLinesOf(int chatId) => [
    for (final row in _threads.values)
      if (row.chatId == chatId) _lineOf(row),
  ];

  /// Each thread's line as it starts, and each message of its agent's
  /// through `ruddr thread`, marked with its thread, for its chat's live
  /// stream.
  Stream<({int chatId, ChatItem line})> get chatLines => _chatLines.stream;

  /// Starts a thread in chat [chatId] with your [text] and its [images],
  /// sent to its agent tagged with it (threads.start): from the chat's
  /// message [fromItem], by its item's id, or from nothing; titled
  /// [topic], else by your first words. On the [words] you selected in
  /// that message (S409; docs.md, A note on words), its file keeps them,
  /// its row carries them, and its agent is told them after your words:
  /// `on the words “…”`. On [place], a file's lines, as
  /// Files' note is (S132), its row keeps them, and its agent is told
  /// them after your words: `on <file>:<first>-<last> in <worktree>:`,
  /// then the lines numbered, as a review's note shows them
  /// ([linesShown]). The chat's draft stays. Returns the thread.
  ///
  /// Throws [AgentException]: `notFound` for no such chat, or a [fromItem]
  /// its transcripts don't hold; `invalid` for no words; and what
  /// [AgentService.sendToChat] throws, which starts no thread.
  Future<ChatThread> begin(
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    QuotedWords? words,
    List<ChatImage> images = const [],
    ThreadPlace? place,
    List<MessageChip> chips = const [],
  }) async {
    await _read.future;
    if (agents.chat(chatId) == null) throw _notFound('no chat $chatId');
    final said = text.trim();
    if (said.isEmpty && images.isEmpty) {
      throw _invalid('a thread starts with your words');
    }
    return _write(() async {
      final from = fromItem == null
          ? null
          : await transcripts.lineOf(chatId, fromItem) ??
                (throw _notFound('no message $fromItem in chat $chatId'));
      final now = _now().toUtc();
      final title = oneLine(topic ?? '', max: 120);
      final row = await _insert(
        ChatThread(
          chatId: chatId,
          number: _nextNumber(chatId),
          topic: title.isNotEmpty ? title : _firstWords(said),
          fromItem: fromItem,
          fromAt: from?.at,
          byAgent: false,
          openedAt: now,
          // Yours is its first reply, after the message it started from.
          replies: from == null ? 0 : 1,
          lastAt: now,
          lastByAgent: false,
          yoursIn: true,
          folder: place?.folder,
          path: place?.path,
          firstLine: place?.first,
          lastLine: place?.last,
        ),
      );
      try {
        if (words != null) await _keepWords(row, words);
        final tag = threadTag(row.number, row.topic);
        // Its tag, and the lines or the words it's on, are the server's,
        // never yours: an @ there, as in a title taken from the message,
        // names no member (S409).
        await agents.sendToChat(
          chatId,
          text,
          before: tag,
          after: '${_placed(place)}${toldOnWords(words)}',
          images: images,
          keepsDraft: true,
          chips: chips,
        );
      } on Object {
        await _forget(row);
        rethrow;
      }
      if (from != null) {
        await _keepSpan(
          ThreadSpan(
            threadId: row.id!,
            chatId: chatId,
            path: from.path,
            start: from.start,
            end: from.end,
            at: from.at,
            kind: ThreadSpanKind.from,
          ),
        );
      }
      _tellLine(row);
      _tell(row);
      _tellRow(chatId);
      return _view(row);
    });
  }

  /// Your [text] and its [images] in thread [threadId], sent to its agent
  /// tagged with it, the chat's draft kept (threads.write); a resolved
  /// thread opens again. Returns the thread.
  ///
  /// Throws [AgentException]: `notFound` for no such thread, `invalid` for
  /// no words, and what [AgentService.sendToChat] throws, which changes
  /// nothing.
  ///
  /// With your [sendId], the app's id for it, it's typed once (S301;
  /// SendOnce): a write of an id sent before types nothing, changes
  /// nothing, and returns the thread as it is.
  Future<ChatThread> write(
    int threadId,
    String text, {
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    await _read.future;
    final chatId = _rowOf(threadId).chatId;
    if (text.trim().isEmpty && images.isEmpty) {
      throw _invalid('a message needs your words');
    }
    return agents.sendOnce.send(
      sendId,
      chatId,
      (attempt) => _writeOnce(
        threadId,
        text,
        images: images,
        chips: chips,
        attempt: attempt,
      ),
      again: (_) => _view(_rowOf(threadId)),
    );
  }

  /// [write]'s message, sent.
  Future<ChatThread> _writeOnce(
    int threadId,
    String text, {
    required List<ChatImage> images,
    required List<MessageChip> chips,
    required SendAttempt attempt,
  }) {
    return _write(() async {
      final row = _rowOf(threadId);
      // Yours is its last word before its agent's answer can come.
      final written = await _update(
        row.copyWith(
          replies: row.replies + 1,
          lastAt: _now().toUtc(),
          lastByAgent: false,
          yoursIn: true,
          resolvedAt: null,
          resolvedByAgent: null,
        ),
      );
      try {
        // Its tag is the server's, never yours: an @ in its title names
        // no member (S409).
        await agents.sendToChat(
          row.chatId,
          text,
          before: threadTag(row.number, row.topic),
          images: images,
          keepsDraft: true,
          chips: chips,
          attempt: attempt,
        );
      } on Object {
        // Refused, it never went: the thread stands as it was. One whose
        // answer was lost may have, and stays yours in (S301), and so does
        // one a stop broke off, which the next start types (S307).
        if (attempt.wentNowhere) await _update(row);
        rethrow;
      }
      return _view(written);
    });
  }

  /// Resolves thread [threadId] as yours (threads.resolve). Returns it.
  ///
  /// Throws [AgentException] `notFound` for no such thread.
  Future<ChatThread> resolve(int threadId) async {
    await _read.future;
    _rowOf(threadId);
    return _write(() async => _view(await _resolved(_rowOf(threadId))));
  }

  /// Your read of thread [threadId], once the app showed it whole
  /// (threads.read): its agent's messages up to the latest are no longer
  /// unread. Returns it.
  ///
  /// Throws [AgentException] `notFound` for no such thread.
  Future<ChatThread> read(int threadId) async {
    await _read.future;
    _rowOf(threadId);
    return _write(() async {
      final row = _rowOf(threadId);
      if (row.agentAt == null || row.readAt == row.agentAt) return _view(row);
      return _view(await _update(row.copyWith(readAt: row.agentAt)));
    });
  }

  /// Your [title] for thread [threadId] (threads.retitle), its runs of
  /// whitespace one space: blank, its first message's first words again,
  /// as a thread started with no title has them (threads.md, *A title that
  /// holds its first message whole stands alone*). Its number stays, which
  /// its tag and its agent's calls name it by. Returns it.
  ///
  /// Throws [AgentException] `notFound` for no such thread.
  Future<ChatThread> retitle(int threadId, String title) async {
    await _read.future;
    final typed = oneLine(title.replaceAll(RegExp(r'\s+'), ' '), max: 120);
    final topic = typed.isNotEmpty
        ? typed
        : _firstWords(await _firstMessageOf(_rowOf(threadId)));
    return _write(() async {
      final row = _rowOf(threadId);
      if (row.topic == topic) return _view(row);
      return _view(await _update(row.copyWith(topic: topic)));
    });
  }

  /// `ruddr thread open`: starts a thread on [topic] in the caller's chat
  /// with its first message, [markdown]. Returns the CLI's line, as
  /// `t4 · the release notes`.
  ///
  /// Throws [AgentException]: `unauthorized` for a token of no live chat,
  /// `invalid` for no topic or no message.
  Future<String> open(String token, String topic, String markdown) async {
    final caller = await team.callerOf(token);
    await _read.future;
    final title = oneLine(topic, max: 120);
    if (title.isEmpty) throw _invalid('a thread needs its --topic');
    final text = DecisionService.trimmedMarkdown(markdown);
    if (text.isEmpty) {
      throw _invalid('open needs its first message, piped in');
    }
    return _write(() async {
      final now = _now().toUtc();
      final row = await _insert(
        ChatThread(
          chatId: caller.id!,
          number: _nextNumber(caller.id!),
          topic: title,
          byAgent: true,
          openedAt: now,
          // Its first message is its first reply.
          replies: 1,
          lastAt: now,
          lastByAgent: true,
          agentAt: now,
        ),
      );
      _tellLine(row);
      await _addMessage(row, text, now);
      _tell(row);
      _agentWrote(row, now);
      return 't${row.number} · ${row.topic}';
    });
  }

  /// `ruddr thread reply`: the caller's [markdown] in its chat's [thread],
  /// as `t4` names it, outside the turn your message there started; a
  /// resolved thread opens again. Returns the CLI's line, as
  /// `t4 · replied`.
  ///
  /// Throws [AgentException]: `unauthorized` for a token of no live chat,
  /// `notFound` for no such thread in its chat, `invalid` for no message.
  Future<String> reply(String token, String thread, String markdown) async {
    final caller = await team.callerOf(token);
    await _read.future;
    final text = DecisionService.trimmedMarkdown(markdown);
    if (text.isEmpty) throw _invalid('reply needs its message, piped in');
    final threadId = _named(caller.id!, thread);
    return _write(() async {
      final now = _now().toUtc();
      final row = _rowOf(threadId);
      await _addMessage(row, text, now);
      final written = await _update(
        row.copyWith(
          replies: row.replies + 1,
          lastAt: now,
          lastByAgent: true,
          agentAt: now,
          resolvedAt: null,
          resolvedByAgent: null,
        ),
      );
      _agentWrote(written, now);
      return 't${written.number} · replied';
    });
  }

  /// `ruddr thread resolve`: resolves the caller's chat's [thread], as
  /// `t4` names it. Returns the CLI's line, as `t4 · resolved`.
  ///
  /// Throws [AgentException]: `unauthorized` for a token of no live chat,
  /// `notFound` for no such thread in its chat.
  Future<String> resolveByAgent(String token, String thread) async {
    final caller = await team.callerOf(token);
    await _read.future;
    final threadId = _named(caller.id!, thread);
    return _write(() async {
      final row = await _resolved(_rowOf(threadId), byAgent: true);
      return 't${row.number} · resolved';
    });
  }

  /// What a chat's tail told of its threads: a span of their lines, and
  /// its agent's words in one.
  void _onTail(({int chatId, TailEvent event}) told) {
    switch (told.event) {
      case TailThreadSpan(
        :final path,
        :final threadId,
        :final start,
        :final end,
        :final at,
        :final kind,
      ):
        if (!_threads.containsKey(threadId)) return;
        _inTurn(
          () => _spanCame(
            ThreadSpan(
              threadId: threadId,
              chatId: told.chatId,
              path: path,
              start: start,
              end: end,
              at: at,
              kind: kind,
            ),
          ),
        );
      // Its agent's words alone: a limit's notice, or any line its adapter
      // reads as a failure, is no answer of its (S549).
      case TailItems(:final items):
        final words = [
          for (final item in items)
            if (item.threadId != null && isAgentWords(item) && !item.queued)
              item,
        ];
        if (words.isNotEmpty) _inTurn(() => _answered(told.chatId, words));
      // Its last transcript's runs end as it read them.
      case TailSwitched():
        _inTurn(() => _settleOpen(chatId: told.chatId));
      default:
    }
  }

  /// Keeps [span] as the tail told it: new, or its end come. A new run is
  /// read on from its start at once, for the words its agent wrote in it
  /// before the tail told it, as a run a restart found under way holds.
  Future<void> _spanCame(ThreadSpan span) async {
    final spans = _spans[span.chatId] ??= [];
    final kept = spans
        .where(
          (each) =>
              each.threadId == span.threadId &&
              each.path == span.path &&
              each.start == span.start,
        )
        .firstOrNull;
    if (kept != null && kept.end == span.end) return;
    await _keepSpan(
      kept == null ? span : kept.copyWith(end: span.end, kind: span.kind),
    );
    if (kept == null && span.kind == ThreadSpanKind.turn && span.end == null) {
      await _settle(span);
    }
  }

  /// [words], the agent's in threads of chat [chatId], as the tail told
  /// them: each thread's latest taken ([_agentWords]) in the turn under way
  /// in it then.
  Future<void> _answered(int chatId, List<ChatItem> words) async {
    final latest = <int, DateTime>{};
    for (final item in words) {
      final at = latest[item.threadId!];
      if (at == null || item.at.isAfter(at)) latest[item.threadId!] = item.at;
    }
    for (final MapEntry(key: threadId, value: at) in latest.entries) {
      final row = _threads[threadId];
      if (row == null || row.chatId != chatId) continue;
      final turn = (_spans[chatId] ?? const <ThreadSpan>[])
          .where(
            (span) =>
                span.threadId == threadId &&
                span.kind == ThreadSpanKind.turn &&
                !span.at.isAfter(at),
          )
          .fold<ThreadSpan?>(
            null,
            (newest, span) =>
                newest == null || span.at.isAfter(newest.at) ? span : newest,
          );
      await _agentWords(row, at, turn);
    }
  }

  /// [row]'s agent's latest words in it, at [at], in the turn of [turn]:
  /// its last word unless yours came after, the first in the turn counted
  /// among its replies, and a thread you resolved before them open again,
  /// as its `ruddr thread reply` opens one; one its agent resolved stays,
  /// its words after that its turn's own. Nothing changes for words it has
  /// already.
  Future<void> _agentWords(
    ChatThread row,
    DateTime at,
    ThreadSpan? turn,
  ) async {
    final counts = turn != null && !turn.answered;
    final reopens =
        row.resolvedAt != null &&
        row.resolvedByAgent != true &&
        at.isAfter(row.resolvedAt!);
    final newer = row.agentAt == null || at.isAfter(row.agentAt!);
    if (!counts && !reopens && !newer) return;
    if (counts) await _keepSpan(turn.copyWith(answered: true));
    final written = await _update(
      row.copyWith(
        replies: row.replies + (counts ? 1 : 0),
        lastAt: _later(row.lastAt, at),
        lastByAgent: row.lastAt == null || !row.lastAt!.isAfter(at),
        agentAt: _later(row.agentAt, at),
        resolvedAt: reopens ? null : row.resolvedAt,
        resolvedByAgent: reopens ? null : row.resolvedByAgent,
      ),
    );
    _agentWrote(written, at);
  }

  /// The runs left going, of every chat or of chat [chatId], each read on
  /// from its start ([_settle]): those a restart or a new transcript left
  /// behind.
  Future<void> _settleOpen({int? chatId}) async {
    for (final spans in _spans.values.toList()) {
      for (final span in spans.toList()) {
        if (span.end != null ||
            span.kind != ThreadSpanKind.turn ||
            (chatId != null && span.chatId != chatId)) {
          continue;
        }
        await _settle(span);
      }
    }
  }

  /// Reads [span]'s run on from its start as the tail would have read it:
  /// it closes where its transcript shows its end, and its agent's latest
  /// words in it are taken ([_agentWords]), those that came while the
  /// server was away included. One counted answered that holds none of its
  /// agent's words, read whole, answered no one: a server before S549
  /// counted a failure's line as its words, as Claude's notice of its
  /// usage limit ([isAgentWords]), and that count goes ([_unanswered]).
  Future<void> _settle(ThreadSpan span) async {
    final run = await transcripts.runOf(
      span.chatId,
      span.path,
      span.start,
      threadId: span.threadId,
    );
    if (run == null) return;
    var kept = span;
    if (run.end case final end?) {
      kept = span.copyWith(end: end);
      await _keepSpan(kept);
    }
    final row = _threads[span.threadId];
    if (row == null) return;
    if (run.wordsAt case final at?) {
      await _agentWords(row, at, kept);
    } else if (kept.answered && run.whole) {
      await _unanswered(row, kept);
    }
  }

  /// [turn], thread [row]'s turn counted answered, answered no one
  /// ([_settle]): it counts no more among its replies, and its agent's
  /// latest words are those it had besides, its messages through `ruddr
  /// thread` and its other turns' words; its latest message, theirs or
  /// yours, whichever came last: yours its row's last where that was
  /// yours, as one Claude holds queued, or the latest starting one of its
  /// spans.
  Future<void> _unanswered(ChatThread row, ThreadSpan turn) async {
    await _keepSpan(turn.copyWith(answered: false));
    DateTime? agentAt;
    for (final message in await _messagesOf(row)) {
      agentAt = _later(agentAt, message.at);
    }
    final spans = [
      for (final span in _spans[row.chatId] ?? const <ThreadSpan>[])
        if (span.threadId == row.id) span,
    ];
    for (final other in spans) {
      if (other.kind != ThreadSpanKind.turn ||
          !other.answered ||
          (other.path == turn.path && other.start == turn.start)) {
        continue;
      }
      final run = await transcripts.runOf(
        other.chatId,
        other.path,
        other.start,
        threadId: other.threadId,
      );
      if (run?.wordsAt case final at?) agentAt = _later(agentAt, at);
    }
    // Yours, the latest: the row's last message where it was yours, as a
    // message Claude holds queued that starts no span yet, else the
    // latest that started one of its spans.
    var yours = turn.at;
    if (row.lastAt case final at? when !row.lastByAgent) {
      yours = _later(yours, at);
    }
    for (final span in spans) {
      if (span.kind != ThreadSpanKind.from) yours = _later(yours, span.at);
    }
    final written = await _update(
      row.copyWith(
        replies: row.replies > 0 ? row.replies - 1 : 0,
        agentAt: agentAt,
        lastAt: _later(agentAt, yours),
        lastByAgent: agentAt != null && !yours.isAfter(agentAt),
      ),
    );
    _tellRow(written.chatId);
  }

  /// [row]'s agent wrote in it at [at]: an event for you, in a thread you
  /// wrote in or one it started (p4 B; S211), and its row's thread with
  /// news.
  void _agentWrote(ChatThread row, DateTime at) {
    if (row.yoursIn || row.byAgent) {
      unawaited(agents.forYou(row.chatId, ForYouKind.reply, at));
    }
    _tellRow(row.chatId);
  }

  /// [row] resolved now, by its agent or by you; as it was, when it is.
  Future<ChatThread> _resolved(ChatThread row, {bool byAgent = false}) async {
    if (row.resolvedAt != null) return row;
    return _update(
      row.copyWith(resolvedAt: _now().toUtc(), resolvedByAgent: byAgent),
    );
  }

  /// The thread of chat [chatId] [thread] names, as `t4` or `4`.
  int _named(int chatId, String thread) {
    final number = RegExp(r'^t?(\d+)$').firstMatch(thread.trim())?.group(1);
    final id = number == null ? null : threadIdOf(chatId, int.parse(number));
    if (id == null) {
      throw _notFound('no thread $thread in your chat: one is t1, t2…');
    }
    return id;
  }

  ChatThread _rowOf(int threadId) =>
      _threads[threadId] ?? (throw _notFound('no thread $threadId'));

  int _nextNumber(int chatId) =>
      _threads.values
          .where((row) => row.chatId == chatId)
          .fold(0, (last, row) => row.number > last ? row.number : last) +
      1;

  /// The words of [row]'s first message, as its pages read back to its
  /// start: the chat's message it started from, else its first; none for
  /// one of pictures alone.
  Future<String> _firstMessageOf(ChatThread row) async {
    var page = await this.page(row.id!);
    for (var before = page.before; before != null; before = page.before) {
      page = await this.page(row.id!, before: before);
    }
    final first = page.items
        .where(
          (item) =>
              item.kind == ChatItemKind.userText ||
              item.kind == ChatItemKind.assistantText,
        )
        .firstOrNull;
    return first?.text ?? '';
  }

  /// What [place], a file's lines, tells its agent after your words
  /// (S132): an empty line, `on <file>:<first>-<last> in <worktree>:`,
  /// then the lines, numbered; nothing for none.
  static String _placed(ThreadPlace? place) {
    if (place == null) return '';
    final (:folder, :path, :first, :last, :lines) = place;
    final named = first == last ? '$path:$first' : '$path:$first-$last';
    return '\n\non $named in $folder:${linesShown(first, lines)}';
  }

  /// A thread's topic from your words: their first line's start.
  static String _firstWords(String words) {
    final line = oneLine(words, max: 80);
    return line.isEmpty ? 'Thread' : line;
  }

  /// [row] as it is sent: whether its agent's latest is unread, and whether
  /// it waits on you, open with your word in it and its agent's the last,
  /// unread (threads.md, *The panel is a page's margin*; L163): read, it's
  /// answered, open until resolved, and its agent's next reply makes it
  /// wait again. With the words of its message it started on (S409), from
  /// its file.
  ChatThread _view(ChatThread row) {
    final unread =
        row.agentAt != null &&
        (row.readAt == null || row.agentAt!.isAfter(row.readAt!));
    return row.copyWith(
      waitsOnYou:
          row.resolvedAt == null && row.yoursIn && row.lastByAgent && unread,
      unread: unread,
      words: _words[row.id],
    );
  }

  /// [row]'s line in its chat.
  static ChatItem _lineOf(ChatThread row) => ChatItem(
    id: 'thread:${row.id}',
    kind: ChatItemKind.threadLine,
    threadId: row.id,
    text: row.topic,
    truncated: false,
    running: false,
    queued: false,
    at: row.fromAt ?? row.openedAt,
  );

  /// The thread chat [chatId]'s row names with its news: of those with a
  /// message of its agent's you haven't read, in a thread you wrote in or
  /// one it started, the one whose came last; null for none.
  ChatThread? _newsOf(int chatId) {
    ChatThread? newest;
    for (final row in _threads.values) {
      if (row.chatId != chatId || !(row.yoursIn || row.byAgent)) continue;
      if (_view(row).unread != true) continue;
      if (newest == null || row.agentAt!.isAfter(newest.agentAt!)) {
        newest = row;
      }
    }
    return newest == null ? null : _view(newest);
  }

  /// Tells chat [chatId]'s row of its threads as they stand now
  /// ([ChatList.setThreads]): the one with its news, whether it has any,
  /// and how many wait on you, as its Threads door counts them (S377).
  void _tellRow(int chatId) {
    var any = false;
    var waiting = 0;
    for (final row in _threads.values) {
      if (row.chatId != chatId) continue;
      any = true;
      if (_view(row).waitsOnYou == true) waiting++;
    }
    list.setThreads(chatId, (
      news: _newsOf(chatId),
      any: any,
      waiting: waiting,
    ));
  }

  void _tellLine(ChatThread row) {
    if (!_chatLines.isClosed) {
      _chatLines.add((chatId: row.chatId, line: _lineOf(row)));
    }
  }

  void _tell(ChatThread row) {
    if (!_changes.isClosed) _changes.add((chatId: row.chatId, thread: row));
  }

  void _keep(ChatThread row) {
    _threads[row.id!] = row;
    _ids[(chatId: row.chatId, number: row.number)] = row.id!;
  }

  Future<ChatThread> _insert(ChatThread row) async {
    final inserted = await withSession(
      (session) => ChatThread.db.insertRow(session, row),
    );
    _keep(inserted);
    return inserted;
  }

  /// Writes [row], keeps it and tells its watchers, and its chat's row
  /// how its threads stand ([_tellRow]).
  Future<ChatThread> _update(ChatThread row) async {
    final written = await withSession(
      (session) => ChatThread.db.updateRow(session, row),
    );
    _keep(written);
    _tell(written);
    _tellRow(written.chatId);
    return written;
  }

  /// Forgets [row], whose first message its agent never took, and its
  /// file, which holds its words alone ([_keepWords]), so a thread that
  /// takes its number next starts with none.
  Future<void> _forget(ChatThread row) async {
    await withSession((session) => ChatThread.db.deleteRow(session, row));
    _threads.remove(row.id);
    _ids.remove((chatId: row.chatId, number: row.number));
    if (_words.remove(row.id) != null) await _fileOf(row).delete();
  }

  /// Keeps [words], those of its message [row] starts on (S409), first in
  /// its file, before any message of its agent's, marked with [row]'s id: a
  /// file another thread of its number left, one forgotten as a stop cut
  /// its forget short, goes first, and is never taken for [row]'s.
  Future<void> _keepWords(ChatThread row, QuotedWords words) async {
    final file = _fileOf(row);
    await file.delete();
    await file.add({
      'kind': 'words',
      'thread': row.id,
      'words': wordsKept(words),
    }, _now());
    _words[row.id!] = words;
  }

  /// Reads the words each of [rows] started on (S409) from its file's
  /// first line alone, its own as its id marks it: only one started from a
  /// message can have them. A file that can't be read gives none, logged,
  /// and the threads start all the same.
  Future<void> _readWords(List<ChatThread> rows) async {
    Future<void> readOf(ChatThread row) async {
      try {
        final first = await _fileOf(row).first();
        if (first case {
          'kind': 'words',
          'thread': final int id,
        } when id == row.id) {
          if (wordsIn(first) case final words?) _words[row.id!] = words;
        }
      } on Exception catch (error) {
        _log('could not read the words of thread ${row.id}: $error');
      }
    }

    await Future.wait([
      for (final row in rows)
        if (row.fromItem != null) readOf(row),
    ]);
  }

  /// Writes [span], new or changed, by its thread and where it starts.
  Future<void> _keepSpan(ThreadSpan span) async {
    final kept = await withSession(
      (session) => ThreadSpan.db.upsertRow(
        session,
        span.copyWith(id: null),
        conflictColumns: (t) => [t.threadId, t.path, t.start],
        updateColumns: (t) => [t.end, t.kind, t.answered],
      ),
    );
    final spans = _spans[span.chatId] ??= [];
    spans.removeWhere(
      (each) =>
          each.threadId == span.threadId &&
          each.path == span.path &&
          each.start == span.start,
    );
    spans.add(kept ?? span);
  }

  /// [row]'s file of its agent's messages, as a page's thread is kept.
  ThreadFile _fileOf(ChatThread row) =>
      ThreadFile('$directory/threads/${row.chatId}/t${row.number}.jsonl');

  /// [row]'s agent's messages through `ruddr thread`, as its pages draw
  /// them: each its agent's words, marked with it, numbered from 1 in the
  /// order they came, after the words it started on (S409), which are no
  /// message.
  Future<List<ChatItem>> _messagesOf(ChatThread row) async {
    final messages = _messagesIn(await _fileOf(row).read());
    return [
      for (final (index, (:text, :at)) in messages.indexed)
        _message(row, index + 1, text, at),
    ];
  }

  /// The messages of [entries], a thread's file's: its agent's, each its
  /// words and when it came.
  static List<({String text, DateTime at})> _messagesIn(
    List<Map<String, Object?>> entries,
  ) => [
    for (final entry in entries)
      if (entry case {
        'kind': 'message',
        'text': final String text,
        'at': final String at,
      })
        (text: text, at: DateTime.parse(at).toUtc()),
  ];

  static ChatItem _message(
    ChatThread row,
    int number,
    String text,
    DateTime at,
  ) => ChatItem(
    id: 'thread:${row.id}:m$number',
    kind: ChatItemKind.assistantText,
    threadId: row.id,
    text: text,
    truncated: false,
    running: false,
    queued: false,
    at: at,
  );

  /// Adds [text] at [at] to [row]'s file, and tells its chat's live stream.
  Future<void> _addMessage(ChatThread row, String text, DateTime at) async {
    final file = _fileOf(row);
    final number = _messagesIn(await file.read()).length + 1;
    await file.add({'kind': 'message', 'text': text}, at);
    if (!_chatLines.isClosed) {
      _chatLines.add((
        chatId: row.chatId,
        line: _message(row, number, text, at),
      ));
    }
  }

  /// Runs [write] after the writes before it, one at a time.
  Future<T> _write<T>(Future<T> Function() write) => _writes.run(write);

  /// [write] in its turn, its failure logged.
  void _inTurn(Future<void> Function() write) {
    unawaited(
      _write(write).catchError((Object error) {
        _log('could not keep a thread: $error');
      }),
    );
  }

  static DateTime _later(DateTime? a, DateTime b) =>
      a != null && a.isAfter(b) ? a : b;

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}
