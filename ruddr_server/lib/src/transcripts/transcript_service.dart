import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_machine.dart' show WaitedFor;
import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../agents/agent_views.dart';
import '../agents/command_apart.dart' show withoutImageMarks;
import '../agents/send_once.dart' show SendOnce;
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import '../reads_aside.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';
import '../timing/model_build.dart' show BuildTiming;
import '../approvals/pending_approvals.dart' show summaryLine, whatLength;
import 'adapter.dart';
import 'answered.dart' show isAgentWords, isSaid;
import 'chat_addresses.dart';
import 'chat_links.dart';
import 'chat_map.dart';
import 'chat_tokens.dart';
import 'chat_work.dart';
import 'goal_book.dart' show GoalStand, StoppedGoal, noGoalStand;
import 'goal_reader.dart';
import 'chat_tail.dart';
import 'file_tail.dart';
import 'entry.dart';
import 'launch_reads.dart';
import 'line_machine.dart';
import '../keyed_reads.dart';
import 'lost_connection_lines.dart';
import 'packed_transcript.dart';
import 'page_lead.dart';
import 'pager.dart';
import 'run_ledger.dart';
import 'session_files.dart';
import 'subagent_runs.dart' show SubagentRecord, SubagentRecords;
import 'summary.dart'
    show TranscriptSummary, firstTimeIn, summarize, summaryScan, titleAtStart;
import 'tail_view.dart';
import 'team_calls.dart';
import 'thread_routing.dart';
import 'transcript_order.dart';
import 'transcript_place.dart';
import 'turn_opener.dart';
import 'turn_over.dart';
import 'turn_fill.dart';
import 'typed_images.dart' show LineImages;
import 'whole_at.dart';
import 'whose_turns.dart';
import 'words_to_you.dart' show WordsToYouReader;

part 'piece_pages.dart';
part 'subagent_pages.dart';

/// One session as its `ruddr.s.<session id>` label tells it (SPEC §9.1).
typedef LabelledSession = ({
  String sessionId,
  String path,
  String source,
  DateTime at,
});

/// The sessions [labels] name, oldest first. A label that is not the
/// hook's JSON is left out.
List<LabelledSession> labelledSessions(Map<String, String> labels) {
  final sessions = <LabelledSession>[];
  for (final MapEntry(:key, :value) in labels.entries) {
    if (!key.startsWith('ruddr.s.')) continue;
    final sessionId = key.substring('ruddr.s.'.length);
    try {
      final json = jsonDecode(value);
      if (json case {
        'path': final String path,
        'source': final String source,
        'at': final int at,
      } when sessionId.isNotEmpty) {
        sessions.add((
          sessionId: sessionId,
          path: path,
          source: source,
          at: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
        ));
      }
    } on FormatException {
      // Not the hook's label.
    }
  }
  return sessions..sort((a, b) => a.at.compareTo(b.at));
}

/// The transcripts of the sessions [labels] name ([labelledSessions]), by
/// path, in their order, the one its agent is on now last (S674).
List<String> transcriptsIn(Map<String, String> labels) {
  final now = labels['ruddr.transcript'];
  return [
    ...{
      for (final session in labelledSessions(labels))
        if (session.path != now) session.path,
    },
    ?now,
  ];
}

/// What a chat's transcript row tells of the agent that wrote it (S648).
extension TranscriptWriter on ChatTranscript {
  /// The agent that wrote it: the one its row names, else, for a row made
  /// before rows named theirs, its chat's, [chatAgent].
  AgentKind writtenBy(AgentKind chatAgent) => agent ?? chatAgent;

  /// Its parts as its chat shows them ([parts]): its last only once its
  /// session was labelled at or after the time it goes on from, as its
  /// agent labels the session it runs in, so that a launch that took the
  /// chat back to it and failed before its agent ran there leaves the chat
  /// as it was (other-agents.md). A row whose first part alone is left
  /// shows whole, in its place by its own time.
  List<TranscriptPart> get shownParts {
    final parts = this.parts ?? const <TranscriptPart>[];
    return parts.length > 1 && at.isBefore(parts.last.at)
        ? parts.sublist(0, parts.length - 1)
        : parts;
  }
}

/// A chat's message, whatever it's kept in (S805): the chat item that draws it
/// now, when it was said, and where its line lies in the chat's transcripts,
/// null for one that only Ruddr's record holds.
typedef ChatMessageAt = ({
  String itemId,
  DateTime at,
  ({String path, int start, int end})? line,
});

/// The newest of [rows], chat transcripts in their order, that [agent]
/// wrote, as what its agent last ran on is read from (S648): never
/// another agent's, whose lines aren't its. Null for none.
ChatTranscript? newestOf(List<ChatTranscript> rows, AgentKind agent) =>
    rows.where((row) => row.writtenBy(agent) == agent).lastOrNull;

/// The chats' transcripts (SPEC §9): which files each chat's agent wrote,
/// found from the hook's labels, its history newest first, and its live
/// tail.
///
/// Every session leaves a `ruddr.s.<id>` label, so each snapshot (a
/// reconnect, a core restart, `missed`) brings back the transcripts made
/// while the server was away: a `/clear`, a resume.
final class TranscriptService {
  TranscriptService({
    required this.gateway,
    required this.withSession,
    required this.chatOf,
    required this.addressOf,
    this.senderChat,
    this.teamTarget,
    this.compactionLine,
    this._recordedLines,
    this._saidLines,
    this.limitLines,
    this.limitsStandFor,
    this.images,
    this.typedByRuddr,
    this.withSendId,
    this.drawnNow,
    this.homes = const {},
    this.loginsOf,
    this.scans,
    this.files,
    ChatLinkReader? links,
    ChatWorkReader? work,
    ChatTokensReader? tokens,
    ChatGoalReader? goals,
    ChatAddressReader? addresses,
    MapKeeper? maps,
    this.readAside = readOnLoop,
    ReadAside? readPartsAside,
    this.mapPart = 8 * 1024 * 1024,
    ReadAside? readRowsAside,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    this.turnPages = 20,
    void Function(String message)? log,
  }) : readPartsAside = readPartsAside ?? readAside,
       readRowsAside = readRowsAside ?? readAside,
       _pager = pager ?? ((adapter) => TranscriptPager(adapter: adapter)),
       _log = log ?? ((_) {}),
       _links = links ?? ChatLinkReader(),
       _work = work ?? ChatWorkReader(),
       _tokens = tokens ?? ChatTokensReader(),
       _goals = goals ?? ChatGoalReader(),
       _addresses = addresses ?? ChatAddressReader(),
       _keeper = maps ?? MapKeeper();

  final HcGateway gateway;
  final WithSession withSession;

  /// Hears each name the transcript of chat `chatId`, its [AgentKind]'s,
  /// holds that no reader knows (S848; UnreadNames), from the chat's one tail,
  /// which reads each line as it comes: a page read again tells none twice.
  void Function(int chatId, AgentKind kind, UnreadIn reader, Object? name)?
  onUnread;

  /// Since when chat `chatId`'s agent waits for a wake it asked Ruddr for
  /// ([Wakes.askedSince]): a tail that starts reads back to there for whose turn
  /// it was asked in (S966). None without it, and null for a chat that waits for
  /// none.
  DateTime? Function(int chatId)? wakesSince;

  /// Which file each session's transcript is in (S778), for a chat whose
  /// terminal is gone, or about to start: a live one's labels name it
  /// (SessionStarts). None takes each where its row names it.
  final SessionFiles? files;

  /// What reads a page's lines off the server's loop (S808;
  /// `ReadsAside.run`); on it, without one.
  final ReadAside readAside;

  /// What reads the parts of a long history a chat's map is cut from (S945;
  /// [_cutParts]), one map's after another's: apart from [readAside], so that
  /// no page you open waits behind them. [readAside] without one.
  final ReadAside readPartsAside;

  /// How many bytes of its transcripts a chat's map is cut from at once, and
  /// kept, where there are more (S945; [_cutParts]).
  final int mapPart;

  /// What reads of a chat's transcripts what a start reads of every chat, its
  /// row's last lines and its tail's open turn (S840): apart from [readAside],
  /// so that no page you open waits behind them. [readAside] without one.
  final ReadAside readRowsAside;

  /// Each agent's own home, by its kind, where one that keeps its goal in a
  /// store of its own has it (S534; AgentProgram.goalHeldIn).
  final Map<AgentKind, String> homes;

  /// The folder each agent's subscriptions' own folders are in, by its kind
  /// (LoginFolders.of), whose Codex homes may keep a goal's words (S786). None
  /// without it.
  final String Function(AgentKind kind)? loginsOf;

  /// [kind]'s adapter, told where that agent keeps what its lines leave in a
  /// file (S786): what draws a chat's words reads by it, its thread, its row and
  /// its strip alike, so a long goal of Codex's says the same in each.
  TranscriptAdapter agentAdapter(
    AgentKind kind, {
    bool wholeToolText = false,
    OnUnread? unread,
    bool ofSubagent = false,
    int? ownFrom,
  }) {
    final (:home, :logins) = foldersOf(kind);
    return adapterFor(
      kind,
      wholeToolText: wholeToolText,
      home: home,
      logins: logins,
      unread: unread,
      ofSubagent: ofSubagent,
      ownFrom: ownFrom,
    );
  }

  /// Where [kind]'s agent keeps what its lines leave in a file, as
  /// [agentAdapter] tells its adapter: for a read in an isolate of its own,
  /// which makes that adapter there (S805; FindScan).
  AgentFolders foldersOf(AgentKind kind) =>
      (home: homes[kind], logins: loginsOf?.call(kind));

  /// Where each transcript's scan of the commands its agent left running
  /// and the skills it holds is kept as it moves, and found again at a
  /// start, which reads on from there (S354; [BackgroundReader.keepIn]);
  /// none keeps them in memory alone, each read whole at a start.
  final ScanKeeper? scans;

  /// When this server began: hc's word moved before it with no server to
  /// hear it, and after it as this one hears each move (S336).
  final _began = serverNow().toUtc();

  /// This server's chat row [chatId], or null.
  final Chat? Function(int chatId) chatOf;

  /// The hc address chat [chatId]'s row names, as its record's projection
  /// gives it (S170; AgentService.rowOf), or null.
  final String? Function(int chatId) addressOf;

  /// The chat whose agent ran in hc terminal `terminal` when a message it
  /// sent was recorded `at`, or null: what a message from another agent
  /// names as its sender's chat (SPEC §9.4). None without it.
  final int? Function(String terminal, DateTime at)? senderChat;

  /// The chat a team line of chat `chatId` names, from the chat `printed`
  /// its call printed it acted on (TeamService.lineTarget): what a start or
  /// a send names as its member's chat (§20). None without it.
  final int? Function(int chatId, ChatItemKind kind, int printed)? teamTarget;

  /// The compaction chat `chatId`'s compaction line at `at` is the line of,
  /// as the records' history keeps the `/compact`s they typed
  /// (CompactionLog.lineAt), or null: else a line is the full window's when
  /// Claude's own, or yours (§22).
  final Compaction? Function(int chatId, DateTime at)? compactionLine;

  /// The lines chat `chatId`'s pages take from the server's own records,
  /// not its transcripts, in any order: its pauses and resumes (§21), its
  /// decisions' cards and lines (§25), and its Allow?s that went (S31). A
  /// page takes them by time. None without it.
  ///
  /// Some of a chat's messages are in it alone ([isSaid]). So whoever reads
  /// what was said in a chat asks this service, which has them in their place
  /// among its transcripts' (S805), and never this or a transcript by itself:
  /// its pages ([page], [turn], [threadPage]), all that came since a read
  /// ([readOn]), all there is to search ([allOf]), and one message by its id
  /// ([messageAt]).
  final FutureOr<List<ChatItem>> Function(int chatId)? _recordedLines;

  /// Those of chat `chatId`'s [_recordedLines] that were said there ([isSaid]),
  /// for what reads them alone, as its links do ([_saidLinesOf]): none of its
  /// records' lines is made for them (S1008). Without it, they're found among
  /// all of them.
  final FutureOr<List<ChatItem>> Function(int chatId)? _saidLines;

  /// The ids of the lines of chat `chatId`'s transcripts its usage limits'
  /// lines take the place of (S204; AgentService.limitLinesOf), the
  /// agent's own words of each: a notice it wrote after one of them, as
  /// Claude's informational line, draws nothing wherever it's read (S549),
  /// as one after a usage limit's line read with it. None without it.
  final Set<String> Function(int chatId)? limitLines;

  /// Whether chat `chatId`'s lines of its usage limits stand for an item, its
  /// agent's own error of one (S855; AgentService.limitsStandForItem): no page
  /// draws it, as it never came live. None does without it.
  final bool Function(int chatId, ChatItem item)? limitsStandFor;

  LimitsStandFor _limitsOf(int chatId) =>
      (item) => limitsStandFor?.call(chatId, item) ?? false;

  /// Chat [chatId]'s [_recordedLines], its threads' messages among them, their
  /// read's time counted for the model build that asked for them, if any
  /// (S342; [BuildTiming]).
  Future<List<ChatItem>> _recordOf(int chatId) => BuildTiming.timedLines(
    () async => await _recordedLines?.call(chatId) ?? <ChatItem>[],
  );

  /// What was said in chat [chatId], and in its threads, that its record alone
  /// holds ([_saidLines]).
  Future<List<ChatItem>> _saidLinesOf(int chatId) async => [
    for (final line
        in await (_saidLines ?? _recordedLines)?.call(chatId) ??
            const <ChatItem>[])
      if (isSaid(line)) line,
  ];

  /// Chat [chatId]'s [_recordOf] as the chat itself holds it: a message in one
  /// of its threads is its thread's alone, as one in its transcripts is
  /// ([threadPage]).
  Future<List<ChatItem>> _recordedLinesOf(int chatId) async => [
    for (final line in await _recordOf(chatId))
      if (line.threadId == null || !isSaid(line)) line,
  ];

  /// Your messages' images (S72): a message of yours shows the chat's own
  /// it carried as its images. None without it.
  final ChatImages? images;

  /// Whether Ruddr typed into chat `chatId`'s agent the message whose
  /// `enqueue` recorded `words` at `at` (S220; AgentService.typedQueued):
  /// only such a one shows queued as yours. None does without it.
  final bool Function(
    int chatId,
    String words,
    DateTime at,
    TranscriptPlace place, {
    int? images,
  })?
  typedByRuddr;

  /// Each item as its reads give it out (S307; SendOnce.withSendId): the
  /// message of yours whose own line proved a send typed carries that
  /// send's id, its page's, its turn's, its fill's, its thread's and its
  /// whole read's alike; one it gives out none of, a loop's Stop (S531),
  /// none of them holds. As read without it.
  final ChatItem? Function(ChatItem item)? withSendId;

  /// The item that draws now the message that chat item `item` drew
  /// (SendOnce.drawnNow): another once the line of one that only the record
  /// held came late (S752). `item` itself without it.
  final Future<String> Function(String item)? drawnNow;

  /// [items] as its reads give them out ([withSendId]).
  List<ChatItem> _out(List<ChatItem> items) => switch (withSendId) {
    final shown? => [for (final item in items) ?shown(item)],
    null => items,
  };

  /// [page], chat [chatId]'s, as its reads give it out ([withSendId]), each
  /// call that started a subagent with what became of it ([_marked]; S976).
  Future<ChatPage> _outPage(int chatId, ChatPage page) async =>
      page.copyWith(items: await _marked(chatId, _out(page.items)));

  /// What a tail of chat [chatId] asks of [typedByRuddr].
  TypedByRuddr? _typedIn(int chatId) => switch (typedByRuddr) {
    final typed? => (words, at, place, {images}) => typed(
      chatId,
      words,
      at,
      place,
      images: images,
    ),
    null => null,
  };

  /// The chats' threads (S94; ThreadService), set once they start: your
  /// messages tagged with one are marked with it, and a chat's pages leave
  /// out its threads' lines. None until then.
  ThreadIndex? threads;

  final TranscriptPager Function(TranscriptAdapter adapter) _pager;
  final void Function(String message) _log;

  /// How many pages older than its newest a kept chat's turn holds at most
  /// (S151): a longer turn keeps its newest, and its newest page may go out
  /// with no lead.
  final int turnPages;

  /// Whether chat `chatId`'s kept turn keeps its fill (A170): a listed
  /// chat's but a member's (the owner, 2026-11-27, 22:40), as ChatWarming
  /// tells them. None does without it. A kept turn built before its chat
  /// joined or left a team is built again as it's asked for.
  bool Function(int chatId)? fillsAbove;

  /// Whether chat [chatId]'s kept turn keeps its fill ([fillsAbove]).
  bool _fills(int chatId) => fillsAbove?.call(chatId) ?? false;

  /// The view a chat's fill fills (A170; ChatViews), null before a device
  /// told its own: none fills without it.
  FillView? Function()? fillView;

  /// How many pages each chat's fills read since the start, by chat.
  final fillReads = <int, int>{};

  /// What each transcript told of its chat's artifacts and links (S103),
  /// kept where it says; in memory alone without one given.
  final ChatLinkReader _links;

  /// What each transcript told of its chat's work (S130), kept where it
  /// says; in memory alone without one given.
  final ChatWorkReader _work;

  /// What each transcript told of its chat's requests (S357), kept where
  /// it says; in memory alone without one given.
  final ChatTokensReader _tokens;

  /// What each transcript told of its chat's goal and loop (S531), kept
  /// where it says; in memory alone without one given.
  final ChatGoalReader _goals;

  /// What each transcript named of GitHub's (S1027), kept where it says; in
  /// memory alone without one given.
  final ChatAddressReader _addresses;

  /// Where each chat's map is kept (S119), across restarts too.
  final MapKeeper _keeper;

  /// Each chat's map as cut so far (S119), once read.
  final _maps = <int, KeptMap>{};

  /// Each chat's map reads under way, one at a time.
  final _mapping = <int, Future<void>>{};
  final _rows = <int, Map<String, ChatTranscript>>{};

  /// Each chat's rows being read ([_load]), by its chat.
  final _loads = <int, Future<Map<String, ChatTranscript>>>{};
  final _pending = <int, Future<void>>{};
  final _tails = <int, Set<ChatTail>>{};

  /// Each chat's team lines that wait for their call's output, read in its
  /// current transcript by a page or a tail.
  final _awaiting = <int, _TeamLinesAwaiting>{};

  /// Each chat's tails' lines to send again, as their output came.
  final _resends = <int, Set<_Resends>>{};

  /// Each chat's commands left running in the background, as its current
  /// transcript tells.
  final _background = <int, BackgroundReader>{};

  /// The readers of the transcripts a page reads that are no chat's
  /// current one, by path, the newest [_keptReaders]: what keeps each
  /// one's record of the commands its agent left running (S336), read once.
  final _otherReaders = <String, BackgroundReader>{};

  static const _keptReaders = 8;

  /// The readers of what the subagents of its chats ran, each by its own
  /// transcript, the newest [_keptReaders] asked (S976).
  final _subagentReaders = <String, BackgroundReader>{};
  static const _keptSubagentReaders = 32;

  /// The own record of each subagent looked for so far, by its id, the newest
  /// [_ranKeptOf]: found once, it stays there (S977).
  final _subagentsFound = <String, SubagentRecord>{};

  /// Whether each subagent's newest turn is over, as its own transcript told
  /// last, by its path, the newest [_ranKeptOf]: it's read on from there (S1016).
  final _turnsOver = <String, TurnOver>{};

  /// Whether `run`, a subagent's of chat `chatId`'s whose end its agent doesn't
  /// tell, is at work now, null while nothing says: the list's, set once it's
  /// made (S976; ChatList.isAtWork).
  bool? Function(int chatId, LeftRun run, {String? on})? isAtWork;

  /// How each run of a subagent's ended ([runEndOf]), by its id, its start, and
  /// what its agent's transcript told of it then, the newest [_endsKept]: with
  /// its own transcript as it was read for that, its path and its length, as one
  /// given another task since may have written on.
  final _runEnds =
      <
        (String?, DateTime, RunEnding?, int?),
        ({String? path, int? length, RunEnded ended})
      >{};
  static const _endsKept = 512;

  /// The records of the subagents of each transcript whose pages asked them
  /// ([SubagentRecords.startedBy]), the newest [_ranKeptOf].
  final _subagentRecords = <String, SubagentRecords>{};

  /// What ran in each transcript no reader holds, as its scan was kept, the
  /// newest [_ranKeptOf] asked; null for one kept with none (S976).
  final _ranKept = <String, RunLedger?>{};
  static const _ranKeptOf = 64;

  /// The names other Claude sessions' messages gave their sockets in each
  /// chat's transcripts, as any of its reads found them (S49): a name holds
  /// for the whole transcript, whatever read finds a reply to its socket.
  final _peerNames = <int, Map<String, String>>{};

  StreamSubscription<HcChange>? _changes;

  /// Follows hc. Call it before the gateway starts, so the first snapshot
  /// counts.
  void start() {
    _changes = gateway.changes.listen((change) {
      _onChange(change);
      // A view waiting for its chat's one tail looks again (S520).
      for (final chatId in switch (change) {
        HcResync(:final terminals) => [
          for (final terminal in terminals.values) ?chatIdOf(terminal),
          ..._tails.keys,
        ],
        HcAdded(:final terminal) => [?chatIdOf(terminal)],
        HcChanged(:final before, :final terminal) => [
          ?chatIdOf(before),
          ?chatIdOf(terminal),
        ],
        HcRemoved(:final terminal) => [?chatIdOf(terminal)],
      }) {
        _railMoves.add(chatId);
      }
    });
  }

  /// Reads no more of the chats, as the server stops (S828), before it waits
  /// for the calls under way: a map being cut ends at the page it's at, what
  /// it was kept as standing, and who waits for a chat's live tail is let go,
  /// one that catches up too ([ChatTail.stopReading]). [close] does the rest.
  void stopReading() {
    _closing = true;
    for (final tail in _tails.values.expand((tails) => tails).toList()) {
      tail.stopReading();
    }
    unawaited(_changes?.cancel());
    unawaited(_railMoves.close());
  }

  /// Stops following hc and ends the live tails: none is made from then on
  /// ([follow]).
  Future<void> close() async {
    _closed = true;
    stopReading();
    // Asked first: whatever the rest waits for, it's written.
    final kept = _keepReadings();
    await _changes?.cancel();
    await _railMoves.close();
    await _stale.close();
    await _fillsStale.close();
    await _historiesIn.close();
    await _kept.close();
    await _newestItems.close();
    await Future.wait(_pending.values);
    for (final tail in _tails.values.expand((tails) => tails).toList()) {
      await tail.close();
    }
    _tails.clear();
    await _keeper.close();
    await kept;
  }

  /// Keeps now what the chats' transcripts told of their links, work, tokens,
  /// goals and addresses that isn't kept yet (S828): what's read after it is
  /// kept as it's read.
  Future<void> _keepReadings() => Future.wait([
    _links.close(),
    _work.close(),
    _tokens.close(),
    _goals.close(),
    _addresses.close(),
  ]);

  /// The chat's transcripts, oldest first; the last is its newest.
  Future<List<ChatTranscript>> transcriptsOf(int chatId) async {
    await _pending[chatId];
    final rows = await _load(chatId);
    return rows.values.toList()..sort(_order);
  }

  /// The file each transcript of chat [chatId] is in now, by its session,
  /// looked for where its row's isn't there ([_standing]): what its threads
  /// square their lines with as they start (S778). One a row names after that,
  /// [threads] hears.
  Future<Map<String, String>> pathsOf(int chatId) async => {
    for (final row in await transcriptsOf(chatId)) row.sessionId: row.path,
  };

  /// The file each transcript of chat [chatId] is in, as its rows have them
  /// now: none until they're read.
  Iterable<String> pathsHeld(int chatId) =>
      _rows[chatId]?.values.map((row) => row.path) ?? const [];

  /// The chat's transcripts as its pages, its map and its fill show them
  /// (S648; [_inParts]): each part of each in its place, the last its
  /// newest.
  Future<List<ChatTranscript>> _shownOf(int chatId) async =>
      _inParts(await _drawnOf(chatId));

  /// [transcriptsOf], once chat [chatId]'s threads know their lines in them:
  /// what draws the chat, or a thread of its, leaves out or takes those (S840;
  /// ThreadIndex.catchingUp).
  Future<List<ChatTranscript>> _drawnOf(int chatId) async {
    await threads?.catchingUp(chatId);
    return transcriptsOf(chatId);
  }

  /// Forgets chat [chatId]'s transcript of [session] (S101; Undo of a
  /// Start fresh): its row goes, so the chat's history reads as if it
  /// never ran there. Its file stays its agent's.
  Future<void> forgetSession(int chatId, String session) async {
    await _pending[chatId];
    final rows = await _load(chatId);
    final row = rows.remove(session);
    if (row == null) return;
    await withSession((db) => ChatTranscript.db.deleteRow(db, row));
    // Its map is cut anew from the transcripts it has left (S119), and its
    // newest page read anew (S140).
    await _mapping[chatId];
    _maps.remove(chatId);
    _uncut.remove(chatId);
    _letGoNewest(chatId);
    await _keeper.forget(chatId);
  }

  /// Names [path] on chat [chatId] as the transcript of [session], [agent]'s,
  /// which the chat brings in now, [at] (S944): its history shows from here,
  /// before its agent runs here, to a device that has the chat open already
  /// too ([historiesIn]). That agent's first word, its hook's label, confirms
  /// it, or moves it ([_reconcile]), in whose turn this is taken. Nothing for
  /// a session the chat has.
  Future<void> comesIn(
    int chatId,
    String session, {
    required String path,
    required AgentKind agent,
    required DateTime at,
  }) async {
    var came = false;
    await _inTurn(chatId, () async {
      if ((await _load(chatId)).containsKey(session)) return;
      await _store(chatId, [
        (sessionId: session, path: path, source: 'resume', at: at),
      ], agent: agent);
      came = true;
    });
    if (!came) return;
    // What was read of the chat with nothing in it is read anew.
    await _mapping[chatId];
    _maps.remove(chatId);
    _uncut.remove(chatId);
    _letGoNewest(chatId, readAgain: true);
    if (!_historiesIn.isClosed) _historiesIn.add(chatId);
  }

  /// Each chat that shows the history of a session it brings in from now on,
  /// its agent yet to run here ([comesIn]).
  Stream<int> get historiesIn => _historiesIn.stream;
  final _historiesIn = TellsInOrder<int>();

  /// Records that chat [chatId]'s transcript of [session] goes on from
  /// [from], the end of its last whole line, at [at], after another of the
  /// chat's transcripts (S648): as the launch that takes the chat back to
  /// that session's agent finds it, before its agent writes (S650). Its
  /// pages show it in parts from then on, each in its place among the
  /// chat's transcripts by its time ([ChatTranscript.parts]): its first
  /// part at the time its row stood at, the one from [from] at [at].
  /// It shows from there once its session's label comes at or after [at]
  /// ([TranscriptWriter.shownParts]): a launch that failed before its agent
  /// ran leaves the chat as it was, and the next one's place replaces it.
  /// Nothing for a session the chat has none of, or a place no later than
  /// where its last part shown starts. Taken in the chat's turn among its
  /// labels' records ([_reconcile]).
  Future<void> goesOn(
    int chatId,
    String session, {
    required int from,
    required DateTime at,
  }) => _inTurn(chatId, () => _goOn(chatId, session, from: from, at: at));

  /// Names [agent] as the one that wrote each of chat [chatId]'s
  /// transcripts whose row names none, made before rows named theirs
  /// (S648), as the chat leaves that agent, its first, for another (S656):
  /// a row naming none reads as its chat's agent
  /// ([TranscriptWriter.writtenBy]), which is another from then on. Taken
  /// in the chat's turn, as [goesOn] is.
  Future<void> nameWriter(int chatId, AgentKind agent) =>
      _inTurn(chatId, () async {
        final rows = await _load(chatId);
        final named = [
          for (final row in rows.values)
            if (row.agent == null) row.copyWith(agent: agent),
        ];
        if (named.isEmpty) return;
        await withSession(
          (db) => ChatTranscript.db.update(
            db,
            named,
            columns: (t) => [t.agent],
          ),
        );
        for (final row in named) {
          rows[row.sessionId] = row;
        }
      });

  /// Runs [record] in chat [chatId]'s turn among its transcripts' records:
  /// its error is its caller's, and the next record goes on.
  Future<void> _inTurn(int chatId, Future<void> Function() record) {
    final next = (_pending[chatId] ?? Future<void>.value()).then(
      (_) => record(),
    );
    // The chat's next record waits for it, failed or not; its caller is
    // told its failure.
    final held = next.catchError((Object _) {});
    _pending[chatId] = held;
    unawaited(
      held.whenComplete(() {
        if (identical(_pending[chatId], held)) _pending.remove(chatId);
      }),
    );
    return next;
  }

  /// [goesOn]'s record, in chat [chatId]'s turn.
  Future<void> _goOn(
    int chatId,
    String session, {
    required int from,
    required DateTime at,
  }) async {
    final rows = await _load(chatId);
    final row = rows[session];
    if (row == null) return;
    final shown = row.shownParts;
    final parts = [
      ...shown,
      if (shown.isEmpty) TranscriptPart(from: 0, at: row.at),
    ];
    if (from <= parts.last.from) return;
    final updated = row.copyWith(
      parts: [
        ...parts,
        TranscriptPart(from: from, at: at),
      ],
    );
    await withSession(
      (db) => ChatTranscript.db.updateRow(
        db,
        updated,
        columns: (t) => [t.parts],
      ),
    );
    rows[session] = updated;
  }

  /// Forgets what this service keeps of [chatIds], whose rows went with
  /// their chats' (S101; Delete): its rows, what their records told of
  /// links, work and requests, kept or not (S103, S130, S357), its tails,
  /// ended, and the reading of each record it holds a row of
  /// ([FileTail.forget]).
  Future<void> forgetChats(Iterable<int> chatIds) async {
    for (final chatId in chatIds) {
      await _pending[chatId];
      final rows = _rows.remove(chatId)?.values ?? const <ChatTranscript>[];
      _awaiting.remove(chatId);
      _resends.remove(chatId);
      _background.remove(chatId);
      _peerNames.remove(chatId);
      await _mapping[chatId];
      _maps.remove(chatId);
      _uncut.remove(chatId);
      _letGoNewest(chatId);
      _starts.remove(chatId);
      await _keeper.forget(chatId);
      await _links.forget(chatId);
      await _work.forget(chatId);
      await _tokens.forget(chatId);
      await _goals.forget(chatId);
      await _addresses.forget(chatId);
      for (final tail in _tails.remove(chatId)?.toList() ?? <ChatTail>[]) {
        await tail.close();
      }
      // What was read of its transcripts goes too (S194).
      await FileTail.forget([for (final row in rows) row.path]);
    }
  }

  /// Chat [chatId]'s artifacts and links (S103; live.md, The chat's Pages),
  /// read from all its transcripts, what each told kept, across restarts
  /// too, and only what was added read again; and those of what was said
  /// that only its record holds, its threads' too (S805); none of the links its row
  /// says you removed, unless one went by after that. None for a chat this
  /// server doesn't have.
  Future<ChatLinks> links(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return ChatLinks(artifacts: [], links: []);
    final transcripts = await transcriptsOf(chatId);
    // The row as kept: your removals, from either app.
    final row = await withSession((db) => Chat.db.findById(db, chatId));
    return _links.read(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      removed: row?.removedLinks,
      agents: _agentsOf(chat, transcripts),
      recorded: await _saidLinesOf(chatId),
    );
  }

  /// The pull requests and issues chat [chatId]'s words name by their addresses
  /// (S1027; [ChatAddresses]): those you linked, and those its agent opened, read
  /// as its [links] are, with what was said that only its record holds. None for
  /// a chat this server doesn't have.
  Future<ChatAddresses> addresses(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return namesNothing;
    final transcripts = await transcriptsOf(chatId);
    return _addresses.read(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      agents: _agentsOf(chat, transcripts),
      recorded: await _saidLinesOf(chatId),
    );
  }

  /// The agent that wrote each of [chat]'s [transcripts], by its path
  /// (S648): those that name none read as its chat's agent's.
  static Map<String, AgentKind> _agentsOf(
    Chat chat,
    List<ChatTranscript> transcripts,
  ) => {
    for (final transcript in transcripts)
      transcript.path: transcript.writtenBy(chat.agentKind),
  };

  /// Chat [chatId]'s work (S130; review.md, Round 3): the files its
  /// agent's own tools wrote and the folders it worked in, its own among
  /// them where a call of its agent's names none (S507), read from all
  /// its transcripts, what each told kept, across restarts too, and
  /// only what was added read again. None for a chat this server
  /// doesn't have.
  Future<ChatWork> work(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return ChatWork.none();
    final transcripts = await transcriptsOf(chatId);
    return _work.read(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      folder: chat.cwd,
      agents: _agentsOf(chat, transcripts),
    );
  }

