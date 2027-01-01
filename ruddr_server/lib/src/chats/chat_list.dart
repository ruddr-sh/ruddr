import 'dart:async';
import 'dart:convert';
import 'dart:math' show max;
import 'dart:io';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../keyed_reads.dart';
import '../reads_aside.dart' show CouldNot, ReadsOver, untilReadsOver;
import '../routines/routines.dart';
import '../server_clock.dart';
import '../state/state_service.dart';
import '../team/member_asks.dart';
import '../tells_in_order.dart';
import '../timing/call_timing.dart';
import '../timing/own_writes.dart';
import '../timing/timed_database.dart' show WriterTurns;
import '../transcripts/adapter.dart';
import '../transcripts/answered.dart' show isRowWords, rowTextOf;
import '../transcripts/chat_links.dart' show tellsArtifact;
import '../transcripts/chat_tail.dart';
import '../transcripts/last_words.dart';
import '../transcripts/launch_reads.dart' show LeftRun, RunsNow;
import '../transcripts/run_ledger.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/pager.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/subagent_runs.dart';
import '../transcripts/summary.dart';
import '../transcripts/transcript_order.dart';
import '../transcripts/transcript_place.dart';
import '../transcripts/transcript_service.dart';
import '../transcripts/turn_failures.dart' show TurnFailure;
import '../units/units.dart' show Units;
import 'chat_artifacts.dart';
import 'start_reads.dart';
import 'row_reads.dart';
import '../agents/agent_programs.dart';
import '../agents/hc_word.dart';
import '../agents/model_lists.dart';
import '../agents/settings_file.dart';
import '../decisions/decision_service.dart' show DecisionService;

/// A chat's threads as its row tells them ([ChatList.setThreads]): the
/// one with its news, null for none (S94); whether it has any, open or
/// resolved; and how many wait on you, as its Threads door counts them
/// (S377).
typedef ChatThreads = ({ChatThread? news, bool any, int waiting});

/// The lines of Ruddr's a chat's row names as its line (S380; shell.md,
/// *Changed by Quiet chats*): a usage limit's, its wait's and its switch's
/// to another subscription (S204, S221), a lost connection's run (S244),
/// which its thread draws in the place of its agent's failure, and its
/// agent's last words where your PC's disk took none, or that it stopped as
/// it did (S749; [ChatList.lastWords]).
const _ruddrRowLines = {
  ChatItemKind.limitReached,
  ChatItemKind.limitWait,
  ChatItemKind.switchedSubscription,
  ChatItemKind.lostConnection,
  ChatItemKind.assistantText,
  ChatItemKind.diskOutage,
};

