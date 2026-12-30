import 'dart:async';

import 'package:ruddr_client/line_marks.dart';
import 'package:ruddr_client/message_words.dart' show lineWordsOf;
import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../agents/agent_machine.dart' show ForYouKind;
import '../agents/agent_service.dart';
import '../agents/send_once.dart' show SendAttempt, SendOnce, WriteWithin;
import '../chats/chat_list.dart';
import '../decisions/code_lines.dart' show linesShown;
import '../decisions/decision_service.dart' show DecisionService;
import '../decisions/thread_file.dart';
import '../files_at_once.dart' show ReadsUnderWay;
import '../generated/protocol.dart';
import '../numbered_rows.dart';
import '../one_line.dart';
import '../reads_aside.dart' show CouldNot, ReadAside, ReadsOver;
import '../server_clock.dart';
import '../team/team_service.dart';
import '../tells_in_order.dart';
import '../transcripts/answered.dart' show isAgentWords, rowTextOf;
import '../transcripts/chat_tail.dart';
import '../transcripts/thread_routing.dart';
import '../transcripts/transcript_order.dart';
import '../transcripts/transcript_place.dart';
import '../transcripts/transcript_service.dart';
import 'words_quoted.dart';
import '../serial.dart';

/// The place Files' note on lines is on (S132): its worktree, by its full
/// path, its file from there, its first and last line, from 1, their text
/// then, and the marks of all of that text's lines ([lineMarksOf]), which
/// find them in what the file reads later (A617). [outdated] for lines as you
/// read them that the file doesn't have so by now.
typedef ThreadPlace = ({
  String folder,
  String path,
  int first,
  int last,
  List<String> lines,
  String marks,
  bool outdated,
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
/// selected some (S409): a message's words, never the database's either; or
/// after the lines of a file it's on, as they were, and their file's marks,
/// by which each read of the file finds them again ([standingIn]; A617).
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
  }) : _now = now ?? serverNow,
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

  /// Where each chat's transcripts went since the server started, by the file
  /// each left ([transcriptMoved]): what was read or told of one before it
  /// moved is said of the file it's in now ([_pathNow]).
  final _moved = <int, Map<String, String>>{};

  /// The words of its message each thread started on (S409), by its row's
  /// id, as its file keeps them: none for one started from a whole
  /// message or from nothing.
  final _words = <int, QuotedWords>{};

  /// Each thread as it changes or comes; or, gone, one taken back as its
  /// agent never took its first message (S600).
  final _changes = TellsInOrder<({int chatId, ChatThread thread, bool gone})>();
  final _chatLines = TellsInOrder<({int chatId, ChatItem line})>();

  /// The worktrees whose anchored threads went with their chats
  /// ([forgetChats]), for Files' margins ([watchAt]).
  final _gone = TellsInOrder<Set<String>>();
  final _read = Completer<void>();
  StreamSubscription<({int chatId, TailEvent event})>? _tail;
  StreamSubscription<({int chatId, String item, String sendId})>? _typings;

  /// The writes of the threads' rows and their files, one at a time for each
  /// chat, in the order the server took them: none waits for another chat's,
  /// so one held holds that chat's threads alone (S840). None of them waits for
  /// a transcript's read or for a message's typing (S600): what a write needs
  /// of a transcript is read before it, and your words go to their agent after
  /// it.
  final _writes = KeyedSerial<int>('threads');

  /// Your messages to each chat's agent, in its threads, by its chat: each
  /// waits for the ones before it to be taken, their rows written, so its
  /// threads and its terminal have them in the order you wrote them, never
  /// for their typing (S600; [_inOrder]).
  final _turns = KeyedSerial<int>('thread sends');

  /// Your messages in each thread going to its agent, by its row's id, in
  /// the order they came, with those that went in while one before them was
  /// going still (S600; [_takeBack]).
  final _going = <int, List<_Going>>{};

  /// Your messages in the threads whose agent has yet to take them, until
  /// what became of each is kept ([written]).
  final _sending = <Future<void>>{};

  /// The numbers of the threads starting in each chat, whose rows aren't
  /// written yet (S600; [_nextNumber]).
  final _starting = <int, Set<int>>{};

  /// The runs read on beside the writes, by their thread's row's id
  /// ([_settle]), each until what it read is kept.
  final _runs = ReadsUnderWay<int>();

  /// Each chat with threads as the server starts, until it's recovered
  /// ([_recover]; [catchingUp]).
  final _catchingUp = <int, Future<void>>{};

  /// Done once it closes: what hasn't begun to be recovered then never does.
  final _closing = Completer<void>();

  @override
  Future<void>? catchingUp(int chatId) => _catchingUp[chatId];

  /// Reads the threads and their spans as they were kept, then follows the
  /// chats' tails. Call it after the chats load and before the rail's rows
  /// start: a tail's first lines find their threads.
  ///
  /// Nothing here waits for a transcript, or a look for one (S840): what each
  /// chat's threads recover from theirs comes once the list began
  /// ([ChatList.begun]; [_recover]), and only what shows that chat waits for
  /// it ([catchingUp]).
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
    transcripts.threads = this;
    agents.threads = this;
    final begins = Future.any([list.begun, _closing.future]);
    final chatIds = {for (final row in rows) row.chatId, ..._spans.keys};
    for (final chatId in chatIds) {
      _catchingUp[chatId] = begins.then((_) => _recover(chatId)).whenComplete(
        () {
          _catchingUp.remove(chatId);
          _tellRow(chatId);
        },
      );
    }
    if (!_read.isCompleted) _read.complete();
    _tail = list.tailEvents.listen(_onTail);
    _typings = agents.sendOnce.typings.listen(_onTyped);
    chatIds.forEach(_tellRow);
  }

  /// What a start recovers of chat [chatId]'s threads from its transcripts,
  /// apart from every other chat's: the file each of their lines is in now,
  /// looked for where Claude moved or removed it ([_squareSpans]), and what
  /// came while the server was away ([readOn]); then, waited for by nothing,
  /// the lines of the messages the record held alone, come late, that a server
  /// before kept without the threads on them ([_onLines]).
  Future<void> _recover(int chatId) async {
    if (_closing.isCompleted) return;
    try {
      await _squareSpans(chatId);
    } on Object catch (error) {
      _log('could not tell where chat $chatId\'s threads are now: $error');
    }
    await readOn(chatId);
    _onLines([
      for (final row in _threads.values)
        if (row.chatId == chatId)
          if (row.fromItem case final from? when SendOnce.isUnseenItem(from))
            row.id!,
    ]);
  }

  /// Reads on what chat [chatId]'s transcripts gained that no tail told its
  /// threads (S869), as while the server was away, and takes it as its tail
  /// would have told it (TranscriptService.readSince; [_onTail]): a turn of a
  /// thread's that began and ended meanwhile, your message its agent took
  /// mid-turn, and its agent's words. A tail tells what comes after it opened
  /// and the turn open then, and nothing else before it.
  ///
  /// So it's read twice as the server starts: before any row, page or tail
  /// reads the chat, which then draw no thread's lines as the chat's
  /// ([catchingUp]); and as its tail opens, a while later, for what came
  /// between.
  /// It reads from where a line of theirs may stand that none told
  /// ([_untoldFrom]): for most chats, nothing.
  @override
  Future<void> readOn(int chatId) async {
    try {
      final from = await _untoldFrom(chatId);
      if (from == null) return;
      final events = await transcripts.readSince(chatId, after: from.place);
      for (final event in events) {
        _onTail((chatId: chatId, event: event));
      }
      await _writes.idleOf(chatId);
    } on ReadsOver {
      // The server stops: the next start reads it.
    } on Object catch (error) {
      _log('could not read chat $chatId on for its threads: $error');
    } finally {
      // The runs whose lines, or end, came meanwhile.
      _settleOpen(chatId: chatId);
    }
  }

  /// Where chat [chatId]'s transcripts may hold a line of its threads that no
  /// tail told, the oldest such place: where what was typed into its agent and
  /// not taken yet was asked (AgentService.askedFrom), as your message in a
  /// thread, or Ruddr's resume of a thread's turn a failure cut short; and,
  /// while a thread's last message is yours with no line of it since
  /// ([_awaitsLine]), where one was typed whose ask is open no more
  /// (AgentService.lateFrom), as its agent ended meanwhile. A message never
  /// typed, or that you canceled, is looked for nowhere. Null for none, and
  /// with no threads.
  Future<PlacedLine?> _untoldFrom(int chatId) async {
    final rows = [
      for (final row in _threads.values)
        if (row.chatId == chatId) row,
    ];
    if (rows.isEmpty) return null;
    // Their order among them is known once they're read ([_comesAfter]).
    await transcripts.transcriptsOf(chatId);
    return agents.askedFrom(chatId) ??
        (rows.any(_awaitsLine) ? agents.lateFrom(chatId) : null);
  }

  /// Whether [row]'s last message is yours, and none of its lines in its chat's
  /// transcripts came since.
  bool _awaitsLine(ChatThread row) {
    final (place, at) = (TranscriptPlace.parse(row.lastIn), row.lastAt);
    return !row.lastByAgent &&
        place != null &&
        at != null &&
        !_spansIn(row).any(
          (span) =>
              span.kind != ThreadSpanKind.from &&
              (TranscriptPlace(span.path, span.start).isAfter(place) ??
                  !span.at.isBefore(at)),
        );
  }

  /// Has each span of chat [chatId] name the file its transcript is in, as its
  /// row says it: a session may have been found in another file before the
  /// threads heard of any (S778), as hc's first snapshot comes while they start,
  /// or as a server stopped between the two. A session's file is named by its
  /// id. What moves from here on, they hear ([transcriptMoved]).
  Future<void> _squareSpans(int chatId) async {
    final spans = _spans[chatId];
    if (spans == null) return;
    final its = await transcripts.pathsOf(chatId);
    for (final from in {for (final span in spans) span.path}) {
      if (its.containsValue(from)) continue;
      for (final MapEntry(key: session, value: to) in its.entries) {
        if (from.contains(session)) {
          transcriptMoved(chatId, from: from, to: to);
        }
      }
    }
    await _writes.idleOf(chatId);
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
    _moved.removeWhere((chatId, _) => ids.contains(chatId));
    if (folders.isNotEmpty && !_gone.isClosed) _gone.add(folders);
  }

  /// Completes once what the threads were told so far is kept: the tails'
  /// spans, their runs read on, and their agent's words, and the calls
  /// under way, your messages' typing among them; as the server starts, once
  /// each chat is read on too ([catchingUp]).
  Future<void> get written async {
    await Future.wait([..._catchingUp.values]);
    await _writes.idle;
    while (_runs.count > 0 || _sending.isNotEmpty) {
      await _runs.idle;
      await Future.wait([..._sending]);
      await _writes.idle;
    }
  }

  Future<void> close() async {
    if (!_closing.isCompleted) _closing.complete();
    await _tail?.cancel();
    await _typings?.cancel();
    await written;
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
  /// change to one, a new one included (threads.watch); and a snapshot
  /// again once one was taken back, as its agent never took its first
  /// message (S600). The stream ends with no error when the server stops.
  Stream<ThreadEvent> watch(int chatId) {
    StreamSubscription<({int chatId, ChatThread thread, bool gone})>? changes;
    var cancelled = false;
    late final StreamController<ThreadEvent> controller;
    ThreadEvent snapshot() => ThreadEvent(
      kind: ThreadEventKind.snapshot,
      threads: threadsOf(chatId),
    );
    controller = StreamController<ThreadEvent>(
      onListen: () async {
        await _read.future;
        if (cancelled) return;
        controller.add(snapshot());
        changes = _changes.stream
            .where((change) => change.chatId == chatId)
            .listen(
              (change) => controller.add(
                change.gone
                    ? snapshot()
                    : ThreadEvent(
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
  /// went with their chat, deleted ([forgetChats]), or one was taken back,
  /// as its agent never took its first message (S600). The stream ends with
  /// no error when the server stops.
  Stream<ThreadEvent> watchAt(String folder) {
    StreamSubscription<({int chatId, ChatThread thread, bool gone})>? changes;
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
                change.gone
                    ? snapshot()
                    : ThreadEvent(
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
    // In the turns of every chat with threads at once, one starting among them,
    // as one transaction writes them all.
    final chats = {
      for (final row in _threads.values) row.chatId,
      ..._starting.keys,
    };
    return _writes.runAll(chats, () async {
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
  /// comes (S154), or is taken back (S600).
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
        startedOn: row.fromItem,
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

  /// Thread [threadId]'s line in its chat, as its pages have it; null for
  /// none.
  ChatItem? lineOf(int threadId) => switch (_threads[threadId]) {
    final row? => _lineOf(row),
    null => null,
  };

  /// What chat [chatId]'s agent said in its threads through `ruddr thread`,
  /// which no transcript has as its words (S836): their files read in one go,
  /// off the loop.
  Future<List<ChatItem>> messagesOf(int chatId) async {
    await _read.future;
    final rows = [
      for (final row in _threads.values)
        if (row.chatId == chatId) row,
    ];
    if (rows.isEmpty) return const [];
    final said = await _saidIn([
      // Read in an isolate of its own, which the log can't go to.
      for (final row in rows) ThreadFile(_pathOf(row)),
    ], transcripts.readAside);
    return [
      for (final (index, row) in rows.indexed)
        for (final (number, (:text, :at)) in said[index].indexed)
          _message(row, number + 1, text, at),
    ];
  }

  /// The messages of each of [files]; none of one that can't be read, which
  /// fails no other.
  static Future<List<List<({String text, DateTime at})>>> _saidIn(
    List<ThreadFile> files,
    ReadAside readAside,
  ) => readAside(() async {
    final said = <List<({String text, DateTime at})>>[];
    for (final file in files) {
      try {
        said.add(_messagesIn(await file.read()));
      } on Exception {
        said.add(const []);
      }
    }
    return said;
  });

  /// Each thread's line as it starts, and each message of its agent's
  /// through `ruddr thread`, marked with its thread, for its chat's live
  /// stream.
  Stream<({int chatId, ChatItem line})> get chatLines => _chatLines.stream;

  /// Each thread's line that left its chat, by its chat and its item's id,
  /// as its thread is taken back (S600).
  Stream<({int chatId, String id})> get linesGone => _changes.stream
      .where((change) => change.gone)
      .map((change) => (chatId: change.chatId, id: _lineOf(change.thread).id));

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
  /// ([linesShown]); once outdated, as you read them, which it's told
  /// (A617). The chat's draft stays. Returns the thread.
  ///
  /// It shows at once (S600): its message's line is read first, then its
  /// rows are written and told, and only then your words go to its agent,
  /// after those you wrote there before them ([_inOrder]).
  ///
  /// Throws [AgentException]: `notFound` for no such chat, or a [fromItem]
  /// its transcripts don't hold; `invalid` for no words; and what
  /// [AgentService.sendToChat] throws, which starts no thread: one hc
  /// refuses once it shows is taken back, on every device ([_forget]). One
  /// whose answer was lost may have gone in, and stays, as your message in
  /// one does ([write]).
  ///
  /// With your [sendId], the app's id for it, it starts once (S629;
  /// SendOnce), and the thread carries the id: a start of an id sent before
  /// starts no other, and returns that thread, its words typed again only
  /// where they never went in. So [place] is asked only as your words go to
  /// their agent: one that throws, its lines gone from the file, refuses
  /// those words, and never a start whose words went in.
  Future<ChatThread> begin(
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    QuotedWords? words,
    List<ChatImage> images = const [],
    ThreadPlace Function()? place,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    await _read.future;
    if (agents.chat(chatId) == null) throw _notFound('no chat $chatId');
    final said = text.trim();
    if (said.isEmpty && images.isEmpty) {
      throw _invalid('a thread starts with your words');
    }
    final from = fromItem == null
        ? null
        : await transcripts.messageAt(chatId, fromItem) ??
              (throw _notFound('no message $fromItem in chat $chatId'));
    final title = oneLine(topic ?? '', max: 120);
    return _sentInOrder(
      chatId,
      sendId,
      (attempt, taken) => _beginOnce(
        chatId,
        text,
        topic: title.isNotEmpty
            ? title
            : _firstWords(lineWordsOf(said, images.length)),
        from: from,
        words: words,
        images: images,
        place: place,
        chips: chips,
        attempt: attempt,
        taken: taken,
      ),
      again: () =>
          startedAs(sendId) ??
          (throw _notFound('no thread started as $sendId')),
    );
  }

  /// [begin]'s first message, sent: [taken] as its thread's rows are
  /// written. A send of an id whose words never went in, though its thread
  /// stands, as one left in its agent's box (S335), goes in that thread.
  Future<ChatThread> _beginOnce(
    int chatId,
    String text, {
    required String topic,
    required ChatMessageAt? from,
    required QuotedWords? words,
    required List<ChatImage> images,
    required ThreadPlace Function()? place,
    required List<MessageChip> chips,
    required SendAttempt attempt,
    required void Function() taken,
  }) async {
    final on = place?.call();
    final standing = startedAs(attempt.sendId);
    final now = _now().toUtc();
    final starts =
        standing ??
        ChatThread(
          chatId: chatId,
          number: _nextNumber(chatId),
          topic: topic,
          fromItem: from?.itemId,
          fromAt: from?.at,
          byAgent: false,
          openedAt: now,
          // Yours is its first reply, after the message it started from.
          replies: from == null ? 0 : 1,
          lastAt: now,
          lastIn: _placeNow(chatId),
          lastByAgent: false,
          yoursIn: true,
          folder: on?.folder,
          path: on?.path,
          firstLine: on?.first,
          lastLine: on?.last,
          sendId: attempt.sendId,
        );
    ChatThread? started;
    attempt.taking = (record) async {
      await _write(chatId, () async {
        if (standing != null) {
          if (record != null) await _writeRecord(record);
          return;
        }
        final row = started = await _insert(starts, record: record);
        if (from != null) await _keepFrom(row, from);
        if (words != null) await _keepWords(row, words);
        if (on != null) await _keepLines(row, on);
        _tellLine(row);
        _tell(row);
        _tellRow(chatId);
      });
      // Its message's own line may have come as it started.
      if (started case final row? when from != null && from.line == null) {
        _onLines([row.id!]);
      }
      taken();
    };
    final numbers = _starting[chatId] ??= {};
    numbers.add(starts.number);
    try {
      // Its tag, and the lines or the words it's on, are the server's,
      // never yours: an @ there, as in a title taken from the message,
      // names no member (S409).
      await agents.sendToChat(
        chatId,
        text,
        before: threadTag(starts.number, starts.topic),
        after: '${_placed(on)}${toldOnWords(words)}',
        images: images,
        keepsDraft: true,
        chips: chips,
        attempt: attempt,
      );
    } on Object catch (error) {
      if (started case final row? when attempt.wentNowhere) {
        await _write(chatId, () => _forget(row, why: error));
      }
      rethrow;
    } finally {
      numbers.remove(starts.number);
    }
    return _view(_rowOf((standing ?? started!).id!));
  }

  /// The chat thread [threadId] is in; null for a thread that isn't there.
  int? chatOf(int threadId) => _threads[threadId]?.chatId;

  /// The thread your start of [sendId] started (S629), as it's sent; null
  /// for none, or no id.
  ChatThread? startedAs(String? sendId) => sendId == null
      ? null
      : switch (_threads.values
            .where((row) => row.sendId == sendId)
            .firstOrNull) {
          final row? => _view(row),
          null => null,
        };

  /// Your [text] and its [images] in thread [threadId], sent to its agent
  /// tagged with it, the chat's draft kept (threads.write); a resolved
  /// thread opens again. Returns the thread.
  ///
  /// Throws [AgentException]: `notFound` for no such thread, `invalid` for
  /// no words, and what [AgentService.sendToChat] throws, which changes
  /// nothing.
  ///
  /// Its row is written and told at once, before it's typed (S600), with
  /// its send's own record, so a start that types it finds it counted
  /// ([SendAttempt.taking]). Yours before it in the chat's threads go in
  /// first ([_inOrder]).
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
    return _sentInOrder(
      chatId,
      sendId,
      (attempt, taken) => _writeOnce(
        threadId,
        text,
        images: images,
        chips: chips,
        attempt: attempt,
        taken: taken,
      ),
      again: () => _view(_rowOf(threadId)),
    );
  }

  /// Runs [first], your message to chat [chatId]'s agent in one of its
  /// threads, once for [sendId] (S301; SendOnce), in the order you wrote it
  /// ([_inOrder]); one of an id sent before is answered by [again].
  Future<ChatThread> _sentInOrder(
    int chatId,
    String? sendId,
    Future<ChatThread> Function(SendAttempt attempt, void Function() taken)
    first, {
    required ChatThread Function() again,
  }) {
    Future<ChatThread> sent(void Function() taken) => agents.sendOnce.send(
      sendId,
      chatId,
      (attempt) => first(attempt, taken),
      again: (_) => again(),
    );
    // One the app sends again while it's typed waits for that alone, and
    // holds no other's turn, though its first took its own only since.
    bool isGoing() => agents.sendOnce.isGoing(sendId);
    if (isGoing()) return sent(() {});
    return _inOrder(chatId, (taken) {
      if (isGoing()) taken();
      return sent(taken);
    });
  }

  /// [write]'s message, sent: [taken] as its thread's row is written.
  Future<ChatThread> _writeOnce(
    int threadId,
    String text, {
    required List<ChatImage> images,
    required List<MessageChip> chips,
    required SendAttempt attempt,
    required void Function() taken,
  }) async {
    final (:chatId, :number, :topic) = switch (_rowOf(threadId)) {
      final row => (chatId: row.chatId, number: row.number, topic: row.topic),
    };
    _Going? going;
    attempt.taking = (record) async {
      going = await _write(chatId, () => _tookYours(threadId, record));
      taken();
    };
    try {
      // Its tag is the server's, never yours: an @ in its title names no
      // member (S409).
      await agents.sendToChat(
        chatId,
        text,
        before: threadTag(number, topic),
        images: images,
        keepsDraft: true,
        chips: chips,
        attempt: attempt,
      );
    } on Object {
      // Refused, it never went: the thread stands as it was. One whose
      // answer was lost may have, and stays yours in (S301), and so does
      // one a stop broke off, which the next start types (S307).
      if (going case final going? when attempt.wentNowhere) {
        await _write(chatId, () => _takeBack(threadId, going));
      }
      rethrow;
    } finally {
      going?.done = true;
      _letGo(threadId);
    }
    return _view(_rowOf(threadId));
  }

  /// Your message in thread [threadId], taken: its last word before its
  /// agent's answer can come, and one more of its replies, a resolved
  /// thread open again; with its send's own [record], in one transaction.
  Future<_Going> _tookYours(int threadId, WriteWithin? record) async {
    final row = _rowOf(threadId);
    final written = await _update(
      row.copyWith(
        replies: row.replies + 1,
        lastAt: _now().toUtc(),
        lastIn: _placeNow(row.chatId),
        lastByAgent: false,
        yoursIn: true,
        resolvedAt: null,
        resolvedIn: null,
        resolvedByAgent: null,
      ),
      record: record,
    );
    // Its time as its row keeps it, which holds no microseconds: what tells
    // its word from a later one ([_takeBack]).
    final going = _Going(row, written.lastAt!);
    (_going[threadId] ??= []).add(going);
    return going;
  }

  /// Takes [going], your message in thread [threadId] that its agent never
  /// took, back out of the thread's row (S600): the thread stands as it
  /// would without it, with what came in it since. Where nothing did, that
  /// is as it was; where a message of yours after it did, that one is what
  /// opened the thread again and what it's yours in by.
  Future<void> _takeBack(int threadId, _Going going) async {
    final messages = _going[threadId] ?? const <_Going>[];
    final after = messages.skip(messages.indexOf(going) + 1).firstOrNull;
    _going[threadId]?.remove(going);
    final row = _threads[threadId];
    if (row == null) return;
    // Its last word is this message's still, or the one after it found it so.
    ChatThread without(ChatThread row) {
      final last = !row.lastByAgent && row.lastAt == going.at;
      final opened = last && row.resolvedAt == null;
      final before = going.before;
      return row.copyWith(
        yoursIn: before.yoursIn,
        lastAt: last ? before.lastAt : row.lastAt,
        lastIn: last ? before.lastIn : row.lastIn,
        lastByAgent: last ? before.lastByAgent : row.lastByAgent,
        resolvedAt: opened ? before.resolvedAt : row.resolvedAt,
        resolvedIn: opened ? before.resolvedIn : row.resolvedIn,
        resolvedByAgent: opened ? before.resolvedByAgent : row.resolvedByAgent,
      );
    }

    if (after != null) {
      after.before = without(after.before);
      await _update(row.copyWith(replies: row.replies - 1));
    } else {
      await _update(without(row).copyWith(replies: row.replies - 1));
    }
  }

  /// Lets go of what your messages in thread [threadId] found it as, once
  /// none of them is going.
  void _letGo(int threadId) {
    if (_going[threadId]?.every((going) => going.done) ?? false) {
      _going.remove(threadId);
    }
  }

  /// Runs [send], your message to chat [chatId]'s agent in one of its
  /// threads, once those before it there are taken (S600): its turn ends as
  /// it's [taken], its rows written, or as it fails, never waiting for its
  /// typing, which its agent's own lane puts in order (SPEC §22).
  Future<T> _inOrder<T>(
    int chatId,
    Future<T> Function(void Function() taken) send,
  ) async {
    late final Future<T> sent;
    await _turns.run(chatId, () {
      final taken = Completer<void>();
      sent = send(() {
        if (!taken.isCompleted) taken.complete();
      });
      final ended = sent.then<void>((_) {}, onError: (Object _) {});
      _sending.add(ended);
      unawaited(ended.whenComplete(() => _sending.remove(ended)));
      return Future.any([taken.future, ended]);
    });
    return sent;
  }

  /// Resolves thread [threadId] as yours (threads.resolve). Returns it.
  ///
  /// With your [sendId], the app's id for it, it's taken once (S629), and
  /// the thread carries it: the latest Resolve's id sent again changes
  /// nothing, though the thread opened again since. One resolved already
  /// stays as it was, and is told with the id, by which the app knows its
  /// own Resolve is in.
  ///
  /// Throws [AgentException] `notFound` for no such thread.
  Future<ChatThread> resolve(int threadId, {String? sendId}) async {
    await _read.future;
    return _write(_rowOf(threadId).chatId, () async {
      final row = _rowOf(threadId);
      if (sendId != null && row.resolveSendId == sendId) return _view(row);
      return _view(await _resolved(row, sendId: sendId));
    });
  }

  /// Your read of thread [threadId], once the app showed it whole
  /// (threads.read): its agent's messages up to the one of [upTo], the
  /// latest it had drawn, are no longer unread, and one that came since is
  /// still (S830); with none, as an app from before says, up to the latest.
  /// Never moved back. Returns it.
  ///
  /// Throws [AgentException] `notFound` for no such thread.
  Future<ChatThread> read(int threadId, {DateTime? upTo}) async {
    await _read.future;
    return _write(_rowOf(threadId).chatId, () async {
      final row = _rowOf(threadId);
      final (latest, read) = (row.agentAt, row.readAt);
      if (latest == null || read == latest) return _view(row);
      // Its latest by its date itself, never by which is later (S674;
      // [_view]).
      final whole =
          upTo == null ||
          upTo.millisecondsSinceEpoch == latest.millisecondsSinceEpoch;
      if (!whole && read != null && !upTo.isAfter(read)) return _view(row);
      return _view(
        await _update(row.copyWith(readAt: whole ? latest : upTo.toUtc())),
      );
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
    final typed = onOneLine(title, max: 120);
    final topic = typed.isNotEmpty
        ? typed
        : _firstWords(await _firstMessageOf(_rowOf(threadId)));
    return _write(_rowOf(threadId).chatId, () async {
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
      throw _invalid('open needs its first message');
    }
    return _write(caller.id!, () async {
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
          lastIn: _placeNow(caller.id!),
          lastByAgent: true,
          agentAt: now,
          agentIn: _placeNow(caller.id!),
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
    if (text.isEmpty) throw _invalid('reply needs its message');
    final threadId = _named(caller.id!, thread);
    return _write(caller.id!, () async {
      final now = _now().toUtc();
      final row = _rowOf(threadId);
      await _addMessage(row, text, now);
      final written = await _update(
        row.copyWith(
          replies: row.replies + 1,
          lastAt: now,
          lastIn: _placeNow(row.chatId),
          lastByAgent: true,
          agentAt: now,
          agentIn: _placeNow(row.chatId),
          resolvedAt: null,
          resolvedIn: null,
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
    return _write(caller.id!, () async {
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
        _spanCame(
          ThreadSpan(
            threadId: threadId,
            chatId: told.chatId,
            path: _pathNow(told.chatId, path),
            start: start,
            end: end,
            at: at,
            kind: kind,
          ),
        );
      // Its agent's words alone: a limit's notice, or any line its adapter
      // reads as a failure, is no answer of its (S549).
      case TailItems(:final items, :final places):
        final words = [
          for (final item in items)
            if ((item.threadId, places[item.id]) case (
              final threadId?,
              final place?,
            ) when isAgentWords(item) && !item.queued)
              (threadId: threadId, at: item.at, place: place),
        ];
        if (words.isNotEmpty) {
          _inTurn(told.chatId, () => _answered(told.chatId, words));
        }
      // Its last transcript's runs end as it read them.
      case TailSwitched():
        _inTurn(told.chatId, () async => _settleOpen(chatId: told.chatId));
      default:
    }
  }

  /// Takes [span] as the tail told it: new, or its end come. It's known
  /// here at once, so a page read from now on has its lines in its thread,
  /// as one read after your message's fate is told typed (S781), and it's
  /// written in its turn. A new run is then read on from its start
  /// ([_settle]), for the words its agent wrote in it before the tail told
  /// it, as a run a restart found under way holds. A run that ended never
  /// opens again, as one read back ([readOn]) is told from its start.
  void _spanCame(ThreadSpan span) {
    final kept = _keptOf(span);
    if (kept != null && (span.end == null || kept.end == span.end)) return;
    final begins =
        kept == null && span.kind == ThreadSpanKind.turn && span.end == null;
    _knowSpan(
      kept == null ? span : kept.copyWith(end: span.end, kind: span.kind),
    );
    _inTurn(span.chatId, () async {
      // As it stands by its turn; none once its chat is deleted.
      if (_keptOf(span) case final known?) await _storeSpan(known);
      if (begins) _settle(span);
    });
  }

  /// [span] as it's kept now, by its thread and where it starts, in the file
  /// its transcript is in now ([_pathNow]); null for none.
  ThreadSpan? _keptOf(ThreadSpan span) {
    final path = _pathNow(span.chatId, span.path);
    return (_spans[span.chatId] ?? const <ThreadSpan>[])
        .where(
          (each) =>
              each.threadId == span.threadId &&
              each.path == path &&
              each.start == span.start,
        )
        .firstOrNull;
  }

  /// The file that chat [chatId]'s transcript once at [path] is in now, as
  /// the threads were told it moved: [path] itself for one that didn't.
  String _pathNow(int chatId, String path) {
    final moved = _moved[chatId] ?? const {};
    var now = path;
    for (var to = moved[now]; to != null; to = moved[now]) {
      now = to;
    }
    return now;
  }

  /// [words], the agent's in threads of chat [chatId], as the tail told
  /// them, in their order: each thread's latest taken ([_agentWords]) in the
  /// turn under way in it then.
  Future<void> _answered(
    int chatId,
    List<({int threadId, DateTime at, TranscriptPlace place})> words,
  ) async {
    final latest = {for (final each in words) each.threadId: each};
    for (final (:threadId, :at, :place) in latest.values) {
      final row = _threads[threadId];
      if (row == null || row.chatId != chatId) continue;
      final turn = _runAt(chatId, place, threadId: threadId);
      await _agentWords(row, at, place, turn);
    }
  }

  /// The run under way at [place] of chat [chatId]'s transcripts, or the last
  /// that ended before it: thread [threadId]'s alone where one is given, else
  /// any of the chat's threads'. Null for none.
  ThreadSpan? _runAt(int chatId, TranscriptPlace place, {int? threadId}) {
    final path = _pathNow(chatId, place.path);
    return (_spans[chatId] ?? const <ThreadSpan>[])
        .where(
          (span) =>
              (threadId == null || span.threadId == threadId) &&
              span.kind == ThreadSpanKind.turn &&
              span.path == path &&
              span.start <= place.offset,
        )
        .fold<ThreadSpan?>(
          null,
          (newest, span) =>
              newest == null || span.start > newest.start ? span : newest,
        );
  }

  /// The thread that chat [chatId]'s turn that ended at [end] answered in,
  /// by its row's id (S834), its call's to name; null for a turn of the
  /// chat's own, and where nothing tells.
  Future<int?> answeredIn(int chatId, TranscriptPlace? end) async {
    final run = end == null ? null : _runAt(chatId, end);
    if (end == null || run == null) return null;
    try {
      final ended =
          run.end ??
          (await transcripts.runOf(
            chatId,
            run.path,
            run.start,
            threadId: run.threadId,
          ))?.end;
      return ended != null && ended >= end.offset ? run.threadId : null;
    } on ReadsOver {
      // Its call isn't made without its thread: the next start's is (S983).
      rethrow;
    } on Object catch (error) {
      _log('could not read which thread chat $chatId answered in: $error');
      return null;
    }
  }

  /// Thread [threadId]'s agent's latest words in it, as its call says them
  /// (S834); null for none, and where they couldn't be read.
  Future<String?> saidIn(int threadId) async {
    try {
      final words = (await page(threadId)).items.where(isAgentWords).lastOrNull;
      return words == null ? null : rowTextOf(words);
    } on ReadsOver {
      // Its call is owed still, and the next start sends it (S983).
      rethrow;
    } on Object catch (error) {
      _log('could not read the words of thread $threadId: $error');
      return null;
    }
  }

  /// Where what's done now stands in chat [chatId]'s transcript, as a
  /// thread's row keeps it.
  String _placeNow(int chatId) => agents.placeNow(chatId).toString();

  /// Whether chat [chatId]'s line dated [at], at [place], comes after what a
  /// row dates [than] and places [thanIn] (S674): by their places, or by
  /// their dates for what a server before S674 wrote. So it does where the
  /// row holds none.
  Future<bool> _isAfter(
    int chatId,
    DateTime at,
    TranscriptPlace place,
    DateTime? than,
    String? thanIn,
  ) async => switch ((than, TranscriptPlace.parse(thanIn))) {
    (null, _) => true,
    (final than?, final thanIn?) =>
      place.isAfter(thanIn) ??
          await _comesAfter(
            chatId,
            (place: place, at: at),
            (place: thanIn, at: than),
          ),
    (final than?, null) => at.isAfter(than),
  };

  /// Whether [line] comes after [other] among chat [chatId]'s transcripts
  /// (S674), each it has recorded read by then.
  Future<bool> _comesAfter(
    int chatId,
    PlacedLine line,
    PlacedLine other,
  ) async {
    await transcripts.transcriptsOf(chatId);
    return transcripts.comesAfter(chatId, line, other);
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
    TranscriptPlace place,
    ThreadSpan? turn,
  ) async {
    final counts = turn != null && !turn.answered;
    final reopens =
        row.resolvedAt != null &&
        row.resolvedByAgent != true &&
        await _isAfter(
          row.chatId,
          at,
          place,
          row.resolvedAt,
          row.resolvedIn,
        );
    final newer = await _isAfter(
      row.chatId,
      at,
      place,
      row.agentAt,
      row.agentIn,
    );
    if (!counts && !reopens && !newer) return;
    if (counts) await _countSpan(turn, answered: true);
    // Its last, unless yours came after it, or it was its last already.
    final last = await _isAfter(row.chatId, at, place, row.lastAt, row.lastIn);
    final written = await _update(
      row.copyWith(
        replies: row.replies + (counts ? 1 : 0),
        lastAt: last ? at : row.lastAt,
        lastIn: last ? '$place' : row.lastIn,
        lastByAgent: last || row.lastByAgent,
        agentAt: newer ? at : row.agentAt,
        agentIn: newer ? '$place' : row.agentIn,
        resolvedAt: reopens ? null : row.resolvedAt,
        resolvedIn: reopens ? null : row.resolvedIn,
        resolvedByAgent: reopens ? null : row.resolvedByAgent,
      ),
    );
    _agentWrote(written, at);
  }

  /// The runs left going, of every chat or of chat [chatId], each read on
  /// from its start ([_settle]), one after another: those a restart or a new
  /// transcript left behind.
  void _settleOpen({int? chatId}) => _beside([
    for (final spans in _spans.values)
      for (final span in spans)
        if (span.end == null &&
            span.kind == ThreadSpanKind.turn &&
            (chatId == null || span.chatId == chatId))
          span,
  ]);

  /// Reads [span]'s run on from its start, beside the writes ([_beside]).
  void _settle(ThreadSpan span) => _beside([span]);

  /// Reads each of [runs] on from its start as the tail would have read it
  /// ([_settled]), one after another, each one's failure logged: beside the
  /// writes, never in them, so that no message of yours waits for a
  /// transcript's read (S600).
  void _beside(List<ThreadSpan> runs) {
    if (runs.isEmpty) return;
    unawaited(
      _runs.run([for (final run in runs) run.threadId], () async {
        for (final run in runs) {
          try {
            while (!await _settled(run)) {}
          } on Object catch (error) {
            _log.couldNot('keep a thread', error);
          }
        }
      }),
    );
  }

  /// Reads [span]'s run on from its start as the tail would have read it,
  /// then keeps what it read: it closes where its transcript shows its end,
  /// and its agent's latest words in it are taken ([_agentWords]), those
  /// that came while the server was away included. One counted answered that
  /// holds none of its agent's words, read whole, answered no one: a server
  /// before S549 counted a failure's line as its words, as Claude's notice
  /// of its usage limit ([isAgentWords]), and that count goes
  /// ([_unanswered]). Returns false, with that count as it was, when its
  /// thread moved while it was read: it's to read again.
  Future<bool> _settled(ThreadSpan span) async {
    final before = _threads[span.threadId];
    if (before == null) return true;
    final its = _keptOf(span) ?? span;
    final answered = its.answered;
    final run = await transcripts.runOf(
      its.chatId,
      its.path,
      its.start,
      threadId: its.threadId,
    );
    if (run == null) return true;
    final answersNoOne = answered && run.whole && run.words == null;
    final heard = answersNoOne ? await _heardBesides(before, its) : null;
    return _write(span.chatId, () async {
      final row = _threads[span.threadId];
      if (row == null) return true;
      var kept = _keptOf(span) ?? span;
      if (run.end case final end? when kept.end == null) {
        kept = kept.copyWith(end: end);
        await _keepSpan(kept);
      }
      if (run.words case (:final at, :final place)?) {
        await _agentWords(row, at, place, kept);
      } else if (answersNoOne) {
        if (!identical(row, before)) return false;
        await _unanswered(row, kept, heard);
      }
      return true;
    });
  }

  /// When thread [row]'s agent's latest words came in it besides those of
  /// [turn], its messages through `ruddr thread` and its other turns' words;
  /// null for none.
  Future<DateTime?> _heardBesides(ChatThread row, ThreadSpan turn) async {
    DateTime? agentAt;
    for (final message in await _messagesOf(row)) {
      agentAt = _later(agentAt, message.at);
    }
    for (final other in _spansIn(row)) {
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
      if (run?.words?.at case final at?) agentAt = _later(agentAt, at);
    }
    return agentAt;
  }

  /// Thread [row]'s spans.
  List<ThreadSpan> _spansIn(ChatThread row) => [
    for (final span in _spans[row.chatId] ?? const <ThreadSpan>[])
      if (span.threadId == row.id) span,
  ];

  /// [turn], thread [row]'s turn counted answered, answered no one
  /// ([_settled]): it counts no more among its replies, and its agent's
  /// latest words are those it had besides, at [agentAt] ([_heardBesides]);
  /// its latest message, theirs or yours, whichever came last: yours its
  /// row's last where that was yours, as one Claude holds queued, or the
  /// latest starting one of its spans.
  Future<void> _unanswered(
    ChatThread row,
    ThreadSpan turn,
    DateTime? agentAt,
  ) async {
    await _countSpan(turn, answered: false);
    // Yours, the latest: the row's last message where it was yours, as a
    // message Claude holds queued that starts no span yet, else the
    // latest that started one of its spans.
    var yours = turn.at;
    if (row.lastAt case final at? when !row.lastByAgent) {
      yours = _later(yours, at);
    }
    for (final span in _spansIn(row)) {
      if (span.kind != ThreadSpanKind.from) yours = _later(yours, span.at);
    }
    // Counted by a server before S549, whose rows go by their dates alone.
    final written = await _update(
      row.copyWith(
        replies: row.replies > 0 ? row.replies - 1 : 0,
        agentAt: agentAt,
        agentIn: null,
        lastIn: null,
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

  /// [row] resolved now, by its agent or by you, with your Resolve's
  /// [sendId] when it has one; as it was, when it is, but for that id.
  Future<ChatThread> _resolved(
    ChatThread row, {
    bool byAgent = false,
    String? sendId,
  }) async {
    final stands = row.resolvedAt != null;
    if (stands && sendId == null) return row;
    return _update(
      row.copyWith(
        resolvedAt: stands ? row.resolvedAt : _now().toUtc(),
        resolvedIn: stands ? row.resolvedIn : _placeNow(row.chatId),
        resolvedByAgent: stands ? row.resolvedByAgent : byAgent,
        resolveSendId: sendId ?? row.resolveSendId,
      ),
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

  /// The number chat [chatId]'s next thread takes: one more than its last,
  /// one starting there included, whose row isn't written yet.
  int _nextNumber(int chatId) =>
      [
        for (final row in _threads.values)
          if (row.chatId == chatId) row.number,
        ...?_starting[chatId],
      ].fold(0, (last, number) => number > last ? number : last) +
      1;

  /// The words of [row]'s first message, as its pages read back to its
  /// start: the chat's message it started from, else its first; for one of
  /// pictures alone, that ([rowTextOf]; L684).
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
    return first == null ? '' : rowTextOf(first) ?? '';
  }

  /// What [place], a file's lines, tells its agent after your words
  /// (S132): an empty line, `on <file>:<first>-<last> in <worktree>:`,
  /// then the lines, numbered; nothing for none. Outdated, it says that they
  /// changed since they were noted, before them as they were (A617).
  static String _placed(ThreadPlace? place) {
    if (place == null) return '';
    final (:folder, :path, :first, :last, :lines, marks: _, :outdated) = place;
    final named = first == last ? '$path:$first' : '$path:$first-$last';
    final since = outdated
        ? ', as read when this was noted, and changed since'
        : '';
    return '\n\non $named in $folder$since:${linesShown(first, lines)}';
  }

  /// A thread's topic from your words: their first line's start.
  static String _firstWords(String words) {
    final line = oneLine(words, max: 80);
    return line.isEmpty ? 'Thread' : line;
  }

  /// [row] as it is sent: whether its agent's latest is unread, one that
  /// came after your last message in it and that you haven't read, and whether
  /// it waits on you, open with your word in it and its agent's the last,
  /// unread (threads.md, *The panel is a page's margin*; L163): read, it's
  /// answered, open until resolved, and its agent's next reply makes it
  /// wait again. With the words of its message it started on (S409), from
  /// its file.
  ChatThread _view(ChatThread row) {
    // Read, it holds the date of its agent's latest as you read it: any other
    // latest since is unread, whatever its date (S674). One a server before
    // S674 wrote goes by their dates.
    final unread =
        row.lastByAgent &&
        switch ((row.agentAt, row.readAt)) {
          (null, _) => false,
          (_, null) => true,
          (final latest?, final read?) =>
            row.agentIn == null ? latest.isAfter(read) : latest != read,
        };
    return row.copyWith(
      waitsOnYou:
          row.resolvedAt == null && row.yoursIn && row.lastByAgent && unread,
      unread: unread,
      words: _words[row.id],
    );
  }

  /// What [line], a thread's in its chat, is named by (S758): its topic, and
  /// its code, as `t3`. Null for one it doesn't have.
  ({String name, String? code})? nameOf(ChatItem line) =>
      switch (_threads[line.threadId]) {
        final row? => (name: row.topic, code: 't${row.number}'),
        null => null,
      };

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

  void _tell(ChatThread row, {bool gone = false}) {
    if (_changes.isClosed) return;
    _changes.add((chatId: row.chatId, thread: row, gone: gone));
  }

  void _keep(ChatThread row) {
    _threads[row.id!] = row;
    _ids[(chatId: row.chatId, number: row.number)] = row.id!;
  }

  /// Writes [row], new, and keeps it; with the [record] of the send that
  /// starts it ([_with]). Its id was no thread's before (S978): its file is
  /// known as its own by it ([_readWords]), and its number may be that of one
  /// taken back.
  Future<ChatThread> _insert(ChatThread row, {WriteWithin? record}) async {
    final inserted = await _with(
      record,
      (session, tx) => NumberedRows.insertRow(
        session,
        row,
        numbered: (row, id) => row.copyWith(id: id),
        transaction: tx,
      ),
    );
    _keep(inserted);
    return inserted;
  }

  /// [write], alone, or in one transaction with a send's own [record],
  /// written first (S600; [SendAttempt.taking]).
  Future<ChatThread> _with(
    WriteWithin? record,
    Future<ChatThread> Function(Session session, Transaction? tx) write,
  ) => withSession(
    (session) => record == null
        ? write(session, null)
        : session.db.transaction((tx) async {
            await record(session, tx);
            return write(session, tx);
          }),
  );

  /// Writes a send's own [record] alone, its thread's rows written before.
  Future<void> _writeRecord(WriteWithin record) => withSession(
    (session) => session.db.transaction((tx) => record(session, tx)),
  );

  /// Writes [row], with the [record] of the send that moves it ([_with]),
  /// keeps it and tells its watchers, and its chat's row how its threads
  /// stand ([_tellRow]).
  Future<ChatThread> _update(ChatThread row, {WriteWithin? record}) async {
    final written = await _with(
      record,
      (session, tx) => ChatThread.db.updateRow(session, row, transaction: tx),
    );
    _keep(written);
    _tell(written);
    _tellRow(written.chatId);
    return written;
  }

  /// Takes back [row], whose first message its agent never took for [why],
  /// on every device (S600): its row, where it started, and its file, which
  /// holds what it's on alone ([_keepWords], [_keepLines]), so a thread that
  /// takes its number next starts with none. Its send is refused in the same transaction
  /// (S629), so no start types it again in a thread that's gone.
  Future<void> _forget(ChatThread row, {required Object why}) async {
    final refused = SendOnce.writesOf(
      refused: [
        if (row.sendId case final sendId?)
          (sendId: sendId, why: SendOnce.whyOf(why)),
      ],
    );
    await withSession(
      (session) => session.db.transaction((tx) async {
        await refused?.call(session, tx);
        await ThreadSpan.db.deleteWhere(
          session,
          where: (t) => t.threadId.equals(row.id),
          transaction: tx,
        );
        await ChatThread.db.deleteRow(session, row, transaction: tx);
      }),
    );
    _threads.remove(row.id);
    _ids.remove((chatId: row.chatId, number: row.number));
    _spans[row.chatId]?.removeWhere((span) => span.threadId == row.id);
    if (_words.remove(row.id) != null || row.folder != null) {
      await _fileOf(row).delete();
    }
    _tell(row, gone: true);
    _tellRow(row.chatId);
  }

  /// Keeps where thread [row] starts, on the chat's message [from]: its line's
  /// span, none for one that only the chat's record holds (S805).
  Future<void> _keepFrom(ChatThread row, ChatMessageAt from) async {
    if (from.line case (:final path, :final start, :final end)?) {
      await _keepSpan(
        ThreadSpan(
          threadId: row.id!,
          chatId: row.chatId,
          path: path,
          start: start,
          end: end,
          at: from.at,
          kind: ThreadSpanKind.from,
        ),
      );
    }
  }

  /// A send of yours is known by its line, [typed]: the threads on the message
  /// that stood for it with none start on that line from here ([_onLines]).
  void _onTyped(({int chatId, String item, String sendId}) typed) {
    final stood = SendOnce.unseenItem(typed.sendId);
    if (typed.item == stood) return;
    _onLines([
      for (final row in _threads.values)
        if (row.chatId == typed.chatId && row.fromItem == stood) row.id!,
    ]);
  }

  /// Has each of [threadIds], threads on a message that only the chat's record
  /// held, start on that message's own line, once it came late (S752, S805):
  /// the message, its place in the thread and the thread's line in its chat
  /// are the line's. The line is read beside the writes, as a run is
  /// ([_beside]).
  void _onLines(List<int> threadIds) {
    if (threadIds.isEmpty) return;
    unawaited(
      _runs.run(threadIds, () async {
        for (final threadId in threadIds) {
          try {
            await _onLine(threadId);
          } on Object catch (error) {
            _log.couldNot('keep a thread', error);
          }
        }
      }),
    );
  }

  Future<void> _onLine(int threadId) async {
    final before = _threads[threadId];
    final fromItem = before?.fromItem;
    if (before == null || fromItem == null) return;
    final now = await transcripts.messageAt(before.chatId, fromItem);
    if (now == null || now.line == null) return;
    await _write(before.chatId, () async {
      final row = _threads[threadId];
      if (row == null || row.fromItem != fromItem) return;
      await _keepFrom(row, now);
      _tellLine(
        await _update(row.copyWith(fromItem: now.itemId, fromAt: now.at)),
      );
    });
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

  /// Keeps the lines [row] is on, as [on] has them, and the marks of their
  /// file's text (A617), first in its file, as [_keepWords] keeps words.
  Future<void> _keepLines(ChatThread row, ThreadPlace on) async {
    final file = _fileOf(row);
    await file.delete();
    await file.add({
      'kind': 'lines',
      'thread': row.id,
      'lines': on.lines,
      'marks': on.marks,
    }, _now());
  }

  /// Where each thread on the file at [path] of worktree [folder] stands in
  /// [text], the file's lines as they were read (A617), in the order they
  /// were started: found by the diff of the text it was written on and this
  /// one, those written on the same text by the same one ([LinesSince]), what
  /// else the server does going on between two. One from before its file kept
  /// its lines, or whose file can't be read, logged, is on those of its row's
  /// numbers.
  Future<List<FilesNoteLines>> standingIn(
    String folder,
    String path,
    List<String> text,
  ) async {
    await _read.future;
    final rows = [
      for (final row in _threads.values)
        if (row.folder == folder && row.path == path) row,
    ]..sort((a, b) => a.id!.compareTo(b.id!));
    if (rows.isEmpty) return const [];
    final marks = lineMarksOf(text);
    final diffs = <String, LinesSince>{};
    Future<LinesSince> since(String had) async {
      if (diffs[had] case final made?) return made;
      if (diffs.isNotEmpty) await Future<void>.delayed(Duration.zero);
      return diffs[had] = LinesSince(had, now: text, nowMarks: marks);
    }

    return [
      for (final row in rows) await _standingIn(row, since),
    ];
  }

  Future<FilesNoteLines> _standingIn(
    ChatThread row,
    Future<LinesSince> Function(String marks) since,
  ) async {
    final first = row.firstLine!, last = row.lastLine!;
    try {
      if (await _fileOf(row).first() case {
        'kind': 'lines',
        'thread': final int id,
        'lines': final List<Object?> lines,
        'marks': final String had,
      } when id == row.id) {
        final its = [...lines.cast<String>()];
        final now = (await since(had)).standing(its, first: first);
        return FilesNoteLines(
          thread: row.id!,
          first: now?.first,
          last: now?.last,
          were: now == null ? its : null,
        );
      }
    } on Exception catch (error) {
      _log('could not read the lines of thread ${row.id}: $error');
    }
    return FilesNoteLines(thread: row.id!, first: first, last: last);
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

  /// Keeps [span], new or changed: known here ([_knowSpan]), then written.
  Future<void> _keepSpan(ThreadSpan span) {
    _knowSpan(span);
    return _storeSpan(span);
  }

  /// Keeps whether [turn] is counted [answered], known here once it's
  /// written, so one that couldn't be is counted at its agent's next words.
  /// Its end may come from the tail meanwhile ([_spanCame]), and stays.
  Future<void> _countSpan(ThreadSpan turn, {required bool answered}) async {
    ThreadSpan counted() =>
        (_keptOf(turn) ?? turn).copyWith(answered: answered);
    await _storeSpan(counted());
    _knowSpan(counted());
  }

  /// Knows [span] from here, in place of what it was, by its thread and
  /// where it starts ([_keptOf]).
  void _knowSpan(ThreadSpan span) {
    final spans = _spans[span.chatId] ??= [];
    spans.removeWhere(
      (each) =>
          each.threadId == span.threadId &&
          each.path == span.path &&
          each.start == span.start,
    );
    spans.add(span);
  }

  /// Its spans go to the file it's in now, each kept once, with what the tail
  /// told of it in either: known there first, then written, as any span is
  /// (S781). What the tail tells later still, from the file it's about to
  /// leave, and what a run read on from there finds ([_settled]), is of the
  /// same spans, where they are now ([_pathNow]).
  @override
  void transcriptMoved(
    int chatId, {
    required String from,
    required String to,
  }) => _inTurn(chatId, () async {
    // Back in a file it once left, it's there again.
    (_moved[chatId] ??= {})
      ..remove(to)
      ..[from] = to;
    final its = [
      for (final span in _spans[chatId] ?? const <ThreadSpan>[])
        if (span.path == from) span,
    ];
    if (its.isEmpty) return;
    for (final span in its) {
      final there = _keptOf(span.copyWith(path: to));
      span
        ..path = to
        ..end ??= there?.end
        ..answered = span.answered || (there?.answered ?? false);
      _knowSpan(span);
    }
    await withSession(
      (session) => session.db.transaction((tx) async {
        await ThreadSpan.db.deleteWhere(
          session,
          where: (t) => t.chatId.equals(chatId) & t.path.equals(from),
          transaction: tx,
          noReturn: true,
        );
        await ThreadSpan.db.upsert(
          session,
          [for (final span in its) span.copyWith(id: null)],
          conflictColumns: (t) => [t.threadId, t.path, t.start],
          updateColumns: (t) => [t.end, t.kind, t.answered],
          transaction: tx,
          noReturn: true,
        );
      }),
    );
  });

  /// Writes [span], new or changed, by its thread and where it starts.
  Future<void> _storeSpan(ThreadSpan span) => withSession(
    (session) => ThreadSpan.db.upsertRow(
      session,
      span.copyWith(id: null),
      conflictColumns: (t) => [t.threadId, t.path, t.start],
      updateColumns: (t) => [t.end, t.kind, t.answered],
    ),
  );

  /// [row]'s file of its agent's messages, as a page's thread is kept: read
  /// at each ask, the lines that can't be read logged once.
  ThreadFile _fileOf(ChatThread row) => ThreadFile(
    _pathOf(row),
    log: (message) {
      if (_lostTold.add(message)) _log(message);
    },
  );

  String _pathOf(ChatThread row) =>
      '$directory/threads/${row.chatId}/t${row.number}.jsonl';

  /// What was logged of the lines of its files that can't be read.
  final _lostTold = <String>{};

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

  /// Runs [write] of chat [chatId]'s threads after that chat's writes before it,
  /// one at a time.
  Future<T> _write<T>(int chatId, Future<T> Function() write) =>
      _writes.run(chatId, write);

  /// [write] in chat [chatId]'s turn, its failure logged.
  void _inTurn(int chatId, Future<void> Function() write) {
    unawaited(
      _write(chatId, write).catchError((Object error) {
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

/// Your message in a thread, going to its agent (S600;
/// [ThreadService._takeBack]).
final class _Going {
  _Going(this.before, this.at);

  /// The thread's row as this message found it, without those before it that
  /// its agent never took.
  ChatThread before;

  /// When the server took it, the thread's last word from then.
  final DateTime at;

  /// Whether what became of it is known.
  bool done = false;
}