  /// When chat [chatId] began (S1001): with its first session's first line,
  /// one brought in too, begun before its chat was made, and one that waited
  /// its turn, begun after. Another agent, or a fresh start, begins none anew.
  /// Where that line can't be read, as before its agent writes it, or once its
  /// transcript went (§9.1): as the chat was made, or by the first its work
  /// tells of, where that's earlier. Null for a chat this server doesn't have.
  ///
  /// Each transcript's first lines are read once, no more of it, and one that
  /// isn't there is looked for again as it's asked next.
  Future<DateTime?> beganAt(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final rows = await transcriptsOf(chatId);
    final starts = _starts[chatId] ??= _SessionStarts();
    for (final row in rows) {
      if (starts.lines.containsKey(row.sessionId)) continue;
      final program = programOf(row.writtenBy(chat.agentKind));
      final first = await firstTimeIn(
        row.path,
        field: program?.timeField ?? 'timestamp',
        window: 16 * 1024,
        maxScan: 1024 * 1024,
      );
      if (first != null) starts.lines[row.sessionId] = first;
    }
    final first = rows.firstOrNull;
    if (first != null &&
        !starts.lines.containsKey(first.sessionId) &&
        !starts.byWork) {
      starts.byWork = true;
      final told = await work(chatId);
      for (final stay in [...told.touches, ...told.folders]) {
        // One whose line named no time reads as 1970's.
        if (stay.from.millisecondsSinceEpoch > 0) starts.stays.add(stay.from);
      }
    }
    return [
      ...starts.lines.values,
      if (first == null || !starts.lines.containsKey(first.sessionId)) ...[
        chat.createdAt.toUtc(),
        ...starts.stays,
      ],
    ].reduce((first, at) => at.isBefore(first) ? at : first);
  }

  /// What was read of when each chat's sessions began ([beganAt]).
  final _starts = <int, _SessionStarts>{};

  /// Chat [chatId]'s requests (S357; SPEC §20, `ruddr team report`): each
  /// one's tokens and when, the oldest first, read from all its
  /// transcripts, what each told kept, across restarts too, and only what
  /// was added read again. None for a chat this server doesn't have.
  Future<List<RequestTokens>> tokens(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return const [];
    final transcripts = await transcriptsOf(chatId);
    return _tokens.read(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      agents: _agentsOf(chat, transcripts),
    );
  }

  /// Chat [chatId]'s goal and loop as they stand (S531; goals.md), read
  /// from its newest transcript, what it told kept, across restarts too,
  /// and only what was added read again: as that transcript tells
  /// them, and its goal as its agent's own store holds it now, where it has
  /// one (S534). None for a chat this server doesn't have.
  Future<GoalStand> goals(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return noGoalStand;
    final transcripts = await transcriptsOf(chatId);
    return _goals.read(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      agents: _agentsOf(chat, transcripts),
      held: (program) => switch (homes[program.kind]) {
        final home? => program.goalHeldIn(
          home,
          transcripts.last.sessionId,
          logins: loginsOf?.call(program.kind),
        ),
        null => null,
      },
      words: (told, {yours}) => _goalWords(chatId, told, yours: yours),
    );
  }

  /// The words the strip shows of a goal or a loop of chat [chatId]'s that its
  /// agent tells as [told] (S790): without the paths of the images you sent
  /// with it. Where its agent set the goal over in words of its own after your
  /// `/goal` of [yours], as Grok's does, naming those images its own way, yours.
  String _goalWords(int chatId, String told, {String? yours}) {
    final images = this.images;
    if (images == null) return told;
    if (yours != null) {
      final typed = images.readBack(chatId, yours);
      if (typed.ids.isNotEmpty) return typed.text;
    }
    return images.readBack(chatId, told).text;
  }

  /// Chat [chatId]'s newest loop standing that its agent's resume drops,
  /// read as [goals] reads its goal and loop (S532, S541;
  /// ChatGoalReader.droppedOnResume): what a resume sets again with its
  /// words, as Claude drops its loop at its own pace on a resume, and Grok
  /// each of its loops. None for none, or a chat this server doesn't have.
  Future<ChatLoop?> loopDroppedOnResume(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final transcripts = await transcriptsOf(chatId);
    return _goals.droppedOnResume(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      agents: _agentsOf(chat, transcripts),
    );
  }

  /// Chat [chatId]'s goal that stood active as its agent's process ended,
  /// read as [goals] reads its goal (S541; ChatGoalReader.activeAtEnd):
  /// what a resume puts back going, as Grok pauses its active goal as its
  /// process ends. None for none, or a chat this server doesn't have.
  Future<ChatGoal?> goalActiveAtEnd(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final transcripts = await transcriptsOf(chatId);
    return _goals.activeAtEnd(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      agents: _agentsOf(chat, transcripts),
    );
  }

  /// Chat [chatId]'s goal that nothing works toward, read as [goals] reads its
  /// goal (S787; ChatGoalReader.stopped). Null for none, or a chat this server
  /// doesn't have.
  Future<StoppedGoal?> goalStopped(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final transcripts = await transcriptsOf(chatId);
    return _goals.stopped(
      chatId,
      chat.agentKind,
      [for (final transcript in transcripts) transcript.path],
      agents: _agentsOf(chat, transcripts),
    );
  }

  /// The model, effort and permission mode chat [chatId]'s newest
  /// transcript of its agent's names its agent last ran with (§8.5, S48;
  /// launchNamedIn): never another agent's it moved from (S648), whose
  /// choices aren't its. Nones for a chat with no transcript of its
  /// agent's, or one that names none. Given [after], where a transcript
  /// ended as its agent's launch resumed it (L274; [endOf]), that
  /// transcript names them only from there; a newer one, as a fresh
  /// session's, names them from its start. Given [since], when its agent's
  /// labels last named its model and effort, only a line written after names
  /// them (S989).
  Future<LaunchChoices> launchIn(
    int chatId, {
    ({String path, int offset})? after,
    DateTime? since,
  }) async {
    final chat = chatOf(chatId);
    final newest = chat == null
        ? null
        : newestOf(await transcriptsOf(chatId), chat.agentKind);
    if (chat == null || newest == null) {
      return (model: null, effort: null, permissionMode: null);
    }
    final path = newest.path;
    return launchNamedIn(
      chat.agentKind,
      path,
      from: after != null && after.path == path ? after.offset : 0,
      since: since,
    );
  }