/// The rail's rows (SPEC §12.3; shell.md, One list by activity, Quiet
/// marks): every chat with its agent's status, its latest message, when its
/// The rail's rows (SPEC §12.3; shell.md, One list by activity, Quiet
/// marks): every chat with its agent's status, its latest message, when its
/// transcript last changed, the command it runs, when its agent last
/// answered you and when you last saw it (S82), when it last had
/// something for you (S89), and whether its record holds an artifact
/// (S113). Read from the transcripts' end, then kept up by a live tail per
/// live agent, in memory only (§6); its artifacts from what its Pages keeps
/// of the record ([readArtifacts]), which each project's are kept from too
/// ([artifacts]; S171).
///
/// A row is read from its transcripts once, then kept current by its tail.
/// A snapshot reads again only the chats whose transcripts changed since
/// (a path, a length or a modification time), and an ended chat is read
/// once per server start. Its headline comes from the chat's state.
///
/// What each row read of its transcripts, its line, its times, its
/// context, its title and what it runs, is kept in [reads] as it changes
/// (S301; startup.md, *The server keeps each chat row's last read*): a
/// start serves each row as it was ([restore]), and reads only what its
/// transcripts gained since, each from where its last read reached.
/// (S301; startup.md, *The server keeps each chat row's last read*): a
/// start serves each row as it was ([restore]), and reads only what its
/// transcripts gained since, each from where its last read reached.
final class ChatList {
  ChatList({
    required this.agents,
    required this.transcripts,
    this.settings = const {},
    this.state,
    this.asks,
    this.titles,
    this.reads,
    OwnWrites? writes,
    this.keepAfter = const Duration(seconds: 2),
    this.tailPace,
    int? startReadsAtOnce,
    Future<void> Function()? startPace,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {}) {
    _keeping = OwnWrite(
      writes ?? OwnWrites(WriterTurns()),
      _keepChanged,
      after: keepAfter,
      within: keepWithin,
      timer: timer,
    );
    startReads = StartReads(
      activityOf: (chatId) => switch (_rows[chatId]) {
        final row? => activityOf(row),
        null => null,
      },
      atWork: agents.atWorkOf,
      coordinatorOf: (chatId) => agents.chat(chatId)?.coordinatorChatId,
      atOnce: startReadsAtOnce,
      pace: startPace,
    );
    // What its rules read of a session's turns (S85, S133): one that has
    // had none has nothing to compact, as its transcripts, once read, tell.
    agents
      // Where what the server does stands among each chat's lines (S674),
      // and what they tell past there, which what was left going or typed
      // settles against (§21).
      ..placeOf = transcripts.placeOf
      ..readSince = transcripts.readSince
      ..comesAfter = transcripts.comesAfter
      ..hadTurn = ((chatId) => lastTurnEndedAtOf(chatId) != null)
      ..titleOf = _titledOf
      ..showsAt = startReads.placeOf
      ..titleBack = _titleBack
      ..turnsRead = transcriptsRead
      ..leftRunning = transcripts.leftRunning
      ..callsAtEnd = transcripts.callsAtEnd
      ..loopDroppedOnResume = transcripts.loopDroppedOnResume
      ..goalActiveAtEnd = transcripts.goalActiveAtEnd
      ..goalStopped = transcripts.goalStopped
      ..goalNow = transcripts.goals;
    transcripts.isAtWork = isAtWork;
  }

  final AgentService agents;
  final TranscriptService transcripts;

  /// The chats' state, whose headlines the rows carry (quiet.md, The row
  /// shows the headline); none without it.
  final StateService? state;

  /// The routines agents set, which each row's door stands on (S682;
  /// [Routines.any]); none without it. Set before the rows are.
  Routines? routines;

  /// What [seen] waits for before it writes: the update that put this server
  /// in, while it can still be taken back (S871; WayBack.settled). Null for
  /// nothing, and without it.
  Future<void>? Function()? writesStay;

  /// The agents' last words where your PC's disk took none (S749), which a
  /// row's line names; none without it. Set before the rows are.
  LastWords? lastWords;

  /// The numbers of the issues started in a chat, oldest first, which its
  /// row names (S579; [ChatListRow.issues]): the decisions', once they
  /// are; none without it. A move of them comes through [issuesMoved].
  List<int> Function(int chatId)? issuesOf;

  /// What you gave a chat last to work on, a PR's review or an issue, as its
  /// row says it until someone writes there, and when (S900): the decisions',
  /// once they are; none without it. A move of it comes through
  /// [issuesMoved].
  ({DateTime at, String words})? Function(int chatId)? givenOf;

  /// Each agent's own settings, by its kind, for the context windows they
  /// give its models (§22; AgentProgram.windowInSettings); none without.
  final Map<AgentKind, AgentSettings> settings;

  /// The members' asks (S55), whose forwards a member's Allow?s and stop
  /// carry; none without it.
  final MemberAsks? asks;

  /// Where each agent keeps its sessions' titles beside their transcripts
  /// (S197): a chat's row takes its session's from there as its agent
  /// names it, whether it runs or not. None without it, but the titles
  /// the transcripts tell.
  final SessionTitles? titles;

  /// Each chat's sessions, newest last, as its transcripts were last read
  /// and its tail moved since: what its title is sought for in its
  /// agent's index ([titles]), with the one it holds ([_sessionsOf]).
  final _sessions = <int, List<String>>{};
  final _titleChanges = <StreamSubscription<String>>[];

  /// Where each row's read is kept as it changes (S301); none keeps none,
  /// and a start reads every row whole.
  final RowReads? reads;

  /// How long a row's change waits before its read is kept, so a busy
  /// chat's lines are kept a few at a time.
  final Duration keepAfter;

  /// How long a row's change waits at most, however busy the database is:
  /// what a start after a crash reads again (S811; [OwnWrites]).
  static const keepWithin = Duration(seconds: 10);

  /// Waited for before each live chat's tail opens, as a test holds one
  /// opening; none waits in the server.
  final Future<void>? Function(int chatId)? tailPace;

  /// The start's reads of the chats' transcripts, in one order (S520):
  /// each live chat's tail as it opens, and each row's reads of its
  /// transcripts' end, the most recently active chat's first,
  /// [StartReads.fewAtOnce] at once unless a test gives how many
  /// (`startReadsAtOnce`; S715), a chat a device shows going first
  /// ([seen]), each device's stream's builds of the chats' models in an
  /// order alike (StartReads.alike). A test's `startPace` is waited for
  /// before each is taken. The warming waits for them all (ChatWarming).
  late final StartReads startReads;

  final DateTime Function() _now;

  final void Function(String message) _log;

  /// Each row's read as the server's start found it kept ([restore]),
  /// which its row is served from until its transcripts are read past it.
  final _restored = <int, ChatRowRead>{};

  /// Where each row's last read reached in its transcripts, newest last:
  /// the kept one's, then each read's after it that found words (S401).
  /// The next reads past it.
  final _marks = <int, List<TranscriptMark>>{};

  /// Whether each chat's session's transcript ends at rest (S233), or in a
  /// turn nobody asked anything in (S782), for the session named, as its tail
  /// or its read last told; with where the turn open there began, as this
  /// server's read found it (S732), and where its agent ended the newest by
  /// itself, as this server heard it (S852).
  final _atRest =
      <
        int,
        ({
          bool atRest,
          TranscriptPlace? endedIn,
          TranscriptPlace? turnIn,
          String? of,
        })
      >{};

  /// When each chat's newest turn ended short, as its tail or its read
  /// last told.
  final _failedAt = <int, DateTime>{};

  /// Where the newest line read of each chat's transcripts of each kind its
  /// row keeps stands (S674): what its tail tells and what a read of their
  /// end finds come in either order, and the later by its place stands,
  /// whatever its date. None of a kind it read none of.
  final _newest = <int, Map<SummaryPart, PlacedLine>>{};

  /// Takes chat [chatId]'s line at [place], dated [at], as its newest of
  /// [part], unless one it took comes after it, each in its stretch of the
  /// chat's transcripts ([TranscriptService.comesAfter]). Returns whether it
  /// stands, as one read again does.
  bool _takes(
    int chatId,
    SummaryPart part,
    TranscriptPlace place,
    DateTime at,
  ) {
    final newest = _newest[chatId] ??= {};
    final line = (place: place, at: at);
    if (newest[part] case final kept?
        when transcripts.comesAfter(chatId, kept, line)) {
      return false;
    }
    newest[part] = line;
    return true;
  }

  /// Where the line of chat [chatId]'s newest turn's end stands (S674); null
  /// while none is known.
  TranscriptPlace? endPlaceOf(int chatId) =>
      _newest[chatId]?[SummaryPart.ended]?.place;

  /// Whether chat [chatId]'s newest turn's end comes after [done], what was
  /// done among its transcripts' lines (S674); null while none is known.
  bool? endedPast(int chatId, PlacedLine done) =>
      switch (_newest[chatId]?[SummaryPart.ended]) {
        final ended? => transcripts.comesAfter(chatId, ended, done),
        null => null,
      };

  /// Whether a turn's [event] of chat [chatId]'s transcripts is an earlier
  /// process's than its agent's (S701): its line stands in a transcript this
  /// one never wrote ([AgentService.transcriptsOn]), as a fresh start's or
  /// another agent's before it, or stood in its own before it launched
  /// ([m.TerminalRec.resumedAt]). By its place, never its date. A process
  /// started again on its transcript finds there the stop that ended the one
  /// before it, and its tail may read it as its first words: that stop is
  /// never its own. False for what no line tells, as hc's own error, and
  /// with no agent that runs.
  bool ofEarlierRun(int chatId, TailEvent event) {
    final place = _placeOf(event);
    final live = agents.recordOf(chatId)?.liveTerminal;
    if (place == null || live == null) return false;
    if (!agents.transcriptsOn(chatId).contains(place.path)) return true;
    return switch (live.resumedAt) {
      (:final path, :final offset) =>
        path == place.path && place.offset < offset,
      null => false,
    };
  }

  /// Whether [back], a failure read back from chat [chatId]'s transcripts
  /// ([_failedTurnBack]), is an earlier process's ([ofEarlierRun]). By its
  /// date, as before S701, where its agent's record keeps no place its
  /// process went on from in a session of an earlier one's: launched by a
  /// server from before it, or brought in with a transcript the server
  /// writes itself.
  bool _backOfEarlierRun(int chatId, TailTurnFailed back) {
    if (ofEarlierRun(chatId, back)) return true;
    final record = agents.recordOf(chatId);
    if (record?.liveTerminal?.resumedAt != null ||
        (record?.beganItsSession ?? false)) {
      return false;
    }
    final started = agents.startedAt(chatId);
    return started == null || back.failure.at.isBefore(started);
  }

  /// Where the line that told a turn's [event] stands; null for none.
  static TranscriptPlace? _placeOf(TailEvent event) => switch (event) {
    TailTurnFailed(:final place) => place,
    TailTurnFinished(:final place) ||
    TailTurnStarted(:final place) ||
    TailTurnBegan(:final place) ||
    TailTurnInterrupted(:final place) => place,
    _ => null,
  };

  /// The transcript each row's session began in (S95), whose start its
  /// time was read from.
  final _sinceOf = <int, String>{};

  /// Each row's read as last kept, encoded, so an unchanged one isn't
  /// kept again; the rows changed since, and the reads a stop took of them
  /// ([keepNow]); and their keep, one for them all, whose timers a test
  /// holds (S461).
  final _kept = <int, String>{};
  final _changed = <int>{};
  final _toKeep = <int, ChatRowRead>{};
  late final OwnWrite _keeping;
  final _rows = <int, ChatListRow>{};
  final _running = <int, Map<String, ChatItem>>{};

  /// Each chat's newest words, yours or its agent's, never a failure's
  /// (S380; [isRowWords]), as its tail, its reads and its kept read told
  /// them: what its row's line names unless a newer line of Ruddr's or its
  /// headline does ([_lineOf]).
  final _words = <int, ChatItem>{};

  /// What runs under each chat's agent that hasn't reported back, the
  /// commands it left running (S58) and its subagents at work (S975), oldest
  /// first, as its transcript told: its record's tasks' latest read
  /// ([AgentService.readBackground]), never what decides a task's end.
  final _background = <int, RunsNow>{};

  /// What each chat's subagents tell beside that, by their own transcripts,
  /// for the one its agent writes now (S975).
  final _subagents = <int, ({String transcript, SubagentRuns runs})>{};

  /// Each chat whose agent's runs moved ([runsOf]), as they do (S976).
  Stream<int> get runsMoved => _runsMoved.stream;
  final _runsMoved = TellsInOrder<int>();

  /// What runs under [chatId]'s agent now (S976): all of it, the oldest first,
  /// as its row lists it ([_backgroundOf]); the own record of each subagent's
  /// that's found, by its id; and the subagents its session started last, those
  /// that ended too. Null while its agent is live and nothing told yet.
  ({
    List<LeftRun> atWork,
    List<RanRun> ran,
    Map<String, SubagentRecord> records,
  })?
  runsOf(int chatId) {
    final now = _background[chatId];
    if (now == null && agents.recordOf(chatId)?.liveTerminal != null) {
      return null;
    }
    final subagents = _subagents[chatId]?.runs;
    return (
      atWork: subagents?.all ?? now?.runs ?? const [],
      ran: now?.ran ?? const [],
      records: subagents?.recordsFound ?? const {},
    );
  }

  /// Whether [run], a subagent's of chat [chatId]'s whose end its agent doesn't
  /// tell, is at work now, in the session of its transcript [on], the newest for
  /// none (S976). Null while nothing says: as the server starts, and of one that
  /// started since this list read that transcript.
  bool? isAtWork(int chatId, LeftRun run, {String? on}) {
    if (!agents.isLoaded) return null;
    final runs = runsOf(chatId);
    if (runs == null) return null;
    if (runs.atWork.any(run.isSameRun)) return true;
    final now = _background[chatId];
    // No process of its agent's, or on another session by now.
    if (now == null ||
        (on != null && now.transcript != null && on != now.transcript)) {
      return false;
    }
    final isRead =
        run.since.isBefore(now.since) ||
        now.ran.any((ran) => ran.run.isSameRun(run));
    return isRead ? false : null;
  }

  /// Each chat's read of its background commands under way, the next one
  /// after it, or after its drop (S274).
  final _backgroundReads = <int, Future<void>>{};

  /// Each chat's reads of its background commands, by its id: one under
  /// way as its transcript switched, as its agent ended, its tail with it,
  /// or as the chat went, is dropped and shows none (S185, S274; SPEC
  /// §12.5), the read after it the new one's.
  final _commandReads = KeyedReads<int, Null>((_) => null);
  final _tails = <int, ChatTail>{};

  /// Each chat's newest turn event its tail told: its start, its end, an
  /// interrupt or a failure (S219), what hc's error on it is read against
  /// ([_lastTurnOf]); with the terminal its agent ran in as it was told.
  final _lastTurn = <int, ({TailEvent event, String? on})>{};

  /// Keeps [event] as chat [chatId]'s newest turn event.
  void _keepLastTurn(int chatId, TailEvent event) => _lastTurn[chatId] = (
    event: event,
    on: agents.recordOf(chatId)?.liveTerminal?.address,
  );

  /// Chat [chatId]'s newest turn event of the process its agent runs in now;
  /// null for none, as while the newest told is still an earlier one's
  /// (S701): by its line's place ([ofEarlierRun]), and one no line tells, as
  /// hc's own error, by the terminal it was told of.
  TailEvent? _lastTurnOf(int chatId) {
    final last = _lastTurn[chatId];
    if (last == null) return null;
    final (:event, :on) = last;
    final own = _placeOf(event) == null
        ? on == agents.recordOf(chatId)?.liveTerminal?.address
        : !ofEarlierRun(chatId, event);
    return own ? event : null;
  }

  /// The terminal and error each chat's transcript is being read up to.
  final _readingTo = <int, (String, int)>{};

  /// Each chat whose hc error waits for the end of the turn its transcript
  /// shows open (S244; [_readToError]), by the error it waits with.
  final _toTurnEnd = <int, (String, int)>{};

  /// The sign-in each chat's agent was last read held at (S384;
  /// [_readSignIn]): its terminal, and when hc's block on it began.
  final _signInRead = <int, (String, DateTime)>{};

  /// The lines of its agent's own failures each chat's turn drew since it
  /// began, in order, as its adapter marks them ([ChatItem.failureCause]),
  /// which its program reads at hc's error (S359; [_stopAtError]).
  final _tries = <int, List<ChatItem>>{};

  /// The coordinators whose pause was asked while their team's starts
  /// close, before their records take it ([pauseAsked]).
  final _pausesAsked = <int>{};

  final _opening = <int>{};

  /// The last message each chat's row said as one that waits for its agent
  /// ([_waitingOf]) that its transcript took: Claude writes one in its own
  /// queue before its line, which the row says once it comes, as newer.
  final _took = <int, ChatItem>{};

  /// What each chat's row was last read from: its transcripts' paths,
  /// lengths and modification times.
  final _readFrom = <int, String>{};

  /// How many titles each chat's tail has told, so a summary read across
  /// one doesn't put back an older title.
  final _titles = <int, int>{};

  /// How many summaries of each chat began ([_summarize]), and the one of
  /// them, by that count, that landed last: one that ends after a summary
  /// begun after it landed puts back none of what it read, older than what
  /// that one read, as the title of a session resumed before another
  /// (S474).
  final _summariesBegun = <int, int>{};
  final _summaryLanded = <int, int>{};

  /// How many windows each chat's tail has told (S348), so a summary read
  /// across one doesn't put back an older window.
  final _windows = <int, int>{};

  /// Each chat's agent's latest title, which its row shows while you have
  /// given it no name of yours (§19).
  final _title = <int, String>{};

  /// Each chat's agent's context, from its transcripts (§22).
  final _context = <int, _Context>{};

  /// Each chat's threads as the threads told them ([setThreads]): the
  /// one with its news (S94), whether it has any, and how many wait on
  /// you (S377); none for a chat with none.
  final _threadsOf = <int, ChatThreads>{};

  /// Each chat's threads where its agent answered words of yours, and you
  /// haven't read its answer (S356), as the decisions told them; none for
  /// a chat with none.
  final _answeredThreads = <int, List<AnsweredThread>>{};

  /// Each chat's reads of when its session began (S95), by its id, one
  /// at a time: one under way as its transcript switched, or as the chat
  /// went, is dropped and writes none (S185; SPEC §12.5), and the new
  /// one's is read beside it.
  final _sessionReads = KeyedReads<int, Null>((_) => null);

  /// The unit the member in each chat has in hand ([followUnits]); none
  /// without it.
  ChatUnit? Function(int chatId)? _unitOf;

  /// Whether each chat's record is read for its artifacts ([readArtifacts]).
  var _readsArtifacts = false;

  /// The reads of the chats' records for their artifacts (S113), one chat
  /// at a time, the next after the last.
  var _artifactReads = Future<void>.value();

  /// Every chat's artifacts, kept for its project's (S171): read as the
  /// rows' are ([readArtifacts]), and again as a tail tells one.
  /// Brings a session's transcript, one the server writes itself, to what
  /// its mirror gives now before its row is read (S348;
  /// TranscriptMirrors.catchUp): one stopped before a change of what its
  /// mirror gives, as the window a Grok session runs with, reads it too.
  /// None while the server writes no transcripts.
  Future<void> Function(AgentKind kind, String session)? catchUp;

  late final artifacts = ChatArtifacts(
    agents: agents,
    links: transcripts.links,
    isFollowed: transcripts.isFollowed,
    log: _log,
  );

  final _changes = TellsInOrder<ChatListEvent>();

  /// What each chat's live tail tells, as it tells it ([tailEvents]).
  final _tailEvents = TellsInOrder<({int chatId, TailEvent event})>();

  StreamSubscription<FleetEvent>? _fleet;
  StreamSubscription<ChatChange>? _chatChanges;
  StreamSubscription<int>? _headlines;
  StreamSubscription<int>? _routines;
  StreamSubscription<LiveLine>? _ruddrLines;
  StreamSubscription<({int chatId, String id})>? _heldGone;
  StreamSubscription<({int chatId, String id})>? _linesGone;
  StreamSubscription<int>? _asked;
  StreamSubscription<int>? _answers;
  StreamSubscription<TeamUnit>? _unitSteps;
  StreamSubscription<AgentMovedEvent>? _moved;
  StreamSubscription<AgentKind>? _models;
  StreamSubscription<AgentKind>? _toldOwn;

  /// What each agent starts on with nothing named, as the devices were last
  /// told to read it ([startsOnMoved]).
  final _startsOn = <AgentKind, StartsOn?>{};

  /// [_hereNow] as the devices were last told it, or as it stood as the list
  /// started.
  var _here = '';

  /// Each chat whose sends a start types again, as it starts and ends
  /// (S307; [caughtUp]).
  StreamSubscription<int>? _retypes;
  var _summarizing = false;
  var _summarizeAgain = false;
  var _closed = false;

  /// The rows [start] builds, with their agents from hc's first snapshot
  /// and their stops once the server's state is whole ([AgentService.ready]),
  /// and what they show from their kept reads (S301), or, with none kept,
  /// from the database alone (S840): [watchList] waits for them, or for
  /// [close], and for no transcript.
  final _ready = Completer<void>();
  var _isReady = false;

  /// Done once the rows are ready and each read its transcripts' end once
  /// ([summarized]).
  final _summarized = Completer<void>()..future.ignore();

  /// The server stops before each row read its transcripts' end: who waits
  /// for that, or for one's alone, hears so, and goes no further ([summarized],
  /// [readOnce]; S983).
  void _readsOver(ReadsOver error) {
    if (!_summarized.isCompleted) _summarized.completeError(error);
    for (final read in _awaitsRead.values) {
      read.completeError(error);
    }
    _awaitsRead.clear();
  }

  /// The chats whose transcripts' end was read once since the server started,
  /// what it told their records told too, or whose read gave up; and what waits
  /// for one's ([readOnce]).
  final _onceRead = <int>{};
  final _awaitsRead = <int, Completer<void>>{};

  /// Done once the list began ([start]), or closed: what a start recovers of
  /// the chats comes after it (S840), each chat's apart, behind a gate that only
  /// what shows that chat waits for (ThreadIndex.catchingUp).
  Future<void> get begun => _begun.future;
  final _begun = Completer<void>();

  /// Reads back what each row last read of its transcripts, as [reads]
  /// kept it (S301): [start] builds each row from it, and the first read
  /// of its transcripts reads only what they gained since. Call it once the
  /// agents' chats are loaded, before hc's first word: what the records decide
  /// at it reads them ([contextTokensOf], [lastTurnEndedAtOf]). A read that
  /// fails leaves every row to be read whole, as with no [reads].
  Future<void> restore() async {
    final reads = this.reads;
    if (reads == null) return;
    final List<ChatRowRead> kept;
    try {
      kept = await reads.load();
    } on Object catch (error) {
      _log('could not read back the rows\' reads: $error');
      return;
    }
    for (final read in kept) {
      final chatId = read.chatId;
      if (agents.chat(chatId) == null) continue;
      _restored[chatId] = read;
      // One kept before S674 tells no places: its start reads whole.
      final placed = read.lineAt == null || read.lineIn != null;
      final marks = _marks[chatId] = placed ? read.readFrom : const [];
      if (marks.lastOrNull case final last?) {
        // What it holds stands by where that read reached.
        final reached = (
          place: TranscriptPlace.readTo(last.path, last.readTo),
          at: read.lineAt ?? read.at,
        );
        _newest[chatId] = {
          for (final part in [
            SummaryPart.message,
            SummaryPart.words,
            SummaryPart.context,
            SummaryPart.answered,
          ])
            part: reached,
          SummaryPart.line: ?_placed(read.lineIn, read.lineAt),
          SummaryPart.ended: ?_placed(
            read.lastTurnEndedIn,
            read.lastTurnEndedAt,
          ),
          SummaryPart.failed: ?_placed(
            read.lastTurnFailedIn,
            read.lastTurnFailedAt,
          ),
        };
      }
      if (read.latestWords case final words?) _words[chatId] = words;
      if (read.title case final title?) _title[chatId] = title;
      _context[chatId] = _Context()
        ..tokens = read.contextTokens
        ..at = read.contextAt
        ..model = read.contextModel
        ..window = read.contextWindow
        ..lastTurnEndedAt = read.lastTurnEndedAt
        ..lineAt = read.lineAt;
      if (read.running case final running? when running.isNotEmpty) {
        _running[chatId] = {
          for (final call in running) call.toolCallId ?? call.id: call,
        };
      }
      if (read.atRest case final atRest?) {
        _atRest[chatId] = (
          atRest: atRest,
          endedIn: null,
          turnIn: null,
          of: read.restOf,
        );
      }
      if (read.lastTurnFailedAt case final at?) _failedAt[chatId] = at;
      if (read.sinceOf case final key?) _sinceOf[chatId] = key;
      _kept[chatId] = _encoded(read);
    }
  }

  /// The line dated [at] that a kept read says stands in [kept]
  /// ([TranscriptPlace.toString]); null for none.
  static PlacedLine? _placed(String? kept, DateTime? at) =>
      switch ((TranscriptPlace.parse(kept), at)) {
        (final place?, final at?) => (place: place, at: at),
        _ => null,
      };

  /// Keeps [chatId]'s row's read, with every other that changed meanwhile,
  /// once [keepAfter] passed since the first change not kept yet and nobody
  /// waits for the database, and [keepWithin] at the latest ([OwnWrites]).
  void _keep(int chatId) {
    if (reads == null || _closed || !_rows.containsKey(chatId)) return;
    _changed.add(chatId);
    _keeping.owe();
  }

  /// Keeps now what each row read and hasn't kept yet, as the server
  /// stops, its tail's lines that changed nothing on it included, and
  /// returns once they're kept. Once the list is stopped, it keeps nothing
  /// more ([close]), and returns once what it was keeping is kept.
  Future<void> keepNow() {
    if (reads != null && !_closed) {
      _changed.addAll(_rows.keys);
      _take();
      _keeping.owe();
    }
    return _keeping.now();
  }

  /// Takes the read of each row that changed since it was last kept.
  void _take() {
    for (final chatId in _changed) {
      final read = _readOf(chatId);
      if (read == null) continue;
      final encoded = _encoded(read);
      if (_kept[chatId] == encoded) continue;
      _kept[chatId] = encoded;
      _toKeep[chatId] = read;
    }
    _changed.clear();
  }

  /// Keeps the read of each row that changed, in one write.
  Future<void> _keepChanged() async {
    _take();
    final reads = _toKeep.values.toList();
    _toKeep.clear();
    if (reads.isEmpty) return;
    try {
      await this.reads!.keep(reads);
    } on Object catch (error) {
      for (final read in reads) {
        _kept.remove(read.chatId);
      }
      _log('could not keep ${reads.length} rows\' reads: $error');
    }
  }

  /// What [chatId]'s row read of its transcripts, as it's kept; none for
  /// a row it doesn't have.
  ChatRowRead? _readOf(int chatId) {
    final row = _rows[chatId];
    if (row == null) return null;
    final context = _context[chatId];
    final rest = _atRest[chatId];
    return ChatRowRead(
      chatId: chatId,
      // Where its reads reached, kept only with the words they found
      // (S380, S401; [_summarize]): with no words known, none, so the next
      // start reads again, the latest message the last server kept
      // standing for them meanwhile ([_lineOf]).
      readFrom: _words[chatId] == null ? const [] : _reachOf(chatId),
      latestMessage: row.latestMessage,
      latestMessageAt: row.latestMessageAt,
      latestWords: _words[chatId],
      latestLineAt: row.latestLineAt,
      title: _title[chatId],
      contextTokens: context?.tokens,
      contextAt: context?.at,
      contextModel: context?.model,
      contextWindow: context?.window,
      lastTurnEndedAt: context?.lastTurnEndedAt,
      lineAt: context?.lineAt,
      lastTurnFailedAt: _failedAt[chatId],
      lastTurnEndedIn: _newest[chatId]?[SummaryPart.ended]?.place.toString(),
      lastTurnFailedIn: _newest[chatId]?[SummaryPart.failed]?.place.toString(),
      lineIn: _newest[chatId]?[SummaryPart.line]?.place.toString(),
      atRest: rest?.atRest,
      restOf: rest?.of,
      running: [...?_running[chatId]?.values],
      sessionSince: row.sessionSince,
      sinceOf: _sinceOf[chatId],
      hasArtifacts: row.hasArtifacts,
      at: _now().toUtc(),
    );
  }

  /// Where [chatId]'s row's reads reached in each of its transcripts, its
  /// live tail's included, which reads past where the last read of their
  /// ends reached (S301), and which the row keeps as its tail goes. The
  /// tail's reach counts once what came before its start was read too: by
  /// the tail itself, from the start, or by a read of the transcript's end
  /// that reached its start.
  List<TranscriptMark> _reachOf(int chatId) {
    final marks = _marks[chatId] ?? const <TranscriptMark>[];
    final tail = _tails[chatId];
    final path = tail?.path;
    if (tail == null || path == null) return marks;
    final mark = marks.where((mark) => mark.path == path).firstOrNull;
    final readTo = tail.readTo;
    final whole =
        tail.startedAt == 0 || (mark != null && mark.readTo >= tail.startedAt);
    if (!whole || readTo <= (mark?.readTo ?? 0)) return marks;
    return [
      for (final other in marks)
        if (other.path != path) other,
      TranscriptMark(
        path: path,
        size: max(readTo, mark?.size ?? 0),
        readTo: readTo,
      ),
    ];
  }

  /// [read] encoded but for when it was kept, which tells nothing of it.
  static String _encoded(ChatRowRead read) =>
      jsonEncode(read.copyWith(id: null, at: DateTime.utc(0)).toJson());

  /// Marks chat [chatId] seen by you now (S82; AgentService.seen), as a
  /// device shows it and as it stops showing it. With [shows], one that
  /// shows from now on (S520): its reads go first among the start's
  /// ([startReads]), and the warming waits for its tail to open and its
  /// turn, as its model reads it, to be read
  /// (TranscriptService.openTurn); one that stopped showing takes its
  /// place among the others' again. One whose transcript the server writes
  /// itself is caught up first ([_openTurn]). Each [device], the paired app
  /// that sees it (null for none), shows one chat at a time, its stream's
  /// models built by it alone (ChatModels). [upTo] says what it had drawn
  /// (S830; AgentService.seen). It's marked once what's written stays
  /// ([writesStay]); that it shows waits for no update (S840).
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> seen(
    int chatId, {
    bool? shows,
    int? device,
    DateTime? upTo,
  }) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) case final chat?) {
      switch (shows) {
        case true:
          startReads.show(chatId, device: device);
          untilReadsOver(startReads.opening(chatId, () => _openTurn(chat)));
        case false:
          startReads.hide(chatId, device: device);
        case null:
      }
    }
    if (writesStay?.call() case final stays?) {
      await CallTiming.timed(
        CallPart.update,
        () => CallTiming.waiting(() => stays),
      );
    }
    await agents.seen(chatId, upTo: upTo);
  }

  /// The transcripts of the chats the devices show, whose long reads go before
  /// the other chats' (S945; firstReadApart).
  Iterable<String> get transcriptsShown =>
      startReads.shown.expand(transcripts.pathsHeld);

  /// Reads [chat]'s turn as its model reads it, for a device that shows it;
  /// for one whose transcript the server writes itself, once that is caught
  /// up and its row read of it ([catchUp]): what its mirror waits for is
  /// tried for at once, and what it missed is in the turn (S575).
  Future<void> _openTurn(Chat chat) async {
    if (_mirrored(chat)) await _summarize(chat, unlessUnchanged: true);
    await transcripts.openTurn(chat.id!);
  }

  bool _mirrored(Chat chat) =>
      catchUp != null && programOf(chat.agentKind)?.mirror != null;

  /// Reads each chat whose transcript the server writes itself again, as
  /// what their mirror's reader runs on came (S575): what each missed
  /// meanwhile goes into its row and its turn, whether its agent runs or
  /// ended, in the start's order ([startReads]).
  Future<void> readMirrored() => Future.wait([
    for (final chat in agents.chats.values.toList())
      if (_mirrored(chat))
        startReads.run(chat.id!, () async {
          if (!_closed) await _openTurn(chat);
        }),
  ]);

  /// Builds the rows and starts following the fleet and the headlines.
  /// Call it after the agent service started.
  void start() {
    for (final chat in agents.chats.values) {
      _rows[chat.id!] = _emptyRow(chat, _membersOf(chat.id!));
    }
    artifacts.start();
    _fleet = agents.watchFleet().listen(_onFleet);
    _chatChanges = agents.chatChanges.listen(_onChat);
    _moved = agents.moved.listen(_onMoved);
    _retypes = agents.sendOnce.retypes.listen(_tellTailMoved);
    agents.chatsAwaitingLine.forEach(_readLate);
    _headlines = state?.headlineChanges.listen(_onHeadline);
    _routines = routines?.moved.listen(_onRoutines);
    _ruddrLines = agents.liveLines.listen(_onRuddrLine);
    agents.goesIn = _goesIn;
    _heldGone = agents.heldGone.listen((gone) => _onHeld(gone.chatId));
    _linesGone = agents.linesGone.listen((gone) => _onHeld(gone.chatId));
    _asked = asks?.changes.listen(_onAsk);
    _models = agents.models?.reads?.changes.listen(_onModels);
    for (final AgentProgram(:kind) in agentPrograms) {
      _startsOn[kind] = agents.models?.startsOnOf(kind);
    }
    _here = _hereNow;
    _toldOwn = agents.models?.own?.changes.listen(startsOnMoved);
    for (final kind in AgentKind.values) {
      if (titles?.indexOf(kind) case final index?) {
        _titleChanges.add(index.titled.listen(_onTitled));
      }
    }
    if (!_begun.isCompleted) _begun.complete();
  }

  /// [kind]'s agent listed its models anew: each of its chats' rows names
  /// what it runs on, and the pick that waits, again from their ids
  /// against that list, as a model is its id (L428), the rows that changed
  /// told. A chat on gpt-6.1-astra reads gpt-6.1-astra, not astra, once
  /// Codex lists gpt-6.2-astra, astra's now. So does each chat that [kind]
  /// is picked to take over, by what it would start on (S743). What the agent
  /// can do may have changed with them, as whether its goal is set (S534), or
  /// what it starts on: each device's told.
  void _onModels(AgentKind kind) {
    _startsOn[kind] = agents.models?.startsOnOf(kind);
    _tellAgents();
    for (final MapEntry(key: chatId, value: row) in [..._rows.entries]) {
      if (row.agentKind != kind && row.nextAgent?.agentKind != kind) continue;
      _update(
        chatId,
        row.copyWith(
          runsOn: agents.runsOnOf(chatId),
          pick: agents.pickOf(chatId),
          nextAgent: agents.nextAgentOf(chatId),
        ),
      );
    }
  }

  /// Each device is told the agents as they're described now.
  void _tellAgents() {
    _here = _hereNow;
    _tell(_agentsNow);
  }

  /// Each agent's descriptor as it is now, for the apps that follow the list.
  ChatListEvent get _agentsNow => ChatListEvent(
    kind: ChatListEventKind.agents,
    agents: descriptorsOf(agents.models?.reads, here: agents.here),
  );

  /// Which agents this machine has, or which of them are signed in, may have
  /// changed (A652; AgentsHere), as one was added or its login read: each
  /// device is told, where it did.
  void agentsHereMoved() {
    if (_here != _hereNow) _tellAgents();
  }

  /// Whether each agent of the registry is here and signed in, in its order.
  String get _hereNow => [
    for (final AgentProgram(:kind) in agentPrograms)
      '${agents.here?.has(kind)} ${agents.here?.signedIn(kind)}',
  ].join(', ');

  /// What [kind]'s agent starts on with nothing named may have changed (S743;
  /// [ModelLists.startsOnOf]), as its settings were written, by a pick it
  /// saved too, a session told it, or its plan was found to leave a model
  /// out. Each device is told, and the rows of the chats it's picked to take
  /// over name it, only where it did: once a change, whatever told it.
  void startsOnMoved(AgentKind kind) {
    if (_startsOn[kind] != agents.models?.startsOnOf(kind)) _onModels(kind);
  }

  /// Reads every chat's record once for its artifacts (S113;
  /// ChatListRow.hasArtifacts), and each chat made or brought in from then
  /// on, and again as a chat's tail starts or moves to another transcript,
  /// whose earlier lines it never tells, or ends with its agent, its last
  /// lines maybe unread (S171): in the background, after hc's
  /// first snapshot, the most
  /// recently active first, one chat at a time, as its Pages reads it
  /// (S103), so a chat whose reading is kept reads only what was added
  /// since. Call it once, after [start].
  void readArtifacts() {
    _readsArtifacts = true;
    _artifactReads = _artifactReads.then((_) => _ready.future).then((
      _,
    ) async {
      for (final row in rows) {
        await _readArtifacts(row.chatId);
      }
    });
  }

  /// Reads [chatId]'s record for its artifacts after those before it, once
  /// [readArtifacts] reads them; one read already, which its Pages is
  /// answered from (S808), reads what it gained since at once.
  void _readArtifactsOf(int chatId) {
    if (!_readsArtifacts) return artifacts.grew(chatId);
    final before = _artifactReads;
    if (artifacts.isHeld(chatId)) {
      final read = _readArtifacts(chatId);
      _artifactReads = before.then((_) => read);
    } else {
      _artifactReads = before.then((_) => _readArtifacts(chatId));
    }
  }

  Future<void> _readArtifacts(int chatId) async {
    if (_closed || !_rows.containsKey(chatId)) return;
    // Kept for its project's too (S171); one that failed is logged there.
    final read = await artifacts.read(chatId);
    final row = _rows[chatId];
    // Never false again once true: its tail may have told one meanwhile.
    if (read == null || row == null || row.hasArtifacts == true) return;
    _update(chatId, row.copyWith(hasArtifacts: read.isNotEmpty));
  }

  /// Stops the list, once what each row read as it stops is kept: its last
  /// write. A change told while that's kept, as when a chat's session
  /// began, read late, keeps nothing after it (S461), so what the next
  /// start reads back is what this stop kept, whatever the timing.
  Future<void> close() async {
    final kept = keepNow();
    _closed = true;
    await kept;
    if (!_ready.isCompleted) _ready.complete();
    _readsOver(ReadsOver());
    if (!_begun.isCompleted) _begun.complete();
    // A record being read for its artifacts keeps what it read first.
    await _artifactReads;
    await artifacts.close();
    await _fleet?.cancel();
    await _chatChanges?.cancel();
    await _moved?.cancel();
    await _models?.cancel();
    await _toldOwn?.cancel();
    await _retypes?.cancel();
    await _headlines?.cancel();
    await _routines?.cancel();
    await _ruddrLines?.cancel();
    agents.goesIn = null;
    await _heldGone?.cancel();
    await _linesGone?.cancel();
    await _asked?.cancel();
    await _answers?.cancel();
    await _unitSteps?.cancel();
    for (final changes in _titleChanges) {
      await changes.cancel();
    }
    for (final tail in _tails.values.toList()) {
      await tail.close();
    }
    _tails.clear();
    _subagents.keys.toList().forEach(_dropBackground);
    await _changes.close();
    await _tailEvents.close();
    await _tailMoves.close();
    await _runsMoved.close();
  }

  /// Tells [chatId]'s record its context as just read, when it has one, a
  /// read of the transcript's end's included: a drop between two is its
  /// compaction's evidence (S175; AgentService.contextRead).
  void _contextRead(int chatId) {
    final tokens = _context[chatId]?.tokens;
    if (tokens != null) agents.contextRead(chatId, tokens);
  }

  /// The rows now, the most recently active first, then each change. While
  /// the server starts, the snapshot waits for the rows and their agents,
  /// from hc's first snapshot, as the fleet's does: a row never says its
  /// chat has no agent before hc has told, nor its stop before its record
  /// heard that snapshot (S213). If the server stops first, the
  /// stream ends with no error, as when its connection drops, for the app
  /// to open it again.
  ///
  /// With [tellsAgents], the agents come first (A621), as they're told while
  /// it stands ([_onModels]), and wait for nothing: a machine with no hc yet
  /// has them too.
  ///
  /// What an agent writes changes its row a few times over as it's read, by its
  /// words, its context and its time: the row goes once a read, as the read
  /// leaves it, however many lines it took. [changes] tells each.
  Stream<ChatListEvent> watchList({bool tellsAgents = false}) {
    StreamSubscription<ChatListEvent>? changes;
    var cancelled = false;
    late final StreamController<ChatListEvent> controller;
    // Each row changed since the last were sent, by its chat, as it is now.
    final changed = <int, ChatListEvent>{};
    void send() {
      final events = [...changed.values];
      changed.clear();
      if (!controller.isClosed) events.forEach(controller.add);
    }

    void follow() {
      controller.add(
        ChatListEvent(kind: ChatListEventKind.snapshot, rows: rows),
      );
      changes = _changes.stream.listen(
        (event) {
          if (event.kind != ChatListEventKind.changed) {
            send();
            controller.add(event);
            return;
          }
          // What one read tells comes in one turn of the event loop.
          if (changed.isEmpty) Timer.run(send);
          changed[event.row!.chatId] = event;
        },
        onDone: () {
          send();
          unawaited(controller.close());
        },
      );
    }

    controller = StreamController<ChatListEvent>(
      onListen: () async {
        if (tellsAgents) controller.add(_agentsNow);
        if (_isReady) return follow();
        // As a start reads each agent's models, they're told anew meanwhile.
        if (tellsAgents) {
          changes = _changes.stream
              .where((event) => event.kind == ChatListEventKind.agents)
              .listen(controller.add);
        }
        await _ready.future;
        unawaited(changes?.cancel());
        if (cancelled) return;
        if (_isReady) return follow();
        await controller.close();
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Done once the rows are ready, as [watchList]'s snapshot waits for
  /// them, or once the list closes first: [isReady] tells which (S154).
  Future<void> get ready => _ready.future;

  /// Whether the rows are ready.
  bool get isReady => _isReady;

  /// [chatId]'s row now, or null.
  ChatListRow? rowOf(int chatId) => _rows[chatId];

  /// The name chat [chatId] shows on the list now, as the app names its
  /// row (chatNameOf): a member by its name in its team, never its
  /// transcript's title (L232); else yours for it, else its agent's title;
  /// null for none, or no such row.
  String? shownNameOf(int chatId) => switch (_rows[chatId]) {
    final row? => row.memberName ?? row.name,
    null => null,
  };

  /// When chat [chatId]'s newest turn ended, and how, as its transcripts
  /// told it since the server started, live or read back (S346): its end,
  /// unfailed or failed, a failure's line, or an interrupt; null for none.
  TurnEnding? lastTurnEndingOf(int chatId) => _context[chatId]?.ending;

  /// How many tokens chat [chatId]'s context holds, as its transcripts last
  /// told it: what its row shows, and what the last server's row did from
  /// [restore] on, before [start] builds any. Null for none known.
  int? contextTokensOf(int chatId) => _context[chatId]?.tokens;

  /// When chat [chatId]'s agent's last turn ended, as its transcripts told it,
  /// known as early as [contextTokensOf]; null for none known.
  DateTime? lastTurnEndedAtOf(int chatId) => _context[chatId]?.lastTurnEndedAt;

  /// Done once the rows know their agents, as hc's first snapshot has
  /// them, and each read its transcripts' end once, so that when each chat
  /// last wrote holds (S140). [ReadsOver] once the server stops first (S983).
  /// What concerns one chat waits for that chat alone ([readOnce]).
  Future<void> get summarized => _summarized.future;

  /// Done once chat [chatId]'s row has read its transcripts' end once since
  /// the server started, and its record took what that told, or that read gave
  /// up (S984); [ReadsOver] once the server stops first (S983). What concerns
  /// that chat alone waits for this as the server starts, never for every
  /// chat's ([summarized]): its reads go next among the start's meanwhile
  /// (StartReads.awaited).
  Future<void> readOnce(int chatId) {
    if (_onceRead.contains(chatId)) return Future.value();
    if (_closed || _summarized.isCompleted) return summarized;
    final read = _awaitsRead[chatId] ??= Completer<void>();
    return startReads.awaited(chatId, read.future);
  }

  /// Chat [chatId]'s transcripts were read ([readOnce]).
  void _wasRead(int chatId) {
    _onceRead.add(chatId);
    _awaitsRead.remove(chatId)?.complete();
  }

  /// Whether [chatId]'s row has read its transcripts once since the server
  /// started, so that what it says of them, as its last turn's end, holds
  /// (S85: a pick compacts a session that had a turn).
  bool transcriptsRead(int chatId) => _readFrom.containsKey(chatId);

  /// Whether [chatId]'s live tail follows a transcript: it opened on the
  /// one its terminal named then, found where it starts in it, and tells
  /// what its agent writes after (S288). False with no live tail, and while
  /// its terminal names none yet. A server's start opens each live chat's
  /// tail after hc's first snapshot, in the background.
  bool follows(int chatId) => _tails[chatId]?.path != null;

  /// Whether chat [chatId]'s live tail is open (S768): [runsCall] and
  /// [tookStep] tell its agent's turn from then on, one its transcript held
  /// open before the server started too. A tail whose terminal names no
  /// transcript yet is open, with nothing to read ([follows]).
  bool hasTail(int chatId) => _tails.containsKey(chatId);

  /// Reads chat [chatId]'s transcript to its end now, through its live
  /// tail, and completes once each whole line it holds was told, its row
  /// and every follower of [tailEvents] given it (S219): what a reader
  /// needs read before it decides, as hc's error on its agent. The file's
  /// date never tells it: it comes in whole seconds, which a read earlier
  /// in the same second already bears (L342). Nothing to wait for with no
  /// live tail.
  Future<void> readToEnd(int chatId) async => await _tails[chatId]?.caughtUp();

  /// Whether a call of chat [chatId]'s agent runs in its turn now, a poll of
  /// a command it left running too, as its live tail reads it (S699): false
  /// with none.
  bool runsCall(int chatId) => _tails[chatId]?.running.isNotEmpty ?? false;

  /// Whether nobody asked anything of chat [chatId]'s agent in the turn it's
  /// in, or the one cut short last (S782; [ChatTail.unasked]): false with no
  /// live tail.
  bool unasked(int chatId) => _tails[chatId]?.unasked ?? false;

  /// Whether chat [chatId]'s agent took a step of its own in its turn under
  /// way (S708; [ChatTail.tookStep]): false with no live tail.
  bool tookStep(int chatId) => _tails[chatId]?.tookStep ?? false;

  /// Whether the server is caught up with chat [chatId] (S301; startup.md,
  /// *A message is on its way until a caught-up server confirms or refuses
  /// it*): its live agent's tail follows its transcript ([follows]), or it
  /// has no live agent, whose transcript nothing writes; and it typed every
  /// send of it a stop left saved that never went (S307;
  /// SendOnce.retyping), and looked for the line of each message that stands
  /// with none (S752; [_readLate]), which its page would show twice.
  bool caughtUp(int chatId) {
    if (agents.sendOnce.retyping(chatId) || _lateReads.containsKey(chatId)) {
      return false;
    }
    final agentId = _rows[chatId]?.agentId;
    final live = agentId != null && (agents.agents[agentId]?.live ?? false);
    return !live || follows(chatId);
  }

  /// Whether chat [chatId]'s live tail is opening: found as its agent came
  /// live, not following its transcript yet, nor settled not to (S301).
  bool opening(int chatId) => _opening.contains(chatId);

  /// Each chat whose tail opened, settled not to, or went (S301): what
  /// [caughtUp] and [opening] say of it may have changed.
  Stream<int> get tailMoves => _tailMoves.stream;
  final _tailMoves = TellsInOrder<int>();

  /// Each row's change, as [watchList] tells it.
  Stream<ChatListEvent> get changes => _changes.stream;

  /// What each live chat's tail tells, as it tells it, before its row
  /// takes it (S51's calls): a turn's lines come before its end.
  Stream<({int chatId, TailEvent event})> get tailEvents => _tailEvents.stream;

  /// Every row, the most recently active first.
  List<ChatListRow> get rows =>
      _rows.values.toList()
        ..sort((a, b) => activityOf(b).compareTo(activityOf(a)));

  /// When [row]'s chat was last active, as [rows] order them: its latest
  /// message, or, with none read yet, the later of its last news and your last
  /// words to it, as the database has them (S840); never before it was made.
  static DateTime activityOf(ChatListRow row) => [
    row.createdAt,
    if (row.latestMessageAt case final message?)
      message
    else ...[
      ?row.newsAt,
      ?row.wroteAt,
    ],
  ].reduce((a, b) => b.isAfter(a) ? b : a);

  void _onFleet(FleetEvent event) {
    switch (event.kind) {
      case FleetEventKind.snapshot:
        final byChat = {
          for (final agent in event.agents ?? <AgentView>[])
            agent.chatId: agent,
        };
        for (final chat in agents.chats.values) {
          if (!_rows.containsKey(chat.id)) {
            _rows[chat.id!] = _emptyRow(chat, _membersOf(chat.id!));
            _setMembers(chat.coordinatorChatId);
          }
          _setAgent(chat.id!, byChat[chat.id]);
        }
        // Each snapshot may bring transcripts made while the server was
        // away: read every chat's end again, once the rows are ready
        // (S545), so none of it stands before them.
        untilReadsOver(
          (_isReady
                  ? _summarizeAll()
                  : _ready.future.then((_) => _summarizeAll()))
              .onError<ReadsOver>((error, _) => _readsOver(error))
              .whenComplete(() {
                if (!_summarized.isCompleted) _summarized.complete();
              }),
        );
        // The rows know their agents now, and their stops and choices once
        // the server's state is whole, this snapshot's recovery stored
        // (S213, S216): the list serves them then, each from its kept read.
        // It never waits for a transcript (S840): a row whose read wasn't
        // kept shows what the database has of its chat, and its line as
        // it's read.
        if (!_isReady) {
          unawaited(
            agents.ready.then((_) {
              if (_closed || _isReady) return;
              _isReady = true;
              if (!_ready.isCompleted) _ready.complete();
            }, onError: (Object _) {}),
          );
        }
      case FleetEventKind.added || FleetEventKind.changed:
        final agent = event.agent;
        if (agent == null) return;
        // An agent whose terminal moved to another chat leaves its old row.
        for (final row in _rows.values.toList()) {
          if (row.agentId == agent.id && row.chatId != agent.chatId) {
            _setAgent(row.chatId, null);
          }
        }
        final chat = agents.chat(agent.chatId);
        if (chat == null) return;
        if (!_rows.containsKey(chat.id)) {
          _rows[chat.id!] = _emptyRow(chat, _membersOf(chat.id!));
          _setAgent(chat.id!, agent, announce: false);
          _emit(ChatListEventKind.added, _rows[chat.id]!);
          _setMembers(chat.coordinatorChatId);
          untilReadsOver(_summarize(chat));
          _readArtifactsOf(chat.id!);
        } else {
          _setAgent(chat.id!, agent);
        }
      case FleetEventKind.removed:
        final chatId = _rows.values
            .where((row) => row.agentId == event.agentId)
            .firstOrNull
            ?.chatId;
        if (chatId != null) _setAgent(chatId, null);
      case FleetEventKind.unknown:
    }
  }

  /// A chat row that changed outside the fleet: renamed (§19), seen
  /// (S82), its news (S89) and when you wrote in it (S292), pausing,
  /// paused or resumed (§21), detached from its team (S67), or a launch
  /// whose answer hc lost keeps its chat, which then gets its terminal or
  /// ends (§12.3).
  /// A deleted chat's row goes by [forgetChats], which [ChatDeletes] calls
  /// as it deletes it: taken as a change, it would come back.
  void _onChat(ChatChange change) {
    if (change.gone) return;
    final chat = change.chat;
    final chatId = chat.id!;
    final row = _rows[chatId];
    if (row == null) {
      _addRow(chat);
      return;
    }
    final columns = _stateOf(chatId);
    // The session it holds may be one its agent's index names (S197).
    _indexTitle(chatId);
    final named = _withContext(
      chatId,
      row.copyWith(
        name: _nameOf(chatId),
        // A move to another agent makes it that agent's (S650).
        agentKind: chat.agentKind,
        hadTerminal: _hadTerminal(chat),
        pausedAt: _pausedAtOf(chat, columns),
        pausing: _pausing(chat),
        resuming: columns.resuming,
        inPauseAll: columns.inPauseAll,
        asleep: columns.asleep,
        comingIn: columns.comingIn,
        projectId: chat.projectId,
        coordinatorChatId: chat.coordinatorChatId,
        memberName: chat.memberName,
        seenAt: chat.seenAt,
        newsAt: AgentService.newsOf(
          chat,
          forYouAt: agents.forYouAtOf(chatId),
        ),
        wroteAt: chat.wroteAt,
        role: chat.role,
        runsOn: agents.runsOnOf(chatId),
        pick: agents.pickOf(chatId),
        nextAgent: agents.nextAgentOf(chatId),
        handsOver: agents.handsOverOf(chatId),
        subscription: agents.subscriptionNameOf(chatId),
        subscriptionPick: agents.subscriptionPickOf(chatId),
        pinnedAt: chat.pinnedAt,
        takesRole: _taken(columns.takesRole),
        pickStep: agents.pickStepOf(chatId),
        archivedAt: columns.archivedAt,
        interruption: columns.interruption,
        agentVersion: agents.recordOf(chatId)?.runningVersion,
        newVersion: agents.recordOf(chatId)?.movingTo,
        moveFailure: agents.recordOf(chatId)?.moveFailureSays,
        forYouAt: agents.forYouAtOf(chatId),
        atWork: agents.atWorkOf(chatId),
        turnOpen: agents.turnOpenOf(chatId),
        waitsOnYou: agents.waitsOnYouOf(chatId),
        turnSince: agents.turnSinceOf(chatId),
        startingSince: agents.startingSinceOf(chatId),
        startLimitSeconds: _startLimitOf(chatId),
        unit: _unitOf?.call(chatId),
      ),
    );
    final stopped = _stopOf(chatId, hasAgent: row.agentId != null);
    _update(
      chatId,
      named.copyWith(
        stopped: stopped,
        stoppedAt: _stoppedAtOf(chatId, stopped),
      ),
    );
    // Detached (S67): it leaves its coordinator's team.
    if (row.coordinatorChatId != chat.coordinatorChatId) {
      _setMembers(row.coordinatorChatId);
    } else if (row.memberName != chat.memberName) {
      // Renamed in its team (S525): its team's strip names it anew.
      _setMembers(chat.coordinatorChatId);
    }
  }

  /// Puts [chatId]'s headline, as its state has it now, on its row: it
  /// moves no row.
  /// Puts [threads], chat [chatId]'s as they stand now, on its row
  /// (ThreadService): the thread with its news, or none (S94), which its
  /// line says until you read it; and whether it has any, and how many
  /// wait on you, which its Threads door stands on until its own stream
  /// brings them (S377).
  void setThreads(int chatId, ChatThreads threads) {
    if (threads.news == null && !threads.any) {
      _threadsOf.remove(chatId);
    } else {
      _threadsOf[chatId] = threads;
    }
    final row = _rows[chatId];
    if (row == null ||
        (row.newsThread == threads.news &&
            row.hasThreads == threads.any &&
            row.threadsWaiting == threads.waiting)) {
      return;
    }
    _update(
      chatId,
      row.copyWith(
        newsThread: threads.news,
        hasThreads: threads.any,
        threadsWaiting: threads.waiting,
      ),
    );
  }

  /// Follows [decisions]' threads where each chat's agent answered words
  /// of yours, and you haven't read its answer (S356;
  /// [DecisionService.answeredIn]), which its row names from then on, as
  /// its thread's news's kin ([setThreads]), in place of those of any
  /// decisions followed before. Call it before they start: their start
  /// tells each chat's.
  void followAnswers(DecisionService decisions) {
    unawaited(_answers?.cancel());
    _answers = decisions.answeredMoved.listen((chatId) {
      final threads = decisions.answeredIn(chatId);
      if (threads.isEmpty) {
        _answeredThreads.remove(chatId);
      } else {
        _answeredThreads[chatId] = threads;
      }
      final row = _rows[chatId];
      if (row == null) return;
      _update(chatId, row.copyWith(answeredThreads: threads));
    });
  }

  /// Puts on each member's row the unit it has in hand (A480;
  /// [Units.onUnitOf]), now and as a unit of its team takes a step: only
  /// the rows whose own unit changed are told.
  void followUnits(Units units) {
    void tell(int? teamId) {
      for (final row in _rows.values.toList()) {
        if (teamId != null && row.coordinatorChatId != teamId) continue;
        final unit = units.onUnitOf(row.chatId);
        if (row.unit == unit) continue;
        _update(row.chatId, row.copyWith(unit: unit));
      }
    }

    unawaited(_unitSteps?.cancel());
    _unitOf = units.onUnitOf;
    tell(null);
    _unitSteps = units.changes.listen(
      (unit) => tell(unit.coordinatorChatId),
    );
  }

  /// Puts whether chat [chatId] has a routine, as it stands now, on its row
  /// (S682): it moves no row.
  void _onRoutines(int chatId) {
    final row = _rows[chatId];
    final any = routines?.any(chatId) ?? false;
    if (row == null || row.hasRoutines == any) return;
    _update(chatId, row.copyWith(hasRoutines: any));
  }

  /// Chat [chatId]'s issues moved, as Start links one to it or Undo takes
  /// the link back (S579), or a review given to it (S900): its row is sent
  /// again, naming them.
  void issuesMoved(int chatId) {
    final row = _rows[chatId];
    if (row == null) return;
    _update(chatId, row.copyWith(issues: _issuesOf(chatId)));
  }

  /// Chat [chatId]'s issues, as [issuesOf] gives them; null for none.
  List<int>? _issuesOf(int chatId) => switch (issuesOf?.call(chatId)) {
    final issues? when issues.isNotEmpty => issues,
    _ => null,
  };

  void _onHeadline(int chatId) {
    final row = _rows[chatId];
    if (row == null) return;
    final line = state?.headlineOf(chatId);
    _update(
      chatId,
      row.copyWith(headline: line?.text, headlineAt: line?.at),
    );
  }

  /// A line of Ruddr's that its agent's records keep, new or told again in
  /// place (S380): one a row names ([_ruddrRowLines]) decides its row's
  /// line again, and so does a message held for its agent ([_onHeld]).
  void _onRuddrLine(LiveLine live) {
    // So does a message of yours the server draws itself (S752).
    if (live.line.held || live.line.kind == ChatItemKind.userText) {
      return _onHeld(live.chatId);
    }
    if (!_ruddrRowLines.contains(live.line.kind)) return;
    final row = _rows[live.chatId];
    if (row == null) return;
    _update(live.chatId, row);
  }

  /// What chat [chatId]'s row names as its line at rest (S380; shell.md,
  /// *Changed by Quiet chats*; [ChatListRow.line]), as its thread draws
  /// it: the newest, by time, of what's known, its words ([_words]), its
  /// newest line of Ruddr's that a row names ([_ruddrRowLines]), and its
  /// headline. Its words are the newest a read found, else its latest
  /// message as its row keeps it, at [savedAt], which the last server
  /// kept before S380 kept its words: null names that one, which the app
  /// shows as before. A line of Ruddr's at the same time as words, or as
  /// another of Ruddr's before it, is the newer, as its thread draws it
  /// after them; the headline only when it's newer than both. Null for
  /// none.
  ///
  /// Your message that waits for its agent stands among its words, by its
  /// time ([_waitingOf]; L602): its transcript has none of it until its
  /// agent takes it, as a new chat's first message while its agent starts,
  /// or the one an agent started fresh or resumed for.
  ///
  /// What you gave it to work on since ([givenOf]; S900) stands as a headline
  /// does, until someone writes: your ask draws no message where you wrote
  /// none.
  ChatItem? _lineOf(int chatId, {DateTime? savedAt}) {
    ChatItem? ruddrs;
    for (final line in [
      ...agents.switchLinesOf(chatId),
      ...agents.lostConnectionLinesOf(chatId),
      ...?lastWords?.linesOf(chatId),
    ]) {
      if (!_ruddrRowLines.contains(line.kind)) continue;
      if (ruddrs == null || !line.at.isBefore(ruddrs.at)) ruddrs = line;
    }
    final waiting = _waitingOf(chatId);
    final told = _words[chatId];
    // The agent's own words of a usage limit are none of the chat's words, the
    // limit's line standing for them, drawn or not (L689).
    final refused = savedAt != null && agents.keepsLimit(chatId, at: savedAt);
    final toldAt = told?.at ?? (refused ? null : savedAt);
    final (
      words,
      wordsAt,
    ) = waiting != null && (toldAt == null || waiting.at.isAfter(toldAt))
        ? (waiting, waiting.at)
        : (told, toldAt);
    final (newest, newestAt) = switch (ruddrs) {
      final ruddrs? when wordsAt == null || !ruddrs.at.isBefore(wordsAt) => (
        ruddrs,
        ruddrs.at,
      ),
      _ => (words, wordsAt),
    };
    final headline = state?.headlineOf(chatId);
    final given = givenOf?.call(chatId);
    final said =
        headline != null && (given == null || !given.at.isAfter(headline.at))
        ? (
            id: 'now:v${headline.version}',
            at: headline.at,
            words: headline.text,
          )
        : given == null
        ? null
        : (
            id: 'given:${given.at.millisecondsSinceEpoch}',
            at: given.at,
            words: given.words,
          );
    if (said == null || (newestAt != null && !said.at.isAfter(newestAt))) {
      return newest?.copyWith(text: rowTextOf(newest));
    }
    return ChatItem(
      id: said.id,
      kind: ChatItemKind.stateUpdated,
      stateBlock: StateService.headline,
      text: said.words,
      truncated: false,
      running: false,
      queued: false,
      at: said.at,
    );
  }

  /// Has chat [chatId]'s row say [item] on, a held message its transcript takes
  /// ([_took]), where none of yours that waits is newer: what the row says as
  /// waiting, though its agent's queue shows it already (S934).
  void _goesIn(int chatId, ChatItem item) {
    if (!_mayWait(item)) return;
    final waiting = _waitingOf(chatId);
    if (waiting == null || !waiting.at.isAfter(item.at)) _took[chatId] = item;
  }

  /// Whether [item] is words of yours, in the chat itself, that may wait for its
  /// agent ([_waitingOf]).
  static bool _mayWait(ChatItem item) =>
      item.kind == ChatItemKind.userText &&
      item.threadId == null &&
      item.notSent == null &&
      !isTypedWhole(item.text ?? '');

  /// The newest message of yours that waits for chat [chatId]'s agent, as
  /// you wrote it (L602): one the server holds for it, or the last of those
  /// its transcript took ([_took]); null for none. A thread's messages stay
  /// out, as its words do, and so do another agent's and the server's own
  /// notes, as the one that gives an agent its role. Or the newest that went
  /// in with no line its transcript draws (S752).
  ChatItem? _waitingOf(int chatId) {
    var newest = _took[chatId];
    for (final item in [
      ...agents.sentLinesOf(chatId),
      ...agents.heldOf(chatId),
    ]) {
      if (!_mayWait(item)) continue;
      if (newest == null || !item.at.isBefore(newest.at)) newest = item;
    }
    return newest;
  }

  /// A message held for chat [chatId]'s agent came or went: its row's line
  /// is decided again ([_waitingOf]), once what took it has told all it
  /// holds, so that one its transcript has now never leaves the row for
  /// an event.
  void _onHeld(int chatId) => scheduleMicrotask(() {
    final row = _rows[chatId];
    if (row != null && !_closed) _update(chatId, row);
  });

  /// Retitles each chat with [session] among its own (S197), as its
  /// agent renamed it in its index.
  void _onTitled(String session) {
    for (final MapEntry(key: chatId, value: row) in _rows.entries.toList()) {
      if (!_sessionsOf(chatId).contains(session)) continue;
      if (_indexTitle(chatId)) {
        _update(chatId, row.copyWith(name: _nameOf(chatId)));
      }
    }
  }

  /// [chatId]'s sessions, newest last (S197): those its transcripts and
  /// its tail told, then the one the chat holds when they don't hold it
  /// yet, as a session brought in while it waits where it runs.
  List<String> _sessionsOf(int chatId) {
    final told = _sessions[chatId] ?? const <String>[];
    final held = agents.chat(chatId)?.sessionId;
    return [...told, if (held != null && !told.contains(held)) held];
  }

  /// Takes [chatId]'s title from the index its agent keeps beside its
  /// transcripts, when it keeps one (S197): its newest session's that the
  /// index names ([_sessionsOf]). Says whether its title changed, which
  /// counts as one its tail told, so a summary read across it doesn't put
  /// back an older one.
  bool _indexTitle(int chatId) {
    final chat = agents.chat(chatId);
    final index = chat == null ? null : titles?.indexOf(chat.agentKind);
    if (index == null) return false;
    final title = [
      for (final session in _sessionsOf(chatId).reversed) ?index.of(session),
    ].firstOrNull;
    if (title == null || title == _title[chatId]) return false;
    _titles[chatId] = (_titles[chatId] ?? 0) + 1;
    _title[chatId] = title;
    return true;
  }

  /// Takes [title] as [chatId]'s again, its earlier session's, as Undo of
  /// its Start fresh goes back to it (L553). It counts as one its tail
  /// told, so a summary read across it doesn't put back the fresh one's.
  void _titleBack(int chatId, String title) {
    _titles[chatId] = (_titles[chatId] ?? 0) + 1;
    _title[chatId] = title;
    if (_rows[chatId] case final row?) {
      _update(chatId, row.copyWith(name: _nameOf(chatId)));
    }
  }

  /// What [chatId]'s row is named: your name, else its agent's latest
  /// title, else none, which the app shows as New chat (§19).
  String? _nameOf(int chatId) => agents.chat(chatId)?.name ?? _titledOf(chatId);

  /// [chatId]'s agent's latest title, as it names its chat: with no closing
  /// full stop ([withoutStop]), as one that is your first message has; null
  /// for none.
  String? _titledOf(int chatId) => switch (_title[chatId]) {
    final title? => withoutStop(title),
    null => null,
  };

  /// Why [chatId]'s agent stopped, as its row says (S213): its record's
  /// stop ([AgentService.stopIdentityOf]), never hc's word, so a pause's
  /// or a relaunch's end is no stop. Any end but an exit its program made
  /// itself reads `exited` only while hc lists its terminal, as before:
  /// once it lists it no more, the app has no terminal to watch, and only
  /// that exit still stands, a stop that waits for you.
  AgentStop? _stopOf(int chatId, {required bool hasAgent}) =>
      switch (agents.stopIdentityOf(chatId)?.kind) {
        AgentStop.exited when !hasAgent && !_exitedItself(chatId) => null,
        final kind => kind,
      };

  /// When [chatId]'s stop began, as its line has it (S747), [stopped] being
  /// what its row says: one that stands, or a clean end, whose line its chat
  /// has already, for as long as its row says it.
  DateTime? _stoppedAtOf(int chatId, AgentStop? stopped) =>
      agents.stoppedAtOf(chatId) ??
      (stopped == AgentStop.exited ? agents.cleanEndAtOf(chatId) : null);

  /// Whether [chatId]'s agent ended on an exit its program made itself
  /// ([m.Ended.exited]), or couldn't come back for one (S770).
  bool _exitedItself(int chatId) => switch (agents.recordOf(chatId)?.stand) {
    m.Ended(exited: true) => true,
    _ => agents.endedComingBack(chatId),
  };

  /// Puts [agent]'s state in its chat's row, and follows its transcript
  /// while it lives.
  void _setAgent(int chatId, AgentView? agent, {bool announce = true}) {
    // Back at work in its turn after an Allow? or a question: its line
    // starts again from there, as hc dates it (S336; chat.md, *Its next
    // step*, 4 and 5).
    if (_rows[chatId]?.status?.state == AgentState.blocked &&
        agent?.status?.state == AgentState.working) {
      _tails[chatId]?.wentToWork(
        agent!.status!.since ?? serverNow().toUtc(),
      );
    }
    final row = _rows[chatId]!;
    final live = agent != null && agent.live;
    final step = live ? _tails[chatId]?.step : null;
    final stopped = _stopOf(chatId, hasAgent: agent != null);
    final next = row.copyWith(
      agentId: agent?.id,
      status: _withWords(row, agent?.status, wordsOf(step)),
      step: _stepOf(row, agent?.status, step),
      stopped: stopped,
      stoppedAt: _stoppedAtOf(chatId, stopped),
      pendingApprovals: _forwarded(chatId, agent?.pendingApprovals ?? []),
      stopForward: asks?.stopForwardOf(chatId),
    );
    // Its step and the command it runs in one row, as its line names that
    // command (S336).
    _update(
      chatId,
      live ? _withRunning(chatId, next) : next,
      announce: announce,
    );
    if (live) {
      _follow(chatId);
      // Not caught up while its tail opens, as when it comes back (S301).
      _tellTailMoved(chatId);
      if (_running[chatId]?.isNotEmpty ?? false) {
        _setRunning(chatId, announce: announce);
      }
    } else {
      _marks[chatId] = _reachOf(chatId);
      final tail = _tails.remove(chatId);
      unawaited(tail?.close());
      // Caught up once nothing writes its transcript (S301).
      _tellTailMoved(chatId);
      // Its tail's reads go with it: the next tail's, as a fresh start's,
      // waits for none of them (S274).
      _commandReads.drop(chatId);
      // What its record holds past where its tail read as its agent ended,
      // its last artifact among it, which no tail tells now (S171).
      if (tail != null) {
        _readArtifactsOf(chatId);
        // And the line of a message that stands with none (S752).
        _readLate(chatId);
      }
      _running.remove(chatId);
      _dropBackground(chatId);
      _setRunning(chatId, announce: announce);
    }
  }

  /// [status], hc's of [row]'s agent, with the agent's words for what it
  /// does now as its program gives them (S255; AgentProgram.stepWords;
  /// other-agents.md, part 4): what it reports to hc; [notes], its newest
  /// progress note in the turn under way until its next call, as its live
  /// tail reads it ([ChatTail.words]); none for an agent the server doesn't
  /// know, and its chat's line shows the call it runs. Its status's message
  /// carries them, the one field the app reads them from for every agent.
  /// They are what it does while it works: a blocked or resting agent's
  /// message is hc's own, the words its stop is told by when it reports one
  /// (SPEC §10), none from its transcript.
  static AgentStatusView? _withWords(
    ChatListRow row,
    AgentStatusView? status,
    String? notes,
  ) => switch ((status, programOf(row.agentKind)?.stepWords)) {
    (null, _) => null,
    (final status?, StepWords.reported) => status,
    (final status?, _) when status.state != AgentState.working => status,
    (final status?, StepWords.progressNotes) => status.copyWith(
      message: notes,
    ),
    (final status?, null) => status.copyWith(message: null),
  };

  /// What names [row]'s live line while its agent works on a turn, as hc's
  /// [status] says it does (S336; chat.md, *One machine decides it*, 3):
  /// [step], as its live tail's one machine decides it
  /// ([ChatTail.step]), else Working, as before the transcript tells its
  /// turn; for an agent whose words are what it reports to hc, those words
  /// while it gives them (AgentProgram.stepWords). Nothing while it rests
  /// or an Allow? or a question waits. Each since when its agent is on it
  /// (S699): what its tail dates it by, else its compaction's own start,
  /// while one runs outside a turn, else hc's word.
  static ChatStep? _stepOf(
    ChatListRow row,
    AgentStatusView? status,
    ChatStep? step,
  ) => switch ((status, programOf(row.agentKind)?.stepWords)) {
    (null, _) => null,
    (final status?, _) when status.state != AgentState.working => null,
    (AgentStatusView(:final message?, :final since), StepWords.reported) =>
      ChatStep(
        kind: ChatStepKind.words,
        text: message,
        threadId: step?.threadId,
        since: step?.since ?? row.compactingSince ?? since,
      ),
    (final status?, _) =>
      step ??
          ChatStep(
            kind: ChatStepKind.working,
            since: row.compactingSince ?? status.since,
          ),
  };

  /// [row]'s step, one that waits on a command, or the call that started a
  /// subagent, naming it as it stands in that row's own list ([ChatStep.runId];
  /// S975): decided as each change passes, so no row says it twice, nor names
  /// one it doesn't have.
  ChatStep? _stepAmong(int chatId, ChatListRow row) {
    final step = row.step;
    if (step == null) return null;
    final names = switch (step) {
      ChatStep(kind: ChatStepKind.waits, item: final poll?) =>
        _tails[chatId]?.runPolledBy(poll.id),
      ChatStep(kind: ChatStepKind.call, item: ChatItem(:final toolCallId?)) =>
        _runsOf(chatId)
            .where((run) => run.isSubagent && run.call == toolCallId)
            .firstOrNull
            ?.id,
      _ => null,
    };
    final runId = row.background?.any((run) => run.id == names) ?? false
        ? names
        : null;
    return step.runId == runId ? step : step.copyWith(runId: runId);
  }

  /// [approvals] of chat [chatId], each with its forward (S55).
  List<ApprovalRequest> _forwarded(
    int chatId,
    List<ApprovalRequest> approvals,
  ) {
    final asks = this.asks;
    if (asks == null) return approvals;
    return [
      for (final approval in approvals)
        approval.copyWith(forward: asks.forwardOf(chatId, approval.id)),
    ];
  }

  /// Member [chatId]'s forwards as they are now, on its row.
  void _onAsk(int chatId) {
    final row = _rows[chatId];
    if (row == null) return;
    _update(
      chatId,
      row.copyWith(
        pendingApprovals: _forwarded(chatId, row.pendingApprovals),
        stopForward: asks?.stopForwardOf(chatId),
      ),
    );
  }

  /// Puts on chat [event]'s row where its record stands now, as it moved
  /// (S211): whether its agent is at work, as its own turn moves it, and
  /// whether its turn is open, a pause's too (S379), when its newest was
  /// over (A480), its newest event for you with the news it moves, in one
  /// change
  /// ([AgentService.forYou]), and why it stopped (S213) and when (S747).
  void _onMoved(AgentMovedEvent event) {
    final chatId = event.chatId;
    final row = _rows[chatId];
    if (row == null) return;
    // A model its plan is found to leave out, or no more, is one its agent's
    // card marks no more, or again, a waiting move's too (S743).
    if (event.before.onModelNotInPlan != event.moved.record.onModelNotInPlan) {
      startsOnMoved(row.agentKind);
    }
    _readToError(chatId, event.moved.record.liveTerminal);
    _readSignIn(chatId, event.moved.record.liveTerminal);
    final atWork = agents.atWorkOf(chatId);
    final turnOpen = agents.turnOpenOf(chatId);
    final waitsOnYou = agents.waitsOnYouOf(chatId);
    final turnSince = agents.turnSinceOf(chatId);
    final startingSince = agents.startingSinceOf(chatId);
    final startLimitSeconds = _startLimitOf(chatId);
    final turnOverAt = _turnOverOf(chatId);
    final forYouAt = agents.forYouAtOf(chatId);
    final newsAt = agents.newsAtOf(chatId) ?? row.newsAt;
    final stopped = _stopOf(chatId, hasAgent: row.agentId != null);
    final stoppedAt = _stoppedAtOf(chatId, stopped);
    // Where its process runs, and what was picked, as a relaunch moves it
    // (S221).
    final subscription = agents.subscriptionNameOf(chatId);
    final subscriptionPick = agents.subscriptionPickOf(chatId);
    // Whether it moves to another agent, as its message comes and until that
    // one is in (A525).
    final handsOver = agents.handsOverOf(chatId);
    // The window its session runs with, as its record keeps it (S596).
    final window = _windowOf(chatId, row.agentKind);
    if (row.atWork == atWork &&
        row.turnOpen == turnOpen &&
        row.waitsOnYou == waitsOnYou &&
        row.turnSince == turnSince &&
        row.startingSince == startingSince &&
        row.startLimitSeconds == startLimitSeconds &&
        row.turnOverAt == turnOverAt &&
        row.forYouAt == forYouAt &&
        row.newsAt == newsAt &&
        row.stopped == stopped &&
        row.stoppedAt == stoppedAt &&
        row.subscription == subscription &&
        row.subscriptionPick == subscriptionPick &&
        row.handsOver == handsOver &&
        row.contextWindow == window) {
      return;
    }
    _update(
      chatId,
      row.copyWith(
        atWork: atWork,
        turnOpen: turnOpen,
        waitsOnYou: waitsOnYou,
        turnSince: turnSince,
        startingSince: startingSince,
        startLimitSeconds: startLimitSeconds,
        turnOverAt: turnOverAt,
        forYouAt: forYouAt,
        newsAt: newsAt,
        stopped: stopped,
        stoppedAt: stoppedAt,
        subscription: subscription,
        subscriptionPick: subscriptionPick,
        handsOver: handsOver,
        contextWindow: window,
      ),
    );
  }

  /// Reads chat [chatId]'s transcript up to hc's error on [live], its live
  /// terminal, once for each error (S219; the coordinator's ruling a): a
  /// turn it told failed on a cause Ruddr resumes is that error, and its
  /// interruption stands for it; else its record hears the error is one
  /// ([AgentService.errorRead]), a stop. So a usage limit never reads as
  /// an error first, whichever of hc's word and its line came first.
  ///
  /// A tail that told no turn since it began, as one that began at a
  /// restart after its line was written, reads its newest turn back
  /// ([_failedTurnBack]): a failure Ruddr resumes there, of the process
  /// that runs now ([ofEarlierRun]), is told as the tail would have told
  /// it, unless its interruption took that same failure already.
  ///
  /// Read up to it means to the end of the turn it ended (S244): a turn
  /// its transcript shows open, begun with nothing ending it yet, is read
  /// again once its end comes, as Claude's StopFailure, which hc's error
  /// is, comes before Claude writes the line that tells why. Its end's
  /// line decides it then, a lost connection's never a stop.
  void _readToError(int chatId, m.TerminalRec? live) {
    final seq = live?.errorSeq;
    if (live == null || seq == null || live.errorRead) return;
    final reading = (live.address, seq);
    if (_readingTo[chatId] == reading) return;
    _readingTo[chatId] = reading;
    unawaited(() async {
      TailTurnFailed? back;
      try {
        await readToEnd(chatId);
        if (_lastTurnOf(chatId) == null) back = await _failedTurnBack(chatId);
      } on ReadsOver {
        // The next start reads up to it (S983).
        return;
      } on Object catch (error) {
        _log('could not read chat $chatId\'s transcript to its error: $error');
      }
      if (_closed || _readingTo[chatId] != reading) return;
      // Only its own process's, as a resumed session's newest may be an
      // earlier one's.
      if (back != null &&
          back.failure.cause != null &&
          !_backOfEarlierRun(chatId, back) &&
          _lastTurnOf(chatId) == null) {
        _keepLastTurn(chatId, back);
        // Unless its interruption took that same failure already: one its
        // question told first is corrected by it, whatever their times.
        final held = agents.recordOf(chatId)?.interruption?.lastAt;
        if ((held == null || !held.isAtSameMomentAs(back.failure.at)) &&
            !_tailEvents.isClosed) {
          _tailEvents.add((chatId: chatId, event: back));
        }
      }
      // An agent whose transcript writes no end of a turn that failed:
      // each error of hc's ends its turn, its program reading why (S359),
      // whatever its tail told before, as a try of Ruddr's that fails
      // again writes nothing either. Told as its tail tells a failure,
      // unless its interruption took that same failure already, as a
      // restart reads it again.
      if (_stopAtError(chatId, live) case final stop?) {
        final held = agents.recordOf(chatId)?.interruption?.lastAt;
        final failed = _failedUnwritten(chatId, stop);
        if (held != null && held.isAtSameMomentAs(stop.at)) {
          _keepLastTurn(chatId, failed);
        } else {
          _onTail(chatId, failed);
        }
        if (stop.cause != null) return;
      } else if (_lastTurnOf(chatId) case TailTurnFailed(
        :final failure,
      ) when failure.cause != null) {
        return;
      }
      // Its turn still open: its end decides, as it comes ([_onTail]).
      if (_lastTurnOf(chatId) case TailTurnBegan() || TailTurnStarted()) {
        _toTurnEnd[chatId] = reading;
        return;
      }
      agents.errorRead(chatId);
    }());
  }

  /// Reads chat [chatId]'s agent held at its own sign-in on [live], its
  /// live terminal, as its login's stop (S384; agents.md, Auto resume, the
  /// login; other-agents.md, Version, log in): hc's own word that it's
  /// blocked on `auth`, as Antigravity's start logged out has it at once,
  /// writing no conversation, stops its turn on its login, as of when that
  /// block began, once for each block, told as its tail tells a failure;
  /// unless its interruption took that same stop already, as a restart
  /// reads it again. For every agent whose transcript Ruddr doesn't write:
  /// Grok's mirror writes that stop into the transcript it keeps of it,
  /// from the same word of hc's (TranscriptMirrors), and its tail tells it.
  void _readSignIn(int chatId, m.TerminalRec? live) {
    final at = live?.blockedAt;
    final kind = agents.chat(chatId)?.agentKind;
    if (live == null || at == null || kind == null) return;
    if (programOf(kind)?.mirror != null) return;
    final status = agents.gateway.terminals[live.address]?.word;
    if (status?.state != 'blocked' || status?.kind != 'auth') return;
    if (_signInRead[chatId] == (live.address, at)) return;
    _signInRead[chatId] = (live.address, at);
    final stop = _failedUnwritten(
      chatId,
      TurnFailure(at: at, cause: InterruptionCause.login),
    );
    final held = agents.recordOf(chatId)?.interruption?.lastAt;
    if (held != null && held.isAtSameMomentAs(at)) {
      _keepLastTurn(chatId, stop);
    } else {
      _onTail(chatId, stop);
    }
  }

  /// Chat [chatId]'s turn ended short by [failure], which hc told and no
  /// line of its transcript does: who began it, its lines say (S854).
  TailTurnFailed _failedUnwritten(int chatId, TurnFailure failure) =>
      TailTurnFailed(failure, unasked: _tails[chatId]?.unasked ?? false);

  /// Why chat [chatId]'s turn stopped at hc's error on [live], its live
  /// terminal, as its agent's program reads it (S359;
  /// AgentProgram.stopAtError): from hc's words at it, while it still says
  /// so, its words while that turn worked, and the lines of its own
  /// failures its turn drew. Null for an agent whose transcript tells its
  /// turn's failure itself.
  TurnFailure? _stopAtError(int chatId, m.TerminalRec live) {
    final at = live.errorAt;
    final kind = agents.chat(chatId)?.agentKind;
    if (at == null || kind == null) return null;
    final status = agents.gateway.terminals[live.address]?.status;
    return programOf(kind)?.stopAtError((
      at: at,
      words: status?.state == 'error' ? status?.msg : null,
      worked: agents.workedWordsOf(live.address),
      tries: _tries[chatId] ?? const [],
    ));
  }

  /// The failure chat [chatId]'s newest turn ended on, as its transcripts
  /// read back from their end tell it (S219): null when that turn ended
  /// unfailed, or none is read.
  Future<TailTurnFailed?> _failedTurnBack(int chatId) async {
    final chat = agents.chat(chatId);
    if (chat == null) return null;
    final files = transcripts.partFiles(
      chatId,
      await transcripts.transcriptsOf(chatId),
    );
    final (:summary, title: _) = await transcripts.summaryOf(
      chat.agentKind,
      files,
      titled: false,
    );
    final ended = summary.places[SummaryPart.ended];
    final failed = summary.places[SummaryPart.failed];
    final since =
        ended != null &&
        failed != null &&
        transcripts.comesAfter(chatId, ended, failed);
    final failure = summary.lastTurnFailure;
    return since || failure == null
        ? null
        : TailTurnFailed(
            failure,
            place: failed?.place,
            unasked: await transcripts.begunByRuddr(chatId),
          );
  }

  /// [row]'s stop when it's one that needs you (S51's calls, S211's event),
  /// each episode its own item, and when it began, null when nothing
  /// tells: its record's stop, whole ([m.AgentMachine.stopIdentityOf],
  /// whose rule this reads by), so it holds through a restart. An error,
  /// and a block no Allow? answers, its Blocked's, until it goes on, each
  /// by its terminal and the date its record keeps (TerminalRec.errorAt,
  /// TerminalRec.blockedAt), the name a server before S213 called it by
  /// from hc's word; no status after its launch, by its terminal, or alone
  /// for one whose terminal never came; an exit its program made itself,
  /// with a code other than 0 or none, by its terminal. Each of the last
  /// two began when hc tells, its launch or its end, an end else as its
  /// record keeps it. Any other end,
  /// a clean exit's, a kill's or hc's loss, is none, as for an agent that
  /// runs.
  ///
  /// An interruption Ruddr resumes (S146; [ChatListRow.interruption])
  /// needs you only once it waits for you, past its 6 hours: one stop, by
  /// its run's start, from then. Until then, and while a login's check
  /// stands for it, its agent's error is none.
  ({String item, DateTime? at})? stopNeedingYou(ChatListRow row) {
    if (row.interruption case final interruption?) {
      return switch (interruption.waitsForYouSince) {
        final since? => (
          item: 'interrupted:${interruption.since?.millisecondsSinceEpoch}',
          at: since,
        ),
        null => null,
      };
    }
    final chatId = row.chatId;
    DateTime? endedAt() => agents.rowOf(chatId)?.endedAt;
    return switch (agents.stopIdentityOf(chatId)) {
      (kind: AgentStop.error, :final terminal?, :final at?) => (
        item: 'error:$terminal:${at.millisecondsSinceEpoch}',
        at: at,
      ),
      (kind: AgentStop.ownDialog, :final terminal?, :final at?) => (
        item: 'blocked:$terminal:${at.millisecondsSinceEpoch}',
        at: at,
      ),
      (kind: AgentStop.noStatus, :final terminal?, at: _) => (
        item: 'noStatus:$terminal',
        at: _at(agents.gateway.terminals[terminal]?.createdMs),
      ),
      (kind: AgentStop.noStatus, terminal: null, at: _) => (
        item: 'noStatus',
        at: endedAt(),
      ),
      (kind: AgentStop.exited, :final terminal?, at: _)
          when _exitedItself(chatId) =>
        (
          item: 'exited:$terminal',
          at:
              _at(agents.gateway.terminals[terminal]?.finishedMs) ??
              endedAt() ??
              agents.stoppedAtOf(chatId),
        ),
      _ => null,
    };
  }

  static DateTime? _at(int? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  void _follow(int chatId) {
    if (_tails.containsKey(chatId) || !_opening.add(chatId)) return;
    unawaited(() async {
      try {
        await tailPace?.call(chatId);
        // Its lines keep the chat's newest page too (S140). Its read back
        // of its open turn goes in the start's order (S520).
        final tail = await startReads.run(
          chatId,
          () => transcripts.follow(chatId, feedsNewest: true),
          ready: transcripts.threads?.catchingUp(chatId),
        );
        if (tail == null) return;
        if (_closed || !_rows.containsKey(chatId)) {
          await tail.close();
          return;
        }
        // Its threads' lines that came before the tail started, before anyone
        // reads the chat by it (S869).
        await transcripts.threads?.readOn(chatId);
        if (_closed || !_rows.containsKey(chatId)) {
          await tail.close();
          return;
        }
        // Not caught up as its tail follows, till that's read too.
        _readLate(chatId);
        _tails[chatId] = tail;
        tail.events.listen(
          (event) => _onTail(chatId, event),
          onDone: () {
            if (identical(_tails[chatId], tail)) {
              _marks[chatId] = _reachOf(chatId);
              _tails.remove(chatId);
              _tellTailMoved(chatId);
            }
          },
        );
        // Its agent's own queue as the tail read it back, which its record
        // may hold otherwise as it stood before a restart (S220).
        agents.tellQueue(chatId, queued: !tail.queueEmpty);
        // What it left running before, a restart's included.
        _readBackground(chatId);
        // Its record's artifacts up to where the tail starts, which a tail
        // of a chat brought in or adopted late reads past (S113).
        _readArtifactsOf(chatId);
        // What was written after the row was read and before the tail
        // started, which only the transcript's end tells (S96), in the
        // start's order (S520).
        if (agents.chat(chatId) case final chat?) {
          untilReadsOver(
            startReads.run(
              chatId,
              () => _summarize(chat, unlessUnchanged: true),
            ),
          );
        }
        // What its agent took or had pulled back before the tail started,
        // as while the server was down: its record's open asks proved
        // against those lines as the tail proves them (S207).
        if (agents.proofFrom(chatId) case final from?) {
          unawaited(_proveBack(chatId, tail, from));
        }
      } finally {
        _opening.remove(chatId);
        _tellTailMoved(chatId);
      }
    }());
  }

  /// How many reads of each chat's transcripts for late lines ([_readLate])
  /// are asked and not over.
  final _lateReads = <int, int>{};

  /// Reads chat [chatId]'s transcripts back for the line of each message of
  /// yours that stands with none (S752; [AgentService.readLate]), or was left in
  /// its agent's box, which came while no tail followed them, as the server was
  /// down or its agent's terminal ended: at a start, as its tail opens, for what
  /// came before that, and as its agent goes. It isn't [caughtUp] meanwhile.
  void _readLate(int chatId) {
    if (_closed || !agents.awaitsLine(chatId)) return;
    _lateReads.update(chatId, (reads) => reads + 1, ifAbsent: () => 1);
    _tellTailMoved(chatId);
    unawaited(
      startReads
          .run(chatId, () async {
            if (_closed) return;
            // One the server writes itself, as its mirror gives it now (S348).
            if (agents.chat(chatId) case Chat(
              :final agentKind,
              sessionId: final session?,
            )) {
              await catchUp?.call(agentKind, session);
            }
            await agents.readLate(chatId);
          })
          .catchError((Object error) {
            _log.couldNot('look for chat $chatId\'s late lines', error);
          })
          .whenComplete(() {
            final left = _lateReads[chatId]! - 1;
            left == 0 ? _lateReads.remove(chatId) : _lateReads[chatId] = left;
            if (_closed) return;
            _onHeld(chatId);
            _tellTailMoved(chatId);
          }),
    );
  }

  /// Tells [tailMoves] that chat [chatId]'s tail moved.
  void _tellTailMoved(int chatId) {
    if (!_tailMoves.isClosed) _tailMoves.add(chatId);
  }

  /// Proves chat [chatId]'s record's open asks as [_proveBack] does, once its
  /// tail follows its session in the file it's in now (S778).
  Future<void> _proveMoved(int chatId) async {
    final tail = _tails[chatId];
    await tail?.ready;
    if (tail == null || _closed) return;
    if (agents.proofFrom(chatId) case final from?) {
      await _proveBack(chatId, tail, from);
    }
  }

  /// Proves chat [chatId]'s record's open asks against its transcript's
  /// lines past [from] that came before [tail] started (S207, S674):
  /// the messages its agent took or queued, the server's typed notes among
  /// them (S296), and those pulled back, told as the tail tells them
  /// ([_tellRecord]), and the turns that began and ended among them, each
  /// end as read with its history, so a message that left Claude's queue
  /// with no line of its own is proven by the turn begun after it (S220).
  /// Its newest turn's end, or the failure that ends it, its summary tells
  /// ([_summarize]).
  ///
  /// Read so, its newest turn's end among them tells its record which of
  /// its open asks none of these lines can prove any more: those asked by
  /// then, which it carries forward no more (S296, R4; [m.AsksRead]).
  Future<void> _proveBack(
    int chatId,
    ChatTail tail,
    TranscriptPlace from,
  ) async {
    try {
      final events = await transcripts.replay(chatId, tail, after: from);
      // The newest turn's end read.
      ({DateTime at, TranscriptPlace? place})? ended;
      agents.proveAll(
        chatId,
        events,
        then: (event) {
          switch (event) {
            case TailTurnBegan(:final at, :final place, :final yours):
              agents.tellTurn(
                chatId,
                (terminal) =>
                    m.TurnBegan(terminal, at: at, place: place, yours: yours),
              );
            case TailTurnFinished(failed: false, :final at, :final place):
              agents.tellTurn(
                chatId,
                (terminal) => m.TurnEnded(
                  terminal,
                  at: at,
                  place: place,
                  read: true,
                  byItself: true,
                ),
              );
            default:
          }
          if (_turnEndOf(event) case (:final ending, :final place)) {
            agents.logUntakenBy(chatId, ending.at, place: place);
            ended = (at: ending.at, place: place);
          }
        },
      );
      if (ended case (:final at, :final place)?) {
        agents.asksRead(chatId, endedAt: at, place: place);
      }
    } on Object catch (error) {
      _log.couldNot('read chat $chatId\'s transcript for its asks', error);
    }
  }

  /// When [event] ends its turn, how, and where its line stands, none for a
  /// failure hc told (S346, S674; [endingOf]): its end, an
  /// interrupt's, Claude's line or Codex's, or the failure that ends it,
  /// whose turn is AutoResume's to tell (S146). Each is logged with the
  /// asks it leaves typed, read live or back alike, after the lines before
  /// it (S225, [AgentService.logUntakenBy]), and kept as its newest
  /// ending ([lastTurnEndingOf]).
  static ({TurnEnding ending, TranscriptPlace? place})? _turnEndOf(
    TailEvent event,
  ) => switch (event) {
    TailTurnFinished(failed: false, :final at, :final place) => (
      ending: TurnEnding(at, TurnEndKind.through),
      place: place,
    ),
    TailTurnInterrupted(:final at, :final place) => (
      ending: TurnEnding(at, TurnEndKind.interrupted),
      place: place,
    ),
    TailTurnFailed(:final failure, :final place) => (
      ending: TurnEnding(failure.at, TurnEndKind.failed, failure: failure),
      place: place,
    ),
    TailItems(:final items, :final places) => switch (items
        .where(isInterrupt)
        .lastOrNull) {
      final line? => (
        ending: TurnEnding(line.at, TurnEndKind.interrupted),
        place: places[line.id],
      ),
      null => null,
    },
    _ => null,
  };

  void _onTail(int chatId, TailEvent event) {
    final row = _rows[chatId];
    if (row == null) return;
    final ofTurn = switch (event) {
      TailTurnFailed() ||
      TailTurnFinished() ||
      TailTurnStarted() ||
      TailTurnBegan() ||
      TailTurnInterrupted() => true,
      _ => false,
    };
    if (ofTurn) {
      // A failed turn's end keeps the failure that told why, before it, as
      // Codex ends one (S244).
      final failedEnd = event is TailTurnFinished && event.failed;
      if (!failedEnd || _lastTurnOf(chatId) is! TailTurnFailed) {
        _keepLastTurn(chatId, event);
      }
      // Its turn's tries are that turn's alone (S359).
      _tries.remove(chatId);
      if (event
          case TailTurnFailed(
            :final failure,
            :final place,
          )
          when place == null ||
              _takes(chatId, SummaryPart.failed, place, failure.at)) {
        _failedAt[chatId] = failure.at;
      }
    }
    // Whether its session's transcript ends at rest, as its tail's lines tell
    // it, by the same reading as its read's (S782, S854), kept with its row's
    // read (S301).
    if (_tails[chatId]?.atRest case final atRest?
        when ofTurn || atRest != _atRest[chatId]?.atRest) {
      _atRest[chatId] = (
        atRest: atRest,
        endedIn: switch (event) {
          TailTurnFinished(failed: false, :final place) when atRest => place,
          _ => null,
        },
        turnIn: null,
        of: agents.chat(chatId)?.sessionId,
      );
      _keep(chatId);
    } else if (ofTurn) {
      _keep(chatId);
    }
    // How its newest turn ended, kept before its followers hear it, for
    // a run of tries that ends at it (S346; AutoResume).
    if (_turnEndOf(event)
        case (
          :final ending,
          :final place,
        )
        when place == null ||
            _takes(chatId, SummaryPart.ending, place, ending.at)) {
      (_context[chatId] ??= _Context()).ending = ending;
    }
    if (!_tailEvents.isClosed) {
      _tailEvents.add((chatId: chatId, event: event));
    }
    final running = _running[chatId] ??= {};
    _tellRecord(chatId, event);
    // An hc error that waited for its turn's end reads to it now (S244).
    if (event
        case TailTurnFailed() || TailTurnFinished() || TailTurnInterrupted()) {
      // The links of its agent's last words go in as they end its turn.
      artifacts.grew(chatId);
      if (_toTurnEnd.remove(chatId) case final reading?) {
        if (_readingTo[chatId] == reading) _readingTo.remove(chatId);
        _readToError(chatId, agents.recordOf(chatId)?.liveTerminal);
      }
    }
    switch (event) {
      case TailItems(
        :final items,
        :final removedIds,
        :final pulledIds,
        :final ended,
        :final places,
      ):
        for (final item in items) {
          if (item.failureCause != null) {
            (_tries[chatId] ??= []).add(item);
          }
        }
        // What Up pulled back from Claude's queue brings no line (L103).
        if (pulledIds.isNotEmpty) _took.remove(chatId);
        var next = row;
        final context = _context[chatId] ??= _Context();
        for (final item in items) {
          // None for one sent again, which stands where it stood.
          final place = places[item.id];
          bool stands(SummaryPart part) =>
              place != null && _takes(chatId, part, place, item.at);
          if (stands(SummaryPart.line)) context.lineAt = item.at;
          // Never words older than those it has, as a read of the chat's
          // end may have told later ones first (S96, S380).
          if (isRowWords(item) &&
              (stands(SummaryPart.words) || _words[chatId]?.id == item.id)) {
            _words[chatId] = item;
            // What it took is among them now, or before them, whatever its
            // clock said as it came.
            _took.remove(chatId);
          }
          switch (item.kind) {
            case ChatItemKind.compaction:
              // What it left, which a later reading tells again (§22).
              if (stands(SummaryPart.context)) {
                context.take(tokens: item.contextAfter, at: item.at);
                next = _withContext(chatId, next);
              }
            // Never one older than the row's, as a read of the chat's end
            // may have told a later one first (S96), nor a thread's (S94).
            case ChatItemKind.userText || ChatItemKind.assistantText
                when !item.queued &&
                    item.threadId == null &&
                    (stands(SummaryPart.message) ||
                        (place == null && item.at == next.latestMessageAt)):
              next = next.copyWith(
                latestMessage: rowTextOf(item),
                latestMessageAt: item.at,
              );
            // A poll shows the command it waits on, not itself (S58), as
            // its line names it ([_runningOf]); nor does a script that runs
            // no command (S336).
            case ChatItemKind.toolCall when item.running && item.noStep != true:
              running[item.toolCallId ?? item.id] = item;
            default:
          }
        }
        // What stopped, by its tail's one rule (S279).
        for (final call in ended) {
          running.remove(call.toolCallId ?? call.id);
        }
        removedIds.forEach(running.remove);
        // An artifact, as its Pages reads the record (S113): its row says
        // so from the first, and its project's are read again from its
        // links, its own alone (S171).
        if (items.any(tellsArtifact)) {
          if (next.hasArtifacts != true) {
            next = next.copyWith(hasArtifacts: true);
          }
          unawaited(artifacts.read(chatId));
        } else if (items.any(isYours)) {
          // Your next message ends its agent's words before it, and their
          // links with them.
          artifacts.grew(chatId);
        }
        _update(chatId, next);
        _setRunning(chatId);
        // A session whose start was unread, as a new one before its first
        // entry (S95).
        if (next.sessionSince == null && items.isNotEmpty) {
          unawaited(_readSessionSince(chatId));
        }
      // What its transcript's open turn runs as its tail starts on it, its
      // calls' own, never another transcript's (S279).
      case TailCallsRunning(:final calls):
        _running[chatId] = {
          for (final call in calls) call.toolCallId ?? call.id: call,
        };
        _setRunning(chatId);
      case TailTurnFinished(:final at, :final place, :final answered):
        final newest = _takes(chatId, SummaryPart.ended, place, at);
        if (newest) (_context[chatId] ??= _Context()).lastTurnEndedAt = at;
        final answers =
            answered && _takes(chatId, SummaryPart.answered, place, at);
        _update(
          chatId,
          _withContext(chatId, answers ? row.copyWith(answeredAt: at) : row),
        );
        _answersRead(
          chatId,
          readTo: newest ? at : null,
          answeredAt: answers ? at : null,
        );
        _setRunning(chatId);
      case TailSwitched(:final key, :final fromEnd, :final moved):
        // Its first transcript named, as its terminal names it late: the
        // server follows it from here (S301; [caughtUp]).
        _tellTailMoved(chatId);
        // Another session, whose title its agent's index may hold already,
        // as a resumed one's (S197).
        (_sessions[chatId] ??= [])
          ..remove(key)
          ..add(key);
        if (_indexTitle(chatId)) {
          _update(chatId, row.copyWith(name: _nameOf(chatId)));
        }
        // Claude's queue is read anew from the new transcript (L103).
        _took.remove(chatId);
        // The last transcript's go with it, and so do its reads under way.
        _commandReads.drop(chatId);
        _sessionReads.drop(chatId);
        _dropBackground(chatId);
        _setRunning(chatId);
        _readBackground(chatId);
        // Another session: its own start (S95), and what its record held
        // of artifacts before the tail took it, as a session brought in
        // holds them (S113).
        unawaited(_readSessionSince(chatId));
        _readArtifactsOf(chatId);
        // What the new transcript held before the tail took it, when the
        // tail reads it from its end, as a resumed session's: only the
        // transcripts' end tells it, as at the tail's start (S96, S474).
        if (agents.chat(chatId) case final chat? when fromEnd) {
          untilReadsOver(_summarize(chat, unlessUnchanged: true));
        }
        // Its record's open asks proved against the lines there that no
        // tail told, where its session's file wasn't the one named before
        // (S778), as at the tail's start (S207).
        if (moved) unawaited(_proveMoved(chatId));
      case TailContext(:final reading, :final place):
        final context = _context[chatId] ??= _Context();
        if (_takes(chatId, SummaryPart.line, place, reading.at)) {
          context.lineAt = reading.at;
        }
        if (_takes(chatId, SummaryPart.context, place, reading.at)) {
          context.take(
            tokens: reading.tokens,
            at: reading.at,
            model: reading.model,
            window: reading.window,
          );
        }
        _update(chatId, _withContext(chatId, row));
        _contextRead(chatId);
      case TailTitle(:final title):
        _titles[chatId] = (_titles[chatId] ?? 0) + 1;
        _title[chatId] = title;
        _update(chatId, row.copyWith(name: _nameOf(chatId)));
      case TailWrote(:final at):
        _update(chatId, row.copyWith(latestLineAt: _toTheSecond(at)));
        _readBackground(chatId);
      // Its words for what it does now, for an agent whose progress notes
      // give them (S255).
      // A poll names its command on the row as on the line, in the same
      // row as its step (S336).
      case TailWords(:final step, :final words):
        _update(
          chatId,
          _withRunning(
            chatId,
            row.copyWith(
              status: _withWords(row, row.status, words),
              step: _stepOf(row, row.status, step),
            ),
          ),
        );
      // What the session runs on, for its row and its later launches (S85).
      case TailRunsOn(:final model, :final effort):
        agents.runsOnRead(chatId, model: model, effort: effort);
      // The window it runs with from here (S348), none included: a pick
      // onto a model of none leaves its count alone.
      case TailWindow(:final window, :final at, :final auto):
        _windows[chatId] = (_windows[chatId] ?? 0) + 1;
        (_context[chatId] ??= _Context()).window = window;
        // Claude's auto-compact window, its `/autocompact` set or named,
        // is its live session's (S596): its record keeps it, its `auto` as
        // the tokens it stands for on the model it runs on.
        if (programOf(row.agentKind)?.windowInSettings ?? false) {
          final tokens =
              window ??
              (auto
                  ? switch (settings[row.agentKind]) {
                      final WindowSettings windows => windows.autoOf(
                        _context[chatId]?.model ?? agents.windowModelOf(chatId),
                      ),
                      _ => null,
                    }
                  : null);
          if (tokens != null) agents.windowRead(chatId, tokens, at: at);
        }
        _update(chatId, _withContext(chatId, row));
      // The queue's moves come as items; the threads keep their lines
      // (S94; ThreadService); a turn that ended short is AutoResume's
      // (S146), which writes its chat's interruption; an interrupt's end,
      // a turn nothing typed, a line that starts a turn (S211), the
      // server's typed note (S296), and its program's version (S147), are
      // its record's ([_tellRecord]).
      case TailDequeued() ||
          TailNoteIn() ||
          TailThreadSpan() ||
          TailLoopStop() ||
          TailTurnFailed() ||
          TailTurnInterrupted() ||
          TailTurnStarted() ||
          TailTurnBegan() ||
          TailVersion():
    }
  }

  /// Tells chat [chatId]'s record what [event], its transcript's, says of
  /// its turn (S156, Resting means settled): the messages its agent took,
  /// queued or had pulled back (S207), the server's typed notes among them
  /// (S296), its compaction's line, a turn
  /// nothing typed, as a background task's notice begins, its turn's end,
  /// or an interrupt's, which ends it as well (compaction.md, At rest), a
  /// failed one's AutoResume's, and its queue as Claude's transcript has
  /// it.
  void _tellRecord(int chatId, TailEvent event) {
    // What it proves of what was typed into it, which goes from where it waited
    // there and then ([_goesIn]): a message of yours or another agent's, or the
    // server's typed note (S296), taken or queued; one pulled back by Up,
    // untaken, begins no turn (S207).
    agents.proveBy(chatId, event);
    switch (event) {
      case TailItems(:final items, :final places):
        if (items
                .where((item) => item.kind == ChatItemKind.compaction)
                .lastOrNull
            case final line?) {
          // By its line's place: one before the latest `/compact` is an
          // earlier compaction's.
          agents.tellTurn(
            chatId,
            (terminal) => m.Compacted(
              terminal,
              at: line.at,
              place: places[line.id],
            ),
          );
        }
        // Claude's interrupt line: its turn ends there, with no end of its
        // own.
        if (items.where(isInterrupt).lastOrNull case final line?) {
          agents.tellTurn(
            chatId,
            (terminal) =>
                m.TurnEnded(terminal, at: line.at, place: places[line.id]),
          );
        }
      // A turn nothing typed, as a background task's notice begins: it
      // holds rest until its end, its shells running or not (compaction.md,
      // At rest).
      case TailTurnStarted(:final at, :final place):
        agents.tellTurn(
          chatId,
          (terminal) => m.Typed(terminal, at: at, place: place),
        );
      // A line that starts its turn, as at work reads it (S211).
      case TailTurnBegan(:final at, :final place, :final yours):
        agents.tellTurn(
          chatId,
          (terminal) =>
              m.TurnBegan(terminal, at: at, place: place, yours: yours),
        );
      // An interrupt's cut its turn short, where its agent's own end got it
      // through (S852).
      case TailTurnFinished(failed: false, :final at, :final place) ||
          TailTurnInterrupted(:final at, :final place):
        agents.tellTurn(
          chatId,
          (terminal) => m.TurnEnded(
            terminal,
            at: at,
            place: place,
            byItself: event is TailTurnFinished,
          ),
        );
      // The version its program's newest line names (S147).
      case TailVersion(:final named):
        agents.tellVersion(chatId, named.version, at: named.at);
      default:
    }
    if (_turnEndOf(event) case (:final ending, :final place)) {
      agents.logUntakenBy(chatId, ending.at, place: place);
    }
    if (transcripts.queueEmpty(chatId) case final empty?) {
      agents.tellQueue(chatId, queued: !empty);
    }
  }

  /// [row] with [chatId]'s context as its transcripts told it (§22): the
  /// window it runs with ([_windowOf]); a cache warm for its life after
  /// its latest request, for an agent that tells one (AgentProgram.cacheLife),
  /// as its newest reading tells it, a working agent's too (S152), or
  /// after its turn's end when none was read; when its newest turn was
  /// over, however it ended (A480), as its record knows an interrupt's and
  /// a failure's too; and whether the idle rule compacts it.
  ChatListRow _withContext(int chatId, ChatListRow row) {
    final chat = agents.chat(chatId);
    final context = _context[chatId];
    final program = programOf(row.agentKind);
    final life = program?.cacheLife;
    final ended = context?.lastTurnEndedAt;
    final request = lastRequestAt(chatId);
    return row.copyWith(
      contextTokens: context?.tokens,
      contextWindow: _windowOf(chatId, row.agentKind),
      lastTurnEndedAt: ended,
      turnOverAt: _turnOverOf(chatId),
      cacheWarmUntil: life != null && request != null
          ? request.add(life)
          : null,
      autoCompact: chat?.autoCompact ?? (program?.compactsWhenIdle ?? false),
    );
  }

  /// When [chatId]'s agent last asked its model anything, as its newest
  /// reading tells it, one of a turn cut short too, or its turn's end when
  /// none was read (§22): what its cache's life counts from, and the hour
  /// after which its resume compacts first (S708). Null for none known.
  DateTime? lastRequestAt(int chatId) =>
      _context[chatId]?.at ?? _context[chatId]?.lastTurnEndedAt;

  /// When the agent on terminal [terminal] last had an answer of its
  /// model's (S823), as its transcript, read to its end now, tells it, a
  /// refusal's too, as one past its limit, or a subagent's, of the session
  /// whose transcript is [transcript]. Null for a terminal on no chat, and
  /// for none known, as while its chat isn't read yet ([readsBeforeAnswerOn]).
  Future<DateTime?> lastAnswerOn(String terminal, String? transcript) async {
    final agent = agents.agents[terminal];
    if (agent == null) return null;
    final chatId = agent.chatId;
    await readToEnd(chatId);
    final own = [?lastRequestAt(chatId), ?_failedAt[chatId]];
    if (own.isEmpty) return null;
    final subagents = transcript == null
        ? null
        : await programOf(agent.kind)?.subagentsWroteAt(transcript);
    return [
      ...own,
      ?subagents,
    ].reduce((newest, at) => at.isAfter(newest) ? at : newest);
  }

  /// What [lastAnswerOn] of terminal [terminal] needs read first, as the
  /// server starts: its own chat's transcripts ([readOnce]). Null once they
  /// are.
  Future<void>? readsBeforeAnswerOn(String terminal) {
    final agent = agents.agents[terminal];
    return agent == null ||
            _summarized.isCompleted ||
            _onceRead.contains(agent.chatId)
        ? null
        : readOnce(agent.chatId);
  }

  /// When [chatId]'s agent's newest turn was over, however it ended (A480):
  /// the later, by their places (S674), of its last own end, as its
  /// transcripts told it, and the end its record knows, an interrupt's or a
  /// failure's too, which a terminal it just came back on has none of yet.
  DateTime? _turnOverOf(int chatId) {
    final own = _context[chatId]?.lastTurnEndedAt;
    final over = agents.turnOverOf(chatId);
    if (own == null || over == null) return own ?? over;
    final terminal = agents.recordOf(chatId)!.latestTerminal!;
    final ownIsLater = switch ((
      _newest[chatId]?[SummaryPart.ended],
      terminal.placeAt(terminal.endedIn),
    )) {
      (final end?, final place?) => transcripts.comesAfter(
        chatId,
        end,
        (place: place, at: over),
      ),
      _ => own.isAfter(over),
    };
    return ownIsLater ? own : over;
  }

  /// The window [chatId]'s context is measured against (§22): for an agent
  /// whose settings give it, as Claude's, the auto-compact window its live
  /// session runs with for the model its newest reading names, else the
  /// one it runs on, as its record keeps it (S596), until its own command
  /// sets another; else the one its settings save for that model, its own
  /// `auto` as the tokens it stands for. For any other agent, the one its
  /// transcript tells, as Codex's and Grok's.
  int? _windowOf(int chatId, AgentKind kind) {
    final context = _context[chatId];
    if (!(programOf(kind)?.windowInSettings ?? false)) return context?.window;
    final model = context?.model ?? agents.windowModelOf(chatId);
    return agents.sessionWindowOf(chatId, model) ??
        settings[kind]?.windowOf(model);
  }

  /// Tells each row the window its context is measured against now
  /// (S596; [_windowOf]), as its agent's settings were written: one whose
  /// live session runs with its own says that one still.
  void windowsChanged() {
    for (final MapEntry(key: chatId, value: row) in _rows.entries.toList()) {
      final window = _windowOf(chatId, row.agentKind);
      if (window != row.contextWindow) {
        _update(chatId, row.copyWith(contextWindow: window));
      }
    }
  }

  /// Whether [chatId]'s transcripts told a line past its newest turn's end,
  /// an item or a reading of its context: a turn under way (S152; Compactor).
  bool wroteSinceEnd(int chatId) => switch (_newest[chatId]) {
    {SummaryPart.line: final line, SummaryPart.ended: final ended} =>
      transcripts.comesAfter(chatId, line, ended),
    _ => false,
  };

  /// Shows the newest call running in [chatId], or none: one in its turn,
  /// or a command its agent left running in the background (S58).
  void _setRunning(int chatId, {bool announce = true}) {
    final row = _rows[chatId];
    if (row == null) return;
    _update(chatId, _withRunning(chatId, row), announce: announce);
  }

  /// [row], chat [chatId]'s, with the newest of what its agent runs
  /// ([_runningOf]), and all that runs under it ([_backgroundOf]).
  ChatListRow _withRunning(int chatId, ChatListRow row) {
    // At its rest, an agent whose transcript leaves a call unended, as
    // Antigravity's leaves one you denied on its dialog, runs none of its
    // turn's calls (AgentProgram.transcriptEndsEveryCall, S259).
    if (_restEndsCalls(row)) _running.remove(chatId);
    final newest = _runningOf(chatId);
    return row.copyWith(
      runningCommand: newest?.command,
      runningSince: newest?.since,
      runningCommandCode: newest?.code,
      background: _backgroundOf(chatId, row.agentKind),
    );
  }

  /// All that runs under [chatId]'s agent, of [kind], the oldest first (S975;
  /// [ChatListRow.background]): what its transcript told, and what its
  /// subagents' own did beside it.
  List<BackgroundRun> _backgroundOf(int chatId, AgentKind kind) => [
    for (final run in _runsOf(chatId))
      if (run.id case final id?)
        BackgroundRun(
          id: id,
          kind: run.kind,
          words: run.words,
          code: run.words == null ? null : run.code,
          since: run.since,
          agentType: run.agentType,
          model: switch (run.model) {
            final model? => agents.modelNameOf(kind, model),
            null => null,
          },
          startedBy: run.startedBy,
        ),
  ];

  List<LeftRun> _runsOf(int chatId) =>
      _subagents[chatId]?.runs.all ?? _background[chatId]?.runs ?? const [];

  /// Keeps [now], what runs under [chatId]'s agent, and has its subagents'
  /// own transcripts read on for it (S975; [SubagentRuns]): a new one's for a
  /// new transcript, or a new process on the same.
  void _keepBackground(int chatId, RunsNow now) {
    _background[chatId] = now;
    final (:runs, ran: _, :transcript, :since) = now;
    final program = switch (_rows[chatId]) {
      final row? => programOf(row.agentKind),
      null => null,
    };
    final kept = _subagents[chatId];
    if (transcript == null || program == null) {
      _subagents.remove(chatId)?.runs.close();
      _tellRuns(chatId);
      return;
    }
    if (kept == null ||
        kept.transcript != transcript ||
        kept.runs.since != since) {
      kept?.runs.close();
      _subagents[chatId] = (
        transcript: transcript,
        runs: SubagentRuns(
          records: program.subagentRecordsOf(transcript),
          // The one its pages ask too.
          readerOf: (path) =>
              transcripts.readerOfSubagentAt(path, program.kind),
          overAtNow: (record) => transcripts.overAtNow(record, program.kind),
          since: since,
          changed: () {
            if (_subagents[chatId]?.runs.endedUntold ?? false) {
              _readBackground(chatId);
            }
            _setRunning(chatId);
            _tellRuns(chatId);
          },
          log: _log,
        ),
      );
    }
    _subagents[chatId]!.runs.take(runs);
    _tellRuns(chatId);
  }

  void _tellRuns(int chatId) {
    if (!_runsMoved.isClosed) _runsMoved.add(chatId);
  }

  /// Forgets what ran under [chatId]'s agent: its process or its transcript
  /// went, and what it ran with it.
  void _dropBackground(int chatId) {
    _background.remove(chatId);
    _subagents.remove(chatId)?.runs.close();
    _tellRuns(chatId);
  }

  /// The newest of what [chatId]'s agent runs, its calls' and what it left
  /// running in the background, as its row shows it, and whether it's code
  /// (S426); none for nothing. While its agent's latest step is a poll, the
  /// command that poll waits on, as its live line names it, from the same
  /// record of the commands left running, and since when that command runs
  /// (S336; chat.md, *One machine decides it*, 2).
  ({String command, bool? code, DateTime since})? _runningOf(int chatId) {
    final tail = _tails[chatId];
    if (tail?.step case ChatStep(
      kind: ChatStepKind.waits,
      text: final command?,
      item: final poll?,
    )) {
      return (
        command: command,
        code: poll.waitsOnCode,
        since: tail!.polledBy(poll.id)?.since ?? poll.at,
      );
    }
    // A command a script built, as through a variable, names nothing until
    // its record names it (chat.md, *One machine decides it*, 5): the
    // newest named one does meanwhile.
    final running = [
      for (final call in _running[chatId]?.values ?? <ChatItem>[])
        if (_commandOf(call) case (:final command, :final code))
          (command: command, code: code, since: call.at),
      for (final run in _background[chatId]?.runs ?? const <LeftRun>[])
        if ((run.counted, run.words) case (true, final words?))
          (command: words, code: run.code, since: run.since),
    ];
    running.sort((a, b) => a.since.compareTo(b.since));
    return running.lastOrNull;
  }

  /// Whether [row]'s agent is at rest, and its transcript may leave a call
  /// its turn ended with no end of its own
  /// (AgentProgram.transcriptEndsEveryCall).
  bool _restEndsCalls(ChatListRow row) {
    if (row.status?.state case AgentState.idle || AgentState.done) {
      return switch (agents.agents[row.agentId]?.kind) {
        final kind? => !(programOf(kind)?.transcriptEndsEveryCall ?? true),
        null => false,
      };
    }
    return false;
  }

  /// Reads again what [chatId]'s agent left running in the background
  /// (S58), after the read under way, or once that one is dropped: its
  /// record told all its live terminal's process runs now (S239), and its
  /// row shows its newest if it's the newest running. A read dropped, as
  /// its transcript switched or its tail went, ends there and holds the
  /// next back no more (S274; [KeyedRead.whenDropped]): the record's read
  /// it began tells nothing once overtaken, switched or on another
  /// terminal ([AgentService.readBackground]).
  void _readBackground(int chatId) {
    final read = (_backgroundReads[chatId] ?? Future<void>.value()).then((
      _,
    ) async {
      if (_closed || !_tails.containsKey(chatId)) return;
      final read = _commandReads.begin(chatId, at: null);
      try {
        // Its record hears all of them, each read: no launch takes it while
        // one runs (S156), and one it held that no read shows has ended.
        final running = await Future.any([
          agents.readBackground(chatId),
          read.whenDropped.then((_) => null),
        ]);
        // Its agent may have ended, or its transcript switched, meanwhile.
        if (_closed ||
            !_tails.containsKey(chatId) ||
            !read.lands ||
            running == null) {
          return;
        }
        _keepBackground(chatId, running);
        _setRunning(chatId);
      } finally {
        read.end();
      }
    });
    final tracked = _backgroundReads[chatId] = read.catchError((Object error) {
      _log.couldNot('read chat $chatId\'s background commands', error);
    });
    unawaited(
      tracked.whenComplete(() {
        if (identical(_backgroundReads[chatId], tracked)) {
          _backgroundReads.remove(chatId);
        }
      }),
    );
  }

  /// What running [call] shows on its row: its words, and whether its
  /// adapter marks them code (S426), else its tool's name, words.
  static ({String command, bool? code})? _commandOf(ChatItem? call) =>
      switch (call) {
        null => null,
        ChatItem(:final toolSummary?, :final toolSummaryCode)
            when toolSummary.isNotEmpty =>
          (command: toolSummary, code: toolSummaryCode),
        ChatItem(:final toolName) => (command: toolName ?? 'tool', code: false),
      };

  Future<void> _summarizeAll() async {
    if (_summarizing) {
      _summarizeAgain = true;
      return;
    }
    _summarizing = true;
    try {
      do {
        _summarizeAgain = false;
        // Every chat's, in the start's order (S520; StartReads): the most
        // recently active first, a few at a time, a device's open first.
        await Future.wait([
          for (final chat in agents.chats.values.toList())
            startReads.run(chat.id!, () async {
              if (_closed) return;
              if (_stateOf(chat.id!).endedAt != null &&
                  _readFrom.containsKey(chat.id)) {
                return;
              }
              await _summarize(chat, unlessUnchanged: true);
            }, ready: transcripts.threads?.catchingUp(chat.id!)),
        ]);
      } while (_summarizeAgain);
    } finally {
      _summarizing = false;
    }
  }

  /// Reads chat [chatId]'s transcripts' end again, changed or not, as
  /// [_summarize] reads them, for the terminal hc lost (S452; startup.md,
  /// The agents after a restart): its record takes whether its turn was
  /// open then and what it left running, which decide what goes on. It
  /// reads them only past where its reads before reached, as every read
  /// does (S301, S328): what they found there, its tail's word included,
  /// stands for what it doesn't read again ([afterLoss]). Returns once its
  /// record took them, or the read gave up.
  Future<void> readLoss(int chatId) async {
    if (agents.chat(chatId) case final chat?) {
      await _summarize(chat, afterLoss: true);
    }
  }

  /// Fills [chat]'s row from its transcripts' end, where the live tail has
  /// not told newer, unless a summary begun after it landed first
  /// ([_summaryLanded]); [unlessUnchanged], only when they changed since
  /// the last read; [afterLoss], for its terminal hc lost, whose record
  /// takes whether its session's transcript ends at rest, as the first read
  /// after a start does: from what it reads past where its reads before
  /// reached, else as they and its tail had it for that session (S301,
  /// S452).
  Future<void> _summarize(
    Chat chat, {
    bool unlessUnchanged = false,
    bool afterLoss = false,
  }) async {
    final begun = _summariesBegun[chat.id!] =
        (_summariesBegun[chat.id!] ?? 0) + 1;
    // Its session's start is read from the files it takes, a read begun as
    // it takes them: one switched to another transcript meanwhile, as a
    // `/clear` switches it, writes none (S185; [_sessionReads]).
    final session = _sessionReads.begin(chat.id!, at: null);
    var cut = false;
    // Its record's latest terminal, when hc runs it no more as the read
    // begins: what the read finds of its session's transcript is what that
    // terminal left, nothing writing there since (S233). hc's word, which
    // the start's snapshot gives before its record hears the loss.
    final latest = agents.recordOf(chat.id!)?.latestTerminal;
    final lost =
        latest == null || (agents.agents[latest.address]?.live ?? false)
        ? null
        : latest.address;
    try {
      // Its session's transcript, where the server writes it, as its
      // mirror gives it now (S348).
      if (agents.chat(chat.id!)?.sessionId case final held?) {
        await catchUp?.call(chat.agentKind, held);
      }
      // Its threads' lines are theirs (S94): its latest message is its own.
      await transcripts.threads?.catchingUp(chat.id!);
      var rows = await transcripts.transcriptsOf(chat.id!);
      // A session brought in whose history is still to be taken, as its
      // server stopped first, or what its mirror runs on was yet to come
      // (S944).
      if (rows.isEmpty && (agents.recordOf(chat.id!)?.yetToRunHere ?? false)) {
        await agents.takesHistory(chat.id!);
        rows = await transcripts.transcriptsOf(chat.id!);
      }
      final files = transcripts.chatFiles(chat.id!, rows);
      final stats = await _statsOf(files);
      final mark = _markOf(stats);
      if (unlessUnchanged && _readFrom[chat.id] == mark) return;
      // Its first read since the server started reads past what its row's
      // kept read reached, which stands for the rest (S301).
      final firstRead = !_readFrom.containsKey(chat.id);
      final floors = _floorsOf(chat.id!, stats);
      final anew = {
        for (final mark in _marks[chat.id!] ?? const <TranscriptMark>[])
          if (!floors.containsKey(mark.path)) mark.path,
      };
      final sessionId = agents.chat(chat.id!)?.sessionId;
      // The index its agent keeps its titles in, read for the rows; an
      // agent with none tells them in its transcripts (S197).
      final index = this.titles?.indexOf(chat.agentKind);
      await index?.read;
      final titles = _titles[chat.id] ?? 0;
      final windows = _windows[chat.id] ?? 0;
      final (:summary, title: told) = await transcripts.summaryOf(
        chat.agentKind,
        // Each part of each in its place, as its pages show them (S648).
        transcripts.partFiles(chat.id!, rows),
        answersReadTo: agents.chat(chat.id!)?.answersReadTo,
        titled: index == null,
        // Whether its newest transcript tells its window apart, as that
        // one's agent writes it.
        windowApart:
            programOf(
              files.lastOrNull?.agent ?? chat.agentKind,
            )?.windowApart ??
            false,
        session: sessionId,
        floors: floors,
      );
      // A session it holds that its transcripts don't yet, as one brought
      // in that waits where it runs: the title its transcript tells, as
      // Bring in found it (S197). An index's is read by [_indexTitle].
      final held = agents.chat(chat.id!)?.sessionId;
      final coming =
          index == null &&
              held != null &&
              !files.any((file) => file.key == held)
          ? (await agents.outside?.find(chat.agentKind, chat.cwd, held))?.title
          : null;
      // What its live agent runs, as its newest transcript names it, while
      // its record knows none (S147): none for a terminal hc runs no more
      // ([lost]), which its record still holds live while it stores that
      // loss (S452).
      final terminal = lost == null
          ? agents.recordOf(chat.id!)?.liveTerminal
          : null;
      final version = terminal != null && terminal.version == null
          ? await transcripts.versionIn(chat.id!)
          : null;
      final row = _rows[chat.id];
      if (row == null || _closed) return;
      // Its record takes what they told of its turns (S133), as one whose
      // terminal was lost does: whether its session's transcript ends at
      // rest, read back from its end by place (S233); for the first read,
      // and the read after a loss (S452), as its kept read and its tail had
      // it for that session, where what it read past them tells none
      // (S301).
      Future<void> tellsTurns() {
        final kept = _atRest[chat.id];
        final rest = switch (summary.sessionAtRest) {
          final atRest? => (
            atRest: atRest,
            endedIn: summary.sessionEndedIn,
            turnIn: summary.sessionTurnIn,
          ),
          null when (firstRead || afterLoss) && kept?.of == sessionId => (
            atRest: kept?.atRest,
            endedIn: kept?.endedIn,
            turnIn: kept?.turnIn,
          ),
          null => null,
        };
        return agents.tellTurnsRead(
          chat.id!,
          lost: lost,
          atRest: rest?.atRest,
          endedIn: rest?.endedIn,
          turnIn: rest?.turnIn,
        );
      }

      // None of it, when a summary begun after it landed, as a later
      // resume's: that one read newer (S474). But a loss that still waits on
      // this read is told by it, as that one may be telling it yet: done
      // untold, it would go by what its record last heard (S761).
      if ((_summaryLanded[chat.id] ?? 0) > begun) {
        final latest = agents.recordOf(chat.id!)?.latestTerminal;
        if (afterLoss && (latest?.lossUnread ?? false)) await tellsTurns();
        return;
      }
      _summaryLanded[chat.id!] = begun;
      _readFrom[chat.id!] = mark;
      // Where it reached, only with words it found (S380, S401): one that
      // found none, as one its budget stopped short of them, keeps where
      // the read before it reached in each transcript it read from there
      // ([floors]), so the next reads that part again. One that shrank
      // since, as one written anew, keeps none, read from its end next as
      // ever, so its old mark never stands over what it grows back to.
      _marks[chat.id!] = summary.latestWords != null
          ? [
              for (final stat in stats)
                if (stat.size case final size?)
                  TranscriptMark(
                    path: stat.path,
                    size: size,
                    readTo: summary.readTo[stat.path] ?? floors[stat.path] ?? 0,
                  ),
            ]
          : [
              for (final mark in _marks[chat.id!] ?? const <TranscriptMark>[])
                if (floors.containsKey(mark.path)) mark,
            ];
      if (version != null) {
        agents.tellVersion(chat.id!, version.version, at: version.at);
      }
      // The newest title: the coming session's, else its transcripts',
      // unless the tail told one while they were read. Your name shows over
      // it.
      if ((coming ?? told) case final title?
          when (_titles[chat.id] ?? 0) == titles) {
        _title[chat.id!] = title;
      }
      // Its sessions, and the title its agent's index gives the newest
      // that it names, when its agent keeps one (S197). One its tail told
      // since its transcripts were read stays, the newest.
      final read = [for (final file in files) file.key];
      // A transcript written anew, which this read took whole, holds none of
      // what was read of it before.
      _newest[chat.id]?.removeWhere(
        (_, line) => anew.contains(line.place.path),
      );
      // Whether what this read found of [part] stands, its tail telling no
      // later one while it read.
      bool stands(SummaryPart part) => switch (summary.places[part]) {
        (:final place, :final at) => _takes(chat.id!, part, place, at),
        null => false,
      };
      _sessions[chat.id!] = [
        ...read,
        for (final told in _sessions[chat.id] ?? const <String>[])
          if (!read.contains(told)) told,
      ];
      _indexTitle(chat.id!);
      final message = summary.latestMessage;
      final newer = message != null && stands(SummaryPart.message);
      // Its words, unless its tail told newer while its transcripts were
      // read (S380).
      if (summary.latestWords case final words?
          when stands(SummaryPart.words)) {
        _words[chat.id!] = words;
      }
      final lineAt = switch (summary.latestLineAt) {
        final at? => _toTheSecond(at),
        null => null,
      };
      final context = _context[chat.id!] ??= _Context();
      if (summary.contextRead && stands(SummaryPart.context)) {
        context.take(
          tokens: summary.contextTokens,
          at: summary.contextAt,
          model: summary.contextModel,
          window: summary.contextWindow,
        );
      }
      // The window its session runs with, as its newest line apart told it
      // (S348), unless the tail told one while its transcripts were read.
      if (summary.runsWithRead && (_windows[chat.id] ?? 0) == windows) {
        context.window = summary.runsWith;
      }
      final ended = stands(SummaryPart.ended);
      if (ended) context.lastTurnEndedAt = summary.lastTurnEndedAt;
      if (stands(SummaryPart.ending)) context.ending = summary.lastTurnEnding;
      // A turn under way, as the tail tells only the lines after (S152).
      if (stands(SummaryPart.line)) {
        context.lineAt = summary.writtenAt;
      }
      final answers = stands(SummaryPart.answered);
      _update(
        chat.id!,
        _withContext(chat.id!, row).copyWith(
          name: _nameOf(chat.id!),
          latestMessage: newer ? rowTextOf(message) : row.latestMessage,
          latestMessageAt: newer ? message.at : row.latestMessageAt,
          latestLineAt:
              lineAt != null &&
                  (row.latestLineAt == null ||
                      lineAt.isAfter(row.latestLineAt!))
              ? lineAt
              : row.latestLineAt,
          answeredAt: answers ? summary.answeredAt : row.answeredAt,
        ),
      );
      // Its first read tells its record the context its kept read holds
      // when what it read past that tells none (S301).
      if (summary.contextRead ||
          (firstRead && _context[chat.id]?.tokens != null)) {
        _contextRead(chat.id!);
      }
      if (summary.lastTurnFailedAt case final at?
          when stands(SummaryPart.failed)) {
        _failedAt[chat.id!] = at;
      }
      // Its turn's end, read here as the tail reads it later (S168): one
      // its tail began after, as at a restart, ends what was typed before.
      // A failure's line ends its turn too, with no end of its own (S207).
      // The first read takes its kept read's where what it read past that
      // tells none (S301).
      if (_laterEnd(
                chat.id!,
                (at: summary.lastTurnEndedAt, places: summary.places),
                (at: summary.lastTurnFailedAt, places: summary.places),
              ) ??
              (firstRead
                  ? _laterEnd(
                      chat.id!,
                      (
                        at: _context[chat.id]?.lastTurnEndedAt,
                        places: _newest[chat.id],
                      ),
                      (at: _failedAt[chat.id], places: _newest[chat.id]),
                    )
                  : null)
          case (:final at, :final place)?) {
        agents.tellTurn(
          chat.id!,
          (terminal) => m.TurnEnded(
            terminal,
            at: at,
            place: place,
            read: true,
            byItself:
                at == summary.lastTurnEndedAt &&
                summary.lastTurnEnding?.kind == TurnEndKind.through,
          ),
        );
      }
      if (summary.sessionAtRest case final atRest?) {
        _atRest[chat.id!] = (
          atRest: atRest,
          endedIn: summary.sessionEndedIn,
          turnIn: summary.sessionTurnIn,
          of: sessionId,
        );
      }
      await tellsTurns();
      _answersRead(
        chat.id!,
        readTo: ended ? summary.answersReadTo : null,
        answeredAt: answers ? summary.answeredAt : null,
      );
      // What runs, its live tail tells, its read back seeding it (S279):
      // never a read of its end, which a newer line or transcript may have
      // overtaken.
      _keep(chat.id!);
      // When its session began, read once its newest transcript is one its
      // kept read didn't read it from (S301); for the read after a loss, as
      // for the first, once it's one the reads before didn't read it from
      // (S452): it reads its transcripts again, changed or not.
      final newest = files.lastOrNull?.key;
      if ((!firstRead && !afterLoss) ||
          newest == null ||
          _sinceOf[chat.id] != newest ||
          _rows[chat.id]?.sessionSince == null) {
        await _readSessionSince(chat.id!, files: files, taken: session);
      }
    } on ReadsOver {
      // Nothing it would have read is told, nor taken for read (S983).
      cut = true;
      rethrow;
    } on Object catch (error) {
      _log('could not read chat ${chat.id}\'s transcripts: $error');
    } finally {
      session.end();
      if (!cut) _wasRead(chat.id!);
    }
  }

  /// Puts on [chatId]'s row when its agent's session began (S95), the
  /// first time its newest transcript tells, read from its transcripts as
  /// they are now, or from the [files] a summary took under its [taken]
  /// read, begun as it took them: one read at a time, but for one whose
  /// transcript switched as it read ([_sessionReads]), which writes none.
  Future<void> _readSessionSince(
    int chatId, {
    List<TranscriptFile>? files,
    KeyedRead<int, Null>? taken,
  }) async {
    if (agents.chat(chatId) == null || _sessionReads.newestOf(chatId) != null) {
      return;
    }
    final read = taken ?? _sessionReads.begin(chatId, at: null, newest: true);
    try {
      final listed =
          files ??
          transcripts.chatFiles(
            chatId,
            await transcripts.transcriptsOf(chatId),
          );
      final since = await sessionStart(listed);
      final row = _rows[chatId];
      if (row == null || _closed || !read.lands) return;
      if (listed.lastOrNull?.key case final newest?) {
        _sinceOf[chatId] = newest;
      }
      _update(chatId, row.copyWith(sessionSince: since));
    } on Object catch (error) {
      _log.couldNot('read when chat $chatId\'s session began', error);
    } finally {
      if (taken == null) read.end();
    }
  }

  /// Keeps on [chatId]'s chat row what its transcripts told of its answers
  /// to you (S82): read up to the turn ended at [readTo], and [answeredAt],
  /// so a start reads only the turns after them. Your turn's end is news
  /// as its call writes it (S211; CallService), never apart from it.
  void _answersRead(int chatId, {DateTime? readTo, DateTime? answeredAt}) {
    if (readTo == null && answeredAt == null) return;
    unawaited(
      agents
          .answersRead(chatId, readTo: readTo, answeredAt: answeredAt)
          .catchError((Object error) {
            _log('could not keep chat $chatId\'s answers read: $error');
          }),
    );
  }

  /// The later by its place of chat [chatId]'s newest turn's end [ended]
  /// and its newest line that ends one short, [failed], each with where it
  /// stands among its places; null for neither.
  ({DateTime at, TranscriptPlace? place})? _laterEnd(
    int chatId,
    ({DateTime? at, Map<SummaryPart, PlacedLine>? places}) ended,
    ({DateTime? at, Map<SummaryPart, PlacedLine>? places}) failed,
  ) {
    final end = switch (ended.at) {
      final at? => (at: at, place: ended.places?[SummaryPart.ended]?.place),
      null => null,
    };
    final short = switch (failed.at) {
      final at? => (at: at, place: failed.places?[SummaryPart.failed]?.place),
      null => null,
    };
    return switch ((end, short)) {
      (
        (at: final endAt, place: final endIn?),
        (at: final shortAt, place: final shortIn?),
      ) =>
        transcripts.comesAfter(
              chatId,
              (place: shortIn, at: shortAt),
              (place: endIn, at: endAt),
            )
            ? short
            : end,
      _ => end ?? short,
    };
  }

  /// What [files] are now, as far as their stats tell, without reading
  /// them: each one's size and when it was last written, none for one
  /// that isn't there.
  static Future<List<({String path, int? size, DateTime? modified})>> _statsOf(
    List<TranscriptFile> files,
  ) async => [
    for (final file in files)
      switch (await transcriptAt(file.path).stat()) {
        FileStat(type: FileSystemEntityType.notFound) => (
          path: file.path,
          size: null,
          modified: null,
        ),
        final FileStat stat => (
          path: file.path,
          size: stat.size,
          modified: stat.modified.toUtc(),
        ),
      },
  ];

  /// [stats] as one mark, which tells whether they changed.
  static String _markOf(
    List<({String path, int? size, DateTime? modified})> stats,
  ) => [
    for (final stat in stats)
      stat.size == null
          ? '${stat.path} -'
          : '${stat.path} ${stat.size} '
                '${stat.modified!.microsecondsSinceEpoch}',
  ].join('\n');

  /// Where [chatId]'s next read starts in each of its transcripts, now
  /// [stats]: where its last read reached in each one that kept its path
  /// and didn't shrink since (S301). One it didn't read, or that shrank,
  /// as one written anew, is read from its end as ever.
  Map<String, int> _floorsOf(
    int chatId,
    List<({String path, int? size, DateTime? modified})> stats,
  ) {
    final marks = _marks[chatId];
    if (marks == null) return const {};
    return {
      for (final stat in stats)
        if ((
              marks.where((mark) => mark.path == stat.path).firstOrNull,
              stat.size,
            )
            case (final mark?, final size?) when size >= mark.size)
          stat.path: mark.readTo,
    };
  }

  /// Puts on [chatId]'s row when the idle rule will send its agent
  /// `/compact` (§22), or null when it won't (Compactor). It's told so at each
  /// change of the row and each move of its agent, whose own change is told
  /// already (S913).
  void setCompactsAt(int chatId, DateTime? at) {
    final row = _rows[chatId];
    if (row == null || row.compactsAt == at) return;
    _update(chatId, row.copyWith(compactsAt: at));
  }

  /// Puts on [chatId]'s row that a `/compact` the server typed went to hc
  /// at [at], whatever its cause, or with [at] null that none is under way
  /// (S50): as the Compactor's records say, which alone tell whether a
  /// compaction has ended (S165).
  void compactingFrom(int chatId, DateTime? at) {
    final row = _rows[chatId]?.copyWith(compactingSince: at);
    if (row == null) return;
    // Its step counts from it (S699).
    _update(
      chatId,
      row.copyWith(step: _stepOf(row, row.status, _tails[chatId]?.step)),
    );
  }

  /// [at], when a chat's transcript was last written, as its row tells it: to
  /// the second, so what its agent writes within one sends the row once for it.
  static DateTime _toTheSecond(DateTime at) =>
      at.copyWith(millisecond: 0, microsecond: 0);

  void _update(int chatId, ChatListRow next, {bool announce = true}) {
    final row = _rows[chatId];
    if (row == null) return;
    // Its line, decided as each change passes, whatever changed (S380).
    next = next.copyWith(
      line: _lineOf(chatId, savedAt: next.latestMessageAt),
      step: _stepAmong(chatId, next),
    );
    if (row == next) return;
    _rows[chatId] = next;
    _keep(chatId);
    if (announce) _emit(ChatListEventKind.changed, next);
  }

  /// Tells the change of [row], after any being told: a listener's own
  /// change, as the Compactor's time on the row, comes after the one it
  /// heard, in order, never inside it.
  void _emit(ChatListEventKind kind, ChatListRow row) =>
      _tell(ChatListEvent(kind: kind, row: row));

  /// Tells [event] after those told before it ([TellsInOrder]).
  void _tell(ChatListEvent event) {
    if (!_closed) _changes.add(event);
  }

  /// Adds [chat]'s row, read from its transcripts, and puts a member on
  /// its coordinator's row.
  void _addRow(Chat chat) {
    _rows[chat.id!] = _emptyRow(chat, _membersOf(chat.id!));
    _emit(ChatListEventKind.added, _rows[chat.id]!);
    _setMembers(chat.coordinatorChatId);
    untilReadsOver(_summarize(chat));
    _readArtifactsOf(chat.id!);
  }

  /// [coordinatorId]'s members, the oldest first (§19).
  List<TeamMember> _membersOf(int coordinatorId) {
    final members = [
      for (final chat in agents.membersOf(coordinatorId))
        if (chat.memberName != null) chat,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return [
      for (final member in members)
        TeamMember(chatId: member.id!, name: member.memberName!),
    ];
  }

  /// Puts [coordinatorId]'s members on its row, as they are now.
  void _setMembers(int? coordinatorId, {bool announce = true}) {
    if (coordinatorId == null) return;
    final row = _rows[coordinatorId];
    if (row == null) return;
    _update(
      coordinatorId,
      row.copyWith(members: _membersOf(coordinatorId)),
      announce: announce,
    );
  }

  /// [chat]'s row before its transcripts are read: what it last read of
  /// them, as kept, served as it was (S301); with none kept, none.
  ChatListRow _emptyRow(Chat chat, List<TeamMember> members) {
    final columns = _stateOf(chat.id!);
    final read = _restored[chat.id];
    final running = _runningOf(chat.id!);
    final stopped = _stopOf(chat.id!, hasAgent: false);
    return _withContext(
      chat.id!,
      ChatListRow(
        chatId: chat.id!,
        name: _nameOf(chat.id!),
        latestMessage: read?.latestMessage,
        latestMessageAt: read?.latestMessageAt,
        latestLineAt: read?.latestLineAt,
        sessionSince: read?.sessionSince,
        hasArtifacts: read?.hasArtifacts,
        runningCommand: running?.command,
        runningSince: running?.since,
        runningCommandCode: running?.code,
        background: _backgroundOf(chat.id!, chat.agentKind),
        avatarSeed: chat.avatarSeed,
        cwd: chat.cwd,
        agentKind: chat.agentKind,
        hadTerminal: _hadTerminal(chat),
        stopped: stopped,
        stoppedAt: _stoppedAtOf(chat.id!, stopped),
        pendingApprovals: [],
        createdAt: chat.createdAt,
        coordinatorChatId: chat.coordinatorChatId,
        memberName: chat.memberName,
        members: members,
        autoCompact:
            chat.autoCompact ??
            (programOf(chat.agentKind)?.compactsWhenIdle ?? false),
        pausedAt: _pausedAtOf(chat, columns),
        pausing: _pausing(chat),
        resuming: columns.resuming,
        inPauseAll: columns.inPauseAll,
        asleep: columns.asleep,
        comingIn: columns.comingIn,
        projectId: chat.projectId,
        headline: state?.headlineOf(chat.id!)?.text,
        headlineAt: state?.headlineOf(chat.id!)?.at,
        line: _lineOf(chat.id!, savedAt: read?.latestMessageAt),
        seenAt: chat.seenAt,
        answeredAt: chat.answeredAt,
        newsAt: AgentService.newsOf(
          chat,
          forYouAt: agents.forYouAtOf(chat.id!),
        ),
        wroteAt: chat.wroteAt,
        role: chat.role,
        runsOn: agents.runsOnOf(chat.id!),
        pick: agents.pickOf(chat.id!),
        nextAgent: agents.nextAgentOf(chat.id!),
        handsOver: agents.handsOverOf(chat.id!),
        subscription: agents.subscriptionNameOf(chat.id!),
        subscriptionPick: agents.subscriptionPickOf(chat.id!),
        pinnedAt: chat.pinnedAt,
        takesRole: _taken(columns.takesRole),
        pickStep: agents.pickStepOf(chat.id!),
        newsThread: _threadsOf[chat.id]?.news,
        hasThreads: _threadsOf[chat.id]?.any ?? false,
        threadsWaiting: _threadsOf[chat.id]?.waiting ?? 0,
        hasRoutines: routines?.any(chat.id!) ?? false,
        answeredThreads: _answeredThreads[chat.id] ?? const [],
        archivedAt: columns.archivedAt,
        interruption: columns.interruption,
        agentVersion: agents.recordOf(chat.id!)?.runningVersion,
        newVersion: agents.recordOf(chat.id!)?.movingTo,
        moveFailure: agents.recordOf(chat.id!)?.moveFailureSays,
        forYouAt: agents.forYouAtOf(chat.id!),
        atWork: agents.atWorkOf(chat.id!),
        turnOpen: agents.turnOpenOf(chat.id!),
        turnSince: agents.turnSinceOf(chat.id!),
        startingSince: agents.startingSinceOf(chat.id!),
        startLimitSeconds: _startLimitOf(chat.id!),
        unit: _unitOf?.call(chat.id!),
        sendId: chat.sendId,
        issues: _issuesOf(chat.id!),
        waitsOnYou: agents.waitsOnYouOf(chat.id!),
      ),
    );
  }

  /// How long chat [chatId]'s start is given, as its row says it while its
  /// agent starts, or stopped for telling nothing (S677); null otherwise.
  int? _startLimitOf(int chatId) =>
      agents.startingSinceOf(chatId) != null ||
          agents.stopOf(chatId) == AgentStop.noStatus
      ? agents.startLimit.inSeconds
      : null;

  /// [choice], a record's pending role, as the row's wire says it.
  static TakenRole? _taken(m.RoleChoice? choice) =>
      choice == null ? null : TakenRole(role: choice.role);

  /// Chat [chatId]'s state, as its record's projection gives it (S170).
  m.AgentColumns _stateOf(int chatId) =>
      agents.rowOf(chatId) ?? const m.AgentColumns();

  /// Forgets [chatIds], deleted (S101; agents.md, Delete): each row goes,
  /// told as `removed`, its tail ended, and a coordinator that stays
  /// loses it from its members.
  Future<void> forgetChats(Iterable<int> chatIds) async {
    final coordinators = <int>{};
    for (final chatId in chatIds) {
      final row = _rows.remove(chatId);
      _running.remove(chatId);
      _words.remove(chatId);
      _dropBackground(chatId);
      unawaited(_backgroundReads.remove(chatId));
      _pausesAsked.remove(chatId);
      _opening.remove(chatId);
      _readFrom.remove(chatId);
      _wasRead(chatId);
      _onceRead.remove(chatId);
      _restored.remove(chatId);
      _took.remove(chatId);
      _marks.remove(chatId);
      _atRest.remove(chatId);
      _failedAt.remove(chatId);
      _newest.remove(chatId);
      _tries.remove(chatId);
      _sinceOf.remove(chatId);
      _signInRead.remove(chatId);
      _kept.remove(chatId);
      _changed.remove(chatId);
      _toKeep.remove(chatId);
      _titles.remove(chatId);
      _summariesBegun.remove(chatId);
      _summaryLanded.remove(chatId);
      _windows.remove(chatId);
      _title.remove(chatId);
      _sessions.remove(chatId);
      _context.remove(chatId);
      _threadsOf.remove(chatId);
      _answeredThreads.remove(chatId);
      _commandReads.drop(chatId);
      _sessionReads.drop(chatId);
      await _tails.remove(chatId)?.close();
      if (row == null) continue;
      if (row.coordinatorChatId case final coordinator?) {
        coordinators.add(coordinator);
      }
      _tell(ChatListEvent(kind: ChatListEventKind.removed, chatId: chatId));
    }
    coordinators.forEach(_setMembers);
  }

  /// Whether [chat] has had a terminal (S32): hc answered its launch or its
  /// terminal joined, which its address keeps through its end, or it's
  /// paused, its address cleared until its resume; or its session had one
  /// where it came in from, at rest (S944).
  bool _hadTerminal(Chat chat) {
    final columns = _stateOf(chat.id!);
    final record = agents.recordOf(chat.id!);
    return columns.hcAddress != null ||
        columns.pausedAt != null ||
        (record != null && (record.hadTerminal || record.cameAtRest));
  }

  /// When [chat]'s agent paused, as its row says it from [columns]: none
  /// for one that couldn't come back, which its row says stopped (S770).
  DateTime? _pausedAtOf(Chat chat, m.AgentColumns columns) =>
      agents.endedComingBack(chat.id!) ? null : columns.pausedAt;

  /// Whether [chat]'s row says pausing (§21, The calls answer at once): its
  /// record pauses, from the request on, on every device, until its agent
  /// is paused or its pause ended another way (S168); or its mark; or, a
  /// coordinator's, its pause asked while its team's starts close.
  bool _pausing(Chat chat) =>
      _stateOf(chat.id!).pausing ||
      agents.recordOf(chat.id!)?.stand is m.Pausing ||
      (_pausesAsked.contains(chat.id) && _stateOf(chat.id!).pausedAt == null);

  /// Marks chat [chatId]'s pause asked (§21, The calls answer at once): a
  /// coordinator's, as before, and each of its running members', whose
  /// pauses its own asks for (S379). Its row says pausing from the request
  /// on while the team's starts close, which no record can take before
  /// they do, until [on] is false, once its record took the pause or
  /// refused it.
  void pauseAsked(int chatId, {required bool on}) {
    if (!(on ? _pausesAsked.add(chatId) : _pausesAsked.remove(chatId))) {
      return;
    }
    final row = _rows[chatId];
    final chat = agents.chat(chatId);
    if (row == null || chat == null) return;
    _update(chatId, row.copyWith(pausing: _pausing(chat)));
  }
}

/// What a chat's transcripts told of its agent's context (§22), the newest
/// winning by its place (ChatList's own): a summary read while the tail told
/// newer keeps the tail's. Its
/// window is the newest reading's that names one (Codex's), or the one its
/// session runs with, as its newest line apart tells it (Grok's; S348).
final class _Context {
  int? tokens;
  DateTime? at;
  String? model;
  int? window;
  DateTime? lastTurnEndedAt;

  /// When the newest line its transcripts told was written: an item's or
  /// a reading's (S152).
  DateTime? lineAt;

  void take({
    required int? tokens,
    required DateTime? at,
    String? model,
    int? window,
  }) {
    this.tokens = tokens;
    this.at = at;
    if (model != null) this.model = model;
    if (window != null) this.window = window;
  }

  /// The newest line its transcripts told that ends a turn, and how it
  /// ended (S346): its end, unfailed or failed, a failure's line, or an
  /// interrupt, which [lastTurnEndedAt] leaves out.
  TurnEnding? ending;
}