  /// Reads what chat [chatId]'s pages draw past [from], each of its
  /// transcripts' path and offset, by its session, where a read before
  /// this one ended (S649; SaidFiles): a transcript [from] doesn't name is
  /// read whole. Returns its pages, newest first, as its map reads them
  /// ([_pagesOf]), each with what it draws, each item with the agent that
  /// wrote its transcript (S656), its threads' lines left out as its pages
  /// leave them, and the tries of a lost connection that its lines stand
  /// for, the typed notes it read, which draw nothing, one in
  /// its threads' lines too, and whether it settled: one whose call still
  /// runs doesn't, nor those after it ([_unsettled]). With them, where the
  /// next read goes on from: past the settled pages, as the map is cut,
  /// those that didn't read again then; and the chat's recorded lines
  /// ([_recordedLines]). Null for a chat this server doesn't have, and for
  /// one whose transcript [from] names is another file now, or shorter
  /// than [from] says: none is read, and a read of it whole starts anew.
  ///
  /// What was said that only the record holds ([isSaid]; S805) is on those
  /// pages in its place, as on the chat's own, of no transcript's agent: all
  /// but what a read before [told], by its id. One of those whose own line
  /// came since (S752) was told, and isn't again.
  Future<
    ({
      List<
        ({
          List<({ChatItem item, AgentKind? agent})> items,
          List<({String text, DateTime at})> notes,
          bool settled,
        })
      >
      pages,
      Map<String, ({String path, int offset})> ends,
      List<ChatItem> recorded,
    })?
  >
  readOn(
    int chatId, {
    required Map<String, ({String path, int offset})> from,
    Set<String> told = const {},
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final rows = await _drawnOf(chatId);
    final ends = await _endsOf(rows);
    for (final MapEntry(key: session, value: read) in from.entries) {
      final row = rows.where((row) => row.sessionId == session).firstOrNull;
      if (row == null ||
          row.path != read.path ||
          ends[session]! < read.offset) {
        return null;
      }
    }
    final recorded = await _recordedLinesOf(chatId);
    final notes = <int, List<({String text, DateTime at})>>{};
    final shownRows = _inParts(rows);
    final (:files, :shown, :pages, :minItems, words: _) = await _pagesOf(
      chat,
      chatId,
      _filesPast(chatId, rows: shownRows, ends: ends, from: from),
      rows: shownRows,
      noted: (page, note) => (notes[page] ??= []).add(note),
    );
    final read = {for (final file in files) file.key};
    final uncut = _unsettled(pages, minItems);
    final cut = pages.sublist(uncut);
    final next = {
      ...from,
      for (final row in rows)
        if (!read.contains(row.sessionId))
          row.sessionId: (path: row.path, offset: ends[row.sessionId]!),
      if (cut.isNotEmpty)
        for (final (file, offset) in _cutEnds(
          files,
          shown,
          cut,
          pages.sublist(0, uncut),
        ))
          file.key: (path: file.path, offset: offset),
    };
    // A page that went on into an older transcript holds both's items: each
    // is its own transcript's agent's, by where its line starts.
    final writers = {
      for (final row in rows) row.sessionId: row.writtenBy(chat.agentKind),
    };
    var said = _byTime([
      for (final line in recorded)
        if (isSaid(line) && !told.contains(line.id)) line,
    ]);
    final ofRecord = {for (final line in said) line.id};
    // Those said before [until], or all of them, taken from what's left.
    List<ChatItem> saidBefore(DateTime? until) {
      final (taken, left) = (<ChatItem>[], <ChatItem>[]);
      for (final line in said) {
        (until == null || line.at.isBefore(until) ? taken : left).add(line);
      }
      said = left;
      return taken;
    }

    return (
      pages: [
        for (final (index, page) in pages.indexed.toList().reversed)
          (
            items: [
              for (final item in _merged(
                withoutTries(page.items, recorded, limits: _limitsOf(chatId)),
                // Up to the page after it that holds any.
                saidBefore(
                  pages
                      .take(index)
                      .map((newer) => newer.items.firstOrNull?.at)
                      .nonNulls
                      .lastOrNull,
                ),
              ))
                if (!isTold(item, told))
                  (
                    item: item,
                    agent: ofRecord.contains(item.id)
                        ? null
                        : writers[page.places[item.id]?.session] ??
                              page.row.writtenBy(chat.agentKind),
                  ),
            ],
            notes: notes[index] ?? const <({String text, DateTime at})>[],
            settled: index >= uncut,
          ),
        // Said since the last line of any transcript.
        if (pages.isEmpty && said.isNotEmpty)
          (
            items: [for (final line in said) (item: line, agent: null)],
            notes: const <({String text, DateTime at})>[],
            settled: true,
          ),
      ].reversed.toList(),
      ends: next,
      recorded: recorded,
    );
  }

  /// All that chat [chatId] holds, whatever it's kept in, for a search of it
  /// (S758): its transcripts as its pages read them, oldest first, each to
  /// where its whole lines end now, a line being written not there yet; and
  /// the lines its record keeps, what was said there among them (S805).
  Future<({List<TranscriptFile> files, List<ChatItem> recorded})> allOf(
    int chatId,
  ) async {
    final rows = await _drawnOf(chatId);
    return (
      files: [
        for (final file in partFiles(chatId, rows))
          if (file.to ?? await FileTail.wholeToOf(file.path) case final to?
              when to > file.from)
            TranscriptFile(
              key: file.key,
              path: file.path,
              from: file.from,
              to: to,
              leftOut: file.leftOut,
              agent: file.agent,
            ),
      ],
      recorded: await _recordedLinesOf(chatId),
    );
  }

  /// Chat [chatId]'s newest transcript of its agent's ([newestOf]) and
  /// where it ends now, as a launch that resumes its session finds it
  /// before its agent writes a line (L274; [launchIn]'s `after`); null for
  /// a chat with none.
  Future<({String path, int offset})?> endOf(int chatId) async {
    final chat = chatOf(chatId);
    final newest = chat == null
        ? null
        : newestOf(await transcriptsOf(chatId), chat.agentKind);
    if (newest == null) return null;
    final path = (await _standing(chatId, newest, chat!.agentKind)).path;
    try {
      return (path: path, offset: await transcriptAt(path).length());
    } on FileSystemException {
      return null;
    }
  }

  /// Whether what Ruddr had for chat [chatId]'s agent is all that began its
  /// newest turn, open or cut short, as its newest transcript of its agent's
  /// tells it ([whoBegan]; S782): nobody asked anything of it there,
  /// so nothing of it is resumed.
  Future<bool> begunByRuddr(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return false;
    final newest = newestOf(await transcriptsOf(chatId), chat.agentKind);
    if (newest == null) return false;
    return await whoBegan(
          TranscriptFile(key: newest.sessionId, path: newest.path),
          adapterFor(chat.agentKind),
        ) ==
        BegunBy.ruddr;
  }

  /// The version of Claude Code or Codex chat [chatId]'s newest transcript
  /// of its agent's names its agent ran on last, and when (S147;
  /// versionNamedIn): never another agent's it moved from (S648). Null for
  /// a chat with no transcript of its agent's, or one that names none.
  Future<VersionNamed?> versionIn(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final newest = newestOf(await transcriptsOf(chatId), chat.agentKind);
    if (newest == null) return null;
    return versionNamedIn(chat.agentKind, newest.path);
  }

  /// The commands chat [chatId]'s agent in [terminal], live or lost, left
  /// running in the background that haven't reported back, oldest first,
  /// as its transcript tells now (S58): Claude's background tasks
  /// (BackgroundTasks), Codex's commands that outlived their exec call
  /// (CodexCommands); and, in the same read, the wakes it set for itself
  /// that haven't come, Claude's (S452). Its transcript is the one hc
  /// labels it with; for one hc lists no more, as one a restart lost, the
  /// one its record says it was on last, [on] (S707), as another agent the
  /// chat had may have written since; else the chat's newest (S452). Null
  /// for one hc names no transcript of yet, or that isn't the chat's.
  ///
  /// A subagent whose own transcript tells its end is out of it too, where its
  /// agent's may tell none (S977).
  Future<LeftRunning?> leftRunning(
    int chatId,
    String terminal, {
    String? on,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final String? path;
    if (gateway.terminals[terminal] case final named?) {
      if (chatIdOf(named) != chatId) return null;
      path = named.labels['ruddr.transcript'];
    } else {
      path = on ?? (await transcriptsOf(chatId)).lastOrNull?.path;
    }
    if (path == null) return null;
    final agent = await _agentAt(chat, path);
    final reader = _readerAt(chat, path, agent);
    return reader == null
        ? null
        : _endedAsTheyTell(await reader.left(), reader, agent);
  }

  /// The commands and the subagents' runs that the turn open at the end of
  /// chat [chatId]'s transcript still ran there, oldest first (S699): what a
  /// pause that cut that turn ended with it, as its newest page draws them.
  /// For an agent whose transcript doesn't tell a call's end, its newest
  /// call with nothing of its agent's after it
  /// (AgentProgram.transcriptTellsCallEnds): the pause's own line stands
  /// after it by then.
  ///
  /// None is what you [denied] it there (S744), by its words, nor what that
  /// turn waited on you to allow, [waited], which hadn't run: the call its
  /// words or its tool name, else the oldest command with no subagent at
  /// work, of those there by the time it asked; nor a command after that one,
  /// which its agent begins once it's done. A transcript that tells no call's
  /// end holds a call once it ran, so there it names none as one waits.
  Future<List<LeftRun>> callsAtEnd(
    int chatId, {
    WaitedFor? waited,
    List<WaitedFor> denied = const [],
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return const [];
    final items = (await page(chatId)).items;
    final Iterable<ChatItem> ran;
    if (programOf(chat.agentKind)?.transcriptTellsCallEnds ?? true) {
      final cut = await _callsCutAtEnd(chat);
      ran = _withoutWaited(
        [
          for (final item in items)
            if (RunningCalls.runs(item) || cut.contains(item.toolCallId)) item,
        ],
        waited,
        denied,
      );
    } else if (waited != null && !waited.denied) {
      ran = const [];
    } else {
      final recorded = {
        for (final line in await _recordedLinesOf(chatId)) line.id,
      };
      final newest = items
          .where((item) => !recorded.contains(item.id))
          .lastOrNull;
      ran = [
        if (newest != null &&
            newest.kind == ChatItemKind.toolCall &&
            !denied.any((it) => _isWaited(newest, it)))
          newest,
      ];
    }
    return [
      for (final call in ran)
        if (call.noStep != true &&
            (call.toolKind == ToolKind.run || call.toolKind == ToolKind.agent))
          LeftRun(
            kind: call.toolKind == ToolKind.agent
                ? BackgroundRunKind.subagent
                : BackgroundRunKind.command,
            words: call.toolSummary,
            code: call.toolSummaryCode,
            since: call.at,
          ),
    ];
  }

  /// The calls of the turn open at the end of [chat]'s newest transcript
  /// whose result says they were cut short ([ItemEntry.callCut]; S732), by
  /// their ids as its pages draw them. None for an agent whose transcript
  /// ends a call only as it ran (AgentProgram.transcriptEndsEveryCall).
  Future<Set<String>> _callsCutAtEnd(Chat chat) async {
    final program = programOf(chat.agentKind);
    if (program == null || program.transcriptEndsEveryCall) return const {};
    return {
      await for (final (:entry, line: _) in _openTurnBack(chat, program))
        if (entry case ItemEntry(
          callCut: true,
          item: ChatItem(toolCallId: final call?),
        ))
          call,
    };
  }

  /// The message the turn open at the end of chat [chatId]'s transcript
  /// began with, as its agent's screen draws it (S732;
  /// AgentProgram.askedOnScreen); null for none, and for an agent whose
  /// screen tells it from its own words.
  Future<String?> askedInTurn(int chatId) async {
    final chat = chatOf(chatId);
    final program = chat == null ? null : programOf(chat.agentKind);
    final asked = program?.askedOnScreen;
    if (asked == null) return null;
    await for (final (:line, entry: _) in _openTurnBack(chat!, program!)) {
      if (asked(line) case final asked?) return asked;
    }
    return null;
  }

  /// The lines of the turn open at the end of [chat]'s newest transcript,
  /// [program]'s, newest first, down to the one that began it, each with
  /// what it reads as; none past the end of a turn.
  Stream<({String line, TranscriptEntry entry})> _openTurnBack(
    Chat chat,
    AgentProgram program,
  ) async* {
    final newest = (await transcriptsOf(chat.id!)).lastOrNull;
    if (newest == null) return;
    final adapter = program.adapter();
    final raf = await File(newest.path).open();
    try {
      await for (final (offset: _, :text) in linesBefore(
        raf,
        await raf.length(),
      )) {
        if (text == null) continue;
        final entry = inTranscript(adapter.parse(text), newest.sessionId);
        if (endsTurn(entry)) return;
        yield (line: text, entry: entry);
        if (turnStartOf(entry) != null) return;
      }
    } finally {
      await raf.close();
    }
  }

  /// [running], oldest first, but each you [denied], the call [waited] on
  /// you, and those behind it ([callsAtEnd]).
  static List<ChatItem> _withoutWaited(
    List<ChatItem> running,
    WaitedFor? waited,
    List<WaitedFor> denied,
  ) {
    final ran = [...running];
    for (final it in denied) {
      final call = ran.where((call) => _isWaited(call, it)).firstOrNull;
      if (call != null) ran.remove(call);
    }
    if (waited == null || waited.denied) return ran;
    final asked = [
      for (final call in ran)
        if (_byThen(call, waited)) call,
    ];
    ChatItem? first(bool Function(ChatItem call) such) =>
        asked.where(such).firstOrNull;
    bool runs(ChatItem call) => call.toolKind == ToolKind.run;
    final call =
        first((call) => _isWaited(call, waited)) ??
        first((call) => call.toolName == waited.tool) ??
        (asked.any((call) => call.toolKind == ToolKind.agent)
            ? null
            : first(runs));
    if (call == null) return ran;
    final behind = asked.skip(asked.indexOf(call) + 1).where(runs);
    return [
      for (final it in ran)
        if (!identical(it, call) && !behind.contains(it)) it,
    ];
  }

  /// Whether [call] is the one [waited] names, by its command or by the
  /// description its line shows in its place, there by the time it asked.
  static bool _isWaited(ChatItem call, WaitedFor waited) {
    final said = summaryLine(call.toolSummary ?? '', whatLength);
    return said.isNotEmpty &&
        (said == waited.summary || said == waited.description) &&
        _byThen(call, waited);
  }

  static bool _byThen(ChatItem call, WaitedFor waited) => switch (waited.at) {
    final at? => !call.at.isAfter(at),
    null => true,
  };

  /// The skills chat [chatId]'s live agent's session holds, and the lines
  /// that told it they changed since, as its current transcript tells
  /// (S289; BackgroundReader.skillsHeld). None with no live agent, or one
  /// with no transcript yet.
  Future<SkillsHeld> skillsHeld(int chatId) async =>
      await _backgroundOf(chatId)?.skillsHeld() ??
      (
        held: const <String, ({String hash, int at})>{},
        told: const <String, int>{},
      );

  /// The name chat [chatId]'s agent loads the skill of Ruddr's in [folder]
  /// by, its program's (S289; AgentProgram.skillNameOf); null for a chat
  /// it doesn't know, an agent that loads no skill by name, and a plugin
  /// whose files name none. A file it can't read throws.
  Future<String?> skillNameOf(int chatId, String folder) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    return await programOf(chat.agentKind)?.skillNameOf(folder);
  }

  /// The reader of chat [chatId]'s current transcript's background
  /// commands and skills held; a new one for a new transcript, as a
  /// `/clear` or a resume starts, so the last one's go with it.
  BackgroundReader? _backgroundOf(int chatId) {
    final chat = chatOf(chatId);
    final path = _terminalOf(
      chatId,
      gateway.terminals,
    )?.labels['ruddr.transcript'];
    if (chat == null || path == null) {
      _background.remove(chatId);
      return null;
    }
    // Its live agent's, which writes it.
    return _readerAt(chat, path, chat.agentKind);
  }

  /// The reader of [chat]'s transcript at [path], its current one's when
  /// that's the one: a new one otherwise, which takes its place, reading it
  /// as [agent]'s, the agent that wrote it (S648).
  BackgroundReader? _readerAt(Chat chat, String path, AgentKind agent) {
    if (_background[chat.id] case final reader? when reader.path == path) {
      return reader;
    }
    final reader = _backgroundReaderOf(chat, path, agent);
    if (reader == null) return null;
    return _background[chat.id!] = reader;
  }

  /// A new reader of [chat]'s transcript at [path], as [agent]'s, the agent
  /// that wrote it (S648), its scan kept in [scans] as it moves, and taken
  /// from there at its first read (S354).
  BackgroundReader? _backgroundReaderOf(
    Chat chat,
    String path,
    AgentKind agent,
  ) {
    final reader = BackgroundReader.of(agent, path);
    if (scans case final scans?) reader?.keepIn(scans, chat.id!);
    return reader;
  }

  /// The record of the commands [chat]'s agent left running in its
  /// transcript at [path], read to that transcript's end (S336;
  /// [CommandLedger]): its current transcript's background reader's, the
  /// one its tail feeds on, else one read for it once and kept a while.
  /// Null for an agent whose transcripts keep none, and for a transcript
  /// that can't be read.
  Future<CommandLedger?> _ledgerAt(Chat chat, String path) async {
    final current = _backgroundOf(chat.id!);
    final BackgroundReader? reader;
    if (current != null && current.path == path) {
      reader = current;
    } else {
      reader =
          _otherReaders.remove(path) ??
          _backgroundReaderOf(chat, path, await _agentAt(chat, path));
      if (reader == null) return null;
      _otherReaders[path] = reader;
      if (_otherReaders.length > _keptReaders) {
        _otherReaders.remove(_otherReaders.keys.first);
      }
    }
    try {
      return await reader.ledger();
    } on FileSystemException catch (error) {
      _log('could not read the commands left running in $path: $error');
      return null;
    }
  }

  /// The jobs that [chat]'s agent left in turns of yours in its transcript at
  /// [path], as they stand at [start] there ([jobsLeftAt]; S941): those running, and
  /// [ended], whose ends began the turn under way there (S966). None where [ended]
  /// is empty, its background reader says that none runs and it waits for no wake
  /// ([wakesSince]); and none for a transcript that isn't its current one, or can't
  /// be read.
  Future<JobsLeft> _jobsLeft(
    Chat chat,
    String path,
    int start, {
    required List<String> ended,
  }) async {
    final reader = _backgroundOf(chat.id!);
    if (reader == null || reader.path != path) return noJobsLeft;
    try {
      final commands = (await reader.left()).commands;
      final since = [
        for (final command in commands) command.since,
        ?wakesSince?.call(chat.id!),
      ];
      if (since.isEmpty && ended.isEmpty) return noJobsLeft;
      return await jobsLeftAt(
        path,
        start,
        agentAdapter(chat.agentKind),
        since: since.isEmpty
            ? null
            : since.reduce((a, b) => a.isBefore(b) ? a : b),
        ended: ended,
      );
    } on FileSystemException catch (error) {
      _log('could not read whose the commands left running in $path: $error');
      return noJobsLeft;
    }
  }

  /// The record of the commands [chat]'s agent left running in a
  /// transcript, by its path (S336; [_ledgerAt]): what a page marks its
  /// records and polls by, and tells its calls that stand by, asked as a
  /// read reaches that transcript (S347).
  LedgerOf _ledgerOf(Chat chat) =>
      (path) => _ledgerAt(chat, path);

  /// The page of [chatId]'s history ending at the cursor [before], or its
  /// newest page (§9.2).
  ///
  /// A kept chat's current turn is kept once built (S140, S151;
  /// [keepsNewest]): its newest page, with its cursor, and the pages older
  /// than it until each page's lead is told, each with its lead and cursor
  /// ([turnPages] at most). Its newest page grows with the lines its rail's
  /// tail reads ([follow]'s `feedsNewest`), never read again from its
  /// transcript but when the tail hasn't told a line it has yet, as the
  /// page is asked, or it grew so that one read now begins elsewhere
  /// ([PageStart]; S824); with no live tail, its pages are read again once
  /// its transcript's end moved. Its recorded lines are taken anew each
  /// time. Any other page is read as it always was.
  ///
  /// Each place of a run on it carries its run and its place there (S238;
  /// [_stampedMerge]).
  ///
  /// Throws [FormatException] for a cursor this server did not make.
  ///
  /// With [pieces], a page above the cursor [before] is as long as what
  /// the thread draws fills the devices' view, a piece more, where the
  /// chat's map is cut (S598; [_piecesPage]); else, and without it, one
  /// of the transcripts' items read as far as a page reads.
  Future<ChatPage> page(
    int chatId, {
    String? before,
    bool pieces = false,
  }) async => _outPage(
    chatId,
    await _page(chatId, before: before, pieces: pieces),
  );

  Future<ChatPage> _page(
    int chatId, {
    String? before,
    bool pieces = false,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return ChatPage(items: [], before: null);
    _letGoInactive();
    if (before == null) {
      if (await _keptNewest(chat, chatId) case final kept?) {
        return _served(chat, chatId, kept);
      }
      return (await _read(chat, chatId)).page;
    }
    // The chat's own lines, asked for once a page (S808).
    final lines = await _recordedLinesOf(chatId);
    if (await _keptOlder(chatId, before, lines) case final kept?) return kept;
    if (pieces) {
      final page = await _piecesPage(chat, chatId, before, lines);
      if (page != null) return page;
    }
    return (await _read(
      chat,
      chatId,
      before: before,
      recordedLines: lines,
    )).page;
  }

  /// [items], a page's transcript's, each place of a run with its run's
  /// stamp from where [run] is open (S238; [RunStamper]), and [recorded],
  /// the chat's lines of the page's time, among them by time ([_merged]):
  /// Ruddr's own lines, which carry none, but one under an item's id, which
  /// takes that item's stamp as it takes its place.
  static List<ChatItem> _stampedMerge(
    List<ChatItem> items,
    List<ChatItem> recorded,
    OpenRun? run,
  ) => _mergedStamped(RunStamper(run).stampAll(items), recorded);

  /// [_stampedMerge] of items [stamped] already.
  static List<ChatItem> _mergedStamped(
    List<ChatItem> stamped,
    List<ChatItem> recorded,
  ) {
    if (recorded.isEmpty) return stamped;
    final placed = {
      for (final item in stamped)
        if (item.runAt != null) item.id: item,
    };
    return _merged(stamped, [
      for (final line in recorded)
        if (placed[line.id] case final item?)
          line.copyWith(runId: item.runId, runAt: item.runAt)
        else
          line,
    ]);
  }

  /// Chat [chatId]'s turn's foot, as its model holds it (S154): its kept
  /// turn's newest page ([page]'s, its recorded lines among its items by
  /// their time) with its lead and the cursor of the page above it, when
  /// it has one; else its newest page, read now. One whose transcript has
  /// lines its tail hasn't told yet is the kept one still: its tail tells
  /// them next. With the number of the kept turn it is ([turnKept]), null
  /// for a page read now. Every item is whole. A kept turn's fill comes
  /// above it for the view a fill fills now, as far as what it holds
  /// fills that view ([_cutFor]; S521).
  ///
  /// With how many of its rail's tail's [newestItems] it holds: those
  /// told after are what it doesn't. A page read now holds them all. Each
  /// place of a run in it carries its run and its place there (S238).
  Future<({ChatTurn turn, int? serial, int told})> turn(
    int chatId,
  ) async {
    final read = await _turn(chatId);
    return (
      turn: read.turn.copyWith(
        items: await _marked(chatId, _out(read.turn.items)),
      ),
      serial: read.serial,
      told: read.told,
    );
  }

  Future<({ChatTurn turn, int? serial, int told})> _turn(
    int chatId,
  ) async {
    final chat = chatOf(chatId);
    if (chat == null) {
      return (
        turn: ChatTurn(items: [], before: null),
        serial: null,
        told: 0,
      );
    }
    _letGoInactive();
    final kept = await _keptNewest(chat, chatId, lagging: true);
    if (kept == null) {
      final told = _told[chatId] ?? 0;
      final read = await _read(chat, chatId);
      final page = read.page;
      return (
        turn: ChatTurn(
          items: page.items,
          lead: page.lead,
          before: page.before,
          fillKey: _fillKeyOf(page, fillView?.call()),
        ),
        serial: null,
        told: told,
      );
    }
    final (:page, :told) = await _servedTold(chat, chatId, kept);
    final above = _cutFor(chat, kept, page, fillView?.call());
    return (
      turn: above == null || above.held.isEmpty
          ? ChatTurn(
              items: page.items,
              lead: page.lead,
              before: page.before,
              // A chat that keeps its fill names none to read: it comes with
              // its turn kept whole (S519).
              fillKey: above == null && !kept.fills
                  ? _fillKeyOf(page, fillView?.call())
                  : null,
            )
          : ChatTurn(
              items: [for (final held in above.held) held.item, ...page.items],
              lead: above.lead,
              before: above.before,
            ),
      serial: kept.serial,
      told: told,
    );
  }

  /// [kept]'s fill above [page], its newest page as served, for [view],
  /// the view a fill fills now (S521): as kept for the view it was read
  /// for; cut to the pieces that pass [view] and one more, as [fillAbove]
  /// cuts what it holds, nothing read, for another it fills, one that
  /// needs no more ([_fillsView]); as kept for one it doesn't fill, while
  /// it's read again behind it ([refill]).
  static Filled? _cutFor(
    Chat chat,
    _NewestPage kept,
    ChatPage page,
    FillView? view,
  ) {
    final above = kept.above;
    if (above == null ||
        view == null ||
        view.digest == kept.view?.digest ||
        !_fillsView(kept, view)) {
      return above;
    }
    return fillAbove(
      above: above.held,
      lead: above.lead,
      before: above.before,
      turn: page.items,
      turnBefore: page.before,
      view: view,
      createdAt: chat.createdAt,
    );
  }

  /// The key of the fill a turn whose newest page is [page], kept with
  /// none, leaves for the thread to read as it opens (A170; [fillKeyOf]):
  /// its boundary, the page's `before`, and [view]; null for a turn that
  /// starts the chat, or before a device told its view.
  String? _fillKeyOf(ChatPage page, FillView? view) => switch ((
    page.before,
    view,
  )) {
    (final before?, final view?) => fillKeyOf(before, view),
    _ => null,
  };

  /// The history above chat [chatId]'s turn that fills the devices' view
  /// (A170; `chat.fill`), for the fill [key] names: a chat whose model
  /// leaves it out, as a member's, reads it as it opens, never kept. With
  /// the key it filled for, as the server issues it now: the turn's
  /// boundary and the view, both as this read took them. A key that isn't
  /// that one, one a turn that moved on or a view that moved left behind,
  /// is answered at once with none, nothing read. Its items as a fill
  /// holds them, with where the turns stand as they begin and the cursor
  /// a scroll up reads on from; none for a turn that holds its fill or
  /// starts the chat, or before a device told its view. Each line of a
  /// run in it, and each rest, carries its run and its place there (S238).
  Future<({ChatPage page, String? key})> fillOf(int chatId, String key) async {
    final filled = await _fillOf(chatId, key);
    return (page: await _outPage(chatId, filled.page), key: filled.key);
  }

  Future<({ChatPage page, String? key})> _fillOf(int chatId, String key) async {
    final chat = chatOf(chatId);
    final view = fillView?.call();
    if (chat == null || view == null) {
      return (page: ChatPage(items: []), key: null);
    }
    _letGoInactive();
    var kept = await _keptNewest(chat, chatId, lagging: true);
    // Its fill reads on from where its turn's lead stands: from its turn
    // kept whole (S519).
    if (kept != null && kept.pending) {
      await kept.built;
      kept = await _keptNewest(chat, chatId, lagging: true);
    }
    final page = kept == null
        ? (await _read(chat, chatId)).page
        : (await _servedTold(chat, chatId, kept)).page;
    // The key a model of this turn now carries: none for one whose fill
    // rides in it.
    final current = kept != null && (kept.above != null || kept.fills)
        ? null
        : _fillKeyOf(page, view);
    if (current == null || current != key) {
      return (page: ChatPage(items: []), key: current);
    }
    final above = await _fillFor(
      chat,
      chatId,
      turn: page.items,
      lead: page.lead,
      before: page.before,
      view: view,
    );
    if (above == null || above.held.isEmpty) {
      return (
        page: ChatPage(items: [], lead: page.lead, before: page.before),
        key: current,
      );
    }
    return (
      page: ChatPage(
        items: [for (final held in above.held) held.item],
        lead: above.lead,
        before: above.before,
      ),
      key: current,
    );
  }

  /// What fills [view] above [turn], chat [chatId]'s turn, whose items
  /// begin where [lead] says the turns stand, [before] the cursor of the
  /// page above it (A170; [fillAbove]): read from the turn up, as far as
  /// the view and a piece more need, or to the chat's start; null for a
  /// turn that starts the chat. Where the chat's map is cut, it reads by
  /// the map's pieces (S598; [_piecesBefore]), each whole, a run as its
  /// last four lines and a rest; else a page at a time, and a run at its
  /// top whose start the map holds is held whole, a rest for its places
  /// above (S598; [_wholeTop]). With
  /// [previous], the fill the turn before it kept, and [previousTurn], that
  /// turn's items: the turn that ended joins it, by its items' ids, and
  /// what it held reads no page again.
  Future<Filled?> _fillFor(
    Chat chat,
    int chatId, {
    required List<ChatItem> turn,
    required ChatPageLead? lead,
    required String? before,
    required FillView view,
    Filled? previous,
    List<ChatItem>? previousTurn,
    List<ChatTranscript>? rows,
  }) async {
    if (before == null) return null;
    final turnBefore = before;
    var above = <Held>[];
    String? next = before;
    var leads = lead;
    if (previous != null && previousTurn != null && turn.isNotEmpty) {
      final joined = [
        ...previous.held,
        for (final item in previousTurn) (item: item, from: turnBefore),
      ];
      final at = joined.indexWhere((held) => held.item.id == turn.first.id);
      if (at >= 0) {
        above = joined.sublist(0, at);
        leads = previous.lead;
        next = previous.before;
      }
    }
    var reads = 0;
    // One read for the pieces it takes, one after the other (S727).
    final pass = PagesPass.ofOnePage();
    // Every read of the transcripts counts, a page's or a piece's.
    Future<_ReadPage> readAt(String cursor) {
      reads++;
      return _read(chat, chatId, before: cursor, rows: rows);
    }

    // The chat's kept map with its pieces, looked for once, as the first
    // read above the turn needs it.
    KeptMap? map;
    var mapped = false;
    // The chat's own lines, asked for once with it.
    var lines = const <ChatItem>[];
    Future<KeptMap?> mapOf() async {
      if (mapped) return map;
      mapped = true;
      rows ??= await _shownOf(chatId);
      lines = await _recordedLinesOf(chatId);
      final kept = await _keptMapFor(chat, chatId, rows!, lines);
      return map = kept?.pieces == null ? null : kept;
    }

    // Whether what it holds at its top was read by the map's pieces, each
    // whole from its start.
    var whole = false;
    while (true) {
      final filled = fillAbove(
        above: above,
        lead: leads,
        before: next,
        turn: turn,
        turnBefore: turnBefore,
        view: view,
        createdAt: chat.createdAt,
        wholeTop: whole,
      );
      if (filled.filled || next == null) {
        final topped = whole || !filled.filled
            ? filled
            : await _wholeTop(
                chat,
                chatId,
                filled,
                await mapOf(),
                rows!,
                lines,
              );
        // A run that goes on above a compaction is read on to its start.
        if (topped != null || next == null) {
          if (reads > 0) fillReads[chatId] = (fillReads[chatId] ?? 0) + reads;
          return topped ?? filled;
        }
      }
      final cursor = next;
      final pieced = await mapOf();
      final read = pieced == null
          ? null
          : await _piecesBefore(
              chat,
              chatId,
              pieced,
              rows: rows!,
              lines: lines,
              cursor: cursor,
              count: piecesPerPage,
              pass: pass,
              leadAt: leads,
              heldBelow: _runHeld(
                [
                  for (final held in above) held.item,
                  ...turn,
                ],
                leads,
                createdAt: chat.createdAt,
              ),
            );
      if (read != null) {
        reads += read.reads;
        above = [...read.held, ...above];
        leads = read.lead;
        next = read.before;
        whole = true;
        continue;
      }
      // Its map was read whole again, a transcript above gone (S922).
      if (pieced != null && !identical(pieced, _maps[chatId])) {
        mapped = false;
        continue;
      }
      final page = await readAt(cursor);
      above = [
        for (final item in page.page.items) (item: item, from: cursor),
        ...above,
      ];
      leads = page.page.lead;
      next = page.page.before;
      whole = false;
    }
  }

  /// How many places of the run open where [items] begin, as [lead] says
  /// it is, [items] hold as its lines, as the thread draws them, up to its
  /// last four: those before the first item that draws anything else.
  /// Null with no run open there.
  static int? _runHeld(
    List<ChatItem> items,
    ChatPageLead? lead, {
    DateTime? createdAt,
  }) {
    if (lead?.runId == null) return null;
    final fold = ThreadFold.at(lead, createdAt: createdAt);
    var held = 0;
    for (final item in items) {
      // A compaction bounds its places.
      final step = pieceStepOf(fold.take(item), item, afterAlone: false);
      if (step == FoldStep.none || step == FoldStep.joinsBubble) continue;
      if (step == FoldStep.run && held > 0) break;
      if (step != FoldStep.run && step != FoldStep.joinsRun) break;
      held += placesOf(item);
      if (held >= runOpenLines) break;
    }
    return held;
  }

  /// Chat [chatId]'s kept map (S119) whose stretches keep their leads
  /// (A171), as its pages' leads and its fill's skips read it: the one in
  /// memory, or the one kept, once it holds for its transcripts [rows] as
  /// they are, which memory keeps then; null for none, or one kept before
  /// leads, which the map's next read has cut anew in the background
  /// ([_recutLater]). Read alone: the map's own
  /// reads cut it. Either holds only while the threads' spans it leaves out
  /// and the runs of tries that reach into it, among the chat's recorded
  /// [lines], are those it was cut with (S94, S244), as the map's own read
  /// asks: else its leads would place what a page reads otherwise.
  Future<KeptMap?> _keptMapFor(
    Chat chat,
    int chatId,
    List<ChatTranscript> rows,
    List<ChatItem> lines,
  ) async {
    bool current(KeptMap kept) =>
        kept.stretches.isNotEmpty &&
        kept.hasLeads &&
        kept.leftOut == _leftOutUpTo(chatId, kept.cutTo) &&
        _holdsRuns(kept, lines) &&
        kept.holdsLines(lines);
    if (_maps[chatId] case final kept?) return current(kept) ? kept : null;
    if (_leadless.contains(chatId)) return null;
    final kept = await _keeper.load(chatId, createdAt: chat.createdAt);
    if (kept == null || !current(kept)) {
      _leadless.add(chatId);
      return null;
    }
    final bySession = {for (final row in rows) row.sessionId: row};
    final whole = await _linesOfEach(rows);
    if (!_stillHolds(kept, bySession, whole)) {
      _leadless.add(chatId);
      return null;
    }
    // What its next read for a line goes by, a transcript written anew from
    // here on told by it.
    kept.lines = whole;
    return _maps[chatId] ??= kept;
  }

  /// The chats whose kept map, read from where it's kept, gives no leads
  /// (A171), read once: their pages read their leads as before until the
  /// map's next read keeps one in memory, or its cut anew takes its place.
  final _leadless = <int>{};

  /// Where [at] falls among [map]'s stretches, in [files], the chat's
  /// transcripts a page reads, oldest first: the newest stretch whose top
  /// is at it or before it, -1 for one before the first's top; null for a
  /// stretch whose transcript it can't place there. A stretch in a
  /// transcript [files] doesn't hold, or a part of one they don't (S648),
  /// is newer than them all.
  static int? _stretchBelow(
    KeptMap map,
    List<TranscriptFile> files,
    PagePosition at,
  ) {
    for (var index = map.stretches.length - 1; index >= 0; index--) {
      final stretch = map.stretches[index];
      final file = _fileAbove(files, stretch.session, stretch.offset);
      if (file < 0) continue;
      if (file < at.index ||
          (file == at.index &&
              (at.offset == null || stretch.offset <= at.offset!))) {
        return index;
      }
    }
    return -1;
  }

  /// Where a page of chat [chatId]'s transcripts [files] read back from
  /// [top] begins (S824), from the top of a stretch of its kept map: where the
  /// stretch before it ends, or, for the first, null, the chat's start. A
  /// stretch keeps the start it was cut with, so that two of them, read by
  /// their cursors, leave nothing between them and hold nothing twice, though
  /// a page read from there now would begin elsewhere: one cut as the newest
  /// page began at its own places ([PageStart]), or one shorter than a page,
  /// left between that one and the map's last cut. Null for any other top.
  Future<({PagePosition? at})?> _stretchStart(
    Chat chat,
    int chatId,
    List<TranscriptFile> files,
    PagePosition top, {
    required List<ChatTranscript> rows,
    required List<ChatItem> lines,
  }) async {
    final map = await _keptMapFor(chat, chatId, rows, lines);
    if (map == null) return null;
    final at = _stretchBelow(map, files, top);
    if (at == null || at < 0) return null;
    final stretch = map.stretches[at];
    if (stretch.session != files[top.index].key ||
        stretch.offset != top.offset) {
      return null;
    }
    final before = at == 0 ? null : map.stretches[at - 1];
    final index = before == null
        ? 0
        : _fileAbove(files, before.session, before.offset);
    if (index < 0) return null;
    if (!await _holdsAcross(chatId, map, [
      for (final file in files.sublist(index, top.index + 1)) file.key,
    ])) {
      return _stretchStart(
        chat,
        chatId,
        files,
        top,
        rows: rows,
        lines: lines,
      );
    }
    if (before == null) return (at: null);
    // One that ends its transcript: this one began with the next.
    final ends =
        index < top.index &&
        before.offset >=
            (files[index].to ?? await _lineEndOf(files[index].path));
    return (at: PagePosition(index, ends ? null : before.offset));
  }

  /// A page's lead, and the turn its cursor carries, read from chat
  /// [chatId]'s kept map where it holds (A171; [_leadOfMap]): nothing
  /// before the page is read back for it, so a fill that skips a run's
  /// middle never reads that middle for a page's lead either. Where the map
  /// can't tell it, as for a notice on the page that names a call made before
  /// what it reads, it is read back from the items before the page, as before
  /// ([readBack], [_leadBefore]); and where those leave its run untold, as
  /// a run that began further back than a lead reads, the run is the
  /// map's still.
  ///
  /// The chat's [newest] page, the one it opens on, is read back first while
  /// its map isn't in memory yet, as after the server starts: a map of some
  /// megabytes takes seconds to load, and the items just before that page most
  /// often tell its lead whole (S840). It waits for the map only where they
  /// don't.
  Future<({ChatPageLead? lead, _Told? turn})> _leadOf(
    Chat chat,
    int chatId, {
    bool newest = false,
    required List<ChatTranscript> rows,
    required List<TranscriptFile> files,
    required PagePosition start,
    required List<ChatItem> page,
    required List<ChatItem> lines,
    required List<ChatItem> chatLines,
    required Future<({ChatPageLead? lead, _Told? turn})> Function() readBack,
  }) async {
    final first = newest && !_maps.containsKey(chatId)
        ? await readBack()
        : null;
    if (first case (
      lead: final lead?,
      turn: _?,
    ) when runOfLead(lead) != null) {
      return first;
    }
    final mapped = await _leadOfMap(
      chat,
      chatId,
      rows,
      files,
      start,
      page,
      lines: lines,
      chatLines: chatLines,
    );
    if (mapped case (lead: final ChatPageLead lead, :final turn, run: _)) {
      return (lead: lead, turn: turn);
    }
    final read = first ?? await readBack();
    final lead = read.lead;
    if (mapped == null || lead == null || runOfLead(lead) != null) return read;
    return (lead: withRun(lead, mapped.run), turn: read.turn);
  }

  /// Where the turns and the run stand as [page], chat [chatId]'s page that
  /// starts at [start] in [files], begins, read from its kept map (A171):
  /// from the top of the newest stretch cut below it, carried through the
  /// transcripts' items between there and the page, read alone, and the
  /// recorded [lines] among them, those before the page. The run, from the
  /// stretch's and those items' stamps (S238), the tries a lost connection's
  /// line among [lines] stands for left out, as a page's are (S244). The
  /// lead, from the stretch's and those items' fold; where a notice among
  /// them names a call made before them, whose turn that was from the map's
  /// pieces, which keep it for each notice they hold (S727;
  /// [KeptPiece.calls]). Where one on the page does, or one past the map's
  /// newest stretch, none is told. The turn a cursor carries, the
  /// item that started it among it, from the stretch's and those items'
  /// fold. Null where the map has none to
  /// give: none kept with leads, or none that holds for the chat's recorded
  /// lines, [chatLines] ([_keptMapFor]); a page it can't place; or more
  /// between than a page scans.
  Future<({ChatPageLead? lead, _Told? turn, OpenRun run})?> _leadOfMap(
    Chat chat,
    int chatId,
    List<ChatTranscript> rows,
    List<TranscriptFile> files,
    PagePosition start,
    List<ChatItem> page, {
    required List<ChatItem> lines,
    required List<ChatItem> chatLines,
  }) async {
    final map = await _keptMapFor(chat, chatId, rows, chatLines);
    if (map == null) return null;
    final below = _stretchBelow(map, files, start);
    if (below == null) return null;
    final stretch = below < 0 ? null : map.stretches[below];
    // The transcripts' items between its top and the page, oldest first.
    final file = stretch == null
        ? 0
        : _fileAbove(files, stretch.session, stretch.offset);
    if (!await _holdsAcross(chatId, map, [
      for (final each in files.sublist(file, start.index + 1)) each.key,
    ])) {
      return _leadOfMap(
        chat,
        chatId,
        rows,
        files,
        start,
        page,
        lines: lines,
        chatLines: chatLines,
      );
    }
    final between = <ChatItem>[];
    final atTop =
        stretch != null &&
        file == start.index &&
        start.offset == stretch.offset;
    if (!atTop) {
      final bounded = [
        for (final (index, each) in files.indexed.skip(file))
          if (stretch != null && index == file)
            TranscriptFile(
              key: each.key,
              path: each.path,
              from: stretch.offset,
              to: each.to,
              leftOut: each.leftOut,
              movedPast: each.movedPast,
              agent: each.agent,
            )
          else
            each,
      ];
      final windows = <List<ChatItem>>[];
      final aside = _linesAsideOf(chat);
      final (:pager, :adapterOf) = _pagerOf(
        chat,
        _withoutLimitNoticesOf(chatId, aside),
      );
      // A page far above where a long history's map is cut so far (S945):
      // none of what lies between is read.
      var apart = 0;
      for (var index = start.index - file; index >= 0; index--) {
        final each = bounded[index];
        final to = index == start.index - file ? start.offset : null;
        apart += (to ?? each.to ?? await _lineEndOf(each.path)) - each.from;
        if (apart > pager.maxScan + pager.window) return null;
      }
      final read = await pager.readOn(
        bounded,
        PagePosition(start.index - file, start.offset),
        (items) {
          windows.add(items);
          return false;
        },
        ledgerOf: _ledgerOf(chat),
        adapterOf: adapterOf,
        aside: aside,
      );
      if (read == ReadOn.spent) return null;
      for (final window in windows.reversed) {
        // As its pages draw them, its tries' lines left out (S244).
        between.addAll(withoutTries(window, lines, limits: _limitsOf(chatId)));
      }
    }
    final run = (RunStamper(
      stretch?.lead?.run ?? noRun,
    )..stampAll(between)).run!;
    // A notice that names a call made before the items between: whether
    // the call was made in a turn of yours is the map's to tell of one it
    // holds, whose piece keeps the calls of yours it names, and the items'
    // before them of any other, as a lead reads them.
    final made = {
      for (final item in [...between, ...page])
        if (item.kind == ChatItemKind.toolCall) ?item.toolCallId,
    };
    Set<String> namedOf(List<ChatItem> items) => {
      for (final item in items)
        if (item.kind == ChatItemKind.notice)
          if (item.toolCallId case final call? when !made.contains(call)) call,
    };
    final named = namedOf(between);
    final pieces = below < map.stretches.length - 1 ? map.pieces : null;
    if (namedOf(page).isNotEmpty || (named.isNotEmpty && pieces == null)) {
      return (lead: null, turn: null, run: run);
    }
    final yourCalls = [
      if (named.isNotEmpty)
        for (final piece in pieces!) ...piece.calls.where(named.contains),
    ];
    // The recorded lines past the stretch's, before the page.
    bool past(ChatItem line) => switch (below) {
      < 0 => true,
      _ when below == map.stretches.length - 1 => !map.recorded.contains(
        line.id,
      ),
      _ => !line.at.isBefore(
        map.stretches[below + 1].first ?? map.stretches[below + 1].from,
      ),
    };
    final fold =
        ThreadFold.at(
          switch (stretch?.lead) {
            final lead? => ChatPageLead(
              yours: lead.yours,
              turnEnded: lead.turnEnded,
              yourCalls: yourCalls,
            ),
            null => null,
          },
          fromStart: stretch == null,
          createdAt: chat.createdAt,
          turnStart: stretch?.lead?.start,
        )..takeAll(
          _merged(between, [
            for (final line in lines)
              if (past(line)) line,
          ]),
        );
    return (
      lead: ChatPageLead(
        yours: fold.yours,
        turnEnded: fold.turnEnded,
        yourCalls: [
          for (final call in LeadReader.namedBefore(page))
            if (fold.madeInYours(call)) call,
        ],
        runId: run.id,
        runAt: run.at,
      ),
      turn: (yours: fold.yours, start: fold.turnStart),
      run: run,
    );
  }

  /// The item of chat [chatId] that [wholeAt] names whole (S154): one its
  /// model or its history sent cut ([ChatItem.wholeAt]), read from its
  /// line alone, as its page reads it, its tool's text whole. Its texts
  /// are what it adds: its line alone can't tell a call that ran on.
  /// Null when that line no longer holds it.
  ///
  /// Throws [FormatException] for a place this server did not write, or
  /// one in a transcript that isn't the chat's.
  Future<ChatItem?> item(int chatId, String wholeAt) async =>
      switch ((await _item(chatId, wholeAt), withSendId)) {
        (final item?, final shown?) => shown(item),
        (final item, _) => item,
      };

  Future<ChatItem?> _item(int chatId, String wholeAt) async {
    final chat = chatOf(chatId);
    final at = wholeAtParts(wholeAt);
    if (chat == null) return null;
    // Its key is its session's id, or its path for a tail that knows no
    // session.
    final rows = await _load(chatId);
    final row =
        rows[at.key] ??
        rows.values.where((row) => row.path == at.key).firstOrNull;
    if (row == null) {
      // A run of one of its subagents (S976), by that one's id.
      return switch (await subagentOf(chatId, at.key)) {
        final subagent? => await _subagentItem(chatId, subagent, at),
        null => throw FormatException(
          'not a transcript of chat $chatId',
          wholeAt,
        ),
      };
    }
    return _wholeIn(
      // Read by the agent that wrote it (S648).
      _readerOf(
        chat,
        wholeToolText: true,
        agent: row.writtenBy(chat.agentKind),
      ).adapter,
      row.path,
      at,
    );
  }

  /// The item that [at] names in the transcript at [path], whole, read by
  /// [adapter], one that keeps a tool's text whole ([item]).
  Future<ChatItem?> _wholeIn(
    TranscriptAdapter adapter,
    String path,
    ({String key, int offset, String id}) at,
  ) async {
    final text = await _lineAt(
      path,
      at.offset,
      max: _pager(adapter).maxWindow,
    );
    if (text == null) return null;
    final whole = switch (withWholeAt(
      placedAt(adapter.parse(text), at.key, at.offset),
      at.key,
      at.offset,
    )) {
      ItemEntry(:final item, :final after) => [
        item,
        ...after,
      ].where((each) => each.id == at.id).firstOrNull,
      _ => null,
    };
    return whole?.copyWith(truncated: false, wholeLength: null);
  }

  /// The line that starts at [offset] in the transcript at [path], without
  /// its newline, as [linesFrom] reads it; null for none there, as for an
  /// offset inside a line, or a line not ended, gone, or longer than
  /// [max] bytes.
  static Future<String?> _lineAt(
    String path,
    int offset, {
    required int max,
  }) async {
    final source = transcriptAt(path);
    if (!await source.exists()) return null;
    final raf = await source.open();
    try {
      if (offset > 0) {
        if (offset > await raf.length()) return null;
        await raf.setPosition(offset - 1);
        if (await raf.readByte() != 0x0a) return null;
      }
      await for (final line in linesFrom(raf, offset, maxWindow: max)) {
        return line.offset == offset ? line.text : null;
      }
      return null;
    } finally {
      await raf.close();
    }
  }

  /// [chat]'s page ending at the cursor [before], or its newest, read from
  /// its transcripts, its newest read to [newestTo] when given; with the
  /// items its transcripts gave, before its recorded lines join them, its
  /// lead read before it when it doesn't start the chat, and the time its
  /// recorded lines start at. Its [recordedLines] are asked for, unless
  /// its caller did.
  Future<_ReadPage> _read(
    Chat chat,
    int chatId, {
    String? before,
    int? newestTo,
    List<ChatTranscript>? rows,
    List<ChatItem>? recordedLines,
  }) async {
    final transcripts = rows ?? await _shownOf(chatId);
    // The cursor's path: the transcript it reads first, then those after it,
    // in the order they had when paging began. A first page takes the order
    // now, newest `at` first (§9.2).
    final cursor = before == null ? null : _decode(before, transcripts);
    final path = cursor?.path ?? transcripts.reversed.toList();
    final files = _partFiles(
      chatId,
      path.reversed.toList(),
      current: transcripts.lastOrNull,
    );
    final aside = _linesAsideOf(chat);
    final (:pager, :adapterOf) = _pagerOf(
      chat,
      _adaptersOf(chat, aside: aside),
    );
    final top = cursor == null
        ? null
        : PagePosition(files.length - 1, cursor.offset);
    var asked = recordedLines;
    final stretch = top == null
        ? null
        : await _stretchStart(
            chat,
            chatId,
            files,
            top,
            rows: transcripts,
            lines: asked ??= await _recordedLinesOf(chatId),
          );
    final page = await pager.page(
      files,
      adapterOf: adapterOf,
      ledgerOf: _ledgerOf(chat),
      aside: aside,
      before: top,
      until: stretch?.at,
      whole: stretch != null,
      newestTo: newestTo,
    );
    // The recorded lines from this page's oldest item, or from the chat's
    // start on its last page, to where the newer page began: each shows
    // on one page.
    final from = page.before == null
        ? null
        : page.items.firstOrNull?.at ?? cursor?.until;
    final until = cursor?.until;
    final lines = asked ?? await _recordedLinesOf(chatId);
    final recorded = _byTime([
      for (final line in lines)
        if ((from == null || !line.at.isBefore(from)) &&
            (until == null || line.at.isBefore(until)))
          line,
    ]);
    // A lost connection's line stands for its tries' lines (S244): they're
    // left out before the page's runs are read and stamped, as its live
    // lines are.
    final read = withoutTries(page.items, lines, limits: _limitsOf(chatId));
    final items = recorded.isEmpty ? read : _merged(read, recorded);
    // What the app's thread holds as it reaches the page (S74), and the run
    // open there (S238).
    final lead = switch (page.before) {
      null => (
        lead: withRun(
          LeadReader(items, createdAt: chat.createdAt).atStart(),
          noRun,
        ),
        turn: null,
      ),
      final next => await _leadOf(
        chat,
        chatId,
        newest: top == null,
        readBack: () => _leadBefore(
          chat,
          files,
          next,
          items,
          transcript: read,
          told: cursor?.turn,
          runAfter: cursor?.run,
          lines: _byTime([
            for (final line in lines)
              if (from != null && line.at.isBefore(from)) line,
          ]),
        ),
        rows: transcripts,
        files: files,
        start: next,
        page: items,
        lines: _byTime([
          for (final line in lines)
            if (from != null && line.at.isBefore(from)) line,
        ]),
        chatLines: lines,
      ),
    };
    // Its words that end a turn your note began before it are a message to you
    // (S941), where the turn isn't yours, whose words all are; and so are those
    // of a turn that a job's end began, left before the page in such a turn.
    final inYours = lead.lead?.yours ?? true;
    if ((page.words, page.before) case (
      final words?,
      final next?,
    ) when words.whose.waitsOnJobs || !inYours && words.pending) {
      await _tellWords(
        chat,
        chatId,
        words,
        files: files,
        from: next,
        inYours: inYours,
        mapLoads: top == null && !_maps.containsKey(chatId),
        mapOf: () => _keptMapFor(chat, chatId, transcripts, lines),
      );
    }
    final next = switch (page.before) {
      final PagePosition next => _encode(
        next.offset,
        // What is left to read, newest first: the transcript it stopped
        // in, then the older ones.
        path.sublist(path.length - 1 - next.index),
        until: from,
        turn: lead.turn,
        run: runOfLead(lead.lead),
      ),
      null => null,
    };
    return (
      page: ChatPage(
        items: _stampedMerge(
          page.words?.marked(read) ?? read,
          recorded,
          page.before == null ? noRun : runOfLead(lead.lead),
        ),
        lead: lead.lead,
        before: next,
      ),
      read: page.items,
      lead: page.before == null ? null : lead.lead,
      from: from,
      until: until,
      start: page.start,
    );
  }

  /// Tells [words], those of chat [chatId]'s page that ends at [from] in its
  /// transcripts [files], whose the turns are that they end (S941): read on back
  /// before it, as far as a page scans, until that's told; or, where its kept
  /// map ([mapOf]) is cut before that, as the map tells from there. A page that
  /// begins [inYours], a turn of yours, needs only the jobs' turns told.
  ///
  /// While its chat's map still loads ([mapLoads]), as after the server starts,
  /// it's read on back first, and waits for the map only where that doesn't tell
  /// it (S840), as the page's lead does ([_leadOf]).
  Future<void> _tellWords(
    Chat chat,
    int chatId,
    WordsToYouReader words, {
    required List<TranscriptFile> files,
    required PagePosition from,
    required bool inYours,
    required bool mapLoads,
    required Future<KeptMap?> Function() mapOf,
  }) async {
    final aside = _linesAsideOf(chat);
    final (:pager, :adapterOf) = _pagerOf(
      chat,
      _withoutLimitNoticesOf(chatId, aside),
    );
    Future<ReadOn> readOn(List<TranscriptFile> files, PagePosition from) =>
        pager.readOn(
          files,
          from,
          (_) => inYours ? !words.whose.waitsOnJobs : !words.pending,
          words: words,
          adapterOf: adapterOf,
          aside: aside,
        );

    var left = from;
    if (mapLoads) {
      if (await readOn(files, from) != ReadOn.spent) return;
      final to = words.isReadTo;
      final index = files.indexWhere((file) => file.path == to?.path);
      if (index >= 0) left = PagePosition(index, to!.offset);
    }
    final map = await mapOf();
    if (map == null) {
      if (!mapLoads) await readOn(files, from);
      return;
    }
    final cut = map.stretches.last;
    final index = _fileAbove(files, cut.session, cut.offset);
    bool isBefore(PagePosition at) =>
        index >= 0 &&
        (index < at.index ||
            index == at.index &&
                (at.offset == null || cut.offset < at.offset!));
    void tellFromCut() => words.whose.startsFrom(
      noted: map.noted,
      yours: map.inYours,
      isNoted: map.noteJobs.holds,
    );
    if (!isBefore(from)) {
      // Every job left before the page is one the map holds.
      words.whose.knows(map.noteJobs.holds);
      if (!inYours && words.pending) await readOn(files, left);
      return;
    }
    // Read on past the cut already, and not told: what the page's words end was
    // under way at the cut too, or began with the end of a job.
    if (!isBefore(left)) return tellFromCut();
    final read = await readOn([
      files[index].startingAt(cut.offset),
      ...files.skip(index + 1),
    ], PagePosition(left.index - index, left.offset));
    if (read == ReadOn.atStart) tellFromCut();
  }

  /// Whether chat `chatId`'s current turn is kept once built (S140,
  /// S151): every chat's but an archived one's, as ChatWarming tells them.
  /// None is kept without it.
  bool Function(int chatId)? keepsNewest;

  /// Each kept chat's current turn, as kept (S140, S151).
  final _keptPages = <int, _NewestPage>{};

  /// Each chat's current turn being built, to be kept once it is: its
  /// first, or one to take the place of a kept one that begins elsewhere now.
  final _buildingPages = <int, _NewestPage>{};

  /// Each chat's builds of its current turn (S185; SPEC §12.5), by its
  /// id, at the newest transcript its rail's tail follows, none without a
  /// tail: only the newest is kept, and none once the chat is let go or
  /// its tail follows another transcript as it's built.
  late final _builds = KeyedReads<int, String?>(
    (chatId) => _feeding[chatId]?.path,
  );

  /// Each chat's fills of its kept turn again ([refill]; S521, SPEC
  /// §12.5), by its id, at the turn kept, whether it fills, and the view a
  /// fill fills: one for a turn let go or kept anew, one that no longer
  /// fills, or one read for a view that moved as it was read, which no
  /// device holds now, never lands; the move fills it again for its own.
  late final _refills =
      KeyedReads<int, ({_NewestPage? kept, bool fills, String? view})>(
        (chatId) => (
          kept: _keeps(chatId) ? _keptPages[chatId] : null,
          fills: _fills(chatId),
          view: fillView?.call()?.digest,
        ),
      );

  /// The tail whose lines each chat's kept newest page takes: its rail's,
  /// one for each live chat ([follow]'s `feedsNewest`).
  final _feeding = <int, ChatTail>{};

  /// Whether a tail follows chat [chatId]'s newest transcript for its row,
  /// telling each line its agent writes.
  bool isFollowed(int chatId) => _feeding.containsKey(chatId);

  /// The kept chats whose kept turn was let go, or may hold less than its
  /// transcript, while they're still kept (S151): a new rail's tail took
  /// over, its transcript switched, or its agent ended with lines its tail
  /// hadn't read. ChatWarming reads each again in the background.
  Stream<int> get keptStale => _stale.stream;

  final _stale = StreamController<int>.broadcast();

  /// Each chat's turn as it's kept anew (S154), by the [ChatTurn]'s
  /// [turn] reads it with: a chat's first after a start, and each that
  /// took another's place, as its record begins it elsewhere now (S824), its
  /// transcript switched or written anew. A chat's model's turn moves on
  /// with it. Each kept turn is told once more, under the number it has, as
  /// the view its fill fills moved ([refill]; S614).
  Stream<({int chatId, int serial})> get turnKept => _kept.stream;

  final _kept = TellsInOrder<({int chatId, int serial})>();

  /// The number the next turn kept takes.
  var _serials = 0;

  /// What each kept chat's turn holds now (S151), by chat: its pages, the
  /// newest among them, and their items.
  Map<int, ({int pages, int items})> get keptTurns => {
    for (final MapEntry(key: chatId, value: kept) in _keptPages.entries)
      chatId: (
        pages: 1 + kept.older.length,
        items:
            kept.items.length +
            kept.older.fold(0, (sum, page) => sum + page.read.length),
      ),
  };

  /// Whether chat [chatId]'s current turn is kept: never an archived
  /// chat's ([keepsNewest]).
  bool _keeps(int chatId) => keepsNewest?.call(chatId) ?? false;

  /// Lets go of the kept turns of the chats no longer kept: archived, or
  /// gone (S151), at once rather than at the next page asked; and of the
  /// lines their maps' reads hold (S803), which a later read reads again.
  void letGoUnkept() {
    _letGoInactive();
    _uncut.removeWhere((chatId, _) => !_keeps(chatId));
  }

  /// The view a fill fills moved (A170): no kept turn is let go, as a
  /// turn's items don't depend on the view, only the fill above it (S521).
  /// Each kept turn, and each being built, is told to ChatWarming
  /// ([fillsStale]), which fills it again at its own pace ([refill]):
  /// meanwhile it's served as it stands, its fill as it stands.
  void fillsMoved() {
    for (final chatId in {..._keptPages.keys, ..._buildingPages.keys}) {
      if (_keeps(chatId) && !_fillsStale.isClosed) _fillsStale.add(chatId);
    }
  }

  /// The kept chats whose turn's fill may fill less than the view a fill
  /// fills now, or whose model names the key of a fill for another view
  /// (S521; [fillsMoved]): ChatWarming fills each again ([refill]). Told
  /// as the view moves.
  Stream<int> get fillsStale => _fillsStale.stream;

  final _fillsStale = TellsInOrder<int>();

  /// Each chat whose rail's tail came or went, or whose agent's terminal
  /// moved (S520): what a view waiting for its chat's one tail looks again
  /// at ([tailOf]).
  final _railMoves = TellsInOrder<int>();

  /// Whether [kept]'s fill fills [view]: read for a view that needs no
  /// less ([FillView.within]).
  static bool _fillsView(_NewestPage kept, FillView? view) {
    final filled = kept.view;
    return view != null && filled != null && view.within(filled);
  }

  /// Fills chat [chatId]'s kept turn again for the view a fill fills now
  /// ([fillView]), once it's kept whole (S521), and tells it as the kept
  /// turn it is still ([turnKept]), so that each device whose model holds
  /// less or more above that turn than it holds for the view now takes it
  /// (S614). One whose fill fills that view already, read for one that
  /// needs no less, reads nothing: [turn] cuts what it holds to the view.
  /// One whose fill was read for a view that needs less has it read anew,
  /// as its whole keep reads it, above its newest page as it stands, while
  /// every read serves the turn as it stands, its fill as it stands; then
  /// it takes the new fill, with what its tail told meanwhile, unless the
  /// view moved as it was read: a fill read for a view no device holds now
  /// is never kept over the one kept ([_refills]), and the move fills the
  /// turn again for its own. A member's,
  /// which keeps none, reads nothing either: its model names the key of
  /// its fill for the view now. Nothing for one that starts the chat, with
  /// nothing above it, nor a chat whose turn isn't kept: the next read
  /// builds it for the view as it stands.
  Future<void> refill(int chatId) async {
    await keptWhole(chatId);
    final chat = chatOf(chatId);
    final kept = _keptPages[chatId];
    final view = fillView?.call();
    // One kept with its newest page alone since reads the view as it's
    // kept whole.
    if (chat == null ||
        kept == null ||
        kept.gone ||
        kept.pending ||
        view == null ||
        !_keeps(chatId)) {
      return;
    }
    void tell() {
      if (!_kept.isClosed) _kept.add((chatId: chatId, serial: kept.serial));
    }

    if (kept.cursor == null) return;
    if (!kept.fills || _fillsView(kept, view)) {
      tell();
      return;
    }
    // For [kept] as it fills, and [view]: one read as the view moved, to
    // one the move fills again for, lands nowhere.
    final read = _refills.begin(
      chatId,
      at: (kept: kept, fills: kept.fills, view: view.digest),
      newest: true,
    );
    bool lands() => !_closing && read.lands;
    kept.refilling = true;
    try {
      final rows = await _shownOf(chatId);
      if (!lands()) return;
      final page = (await _servedTold(chat, chatId, kept)).page;
      if (!lands()) return;
      final above = await _fillFor(
        chat,
        chatId,
        turn: page.items,
        lead: page.lead,
        before: page.before,
        view: view,
        rows: rows,
      );
      // Nothing is awaited from here to its keeping.
      if (!lands()) return;
      kept.refilled(above: _heldOf(above), view: view);
      tell();
    } on Object catch (error) {
      _log.couldNot('fill chat $chatId\'s turn again', error);
    } finally {
      kept.refilling = false;
      read.end();
    }
  }

  /// Chat [chatId] keeps its fill now, or no longer does ([fillsAbove]),
  /// as it left a coordinator's team or joined one (A170): its kept turn,
  /// or the one being built, is let go and read again in the background,
  /// its fill with it or without, and told as kept anew ([turnKept]).
  void fillMoved(int chatId) {
    if (!_keptPages.containsKey(chatId) &&
        !_buildingPages.containsKey(chatId)) {
      return;
    }
    _letGoNewest(chatId, readAgain: true);
  }

  /// Lets go of the kept turns of the chats no longer kept.
  void _letGoInactive() {
    for (final chatId in {..._keptPages.keys, ..._buildingPages.keys}) {
      if (!_keeps(chatId)) _letGoNewest(chatId);
    }
  }

  /// Lets go of chat [chatId]'s kept turn, and the one being built; with
  /// [readAgain], its turn is read again in the background while the chat
  /// is kept ([keptStale]), whether one was kept or not: a chat made after
  /// the start's warming, or whose transcript came after it, is kept so.
  void _letGoNewest(int chatId, {bool readAgain = false}) {
    _keptPages.remove(chatId)?.gone = true;
    _buildingPages.remove(chatId);
    _builds.drop(chatId);
    _refills.drop(chatId);
    if (readAgain) _readAgain(chatId);
  }

  /// Tells ChatWarming to read chat [chatId]'s turn again, while it's kept.
  void _readAgain(int chatId) {
    if (_keeps(chatId) && !_stale.isClosed) _stale.add(chatId);
  }

  /// Chat [chatId]'s newest page as kept, built first when none is, and
  /// built again when the kept one grew so that one read now begins elsewhere
  /// ([PageStart]). Null when it isn't kept, and when it can't be: [page]
  /// reads it then. Null too when its transcript has a line its tail hasn't
  /// told yet as the page is asked: a page read now holds it, read as the
  /// adapter reads it with the lines before it (a call's output takes its
  /// call away, a compaction tells the context before it), and the kept
  /// one takes it once the tail tells it; with [lagging], a chat's model's
  /// turn (S154), it's the kept one still, as the model takes what its
  /// tail tells next. With no live tail (S151), one whose transcript's end
  /// moved is built again, from the end.
  Future<_NewestPage?> _keptNewest(
    Chat chat,
    int chatId, {
    bool lagging = false,
  }) async {
    if (!_keeps(chatId)) return null;
    final tail = _feeding[chatId];
    final path = tail?.path ?? (await transcriptsOf(chatId)).lastOrNull?.path;
    if (path == null) return null;
    // What its tail read as the page is asked, and where its transcript's
    // lines end then: the app's stream starts no later. One that may lag
    // behind them holds what its tail told, and asks its file nothing, whose
    // asks wait for one another (S808).
    final told = tail?.readTo ?? 0;
    final end = lagging && tail != null ? told : await _lineEndOf(path);
    for (var built = false; ; built = true) {
      final rows = await _shownOf(chatId);
      final kept = _keptPages[chatId];
      if (kept != null) {
        if (!_holdsFor(kept, chatId, rows, tail) ||
            kept.fills != _fills(chatId) ||
            await _changed(kept)) {
          _letGoNewest(chatId);
        } else if (kept.pending) {
          // Kept with its newest page alone (S519): what every read serves
          // until it's kept whole, however it grew meanwhile.
          return kept;
        } else if (!kept.moved) {
          if (!kept.gone && max(kept.holdsTo, told) >= end) return kept;
          // A tail brings what it hasn't told; with none, the lines past
          // what it holds are read again from the transcript's end.
          if (tail != null) return lagging && !kept.gone ? kept : null;
          _letGoNewest(chatId);
        }
      }
      if (built || !_keeps(chatId)) return null;
      // One being built that lands none, its tail stopped or another's
      // now, is never waited for: this one is built anew (S185).
      final next = switch (_buildingPages[chatId]) {
        final building? when building.build.lands => building,
        _ => _buildNewest(chat, chatId, tail, path),
      };
      // A turn kept with its newest page alone is served at once (S519).
      if (!await next.first) return null;
    }
  }

  /// Whether [kept]'s transcripts changed under what it holds: its newest
  /// ends before the lines it holds, written anew or gone, or an older one it
  /// read from is gone, or has another size or was written since (S151). A
  /// newest that isn't there changes nothing it holds none of (S1023): a
  /// session that never had a record had its turn built again without an end,
  /// as each one kept was told, and asked for.
  Future<bool> _changed(_NewestPage kept) async {
    final holds = kept.holdsTo;
    final touched = {...kept.touched};
    final [newest, ...others] = await Future.wait([
      transcriptAt(kept.path).stat(),
      for (final path in touched.keys) transcriptAt(path).stat(),
    ]);
    final size = newest.type == FileSystemEntityType.notFound ? 0 : newest.size;
    if (size < holds) return true;
    for (final (index, was) in touched.values.indexed) {
      final now = others[index];
      if (now.type == FileSystemEntityType.notFound ||
          now.size != was.size ||
          now.modified != was.modified) {
        return true;
      }
    }
    return false;
  }

  /// Starts building chat [chatId]'s current turn to keep, its newest
  /// transcript at [path]: its newest page read as [page] reads it fresh,
  /// to where [tail] read to once it's ready, else to the transcript's last
  /// whole line. What the tail told before is in the read, and what it
  /// tells after waits for it, to be taken once it's kept.
  ///
  /// One that takes no kept turn's place, as a chat's first after a start
  /// (S519; chat.md, a page never waits on older ones), is kept and told
  /// at once with its newest page alone, its lead as that read tells it,
  /// or untold ([_NewestPage.first]): every read meanwhile is served from
  /// it, however it grows, and all its tail tells is carried into it, that
  /// told during its read too ([_NewestPage.pending]). Then, in the
  /// background, the pages older than it until each page's lead is told
  /// ([_turnBefore]) and its fill (A170) are read, and it's kept whole and
  /// told again, as another turn kept ([_NewestPage.built]); the warming
  /// waits for each, so that its own run one at a time. One that takes
  /// the place of a kept turn that begins elsewhere now is kept whole at once,
  /// its fill joined to the one before.
  _NewestPage _buildNewest(
    Chat chat,
    int chatId,
    ChatTail? tail,
    String path,
  ) {
    final kept = _buildingPages[chatId] = _NewestPage(path, ++_serials);
    // The chat's newest build, for its tail at [path], or no tail.
    final build = kept.build = _builds.begin(
      chatId,
      at: tail == null ? null : path,
      newest: true,
    );
    final first = Completer<bool>();
    kept.first = first.future;
    kept.built = () async {
      try {
        if (tail != null) await tail.ready;
        // Its tail may not have found where it stands.
        if (_closing) return false;
        // One that isn't there holds nothing, however far its tail read it
        // before it went (S1023).
        final to = await transcriptAt(path).exists()
            ? tail?.readTo ?? await _lineEndOf(path)
            : 0;
        if (!build.lands) return false;
        final rows = await _shownOf(chatId);
        if (!build.lands || rows.isEmpty || rows.last.path != kept.path) {
          return false;
        }
        final read = await _read(chat, chatId, newestTo: to, rows: rows);
        if (!build.lands) return false;
        final previous = _keptPages[chatId];
        final takesPlace =
            previous != null && !previous.gone && previous.path == kept.path;
        if (!takesPlace) {
          if (!_keeps(chatId)) return false;
          kept
            ..fills = _fills(chatId)
            // Before what its tail told during its read is taken, so that
            // is carried into its keeping whole too.
            ..pending = true;
          _fillNewest(
            kept,
            chatId,
            read,
            to: to,
            rows: rows,
            lead: read.page.before == null ? null : read.lead,
            older: const [],
            oldestBefore: read.page.before,
          );
          _keepNewest(chatId, kept);
          first.complete(true);
          return await _keepWhole(chat, chatId, kept, read, rows);
        }
        await (olderWait?.call() ?? Future<void>.value());
        if (!build.lands) return false;
        final turn = await _turnBefore(chat, chatId, read, rows);
        if (!build.lands) return false;
        // Its fill (A170), the turn before's joined to it when it's still
        // there to join.
        final view = fillView?.call();
        final fills = _fills(chatId);
        final now = _keptPages[chatId];
        // Joined only where it fills the view now: one read for a view
        // that needs less is read again (S521).
        final joins =
            now != null &&
            !now.gone &&
            now.path == kept.path &&
            now.above != null &&
            _fillsView(now, view);
        final above = !fills || view == null
            ? null
            : await _fillFor(
                chat,
                chatId,
                turn: read.page.items,
                lead: read.page.before == null
                    ? LeadReader(
                        read.page.items,
                        createdAt: chat.createdAt,
                      ).atStart()
                    : turn.lead,
                before: read.page.before,
                view: view,
                previous: joins ? now.above : null,
                previousTurn: joins
                    ? (await _servedTold(chat, chatId, now)).page.items
                    : null,
                rows: rows,
              );
        // Nothing is awaited from here to its keeping: one let go, as an
        // archived chat's or a switched transcript's, is never kept.
        if (!build.lands || !_keeps(chatId)) return false;
        kept
          ..fills = fills
          ..above = _heldOf(above)
          ..view = fills ? view : null;
        _fillNewest(
          kept,
          chatId,
          read,
          to: to,
          rows: rows,
          lead: turn.lead,
          older: turn.pages,
          oldestBefore: turn.pages.isEmpty
              ? read.page.before
              : turn.pages.last.before,
        );
        _keepNewest(chatId, kept);
        return true;
      } on Object catch (error) {
        _log.couldNot('keep chat $chatId\'s newest page', error);
        return false;
      } finally {
        build.end();
        if (identical(_buildingPages[chatId], kept)) {
          _buildingPages.remove(chatId);
          if (tail != null && !_closing && identical(_feeding[chatId], tail)) {
            _buildMoved(chatId, tail);
          }
        }
      }
    }();
    unawaited(
      kept.built.then((built) {
        if (!first.isCompleted) first.complete(built);
      }),
    );
    return kept;
  }

  /// Fills [kept], chat [chatId]'s turn being built, with [read], its
  /// newest page read to [to] in its transcripts [rows], its [lead] and
  /// its [older] pages, the oldest of which reads on from [oldestBefore].
  void _fillNewest(
    _NewestPage kept,
    int chatId,
    _ReadPage read, {
    required int to,
    required List<ChatTranscript> rows,
    required ChatPageLead? lead,
    required List<_OlderPage> older,
    required String? oldestBefore,
  }) => kept.fill(
    read,
    to: to,
    told: _told[chatId] ?? 0,
    order: [for (final row in rows) row.path],
    leftOut: _leftOutOf(chatId, rows, to),
    start: read.start!,
    lead: lead,
    older: older,
    touched: _touchedOf(rows, oldestBefore),
  );

  /// [kept] as chat [chatId]'s kept turn, in the place of the one before,
  /// told as kept ([turnKept]).
  void _keepNewest(int chatId, _NewestPage kept) {
    final before = _keptPages[chatId];
    if (!identical(before, kept)) before?.gone = true;
    _keptPages[chatId] = kept;
    if (!_kept.isClosed) {
      _kept.add((chatId: chatId, serial: kept.serial));
    }
  }

  /// [above], a fill read, as a kept turn holds it: its own list of what
  /// it holds, which the tail's lines change in place.
  static Filled? _heldOf(Filled? above) => above == null
      ? null
      : (
          held: [...above.held],
          lead: above.lead,
          before: above.before,
          filled: above.filled,
        );

  /// Reads what [kept], chat [chatId]'s turn kept with its newest page
  /// alone ([read], from its transcripts [rows]), holds besides (S519):
  /// its pages older than it until each page's lead is told
  /// ([_turnBefore]), and its fill (A170); then keeps it whole and tells
  /// it as another turn kept ([turnKept]). False when it was let go
  /// meanwhile, or another took its place: nothing is kept then.
  Future<bool> _keepWhole(
    Chat chat,
    int chatId,
    _NewestPage kept,
    _ReadPage read,
    List<ChatTranscript> rows,
  ) async {
    bool stands() =>
        !_closing &&
        kept.build.lands &&
        !kept.gone &&
        identical(_keptPages[chatId], kept) &&
        _keeps(chatId);
    try {
      await (olderWait?.call() ?? Future<void>.value());
      if (!stands()) return false;
      final turn = await _turnBefore(chat, chatId, read, rows);
      if (!stands()) return false;
      final view = fillView?.call();
      final above = !kept.fills || view == null
          ? null
          : await _fillFor(
              chat,
              chatId,
              turn: read.page.items,
              lead: read.page.before == null
                  ? LeadReader(
                      read.page.items,
                      createdAt: chat.createdAt,
                    ).atStart()
                  : turn.lead,
              before: read.page.before,
              view: view,
              rows: rows,
            );
      // Nothing is awaited from here to its keeping.
      if (!stands()) return false;
      kept.whole(
        serial: ++_serials,
        lead: read.page.before == null ? null : turn.lead,
        older: turn.pages,
        above: _heldOf(above),
        view: kept.fills ? view : null,
        touched: _touchedOf(
          rows,
          turn.pages.isEmpty ? read.page.before : turn.pages.last.before,
        ),
      );
      if (!_kept.isClosed) {
        _kept.add((chatId: chatId, serial: kept.serial));
      }
      return true;
    } on Object catch (error) {
      _log.couldNot('keep chat $chatId\'s turn whole', error);
      // Read again as it's asked, as one never kept.
      if (identical(_keptPages[chatId], kept)) _letGoNewest(chatId);
      return false;
    }
  }

  /// What each kept turn's read of what it holds besides its newest page
  /// waits for before it begins (S519; [_keepWhole]), one built in a kept
  /// turn's place too ([_buildNewest]): nothing, else.
  Future<void> Function()? olderWait;

  /// Done once chat [chatId]'s turn is kept whole (S519): its pages older
  /// than its newest and its fill read, or its build ended without; at
  /// once with none being built.
  Future<void> keptWhole(int chatId) async {
    await _buildingPages[chatId]?.built;
  }

  /// The pages older than [newest], chat [chatId]'s newest page read from
  /// its transcripts [rows], that its kept turn holds (S151): read back a
  /// page at a time, as [page] reads each by its cursor, until each page's
  /// lead is told, by its own read or by the pages older than it, or the
  /// chat's start, or [turnPages] of them. With the newest page's lead as
  /// they tell it, null while untold, and for one that starts the chat,
  /// whose lead its items tell.
  Future<({List<_OlderPage> pages, ChatPageLead? lead})> _turnBefore(
    Chat chat,
    int chatId,
    _ReadPage newest,
    List<ChatTranscript> rows,
  ) async {
    final pages = <_OlderPage>[];
    var before = newest.page.before;
    if (before == null) return (pages: pages, lead: null);
    // Each page's lead, the newest's first, and a reader for each untold.
    final leads = <ChatPageLead?>[newest.lead];
    final readers = <int, _LeadRead>{
      if (newest.lead == null)
        0: _LeadRead(
          newest.page.items,
          transcript: newest.read,
          createdAt: chat.createdAt,
        ),
    };
    while (readers.isNotEmpty && before != null && pages.length < turnPages) {
      final read = await _read(chat, chatId, before: before, rows: rows);
      // Each untold lead takes the older page's items, newest first: its
      // run the transcript's alone (S238).
      for (final index in [...readers.keys]) {
        final reader = readers[index]!;
        read.page.items.reversed.forEach(reader.takeTurns);
        read.read.reversed.forEach(reader.takeRun);
        if (reader.lead case final lead? when reader.told) {
          leads[index] = lead;
          readers.remove(index);
        }
      }
      pages.add(
        _OlderPage(
          cursor: before,
          read: List.of(read.read),
          lead: read.page.lead,
          before: read.page.before,
          from: read.from,
          until: read.until,
        ),
      );
      leads.add(read.page.lead);
      if (read.page.lead == null) {
        readers[pages.length] = _LeadRead(
          read.page.items,
          transcript: read.read,
          createdAt: chat.createdAt,
        );
      }
      before = read.page.before;
    }
    // Read to the chat's start: nothing before tells otherwise. Else one
    // whose run alone is untold is told without it (S238).
    for (final MapEntry(key: index, value: reader) in readers.entries) {
      leads[index] = before == null ? reader.atStart() : reader.lead;
    }
    for (final (index, page) in pages.indexed) {
      page.lead = leads[index + 1];
    }
    return (pages: pages, lead: leads.first);
  }

  /// The transcripts of [rows], as the pages show them ([_inParts]), other
  /// than the newest, that a kept turn read from, whose oldest page's
  /// cursor is [before]: each with its size and when it was written, as it
  /// stands now. A part of the newest's, before another transcript, is the
  /// newest's (S648), which its tail follows. Read with no wait, so nothing
  /// runs between a build's last look and its keeping.
  Map<String, ({int size, DateTime modified})> _touchedOf(
    List<ChatTranscript> rows,
    String? before,
  ) {
    var from = 0;
    if (before != null) {
      // The part the cursor stopped in, by how many of its row's its path
      // holds (S648).
      final path = _decode(before, rows).path;
      final stopped = path.first;
      final part = path.where((row) => row.id == stopped.id).length;
      var seen = 0;
      from = max(
        0,
        rows.indexWhere((row) => row.id == stopped.id && ++seen == part),
      );
    }
    final newest = rows.lastOrNull?.path;
    return {
      for (final row in rows.sublist(from, max(from, rows.length - 1)))
        if (row.path != newest)
          if (transcriptAt(row.path).statSync() case final stat
              when stat.type != FileSystemEntityType.notFound)
            row.path: (size: stat.size, modified: stat.modified),
    };
  }

  /// The older page of chat [chatId]'s kept turn that [cursor] asks for,
  /// with its recorded [lines] now; null for none. One whose transcripts
  /// changed under it is let go, and read again in the background.
  Future<ChatPage?> _keptOlder(
    int chatId,
    String cursor,
    List<ChatItem> lines,
  ) async {
    final kept = _keptPages[chatId];
    final older = kept?.olderAt(cursor);
    if (kept == null || older == null || kept.gone) return null;
    final rows = await _shownOf(chatId);
    if (!_holdsFor(kept, chatId, rows, _feeding[chatId]) ||
        await _changed(kept)) {
      if (identical(_keptPages[chatId], kept)) {
        _letGoNewest(chatId, readAgain: true);
      }
      return null;
    }
    final (from, until) = (older.from, older.until);
    final recorded = _byTime([
      for (final line in lines)
        if ((from == null || !line.at.isBefore(from)) &&
            (until == null || line.at.isBefore(until)))
          line,
    ]);
    return ChatPage(
      items: _stampedMerge(
        withoutTries(older.read, lines, limits: _limitsOf(chatId)),
        recorded,
        runOfLead(older.lead),
      ),
      lead: older.lead,
      before: older.before,
    );
  }

  /// Whether [kept] is still chat [chatId]'s newest page, its transcripts
  /// [rows] now and its rail's [tail], when it has one, where it is: the
  /// same transcripts in
  /// the same order, the newest the tail's, and the same threads' spans
  /// left out of what it read.
  bool _holdsFor(
    _NewestPage kept,
    int chatId,
    List<ChatTranscript> rows,
    ChatTail? tail,
  ) =>
      !kept.gone &&
      (tail == null || tail.path == kept.path) &&
      rows.isNotEmpty &&
      rows.last.path == kept.path &&
      _sameOrder(rows, kept.order) &&
      _leftOutOf(chatId, rows, kept.builtTo) == kept.leftOut;

  static bool _sameOrder(List<ChatTranscript> rows, List<String> order) {
    if (rows.length != order.length) return false;
    for (var index = 0; index < rows.length; index++) {
      if (rows[index].path != order[index]) return false;
    }
    return true;
  }

  /// The threads' spans chat [chatId]'s pages leave out of its transcripts
  /// [rows], as one text: the newest's up to [newestTo], each older one's
  /// whole.
  String _leftOutOf(int chatId, List<ChatTranscript> rows, int newestTo) =>
      _leftOutUpTo(chatId, {
        for (final (index, row) in rows.indexed)
          row.sessionId: (
            path: row.path,
            offset: index == rows.length - 1 ? newestTo : 1 << 62,
          ),
      });

  /// [kept] as chat [chatId]'s newest page, with its recorded lines now.
  Future<ChatPage> _served(Chat chat, int chatId, _NewestPage kept) async =>
      (await _servedTold(chat, chatId, kept)).page;

  /// [_served]'s page, and how many of [newestItems] it holds: taken at
  /// once with its items, so that none told after is in them.
  Future<({ChatPage page, int told})> _servedTold(
    Chat chat,
    int chatId,
    _NewestPage kept,
  ) async {
    final from = kept.from;
    final lines = await _recordedLinesOf(chatId);
    final recorded = _byTime([
      for (final line in lines)
        if (from == null || !line.at.isBefore(from)) line,
    ]);
    final told = kept.told;
    // Its tries' lines left out first, as on its pages (S244).
    final read = withoutTries(kept.items, lines, limits: _limitsOf(chatId));
    final items = recorded.isEmpty ? read : _merged(read, recorded);
    // One that starts the chat reads its lead from its items, as [page]
    // does; another's was read before it as it was built.
    final lead = kept.cursor == null
        ? withRun(LeadReader(items, createdAt: chat.createdAt).atStart(), noRun)
        : kept.lead;
    final stamped = RunStamper(
      kept.cursor == null ? noRun : runOfLead(lead),
    ).stampAll(read);
    kept.keepsAs(read, stamped);
    return (
      page: ChatPage(
        items: _mergedStamped(stamped, recorded),
        lead: lead,
        before: kept.cursor,
      ),
      told: told,
    );
  }

  /// How many items its rail's tail told each chat's kept turn
  /// ([newestItems]).
  final _told = <int, int>{};

  /// What each chat's rail's tail tells of its items, as its kept turn
  /// takes it (S154), numbered from 1 for each chat: [turn] says how many
  /// a turn holds, so that a chat's model takes only those after.
  Stream<({int chatId, TailItems event, int told})> get newestItems =>
      _newestItems.stream;

  final _newestItems =
      TellsInOrder<({int chatId, TailItems event, int told})>();

  /// What chat [chatId]'s rail's tail told, for its kept newest page and
  /// the one being built (S140). One that a page read now would begin
  /// elsewhere than is built again at once, opened or not (S824;
  /// [_buildMoved]): so each begins where its record says, whatever the
  /// server's starts, and none holds more than a page read and a page's
  /// items.
  void _newestHeard(int chatId, ChatTail tail, TailEvent event) {
    switch (event) {
      case TailSwitched():
        _letGoNewest(chatId, readAgain: true);
      case TailItems(:final items, :final removedIds, :final ended):
        final told = _told[chatId] = (_told[chatId] ?? 0) + 1;
        // The calls that stopped (S279): its own as its kept newest page
        // holds them, what a chat's model holds whole, so the one end that
        // goes on; and its threads', which its pages leave out, as told.
        var settled = const <ChatItem>[];
        // Each once: a turn kept with its newest page alone is still being
        // built (S519).
        for (final kept in {?_keptPages[chatId], ?_buildingPages[chatId]}) {
          final inNewest = kept.take(
            items,
            removedIds,
            to: tail.readTo,
            told: told,
            ended: ended,
          );
          if (identical(kept, _keptPages[chatId])) settled = inNewest;
        }
        if (!_newestItems.isClosed) {
          _newestItems.add((
            chatId: chatId,
            event: TailItems(
              items,
              removedIds,
              pulledIds: event.pulledIds,
              ended: [
                ...settled,
                for (final call in ended)
                  if (call.threadId != null) call,
              ],
            ),
            told: told,
          ));
        }
        _buildMoved(chatId, tail);
      case TailWrote():
        // Lines it drew nothing of count too, by their bytes (S824).
        for (final kept in {?_keptPages[chatId], ?_buildingPages[chatId]}) {
          kept.take(const [], const [], to: tail.readTo, told: 0);
        }
        _buildMoved(chatId, tail);
      default:
    }
  }

  /// Builds chat [chatId]'s kept turn again, its rail's [tail] going on,
  /// once a page read now begins elsewhere than it ([PageStart]; S824): as
  /// its tail tells it lines, and as a build ends, which may have been told
  /// more than it read.
  void _buildMoved(int chatId, ChatTail tail) {
    final kept = _keptPages[chatId];
    if (kept == null ||
        kept.pending ||
        !kept.moved ||
        _buildingPages.containsKey(chatId)) {
      return;
    }
    if (chatOf(chatId) case final chat? when _keeps(chatId)) {
      _buildNewest(chat, chatId, tail, kept.path);
    } else {
      _letGoNewest(chatId);
    }
  }

  /// Chat [chatId]'s map (S119; scroll.md, Build notes): its history in
  /// stretches of about a page, the oldest first, each with what the
  /// thread draws of it ([ThreadFold]) and the cursor [page] reads the
  /// page that holds it with; and where each of its days starts.
  ///
  /// A stretch is cut once, as the pages read the history then, and kept
  /// ([MapKeeper]), so a map is read once and grows: each read cuts what
  /// the transcripts gained since, read as pages read it, newest first, and
  /// down to where they were cut. Until that holds a page's worth of items
  /// (the pager's `minItems`), it is the newest stretch, which has no
  /// cursor and is read again as it grows; then it is cut too, in pages.
  /// The server's recorded lines go to the stretch that holds their time,
  /// each once. Its lines are read off the server's loop, and those of a long
  /// history a part at a time, each kept as it's cut (S945; [_cutParts]). A map
  /// whose transcripts went or were written anew is cut anew; one kept before
  /// its stretches kept their leads (A171) is read as it is, and cut anew in
  /// the background ([_recutLater]). A chat's map reads run one at a time. An
  /// empty map for a chat this server doesn't have.
  ///
  /// As the chat opens: each of its transcripts is looked at ([mapOpens]).
  Future<ChatMap> map(int chatId) async {
    mapOpens(chatId);
    return (await mapRead(chatId)).map;
  }

  /// Has the next read of chat [chatId]'s map to begin look at each of its
  /// transcripts, as the chat opens (S922): what came late into one it moved
  /// past, or took it away, shows from then on.
  void mapOpens(int chatId) => _mapsOpening.add(chatId);

  final _mapsOpening = <int>{};

  /// Chat [chatId]'s [map] as its agent goes on, with how its read went
  /// (S342): its kept map as it was, extended, or cut anew; and what that read
  /// took, after those of the same map before it. It looks at the transcript a
  /// line came into, however many the chat has (S922; [_linesFor]), and at each
  /// of them only as the chat opens ([mapOpens]), after a start, and before a
  /// map is cut anew.
  Future<({ChatMap map, MapRead read, Duration took})> mapRead(
    int chatId,
  ) => _mapReadsNext[chatId] ??= _inMapReads(chatId, () async {
    unawaited(_mapReadsNext.remove(chatId));
    _mapReadsBegun[chatId] = mapReadsBegun(chatId) + 1;
    final watch = Stopwatch()..start();
    final (:map, :read) = await _mapOf(
      chatId,
      opens: _mapsOpening.remove(chatId),
    );
    return (map: map, read: read, took: watch.elapsed);
  });

  /// Each chat's map read asked for and not begun yet: who asks for its map
  /// meanwhile gets that one's (S803), which holds all that came until it
  /// begins.
  final _mapReadsNext =
      <int, Future<({ChatMap map, MapRead read, Duration took})>>{};

  /// How many reads of chat [chatId]'s map began since the start: one
  /// that began after its transcript gained lines holds them (S519;
  /// ChatWarming keeps each map as its tail reads).
  int mapReadsBegun(int chatId) => _mapReadsBegun[chatId] ?? 0;

  final _mapReadsBegun = <int, int>{};

  /// Runs [read] after chat [chatId]'s map reads before it, one at a time.
  Future<T> _inMapReads<T>(int chatId, Future<T> Function() read) {
    final before = _mapping[chatId] ?? Future<void>.value();
    final reading = before.then((_) => read());
    final tracked = _mapping[chatId] = reading.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_mapping[chatId], tracked)) _mapping.remove(chatId);
      }),
    );
    return reading;
  }

  Future<({ChatMap map, MapRead read})> _mapOf(
    int chatId, {
    required bool opens,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) {
      return (
        map: ChatMap(first: 0, stretches: [], days: []),
        read: MapRead.kept,
      );
    }
    final rows = await _drawnOf(chatId);
    final bySession = {for (final row in rows) row.sessionId: row};
    final held =
        _maps[chatId] ?? await _keeper.load(chatId, createdAt: chat.createdAt);
    final known = opens || held == null
        ? const <String, WholeLines?>{}
        : held.lines;
    var whole = await _linesFor(rows, known);
    final lines = await _recordedLinesOf(chatId);
    final holds =
        held != null &&
        _stillHolds(held, bySession, whole) &&
        held.leftOut == _leftOutUpTo(chatId, held.cutTo) &&
        _holdsRuns(held, lines) &&
        held.holdsLines(lines);
    Future<({ChatMap map, bool cut})?> cutOn(KeptMap kept) {
      kept.lines = whole;
      _maps[chatId] = kept;
      // One kept before its stretches kept their leads (A171), or its
      // pieces (S598), goes on as it is, its pages read as before, and is
      // cut anew in the background, never awaited.
      if (!kept.hasLeads || !kept.hasPieces) _recutLater(chatId, kept);
      return _extended(
        chat,
        chatId,
        kept,
        rows: _inParts(rows),
        bySession: bySession,
        ends: _endsIn(whole, rows),
        lines: lines,
        writings: {
          for (final MapEntry(key: path, value: lines) in whole.entries)
            path: ?lines?.writing,
        },
      );
    }

    if (holds) {
      if (await cutOn(held) case (:final map, :final cut)) {
        return (map: map, read: cut ? MapRead.extended : MapRead.kept);
      }
    }
    // One cut anew is read from what's there now.
    if (known.isNotEmpty) whole = await _linesOfEach(rows);
    // Cut from nothing, it takes all there is in order.
    final anew = await cutOn(
      KeptMap(fold: ThreadFold(createdAt: chat.createdAt)),
    );
    return (map: anew!.map, read: MapRead.cutAnew);
  }

  /// The chats whose kept map is cut anew in the background (A171), each
  /// with the map it takes the place of, the one being cut first.
  final _recuts = <int, KeptMap>{};

  /// The chats whose map was cut anew, or is: once each.
  final _recutOnce = <int>{};

  var _recutting = false;

  var _closing = false;
  var _closed = false;

  /// Whether nothing more is read, as the server stops ([stopReading]).
  bool get isStopping => _closing;

  /// What each map's cut anew in the background waits for before it
  /// begins (A171): a turn of the event loop, else.
  Future<void> Function()? recutWait;

  /// Cuts chat [chatId]'s map anew in the background (A171), in place of
  /// [old], one kept before its stretches kept their leads: once, one chat
  /// at a time, so a warming over many never piles them up, and never
  /// awaited, so no read waits for it. The new one is cut aside from every
  /// transcript as it is then, and takes [old]'s place once cut, in turn
  /// with the chat's map reads, unless [old] went meanwhile, as a chat
  /// forgotten or a map cut anew for another reason.
  void _recutLater(int chatId, KeptMap old) {
    if (_closing || !_recutOnce.add(chatId)) return;
    _recuts[chatId] = old;
    if (_recutting) return;
    _recutting = true;
    unawaited(_recutEach());
  }

  Future<void> _recutEach() async {
    try {
      while (_recuts.isNotEmpty && !_closing) {
        final MapEntry(key: chatId, value: old) = _recuts.entries.first;
        await (recutWait?.call() ?? Future<void>.delayed(Duration.zero));
        try {
          await _recut(chatId, old);
        } on Object catch (error) {
          _log.couldNot('cut chat $chatId\'s map anew', error);
        }
        _recuts.remove(chatId);
      }
    } finally {
      _recutting = false;
    }
  }

  Future<void> _recut(int chatId, KeptMap old) async {
    final chat = chatOf(chatId);
    if (chat == null || _closing) return;
    final rows = await _drawnOf(chatId);
    final whole = await _linesOfEach(rows);
    final recut = KeptMap(fold: ThreadFold(createdAt: chat.createdAt))
      ..lines = whole;
    await _extended(
      chat,
      chatId,
      recut,
      rows: _inParts(rows),
      bySession: {for (final row in rows) row.sessionId: row},
      ends: _endsIn(whole, rows),
      lines: await _recordedLinesOf(chatId),
      keeps: false,
    );
    Future<void>? written;
    await _inMapReads(chatId, () async {
      if (_closing || !identical(_maps[chatId], old)) return;
      _maps[chatId] = recut;
      _leadless.remove(chatId);
      written = _keeper.keep(chatId, recut);
    });
    await written;
  }

  /// Chat [chatId]'s transcripts [rows], as its pages show them ([_inParts]),
  /// with lines past where [from] says each was read up to, by its session,
  /// oldest first, each part of each read from there to where it ends now: where
  /// its next part starts, or its file's end, [ends] (S648). Each has its place
  /// among [rows], and is one the chat moved past where a newer one has lines
  /// too (S279), whether that one is read with it or after (S945).
  _FilesPast _filesPast(
    int chatId, {
    required List<ChatTranscript> rows,
    required Map<String, int> ends,
    required Map<String, ({String path, int offset})> from,
  }) {
    final shown = <int>[];
    final past = <({TranscriptFile file, int from, int to})>[];
    for (final (index, file) in _partFiles(chatId, rows).indexed) {
      final start = max(file.from, from[file.key]?.offset ?? 0);
      final to = file.to ?? ends[file.key]!;
      if (to <= start) continue;
      shown.add(index);
      past.add((file: file, from: start, to: to));
    }
    return (
      files: [
        for (final (index, (:file, from: start, :to)) in past.indexed)
          TranscriptFile(
            key: file.key,
            path: file.path,
            from: start,
            to: to,
            leftOut: file.leftOut,
            movedPast:
                file.movedPast ||
                past
                    .skip(index + 1)
                    .any((later) => later.file.path != file.path),
            agent: file.agent,
          ),
      ],
      shown: shown,
    );
  }

  /// The oldest [most] bytes of [past], its last transcript to where a line
  /// ends there: none where that line is longer; null where [past] holds no
  /// more than that.
  static Future<_FilesPast?> _firstOf(
    _FilesPast past,
    int most,
    LinesAside aside,
  ) async {
    var left = most;
    for (final (index, file) in past.files.indexed) {
      final length = file.to! - file.from;
      if (length <= left) {
        left -= length;
        continue;
      }
      final to = await aside.startOf(file, file.from + left);
      final files = [
        ...past.files.take(index),
        if (to > file.from) file.startingAt(file.from, end: to),
      ];
      return (files: files, shown: past.shown.sublist(0, files.length));
    }
    return null;
  }

  /// Chat [chatId]'s pages of [past], among its transcripts [rows]. They come
  /// newest first, each with its top: one read for all of them, each line read
  /// and parsed once (S475), each page's look-ahead the lines the one before it
  /// read. As its map cuts them, and as its said file reads them (S649), each
  /// typed note a page reads told [noted] by the page's place among them. Their
  /// lines are read and parsed off the server's loop, by [aside], this read's
  /// own unless given (S945); what a page draws of them stays on it, a turn of
  /// the loop for each. With [writings], which writing of each file its lines
  /// are now, by its path (FileTail.linesOf), its lines are held from this read
  /// to the next one that gives them, which reads only what came since
  /// ([_heldFor]; S803). Read on from the cut of the map [onto], it goes by whose
  /// turn that was there (S941).
  Future<_PagesRead> _pagesOf(
    Chat chat,
    int chatId,
    _FilesPast past, {
    required List<ChatTranscript> rows,
    void Function(int page, ({String text, DateTime at}) note)? noted,
    Map<String, int>? writings,
    KeptMap? onto,
    LinesAside? aside,
  }) async {
    final (:files, :shown) = past;
    final by = aside ?? _linesAsideOf(chat);
    final pages = <_MapPage>[];
    var minItems = 0;
    PagePosition? at = files.isEmpty
        ? null
        : PagePosition(files.length - 1, files.last.to);
    final pass = writings == null
        ? PagesPass()
        : PagesPass(held: await _heldFor(chatId, files, writings, by));
    while (at != null) {
      // What the server was asked meanwhile goes before its next page.
      if (pages.isNotEmpty) await Future<void>.delayed(Duration.zero);
      // A long history's pages are read here one after another: a stop
      // waits for one of them at most (S828).
      if (_closing) throw ReadsOver();
      final top = at;
      final (:pager, :adapterOf) = _pagerOf(
        chat,
        _adaptersOf(chat, pass: pass, aside: by),
      );
      minItems = pager.minItems;
      final page0 = pages.length;
      // Where each item it draws starts, as the map's pieces keep it.
      final places = <String, LinePlace>{};
      // The newest begins where the history's does ([PageStart]; S824).
      final newest = pages.isEmpty;
      final page = await pager.page(
        files,
        before: newest ? null : top,
        newestTo: newest ? files.last.to : null,
        ledgerOf: _ledgerOf(chat),
        pass: pass,
        aside: by,
        adapterOf: adapterOf,
        drawnAt: (key, offset, items) {
          for (final (skip, item) in items.indexed) {
            places[item.id] = (session: key, offset: offset, skip: skip);
          }
        },
        notedAt: noted == null ? null : (note) => noted(page0, note),
      );
      final index = shown[top.index];
      // A page that went on into older transcripts holds the current
      // one's newest items alone: those its read of that one gave, needed
      // only to tell whose its running calls are (S475).
      final ofCurrent = index == rows.length - 1 ? page.ofFirst : 0;
      pages.add((
        row: rows[index],
        shown: index,
        offset: top.offset ?? files[top.index].to!,
        items: page.items,
        current: ofCurrent,
        places: places,
        ended: {
          for (final item in page.items)
            if (_runs(item))
              if (places[item.id] case (
                :final session,
                :final offset,
                skip: _,
              ) when pass.hasEnded(item, key: session, offset: offset))
                item.id,
        },
      ));
      at = page.before;
    }
    if (pass.words case final words?) {
      onto != null && (files.firstOrNull?.from ?? 0) > 0
          ? words.whose.startsFrom(
              noted: onto.noted,
              yours: onto.inYours,
              isNoted: onto.noteJobs.holds,
            )
          : words.whose.transcriptStarts();
      words.told();
    }
    return (
      files: files,
      shown: shown,
      pages: pages,
      minItems: minItems,
      words: pass.words,
    );
  }

  /// What each chat's map hasn't cut of its transcripts, as its reads hold
  /// it from one to the next, by its path (S803).
  final _uncut = <int, Map<String, HeldLines>>{};

  /// The most bytes of a transcript a map's read holds the lines of, or
  /// goes on holding: of more, as a map cut from the start reads, none are
  /// held, and each read goes back to the file.
  static const _mostHeld = 32 * 1024 * 1024;

  /// Chat [chatId]'s lines past where its map is cut, those [files] read,
  /// by their paths, each file's lines of the writing [writings] says:
  /// those its last read held, with what came since read by [aside]; or,
  /// where it held none of them, as a map just loaded, or its file is
  /// another writing now, none yet, which the read then gives it
  /// ([PagesPass]).
  Future<Map<String, HeldLines>> _heldFor(
    int chatId,
    List<TranscriptFile> files,
    Map<String, int> writings,
    LinesAside aside,
  ) async {
    final before = _uncut.remove(chatId) ?? const <String, HeldLines>{};
    final held = <String, HeldLines>{};
    for (final span in _spansOf(files)) {
      final path = span.path;
      final writing = writings[path];
      if (writing == null || span.to! - span.from > _mostHeld) continue;
      if (before[path] case final lines? when _goesOn(lines, span, writing)) {
        lines.letGoTo(span.from);
        await aside.readOn(span, lines, span.to!);
        held[path] = lines;
      } else {
        held[path] = HeldLines(
          agent: span.agent,
          end: span.to!,
          writing: writing,
        );
      }
    }
    return _uncut[chatId] = held;
  }

  /// Each transcript among [files] from the first of its lines they read to the
  /// last: the parts of one (S648) lie in one file, each after the one before
  /// it.
  static Iterable<TranscriptFile> _spansOf(List<TranscriptFile> files) {
    final spans = <String, TranscriptFile>{};
    for (final file in files) {
      final span = spans[file.path];
      spans[file.path] = TranscriptFile(
        key: file.key,
        path: file.path,
        from: min(span?.from ?? file.from, file.from),
        to: max(span?.to ?? file.to!, file.to!),
        agent: file.agent,
      );
    }
    return spans.values;
  }

  /// Whether a read of [span], a transcript's lines of [writing] now, goes on
  /// from [lines], those the read before it held of its file.
  static bool _goesOn(HeldLines lines, TranscriptFile span, int writing) =>
      lines.writing == writing &&
      lines.agent == span.agent &&
      lines.reaches(span.from);

  /// How many bytes of [files] a read of chat [chatId]'s map reads: all but what
  /// the read before it holds, of the writing [writings] says ([_heldFor]).
  int _unread(
    int chatId,
    List<TranscriptFile> files,
    Map<String, int>? writings,
  ) {
    var unread = 0;
    for (final span in _spansOf(files)) {
      final length = span.to! - span.from;
      final writing = writings?[span.path];
      final held = _uncut[chatId]?[span.path];
      unread +=
          held != null &&
              writing != null &&
              length <= _mostHeld &&
              _goesOn(held, span, writing)
          ? max(0, span.to! - held.to)
          : length;
    }
    return unread;
  }

  /// How many of [read]'s pages, the newest first, wait uncut: all of them
  /// until they hold a page's worth of items, else those that still change
  /// ([_unsettled]); of a [long] history, those whose calls its read came by no
  /// end of (S945).
  static int _waits(_PagesRead read, {required bool long}) {
    final items = read.pages.fold(0, (sum, page) => sum + page.items.length);
    return items < read.minItems
        ? read.pages.length
        : _unsettled(read.pages, read.minItems, long: long);
  }

  /// How many of [pages], the newest first, still change: a page whose
  /// call still runs settles only once it ends, as its end may change what
  /// the page draws (a Codex call's line goes as its output comes), and
  /// those above it with it. Only the current transcript's calls can still
  /// end, and one that [_runningHeld] pages' worth of items came after
  /// never will. In a [long] history, more than a part of which waits uncut
  /// ([mapPart]; S945), nor does one whose end its read came by: it's further on
  /// than its page looks ahead, which goes on drawing it as it does.
  static int _unsettled(
    List<_MapPage> pages,
    int minItems, {
    bool long = false,
  }) {
    var uncut = 0;
    var after = 0;
    for (final (index, page) in pages.indexed) {
      for (var at = page.items.length - 1; at >= 0; at--) {
        if (_runs(page.items[at]) &&
            at >= page.items.length - page.current &&
            after < _runningHeld * minItems &&
            !(long && page.ended.contains(page.items[at].id))) {
          uncut = index + 1;
        }
        after++;
      }
    }
    return uncut;
  }

  /// Where each of [files], as [_pagesOf] read them, each one's place
  /// among its rows [shown], is read up to once [cut], the older of its
  /// pages, are taken, and [held], the newer, aren't: each to its end, but
  /// those above the cut, which keep where they were, and the one the cut
  /// stops in, to there; each part of one to its own end (S648), the
  /// newest it reached standing last.
  static Iterable<(TranscriptFile, int)> _cutEnds(
    List<TranscriptFile> files,
    List<int> shown,
    List<_MapPage> cut,
    List<_MapPage> held,
  ) sync* {
    final top = cut.first;
    final topIndex = shown.indexOf(top.shown);
    for (final (index, file) in files.indexed) {
      if (index > topIndex) continue;
      yield (
        file,
        index == topIndex && held.isNotEmpty ? top.offset : file.to!,
      );
    }
  }

  /// Chat [chatId]'s map, [kept] cut on with what its transcripts [rows],
  /// as its pages show them ([_inParts]), ending at [ends] now, gained
  /// since it was cut, and its recorded [lines] among them, kept unless not
  /// [keeps]; and whether any of it was [cut] onto [kept]. A transcript in
  /// parts is cut on in each part as it comes (S648), its cut, by its
  /// session, standing in the newest part it reached. What's long is cut a part
  /// at a time first ([_cutParts]). With [writings], what stays uncut is held
  /// for the next read ([_pagesOf]).
  ///
  /// Null, [kept] left as it was, where a transcript gained what the thread
  /// draws once a newer one was cut into [kept], as a reply that came late
  /// into one the chat moved past (S922): its place is among what's cut
  /// already, which only a cut anew gives it.
  Future<({ChatMap map, bool cut})?> _extended(
    Chat chat,
    int chatId,
    KeptMap kept, {
    required List<ChatTranscript> rows,
    required Map<String, ChatTranscript> bySession,
    required Map<String, int> ends,
    required List<ChatItem> lines,
    Map<String, int>? writings,
    bool keeps = true,
  }) async {
    final inParts = await _cutParts(
      chat,
      chatId,
      kept,
      rows: rows,
      ends: ends,
      lines: lines,
      writings: writings,
      keeps: keeps,
    );
    if (inParts == null) return null;
    final past = _filesPast(chatId, rows: rows, ends: ends, from: kept.cutTo);
    final read = await _pagesOf(
      chat,
      chatId,
      past,
      rows: rows,
      writings: writings,
      onto: kept,
      aside: _unread(chatId, past.files, writings) > mapPart
          ? _linesAsideOf(chat, by: readPartsAside)
          : null,
    );
    if (_cameLate(chatId, kept, read, rows)) return null;
    // Held from the reads before or not: what waits under a long call is cut, and
    // kept, by the first read that has the call's end.
    final uncut = past.files.fold(0, (sum, file) => sum + file.to! - file.from);
    final waits = _waits(read, long: uncut > mapPart);
    final held = read.pages.sublist(0, waits);
    final left = await _cutOn(
      chatId,
      kept,
      read,
      waits: waits,
      rows: rows,
      lines: lines,
      keeps: keeps,
    );
    if (writings != null) {
      for (final file in read.files) {
        if (kept.cutTo[file.key] case final cut?) {
          _uncut[chatId]?[file.path]?.letGoTo(cut.offset);
        }
      }
    }
    final waiting = _waiting(
      kept,
      held,
      left,
      order: rows.reversed.toList(),
      bySession: bySession,
      runs: lines,
      limits: _limitsOf(chatId),
    );
    final stretches = [
      ..._stretchesOf(kept, bySession),
      for (final (stretch, _) in waiting) stretch,
    ];
    final map = ChatMap(
      first: 0,
      stretches: stretches,
      days: [
        ..._daysOf(kept),
        for (final (index, (_, days)) in waiting.indexed)
          for (final day in days)
            MapDay(
              day: day.day,
              stretch: kept.stretches.length + index,
              itemId: day.itemId,
              at: day.at,
            ),
      ],
    );
    return (map: map, cut: inParts || waits < read.pages.length);
  }

  /// Cuts chat [chatId]'s map, [kept], on with the oldest [mapPart] bytes of
  /// what its transcripts [rows] gained since it was cut, and again, while its
  /// read has more than that to read (S945; [_unread], by [writings]). Each part
  /// is kept, unless not [keeps], before the next one is read, so a long history
  /// whose cut a stop ends goes on from its last part, and holds no more than a
  /// part's pages at once.
  ///
  /// A part is cut as if the chat's history ended with it, but its newest page
  /// that holds anything waits for the next one, which tells by its time which
  /// of the chat's recorded [lines] come before it. A part that gives nothing to
  /// cut, as one long line, or a call whose end comes after it, is read again
  /// twice as long, up to all that's left. Where that gives nothing either, as
  /// under a call that still runs, it's read in one go until more of it is cut
  /// ([KeptMap.waitsAt]).
  ///
  /// Whether it cut any onto [kept]; null as [_extended] gives it.
  Future<bool?> _cutParts(
    Chat chat,
    int chatId,
    KeptMap kept, {
    required List<ChatTranscript> rows,
    required Map<String, int> ends,
    required List<ChatItem> lines,
    required Map<String, int>? writings,
    required bool keeps,
  }) async {
    var most = mapPart;
    var cut = false;
    if (kept.waitsAt == kept.stretches.length) return cut;
    while (true) {
      final past = _filesPast(
        chatId,
        rows: rows,
        ends: ends,
        from: kept.cutTo,
      );
      if (_unread(chatId, past.files, writings) <= mapPart) return cut;
      final aside = _linesAsideOf(chat, by: readPartsAside);
      final part = await _firstOf(past, most, aside);
      final read = await _pagesOf(
        chat,
        chatId,
        part ?? past,
        rows: rows,
        onto: kept,
        aside: aside,
      );
      if (_cameLate(chatId, kept, read, rows)) return null;
      final newest = read.pages.indexWhere((page) => page.items.isNotEmpty);
      final waits = max(_waits(read, long: true), newest + 1);
      if (newest < 0 || waits == read.pages.length) {
        if (part == null) {
          kept.waitsAt = kept.stretches.length;
          return cut;
        }
        most *= 2;
        continue;
      }
      await _cutOn(
        chatId,
        kept,
        read,
        waits: waits,
        rows: rows,
        lines: lines,
        keeps: keeps,
      );
      cut = true;
      most = mapPart;
    }
  }

  /// Whether [read] has what the thread draws of a transcript older than the
  /// newest [kept] is cut into, among [rows] (S922).
  bool _cameLate(
    int chatId,
    KeptMap kept,
    _PagesRead read,
    List<ChatTranscript> rows,
  ) {
    final newestCut = _partFiles(
      chatId,
      rows,
    ).lastIndexWhere((file) => _isCutInto(kept, file));
    final behind = {
      for (final (index, file) in read.files.indexed)
        if (read.shown[index] < newestCut) file.key,
    };
    return behind.isNotEmpty &&
        read.pages.any(
          (page) => page.items.any(
            (item) => behind.contains(page.places[item.id]?.session),
          ),
        );
  }

  /// Cuts chat [chatId]'s map, [kept], on with [read]'s pages, but the newest
  /// [waits], which wait, and has it kept unless not [keeps]. Returns those of
  /// its recorded [lines] that wait with them.
  Future<List<ChatItem>> _cutOn(
    int chatId,
    KeptMap kept,
    _PagesRead read, {
    required int waits,
    required List<ChatTranscript> rows,
    required List<ChatItem> lines,
    required bool keeps,
  }) async {
    final unheld = _byTime([
      for (final line in lines)
        if (!kept.recorded.contains(line.id)) line,
    ]);
    final held = read.pages.sublist(0, waits);
    final cut = read.pages.sublist(waits);
    if (cut.isEmpty) return unheld;
    // What's written of it stands until it is.
    if (keeps) await _keeper.written(chatId);
    final left = _cut(
      kept,
      cut,
      unheld,
      order: rows.reversed.toList(),
      newestUntil: held.lastOrNull?.items.firstOrNull?.at,
      runs: lines,
      limits: _limitsOf(chatId),
    );
    for (final (file, offset) in _cutEnds(read.files, read.shown, cut, held)) {
      kept.cutTo[file.key] = (path: file.path, offset: offset);
    }
    kept.leftOut = _leftOutUpTo(chatId, kept.cutTo);
    kept
      ..runs = _runsInto(kept, lines)
      ..tellsLimits = true;
    if (read.words case final words?) {
      final top = cut.first;
      kept
        ..noted = words.isNotedAt(top.row.path, top.offset)
        ..noteJobs.addAll(words.whose.jobs.names);
    }
    // Its read is answered first, and only its next cut waits for the
    // write (S820): one of some megabytes takes seconds on a busy loop.
    if (keeps) unawaited(_keeper.keep(chatId, kept));
    return left;
  }

  /// [kept]'s stretches as its chat's map tells them, the oldest first,
  /// each but the newest made once ([KeptMap.told]).
  static List<MapStretch> _stretchesOf(
    KeptMap kept,
    Map<String, ChatTranscript> bySession,
  ) {
    MapStretch at(int index) {
      final stretch = kept.stretches[index];
      return MapStretch(
        cursor: _stretchCursor(kept, index, bySession),
        from: stretch.from,
        to: stretch.to,
        messages: stretch.messages,
        runs: stretch.runs,
        lines: stretch.lines,
      );
    }

    final of = [
      for (final MapEntry(key: session, value: row) in bySession.entries)
        '$session:${row.id}',
    ].join(',');
    if (kept.toldOf != of) {
      kept
        ..told.clear()
        ..toldOf = of;
    }
    final newest = kept.stretches.length - 1;
    for (var index = kept.told.length; index < newest; index++) {
      kept.told.add(at(index));
    }
    return [...kept.told, if (newest >= 0) at(newest)];
  }

  /// Where [kept]'s days start as its chat's map tells them, the oldest
  /// first, each made once ([KeptMap.toldDays]).
  static List<MapDay> _daysOf(KeptMap kept) {
    for (final day in kept.days.skip(kept.toldDays.length)) {
      kept.toldDays.add(
        MapDay(
          day: day.day,
          stretch: day.stretch,
          itemId: day.itemId,
          at: day.at,
        ),
      );
    }
    return kept.toldDays;
  }

  /// The cursor of [kept]'s stretch [index], whose page ends at its top
  /// (S119): its page's recorded lines end where the next stretch cut
  /// begins; the newest cut's go on, as the newest page's do.
  static String _stretchCursor(
    KeptMap kept,
    int index,
    Map<String, ChatTranscript> bySession,
  ) {
    final stretch = kept.stretches[index];
    return _encode(
      stretch.offset,
      [for (final session in stretch.path) bySession[session]!],
      until: index + 1 < kept.stretches.length
          ? kept.stretches[index + 1].first
          : null,
    );
  }

  /// The stretches of what waits uncut, [held], the newest first, as each
  /// read reads them anew: each page a stretch of its own, the oldest
  /// first, folded on from where [kept]'s newest left off with a copy, the
  /// kept fold left as it is. Each has the cursor at its page's top, but
  /// the newest, which the chat's newest page holds. [left], the recorded
  /// lines the cut stretches didn't take, go to the page that holds their
  /// time; with no page, they are the newest stretch alone. Each comes with
  /// the days that start in it. A lost connection's line among [runs], all
  /// the chat's recorded lines, stands for its tries' lines (S244).
  List<(MapStretch, List<FoldDay>)> _waiting(
    KeptMap kept,
    List<_MapPage> held,
    List<ChatItem> left, {
    required List<ChatTranscript> order,
    required Map<String, ChatTranscript> bySession,
    required LimitsStandFor limits,
    List<ChatItem> runs = const [],
  }) {
    final sessions = [for (final row in order) row.sessionId];
    final fold = kept.fold.copy();
    final waiting = <(MapStretch, List<FoldDay>)>[];
    var lines = left;
    for (var index = held.length - 1; index >= -1; index--) {
      if (index < 0 && held.isNotEmpty) break;
      final page = index >= 0 ? held[index] : null;
      final until = index > 0 ? held[index - 1].items.firstOrNull?.at : null;
      final taken = [
        for (final line in lines)
          if (until == null || line.at.isBefore(until)) line,
      ];
      lines = [
        for (final line in lines)
          if (until != null && !line.at.isBefore(until)) line,
      ];
      final read = page?.items ?? const <ChatItem>[];
      final items = withoutTries(
        taken.isEmpty ? read : _merged(read, taken),
        runs,
        limits: limits,
      );
      if (items.isEmpty) continue;
      final counts = (fold..takeAll(items)).cut();
      waiting.add((
        MapStretch(
          cursor: page == null || index == 0
              ? null
              : _encode(page.offset, [
                  // From its part on (S648): [order] is newest first.
                  for (final session in sessions.sublist(
                    sessions.length - 1 - page.shown,
                  ))
                    bySession[session]!,
                ], until: until),
          from: _oldest(items),
          to: _newest(items),
          messages: counts.messages,
          runs: counts.runs,
          lines: counts.lines,
        ),
        counts.days,
      ));
    }
    return waiting;
  }

  /// How many pages' worth of items, come after a call that still runs,
  /// tell it never ends: its page is cut as it stands then.
  static const _runningHeld = 20;

  /// Whether [item] is a call that still runs.
  static bool _runs(ChatItem item) =>
      item.kind == ChatItemKind.toolCall && item.running;

  /// Cuts [pages], the newest first, each with its top, into [kept]'s
  /// stretches, the oldest first, folded on from where its newest left
  /// off: each holds the [unheld] recorded lines from before the next
  /// page's first item, the newest those from before [newestUntil], or
  /// all of them with none. A page that holds nothing is no stretch. Each
  /// keeps its lead (A171): where its fold leaves the turns at its top,
  /// and the run open there, as its transcript's items' stamps go on from
  /// [kept]'s run (S238).
  /// [order] is the chat's transcripts, newest first, as a read from a
  /// stretch's top goes on through them. A lost connection's line among
  /// [runs], all the chat's recorded lines, stands for its tries' lines
  /// (S244). Returns the recorded lines it left.
  List<ChatItem> _cut(
    KeptMap kept,
    List<_MapPage> pages,
    List<ChatItem> unheld, {
    required List<ChatTranscript> order,
    required LimitsStandFor limits,
    DateTime? newestUntil,
    List<ChatItem> runs = const [],
  }) {
    final sessions = [for (final row in order) row.sessionId];
    var left = unheld;
    final stamps = RunStamper(kept.run);
    for (var index = pages.length - 1; index >= 0; index--) {
      final page = pages[index];
      final until = index > 0
          ? pages[index - 1].items.firstOrNull?.at
          : newestUntil;
      final held = [
        for (final line in left)
          if (until == null || line.at.isBefore(until)) line,
      ];
      left = [
        for (final line in left)
          if (until != null && !line.at.isBefore(until)) line,
      ];
      kept.recorded.addAll([for (final line in held) line.id]);
      final items = withoutTries(
        held.isEmpty ? page.items : _merged(page.items, held),
        runs,
        limits: limits,
      );
      // Its places as a page read stamps them, without the tries a lost
      // connection's line stands for (S244): each one's stamp, and the run
      // open after it.
      final stamped = <String, ({ChatItem item, OpenRun after})>{};
      var running = stamps.run!;
      for (final item in withoutTries(page.items, runs, limits: limits)) {
        stamped[item.id] = (item: stamps.stamp(item), after: stamps.run!);
      }
      if (items.isEmpty) continue;
      // Each piece the thread draws, as it begins (S598).
      for (final item in items) {
        final fold = kept.fold;
        final stand = (
          yours: fold.yours,
          turnEnded: fold.turnEnded,
          start: fold.turnStart,
        );
        final call = item.kind == ChatItemKind.notice ? item.toolCallId : null;
        final named = call != null && fold.madeInYours(call) ? call : null;
        final step = fold.take(item);
        final transcripts = stamped[item.id];
        if (kept.pieces case final pieces?) {
          _takePiece(
            pieces,
            step,
            transcripts?.item ?? item,
            stand: stand,
            run: running,
            place: transcripts == null ? null : page.places[item.id],
            named: named,
            after: (
              yours: fold.yours,
              turnEnded: fold.turnEnded,
              start: fold.turnStart,
            ),
          );
        }
        if (transcripts != null) running = transcripts.after;
      }
      final counts = kept.fold.cut();
      final stretch = kept.stretches.length;
      kept.stretches.add(
        KeptStretch(
          session: page.row.sessionId,
          offset: page.offset,
          // From its part on (S648): [order] is newest first.
          path: sessions.sublist(sessions.length - 1 - page.shown),
          first: page.items.firstOrNull?.at,
          from: _oldest(items),
          to: _newest(items),
          messages: counts.messages,
          runs: counts.runs,
          lines: counts.lines,
          lead: (
            yours: kept.fold.yours,
            turnEnded: kept.fold.turnEnded,
            start: kept.fold.turnStart,
            run: stamps.run!,
          ),
        ),
      );
      kept.days.addAll([
        for (final day in counts.days)
          (day: day.day, stretch: stretch, itemId: day.itemId, at: day.at),
      ]);
    }
    kept.run = stamps.run!;
    return left;
  }

  /// Takes [item], newer than every one [pieces] holds, which the thread
  /// draws as [drawn], into them (S598): a message or a line alone starts a
  /// piece of its own, a run's first line a run, which each line after it
  /// joins, up to a compaction, a piece of its own ([pieceStepOf]); one of Ruddr's own lines that joins a piece otherwise joins it
  /// by its id. [stand] is where the turns stand before it and [after]
  /// after it, [run] the run open before it; [place] where it starts in
  /// the transcripts, null for one of Ruddr's own lines, which the
  /// transcripts' next item gives the pieces it starts; [named], the call
  /// of yours made before it that it names, for a notice.
  static void _takePiece(
    List<KeptPiece> pieces,
    FoldStep drawn,
    ChatItem item, {
    required TurnStand stand,
    required OpenRun run,
    required LinePlace? place,
    required String? named,
    required TurnStand after,
  }) {
    if (place != null) {
      // Ruddr's own pieces before it start where it does.
      for (var at = pieces.length - 1; at >= 0; at--) {
        if (pieces[at].place != null) break;
        pieces[at].place = place;
      }
    }
    KeptPiece pieceOf(PieceKind kind) => KeptPiece(
      kind: kind,
      place: place,
      recorded: isRuddrs(item) ? item.id : null,
      at: item.at,
      lead: (
        yours: stand.yours,
        turnEnded: stand.turnEnded,
        start: stand.start,
        run: run,
      ),
    );
    final step = pieceStepOf(
      drawn,
      item,
      afterAlone: pieces.lastOrNull?.kind == PieceKind.alone,
    );
    switch (step) {
      case FoldStep.bubble:
        pieces.add(pieceOf(PieceKind.message));
      case FoldStep.alone:
        pieces.add(pieceOf(PieceKind.alone));
      case FoldStep.run:
        final piece = pieceOf(PieceKind.run);
        pieces.add(piece);
        _joinRun(piece, item, place: place, stand: stand, after: after);
      case FoldStep.joinsRun:
        if (pieces.lastOrNull case final piece?
            when piece.kind == PieceKind.run) {
          _joinRun(piece, item, place: place, stand: stand, after: after);
        }
      case FoldStep.joinsBubble || FoldStep.none:
        if (isRuddrs(item)) pieces.lastOrNull?.joined.add(item.id);
    }
    if (named != null) pieces.lastOrNull?.calls.add(named);
  }

  /// [item], stamped with its place in its run (S238) unless it is one of
  /// Ruddr's own lines, as [run]'s newest line, which starts at [place],
  /// the turns standing as [stand] before it and [after] after it.
  static void _joinRun(
    KeptPiece run,
    ChatItem item, {
    required LinePlace? place,
    required TurnStand stand,
    required TurnStand after,
  }) {
    if (run.open.isEmpty) {
      run.inner = after;
    } else if (after != run.inner) {
      run.steady = false;
    }
    if (isRuddrs(item) && item.runAt == null) {
      run.ruddrs.add((id: item.id, at: run.places));
    } else {
      if (run.runId == null) {
        run
          ..runId = item.runId
          ..from = item.runAt ?? 0
          ..firstId = item.id;
      }
      run.places += placesOf(item);
    }
    run.open.add((
      place: place,
      recorded: isRuddrs(item) ? item.id : null,
      at: item.at,
      stand: stand,
    ));
    if (run.open.length > runOpenLines) run.open.removeAt(0);
  }

  /// The threads' spans chat [chatId]'s transcripts leave out of it up to
  /// where [cutTo] cuts them (S94), each to there at most, as one text: a
  /// map cut while they were others, as before the threads loaded, is cut
  /// anew. A span that ends past the cut, or not yet, reads the same as it
  /// ends.
  String _leftOutUpTo(
    int chatId,
    Map<String, ({String path, int offset})> cutTo,
  ) {
    final cutAt = {for (final cut in cutTo.values) cut.path: cut.offset};
    final spans = [
      for (final span in threads?.spansOf(chatId) ?? const <ThreadSpan>[])
        if (span.kind != ThreadSpanKind.from)
          if (cutAt[span.path] case final cut? when span.start < cut)
            '${span.path}@${span.start}-'
                '${switch (span.end) {
                  final end? when end < cut => end,
                  _ => cut,
                }}'
                ':${span.kind.name}:${span.threadId}',
    ]..sort();
    return spans.join('\n');
  }

  /// The runs of tries among [lines] that reach into [kept]'s stretches
  /// (S244), from their stop to their end, and the usage limits, which stand
  /// for their own refusals (L689), as one text: a map cut while they were
  /// others, as before a run's record was written or its end, is cut anew.
  /// Without the [limits], as a map kept before they were among them told it
  /// ([KeptMap.tellsLimits]).
  static String _runsInto(
    KeptMap kept,
    List<ChatItem> lines, {
    bool limits = true,
  }) {
    final to = kept.stretches.lastOrNull?.to;
    if (to == null) return '';
    return ([
      for (final line in lines)
        if (line.lostConnection case LostConnectionLine(
          :final since?,
        ) when !since.isAfter(to))
          '${line.id}@${since.toIso8601String()}-'
              '${line.lostConnection?.endedAt?.toIso8601String() ?? ''}'
        else if (limits &&
            line.kind == ChatItemKind.limitReached &&
            !line.at.isAfter(to))
          line.id,
    ]..sort()).join('\n');
  }

  /// Whether the runs and limits among [lines] that reach into [kept]'s
  /// stretches are those it was cut with, by the rules it was kept by.
  static bool _holdsRuns(KeptMap kept, List<ChatItem> lines) =>
      kept.runs == _runsInto(kept, lines) ||
      !kept.tellsLimits && kept.runs == _runsInto(kept, lines, limits: false);

  /// Whether [kept] still holds for a chat whose transcripts are
  /// [bySession], the lines of each [whole] now, by its path: each it was cut
  /// from is still the chat's, at its path, at least as long as it was cut, and
  /// not written anew since, however long (S803).
  static bool _stillHolds(
    KeptMap kept,
    Map<String, ChatTranscript> bySession,
    Map<String, WholeLines?> whole,
  ) {
    for (final MapEntry(key: session, value: cut) in kept.cutTo.entries) {
      final row = bySession[session];
      if (row == null || row.path != cut.path) return false;
      if (!_holdsIn(kept, cut, whole[cut.path])) return false;
    }
    return kept.sessions.every(bySession.containsKey);
  }

  /// Whether [kept] still holds for the transcript it's cut in at [cut], whose
  /// lines are [now].
  static bool _holdsIn(
    KeptMap kept,
    ({String path, int offset}) cut,
    WholeLines? now,
  ) {
    if ((now?.to ?? 0) < cut.offset) return false;
    final was = kept.lines[cut.path]?.writing;
    return was == null || (now?.writing ?? was) == was;
  }

  /// Whether [map] is cut into [file], a transcript or a part of one.
  static bool _isCutInto(KeptMap map, TranscriptFile file) =>
      switch (map.cutTo[file.key]) {
        final cut? => file.from == 0 || cut.offset > file.from,
        null => false,
      };

  /// Whether chat [chatId]'s [map] still holds for the transcripts of
  /// [sessions], those a page crosses by it, each looked at now (S922): its
  /// reads for a line look at none of them. Where one is gone or was written
  /// anew, the chat's map is read whole again first, and who asks begins again
  /// from that one.
  Future<bool> _holdsAcross(
    int chatId,
    KeptMap map,
    Iterable<String> sessions,
  ) async {
    final cuts = [for (final session in sessions.toSet()) ?map.cutTo[session]];
    final now = await Future.wait([
      for (final cut in cuts) FileTail.linesOf(cut.path),
    ]);
    if (cuts.indexed.every((each) => _holdsIn(map, each.$2, now[each.$1]))) {
      return true;
    }
    if (identical(_maps[chatId], map)) await this.map(chatId);
    return false;
  }

  /// Where the last whole line of the transcript at [path] ends now; 0
  /// for one that isn't there.
  static Future<int> _lineEndOf(String path) async =>
      await FileTail.wholeToOf(path) ?? 0;

  /// The whole lines of each of [rows]' transcripts now, by its path
  /// ([FileTail.linesOf]), all asked for at once (S808): one after another,
  /// a chat of ten sessions waited for the server's loop ten times over.
  static Future<Map<String, WholeLines?>> _linesOfEach(
    List<ChatTranscript> rows,
  ) async {
    final lines = await Future.wait([
      for (final row in rows) FileTail.linesOf(row.path),
    ]);
    return {
      for (final (index, row) in rows.indexed) row.path: lines[index],
    };
  }

  /// [_linesOfEach] for a line of the chat's agent (S922): as [known], what its
  /// map's last read found, has them, but for the transcripts a line may have
  /// come into since, which are looked at: its newest, the one that was then,
  /// whose last lines may have come after that read and before the chat moved
  /// on, and each that [known] doesn't have.
  static Future<Map<String, WholeLines?>> _linesFor(
    List<ChatTranscript> rows,
    Map<String, WholeLines?> known,
  ) async {
    final written = {rows.lastOrNull?.path, known.keys.lastOrNull};
    final looked = await _linesOfEach([
      for (final row in rows)
        if (written.contains(row.path) || !known.containsKey(row.path)) row,
    ]);
    return {
      for (final row in rows)
        row.path: looked.containsKey(row.path)
            ? looked[row.path]
            : known[row.path],
    };
  }

  /// Where the last whole line of each of [rows]' transcripts ends now, by
  /// its session, as [_lineEndOf] tells one's.
  static Future<Map<String, int>> _endsOf(List<ChatTranscript> rows) async =>
      _endsIn(await _linesOfEach(rows), rows);

  /// Where each of [rows]' transcripts ends, by its session, as [whole] has its
  /// lines, by its path; 0 for one that isn't there.
  static Map<String, int> _endsIn(
    Map<String, WholeLines?> whole,
    List<ChatTranscript> rows,
  ) => {
    for (final row in rows) row.sessionId: whole[row.path]?.to ?? 0,
  };

  static DateTime _oldest(List<ChatItem> items) =>
      items.map((item) => item.at).reduce((a, b) => b.isBefore(a) ? b : a);

  static DateTime _newest(List<ChatItem> items) =>
      items.map((item) => item.at).reduce((a, b) => b.isAfter(a) ? b : a);

  /// Chat [chatId]'s transcripts [rows], in their order, as its pages and
  /// its row read them: each leaving out its threads' messages and turns,
  /// which are theirs alone (S94), but what a turn leaves to the chat, as
  /// another agent's message; the message a thread started from stays.
  /// Each but the chat's [current] transcript, when given, is one it moved
  /// past (S279), as a cursor that left the newer ones behind reads them.
  /// Each is read by the agent that wrote it (S648), and each whole, its
  /// parts together ([ChatTranscript.parts]), as what reads a session reads
  /// it: its pages and its row read its parts each in its place
  /// ([_partFiles]).
  List<TranscriptFile> chatFiles(
    int chatId,
    List<ChatTranscript> rows, {
    ChatTranscript? current,
  }) {
    final spans = <String, List<ThreadSpan>>{};
    for (final span in threads?.spansOf(chatId) ?? const <ThreadSpan>[]) {
      if (span.kind != ThreadSpanKind.from) {
        (spans[span.path] ??= []).add(span);
      }
    }
    final agent = chatOf(chatId)?.agentKind;
    return [
      for (final row in rows)
        TranscriptFile(
          key: row.sessionId,
          path: row.path,
          movedPast: current != null && row.id != current.id,
          leftOut: [
            for (final span in spans[row.path] ?? const <ThreadSpan>[])
              _leftOut(span),
          ],
          agent: agent == null ? row.agent : row.writtenBy(agent),
        ),
    ];
  }

  /// [rows], chat transcripts in their order, as the chat's pages show
  /// them (S648): each part of a row's shown in its place among them by its
  /// time ([TranscriptWriter.shownParts]), the row once for each, so a session that
  /// went on after another transcript comes before that one and again
  /// after it. A row of no parts comes once, in its place by its own time,
  /// as before.
  static List<ChatTranscript> _inParts(List<ChatTranscript> rows) {
    if (!rows.any((row) => row.shownParts.length > 1)) return rows;
    return [
      for (final stretch in stretchesOf(rows, partsOf: (row) => row.shownParts))
        stretch.row,
    ];
  }

  /// Chat [chatId]'s transcripts [rows] as [chatFiles] gives them, but each
  /// part of each in its place among them ([_partFiles]): what its row reads
  /// back, the newest last (S674).
  List<TranscriptFile> partFiles(int chatId, List<ChatTranscript> rows) =>
      _partFiles(chatId, _inParts(rows));

  /// Chat [chatId]'s transcripts [shown], in the order its pages show them
  /// ([_inParts]), each as [chatFiles] reads it, but each a part of its row
  /// by how many times the row came before it (S648): the first its first
  /// part, from its file's start, each next one its next, each to where the
  /// part after it starts, the last to its file's end; a row of no parts
  /// whole. Of [current], the chat's current transcript, its last part
  /// alone is one the chat didn't move past (S279).
  List<TranscriptFile> _partFiles(
    int chatId,
    List<ChatTranscript> shown, {
    ChatTranscript? current,
  }) {
    final whole = chatFiles(chatId, shown, current: current);
    final seen = <int, int>{};
    return [
      for (final (index, row) in shown.indexed)
        _partOf(
          whole[index],
          row,
          seen[row.id!] = (seen[row.id!] ?? -1) + 1,
          current: current,
        ),
    ];
  }

  /// [file], [row]'s whole, as its part [part] (S648; [_partFiles]).
  static TranscriptFile _partOf(
    TranscriptFile file,
    ChatTranscript row,
    int part, {
    ChatTranscript? current,
  }) {
    final parts = row.shownParts;
    if (parts.length < 2) return file;
    final last = part >= parts.length - 1;
    return TranscriptFile(
      key: file.key,
      path: file.path,
      from: parts[min(part, parts.length - 1)].from,
      to: last ? null : parts[part + 1].from,
      leftOut: file.leftOut,
      movedPast: current != null && !(row.id == current.id && last),
      agent: file.agent,
    );
  }

  /// The index of the one of [files] whose lines hold the line that starts
  /// at [offset] in [session]'s transcript: of a session in parts, the part
  /// it falls in (S648); -1 for none.
  static int _fileHolding(
    List<TranscriptFile> files,
    String session,
    int offset,
  ) => files.indexWhere(
    (file) =>
        file.key == session &&
        offset >= file.from &&
        (file.to == null || offset < file.to!),
  );

  /// The index of the one of [files] a read back from [offset] in
  /// [session]'s transcript reads first, as a page's top there: of a
  /// session in parts, the part whose lines end there or past it (S648);
  /// -1 for none.
  static int _fileAbove(
    List<TranscriptFile> files,
    String session,
    int offset,
  ) => files.indexWhere(
    (file) =>
        file.key == session &&
        (offset > file.from || file.from == 0) &&
        (file.to == null || offset <= file.to!),
  );

  /// [span] as a page leaves it out: its lines, its run's thread for a
  /// turn.
  static ({int start, int? end, int? run}) _leftOut(ThreadSpan span) => (
    start: span.start,
    end: span.end,
    run: span.kind == ThreadSpanKind.turn ? span.threadId : null,
  );

  /// The page of chat [chatId]'s thread [threadId] ending at the cursor
  /// [before], or its newest (S94), as [page] reads the chat's: the lines
  /// of its spans in their order, each item marked with it, the other
  /// threads' messages among them left out, and its [recorded] lines, its
  /// agent's messages through `ruddr thread` and its chat's lines of the
  /// turns it ran (S549), among them by time, one under an item's id in
  /// that item's place. Of its chat's runs of tries of a lost connection or
  /// capacity, [runs], those whose tries the page holds are its too, as
  /// its chat's pages take them (S244, S549): each its line, in place of
  /// what its tries drew, the agent's error and Ruddr's resume, which the
  /// page leaves out. Of its chat's limits no thread was recorded for,
  /// [unplaced], as one kept before a limit's thread was (S549), each whose
  /// line's item the page holds is its too: its line in that item's place,
  /// and the lines of its wait, its switch and its answer after it, those
  /// before its agent's first words after it on the page. What was said in it
  /// that only the chat's record holds (S805) is in its place too, the message
  /// it [startedOn] among them.
  ///
  /// Throws [FormatException] for a cursor this server did not make.
  Future<ChatPage> threadPage(
    int chatId,
    int threadId, {
    String? startedOn,
    List<ChatItem> recorded = const [],
    List<ChatItem> runs = const [],
    List<({ChatItem limit, List<ChatItem> after})> unplaced = const [],
    String? before,
  }) async => _outPage(
    chatId,
    await _threadPage(
      chatId,
      threadId,
      recorded: [
        ...recorded,
        for (final line in await _recordOf(chatId))
          if (isSaid(line) &&
              (line.threadId == threadId || line.id == startedOn))
            line.copyWith(threadId: threadId),
      ],
      runs: runs,
      unplaced: unplaced,
      before: before,
    ),
  );

  Future<ChatPage> _threadPage(
    int chatId,
    int threadId, {
    List<ChatItem> recorded = const [],
    List<ChatItem> runs = const [],
    List<({ChatItem limit, List<ChatItem> after})> unplaced = const [],
    String? before,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return ChatPage(items: [], before: null);
    final rows = await _drawnOf(chatId);
    final byPath = {for (final row in rows) row.path: row};
    final current = rows.lastOrNull;
    final all = threads?.spansOf(chatId) ?? const <ThreadSpan>[];
    final spans = [
      for (final span in all)
        if (span.threadId == threadId && byPath.containsKey(span.path)) span,
    ]..sort(_spanOrder);
    // Each span is a file of its own, its lines alone; a turn's as its run
    // routes them. One in a transcript the chat moved past ran its calls to
    // their ends, as the chat's pages read it (S279).
    final files = [
      for (final span in spans)
        TranscriptFile(
          key: byPath[span.path]!.sessionId,
          path: span.path,
          from: span.start,
          to: span.end,
          thread: threadId,
          routed: span.kind == ThreadSpanKind.turn,
          movedPast: byPath[span.path]!.id != current?.id,
          leftOut: [
            for (final other in all)
              if (other.threadId != threadId &&
                  other.path == span.path &&
                  other.kind != ThreadSpanKind.from)
                _leftOut(other),
          ],
          // Read by the agent that wrote it (S648).
          agent: byPath[span.path]!.writtenBy(chat.agentKind),
        ),
    ];
    final cursor = before == null
        ? null
        : _decodeThread(before, threadId, files.length);
    final aside = _linesAsideOf(chat);
    final (:pager, :adapterOf) = _pagerOf(
      chat,
      _adaptersOf(chat, aside: aside),
    );
    final TranscriptPage page = files.isEmpty
        ? (
            items: const <ChatItem>[],
            before: null,
            ofFirst: 0,
            start: null,
            words: null,
          )
        : await pager.page(
            files,
            before: cursor == null
                ? null
                : PagePosition(cursor.index, cursor.offset),
            ledgerOf: _ledgerOf(chat),
            aside: aside,
            adapterOf: adapterOf,
          );
    final from = page.before == null
        ? null
        : page.items.firstOrNull?.at ?? cursor?.until;
    final until = cursor?.until;
    // The runs of tries whose tries it holds are its own (S549): each
    // line stands in its thread for what they drew, as in its chat.
    final ownRuns = [
      for (final run in runs)
        if (page.items.any((item) => standsFor(run, item)))
          run.copyWith(threadId: threadId),
    ];
    // A limit no thread was recorded for, whose line's item it holds, is
    // its own, and so is what followed it until its agent's first words
    // after it, which went on with its turn (S549): a switch you made
    // later, as a pick's once it has room, is the chat's.
    final placed = <ChatItem>[];
    for (final (:limit, :after) in unplaced) {
      final at = page.items.indexWhere((item) => item.id == limit.id);
      if (at < 0) continue;
      final answeredAt = page.items
          .skip(at + 1)
          .where(isAgentWords)
          .firstOrNull
          ?.at;
      placed.addAll([
        for (final line in [limit, ...after])
          if (identical(line, limit) ||
              answeredAt == null ||
              line.at.isBefore(answeredAt))
            line.copyWith(threadId: threadId),
      ]);
    }
    final inRange = _byTime([
      for (final line in [...recorded, ...ownRuns, ...placed])
        if ((from == null || !line.at.isBefore(from)) &&
            (until == null || line.at.isBefore(until)))
          line,
    ]);
    final read = [
      for (final item in withoutTries(page.items, [
        ...recorded,
        ...runs,
        ...placed,
      ], limits: _limitsOf(chatId)))
        item.threadId == null ? item.copyWith(threadId: threadId) : item,
    ];
    final items = inRange.isEmpty ? read : _merged(read, inRange);
    // A thread's own items are no chat's runs: its page tells none (S238).
    final lead = switch (page.before) {
      null => (
        lead: LeadReader(items, createdAt: chat.createdAt).atStart(),
        turn: null,
      ),
      final next => await _leadBefore(
        chat,
        files,
        next,
        items,
        told: cursor?.turn,
        lines: _byTime([
          for (final line in [...recorded, ...runs])
            if (from != null && line.at.isBefore(from)) line,
        ]),
      ),
    };
    return ChatPage(
      items: items,
      lead: lead.lead,
      before: switch (page.before) {
        final PagePosition next => _encodeThread(
          threadId,
          next,
          until: from,
          turn: lead.turn,
        ),
        null => null,
      },
    );
  }

  /// Whether [item], the chat's own or a thread's, is the line of a message
  /// of yours that a read before [told], by its id, from the record alone,
  /// before that line came (S752, S805).
  bool isTold(ChatItem item, Set<String> told) =>
      switch (withSendId?.call(item)?.sendId) {
        final sendId? => told.contains(SendOnce.unseenItem(sendId)),
        null => false,
      };

  /// Spans in the order their lines came.
  static int _spanOrder(ThreadSpan a, ThreadSpan b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.start.compareTo(b.start);
  }

  /// Chat [chatId]'s message [itemId], whatever it's kept in (S94: the message
  /// a thread starts from): the item that draws it now, when it was said, and
  /// its line in the chat's transcripts ([_lineOf]), none for one that only
  /// the record holds (S805). One whose line came since it was drawn from the
  /// record (S752) is that line's. Null when it isn't found.
  Future<ChatMessageAt?> messageAt(int chatId, String itemId) async {
    for (final line in await _recordedLinesOf(chatId)) {
      if (line.id == itemId && isSaid(line)) {
        return (itemId: itemId, at: line.at, line: null);
      }
    }
    final drawn = await drawnNow?.call(itemId) ?? itemId;
    return switch (await _lineOf(chatId, drawn)) {
      (:final path, :final start, :final end, :final at) => (
        itemId: drawn,
        at: at,
        line: (path: path, start: start, end: end),
      ),
      null => null,
    };
  }

  /// Chat [chatId]'s message [itemId] whole, wherever it's kept
  /// ([messageAt]): what only the record holds as it's recorded (S805), any
  /// other from its line, as [item] reads it. Null when it isn't found.
  Future<ChatItem?> message(int chatId, String itemId) async {
    final found = await messageAt(chatId, itemId);
    if (found == null) return null;
    if (found.line case (:final path, :final start, end: _)) {
      return item(chatId, wholeAtOf(path, start, found.itemId));
    }
    final kept = (await _recordedLinesOf(
      chatId,
    )).where((line) => line.id == found.itemId).firstOrNull;
    return switch ((kept, withSendId)) {
      (final kept?, final shown?) => shown(kept),
      _ => kept,
    };
  }

  /// Where chat [chatId]'s item [itemId] lies in its transcripts: its line,
  /// from its start to the next line's, sought back from their end, the newest
  /// first, as far as [maxScan] bytes; null when it isn't found by then.
  Future<({String path, int start, int end, DateTime at})?> _lineOf(
    int chatId,
    String itemId, {
    int maxScan = 64 * 1024 * 1024,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null || itemId.isEmpty) return null;
    final budget = ReadBudget(maxScan);
    final adapters = eachOnce(agentAdapter);
    for (final row in (await transcriptsOf(chatId)).reversed) {
      if (budget.spent) break;
      // Each read by the agent that wrote it (S648).
      final adapter = adapters(row.writtenBy(chat.agentKind));
      final mark = adapter.lineMarkOf(itemId);
      final source = transcriptAt(row.path);
      if (!await source.exists()) continue;
      final raf = await source.open();
      try {
        final end = await FileTail.wholeToOf(row.path, budget: budget) ?? 0;
        await for (final (:offset, :text) in linesBefore(
          raf,
          end,
          budget: budget,
        )) {
          // What its line holds of its id (TranscriptAdapter.lineMarkOf):
          // Claude's uuid, Codex's item's id, Antigravity's step's time.
          if (text == null || !text.contains(mark)) continue;
          if (adapter.parse(text) case ItemEntry(
            :final item,
            :final after,
          ) when item.id == itemId || after.any((each) => each.id == itemId)) {
            return (
              path: row.path,
              start: offset,
              end: offset + utf8.encode(text).length + 1,
              at: item.at,
            );
          }
        }
      } finally {
        await raf.close();
      }
    }
    return null;
  }

  /// What the run of chat [chatId]'s thread that starts at [start] in the
  /// transcript at [path] holds, read on from there as its tail reads one
  /// ([ThreadRouting]) (S94: a run whose lines came while the server was
  /// away): where it ends, at its turn's end or at your next message, null
  /// while it goes on or once [maxScan] bytes are read; when its agent's
  /// latest words in it came, null for none; and whether it was read
  /// [whole], to its end or to its transcript's, before [maxScan] bytes
  /// ran out. Null when no run of a thread starts there: your message
  /// tagged with it, or Ruddr's resume going on with thread [threadId]'s
  /// run a failure's end cut short (S549; ThreadRouting).
  Future<
    ({
      int? end,
      ({DateTime at, TranscriptPlace place})? words,
      bool whole,
    })?
  >
  runOf(
    int chatId,
    String path,
    int start, {
    required int threadId,
    int maxScan = 64 * 1024 * 1024,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    final source = transcriptAt(path);
    if (!await source.exists()) return null;
    // Read by the agent that wrote it (S648).
    final adapter = _adapterOf(chat, agent: await _agentAt(chat, path));
    final hints = adapter.queueHints;
    final routing = ThreadRouting((
      threadId: threadId,
      start: start,
      at: DateTime.utc(0),
    ));
    ({DateTime at, TranscriptPlace place})? words;
    // Where each message that starts a turn stands.
    final begun = <int>[];
    final budget = ReadBudget(maxScan);
    final raf = await source.open();
    try {
      await for (final (:offset, :text) in linesFrom(
        raf,
        start,
        budget: budget,
      )) {
        if (text == null) continue;
        // Its first line is your message that started it; of the rest,
        // only what may end it or answer in it is read, never a call's
        // output.
        if (offset > start &&
            !hints.any(text.contains) &&
            !adapter.mayTellAnswer(text)) {
          continue;
        }
        final entry = adapter.parse(text);
        if (turnStartOf(entry) != null) begun.add(offset);
        switch (entry) {
          case ItemEntry(:final item, :final startsTurn):
            final step = routing.take(item, offset, startsTurn: startsTurn);
            if (offset == start) {
              if (step.opens != ThreadSpanKind.turn) return null;
            } else if (step.ended != null) {
              return (
                end: step.endsWithIt
                    ? offset + utf8.encode(text).length + 1
                    : offset,
                words: words,
                whole: true,
              );
            } else if (isAgentWords(item) &&
                step.threadId != null &&
                step.threadId == routing.run?.threadId) {
              words = (at: item.at, place: TranscriptPlace(path, offset));
            }
          case TurnAborted() when offset > start:
            return (end: offset, words: words, whole: true);
          default:
            if (offset == start) return null;
        }
        // An earlier turn's end, read late: the run's, unless it goes on
        // (S873).
        if (lateEndIn(entry) case TurnFinished(:final before)
            when begun.isNotEmpty &&
                routing.endedAt(lateEndAt(begun, before)) != null) {
          return (end: offset, words: words, whole: true);
        }
        // Its turn's end, after what its line draws (S259): the run ends
        // with a line whose item it holds.
        if (offset > start && turnEndIn(entry) != null) {
          return (
            end: entry is ItemEntry
                ? offset + utf8.encode(text).length + 1
                : offset,
            words: words,
            whole: true,
          );
        }
      }
    } finally {
      await raf.close();
    }
    return (end: null, words: words, whole: !budget.spent);
  }

  /// What the app's thread holds as it reaches the first of [items], [chat]'s
  /// page that ends at [before] in [files] (S74; [LeadReader]), read from the
  /// items before it, the recorded [lines] older than the page among them by
  /// time, oldest first. Null when it stops as a page does, once it has
  /// scanned the most a page scans (§9.2), before they tell it.
  ///
  /// With the page's [transcript], its items as its transcripts gave them,
  /// also the run open there (S238; [RunReader]), read from the
  /// transcripts' items alone, untold when only the run's bound lies
  /// further back; the run open where the newer page begins, [runAfter],
  /// tells it while the page holds no bound. With none, as a thread's
  /// page, it tells no run.
  ///
  /// Also the [turn] that page's lead is in, which the next older page
  /// takes from its cursor, read here or [told] by the newer page's: the
  /// newer page's holds while this page doesn't hold the item that started
  /// it.
  Future<({ChatPageLead? lead, _Told? turn})> _leadBefore(
    Chat chat,
    List<TranscriptFile> files,
    PagePosition before,
    List<ChatItem> items, {
    required _Told? told,
    required List<ChatItem> lines,
    List<ChatItem>? transcript,
    OpenRun? runAfter,
  }) async {
    final held =
        told != null &&
        (told.start == null || !items.any((item) => item.id == told.start));
    final reader = _LeadRead(
      items,
      transcript: transcript,
      createdAt: chat.createdAt,
      yours: held ? told.yours : null,
      runAfter: runAfter,
    );
    var next = lines.length - 1;
    // A recorded line comes after the items of its time, as on a page; it
    // tells where the turns stand, never a run.
    void takeLinesFrom(DateTime? at) {
      while (next >= 0 && (at == null || !lines[next].at.isBefore(at))) {
        reader.takeTurns(lines[next--]);
      }
    }

    final aside = _linesAsideOf(chat);
    final (:pager, :adapterOf) = _pagerOf(
      chat,
      _withoutLimitNoticesOf(chat.id!, aside),
    );
    final read = await pager.readOn(
      files,
      before,
      ledgerOf: _ledgerOf(chat),
      adapterOf: adapterOf,
      aside: aside,
      (read) {
        // As its pages draw them, its tries' lines left out (S244).
        for (final item in withoutTries(
          read,
          lines,
          limits: _limitsOf(chat.id!),
        ).reversed) {
          takeLinesFrom(item.at);
          reader
            ..takeTurns(item)
            ..takeRun(item);
          if (reader.told) return true;
        }
        return false;
      },
    );
    final ChatPageLead? lead;
    if (read == ReadOn.atStart && !reader.told) {
      takeLinesFrom(null);
      lead = reader.atStart();
    } else {
      lead = reader.lead;
    }
    return (
      lead: lead,
      turn: held
          ? told
          : switch (reader.turn) {
              (:final yours, :final start) => (yours: yours, start: start?.id),
              null => null,
            },
    );
  }

  /// [lines], oldest first; those of one time in the order they came.
  static List<ChatItem> _byTime(List<ChatItem> lines) {
    final ordered = lines.indexed.toList()
      ..sort((a, b) {
        final byTime = a.$2.at.compareTo(b.$2.at);
        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });
    return [for (final (_, line) in ordered) line];
  }

  /// [items] with [recorded] among them by time, each after the items of
  /// its time; one under an item's id takes that item's place, as a usage
  /// limit's line takes Claude's own line of it (S204), as the app's
  /// thread replaces an item by its id.
  static List<ChatItem> _merged(List<ChatItem> items, List<ChatItem> recorded) {
    final standsFor = {for (final line in recorded) line.id};
    final merged = <ChatItem>[];
    var next = 0;
    for (final item in items) {
      while (next < recorded.length && recorded[next].at.isBefore(item.at)) {
        merged.add(recorded[next++]);
      }
      if (!standsFor.contains(item.id)) merged.add(item);
    }
    return merged..addAll(recorded.skip(next));
  }

  /// Each agent's adapter, as [_withoutLimitNotices] makes it for chat
  /// [chatId], for one read of its transcripts (S648; [eachOnce]), made
  /// [aside].
  AdapterOf _withoutLimitNoticesOf(int chatId, LinesAside aside) => eachOnce(
    (agent) => _withoutLimitNotices(aside.over(agentAdapter(agent)), chatId),
  );

  /// [inner], chat [chatId]'s reader, drawing nothing of a notice its agent
  /// wrote after a usage limit's own line (S549; [_WithoutLimitNotices]).
  _WithoutLimitNotices _withoutLimitNotices(
    TranscriptAdapter inner,
    int chatId,
  ) => _WithoutLimitNotices(inner, limitLines?.call(chatId) ?? const {});

  /// [chat]'s agent's adapter, its messages from other agents naming their
  /// sender's chat, its team lines naming their member's chat (§20), and
  /// your messages showing their images (S72); with [agent], that agent's,
  /// for a transcript of the chat's it wrote (S648). A tail's, with its
  /// [resends], sends a team line again when its call's output comes.
  TranscriptAdapter _adapterOf(
    Chat chat, {
    _Resends? resends,
    PagesPass? pass,
    LinesAside? aside,
    AgentKind? agent,
  }) => _readerOf(
    chat,
    resends: resends,
    pass: pass,
    aside: aside,
    agent: agent,
  ).adapter;

  /// The agent that wrote [chat]'s transcript at [path] (S648): the one its
  /// row names, else its chat's, as for a row from before rows named theirs,
  /// or a path none of its rows holds.
  Future<AgentKind> _agentAt(Chat chat, String path) async {
    final rows = await _load(chat.id!);
    for (final row in rows.values) {
      if (row.path == path) return row.writtenBy(chat.agentKind);
    }
    return chat.agentKind;
  }

  /// A pager of [chat]'s transcripts, as [_pager] makes it of [adapters]'
  /// adapter of its agent, and the adapter it reads each agent's by (S648):
  /// the pager's own for its chat's agent, as the pager holds it, each
  /// other agent's [adapters]'.
  ({TranscriptPager pager, AdapterOf adapterOf}) _pagerOf(
    Chat chat,
    AdapterOf adapters,
  ) {
    final pager = _pager(adapters(chat.agentKind));
    return (
      pager: pager,
      adapterOf: (agent) =>
          agent == chat.agentKind ? pager.adapter : adapters(agent),
    );
  }

  /// [chat]'s adapter of each agent, as [_adapterOf] makes it, for one read
  /// of its transcripts (S648; [eachOnce]): each read by the agent's that
  /// wrote it.
  AdapterOf _adaptersOf(Chat chat, {PagesPass? pass, LinesAside? aside}) =>
      eachOnce(
        (agent) => _adapterOf(chat, pass: pass, aside: aside, agent: agent),
      );

  /// What the row of a chat of [kind]'s shows of [files] ([summarize]), each
  /// read by the agent that wrote it, off the server's loop (S840); and its
  /// title, where the read back didn't reach it, as one a long turn followed:
  /// the last that the start of the transcript it stopped in tells (S197), with
  /// [titled].
  Future<({TranscriptSummary summary, String? title})> summaryOf(
    AgentKind kind,
    List<TranscriptFile> files, {
    DateTime? answersReadTo,
    bool titled = true,
    bool windowApart = false,
    String? session,
    Map<String, int> floors = const {},
  }) => readRowsAside(
    _summarized(
      kind,
      files,
      folders: {
        for (final each in {kind, for (final file in files) ?file.agent})
          each: foldersOf(each),
      },
      answersReadTo: answersReadTo,
      titled: titled,
      windowApart: windowApart,
      session: session,
      floors: floors,
    ),
  );

  static Future<({TranscriptSummary summary, String? title})> Function()
  _summarized(
    AgentKind kind,
    List<TranscriptFile> files, {
    required Map<AgentKind, AgentFolders> folders,
    required DateTime? answersReadTo,
    required bool titled,
    required bool windowApart,
    required String? session,
    required Map<String, int> floors,
  }) => () async {
    final adapterOf = eachOnce(
      (agent) => adapterFor(
        agent,
        home: folders[agent]?.home,
        logins: folders[agent]?.logins,
      ),
    );
    final adapter = adapterOf(kind);
    final summary = await summarize(
      files,
      adapter,
      adapterOf: adapterOf,
      answersReadTo: answersReadTo,
      titled: titled,
      windowApart: windowApart,
      session: session,
      floors: floors,
    );
    return (
      summary: summary,
      title: switch ((summary.title, summary.stoppedIn)) {
        (final title?, _) => title,
        (null, final stopped?) when titled => await titleAtStart(
          transcriptAt(stopped),
          files
              .firstWhere((file) => file.path == stopped)
              .readBy(adapter, adapterOf),
        ),
        _ => null,
      },
    );
  };

  /// What reads the lines of [chat]'s transcripts for one ask off the
  /// server's loop (S808), [by] what's given, else [readAside], each parsed as
  /// [agentAdapter] would here.
  LinesAside _linesAsideOf(
    Chat chat, {
    AgentKind? agent,
    ReadAside? by,
  }) => LinesAside(by ?? readAside, (written) {
    final kind = written ?? agent ?? chat.agentKind;
    return _madeThere(kind, homes[kind], loginsOf?.call(kind));
  });

  static MakesAdapter _madeThere(
    AgentKind kind,
    String? home,
    String? logins, {
    bool ofSubagent = false,
    int? ownFrom,
  }) =>
      ({OnUnread? unread}) => adapterFor(
        kind,
        home: home,
        logins: logins,
        unread: unread,
        ofSubagent: ofSubagent,
        ownFrom: ownFrom,
      );

  /// [chat]'s reader, a tail's with [resends], and what finds its queued
  /// messages' images, when the server keeps them; one that reads tools'
  /// texts whole with [wholeToolText]; one that reads the lines a [pass]
  /// holds as it parsed them, once (S475; [PagesPass.over]), or those read
  /// [aside] as they came (S808; [LinesAside.over]). Its agent's,
  /// or [agent]'s, for a transcript of the chat's that agent wrote (S648),
  /// each line as [own] reads it, for one read elsewhere (S758).
  ({TranscriptAdapter adapter, QueuedImages? queuedImages}) _readerOf(
    Chat chat, {
    _Resends? resends,
    bool wholeToolText = false,
    PagesPass? pass,
    LinesAside? aside,
    AgentKind? agent,
    TranscriptAdapter? own,
  }) {
    final kind = agent ?? chat.agentKind;
    own ??= agentAdapter(kind, wholeToolText: wholeToolText);
    own = aside?.over(own) ?? own;
    final read = _withoutLimitNotices(pass?.over(own) ?? own, chat.id!);
    final withImages = switch (images) {
      final images? => _WithImages(
        read,
        chat.id!,
        images,
        program: programOf(kind),
        live: resends != null,
      ),
      null => null,
    };
    TranscriptAdapter adapter = _WithCompactions(
      withImages ?? read,
      chat.id!,
      compactionLine,
      live: resends != null,
      marksTrigger: programOf(kind)?.marksCompactionTrigger ?? true,
    );
    if (teamTarget case final target?) {
      final chatId = chat.id!;
      adapter = _WithTeamTargets(
        adapter,
        chatId,
        target,
        () => _awaitingOf(chatId),
        resends: resends,
        answered: (callId, answer) {
          for (final tail in _resends[chatId] ?? <_Resends>{}) {
            tail[callId] = answer;
          }
        },
      );
    }
    final senderChat = this.senderChat;
    if (senderChat != null) {
      adapter = _WithSenderChats(
        adapter,
        senderChat,
        _peerTerminal,
        _peerNames[chat.id!] ??= {},
      );
    }
    final chatId = chat.id!;
    return (
      adapter: ThreadsMarked(adapter, (number) => _taggedOf(chatId, number)),
      queuedImages: withImages,
    );
  }

  /// [mail], a line of chat [chatId]'s that a search read apart (S758), a
  /// message from another agent or to one, as the chat's page draws it: with
  /// the chat it came from or went to, where that's one of Ruddr's.
  ItemEntry mailDrawn(int chatId, ItemEntry mail) {
    final chat = chatOf(chatId);
    if (chat == null) return mail;
    final adapter = _readerOf(chat, own: _ReadApart(mail)).adapter;
    return switch (adapter.parse('')) {
      final ItemEntry drawn => drawn,
      _ => mail,
    };
  }

  /// Chat [chatId]'s thread of [number], as `t4` names it (S94), as a
  /// message of yours tagged with it is marked with it; null for none, or
  /// before the threads start.
  TaggedThread? _taggedOf(int chatId, int number) =>
      threads?.taggedOf(chatId, number);

  /// The terminal of Claude session [pid] when it wrote at [at] (S49): the
  /// one hc ran it in, then running; null for none, as for a session the
  /// app didn't launch, or one whose terminal went.
  String? _peerTerminal(int pid, DateTime at) {
    final ms = at.millisecondsSinceEpoch;
    for (final terminal in gateway.terminals.values) {
      if (terminal.pid != pid || terminal.createdMs > ms) continue;
      if (terminal.finishedMs case final finished? when finished < ms) {
        continue;
      }
      return terminal.address;
    }
    return null;
  }

  /// The chat's thread whose turn chat [chatId]'s agent works on now, by
  /// its row's id, as its rail's tail routes its lines (S549;
  /// ChatTail.runningThread): a message of yours in it started that turn,
  /// not yet ended. Null for a turn of the chat's, at rest, or with no
  /// tail.
  int? threadRunningIn(int chatId) => _feeding[chatId]?.runningThread;

  /// The messages in chat [chatId]'s agent's own queue now, as its rail's
  /// tail reads them from its transcript (§9.4; S154): none with no tail.
  List<ChatItem> queuedOf(int chatId) => _feeding[chatId]?.queued ?? const [];

  /// Lets go of chat [chatId]'s agent's own queue, as its process ends with
  /// it (S204, a restart at a limit): each of its tails tells its queued
  /// items gone. Returns what it held, oldest first, as its rail's tail
  /// read it; none with no tail.
  List<QueuedMessage> letQueueGo(int chatId) {
    final feeding = _feeding[chatId];
    final held = feeding?.letQueueGo() ?? const <QueuedMessage>[];
    for (final tail in _tails[chatId]?.toList() ?? <ChatTail>[]) {
      if (!identical(tail, feeding)) tail.letQueueGo();
    }
    return held;
  }

  /// Where what's done now in chat [chatId] stands among its transcript's
  /// lines, past each its rail's tail read (S674; [ChatTail.place]); null
  /// with no such tail, or before its first transcript.
  TranscriptPlace? placeOf(int chatId) => _feeding[chatId]?.place;

  /// Whether [chatId]'s agent's own queue is empty now, as its live tails
  /// read it; null with no tail open.
  bool? queueEmpty(int chatId) => switch (_tails[chatId]) {
    final tails? when tails.isNotEmpty => tails.first.queueEmpty,
    _ => null,
  };

  /// The team lines of [chatId]'s current transcript that wait for their
  /// output: those of the transcript before it go with it, and a chat with
  /// no agent's transcript has none.
  _TeamLinesAwaiting? _awaitingOf(int chatId) {
    final path = _terminalOf(
      chatId,
      gateway.terminals,
    )?.labels['ruddr.transcript'];
    final kept = _awaiting[chatId];
    if (path == null) {
      _awaiting.remove(chatId);
      return null;
    }
    if (kept != null && kept.path == path) return kept;
    return _awaiting[chatId] = _TeamLinesAwaiting(path);
  }

  /// Whether [line] comes after [other] among chat [chatId]'s transcripts,
  /// as known by now, each in its stretch, its agent's last (S674;
  /// [TranscriptOrder], [_writesIn]).
  bool comesAfter(int chatId, PlacedLine line, PlacedLine other) =>
      line.place.isAfter(other.place) ??
      TranscriptOrder(
        [...?_rows[chatId]?.values],
        current: _writesIn(chatId),
      ).comesAfter(line, other);

  /// The transcript chat [chatId]'s agent writes now, by its path: the one
  /// its live terminal's label names (S725). Its tail moves there only
  /// after, when lines read of it may have been told already. Else the one
  /// its tail follows, as while an agent relaunched has named none yet; null
  /// for neither.
  String? _writesIn(int chatId) => switch (_terminalOf(
    chatId,
    gateway.terminals,
  )) {
    HcTerminal(live: true, labels: {'ruddr.transcript': final path}) => path,
    _ => _feeding[chatId]?.path,
  };

  /// What chat [chatId]'s transcript told before [tail] started on it, past
  /// [after], as that tail would have told it ([ChatTail.replay]): what the
  /// proof of chat [chatId]'s asks reads, as of the lines written while the
  /// server was down. With no [after], or one in another transcript, from
  /// its start. None for a chat that's gone, or a tail on no transcript
  /// yet.
  Future<List<TailEvent>> replay(
    int chatId,
    ChatTail tail, {
    required TranscriptPlace? after,
  }) async {
    final chat = chatOf(chatId);
    final path = tail.path;
    if (chat == null || path == null || tail.startedAt == 0) return const [];
    return _replayed(
      chat,
      agent: chat.agentKind,
      key: tail.key,
      path: path,
      after: after != null && after.path == path ? after.offset : -1,
      to: tail.startedAt,
      budget: ReadBudget(summaryScan),
    );
  }

  /// The most bytes [readSince] reads back: past any turn's, and no more of
  /// a transcript whose reader names no place.
  static const _sinceScan = 64 * 1024 * 1024;

  /// What chat [chatId]'s transcripts tell past [after], stretch by stretch
  /// ([TranscriptOrder.since]), up to the end of the one its agent is on, as
  /// its tail would have told it, oldest first (S674): what a settle of what
  /// went into its agent reads, the server's typed notes among it, which draw
  /// nothing (S296; AgentService.readSince), and what tells a `/compact`'s
  /// line. With no [after], as for what a server before S674 kept, that one's
  /// alone. Read back as far as [_sinceScan] bytes. With no agent on one, as
  /// once its terminal went, up to the end of the newest (S752); none with no
  /// [after] then.
  Future<List<TailEvent>> readSince(
    int chatId, {
    required TranscriptPlace? after,
  }) async {
    final chat = chatOf(chatId);
    final terminal = _terminalOf(chatId, gateway.terminals);
    final path = terminal?.labels['ruddr.transcript'];
    if (chat == null) return const [];
    final order = TranscriptOrder(await transcriptsOf(chatId), current: path);
    final since = after == null ? order.ofCurrent : order.since(after);
    final read = [
      for (final stretch in since)
        (
          key: stretch.row.sessionId,
          path: stretch.row.path,
          agent: stretch.row.writtenBy(chat.agentKind),
          from: stretch.from,
          to: stretch.to,
        ),
      // One its label isn't kept of yet.
      if (path != null && order.ofCurrent.isEmpty)
        (
          key: terminal?.labels['ruddr.session'] ?? path,
          path: path,
          agent: chat.agentKind,
          from: 0,
          to: null,
        ),
    ];
    final budget = ReadBudget(_sinceScan);
    var events = <TailEvent>[];
    for (final (:key, :path, :agent, :from, :to) in read.reversed) {
      final end = await FileTail.wholeToOf(path, budget: budget);
      if (end == null) continue;
      events = [
        ...await _replayed(
          chat,
          agent: agent,
          key: key,
          path: path,
          after: max(
            from - 1,
            after != null && after.path == path ? after.offset : -1,
          ),
          to: min(to ?? end, end),
          budget: budget,
        ),
        ...events,
      ];
    }
    return events;
  }

  /// The events [chat]'s transcript at [path], named [key], which [agent]
  /// wrote (S648), tells of its lines past the offset [after], up to [to].
  Future<List<TailEvent>> _replayed(
    Chat chat, {
    required AgentKind agent,
    required String key,
    required String path,
    required int after,
    required int to,
    required ReadBudget budget,
  }) {
    final chatId = chat.id!;
    final aside = _linesAsideOf(chat, agent: agent, by: readRowsAside);
    final reader = _readerOf(chat, agent: agent, aside: aside);
    return ChatTail.replay(
      adapter: reader.adapter,
      aside: aside,
      queuedImages: reader.queuedImages,
      threadOf: (number) => _taggedOf(chatId, number),
      typedByRuddr: _typedIn(chatId),
      key: key,
      path: path,
      after: after,
      to: to,
      budget: budget,
    );
  }

  /// The live tail of [chatId]'s current transcript, which moves with each
  /// new one and closes when the agent's terminal goes. Null when the chat
  /// has no live agent, and once this [close]d (S930). Close it when done.
  ///
  /// With [feedsNewest], the rail's (S140), its lines keep the chat's
  /// newest page while it's kept ([page]), until it closes.
  Future<ChatTail?> follow(int chatId, {bool feedsNewest = false}) async {
    if (_closed) return null;
    final chat = chatOf(chatId);
    final terminal = _terminalOf(chatId, gateway.terminals);
    if (chat == null || terminal == null || !terminal.live) return null;
    final path = terminal.labels['ruddr.transcript'];
    final resends = _Resends();
    (_resends[chatId] ??= {}).add(resends);
    final aside = _linesAsideOf(chat, by: readRowsAside);
    void unread(UnreadIn reader, Object? name) =>
        onUnread?.call(chatId, chat.agentKind, reader, name);
    final reader = _readerOf(
      chat,
      resends: resends,
      aside: aside,
      own: feedsNewest
          ? agentAdapter(
              chat.agentKind,
              unread: unread,
            )
          : null,
    );
    late final ChatTail tail;
    tail = ChatTail(
      adapter: reader.adapter,
      aside: aside,
      unread: feedsNewest ? unread : null,
      queuedImages: reader.queuedImages,
      threadOf: (number) => _taggedOf(chatId, number),
      typedByRuddr: _typedIn(chatId),
      key: terminal.labels['ruddr.session'] ?? path,
      path: path,
      log: _log,
      ledgerOf: (path) => _ledgerAt(chat, path),
      jobsLeft: (path, start, {required ended}) =>
          _jobsLeft(chat, path, start, ended: ended),
      // Since when its agent works, as hc's word on its terminal dates it
      // (S336; chat.md, *Its next step*, 4), when no server heard it go to
      // work: this one hears each later move, as back from an Allow? or a
      // question (ChatList).
      workingSince: () => switch (gateway.terminals[terminal.address]) {
        final HcTerminal live when live.status?.state == 'working' =>
          switch (statusSince(live)) {
            final since? when since.isBefore(_began) => since,
            _ => null,
          },
        _ => null,
      },
      heard: feedsNewest
          ? (event) {
              _newestHeard(chatId, tail, event);
              // The devices' views of the chat's one tail (S520).
              for (final view in [...?_views[tail]]) {
                view.tell(event);
              }
            }
          : null,
      onClose: (tail) {
        _tails[chatId]?.remove(tail);
        final tails = _resends[chatId]?..remove(resends);
        if (tails != null && tails.isEmpty) _resends.remove(chatId);
        for (final view in _views.remove(tail) ?? const <TailView>{}) {
          view.end();
        }
        // An ended chat keeps its turn (S151): what its tail hadn't read
        // yet is read again in the background.
        if (identical(_feeding[chatId], tail)) {
          _feeding.remove(chatId);
          _readAgain(chatId);
          if (!_railMoves.isClosed) _railMoves.add(chatId);
        }
      },
    );
    if (feedsNewest) {
      // A turn kept with no tail, or another's, may miss what came before
      // this one started: it's read again with this one, in the background.
      if (!identical(_feeding[chatId], tail)) {
        _letGoNewest(chatId, readAgain: true);
      }
      _feeding[chatId] = tail;
      if (!_railMoves.isClosed) _railMoves.add(chatId);
    }
    (_tails[chatId] ??= {}).add(tail);
    if (_closing) tail.stopReading();
    await tail.ready;
    return tail;
  }

  /// The devices' views of each rail's tail (S520; [tailOf]), by that
  /// tail: each told what it tells, and ended as it closes.
  final _views = <ChatTail, Set<TailView>>{};

  /// A view of chat [chatId]'s one live tail (S520; AGENTS.md, Code: one
  /// thread, never a second), a device's stream's or a pull's: its rail's,
  /// which the chat list opened ([follow]'s `feedsNewest`), once it read
  /// back its open turn and read on to its transcript's end, told from
  /// there. It waits while the chat's agent is live and that tail isn't
  /// open yet, as among the start's reads, where an open goes first
  /// ([opening]). Null when the chat has no live agent, as [follow]'s, or
  /// the service closes first. Close it when done: the tail goes on.
  Future<TailView?> tailOf(int chatId) async {
    final rail = await _railOf(chatId);
    if (rail == null) return null;
    final view = TailView(rail, onClose: (view) => _views[rail]?.remove(view));
    (_views[rail] ??= {}).add(view);
    return view;
  }

  /// Chat [chatId]'s rail's tail once it read back its open turn, made
  /// each switch asked of it, and read on to its transcript's end now
  /// ([ChatTail.settled]), waited for while its agent is live; null when
  /// it has no live agent, or the service closes first.
  Future<ChatTail?> _railOf(int chatId) async {
    while (!_closing) {
      final terminal = _terminalOf(chatId, gateway.terminals);
      if (chatOf(chatId) == null || terminal == null || !terminal.live) {
        return null;
      }
      if (_feeding[chatId] case final rail?) {
        await rail.settled();
        // It may not have caught up: no one reads what it holds.
        if (_closing) return null;
        if (identical(_feeding[chatId], rail)) return rail;
        continue;
      }
      try {
        await _railMoves.stream.firstWhere((moved) => moved == chatId);
      } on StateError {
        return null;
      }
    }
    return null;
  }

  /// Chat [chatId]'s turn as a device shows it (S520): once its one tail
  /// read back its open turn, its turn kept, as its model reads it
  /// ([turn]), for a chat that keeps one; the model then finds it kept.
  /// One that can't be read is logged: the model reads it again.
  Future<void> openTurn(int chatId) async {
    try {
      await _railOf(chatId);
      if (_keeps(chatId)) await _turn(chatId);
    } on Object catch (error) {
      _log.couldNot('read chat $chatId\'s turn as it opened', error);
    }
  }

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        for (final terminal in terminals.values) {
          _reconcile(terminal);
        }
        _resyncTails(terminals);
      case HcAdded(:final terminal):
        _reconcile(terminal);
      case HcChanged(:final before, :final terminal):
        _threadsMove(before, terminal);
        _reconcile(terminal);
        final was = chatIdOf(before);
        final now = chatIdOf(terminal);
        if (was != now) {
          // Another chat's terminal now: each chat's tails follow the
          // terminal it has now, whether the path changed or not.
          for (final chatId in [?was, ?now]) {
            _retarget(chatId, gateway.terminals);
          }
          return;
        }
        final path = terminal.labels['ruddr.transcript'];
        if (path != null && path != before.labels['ruddr.transcript']) {
          _switch(terminal, path);
        }
      case HcRemoved(:final terminal):
        // Only what was the removed terminal's ends: a second agent the
        // server stopped on a chat (§8.5) leaves the tails of the agent the
        // chat keeps, which follow its transcript as before.
        final chatId = chatIdOf(terminal);
        if (chatId != null) _retarget(chatId, gateway.terminals);
    }
  }

  /// The session [terminal] runs has its transcript in another file than its
  /// label named [before] (S778): its chat's threads' lines are there too,
  /// ahead of any its tail tells from there.
  void _threadsMove(HcTerminal before, HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    final from = before.labels['ruddr.transcript'];
    final to = terminal.labels['ruddr.transcript'];
    if (chatId == null ||
        from == null ||
        to == null ||
        from == to ||
        before.labels['ruddr.session'] != terminal.labels['ruddr.session']) {
      return;
    }
    threads?.transcriptMoved(chatId, from: from, to: to);
  }

  /// After a snapshot, moves each live tail to its agent's transcript now,
  /// as after a `/clear` or a resume while the server was away, and ends
  /// the tails whose agent's terminal is gone.
  void _resyncTails(Map<String, HcTerminal> terminals) {
    for (final chatId in _tails.keys.toList()) {
      _retarget(chatId, terminals);
    }
  }

  /// Moves [chatId]'s tails to the transcript of its agent's terminal among
  /// [terminals], or ends them when it has none.
  void _retarget(int chatId, Map<String, HcTerminal> terminals) {
    final terminal = _terminalOf(chatId, terminals);
    final path = terminal?.labels['ruddr.transcript'];
    for (final tail in _tails[chatId]?.toList() ?? <ChatTail>[]) {
      if (terminal == null) {
        unawaited(tail.close());
      } else if (path != null && path != tail.path) {
        final key = terminal.labels['ruddr.session'] ?? path;
        unawaited(
          tail.switchTo(key: key, path: path, resumed: _resumed(terminal)),
        );
      }
    }
  }

  /// Whether [terminal]'s current transcript is a resumed session's, as its
  /// SessionStart hook labels it.
  static bool _resumed(HcTerminal terminal) =>
      terminal.labels['ruddr.source'] == 'resume';

  /// [chatId]'s agent's terminal among [terminals]: the one its row names,
  /// else the live one labelled with it, as during a launch, before the row
  /// has its address.
  HcTerminal? _terminalOf(int chatId, Map<String, HcTerminal> terminals) {
    final named = terminals[addressOf(chatId)];
    if (named != null && chatIdOf(named) == chatId) return named;
    return terminals.values
        .where((terminal) => terminal.live && chatIdOf(terminal) == chatId)
        .firstOrNull;
  }

  void _switch(HcTerminal terminal, String path) {
    final chatId = chatIdOf(terminal);
    // The transcript of a second agent, which the server stops, is never
    // the chat's: the tails stay on its own agent's, with no switch to it
    // left to make once it is removed.
    if (chatId == null || _secondOnChat(chatId, terminal)) return;
    final key = terminal.labels['ruddr.session'] ?? path;
    for (final tail in _tails[chatId]?.toList() ?? <ChatTail>[]) {
      unawaited(
        tail.switchTo(key: key, path: path, resumed: _resumed(terminal)),
      );
    }
  }

  /// Whether [terminal] is a second agent on chat [chatId] (§8.5): the
  /// chat's own is another, and runs.
  bool _secondOnChat(int chatId, HcTerminal terminal) {
    final own = addressOf(chatId);
    return own != null &&
        own != terminal.address &&
        (gateway.terminals[own]?.live ?? false);
  }

  /// Brings the chat's rows in line with [terminal]'s session labels, one
  /// chat at a time. A second agent on the chat, which the server stops,
  /// records nothing (§8.5): its sessions never join the chat's, and it
  /// never rewrites the row of one the chat has, as a late first launch
  /// reporting the chat's own session with its own path and time would.
  void _reconcile(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    if (chatId == null || chatOf(chatId) == null) return;
    if (_secondOnChat(chatId, terminal)) return;
    final sessions = labelledSessions(terminal.labels);
    if (sessions.isEmpty) return;
    // The agent that wrote them, its terminal's, as its launch labels it;
    // the chat's for a terminal that names none (S648).
    final agent =
        programLabelled(terminal.labels)?.kind ?? chatOf(chatId)!.agentKind;
    final previous = _pending[chatId] ?? Future<void>.value();
    final next = previous
        .then((_) => _store(chatId, sessions, agent: agent))
        .catchError((
          Object error,
        ) {
          _log('could not record chat $chatId\'s transcripts: $error');
        });
    _pending[chatId] = next;
    unawaited(
      next.whenComplete(() {
        if (identical(_pending[chatId], next)) _pending.remove(chatId);
      }),
    );
  }

  /// Records chat [chatId]'s [sessions], each new one's row naming
  /// [agent] as the one that wrote it (S648); a row it has keeps the agent
  /// it names, none for one from before.
  Future<void> _store(
    int chatId,
    List<LabelledSession> sessions, {
    required AgentKind agent,
  }) async {
    final rows = await _load(chatId);
    for (final session in sessions) {
      final row = rows[session.sessionId];
      if (row != null &&
          row.at == session.at &&
          row.source == session.source &&
          row.path == session.path) {
        continue;
      }
      // Where its file is (S778): the labels of a terminal that's gone name
      // it still where it was told.
      final path =
          await files?.of(
            row?.writtenBy(agent) ?? agent,
            session.sessionId,
            session.path,
            found: row?.path,
            awaited: true,
          ) ??
          session.path;
      if (row == null) {
        rows[session.sessionId] = await withSession(
          (db) => ChatTranscript.db.insertRow(
            db,
            ChatTranscript(
              chatId: chatId,
              sessionId: session.sessionId,
              path: path,
              source: session.source,
              at: session.at,
              agent: agent,
            ),
          ),
        );
      } else if (row.at != session.at ||
          row.source != session.source ||
          row.path != path) {
        final updated = row.copyWith(
          at: session.at,
          source: session.source,
          path: path,
        );
        await withSession(
          (db) => ChatTranscript.db.updateRow(
            db,
            updated,
            columns: (t) => [t.at, t.source, t.path],
          ),
        );
        rows[session.sessionId] = updated;
        if (path != row.path) {
          threads?.transcriptMoved(chatId, from: row.path, to: path);
        }
      }
    }
  }

  /// Chat [chatId]'s rows, read once: every reader waits for that read, and
  /// for where the file of each is ([_standing]).
  Future<Map<String, ChatTranscript>> _load(int chatId) async =>
      _rows[chatId] ??
      await (_loads[chatId] ??= _readRows(chatId).whenComplete(() {
        _loads.remove(chatId);
      }));

  Future<Map<String, ChatTranscript>> _readRows(int chatId) async {
    final rows = {
      for (final row in await withSession(
        (db) => ChatTranscript.db.find(
          db,
          where: (t) => t.chatId.equals(chatId),
        ),
      ))
        row.sessionId: row,
    };
    // Each session's, its earlier ones' too, taken elsewhere while no server
    // heard it, or before one looked for it: its pages and its threads read
    // them all.
    if (chatOf(chatId) case final chat?) {
      for (final row in rows.values.toList()) {
        rows[row.sessionId] = await _standing(chatId, row, chat.agentKind);
      }
    }
    return _rows[chatId] = rows;
  }

  /// Chat [chatId]'s transcript [row] with the file it's in now ([files];
  /// S778): its row names that one from now on, and its threads' lines too.
  Future<ChatTranscript> _standing(
    int chatId,
    ChatTranscript row,
    AgentKind agent,
  ) async {
    final path = await files?.of(
      row.writtenBy(agent),
      row.sessionId,
      row.path,
    );
    if (path == null || path == row.path) return row;
    final moved = row.copyWith(path: path);
    await withSession(
      (db) => ChatTranscript.db.updateRow(
        db,
        moved,
        columns: (t) => [t.path],
      ),
    );
    threads?.transcriptMoved(chatId, from: row.path, to: path);
    _rows[chatId]?[row.sessionId] = moved;
    return moved;
  }

  static int _order(ChatTranscript a, ChatTranscript b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id!.compareTo(b.id!);
  }

  /// A cursor: the offset in the first transcript of its path (`end` for
  /// its last whole line), then the path's row ids, newest first, then,
  /// when there is one, the time in milliseconds the newer page's recorded
  /// lines began at; then, when the next page takes it (S74), the turn the
  /// newer page's lead is in, [turn]: `y` for yours or `n`, then the id of
  /// the item that started it in base64url, none for the turn before the
  /// chat's first; then, when told, the run open where the newer page
  /// begins (S238), [run]: the places it reached, then `.` and its first
  /// line's id in base64url, none when no run is open.
  static String _encode(
    int? offset,
    List<ChatTranscript> path, {
    DateTime? until,
    _Told? turn,
    OpenRun? run,
  }) {
    final parts = [
      offset ?? 'end',
      [for (final row in path) row.id].join(','),
      if (until != null || turn != null || run != null)
        until?.millisecondsSinceEpoch ?? '',
      if (turn != null || run != null) turn == null ? '' : _toldText(turn),
      if (run != null) _runText(run),
    ];
    return base64Url.encode(utf8.encode(parts.join(':')));
  }

  /// [run] in a cursor: the places it reached, then `.` and its first
  /// line's id in base64url, none when no run is open.
  static String _runText(OpenRun run) =>
      '${run.at}'
      '${run.id == null ? '' : '.${base64Url.encode(utf8.encode(run.id!))}'}';

  /// The run [text] tells in a cursor ([_runText]); throws [refused]'s
  /// exception for one it doesn't.
  static OpenRun _runOfText(String text, FormatException Function() refused) {
    final dot = text.indexOf('.');
    final at = int.tryParse(dot < 0 ? text : text.substring(0, dot));
    if (at == null || at < 0) throw refused();
    if (dot < 0) return (id: null, at: at);
    try {
      return (
        id: utf8.decode(base64Url.decode(text.substring(dot + 1))),
        at: at,
      );
    } on FormatException {
      throw refused();
    }
  }

  /// [turn] in a cursor: `y` for yours or `n`, then the id of the item that
  /// started it in base64url, none for the turn before the chat's first.
  static String _toldText(_Told turn) =>
      '${turn.yours ? 'y' : 'n'}'
      '${turn.start == null ? '' : base64Url.encode(utf8.encode(turn.start!))}';

  /// The turn [text] tells in a cursor ([_toldText]); throws [refused]'s
  /// exception for one it doesn't.
  static _Told _toldOf(String text, FormatException Function() refused) {
    if (text.isEmpty || (text[0] != 'y' && text[0] != 'n')) throw refused();
    final String? start;
    try {
      start = text.length == 1
          ? null
          : utf8.decode(base64Url.decode(text.substring(1)));
    } on FormatException {
      throw refused();
    }
    return (yours: text[0] == 'y', start: start);
  }

  /// A thread's page cursor (S94): `thread`, the thread's id, the index of
  /// the span it stopped in among the thread's, oldest first, and the
  /// offset there; then the time in milliseconds the newer page's recorded
  /// lines began at, and the turn its lead is in, as [_encode]'s.
  static String _encodeThread(
    int threadId,
    PagePosition at, {
    DateTime? until,
    _Told? turn,
  }) {
    final parts = [
      'thread',
      threadId,
      at.index,
      at.offset ?? 'end',
      until?.millisecondsSinceEpoch ?? '',
      if (turn != null) _toldText(turn),
    ];
    return base64Url.encode(utf8.encode(parts.join(':')));
  }

  /// The thread cursor [cursor] of thread [threadId], whose spans are
  /// [spans] many ([_encodeThread]).
  static ({int index, int? offset, DateTime? until, _Told? turn}) _decodeThread(
    String cursor,
    int threadId,
    int spans,
  ) {
    FormatException refused() =>
        FormatException('not a page cursor of this thread', cursor);
    final String text;
    try {
      text = utf8.decode(base64Url.decode(cursor));
    } on FormatException {
      throw refused();
    }
    final parts = text.split(':');
    if (parts.length < 5 ||
        parts.length > 6 ||
        parts[0] != 'thread' ||
        int.tryParse(parts[1]) != threadId) {
      throw refused();
    }
    final index = int.tryParse(parts[2]);
    if (index == null || index < 0 || index >= spans) throw refused();
    final offset = int.tryParse(parts[3]);
    if (offset == null && parts[3] != 'end') throw refused();
    final DateTime? until;
    if (parts[4].isEmpty) {
      until = null;
    } else {
      final ms = int.tryParse(parts[4]) ?? (throw refused());
      until = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    }
    return (
      index: index,
      offset: offset,
      until: until,
      turn: parts.length == 6 ? _toldOf(parts[5], refused) : null,
    );
  }

  static ({
    int? offset,
    List<ChatTranscript> path,
    DateTime? until,
    _Told? turn,
    OpenRun? run,
  })
  _decode(String cursor, List<ChatTranscript> rows) {
    FormatException refused() =>
        FormatException('not a page cursor of this chat', cursor);
    final String text;
    try {
      text = utf8.decode(base64Url.decode(cursor));
    } on FormatException {
      throw refused();
    }
    final parts = text.split(':');
    if (parts.length < 2 || parts.length > 5) throw refused();
    final DateTime? until;
    if (parts.length >= 3 && (parts.length == 3 || parts[2].isNotEmpty)) {
      final ms = int.tryParse(parts[2]) ?? (throw refused());
      until = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    } else {
      until = null;
    }
    // A run's cursor may carry no turn.
    final turn = parts.length == 4 || (parts.length == 5 && parts[3].isNotEmpty)
        ? _toldOf(parts[3], refused)
        : null;
    final run = parts.length == 5 ? _runOfText(parts[4], refused) : null;
    final offset = int.tryParse(parts[0]);
    if (offset == null && parts[0] != 'end') throw refused();
    final byId = {for (final row in rows) row.id: row};
    final path = [
      for (final id in parts[1].split(','))
        byId[int.tryParse(id)] ?? (throw refused()),
    ];
    if (path.isEmpty) throw refused();
    return (offset: offset, path: path, until: until, turn: turn, run: run);
  }
}

/// A page a chat's map is cut from (S119): the transcript its top is in,
/// and its place among the chat's transcripts as its pages show them, its
/// part's (S648; [TranscriptService._inParts]), its top's offset there,
/// its items, oldest first, how many of the newest of them are the chat's
/// current transcript's, where each starts, and those of its calls drawn
/// running whose ends its read came by further on than it looks ahead (S945).
typedef _MapPage = ({
  ChatTranscript row,
  int shown,
  int offset,
  List<ChatItem> items,
  int current,
  Map<String, LinePlace> places,
  Set<String> ended,
});

/// The transcripts a read of a chat's history goes through, or each part of
/// them, oldest first, and each one's place among the chat's as its pages show
/// them ([TranscriptService._filesPast]).
typedef _FilesPast = ({List<TranscriptFile> files, List<int> shown});

/// The pages a read gave of [files], newest first, the pager's least page, and
/// what told whose its words are ([TranscriptService._pagesOf]).
typedef _PagesRead = ({
  List<TranscriptFile> files,
  List<int> shown,
  List<_MapPage> pages,
  int minItems,
  WordsToYouReader? words,
});

/// The turn a page's lead is in ([ChatPageLead.yours]), as the next older
/// page takes it from its cursor (S74): whose it is, and the item that
/// started it, by id; null for the turn before the chat's first, which
/// nothing started.
typedef _Told = ({bool yours, String? start});

/// [inner], with each message of yours in chat [chatId] showing the chat's
/// own images it carried, by their ids (S72, probe 17): Codex's by the
/// paths its line names; one Claude took at rest by the paths its next line
/// names ([ImageSources]), where Ruddr didn't type it; one it did, whose paths
/// its line names nowhere, queued or taken, by what the server kept of it as it
/// typed it ([ChatImages.queued], [ChatImages.drawn]; S919); and any message's
/// lines that are the chat's images' paths. Each message whose line names its images'
/// paths came, and the store forgets its note ([ChatImages.came]). An
/// image that isn't the chat's own stays `[image]`.
final class _WithImages implements TranscriptAdapter, QueuedImages {
  _WithImages(
    this.inner,
    this.chatId,
    this.images, {
    required this.program,
    required this.live,
  });

  final TranscriptAdapter inner;
  final int chatId;
  final ChatImages images;

  /// The agent's program, which tells a command's name; null for one the server
  /// doesn't know.
  final AgentProgram? program;

  /// Whether a tail reads it, on and on; a page reads window by window,
  /// newest first, each from its start.
  final bool live;

  /// The paths Claude named for its messages' images, by prompt, read
  /// before their message: a page reads newer lines first. A tail reads
  /// each message before them, and keeps none.
  final _sources = <String, List<String>>{};

  /// The messages whose paths this read hasn't reached yet, by prompt, as
  /// they show: a window's until it settles; a tail's newest only, until
  /// they come.
  final _waiting =
      <String, ({ImagedLine? line, ChatItem item, MessageImages images})>{};

  /// The messages whose paths came since this read last settled, by id.
  final _found = <String, ChatItem>{};

  /// Whether it reads a line out of its order now ([outOfOrder]).
  var _isAside = false;

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  TranscriptEntry parse(String line) {
    final read = inner.parse(line);
    if (_isAside) return read;
    // The paths of its images, when their line was read first.
    final sources = switch (read.imaged?.prompt) {
      final prompt? => _sources.remove(prompt),
      null => null,
    };
    final (:entry, :known) = _byTyped(read, sources: sources);
    if (sources != null) images.came(chatId, [..._idsAt(sources).nonNulls]);
    switch (entry) {
      case ItemEntry(:final item, images: final held?) when known != null:
        return entry.drawing(_shown(item, held, held.ownOf(known.ids)));
      case ImageSources(:final prompt, :final paths):
        final waiting = _waiting.remove(prompt);
        if (waiting == null && !live) {
          _sources[prompt] = paths;
          return const Skipped();
        }
        final item = waiting == null ? null : _withSources(waiting, paths);
        images.came(chatId, [..._idsAt(paths).nonNulls]);
        if (waiting == null || item == null || _same(item, waiting.item)) {
          return const Skipped();
        }
        _found[item.id] = item;
        // A tail sends it again, as it is now: the app holds it already.
        return live ? ItemEntry(item) : const Skipped();
      case ItemEntry(:final item, images: final held?):
        if (held.prompt case final prompt?) {
          if (sources != null) {
            return entry.drawing(
              _shown(item, held, held.ownOf(_idsAt(sources))),
            );
          }
          final shown = _shown(item, held, const []);
          if (live) _waiting.clear();
          _waiting[prompt] = (line: read.imaged, item: shown, images: held);
          return entry.drawing(shown);
        }
        if (held.paths.every((path) => path == null)) {
          // Taken mid-turn: Claude names its images' paths nowhere, and what
          // a server from before S919 kept of it is all there is.
          return entry.drawing(
            _shown(item, held, images.itemImages(chatId, item.id) ?? []),
          );
        }
        final ids = _idsAt(held.paths);
        images.came(chatId, ids.nonNulls.toList());
        return entry.drawing(_shown(item, held, ids));
      default:
        return entry;
    }
  }

  /// [read], a message whose images its line doesn't name, by which they are, as
  /// Ruddr typed it ([ChatImages.drawn]; S919), [known]; as it is where Ruddr
  /// typed none of them, and for any other line. Its [sources], where they're
  /// known, tell it from any that reads alike; one taken at rest waits for them,
  /// and of those a tail reads taken mid-turn, the first typed is the first taken.
  ({TranscriptEntry entry, LineImages? known}) _byTyped(
    TranscriptEntry read, {
    List<String>? sources,
  }) {
    final line = read.imaged;
    final program = this.program;
    final known = line == null || program == null
        ? null
        : images.drawn(
            chatId,
            line.id,
            line.text,
            at: line.at,
            count: line.images,
            ids: sources == null ? null : _idsAt(sources),
            inOrder: live && line.midTurn,
          );
    return known == null
        ? (entry: read, known: null)
        : (entry: program!.imagedAs(line!, known), known: known);
  }

  /// [waiting]'s message as it shows now that the [paths] of its line's images
  /// are known.
  ChatItem _withSources(
    ({ImagedLine? line, ChatItem item, MessageImages images}) waiting,
    List<String> paths,
  ) {
    final line = waiting.line;
    if (line != null) {
      final (:entry, :known) = _byTyped(
        Skipped(imaged: line),
        sources: paths,
      );
      if (entry case ItemEntry(
        :final item,
        images: final held?,
      ) when known != null) {
        return _shown(item, held, held.ownOf(known.ids));
      }
    }
    return _shown(
      waiting.item,
      waiting.images,
      waiting.images.ownOf(_idsAt(paths)),
    );
  }

  @override
  T outOfOrder<T>(T Function() read) {
    _isAside = true;
    try {
      return read();
    } finally {
      _isAside = false;
    }
  }

  @override
  List<ChatItem> settle(List<ChatItem> items) {
    final settled = <ChatItem>[];
    final once = <String>{};
    for (final item in inner.settle(items)) {
      switch (_found[item.id]) {
        case null:
          settled.add(_withPaths(item));
        // Read and found in the same lines: once, as found.
        case final found when once.add(item.id):
          settled.add(_withPaths(found));
        default:
      }
    }
    _found.clear();
    // A window's message has its paths in it, or in a newer one.
    if (!live) _waiting.clear();
    return settled;
  }

  @override
  Enqueued known(Enqueued enqueued, TranscriptPlace place) {
    final known = images.queued(
      chatId,
      enqueued.at,
      enqueued.text,
      place: place,
    );
    return known == null
        ? enqueued
        : program?.enqueuedAs(enqueued, known) ?? enqueued;
  }

  /// [item], your message Claude holds queued, as it shows: its words, and
  /// its images, [ids] where it's known which they are ([known]); a goal or a
  /// loop names them by their paths ([ChatImages.named]; S790). Any other whose
  /// placeholders tell of some shows each as `[image]`.
  @override
  ChatItem queued(ChatItem item, {List<String?>? ids}) {
    if (ids != null) {
      final own = [...ids.nonNulls];
      return _withPaths(
        item.copyWith(
          text: withImageMarks(item.text ?? '', ids.length - own.length),
          images: own.isEmpty ? null : own,
        ),
      );
    }
    final (:words, images: count) = withoutImageMarks(item.text ?? '', program);
    return count == 0
        ? _withPaths(item)
        : item.copyWith(text: withImageMarks(words, count));
  }

  /// Pulled back by Up, its images are no line's any more; taken mid-turn, they
  /// are those of the line that its `remove` names, whatever else reads as it.
  @override
  void left(QueuedMessage message, Dequeued by) {
    if (message.at case final at?) {
      images.left(
        chatId,
        at,
        message.text,
        pulled: by.pulled,
        itemId: by.deliveryId,
      );
    }
  }

  /// The ids of the images at [paths], null for one that isn't the chat's.
  List<String?> _idsAt(List<String?> paths) => [
    for (final path in paths) path == null ? null : images.idOf(chatId, path),
  ];

  /// [item], whose images [held] tells, showing [ids]: one for each image,
  /// in order, null for one not found, which stays `[image]`.
  static ChatItem _shown(ChatItem item, MessageImages held, List<String?> ids) {
    final found = [
      for (final (index, _) in held.paths.indexed)
        if (index < ids.length) ?ids[index],
    ];
    return item.copyWith(
      text: withImageMarks(held.words, held.paths.length - found.length),
      images: found.isEmpty ? null : found,
    );
  }

  /// Whether [a] and [b] show the same text and images.
  static bool _same(ChatItem a, ChatItem b) =>
      a.text == b.text &&
      (a.images ?? const []).join('\n') == (b.images ?? const []).join('\n');

  /// [item], a message of yours, with each path of the chat's images in it
  /// among its images; and any line of a goal's or a loop's, as a firing with
  /// its loop's words, without them (S790).
  ChatItem _withPaths(ChatItem item) {
    final yours = item.kind == ChatItemKind.userText;
    final goalLine = item.goalLine;
    if (!yours && goalLine == null) return item;
    final back = images.readBack(chatId, item.text ?? '');
    if (back.ids.isEmpty) return item;
    if (yours) images.came(chatId, back.ids);
    return item.copyWith(
      text: back.text,
      images: yours ? [...?item.images, ...back.ids] : item.images,
      goalLine: goalLine?.copyWith(
        typedAs: switch (goalLine.typedAs) {
          final typed? => images.readBack(chatId, typed).text,
          null => null,
        },
      ),
    );
  }
}

/// [inner], with each team line of chat [chatId] naming its member's chat
/// (§20): for a start, the member it made, the one its result names once
/// that is read (Codex's line holds it, Claude's comes after), else the
/// one of its typed name it made by its time; for a send, the one it
/// reached.
final class _WithTeamTargets implements TranscriptAdapter {
  _WithTeamTargets(
    this.inner,
    this.chatId,
    this.target,
    this.awaiting, {
    required this.resends,
    required this.answered,
  });

  final TranscriptAdapter inner;
  final int chatId;
  final int? Function(int chatId, ChatItemKind kind, int printed) target;

  /// The chat's team lines that wait for their output, now.
  final _TeamLinesAwaiting? Function() awaiting;

  /// A tail's lines to send again, null for a page's. A tail sends a team
  /// line read before, by it or a page, again once its output comes: the
  /// app holds that line already, with no chat.
  final _Resends? resends;

  /// Gives a waiting line, its output come, to each of the chat's tails.
  final void Function(String callId, _Answer answer) answered;

  bool get _live => resends != null;

  /// What the results a page read printed, by their call's id, until it
  /// reads that call: a page reads newest first, so a result before its
  /// call. Null for output that names no chat. A tail keeps none: each of
  /// its calls comes before its result.
  final _printed = <String, _Printed?>{};

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  TranscriptEntry parse(String line) => switch (inner.parse(line)) {
    ItemEntry(:final item, :final transient, :final context)
        when _isTeamLine(item) =>
      ItemEntry(_named(item), transient: transient, context: context),
    final ItemEntry entry
        when entry.item.kind == ChatItemKind.toolResult &&
            entry.item.toolCallId != null =>
      () {
        _read(entry.item.toolCallId!, printedChatOf(entry.item.text ?? ''));
        return entry;
      }(),
    final entry => entry,
  };

  @override
  List<ChatItem> settle(List<ChatItem> items) {
    final settled = inner.settle(items);
    final out = [
      for (final item in settled) _isTeamLine(item) ? _named(item) : item,
    ];
    if (resends case final resends?) {
      // Each line whose output came since: again, with its chat, unless
      // it is here. Then it's sent, and goes.
      for (final answer in resends.values) {
        if (out.any((item) => item.id == answer.line.id)) continue;
        out.add(_named(answer.line));
      }
      resends.clear();
      return out;
    }
    for (final item in out) {
      if (!_isTeamLine(item) || item.toolCallId == null) continue;
      final callId = item.toolCallId!;
      // Used, its result goes; a line whose output this page never read
      // waits for it, for the chat's tails.
      if (_printed.containsKey(callId)) {
        _printed.remove(callId);
      } else if (item.result == null) {
        awaiting()?.wait(callId, item);
      }
    }
    return out;
  }

  /// A line of the agents' CLI that names its member; never a message to
  /// another Claude session, whose chat its session tells ([_WithSenderChats]).
  static bool _isTeamLine(ChatItem item) =>
      (item.kind == ChatItemKind.startedAgent ||
          item.kind == ChatItemKind.toAgent ||
          item.kind == ChatItemKind.freshAgent) &&
      item.toName != null &&
      item.toolName != peerMessageTool;

  /// The result of call [callId] read, printing [printed]: a tail gives
  /// the line that waited for it to each of the chat's tails.
  void _read(String callId, _Printed? printed) {
    if (!_live) {
      _printed[callId] = printed;
    } else if (awaiting()?.answer(callId) case final line?) {
      answered(callId, (line: line, printed: printed));
    }
  }

  /// [item] naming the chat its call printed, once its output is read, and
  /// only a chat of [chatId]'s team, or for a send to a chat by its number
  /// that chat (S68); else none. A tail's line with no output yet waits for
  /// it.
  ChatItem _named(ChatItem item) {
    final callId = item.toolCallId;
    final _Printed? printed;
    if (item.result case final result?) {
      printed = printedChatOf(result);
    } else if (callId != null && _printed.containsKey(callId)) {
      printed = _printed[callId];
    } else if (resends?[callId] case final answer?) {
      printed = answer.printed;
    } else {
      if (_live && callId != null) awaiting()?.wait(callId, item);
      return item.copyWith(toChatId: null);
    }
    final chat = printed == null || printed.kind != item.kind
        ? null
        : switch (chatNumberOf(item.toName)) {
            // A chat by its number, any but its own (S68): the one named.
            final named? when item.kind == ChatItemKind.toAgent =>
              named == printed.chatId && named != chatId ? named : null,
            _ => target(chatId, item.kind, printed.chatId),
          };
    return item.copyWith(toChatId: chat);
  }
}

/// What a team call printed: the kind of call and its chat
/// ([printedChatOf]).
typedef _Printed = ({ChatItemKind kind, int chatId});

/// A waiting team line whose output came, and what that printed.
typedef _Answer = ({ChatItem line, _Printed? printed});

/// A tail's team lines to send again, by their call's id: each line whose
/// output came since it last settled what it read, kept until it does.
typedef _Resends = Map<String, _Answer>;

/// A chat's team lines in its transcript at [path] that wait for their
/// call's output, by the call's id: each stays until that output comes, or
/// the chat's transcript is another.
/// A page as [TranscriptService._read] reads it: the page, the items its
/// transcripts gave, before its recorded lines joined them, its lead when
/// it was read before the page, the time its recorded lines start at, and,
/// for the newest read to where its transcript ended, what tells when it
/// begins elsewhere (S824).
typedef _ReadPage = ({
  ChatPage page,
  List<ChatItem> read,
  ChatPageLead? lead,
  DateTime? from,
  DateTime? until,
  PageStart? start,
});

/// What reads a page's lead back from the items before it, newest first:
/// where the turns stand ([LeadReader]), from the chat's items and its
/// recorded lines among them, and, given the page's [transcript] items, the
/// run open there (S238; [RunReader]), from the transcripts' items alone.
final class _LeadRead {
  _LeadRead(
    List<ChatItem> page, {
    List<ChatItem>? transcript,
    DateTime? createdAt,
    bool? yours,
    OpenRun? runAfter,
  }) : _turns = LeadReader(page, createdAt: createdAt, yours: yours),
       _runs = transcript == null
           ? null
           : RunReader(transcript, runAfter: runAfter);

  final LeadReader _turns;
  final RunReader? _runs;
  ChatPageLead? _lead;

  /// The turn the lead is in, as [LeadReader.turn] tells it.
  ({bool yours, ChatItem? start})? get turn => _turns.turn;

  /// Takes [item], older than every item taken so far, for where the turns
  /// stand: the transcripts' or a recorded line.
  void takeTurns(ChatItem item) => _lead ??= _turns.take(item);

  /// Takes [item], the transcripts', older than every one taken so far, for
  /// the run.
  void takeRun(ChatItem item) => _runs?.take(item);

  /// Whether the items taken tell the lead whole.
  bool get told => _lead != null && (_runs == null || _runs.run != null);

  /// The lead as far as the items taken tell it: null while where the turns
  /// stand is untold, its run untold while that is.
  ChatPageLead? get lead => switch ((_lead, _runs)) {
    (final lead?, final runs?) => withRun(lead, runs.run),
    (final lead, _) => lead,
  };

  /// The lead once the chat's start comes after the items taken.
  ChatPageLead atStart() {
    final lead = _lead ??= _turns.atStart();
    return switch (_runs) {
      final runs? => withRun(lead, runs.atStart()),
      null => lead,
    };
  }
}

/// A page of a kept chat's turn older than its newest (S151): the cursor
/// that asks for it, the newer page's; the items its transcripts gave,
/// before its recorded lines joined them; its lead and its own cursor;
/// and the times its recorded lines lie between.
final class _OlderPage {
  _OlderPage({
    required this.cursor,
    required this.read,
    required this.lead,
    required this.before,
    required this.from,
    required this.until,
  });

  final String cursor;

  /// Its items, with what the tail told of them since put in place
  /// ([_NewestPage.take]).
  final List<ChatItem> read;
  ChatPageLead? lead;
  final String? before;
  final DateTime? from;
  final DateTime? until;
}

/// A chat's current turn as kept (S140, S151): its newest page, the items
/// its transcripts gave, oldest first, with those its rail's tail told
/// since put in place or after them, its recorded lines left to each read;
/// its lead and cursor as it was built; how far into its newest transcript
/// it holds; and its pages older than it, newest first.
final class _NewestPage {
  _NewestPage(this.path, this.serial);

  /// Its newest transcript, the one its rail's tail follows.
  final String path;

  /// Its number among the turns kept since the start, as [turnKept] tells
  /// it (S154): another once it's kept whole (S519).
  int serial;

  /// Done once it's built: true when it was, and is kept, whole.
  late final Future<bool> built;

  /// Done once it's kept, with its newest page alone or whole (S519):
  /// true when it was.
  late final Future<bool> first;

  /// Whether it's kept with its newest page alone (S519): its pages older
  /// than it and its fill are still being read, and what its tail tells
  /// meanwhile is kept for them too ([whole]).
  var pending = false;

  /// Whether its fill is being read again for a view that moved (S521;
  /// [TranscriptService.refill]): what its tail tells meanwhile is kept
  /// for the fill read too ([refilled]).
  var refilling = false;

  /// What its tail told while [pending] or [refilling], and the ids it put
  /// after its newest page's items as new.
  var _toldPending =
      <
        ({
          List<ChatItem> items,
          List<String> removed,
          List<ChatItem> ended,
        })
      >[];
  final _newPending = <String>{};

  /// Its build's keyed read ([TranscriptService._builds]): whether what
  /// it's built for, the chat's tail at [path], stands still.
  late final KeyedRead<int, String?> build;

  /// Whether it was let go once kept, or another took its place; as it's
  /// built, its build's keyed read tells it ([TranscriptService._builds]).
  var gone = false;

  /// What its transcripts gave, oldest first, and where each is.
  final items = <ChatItem>[];
  final _at = <String, int>{};

  /// The lead read before it, for one that doesn't start the chat; its
  /// cursor, null for one that does; and when its recorded lines start.
  ChatPageLead? lead;
  String? cursor;
  DateTime? from;

  /// Where in [path] it was read to as built, and where the lines it holds
  /// end now.
  var builtTo = 0;
  var holdsTo = 0;

  /// How many of its chat's [TranscriptService.newestItems] it holds.
  var told = 0;

  /// The chat's transcripts as it was built, oldest first, and the
  /// threads' spans left out of what it read then.
  var order = const <String>[];
  var leftOut = '';

  /// What tells where it begins, by its record alone (S824).
  late PageStart start;

  /// Whether a page read now begins elsewhere: it's built again then. Never
  /// one that holds no line past those it was read with, which would be read
  /// alike.
  bool get moved =>
      holdsTo > builtTo && start.moved(items, atStart: cursor == null);

  /// Its pages older than its newest, newest first (S151).
  var older = const <_OlderPage>[];

  /// What fills the devices' view above it (A170), as kept: its held
  /// items, what its tail tells of them put in place; none for a member's
  /// chat, or before a device told its view.
  Filled? above;

  /// The view its fill was read for (A170; S521), which fills any view
  /// that needs no more ([FillView.within]); none for a member's chat, or
  /// before a device told its view.
  FillView? view;

  /// Whether it was built for a chat that keeps its fill (A170;
  /// [TranscriptService.fillsAbove]): one whose chat joined or left a
  /// coordinator's team since is built again as it's asked for.
  var fills = false;

  /// The transcripts other than the newest it read from, each with its
  /// size and when it was written, as it was built.
  var touched = const <String, ({int size, DateTime modified})>{};

  /// Its older page that [cursor] asks for; null for none.
  _OlderPage? olderAt(String cursor) {
    for (final page in older) {
      if (page.cursor == cursor) return page;
    }
    return null;
  }

  /// What the tail told while it's built, taken once it is.
  List<
    ({
      List<ChatItem> items,
      List<String> removed,
      List<ChatItem> ended,
      int to,
      int told,
    })
  >?
  _waiting = [];

  /// Takes [read], as read to [to] in [path], with its [lead] as its
  /// [older] pages tell it, and the [touched] transcripts; then what the
  /// tail told meanwhile past it: what it told up to there is in [read].
  void fill(
    _ReadPage read, {
    required int to,
    required int told,
    required List<String> order,
    required String leftOut,
    required PageStart start,
    required ChatPageLead? lead,
    required List<_OlderPage> older,
    required Map<String, ({int size, DateTime modified})> touched,
  }) {
    items
      ..clear()
      ..addAll(read.read);
    _index();
    this.lead = lead;
    this.older = older;
    this.touched = touched;
    cursor = read.page.before;
    from = read.from;
    builtTo = holdsTo = to;
    this.order = order;
    this.leftOut = leftOut;
    this.start = start;
    final waiting = _waiting ?? const [];
    _waiting = null;
    // What the tail told up to now: what it told while it was read is in
    // the read, and what it told after, taken here.
    this.told = told;
    for (final told in waiting) {
      if (told.to > to) {
        take(
          told.items,
          told.removed,
          to: told.to,
          told: told.told,
          ended: told.ended,
        );
      }
    }
  }

  /// Takes [heard], items as the stream sends them, the [told]th its tail
  /// told, and drops those [removed], in its newest page and its older
  /// ones alike, as pages read now have them (S151): each it holds is put
  /// in its place, each new one after the newest page's rest. Each call
  /// [ended] stops running wherever it's held, its newest page, its older
  /// ones or its fill above, and is never put in as a new line (S279).
  /// Never one only a live tail brings (`live:`, a message queued), nor
  /// one of the chat's threads', which its pages leave out. It then holds
  /// the lines up to [to]. Returns the calls that stopped in its newest
  /// page, as it holds them now; none while it's built, which takes them
  /// then, in order, past where it read.
  List<ChatItem> take(
    List<ChatItem> heard,
    List<String> removed, {
    required int to,
    required int told,
    List<ChatItem> ended = const [],
  }) {
    if (_waiting case final waiting?) {
      waiting.add((
        items: heard,
        removed: removed,
        ended: ended,
        to: to,
        told: told,
      ));
      return const [];
    }
    if (told > this.told) this.told = told;
    start.readTo(to);
    if ((pending || refilling) &&
        (heard.isNotEmpty || removed.isNotEmpty || ended.isNotEmpty)) {
      _toldPending.add((items: heard, removed: removed, ended: ended));
    }
    for (final item in heard) {
      if (!_holds(item)) continue;
      if (_at[item.id] case final index?) {
        items[index] = item;
      } else if (!_putOlder(item) && !_putAbove(item)) {
        _at[item.id] = items.length;
        items.add(item);
        start.added();
        if (pending || refilling) _newPending.add(item.id);
      }
    }
    final settled = <ChatItem>[];
    for (final call in ended) {
      if (_at[call.id] case final index?) {
        settled.add(items[index] = items[index].copyWith(running: false));
      }
      _stoppedElsewhere(call.id);
    }
    if (removed.isNotEmpty) {
      final gone = removed.toSet();
      _leave(gone);
      for (final page in older) {
        page.read.removeWhere((item) => gone.contains(item.id));
      }
      above?.held.removeWhere((held) => gone.contains(held.item.id));
    }
    if (to > holdsTo) holdsTo = to;
    return settled;
  }

  /// Keeps each of [read], items it holds, as [stamped], the same with its
  /// place in its run (S238), so that the next read of it gives the same
  /// one, never a copy (S820). A place that moved is stamped anew.
  void keepsAs(List<ChatItem> read, List<ChatItem> stamped) {
    for (final (index, item) in read.indexed) {
      if (identical(item, stamped[index])) continue;
      if (_at[item.id] case final at? when identical(items[at], item)) {
        items[at] = stamped[index];
      }
    }
  }

  /// Takes what it holds besides its newest page (S519): its [lead] as
  /// they tell it, its [older] pages, its fill [above], read for [view],
  /// and the [touched] transcripts, as its [serial] kept anew; then what
  /// its tail told while they were read ([_takeTold]).
  void whole({
    required int serial,
    required ChatPageLead? lead,
    required List<_OlderPage> older,
    required Filled? above,
    required FillView? view,
    required Map<String, ({int size, DateTime modified})> touched,
  }) {
    this.serial = serial;
    this.lead = lead;
    this.older = older;
    this.above = above;
    this.view = view;
    this.touched = touched;
    pending = false;
    _takeTold();
  }

  /// Takes its fill [above], read again for [view] (S521), in the place of
  /// the one it held; then what its tail told while it was read
  /// ([_takeTold]).
  void refilled({required Filled? above, required FillView view}) {
    this.above = above;
    this.view = view;
    refilling = false;
    _takeTold();
  }

  /// What its tail told while what it holds besides its newest page was
  /// read ([pending], [refilling]), put in what that read: each item in
  /// its place there, one it put after its newest page as new moved
  /// there, and each call that ended, or line removed, there too.
  void _takeTold() {
    final toldPending = _toldPending;
    _toldPending = [];
    final moved = <String>{};
    for (final told in toldPending) {
      for (final item in told.items.where(_holds)) {
        if ((_putOlder(item) || _putAbove(item)) &&
            _newPending.contains(item.id)) {
          moved.add(item.id);
        }
      }
      for (final call in told.ended) {
        _stoppedElsewhere(call.id);
      }
      if (told.removed.isNotEmpty) {
        final gone = told.removed.toSet();
        for (final page in older) {
          page.read.removeWhere((item) => gone.contains(item.id));
        }
        above?.held.removeWhere((held) => gone.contains(held.item.id));
      }
    }
    _newPending.clear();
    _leave(moved);
  }

  /// Lets go of its newest page's items with [ids].
  void _leave(Set<String> ids) {
    final kept = items.length;
    for (var at = items.length - 1; at >= 0; at--) {
      if (!ids.contains(items[at].id)) continue;
      start.left(after: items.length - 1 - at);
      items.removeAt(at);
    }
    if (items.length != kept) _index();
  }

  /// Whether a kept turn holds [item], as its tail tells it: never one
  /// only a live tail brings (`live:`, a message queued), nor one of the
  /// chat's threads', which its pages leave out.
  static bool _holds(ChatItem item) =>
      !item.queued && !item.id.startsWith('live:') && item.threadId == null;

  /// Puts [item] in its place in what its fill holds; false for none.
  bool _putAbove(ChatItem item) {
    final held = above?.held;
    if (held == null) return false;
    final index = held.indexWhere((each) => each.item.id == item.id);
    if (index < 0) return false;
    held[index] = (item: item, from: held[index].from);
    return true;
  }

  /// Puts [item] in its place in the older page that holds it; false for
  /// none.
  bool _putOlder(ChatItem item) {
    for (final page in older) {
      final index = page.read.indexWhere((each) => each.id == item.id);
      if (index >= 0) {
        page.read[index] = item;
        return true;
      }
    }
    return false;
  }

  /// Call item [id], stopped (S279), as a page read now draws it: no
  /// longer running, in each older page and the fill above that holds it.
  void _stoppedElsewhere(String id) {
    for (final page in older) {
      final index = page.read.indexWhere((each) => each.id == id);
      if (index >= 0) {
        page.read[index] = page.read[index].copyWith(running: false);
      }
    }
    final held = above?.held ?? const <Held>[];
    final index = held.indexWhere((each) => each.item.id == id);
    if (index >= 0) {
      held[index] = (
        item: held[index].item.copyWith(running: false),
        from: held[index].from,
      );
    }
  }

  void _index() {
    _at
      ..clear()
      ..addAll({for (final (index, item) in items.indexed) item.id: index});
  }
}

/// What was read of when a chat's sessions began ([TranscriptService.beganAt]).
final class _SessionStarts {
  /// The time each session's first line tells, by its id.
  final lines = <String, DateTime>{};

  /// Whether the chat's work was asked for one whose line can't be read, and the
  /// times it told.
  var byWork = false;
  final stays = <DateTime>[];
}

final class _TeamLinesAwaiting {
  _TeamLinesAwaiting(this.path);

  final String path;
  final _waiting = <String, ChatItem>{};

  void wait(String callId, ChatItem line) => _waiting[callId] = line;

  /// The line that waited for call [callId]'s output, which came: it waits
  /// no more.
  ChatItem? answer(String callId) => _waiting.remove(callId);
}

/// [inner], with each compaction line's cause (§22): the full window for
/// Claude's own (`trigger: auto`), since the server's `/compact` always
/// reads `manual`; else the compaction a record typed before it, its first
/// ask's cause, with its unit and its focus (compaction.md, Each
/// compactor); else yours for an agent that marks its trigger, as Claude
/// does, and the full window, its own, for one that marks none, as Codex.
/// A line that tells no before, as Codex's, takes the newest context read
/// before it.
final class _WithCompactions implements TranscriptAdapter {
  _WithCompactions(
    this.inner,
    this.chatId,
    this.lineOf, {
    required this.live,
    required this.marksTrigger,
  });

  final TranscriptAdapter inner;
  final int chatId;
  final Compaction? Function(int chatId, DateTime at)? lineOf;

  /// Whether a tail reads it, on and on; a page reads window by window,
  /// each from its start, newest first.
  final bool live;

  /// Whether [inner]'s agent marks what started a compaction, as its
  /// program says (S180; AgentProgram.marksCompactionTrigger).
  final bool marksTrigger;

  /// The newest context read before the line read now.
  int? _latest;

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  TranscriptEntry parse(String line) {
    final entry = inner.parse(line);
    switch (entry) {
      case ContextEntry(:final reading):
        _latest = reading.tokens;
      case ItemEntry(:final item, :final transient, :final context):
        if (item.kind == ChatItemKind.compaction) {
          final typed = item.text == 'auto'
              ? null
              : lineOf?.call(chatId, item.at);
          final cause = item.text == 'auto'
              ? CompactionCause.fullWindow
              : typed?.cause ??
                    (marksTrigger
                        ? CompactionCause.you
                        : CompactionCause.fullWindow);
          final drawn = item.copyWith(
            compactionCause: cause,
            compactionUnit: typed?.unit,
            compactionFocus: typed?.focus,
            contextBefore: item.contextBefore ?? _latest,
          );
          _latest = item.contextAfter;
          return ItemEntry(drawn, transient: transient, context: context);
        }
        if (context != null) _latest = context.tokens;
      default:
    }
    return entry;
  }

  @override
  List<ChatItem> settle(List<ChatItem> items) {
    // A page's next window is older: what this one read came after it.
    if (!live) _latest = null;
    return inner.settle(items);
  }
}

/// [inner], drawing nothing of a notice its agent wrote after a usage
/// limit's own line (S549): Claude's informational line whose parent is its
/// API error line of a usage limit ([ItemEntry.parentLine]), "Usage limit
/// reached · set to continue automatically at 11am". The limit's line
/// stands for both (S204), and the wait's or the switch's after it say
/// what happened. Its parent is a line its chat's limit lines take the
/// place of ([limits], as the reader begins), or one this reader parsed
/// before it as a usage limit's ([ChatItem.failureCause]), as a read in
/// their order meets it before its notice.
final class _WithoutLimitNotices implements TranscriptAdapter {
  _WithoutLimitNotices(this.inner, Set<String> limits) : _limits = {...limits};

  final TranscriptAdapter inner;

  /// The ids of the lines known to be a usage limit's own.
  final Set<String> _limits;

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => inner.settle(items);

  @override
  TranscriptEntry parse(String line) {
    final entry = inner.parse(line);
    if (entry is! ItemEntry) return entry;
    final item = entry.item;
    if (item.failureCause == InterruptionCause.usageLimit) _limits.add(item.id);
    return switch (entry.parentLine) {
      final parent?
          when item.kind == ChatItemKind.notice && _limits.contains(parent) =>
        const Skipped(),
      _ => entry,
    };
  }
}

/// A line's [entry], read apart (S758): what the chat's readers go over is
/// what was read there.
final class _ReadApart implements TranscriptAdapter {
  const _ReadApart(this.entry);

  final TranscriptEntry entry;

  @override
  List<String> get queueHints => const [];

  @override
  bool mayTellAnswer(String line) => false;

  @override
  bool maySay(String line) => true;

  @override
  String lineMarkOf(String itemId) => itemId;

  @override
  VersionNamed? versionOf(String line) => null;

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) => entry;
}

/// [inner], with each message from another agent naming its sender's chat.
final class _WithSenderChats implements TranscriptAdapter {
  _WithSenderChats(this.inner, this.senderChat, this.peerTerminal, this._names);

  final TranscriptAdapter inner;
  final int? Function(String terminal, DateTime at) senderChat;

  /// The terminal of the Claude session of a pid, when it wrote at a time.
  final String? Function(int pid, DateTime at) peerTerminal;

  /// The names other sessions' messages gave their sockets in the chat's
  /// transcripts, this read's and every other's.
  final Map<String, String> _names;

  /// This read's messages to a socket it had no name for yet, by item id.
  final _unnamed = <String, String>{};

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => [
    for (final item in inner.settle(items))
      switch (_unnamed[item.id]) {
        final socket? when _names.containsKey(socket) => item.copyWith(
          toName: _names[socket],
        ),
        _ => item,
      },
  ];

  @override
  TranscriptEntry parse(String line) => switch (inner.parse(line)) {
    final ItemEntry entry when entry.peer != null => entry.drawing(
      _withPeer(entry.item, entry.peer!),
    ),
    // Another agent's message, or several that Claude's box joined, your
    // words among them or not (L103, S697).
    final ItemEntry entry
        when [entry.item, ...entry.after].any(_fromTerminal) =>
      entry.drawing(_withSender(entry.item)).followedBy([
        for (final each in entry.after) _withSender(each),
      ]),
    final entry => entry,
  };

  static bool _fromTerminal(ChatItem item) =>
      item.kind == ChatItemKind.fromAgent && item.fromTerminal != null;

  /// [item], another agent's message from a terminal, with the chat that
  /// ran in it as it came; any other as it is.
  ChatItem _withSender(ChatItem item) => _fromTerminal(item)
      ? item.copyWith(fromChatId: senderChat(item.fromTerminal!, item.at))
      : item;

  /// [item], a message from or to another Claude session (S49), with the
  /// app's chat that session ran in when it was one, its terminal for a
  /// message from it; a message to a socket with the name a message from
  /// it gave in any read of the chat's, now or once this read settles.
  ChatItem _withPeer(ChatItem item, PeerSession peer) {
    final terminal = switch (peer.pid) {
      final pid? => peerTerminal(pid, item.at),
      null => null,
    };
    final chat = terminal == null ? null : senderChat(terminal, item.at);
    if (item.kind == ChatItemKind.fromAgent) {
      if ((peer.socket, item.fromName) case (final socket?, final name?)) {
        _names[socket] = name;
      }
      return item.copyWith(fromTerminal: terminal, fromChatId: chat);
    }
    final socket = peer.socket;
    final name = item.toName ?? (socket == null ? null : _names[socket]);
    if (name == null && socket != null) _unnamed[item.id] = socket;
    return item.copyWith(toName: name, toChatId: chat);
  }
}
