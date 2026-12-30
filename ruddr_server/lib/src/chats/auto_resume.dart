import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../agents/enter_pressed.dart' show OwnKey;
import '../agents/limit_questions.dart';
import '../agents/server_hc.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../machine/late_start.dart' show LateStart;
import '../machine/provider_accounts.dart' show AccountException, LoginStatus;
import '../machine/subscription_room.dart';
import '../machine/subscriptions.dart' show Subscriptions;
import '../reads_aside.dart' show ReadsOver, untilReadsOver;
import '../refusals.dart';
import '../said_time.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import 'limit_rules.dart';
import '../transcripts/adapter.dart'
    show TurnEndKind, TurnEnding, isInterrupt, resumeNote;
import '../transcripts/chat_tail.dart';
import '../transcripts/lost_connection_lines.dart';
import '../transcripts/turn_failures.dart';
import 'chat_list.dart';

/// Makes a timer that calls [callback] once [after] has passed: the
/// clock's own, or a test's.
typedef TimerOf = Timer Function(Duration after, void Function() callback);

/// A chat with its interruption as it was read, which what's done with it
/// reads after its own writes change it (S170).
typedef _Interrupted = ({Chat chat, Interruption interruption});

/// A try as it goes in (AutoResume._goesIn): its interruption before, and as
/// it goes, and whether it's the one that comes before any giving up.
typedef _Tried = ({Interruption before, Interruption going, bool first});

/// What came of a limit question's answer in its turn (S182): its key
/// pressed; the screen changed since it was chosen, so it's looked at
/// again; or not pressed, its limit gone or hc refusing the key.
enum _Pressed { pressed, changed, not }

/// Resumes the agents whose turn ended short (S146; agents.md, Auto
/// resume), as their transcripts tell why (TurnFailure): a lost
/// connection, the provider at capacity, a usage limit, or the login. Each
/// such chat keeps its interruption on its row (Chat.interruption), so a
/// restart takes it up again; its rail's row tells it.
///
/// - **A resume** types [resumeNote], "Continue where you stopped.", into
///   the agent's own input, as Ruddr's, in its session as it runs, so its
///   model and effort stay. It goes only while the agent's turn has ended
///   and nothing waits: idle, done or in error, no Allow? pending, hc's
///   answers all in, its own queue empty, nothing held for it, no pick or
///   `/compact` going in.
/// - **A lost connection or capacity** is tried again [tries] after each
///   failed try, 1, 2, 5, 10 and 15 minutes, then every 15 minutes, until
///   [giveUpAfter], 6 hours, from the first of the run. Then it waits for
///   you: the chat goes to Needs you with Resume (ChatList.stopNeedingYou).
///   Time the computer slept, or was off, isn't time spent trying (S866;
///   [sleeps]): the 6 hours leave it out, each is tried as it wakes, and the
///   waits between its tries begin again, as the network comes back with it.
///   As it wakes, and as the server starts, none is given up before one try.
/// - **A usage limit** is tried at its reset, [afterReset] past it: the
///   reset the agent named, else the one its subscription's windows read
///   ([rooms]); with none known, at the hold its limit is given, as
///   capacity's last wait is, with no minute past it (S640). That reset is
///   the forecast: the window that ran out read back ends the wait before
///   it, whatever brought it back, an early reset, credits, a change of
///   plan or Reset now (S539, round 6's rule; agents.md, Auto resume), on
///   the one reading that can't be stale: Ruddr's own read of its account
///   after the limit, with room where it runs
///   (SubscriptionRoom.roomAgain), whatever a chat's status line or a
///   session file shows after it. Their share never ends a wait, a new
///   window's included. Its room reading room ends it too (LimitRules'
///   GoesOnHere). Each chat it holds is tried at once then, as your Resume
///   tries it, in the order a start takes them up, the earliest try first,
///   a coordinator before its member, a minute apart ([_windowsBack]); one
///   that meets the limit again waits again. At or past its reset a wait
///   keeps its time, as Claude's answered question goes on by itself
///   then.
/// - **The limit's rules** (S204, S219; subscriptions.md, The switch, at
///   the limit; LimitRules): a usage limit is the limit of the
///   subscription its process was launched on, Main's for an agent that
///   takes none, as Antigravity (S640). Its
///   window is the one its line labels, else as that subscription's
///   readings tell. What ran out is kept with the subscription ([room])
///   before anything moves, and its line recorded; then [decideLimit]
///   says what the chat does, kept on its interruption: it moves to
///   another subscription at once (Interruption.switchingTo), or as that
///   one's five hours reset, or it waits for its own window's reset, or for
///   room (Interruption.waitsFor, waitsOn, goesOnAt). A move's try restarts
///   its process on the one it moves to, its session as it ran, then types
///   [resumeNote], no minute apart, decided again against room as it
///   claims it. Each wait is decided again whenever room changes and at
///   its time: the first room that comes takes every chat that waits.
/// - **The limit's question** (S182, S219; agents.md, Auto resume; asks/p1
///   A): an agent whose limit asks what to do (limitQuestionOf) is answered
///   for you, the moment its screen shows the question, within
///   [questionWithin] of the limit or of hc's word that it's blocked: its
///   option that waits here and goes on at the reset, by that option's own
///   key, once, in a wait and in a move alike. A question that shows with
///   no limit read is that limit: a command of Ruddr's met it, as a
///   `/compact`, which is owed again. In a wait, once its screen moved past
///   the question, the answer is kept on its interruption
///   (Interruption.answeredAt) and its line goes in the agent's run; the
///   agent holds its turn and goes on by itself at the reset, so Ruddr's
///   own try waits [goesOnWithin] past it, and runs only when no turn of
///   the agent's came by then. A screen with no such question stays yours,
///   as before.
/// - **The login:** the first chat it stops opens the server's check, "Log
///   Claude in" or "Log Codex in", in its own chat or, for a member, in
///   its coordinator's; a subscription's own login file's, its own, "Log
///   Grok in on Second" (S319). Every chat a login stopped is tried once a
///   later turn of any agent on that login gets through, its login's file
///   changes ([loginFiles]; the subscription's), where its program reads
///   its login only once it says it works ([loggedIn]), or you answer its
///   check, no sooner than its backoff since its last try; the check
///   settles itself then, and once no chat waits on it. Each login's
///   chats are tried alone: one on Main never for one on Second.
/// - **A model its plan doesn't include** (S506; other-agents.md, How it
///   stops): Ruddr answers none of its agent's choices, credits, a switch
///   of model or a try again, so it has no try of its own: it waits for
///   you at once, its model named (Interruption.model), and is tried as
///   your Resume tries it once you pick another model in its chat
///   (AgentService.picksMade): on a new process, launched on your pick,
///   which leaves its agent's own screen of it behind
///   (AgentService.triesOnNewProcess).
/// - **Spacing:** chats of one cause are tried [apart], a minute, from each
///   other.
/// - **Never:** a chat you paused or archived, or that Pause all holds: its
///   interruption goes, and so does one whose session started fresh or
///   whose agent ended. One whose try was still to come with nothing of it
///   up, as a restart's, waits instead for Resume all, which gives it that
///   try (S696; SPEC §21). A usage limit's wait goes on through a fresh
///   start, the fresh session waiting on it as the one before it did, and
///   is tried at once on it when its window has read room again
///   ([_freshUnderLimit]; S539). A chat relaunching, resuming or starting
///   fresh waits for it.
/// - **Getting through:** a later turn that ends unfailed clears it.
/// - **Its line** (S244; agents.md, Auto resume, In the chat, once): a
///   lost connection's or capacity's run of tries is one record of its
///   chat's (ChatLostConnection), kept as its interruption is kept: its
///   cause, its turn's stop, its tries, the agent's last words, and once
///   it ends, when and why, and for a try that got through, when it went
///   in and which it was. Its line stands for what each try draws, the
///   agent's error and Ruddr's resume ([heldForLostConnection] live), and
///   is told again in place as it changes. Ruddr's own actions end it
///   first, as they're asked (AgentService); a turn's end since its stop
///   ends it next, at that turn's own time, its transcript's, as that turn
///   ended, getting through or your interrupt, whichever reads it first
///   ([_turnEnds]): its tail as the turn ends ([_runHears]), else its
///   transcripts' read, as its interruption closes or a start finds it
///   gone ([_turnEndRead]); a failure ends it at its own time once
///   another cause takes it over ([_failed]), one its transcripts read
///   back heard as its tail tells one ([_tryDue]); its interruption's
///   close ends one with no turn's end read, at the clock's time
///   ([_endOf]). Each end names its run by its id, when its turn stopped,
///   as its cause found it ([_runOf]), never the run that goes on once it
///   comes in the queue.
///
/// [resumeNow] and [resumeAll] are yours, Resume and Resume all now: Resume
/// tries a chat a limit holds at once too, as you may know better; Resume
/// all now leaves those out (S219).
///
/// As the server starts, each chat waits for its own transcripts to be read
/// and for no other's (S984; [_takeUp]): its interruption, what comes for it
/// meanwhile ([_inTurnOf]) and its try ([_tryDue]). The queue that all of them
/// share ([_inTurn]) never waits for a start's reads.
final class AutoResume {
  AutoResume({
    required this.agents,
    required this.list,
    this.decisions,
    this.loginFiles = const {},
    this.loginStatus,
    this.rooms,
    this.restart,
    this.tries = defaultTries,
    this.apart = const Duration(minutes: 1),
    this.giveUpAfter = const Duration(hours: 6),
    this.afterReset = const Duration(minutes: 1),
    this.goesOnWithin = const Duration(minutes: 5),
    this.questionWithin = const Duration(seconds: 10),
    this.screenEvery = const Duration(milliseconds: 500),
    this.loginEvery = const Duration(seconds: 30),
    this.statusEvery = const Duration(days: 1),
    this.aheadOf = const Duration(days: 3),
    this.lossReadWithin = const Duration(seconds: 10),
    this.inOrderWithin = const Duration(seconds: 1),
    Sleeps? sleeps,
    DateTime Function()? now,
    TimerOf? timer,
    void Function(String message)? log,
  }) : sleeps = sleeps ?? Sleeps.here,
       _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _timerAt = sleeps?.timer ?? timer ?? serverTimer,
       _log = log ?? ((_) {});

  final AgentService agents;
  final ChatList list;

  /// Where the login's check opens and settles; none without it.
  final DecisionService? decisions;

  /// Each vendor's login file, whose change says its login may work again:
  /// Claude's `.credentials.json`, Codex's `auth.json`.
  final Map<AgentKind, String> loginFiles;

  /// A vendor's login's status now, where its program reads it with no
  /// model call (ProviderAccounts.loginStatus), as Grok's `whoami` (S318),
  /// Claude's `auth status` (S371), Codex's `login status` and
  /// Antigravity's `usage` (S384): with [file], a subscription's login
  /// file's (S319), with [token] a subscription's token's, as its launches
  /// pass them. Only its word that it works brings a change of its login
  /// file a try and settles the check; one it says still refuses waits for
  /// the file's next change, and one it couldn't read, its
  /// [AccountException], is read again at the next look. Null where it
  /// reads none, as the file's change alone says it before. None without
  /// it.
  ///
  /// Where it reads one (S371; agents.md, Auto resume, the login):
  ///
  /// - **ahead of time,** each login a chat runs on is read at the start,
  ///   then every [statusEvery], a day: one that's out opens its check
  ///   before any agent meets it, and one that runs out within [aheadOf],
  ///   three days, opens "Log Claude in before Jan 5" under Not blocking,
  ///   settled once its date moves on ([_readLogin]);
  /// - **at a login's stop,** its status decides: logged in, the agent
  ///   lost a login that works, so no check opens and its try goes at once;
  ///   out or unread, its check opens and it waits, as before. A stop on
  ///   the process a try brought back opens the check;
  /// - **its try** comes back on a new process, its session as it ran, with
  ///   its model and effort, waiting for no rest of hc's: the process the
  ///   login stopped holds that login as it lost it, and its sign-in can
  ///   hold its terminal blocked (39 minutes, 2026-12-07); a new one reads the
  ///   stored login again ([_relaunchesLogin]).
  final Future<LoginStatus?> Function(
    AgentKind vendor, {
    String? file,
    String? token,
  })?
  loginStatus;

  /// The room of each agent's subscriptions (S204, S319), Main's alone for
  /// one that takes none (S640), where a chat a usage limit stops goes on,
  /// among its own agent's: its [SubscriptionRooms.changes] decide each
  /// limit's wait again, one whose window reads room again going on before
  /// its reset. None without it, every limit tried at its reset.
  final SubscriptionRooms? rooms;

  /// The waits after each failed try of a lost connection or capacity, the
  /// last repeated.
  final List<Duration> tries;

  /// How far apart chats of one cause are tried.
  final Duration apart;

  /// How long a lost connection or capacity is tried before it waits for
  /// you.
  final Duration giveUpAfter;

  /// How long after a usage limit's reset its chats are tried.
  final Duration afterReset;

  /// How long after a usage limit's reset a chat whose limit question
  /// Ruddr answered has to go on by itself before Ruddr's own try (S182).
  final Duration goesOnWithin;

  /// How long after a usage limit stopped a turn Ruddr looks on its
  /// agent's screen for the limit's question, and then for its answer to
  /// take (S182).
  final Duration questionWithin;

  /// How often the agent's screen is read while Ruddr looks.
  final Duration screenEvery;

  /// How often a login file is looked at while a login stops a chat, or
  /// its check waits ahead of time.
  final Duration loginEvery;

  /// How often each login's status is read again after the start's read
  /// (S371): a day (the owner, 2026-12-07: "Once a day is enought to check
  /// login").
  final Duration statusEvery;

  /// How long before a login runs out its check opens under Not blocking
  /// (S371): three days.
  final Duration aheadOf;

  /// How long the read of a lost terminal's transcript has before its
  /// restart goes by what its record last heard (S452; startup.md, The
  /// agents after a restart): one stuck read never holds the others.
  final Duration lossReadWithin;

  /// How long a chat whose transcripts were read, as the server starts, waits
  /// for those of the others still to be taken up, so that reads that end
  /// together go in their order (S984; [_takeUp]): a slower one holds none.
  final Duration inOrderWithin;

  /// The computer's sleeps (S866).
  final Sleeps sleeps;

  /// The server's record of the machine's boots, which tells whether it was
  /// off since an agent stopped (S866); with none, it never was.
  final LateStart? restart;

  final DateTime Function() _now;
  final TimerOf _timer;

  /// Makes the timers of what's due at a time, a try, a give-up and each
  /// day's read of the logins ([serverTimer]); [_timer] those of a wait.
  final TimerOf _timerAt;
  final void Function(String message) _log;

  static const defaultTries = [
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
  ];

  /// Each chat's timer: its next try, or its give-up.
  final _timers = <int, Timer>{};

  /// The chats whose try is due, until their agent is ready for it.
  final _due = <int>{};

  /// The chats a resume is going into now.
  final _typing = <int>{};

  /// The chats whose lost connection or capacity isn't given up before one
  /// more try goes in, however long it was tried (S866): each as the server
  /// starts, and as the computer wakes.
  final _triesFirst = <int>{};

  /// The chats whose limit's question Ruddr looks for, or answers, now.
  final _answering = <int>{};

  /// By chat, the agent whose limit's question Ruddr last pressed its
  /// answer on, and when that limit stopped it: that stop's question takes
  /// no other key, whatever its screen still shows (S653).
  final _answerPressed = <int, ({String agentId, DateTime failedAt})>{};

  /// The chats whose limit an idle `/compact` alone met, or a turn nobody
  /// asked for (S782): its question is told to stop there
  /// ([LimitQuestion.stopOn]), then its interruption goes, with nothing to
  /// resume, by its agent or by Ruddr.
  final _unasked = <int>{};

  /// The answer each chat's process took while its move was only planned,
  /// by its option's words (S219): its line goes in its run once the move
  /// holds as it's claimed, and goes with the process the move ends.
  final _answerInMove = <int, String>{};

  /// The chats your Resume tries now, whatever their limit's rules say.
  final _forced = <int>{};

  /// The chats a usage limit holds that you resumed (S855), until it's met
  /// again, which is said then, or their interruption goes.
  final _resumed = <int>{};

  /// When each chat's tail last told a line that starts a turn (S211), as
  /// it heard it, in its order, before the failure after it (S640): its
  /// record takes that start a beat later, through the chat list, so a
  /// usage limit's evidence reads it here too ([_evidenceOf]), as a Codex
  /// try's prompt and its limit read at once tell it.
  final _begunHeard = <int, DateTime>{};

  /// The tries under way, which [close] waits for.
  final _trying = <Future<void>>{};

  /// The reads under way of the transcripts of the terminals hc lost, by
  /// their chats ([_readLosses]; S452): no restart's try is timed until
  /// they're all in.
  final _lossReads = <int, Future<void>>{};

  /// The chats this start is still to take up ([_takeUp]), each done once it
  /// is, or once this closes.
  final _toTakeUp = <int, Completer<void>>{};

  /// Of [_toTakeUp], those whose own transcripts were read ([_readOwn]), each
  /// with whether nobody asked for the turn it stopped in (S782); and what the
  /// next one's read tells.
  final _ownRead = <int, bool>{};
  var _readIn = Completer<void>();

  /// The chats a usage limit holds that room changed for before what they go
  /// by was read ([_unread]): each is decided once it is ([_roomChanged]).
  final _roomLater = <int>{};

  /// When a resume of each cause last went in: the next of its cause goes
  /// a minute after it, whatever its time said.
  final _sentAt = <InterruptionCause?, DateTime>{};

  /// Each login's file as it was when it last stopped a chat: its change
  /// says the login may work again.
  final _loginSeen = <_Login, DateTime?>{};
  Timer? _loginTimer;

  /// The logins whose check a read of their status opened or found open,
  /// before any chat they stopped holds one (S371): each is read again as
  /// its file changes.
  final _readAhead = <_Login>{};

  /// The login checks each chat's try is still to settle, by its id
  /// ([_loginWorks], [_tried]; S391).
  final _checksAfterTries = <int, Set<int>>{};

  /// The next read of each login's status (S371).
  Timer? _statusTimer;

  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// What changes interruptions, one at a time in the order it came: no
  /// two chats a login stops open two checks.
  var _serial = Future<void>.value();

  Future<T> _inTurn<T>(Future<T> Function() change) {
    final done = _serial.then((_) => change());
    _serial = done.then<void>(
      (_) {},
      onError: (Object error) {
        if (error is! ReadsOver) _log('auto resume: $error');
      },
    );
    return done;
  }

  /// Makes [change], what came for chat [chatId], in its turn ([_inTurn]),
  /// once what that chat goes by is read ([_unread]), whatever the others wait
  /// for: a chat's wait holds no turn.
  Future<T> _inTurnOf<T>(int chatId, Future<T> Function() change) {
    final unread = _unread(chatId);
    if (unread == null) return _inTurn(change);
    final done = unread.then((_) => _inTurn(change));
    _track(done.then<void>((_) {}, onError: (Object _) {}));
    return done;
  }

  /// What is still being read of what chat [chatId] is decided by, done once
  /// it's in; null for nothing: as the server starts, till that chat is taken
  /// up ([_takeUp]; S984), and whenever hc lost its agent, with this server
  /// open too, till its transcript says what it ran on (S987).
  Future<void>? _unread(int chatId) => switch (_toTakeUp[chatId]) {
    final taken? => taken.future,
    null when agents.ranOnUnread(chatId) => agents.ranOnRead(chatId),
    null => null,
  };

  /// Follows the transcripts, the chats and the fleet from now on, then
  /// takes up what was kept: each chat's interruption, its check and its
  /// timer; a try that was going in when the server stopped is tried
  /// again now. All of it once the server's state is whole
  /// ([AgentService.ready], S216): a try due as it starts finds its agent
  /// as hc runs it, and a turn that failed meanwhile is taken after them.
  Future<void> start() async {
    if (_closed) return;
    void follow<T>(Stream<T> events, void Function(T event) onEvent) =>
        _subscriptions.add(agents.followWhole<T>(events, onEvent));
    follow(list.tailEvents, (told) => _onTail(told.chatId, told.event));
    follow(agents.chatChanges, _onChat);
    follow(list.changes, (event) => _readyMaybe(event.row?.chatId));
    follow(agents.watchFleet(), (event) {
      _readyMaybe(event.agent?.chatId);
      if (event.kind == FleetEventKind.snapshot) _readyMaybe(null);
    });
    // Its record decides when it's ready (S168): hc's word and the lanes
    // show in the fleet before the record takes them. A loss its record
    // stored to wait on its transcript's read has that read begin now, as
    // hc tells one at a restart or while it stays up (S452).
    follow(agents.moved, (event) {
      _readLossOf(event.chatId);
      _restartMissed(event.chatId);
      _readyMaybe(event.chatId);
      _relaunched(event);
      _movedBack(event);
    });
    // The terminals one restart of hc lost go on in order once all of
    // theirs are in, whatever each record took to store its loss (S233),
    // and their transcripts read since (S452): the reads begin at once,
    // and no try is timed before they're all in.
    follow(agents.resynced, (_) {
      final reading = _readLosses()..ignore();
      _track(() async {
        await reading;
        await _inTurn(_restartsFirst);
      }());
    });
    follow(
      agents.lanesAnswered,
      (agentId) => _readyMaybe(agents.agents[agentId]?.chatId),
    );
    // A limit's question on a screen hc says is blocked (S219).
    follow(
      agents.limitMenus,
      (chatId) => unawaited(_inTurnOf(chatId, () => _menuShows(chatId))),
    );
    // A model picked (S506): a chat whose model wasn't in its plan goes on,
    // on it.
    follow(
      agents.picksMade,
      (chatId) => unawaited(_inTurnOf(chatId, () => _picked(chatId))),
    );
    // A subscription picked, and a pin or an unpin (S221): each hold is
    // decided again, one picked moving there now.
    follow(agents.subscriptionPicks, (_) => unawaited(_inTurn(_roomChanged)));
    follow(agents.pins, (_) => unawaited(_inTurn(_roomChanged)));
    // Room changed, or an agent's windows read anew (S539): Reset now's
    // read among them, after it resets them (S394).
    if (rooms?.changes case final changes?) {
      follow(changes, (_) => unawaited(_inTurn(_roomChanged)));
    }
    if (decisions?.serverAnswers case final answered?) {
      follow(answered, (answer) => _checkAnswered(answer.id));
    }
    follow(
      sleeps.slept,
      (slept) => unawaited(_inTurn(() => _wokeAfter(slept))),
    );
    // A subscription added, removed or given its plan (S391): one added
    // again under a removed one's name takes up its chats, whose login is
    // read again now; one gone with none in its place lets its chats go,
    // and those a usage limit holds are decided again (S779).
    if (agents.subscriptions?.changes case final changes?) {
      follow(changes, (_) {
        unawaited(_inTurn(agents.leaveGoneSubscriptions));
        _track(_readSubscriptions());
      });
    }
    try {
      await agents.ready;
    } on AgentException catch (error) {
      _log('auto resume: ${error.message}');
      return;
    }
    if (_closed) return;
    // The terminals a restart lost, as at this start, or as hc lost them
    // before the last server stopped, are read first (S452).
    final losses = _readLosses()..ignore();
    for (final chatId in agents.chats.keys) {
      if (_interruptionOf(chatId) != null ||
          _runLeft(chatId) ||
          _lossReads.containsKey(chatId)) {
        _toTakeUp[chatId] = Completer<void>();
      }
    }
    await _inTurn(agents.leaveGoneSubscriptions);
    await _takeUp(losses);
  }

  /// Takes up what each chat kept as a start finds it, its interruption
  /// ([_takesUp]) and its run of tries ([_runsLeft]), once its own transcripts
  /// were read ([_readOwn]), and no other's (S984), however long the start's
  /// reads take. Those whose reads end within [inOrderWithin] of the first of
  /// them go together, the earliest try first, coordinators before members at
  /// one time. The logins are looked at once all are taken up, or
  /// [inOrderWithin] passed.
  Future<void> _takeUp(Future<void> losses) async {
    // In the order they'd go in, which the start's reads keep.
    for (final chatId in {
      for (final (:chat, interruption: _) in _keptOf(_toTakeUp.keys)) chat.id!,
      ..._toTakeUp.keys,
    }) {
      unawaited(_readOwn(chatId, losses));
    }
    var looked = false;
    void looksAtLogins() {
      if (looked || _closed || ReadsOver.stands) return;
      looked = true;
      _watchLogins();
      // Each login's status, ahead of any agent's stop (S371).
      _track(_readLogins());
    }

    final looks = _timer(inOrderWithin, looksAtLogins);
    while (_toTakeUp.isNotEmpty) {
      while (_ownRead.isEmpty && !_closed && !ReadsOver.stands) {
        await _readIn.future;
      }
      await _readTogether();
      // The next start takes up those still to be (S983).
      if (_closed || ReadsOver.stands) break;
      await _inTurn(_takeUpRead);
    }
    looks.cancel();
    looksAtLogins();
  }

  /// Reads what chat [chatId]'s take-up decides by ([_takeUp]), its own
  /// transcripts alone:
  ///
  /// - **The terminal hc lost** ([_readLoss]), whose restart it decides. A
  ///   restart's try waits for [losses], every such read, as they go in order
  ///   (S452).
  /// - **A turn since its stop,** which its row's first read tells its record
  ///   ([ChatList.readOnce]): one that got through while the server was away
  ///   ends its interruption, and its run at that turn's end (S346).
  /// - **What its agent ran on** ([AgentService.ranOnRead]; S987): a model you
  ///   pick, and whether its limit has room, are held against that one, never
  ///   against what its row says until it's read.
  /// - **Whether nobody asked for its turn,** as a server before S782 left
  ///   some. A restart's was told so by what its row read ([_readLosses]).
  ///
  /// One that can't be read goes by what its record last heard; one whose read
  /// the server's stop cut waits for the next start (S983).
  Future<void> _readOwn(int chatId, Future<void> losses) async {
    var unasked = false;
    try {
      if (_lossReads[chatId] case final loss?) {
        await loss;
        await agents.recordHeard(chatId);
      }
      final cause = _interruptionOf(chatId)?.cause;
      final restarts = cause == InterruptionCause.restart;
      if (restarts) await losses;
      final interrupted = cause != null && !restarts;
      if (interrupted || _runLeft(chatId)) {
        await list.readOnce(chatId);
        await agents.recordHeard(chatId);
      }
      if (interrupted) {
        unasked = await list.transcripts.begunByRuddr(chatId);
      }
    } on ReadsOver {
      // The take-up ends with it ([_takeUp]).
      _tellReadIn();
      return;
    } on Object catch (error) {
      _log('auto resume: chat $chatId\'s transcript wasn\'t read: $error');
    }
    await agents.ranOnRead(chatId);
    if (_closed) return;
    _ownRead[chatId] = unasked;
    _tellReadIn();
  }

  void _tellReadIn() {
    final readIn = _readIn;
    _readIn = Completer<void>();
    readIn.complete();
  }

  /// Waits, one chat's read in, for those of every other still to be taken up,
  /// [inOrderWithin] from now at most.
  Future<void> _readTogether() async {
    final over = Completer<void>();
    final timer = _timer(inOrderWithin, () {
      if (!over.isCompleted) over.complete();
    });
    while (!_closed &&
        !ReadsOver.stands &&
        !over.isCompleted &&
        _ownRead.length < _toTakeUp.length) {
      await Future.any([_readIn.future, over.future]);
    }
    timer.cancel();
  }

  /// Takes up, in its turn, the chats whose own transcripts were read by now
  /// ([_takeUp]). One that can't be is logged, and holds none of the others.
  Future<void> _takeUpRead() async {
    final read = {..._ownRead};
    _ownRead.clear();
    for (final chatId in read.keys) {
      _toTakeUp.remove(chatId)?.complete();
    }
    Future<void> each(int chatId, Future<void> Function() takeUp) async {
      try {
        await takeUp();
      } on ReadsOver {
        // The next start takes it up (S983).
      } on Object catch (error) {
        _log('auto resume: could not take up chat $chatId: $error');
      }
    }

    final now = _now().toUtc();
    final kept = _keptOf(read.keys);
    for (final chatId in read.keys) {
      await each(chatId, () => _runsLeft(chatId));
    }
    for (final (:chat, :interruption) in kept) {
      await each(
        chat.id!,
        () => read[chat.id]!
            ? _dropUnasked(chat.id!)
            : _takesUp(chat, interruption, now),
      );
    }
  }

  /// Those of [chatIds] with an interruption, in the order a start takes them
  /// up.
  List<_Interrupted> _keptOf(Iterable<int> chatIds) => [
    for (final chatId in chatIds)
      if ((agents.chat(chatId), _interruptionOf(chatId)) case (
        final chat?,
        final interruption?,
      ))
        (chat: chat, interruption: interruption),
  ]..sort(_inTakeUpOrder);

  /// Chat [chatId]'s run whose interruption went while the server was away, or
  /// as it started, as hc said its agent rests, ended then: at the turn's end
  /// its transcripts read since its stop, as that turn ended (S346), else why
  /// unknown.
  Future<void> _runsLeft(int chatId) async {
    if (agents.chat(chatId) == null || !_runLeft(chatId)) return;
    if (_turnEndRead(chatId) case (:final at, :final why)?) {
      return _turnEnds(chatId, why, at: at);
    }
    await _keepRun(
      chatId,
      null,
      run: agents.lostConnectionOf(chatId)!.since,
      endsFor: LostConnectionEnd.unknown,
    );
  }

  /// Takes up [chat]'s [interruption] at [now], as a start finds it kept: one
  /// that was going in when the server stopped, or that the restart's pause
  /// opened (S233), is tried now, and one whose time passed meanwhile comes
  /// now too, those of one cause a minute apart as each goes in ([_goesIn]).
  Future<void> _takesUp(
    Chat chat,
    Interruption interruption,
    DateTime now,
  ) async {
    final chatId = chat.id!;
    if (_dropsIt(chat)) {
      return _clear(chatId, why: _endOf(chat), run: _runOf(chatId));
    }
    // One kept from before runs were has one from its stop (S244); one whose
    // run ended, as an action of Ruddr's ended it, has none to start.
    await _keepRun(
      chatId,
      interruption,
      run: _runOf(chatId),
      opens: agents.latestLostConnectionOf(chatId)?.since != interruption.since,
    );
    final going =
        interruption.nextTryAt == null &&
        interruption.waitsForYouSince == null &&
        interruption.cause != InterruptionCause.login;
    if (_countsHours(interruption)) _triesFirst.add(chatId);
    // One whose try came while the server was away, or whose computer was
    // off since it last failed, is tried now, as after a sleep (S866).
    // Nobody knows when in the time since its last failure that was, so
    // none of it counts: its 6 hours have left what they had left then.
    // What a sleep since that failure left out already is left out once:
    // no more than all the time since its stop.
    final last = interruption.lastAt ?? interruption.since ?? now;
    final counted =
        now.difference(interruption.since ?? last) -
        Duration(milliseconds: interruption.asleepMs ?? 0);
    final away = now.difference(last);
    final due = interruption.nextTryAt;
    final wasAway =
        (due != null && !due.isAfter(now)) ||
        (restart?.bootedAt?.isAfter(last) ?? false);
    if (_countsHours(interruption) && wasAway) {
      await _keep(
        chatId,
        _awake(
          interruption,
          away < counted ? away : counted,
          tryAt: _slot(interruption.cause, chatId, now),
        ),
      );
    } else if (going) {
      await _keep(
        chatId,
        interruption.copyWith(
          nextTryAt: _slot(interruption.cause, chatId, now),
        ),
      );
    } else if (interruption.resumesAt == null &&
        resumesAtOf(interruption) != null) {
      // One kept before S855 says when from here.
      await _keep(chatId, interruption);
    } else {
      _arm(chatId);
    }
  }

  /// The computer slept, and woke (S866): each chat's lost connection or
  /// capacity that isn't given up leaves that out of its 6 hours, and one
  /// with a try to come is tried now, before it's given up, those of one
  /// cause a minute apart, in the order a start takes them up.
  Future<void> _wokeAfter(Slept slept) async {
    if (_closed) return;
    final now = _now().toUtc();
    final counting = [
      for (final chat in agents.chats.values)
        if (_interruptionOf(chat.id) case final interruption?
            when _countsHours(interruption))
          (chat: chat, interruption: interruption),
    ]..sort(_inTakeUpOrder);
    final moving = {for (final (:chat, interruption: _) in counting) chat.id!};
    for (final (:chat, :interruption) in counting) {
      final chatId = chat.id!;
      moving.remove(chatId);
      // One that stopped as it fell asleep, or since it woke, slept through
      // no more than it was stopped for.
      final since = (interruption.since ?? now).toUtc();
      final stopped = slept.to.toUtc().difference(since);
      final asleep = stopped < slept.asleep ? stopped : slept.asleep;
      if (asleep <= Duration.zero) continue;
      if (interruption.nextTryAt != null) _triesFirst.add(chatId);
      await _keep(
        chatId,
        _awake(
          interruption,
          asleep,
          tryAt: interruption.nextTryAt == null
              ? null
              : _slot(interruption.cause, chatId, now, moving: moving),
        ),
      );
    }
  }

  /// Whether [interruption]'s 6 hours count: a lost connection's or
  /// capacity's that hasn't given up.
  static bool _countsHours(Interruption interruption) =>
      triedCauses.contains(interruption.cause) &&
      interruption.waitsForYouSince == null;

  /// [interruption] with [asleep] left out of its 6 hours, tried next at
  /// [tryAt], its waits between tries beginning again (S866): after that try,
  /// the first of them, as after its stop; with none to come, after the one
  /// under way.
  static Interruption _awake(
    Interruption interruption,
    Duration asleep, {
    required DateTime? tryAt,
  }) => interruption.copyWith(
    asleepMs: (interruption.asleepMs ?? 0) + asleep.inMilliseconds,
    triedBeforeSleep: (interruption.attempt ?? 0) + (tryAt == null ? 0 : 1),
    nextTryAt: tryAt,
  );

  /// [a] before [b] as a start takes them up ([_takeUp]), and as a usage
  /// limit's window back sends its chats on ([_windowsBack]; S539): the
  /// earliest next try first, else a coordinator before its member.
  static int _inTakeUpOrder(_Interrupted a, _Interrupted b) {
    final at = _tryOf(a.interruption).compareTo(_tryOf(b.interruption));
    return at != 0 ? at : _coordinatorsFirst(a.chat, b.chat);
  }

  /// [interruption]'s next try as a start orders them; one with none
  /// last.
  static DateTime _tryOf(Interruption interruption) =>
      interruption.nextTryAt ?? DateTime.utc(9999);

  /// [a] before [b] when it's a coordinator and [b] a member (startup/p2
  /// A), else the older chat first.
  static int _coordinatorsFirst(Chat a, Chat b) {
    final members = (a.coordinatorChatId == null ? 0 : 1).compareTo(
      b.coordinatorChatId == null ? 0 : 1,
    );
    return members != 0 ? members : a.id!.compareTo(b.id!);
  }

  /// Whether chat [chatId]'s agent is paused with its interruption kept: a
  /// restart's pause keeps what was under way (S233; startup/p2 A), and its
  /// try resumes it from there.
  bool _fromPause(int? chatId) =>
      chatId != null &&
      agents.recordOf(chatId)?.stand is m.Paused &&
      keptThroughPause(agents, chatId);

  /// Chat [chatId]'s interruption, as its record has it (S170).
  Interruption? _interruptionOf(int? chatId) =>
      chatId == null ? null : agents.recordOf(chatId)?.interruption;

  /// Chat [chatId]'s state, as its record's projection gives it (S170).
  m.AgentColumns _stateOf(int chatId) =>
      agents.rowOf(chatId) ?? const m.AgentColumns();

  /// Stops following the chats and their times; waits for the tries under
  /// way and what they change.
  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _loginTimer?.cancel();
    _statusTimer?.cancel();
    // Nothing more is taken up: what came for a chat meanwhile goes in now.
    for (final taken in _toTakeUp.values) {
      taken.complete();
    }
    _toTakeUp.clear();
    _tellReadIn();
    await Future.wait([..._trying]);
    await _serial;
  }

  /// Keeps [trying] among the tries under way until it's done.
  void _track(Future<void> trying) {
    _trying.add(trying);
    untilReadsOver(trying.whenComplete(() => _trying.remove(trying)));
  }

  /// Resume (agents.md, Auto resume): tries chat [chatId]'s agent now, a
  /// minute after another of its cause, past its 6 hours too, which then
  /// count again from now.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `invalid` for one with no interruption.
  Future<void> resumeNow(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final interruption = _interruptionOf(chatId);
    if (interruption == null) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $chatId has no interruption to resume',
        says: 'It isn\'t waiting to resume any more.',
      );
    }
    if (interruption.cause == InterruptionCause.usageLimit) {
      _resumed.add(chatId);
    }
    await _inTurn(() => _tryNow(chatId, interruption));
  }

  /// You picked a model for chat [chatId] (S506): one that waits for you
  /// on a model its plan doesn't include is tried now, as your Resume
  /// tries it ([resumeNow]), its new process launched on your pick, once
  /// the pick names another model than the one it ran on, its session's,
  /// else the one its plan refused (A348). An effort alone leaves it on the
  /// model its plan doesn't include, and it waits on.
  Future<void> _picked(int chatId) async {
    if (_interruptionOf(chatId) case final interruption?
        when interruption.cause == InterruptionCause.notInPlan) {
      final pick = agents.pickWaiting(chatId);
      if (pick == null ||
          agents.ranOnModel(
            chatId,
            pick.model,
            stoppedOn: interruption.model,
          )) {
        return;
      }
      await _tryNow(chatId, interruption);
    }
  }

  /// Resume all now (agents.md, One place for all of them): tries every
  /// interrupted chat now, those of one cause a minute apart, those past
  /// their 6 hours too, but those [_heldFromAll] holds. Returns their ids,
  /// in the order they're tried.
  Future<List<int>> resumeAll() async {
    if (!agents.isLoaded) await agents.loaded;
    final interrupted = [
      for (final chat in agents.chats.values)
        if (_interruptionOf(chat.id) case final interruption?
            when !_heldFromAll.contains(interruption.cause))
          chat,
    ]..sort((a, b) => a.id!.compareTo(b.id!));
    await _inTurn(() async {
      for (final chat in interrupted) {
        if (_interruptionOf(chat.id) case final interruption?) {
          await _tryNow(chat.id!, interruption);
        }
      }
    });
    return [for (final chat in interrupted) chat.id!];
  }

  /// The causes whose chats Resume all now leaves waiting: a limit holds
  /// its chats, each going on at its reset, or as it moves (S219; the
  /// limits page's `#wait`, rule 4); and a model its plan doesn't include
  /// holds its chat until you pick another (S506, A348), as a try on it
  /// stops again at once.
  static const _heldFromAll = {
    InterruptionCause.usageLimit,
    InterruptionCause.notInPlan,
  };

  /// Whether a usage limit holds one of [vendor]'s chats (S539): the
  /// machine reads [vendor]'s account on its timer while one does
  /// (MachineService.holdsLimit), the chat's process gone or not, so its
  /// window read back with room ends the wait ([_roomChanged]).
  bool holdsLimit(AgentKind vendor) => agents.chats.values.any(
    (chat) =>
        chat.agentKind == vendor &&
        _interruptionOf(chat.id)?.cause == InterruptionCause.usageLimit,
  );

  /// The windows that held [back]'s chats read room again before their
  /// resets (S539; agents.md, Auto resume: a usage limit is tried again
  /// at its window's reset, whatever brought it back, Reset now's among
  /// them, S394): each is tried now, as your Resume tries it
  /// ([resumeNow]), in the order a start takes them up ([_inTakeUpOrder]),
  /// those of one cause a minute apart; one that meets the limit again
  /// waits again.
  Future<void> _windowsBack(List<_Interrupted> back) async {
    final inOrder = [...back]..sort(_inTakeUpOrder);
    // Each is tried a minute after the one before it, never after a try
    // of one still to go, which moves too.
    final toGo = {for (final (:chat, interruption: _) in inOrder) chat.id!};
    for (final (:chat, interruption: _) in inOrder) {
      final chatId = chat.id!;
      toGo.remove(chatId);
      if (_interruptionOf(chatId) case final interruption?
          when interruption.cause == InterruptionCause.usageLimit) {
        await _tryNow(chatId, interruption, moving: toGo);
      }
    }
  }

  /// Tries chat [chatId] now ([interruption] its), a minute after another
  /// of its cause's tries ([_slot]), the tries of [moving], which move
  /// next, left out.
  Future<void> _tryNow(
    int chatId,
    Interruption interruption, {
    Set<int> moving = const {},
  }) async {
    final now = _now().toUtc();
    if (interruption.cause == InterruptionCause.usageLimit) {
      _forced.add(chatId);
    }
    final waited = interruption.waitsForYouSince != null;
    await _keep(
      chatId,
      interruption.copyWith(
        since: waited ? now : interruption.since,
        attempt: waited ? 0 : interruption.attempt,
        asleepMs: waited ? null : interruption.asleepMs,
        triedBeforeSleep: waited ? null : interruption.triedBeforeSleep,
        waitsForYouSince: null,
        nextTryAt: _slot(interruption.cause, chatId, now, moving: moving),
      ),
      // Your resume lifts its wait for you, on its record (S168).
      lifts: waited,
    );
  }

  void _onTail(int chatId, TailEvent event) {
    if (_closed) return;
    // A stop from before its agent's process launched is an earlier one's
    // (S701), and so is a turn's end: neither moves what waits for this one.
    if (list.ofEarlierRun(chatId, event)) return;
    _runHears(chatId, event);
    if (event case TailTurnBegan(
      :final at,
    ) when !(_begunHeard[chatId]?.isAfter(at) ?? false)) {
      _begunHeard[chatId] = at.toUtc();
    }
    switch (event) {
      case TailTurnFailed(:final failure, unasked: true):
        _endsUnasked(chatId, failure);
      case TailTurnFailed(:final failure, :final yours):
        _unasked.remove(chatId);
        // The run its turn was in, or the one its failure started, as it's
        // read: what the queue keeps of it later keeps that run alone.
        final run = agents.lostConnectionOf(chatId)?.since;
        // A login's stop reads its status from now (S371), its turn waiting
        // in order for it.
        final status = failure.cause == InterruptionCause.login
            ? _statusAt(chatId)
            : null;
        unawaited(
          _inTurnOf(
            chatId,
            () async => _failed(
              chatId,
              failure,
              run: run,
              status: await status,
              yours: yours,
            ),
          ),
        );
      case TailTurnFinished(failed: false, :final at, :final earlier):
        unawaited(
          _inTurnOf(
            chatId,
            () => _through(chatId, endedAt: earlier ? at : null),
          ),
        );
      default:
    }
  }

  /// What chat [chatId]'s transcript tells its run of tries, at once, in
  /// its order (S244; rule 2), each turn acting on the run it began in:
  ///
  /// - **A failure** of a lost connection or capacity ends its turn, and
  ///   its run goes on, the next try counting ([_runFails]).
  /// - **A turn begun while a run goes on** is that run's: Ruddr's try once
  ///   its resume is read in it, with what Claude takes into it from its
  ///   queue; else yours, which counts no try.
  /// - **A turn's end ends its run,** at its own time ([_turnEnds]):
  ///   getting through, back, on that try for a try's; your interrupt, as
  ///   Escape in its terminal, interrupted. One whose begin the tail never
  ///   told, as a tail that opened on it late, ends it all the same,
  ///   naming no try; so does a try's turn begun before the server's
  ///   restart, heard begin as the tail starts, Ruddr's resume in it read
  ///   before then (rule 4).
  /// - **A turn begun once its run ended** never touches it (rule 3).
  void _runHears(int chatId, TailEvent event) {
    switch (event) {
      case TailTurnBegan():
        agents.turnBeganInRun(chatId);
      case TailItems(:final items):
        for (final item in items) {
          if (item.ruddrResume == true) {
            agents.turnInRunIsTry(chatId);
          } else if (isInterrupt(item)) {
            unawaited(
              _turnEnds(chatId, LostConnectionEnd.interrupted, at: item.at),
            );
          }
        }
      case TailTurnInterrupted(:final at):
        unawaited(_turnEnds(chatId, LostConnectionEnd.interrupted, at: at));
      case TailTurnFinished(failed: false, :final at):
        unawaited(_turnEnds(chatId, LostConnectionEnd.back, at: at));
      case TailTurnFailed(:final failure, :final unasked):
        agents.turnEndedInRun(chatId);
        if (!unasked) _runFails(chatId, failure);
      default:
    }
  }

  /// Chat [chatId]'s turn ended at [at], its transcript's own time, for
  /// [why] (S244, S346): the run of tries that goes on ends so, by its id,
  /// whichever path read that end first, its tail ([_runHears]) or its
  /// transcripts' read as its interruption closes or a start finds it
  /// gone ([_turnEndRead]); those after find it ended. Getting through names
  /// its try when its tail heard that turn begin as Ruddr's
  /// ([AgentService.turnInRunOf]), else none. An end at or before the
  /// run's stop is an earlier turn's, and ends nothing.
  Future<void> _turnEnds(
    int chatId,
    LostConnectionEnd why, {
    required DateTime at,
  }) {
    final run = agents.lostConnectionOf(chatId);
    if (run == null || !at.isAfter(run.since)) return Future<void>.value();
    return agents.endLostConnection(
      chatId,
      why,
      run: run.since,
      at: at,
      onTry: agents.turnInRunOf(chatId)?.isTry ?? false,
    );
  }

  /// How chat [chatId]'s turn ended since its latest stop, and when, as
  /// its transcripts told it, live or read back (S346;
  /// [ChatList.lastTurnEndingOf]): once its newest ending is after the
  /// stop of its record's latest interruption, still open or just closed,
  /// getting through ends its run back, your interrupt interrupted. A
  /// failure's ends none here: its run goes on, or another cause takes it
  /// over, as its failure decides ([_failed]). Null for none, as while it
  /// waits for its try.
  ({DateTime at, LostConnectionEnd why})? _turnEndRead(int chatId) {
    final ending = list.lastTurnEndingOf(chatId);
    final stop = agents
        .recordOf(chatId)
        ?.interruptions
        .lastOrNull
        ?.interruption
        .lastAt;
    if (ending == null || stop == null || !ending.at.isAfter(stop)) {
      return null;
    }
    return switch (ending.kind) {
      TurnEndKind.through => (at: ending.at, why: LostConnectionEnd.back),
      TurnEndKind.interrupted => (
        at: ending.at,
        why: LostConnectionEnd.interrupted,
      ),
      TurnEndKind.failed => null,
    };
  }

  /// Whether chat [chatId]'s run of tries goes on with its interruption
  /// gone, or another cause's in its place, as a start finds it (S244).
  bool _runLeft(int chatId) {
    final interruption = _interruptionOf(chatId);
    return agents.lostConnectionOf(chatId) != null &&
        (interruption == null || !triedCauses.contains(interruption.cause));
  }

  /// Chat [chatId]'s turn ended short as [failure] tells, as it's read
  /// (S244): of a lost connection or capacity, its run of tries goes on,
  /// its cause and its words, the agent's last, the failure's. With none
  /// going on, one starts at it, its tries counted on from its
  /// interruption's while their cause goes on, as [_failed] counts them;
  /// none for a chat that drops its interruption or waits for you past
  /// its 6 hours, which [_failed] tries no more; none counted on across a
  /// run that ended ([_goingOn]).
  /// Another cause's failure ends the run as [_failed] keeps it
  /// ([_keepRun]).
  void _runFails(int chatId, TurnFailure failure) {
    final cause = failure.cause;
    if (cause == null || !triedCauses.contains(cause)) return;
    final at = failure.at.toUtc();
    final words = failure.words;
    if (agents.lostConnectionOf(chatId) case final run?) {
      unawaited(
        agents.keepLostConnection(
          run.copyWith(
            cause: cause,
            words: words ?? run.words,
            wordsAt: words == null ? run.wordsAt : at,
          ),
        ),
      );
      return;
    }
    final chat = agents.chat(chatId);
    final before = _goingOn(chatId);
    if (chat == null || _dropsIt(chat) || before?.waitsForYouSince != null) {
      return;
    }
    final goesOn = before != null && triedCauses.contains(before.cause);
    unawaited(
      agents.keepLostConnection(
        ChatLostConnection(
          chatId: chatId,
          cause: cause,
          since: failure.since?.toUtc() ?? at,
          tries: goesOn ? before.attempt ?? 0 : 0,
          words: words,
          wordsAt: words == null ? null : at,
        ),
      ),
    );
  }

  /// Chat [chatId]'s interruption, of a turn nobody asked for, goes, with
  /// nothing to resume (S782).
  Future<void> _dropUnasked(int chatId) async {
    final run = _runOf(chatId);
    await agents.dropUnasked(chatId);
    await _clear(chatId, why: LostConnectionEnd.unknown, run: run);
  }

  /// Whether [record]'s agent only compacts, as its idle hour asked and
  /// nothing else did (compaction.md), its `/compact` typed and no turn asked
  /// of it since.
  static bool _compactsAlone(m.AgentRecord record) =>
      (record.typedCompaction?.asks.every(
            (ask) => ask.cause == m.CompactionFor.idle,
          ) ??
          false) &&
      !record.liveAsks.any((it) => it.isTurn) &&
      !record.liveTurns.any((it) => it.open);

  /// Chat [chatId]'s turn that nobody asked for ended short, as [failure]
  /// tells (S782; [TailTurnFailed.unasked]): it ended, its agent rests, and
  /// nothing of it is resumed.
  void _endsUnasked(int chatId, TurnFailure failure) {
    _log('chat $chatId\'s turn ended short, with nothing asked in it');
    agents.tellTurn(
      chatId,
      (terminal) => m.TurnEnded(terminal, at: failure.at.toUtc()),
    );
  }

  /// Chat [chatId]'s turn ended short as [failure] tells, its run of tries
  /// the one that stopped at [run] (S244): the run its turn was in, or the
  /// one its failure started, as it was read. With [yours], a message of
  /// yours went into that turn (S855).
  Future<void> _failed(
    int chatId,
    TurnFailure failure, {
    required DateTime? run,
    LoginStatus? status,
    bool yours = false,
  }) async {
    final chat = agents.chat(chatId);
    if (chat == null) return;
    // One whose run ended, by an action of Ruddr's, your interrupt or a
    // turn that got through, though its record may hold it still: this
    // failure starts its own, its tries and its backoff from none.
    final before = _goingOn(chatId);
    final cause = failure.cause;
    final at = failure.at.toUtc();
    // Its turn's first failure, its agent's own tries before it (S359).
    final first = failure.since?.toUtc() ?? at;
    // A failure Ruddr doesn't resume waits for you, as before: its turn
    // ended, as its record hears, dated by its line, which proves the
    // turn of each ask taken before it over (S207).
    if (cause == null) {
      agents.tellTurn(chatId, (terminal) => m.TurnEnded(terminal, at: at));
      if (_interruptionOf(chatId) != null) {
        await _clear(chatId, why: LostConnectionEnd.failed, run: run, at: at);
      }
      return;
    }
    // Its record hears each failure, a chat that drops it too: its pause
    // takes the interruption of a turn that failed under it.
    if (_dropsIt(chat)) {
      await agents.turnFailed(
        chatId,
        Interruption(cause: cause, since: first, lastAt: at, attempt: 0),
      );
      return;
    }
    if (before?.waitsForYouSince != null) {
      // It waits for you on; a usage limit it meets meanwhile is said all the
      // same, as no error of one is drawn by itself (S855; [heldFromLive]).
      if (cause == InterruptionCause.usageLimit) {
        await _limitMet(chat, failure, since: before!.since, yours: yours);
      }
      await agents.turnFailed(chatId, before!.copyWith(lastAt: at));
      _arm(chatId);
      return;
    }
    // One run goes on while its cause does, a lost connection and capacity
    // being one (S244): a failure of another cause starts its own, its 6
    // hours and its tries from it, as a lost connection after a usage
    // limit's reset.
    final goesOn =
        before != null &&
        (before.cause == cause ||
            (triedCauses.contains(before.cause) &&
                triedCauses.contains(cause)));
    if (!goesOn) _triesFirst.remove(chatId);
    var next = Interruption(
      cause: cause,
      since: goesOn ? before.since ?? first : first,
      lastAt: at,
      attempt: goesOn ? before.attempt ?? 0 : 0,
      // Its agent may have tried it itself over a sleep, before it told.
      asleepMs: goesOn
          ? before.asleepMs
          : switch (sleeps.asleepBetween(first, at)) {
              Duration.zero => null,
              final asleep => asleep.inMilliseconds,
            },
      triedBeforeSleep: goesOn ? before.triedBeforeSleep : null,
      checkId: cause == InterruptionCause.login ? before?.checkId : null,
    );
    switch (cause) {
      case InterruptionCause.login:
        final login = _loginOf(chat);
        _loginSeen[login] = _loginFileAt(login);
        // Its login's [status], read as it stopped (S371), decides: logged
        // in, its agent lost a login that works, and its try goes at once,
        // on a new process ([_relaunchesLogin]), with no check; out or
        // unread, its check opens and it waits. One that stops again on the
        // process a try brought back waits for you with its check.
        final tried = (next.attempt ?? 0) > 0;
        next = !tried && status?.loggedIn == true
            ? next.copyWith(checkId: null, nextTryAt: _slot(cause, chatId, at))
            : next.copyWith(checkId: await _checkFor(chat, before));
      case InterruptionCause.usageLimit:
        final room = _roomOf(chat);
        final held = before?.cause == InterruptionCause.usageLimit
            ? before
            : null;
        if (room == null) {
          final (window: _, :reset, report: _) = await _limitMet(
            chat,
            failure,
            since: held?.since,
            yours: yours,
          );
          final ahead = reset != null && reset.isAfter(at) ? reset : null;
          // The same failure told again keeps the answer its question took
          // (S182).
          final answered = held?.lastAt == at ? held?.answeredAt : null;
          next = next.copyWith(
            resetsAt: reset,
            answeredAt: answered,
            nextTryAt: _slot(
              cause,
              chatId,
              _limitTry(ahead, at, answered: answered != null),
            ),
          );
        } else {
          next = switch (held == null || held.lastAt == null
              ? _Evidence.newer
              : _evidenceOf(chatId, held, failure)) {
            // The limit it holds already, told again or by its line after
            // its question showed (S219): it corrects that limit, its
            // line, its report and its rules, and adds none.
            _Evidence.held => await _corrected(
              chat,
              held!,
              failure,
              room: room,
            ),
            // An earlier limit's, read again, as a resumed session's
            // transcript holds it (L239; team/p21 A): it never reaches the
            // limit held now.
            _Evidence.earlier => _earlier(chatId, held!),
            _Evidence.newer => await _limitOf(
              chat,
              next,
              failure,
              room: room,
              yours: yours,
              held: held,
            ),
          };
        }
      // None of its agent's choices is Ruddr's: it waits for your pick
      // of another model (S506).
      case InterruptionCause.notInPlan:
        next = next.copyWith(model: failure.model, waitsForYouSince: at);
      default:
        next = next.copyWith(
          nextTryAt: _slot(cause, chatId, at.add(_waitOf(next))),
        );
    }
    next = _asSaid(chatId, next);
    // Its wait's line first, so its row's wait reads it as it changes; its
    // run counts its tries on, or ends as another cause takes over (S244).
    await _waitLine(chatId, next);
    await _keepRun(chatId, next, run: run);
    await agents.turnFailed(chatId, next);
    _arm(chatId);
    // Its question is answered for you, in a wait and in a move alike
    // (S182, S219).
    if (cause == InterruptionCause.usageLimit &&
        next.answeredAt == null &&
        next.lastAt != before?.lastAt) {
      _answerQuestion(chat, next.lastAt!);
    }
    // Stopped on another cause now: its login's check goes to a chat that
    // still waits on it.
    if (before?.checkId case final checkId? when next.checkId == null) {
      await _handOn(_loginOf(chat), checkId);
    }
    _watchLogins();
  }

  /// The room of [chat]'s agent's subscriptions (S204, S319), Main's alone
  /// for an agent that takes none, as Antigravity (S640); null without
  /// [rooms], and for an agent whose windows the machine reads none of.
  SubscriptionRoom? _roomOf(Chat chat) => rooms?.of(chat.agentKind);

  /// [chat]'s new usage limit, which [failure] tells, held as [next] says
  /// (S204, S219; subscriptions.md, The switch, at the limit): kept with its
  /// line ([_limitMet]), then what the rules decide ([_decided]). It may be
  /// the one that holds the chat already, [held], refusing it again.
  Future<Interruption> _limitOf(
    Chat chat,
    Interruption next,
    TurnFailure failure, {
    required SubscriptionRoom room,
    required bool yours,
    required Interruption? held,
  }) async {
    final (:window, :reset, :report) = await _limitMet(
      chat,
      failure,
      since: held?.since,
      yours: yours,
    );
    return _decided(
      chat.id!,
      next.copyWith(resetsAt: reset, window: window, limitReport: report),
      room: room,
    );
  }

  /// [chat]'s turn met a usage limit, as [failure] tells: the limit of the
  /// subscription its process was launched on, its window as its line labels
  /// it, else as that one's windows read, its model's own week among them
  /// (S500); its reset as its line says it, else as the window it labels
  /// reads it, else as that one's windows all used read it; what ran out kept
  /// with the subscription before anything moves, held until its reset, else
  /// as long as a capacity's last wait ([_heldUntil]); and its line recorded,
  /// which stands for its agent's own error of it, whatever comes of the chat
  /// then ([heldFromLive]). For an agent whose windows the machine reads none
  /// of, both as its failure says, on its account as Providers names it
  /// (S380). The same failure told again changes nothing.
  ///
  /// It may be one met since [since], when what holds the chat began, again
  /// (S855; AgentService.limitAgain), whose line stands for it then: it knows
  /// what that one named where neither it nor its windows name it, its reset
  /// only until its window reads back ([SubscriptionRoom.roomAgain]), as Reset
  /// now has it. Never where it refused what you asked, a message of [yours]
  /// or your Resume, which is said.
  Future<({UsageWindowKind? window, DateTime? reset, LimitReport? report})>
  _limitMet(
    Chat chat,
    TurnFailure failure, {
    required DateTime? since,
    required bool yours,
  }) async {
    final chatId = chat.id!;
    final at = failure.at.toUtc();
    final room = _roomOf(chat);
    final on = agents.subscriptionRunning(chatId);
    final model = room == null ? null : agents.ownWeekOf(chatId);
    final labelled = failure.window;
    final read =
        failure.resetsAt ??
        (labelled == null
            ? room?.resetOf(on, model: model)
            : room?.windowResetOf(on, labelled));
    final met = room == null
        ? labelled
        : limitWindow(
            labelled: labelled,
            room: room,
            on: on,
            reset: read,
            at: at,
            model: model,
          );
    final subscription = room?.nameOf(on) ?? Subscriptions.main;
    final asked = yours || _resumed.contains(chatId);
    final again = since == null || asked
        ? null
        : agents.limitAgain(
            chatId,
            at: at,
            since: since,
            subscription: subscription,
            window: met,
            model: model,
          );
    final window = met ?? again?.window;
    final readBack =
        again != null &&
        (room?.roomAgain(
              on,
              window: again.window,
              since: again.at,
              model: model,
            ) ??
            false);
    final reset = read ?? (readBack ? null : again?.resetsAt);
    final report = await room?.ranOut(
      on,
      window,
      _heldUntil(reset, at),
      chatId: chatId,
      at: at,
      model: model,
    );
    if (!agents.keepsLimit(chatId, at: at, line: failure.line)) {
      await agents.limitReached(
        chatId,
        at: at,
        subscription: subscription,
        line: failure.line,
        window: window,
        resetsAt: reset,
        model: model,
        again: again,
        answersYou: asked,
      );
      _resumed.remove(chatId);
    }
    return (window: window, reset: reset, report: report);
  }

  /// Which limit [failure], read while chat [chatId]'s usage limit [held]
  /// holds it, is evidence of (S219, L239; team/p21 A): evidence finds its
  /// limit by the limit's own time and line. Its own time or its own line
  /// read again is the held limit's; so is, while only its question told
  /// it, a line dated no later than it, or one read before any turn began
  /// since on its process, whatever its time, once no earlier limit of the
  /// chat has that time or line. Another earlier one is an earlier
  /// limit's; any other a later turn's or command's limit, a report of its
  /// own.
  _Evidence _evidenceOf(int chatId, Interruption held, TurnFailure failure) {
    final heldAt = held.lastAt!;
    final at = failure.at.toUtc();
    final line = agents.limitLineOf(chatId);
    if (at.isAtSameMomentAs(heldAt) || (line != null && failure.line == line)) {
      return _Evidence.held;
    }
    if (agents.isEarlierLimit(chatId, at: at, line: failure.line)) {
      return _Evidence.earlier;
    }
    if (!at.isAfter(heldAt)) {
      return line == null ? _Evidence.held : _Evidence.earlier;
    }
    if (line != null) return _Evidence.newer;
    final begun = [
      agents.recordOf(chatId)?.liveTerminal?.begunAt,
      _begunHeard[chatId],
    ].nonNulls.where((at) => at.isAfter(heldAt));
    return begun.isEmpty ? _Evidence.held : _Evidence.newer;
  }

  /// [held], chat [chatId]'s usage limit, as it stands when an earlier
  /// limit's evidence is read again: unchanged.
  Interruption _earlier(int chatId, Interruption held) {
    _log('chat $chatId reads an earlier usage limit again: it holds its own');
    return held;
  }

  /// The limit [held] holds, told again by [failure], dated by then (S219;
  /// server-reviewer's point 1): its line says what it knows of it, which
  /// window and when it resets, the line's own words its place, and its
  /// rules decide again with it; no second limit, no second line. A window
  /// neither its line nor the hold names, as its question's left it, is
  /// named once a reset is known, by the rule a new limit's is
  /// ([limitWindow]), its chat's model's own week among them (S500's
  /// round 1): a question first, then a line with a reset, moves it as the
  /// line alone would.
  Future<Interruption> _corrected(
    Chat chat,
    Interruption held,
    TurnFailure failure, {
    required SubscriptionRoom room,
  }) async {
    final chatId = chat.id!;
    final on = agents.subscriptionRunning(chatId);
    final at = held.lastAt!;
    final named = failure.window ?? held.window;
    // A window it names anew resets as that window reads, unless its line
    // says when.
    final reset =
        failure.resetsAt ??
        (named != null && named != held.window
            ? room.windowResetOf(on, named)
            : null) ??
        held.resetsAt;
    final window =
        named ??
        limitWindow(
          labelled: null,
          room: room,
          on: on,
          reset: reset,
          at: at,
          model: agents.ownWeekOf(chatId),
        );
    if (window == held.window &&
        reset == held.resetsAt &&
        failure.line == null) {
      return held;
    }
    var report = held.limitReport;
    if (window != held.window || reset != held.resetsAt) {
      // Its own report, as its first evidence wrote it, rewritten alone.
      report = await room.ranOut(
        on,
        window,
        _heldUntil(reset, at),
        chatId: chatId,
        at: at,
        report: report,
        model: agents.ownWeekOf(chatId),
      );
    }
    await agents.limitCorrected(
      chatId,
      window: window,
      resetsAt: reset,
      line: failure.line,
      model: agents.ownWeekOf(chatId),
    );
    final corrected = held.copyWith(
      resetsAt: reset,
      window: window,
      limitReport: report,
    );
    return held.switchingTo != null
        ? corrected
        : _decided(chatId, corrected, room: room);
  }

  /// Until when a usage limit met at [at] holds its window out (S219): its
  /// [reset] while ahead, else as long as a capacity's last wait.
  DateTime _heldUntil(DateTime? reset, DateTime at) =>
      reset != null && reset.isAfter(at) ? reset : at.add(tries.last);

  /// Whether chat [chatId] is pinned to its subscription (S221): its
  /// limits wait for their own resets, and no rule moves it.
  bool _pinned(int chatId) => agents.chat(chatId)?.pinnedAt != null;

  /// The room of the subscription picked for chat [chatId] that waits
  /// for its next launch (S221), among [rooms]; null for none.
  Room? _pickedOf(int chatId, List<Room> rooms) {
    final pick = agents.subscriptionPickWaiting(chatId);
    if (pick == null) return null;
    return rooms.where((room) => room.id == pick.id).firstOrNull;
  }

  /// [held], chat [chatId]'s usage limit, as the rules decide it now
  /// ([decideLimit]), against each subscription's room for its model
  /// (S500).
  Future<Interruption> _decided(
    int chatId,
    Interruption held, {
    required SubscriptionRoom room,
  }) async {
    final on = agents.subscriptionRunning(chatId);
    final rooms = await room.rooms(model: agents.ownWeekOf(chatId));
    final hold = decideLimit(
      on: on,
      window: held.window,
      reset: held.resetsAt,
      rooms: rooms,
      pinned: _pinned(chatId),
      picked: _pickedOf(chatId, rooms),
    );
    return _holding(chatId, held, hold, on: on, room: room);
  }

  /// [held] as [hold] has it (S219): a move at once, its try now, no
  /// minute apart; a move at another's five hours, a wait for its own
  /// reset or for room, each tried at its time, past it, as its question's
  /// answer goes on by itself at the reset ([goesOnWithin]); going on
  /// where it runs, tried now. A limit that named no reset, its agent's
  /// line nor its windows, is held until Ruddr's own guess ([_heldUntil]),
  /// as capacity's last wait is (S539; S640): its wait goes on at that
  /// guess and is tried then, with no minute past it, unless its
  /// subscription is held later by a reset someone named, another chat's
  /// limit's or its windows' read used up ([SubscriptionRoom.heldUntil]).
  /// Another chat's guess is that chat's own.
  Interruption _holding(
    int chatId,
    Interruption held,
    LimitHold hold, {
    required int? on,
    required SubscriptionRoom room,
  }) {
    const cause = InterruptionCause.usageLimit;
    final now = _now().toUtc();
    final since = held.lastAt ?? now;
    final after = held.answeredAt != null ? goesOnWithin : afterReset;
    final guessed = held.resetsAt?.isAfter(since) != true;
    // When its own subscription has it back: a guessed limit's own guess,
    // else a later reset someone named; null for a limit that named one,
    // whose rules' time stands.
    final guess = guessed ? _heldUntil(null, since) : null;
    final named = guessed
        ? room.heldUntil(
            on,
            model: agents.ownWeekOf(chatId),
            guesses: _guesses(),
          )
        : null;
    final back = guess == null || (named?.isAfter(guess) ?? false)
        ? named
        : guess;
    DateTime tryAt(DateTime? at) => at == null
        ? since.add(tries.last)
        : at == guess
        ? at
        : at.add(after);
    // Waiting for room anywhere: another subscription's back first, else
    // its own.
    DateTime? soonest(DateTime? until) =>
        back == null || (until != null && until.isBefore(back)) ? until : back;
    // The reset its limit named, unless its window reads as out past it now:
    // its line and its wait's say the one time (S855).
    final window = held.window;
    final outUntil = guessed || window == null
        ? null
        : room.roomOf(on, model: agents.ownWeekOf(chatId)).outUntilOf(window);
    final resetsAt = outUntil != null && outUntil.isAfter(held.resetsAt!)
        ? outUntil
        : held.resetsAt;
    return switch (hold) {
      MovesNow(:final to) => held.copyWith(
        switchingTo: to.name,
        waitsFor: null,
        waitsOn: null,
        goesOnAt: null,
        waitsWindow: null,
        nextTryAt: now,
      ),
      GoesOnHere() => held.copyWith(
        switchingTo: null,
        waitsFor: null,
        waitsOn: null,
        goesOnAt: null,
        waitsWindow: null,
        nextTryAt: _slot(cause, chatId, now),
      ),
      WaitsForItsReset(:final until, :final window) => held.copyWith(
        resetsAt: resetsAt,
        switchingTo: null,
        waitsFor: LimitWait.itsReset,
        waitsOn: room.nameOf(on),
        goesOnAt: back ?? until,
        waitsWindow: window,
        nextTryAt: _slot(cause, chatId, tryAt(back ?? until)),
      ),
      MovesAt(:final to, :final at) => held.copyWith(
        resetsAt: resetsAt,
        switchingTo: null,
        waitsFor: LimitWait.moveAt,
        waitsOn: to.name,
        goesOnAt: at,
        waitsWindow: UsageWindowKind.fiveHours,
        nextTryAt: _slot(cause, chatId, at.add(afterReset)),
      ),
      WaitsForRoom(:final until) => held.copyWith(
        resetsAt: resetsAt,
        switchingTo: null,
        waitsFor: LimitWait.room,
        waitsOn: null,
        goesOnAt: soonest(until),
        waitsWindow: null,
        nextTryAt: _slot(cause, chatId, tryAt(soonest(until))),
      ),
    };
  }

  /// The reports of the usage limits held until Ruddr's own guess, each a
  /// limit that named no reset ([_heldUntil]; S640): a subscription's hold
  /// reads past them for another chat's wait, as each such limit's guess
  /// is its own chat's.
  Set<LimitReport> _guesses() => {
    for (final chat in agents.chats.values)
      if (_interruptionOf(chat.id) case Interruption(
        cause: InterruptionCause.usageLimit,
        :final limitReport?,
        :final lastAt?,
        :final resetsAt,
      ) when resetsAt?.isAfter(lastAt) != true)
        limitReport,
  };

  /// Room changed (S219), or Ruddr read an agent's account (S539): what
  /// Ruddr holds for room in each record looks again, and each chat a
  /// limit holds is decided again. One the first room takes moves now; a
  /// wait whose time changed takes its new time. One that has room again
  /// where it runs before its reset goes on now, with every other such
  /// ([_windowsBack]; [_readsBack]). At or past its reset it keeps its
  /// time, its question's answer and Ruddr's try going on there as they
  /// would. One whose agent's model, whose own week counts for it, is still
  /// being read is decided once it's in ([_unread]; S987).
  Future<void> _roomChanged() async {
    agents.roomChanged();
    final now = _now().toUtc();
    // Each agent's rooms, read once for its chats of each model (S500).
    final rooms = <(AgentKind, String?), List<Room>>{};
    final back = <_Interrupted>[];
    for (final chat in agents.chats.values.toList()) {
      final chatId = chat.id!;
      final held = _interruptionOf(chatId);
      if (held == null ||
          held.cause != InterruptionCause.usageLimit ||
          held.nextTryAt == null ||
          _forced.contains(chatId) ||
          _typing.contains(chatId)) {
        continue;
      }
      if (_unread(chatId) != null) {
        if (_roomLater.add(chatId)) {
          unawaited(
            _inTurnOf(chatId, () async {
              _roomLater.remove(chatId);
              if (!_closed) await _roomChanged();
            }),
          );
        }
        continue;
      }
      final ruled = await _ruledOf(chat, held, rooms);
      if (_readsBack(chat, held, ruled, now)) {
        back.add((chat: chat, interruption: held));
        continue;
      }
      if (ruled == null || ruled.hold is GoesOnHere) continue;
      final next = _holding(
        chatId,
        held,
        ruled.hold,
        on: ruled.on,
        room: ruled.room,
      );
      if (!_same(next, held)) await _keep(chatId, next);
    }
    await _windowsBack(back);
  }

  /// What the limit's rules hold of [chat]'s usage limit's wait [held] as
  /// its agent's subscriptions' room reads now (S219; LimitRules), with
  /// the subscription it runs on and its room, its agent's rooms read once
  /// for its chats of each model into [read] (S500); null with no room,
  /// and for a wait for none, as one kept before its rules decided it.
  Future<({LimitHold hold, int? on, SubscriptionRoom room})?> _ruledOf(
    Chat chat,
    Interruption held,
    Map<(AgentKind, String?), List<Room>> read,
  ) async {
    final room = _roomOf(chat);
    if (room == null || held.waitsFor == null) return null;
    final chatId = chat.id!;
    final on = agents.subscriptionRunning(chatId);
    final model = agents.ownWeekOf(chatId);
    final rooms = read[(chat.agentKind, model)] ??= await room.rooms(
      model: model,
    );
    return (
      hold: decideLimit(
        on: on,
        window: held.window,
        reset: held.resetsAt,
        rooms: rooms,
        pinned: _pinned(chatId),
        picked: _pickedOf(chatId, rooms),
      ),
      on: on,
      room: room,
    );
  }

  /// Whether [chat]'s usage limit's wait [held] ends at [now] on its
  /// window read back (S539; S640; agents.md, Auto resume): before its
  /// reset ([_backBefore]), where it runs, Ruddr's own read of its account
  /// after its limit has room ([SubscriptionRoom.roomAgain]), whatever a
  /// chat's status line or a session file shows after it, or its room
  /// reads room, as [ruled], its limit's rules on its subscriptions' room,
  /// goes on there ([GoesOnHere]). With no room, its try waits for its
  /// time.
  bool _readsBack(
    Chat chat,
    Interruption held,
    ({LimitHold hold, int? on, SubscriptionRoom room})? ruled,
    DateTime now,
  ) {
    if (!_backBefore(held, now)) return false;
    if (ruled?.hold is GoesOnHere) return true;
    final chatId = chat.id!;
    return _roomOf(chat)?.roomAgain(
          agents.subscriptionRunning(chatId),
          window: held.window,
          since: held.lastAt ?? held.since ?? now,
          model: agents.ownWeekOf(chatId),
        ) ??
        false;
  }

  /// Whether chat [chatId] starts fresh now, its record's fresh start under
  /// way till its fresh agent is in (S539): its agent gone meanwhile hasn't
  /// ended.
  bool _startsFresh(int chatId) =>
      agents.recordOf(chatId)?.openMove?.kind == m.MoveKind.fresh;

  /// Chat [chatId] starts fresh while a usage limit holds it (S539; the
  /// coordinator's case of 2026-12-20): its record keeps the limit's
  /// interruption, so its fresh session waits on the window that ran out
  /// as the one before it did. Its window read back with room, before
  /// the fresh start too, ends the wait as any reading does: it's tried at
  /// once, as your Resume tries it ([_tryNow]), on its fresh agent once
  /// that's in, never left interrupted, a try under way on the agent the
  /// fresh start ended among them. While its window still reads out, the
  /// wait stands, its forecast kept, and the next reading with room ends
  /// it ([_roomChanged]).
  Future<void> _freshUnderLimit(int chatId) async {
    final held = _interruptionOf(chatId);
    final chat = agents.chat(chatId);
    if (chat == null ||
        held == null ||
        held.cause != InterruptionCause.usageLimit) {
      return;
    }
    final now = _now().toUtc();
    final ruled = await _ruledOf(chat, held, {});
    if (_readsBack(chat, held, ruled, now)) await _tryNow(chatId, held);
  }

  /// Whether a usage limit's wait [held] still stands before its reset at
  /// [now] (S539): the one it goes on at ([Interruption.goesOnAt]), else
  /// the one its limit named ([Interruption.resetsAt]), the forecast its
  /// row shows. Its window back before then ends it; at or past it, its try
  /// goes at its time. One with no reset known has none to wait for.
  static bool _backBefore(Interruption held, DateTime now) =>
      switch (held.goesOnAt ?? held.resetsAt) {
        final at? => now.isBefore(at),
        null => true,
      };

  /// hc says chat [chatId]'s agent is blocked, and its screen shows its
  /// limit's question (S219): answered for the limit it holds; with none,
  /// it is that limit, one of a command of Ruddr's, as a `/compact`, which
  /// is owed again. Its window is as the screen says it, its reset as
  /// that window reads.
  Future<void> _menuShows(int chatId) async {
    final chat = agents.chat(chatId);
    if (chat == null || _closed) return;
    final question = limitQuestionOf(chat.agentKind);
    if (question == null) return;
    final held = _interruptionOf(chatId);
    if (held?.cause == InterruptionCause.usageLimit) {
      if (held!.answeredAt == null && held.lastAt != null) {
        _answerQuestion(chat, held.lastAt!);
      }
      return;
    }
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) return;
    final screen = await _screenOf(agent.id);
    if (screen == null || !question.asksOn(screen)) return;
    final window = question.windowOn(screen);
    final room = _roomOf(chat);
    final reset = window == null
        ? null
        : room?.windowResetOf(agents.subscriptionRunning(chatId), window);
    _log('chat $chatId\'s screen shows its usage limit\'s question');
    // One an idle `/compact` alone met, or a turn a line of Ruddr's own began,
    // is told to stop there, and nothing of it is resumed (S782).
    final record = agents.recordOf(chatId);
    if (record != null &&
        (record.typedCompaction == null
            ? await list.transcripts.begunByRuddr(chatId)
            : _compactsAlone(record))) {
      _unasked.add(chatId);
    }
    await agents.limitMet(chatId);
    await _failed(
      chatId,
      TurnFailure(
        // Now, in whole milliseconds as its rows keep it and as every line of a
        // transcript is dated, so that what's read back is of that moment (S855).
        at: DateTime.fromMillisecondsSinceEpoch(
          _now().millisecondsSinceEpoch,
          isUtc: true,
        ),
        cause: InterruptionCause.usageLimit,
        resetsAt: reset,
        window: window,
      ),
      run: _runOf(chatId),
    );
  }

  /// When a usage limit that stopped a turn at [at] is tried, its [reset]
  /// ahead: [afterReset] past it, or [goesOnWithin] once its question was
  /// [answered] (S182), as the agent goes on by itself at the reset; with
  /// no reset known, as capacity is.
  DateTime _limitTry(
    DateTime? reset,
    DateTime at, {
    required bool answered,
  }) => reset?.add(answered ? goesOnWithin : afterReset) ?? at.add(tries.last);

  /// Looks for the limit's question on [chat]'s agent's screen, its turn
  /// stopped at [failedAt] on its usage limit, and answers it for you
  /// (S182): one look at a time for a chat.
  void _answerQuestion(Chat chat, DateTime failedAt) {
    final question = limitQuestionOf(chat.agentKind);
    final chatId = chat.id!;
    if (question == null || _closed || !_answering.add(chatId)) return;
    _track(
      _answer(chatId, failedAt, question).whenComplete(() {
        _answering.remove(chatId);
        // A move waited for its answer: it goes now.
        _readyMaybe(chatId);
      }),
    );
  }

  /// Answers the limit's question of chat [chatId], whose turn stopped at
  /// [failedAt], once its agent's screen shows it within [questionWithin]:
  /// its option that waits and goes on, by its own key, pressed once in
  /// its turn, while that limit still stops it and nothing dropped it, and
  /// only while a read of its screen just before the key shows that same
  /// option on that same key: a menu that changed since the read that
  /// chose it takes no key, and is looked at again within the same time.
  /// Pressed, it's never pressed again for that stop, though a later look
  /// find the question still there: a screen that isn't drawn again proves
  /// nothing of the key, which a question asked by then would take (S653).
  /// Once the screen moved past the question, the answer is kept, its try
  /// timed [goesOnWithin] past the reset, and its line goes in the run.
  Future<void> _answer(
    int chatId,
    DateTime failedAt,
    LimitQuestion question,
  ) async {
    final looking = Stopwatch()..start();
    ({String agentId, LimitAnswer answer})? asked;
    var pressed = _Pressed.changed;
    while (pressed == _Pressed.changed) {
      asked = await _questionOn(chatId, failedAt, question, looking);
      if (asked == null) {
        if (!_closed) {
          _log('chat $chatId\'s usage limit asks nothing Ruddr answers');
        }
        return;
      }
      final (:agentId, :answer) = asked;
      pressed = await _inTurn(() async {
        if (_closed || !_stillAsks(chatId, failedAt)) return _Pressed.not;
        // The screen as it is now, read after the one that chose the
        // answer replied: its key presses that option, or nothing.
        final screen = await _screenOf(agentId);
        if (screen == null || _answerOn(chatId, question, screen) != answer) {
          _log('chat $chatId\'s limit question changed before its answer');
          return _Pressed.changed;
        }
        final pressing = (agentId: agentId, failedAt: failedAt);
        if (_answerPressed[chatId] == pressing) return _Pressed.not;
        _answerPressed[chatId] = pressing;
        final key = await agents.pressOwn(agentId, answer.key);
        if (key == OwnKey.refused) _answerPressed.remove(chatId);
        return key == OwnKey.pressed ? _Pressed.pressed : _Pressed.not;
      });
    }
    if (pressed != _Pressed.pressed || asked == null) return;
    final (:agentId, :answer) = asked;
    if (!await _movedPast(chatId, agentId, question)) {
      _log('chat $chatId\'s limit question still shows after its answer');
      return;
    }
    await _inTurn(() async {
      final current = _interruptionOf(chatId);
      if (current == null || !_stillAsks(chatId, failedAt)) return;
      final now = _now().toUtc();
      if (_unasked.contains(chatId)) {
        await _dropUnasked(chatId);
        return;
      }
      // In a move, the move's lines say it all (S219) once it goes: its
      // answer is kept, and its line waits for the move's claim, which
      // writes it should the move hold.
      if (current.switchingTo != null) {
        _answerInMove[chatId] = answer.option;
        await _keep(chatId, current.copyWith(answeredAt: now));
        return;
      }
      // It goes on by itself at the reset it waits for, its own or the
      // first week's; a move at another's five hours keeps its time.
      final reset = current.waitsFor == LimitWait.moveAt
          ? null
          : current.goesOnAt ?? current.resetsAt;
      final ahead = reset != null && reset.isAfter(failedAt) ? reset : null;
      await _keep(
        chatId,
        current.copyWith(
          answeredAt: now,
          nextTryAt: ahead == null
              ? current.nextTryAt
              : _slot(current.cause, chatId, ahead.add(goesOnWithin)),
        ),
      );
      await agents.limitAnswered(chatId, at: now, answer: answer.option);
    });
  }

  /// The answer Ruddr gives chat [chatId]'s limit's [question] as [screen]
  /// shows it: its option that waits and goes on, or, of a compaction nobody
  /// asked for, the one that stops there (S782).
  LimitAnswer? _answerOn(int chatId, LimitQuestion question, String screen) =>
      _unasked.contains(chatId)
      ? question.stopOn(screen)
      : question.waitOn(screen);

  /// Chat [chatId]'s agent and the answer its screen shows, once its
  /// limit's [question] shows there within [questionWithin] of [looking]'s
  /// start, read every [screenEvery]; null once that passes, or that limit
  /// no longer stops it.
  Future<({String agentId, LimitAnswer answer})?> _questionOn(
    int chatId,
    DateTime failedAt,
    LimitQuestion question,
    Stopwatch looking,
  ) async {
    while (!_closed && _stillAsks(chatId, failedAt)) {
      final agent = agents.agentOf(chatId);
      if (agent != null && agent.live) {
        if (await _screenOf(agent.id) case final screen?) {
          if (_answerOn(chatId, question, screen) case final answer?) {
            return (agentId: agent.id, answer: answer);
          }
        }
      }
      if (looking.elapsed >= questionWithin) return null;
      await Future<void>.delayed(screenEvery);
    }
    return null;
  }

  /// Whether [agentId]'s screen, chat [chatId]'s, moved past its limit's
  /// [question] within [questionWithin] of its answer: never, once [agentId]
  /// ended.
  Future<bool> _movedPast(
    int chatId,
    String agentId,
    LimitQuestion question,
  ) async {
    final looking = Stopwatch()..start();
    while (!_closed) {
      if (await _screenOf(agentId) case final screen?
          when !question.asksOn(screen)) {
        return true;
      }
      if (looking.elapsed >= questionWithin) return false;
      await agents.gateway.whileRuns(agentId, within: screenEvery);
      if (!agents.gateway.runs(agentId)) return false;
    }
    return false;
  }

  /// [agentId]'s screen as hc reads it now; null when it can't be read.
  Future<String?> _screenOf(String agentId) async {
    try {
      return await agents.screen(agentId);
    } on Object catch (error) {
      _log('could not read $agentId\'s screen for its limit: $error');
      return null;
    }
  }

  /// Whether chat [chatId]'s limit, read at [failedAt], still stops it as
  /// it did, its question unanswered: none later, its try not gone in, a
  /// move's restart included, and nothing that drops it.
  bool _stillAsks(int chatId, DateTime failedAt) {
    final chat = agents.chat(chatId);
    final current = _interruptionOf(chatId);
    return chat != null &&
        current != null &&
        current.cause == InterruptionCause.usageLimit &&
        current.lastAt == failedAt &&
        current.answeredAt == null &&
        current.nextTryAt != null &&
        !_dropsIt(chat);
  }

  /// Chat [chatId]'s turn ended unfailed: its interruption goes, and the
  /// login it runs on works again, for the chats it stopped. Its run of tries
  /// ends at that turn's end, as its tail read it ([_runHears]), else as
  /// its transcripts' read did, which its interruption's close finds
  /// ([_onChat]): a run going on by then is a later failure's, which that
  /// close leaves alone.
  ///
  /// An earlier turn's, read late, ended at [endedAt] (S873): what stopped
  /// after it stays as it is, this chat and those its login stopped.
  Future<void> _through(int chatId, {DateTime? endedAt}) async {
    final chat = agents.chat(chatId);
    if (chat == null) return;
    if (_interruptionOf(chatId) case final interruption?
        when !_stoppedSince(interruption, endedAt)) {
      await _clear(chatId, why: LostConnectionEnd.back, run: null);
    }
    await _loginWorks(_ranOn(chat), endedAt: endedAt);
  }

  /// Whether [interruption]'s latest stop came after a turn that [endedAt]
  /// tells ended; false for none.
  static bool _stoppedSince(Interruption interruption, DateTime? endedAt) =>
      endedAt != null &&
      ((interruption.lastAt ?? interruption.since)?.isAfter(endedAt) ?? false);

  /// The login [chat]'s process runs on as it was launched, its
  /// subscription (AgentService.subscriptionRunning), Main's for none: the
  /// one a turn of its that gets through shows works. One removed under it
  /// stays that one, never the one added again under its name, which
  /// [_loginOf] gives for its next launch (S391): its old credential
  /// working says nothing of the new one's.
  _Login _ranOn(Chat chat) => (
    vendor: chat.agentKind,
    subscription: agents.subscriptionRunning(chat.id!),
  );

  /// [login] works again, as far as Ruddr can tell: each chat it stopped
  /// is tried, a minute apart, no sooner than its backoff since its last
  /// try; its check settles once each of them was ([_tried]; S391: only
  /// then does it go).
  Future<void> _loginWorks(_Login login, {DateTime? endedAt}) async {
    final stopped = [
      for (final each in _loginStopped(login))
        if (!_stoppedSince(each.interruption, endedAt)) each,
    ];
    if (stopped.isEmpty) return;
    final now = _now().toUtc();
    for (final (:chat, :interruption) in stopped) {
      final wait = (interruption.lastAt ?? now).add(
        _wait(interruption.attempt ?? 0),
      );
      await _keep(
        chat.id!,
        interruption.copyWith(
          checkId: null,
          nextTryAt: _slot(
            InterruptionCause.login,
            chat.id!,
            wait.isAfter(now) ? wait : now,
          ),
        ),
      );
    }
    final checks = {
      for (final (:interruption, chat: _) in stopped) ?interruption.checkId,
    };
    if (checks.isEmpty) return;
    for (final (:chat, interruption: _) in stopped) {
      (_checksAfterTries[chat.id!] ??= {}).addAll(checks);
    }
  }

  /// A chat whose try comes back on a new process was tried once hc
  /// launched that process, its record's [m.Launched]: the login checks
  /// that waited for it go on as [_tried] says (S391).
  void _relaunched(AgentMovedEvent event) {
    if (event.move is m.Launched &&
        _checksAfterTries.containsKey(event.chatId)) {
      _track(_tried(event.chatId));
    }
  }

  /// A chat whose move to another agent failed is the one's it left again
  /// (S738; other-agents.md, *A move that fails*): the check of the login
  /// that stopped the next agent goes to another chat it stopped, or
  /// settles, and what held the agent it left, as a usage limit, goes on to
  /// its try.
  void _movedBack(AgentMovedEvent event) {
    if (!event.moved.effects.any((it) => it is m.HandoverFailed)) return;
    final chatId = event.chatId;
    final chat = agents.chat(chatId);
    final checkId = event.before.interruption?.checkId;
    // As its row still has it, its next agent's: this comes before the row
    // is put back.
    final login = chat == null ? null : _loginOf(chat);
    _track(
      _inTurnOf(chatId, () async {
        if (login != null &&
            checkId != null &&
            _interruptionOf(chatId)?.checkId != checkId) {
          await _handOn(login, checkId);
        }
        _arm(chatId);
        _watchLogins();
      }),
    );
  }

  /// Chat [chatId] was tried, or its interruption went: each login check
  /// that waited for its try ([_loginWorks]) settles once no other chat's
  /// is still to come. A restart forgets them, and its first read of the
  /// login, which works, settles them (S371).
  Future<void> _tried(int chatId) async {
    final checks = _checksAfterTries.remove(chatId);
    if (checks == null) return;
    for (final check in checks) {
      // One a chat still waits for, its try still to come, or which a chat
      // stopped since holds, stays.
      if (_checksAfterTries.values.any((each) => each.contains(check)) ||
          agents.chats.values.any(
            (other) => _interruptionOf(other.id)?.checkId == check,
          )) {
        continue;
      }
      try {
        await decisions?.settleServerCheck(check);
      } on Object catch (error) {
        _log('could not settle the login\'s check $check: $error');
      }
    }
  }

  /// The chats [login] stopped that wait on it, each with its
  /// interruption as it is now.
  List<_Interrupted> _loginStopped(_Login login) => [
    for (final chat in agents.chats.values)
      if (_interruptionOf(chat.id) case final interruption?
          when interruption.cause == InterruptionCause.login &&
              interruption.nextTryAt == null &&
              _loginOf(chat) == login)
        (chat: chat, interruption: interruption),
  ]..sort((a, b) => a.chat.id!.compareTo(b.chat.id!));

  /// The login [chat]'s process signs in with (S319, S371): the one it was
  /// launched with, its subscription (AgentService.subscriptionRunning),
  /// Main's for none, which stays with that process until it changes, by a
  /// relaunch or a new process, whatever Providers holds meanwhile: one
  /// removed under it is still its login (the coordinator's ruling on
  /// S371's round 3), until one is added again under its name, which takes
  /// it up, its next launch's (Subscriptions.standingFor; S391). With no
  /// live process, the one its next launch takes.
  _Login _loginOf(Chat chat) {
    final running = agents.subscriptionRunning(chat.id!);
    return (
      vendor: chat.agentKind,
      subscription:
          agents.subscriptions?.standingFor(chat.agentKind, running)?.id ??
          running,
    );
  }

  /// You answered the server's check [decisionId]: when it's a login's,
  /// you say that login works again.
  void _checkAnswered(int decisionId) {
    for (final chat in agents.chats.values) {
      if (_interruptionOf(chat.id)?.checkId == decisionId) {
        final login = _loginOf(chat);
        unawaited(_inTurn(() => _loginWorks(login)));
        return;
      }
    }
  }

  /// The login's check that stands for [chat]'s stop: the one another
  /// chat on its login holds open, else one a read of its status opened
  /// before any agent met it (S371), else one it opens now, in its own chat
  /// or its coordinator's: "Log Grok in", or, for a subscription's login
  /// file, "Log Grok in on Second", with what you run to log it in there
  /// (S319). The login's warning that it runs out, which a read opened,
  /// settles, as one check stands for a login (S371).
  Future<int?> _checkFor(Chat chat, Interruption? before) async {
    if (before?.checkId case final id?) return id;
    final login = _loginOf(chat);
    final decisions = this.decisions;
    final words = _loginWordsOf(chat);
    if (decisions == null || words == null) return null;
    final open = await decisions.openServerChecks('login');
    // One check stands for a login (S371): its warning that it runs out,
    // "Log Claude in before Dec 8", goes once it's out.
    for (final check in open) {
      if (!_named(check.question, 'Log ${words.name} before ', start: true)) {
        continue;
      }
      try {
        await decisions.settleServerCheck(check.id);
      } on Object catch (error) {
        _log('could not settle the login\'s check ${check.id}: $error');
      }
    }
    // One that waits for the tries of the chats it stopped, as their login
    // works again (S391), is this stop's too.
    for (final other in agents.chats.values) {
      if (_checksAfterTries[other.id] case final checks?
          when checks.isNotEmpty && _loginOf(other) == login) {
        return checks.first;
      }
    }
    if (_checkHeld(login)) return null;
    final ahead = open
        .where((check) => _named(check.question, 'Log ${words.name}'))
        .firstOrNull;
    if (ahead != null) return ahead.id;
    try {
      return await decisions.openServerCheck(
        chat.coordinatorChatId ?? chat.id!,
        topic: 'login',
        markdown:
            '# Log ${words.name}\n'
            '${words.whose} stopped its agents, and Ruddr can\'t log in for '
            'you. ${words.run}. Once it works again, each agent it stopped '
            'resumes where it stopped, and this check settles itself.\n',
      );
    } on Object catch (error) {
      _log('could not open the check for ${words.whose}: $error');
      return null;
    }
  }

  /// Whether a chat [login] stopped holds its check, or its check waits
  /// for such a chat's try ([_checksAfterTries]; S391).
  bool _checkHeld(_Login login) => agents.chats.values.any(
    (other) =>
        (_interruptionOf(other.id)?.checkId != null ||
            _checksAfterTries.containsKey(other.id)) &&
        _loginOf(other) == login,
  );

  /// How [chat]'s login's checks name it (S168, S319, S371): "Claude in",
  /// or "Grok in on Second" for a subscription's login file, "Claude in on
  /// Second" for its token; whose login it is, "Claude's login" or
  /// "Grok's login on Second"; and what you do to log it in there. Null
  /// for an agent with no program.
  ({String name, String whose, String run})? _loginWordsOf(Chat chat) {
    final program = programOf(chat.agentKind);
    if (program == null) return null;
    final id = _loginOf(chat).subscription;
    final name =
        agents.subscriptions?.nameOf(id) ?? (id == null ? null : '$id');
    if (name == null) {
      return (
        name: '${program.name} in',
        whose: '${program.name}\'s login',
        run: program.loginHow,
      );
    }
    return (
      name: '${program.name} in on $name',
      whose: '${program.name}\'s login on $name',
      run: switch (_fileOf(_loginOf(chat))) {
        final file? when program.credentialIsFile => program.loginHowWith(file),
        _ when program.credentialIsFile => program.loginHow,
        _ => program.loginHowWithToken(name),
      },
    );
  }

  /// The login file of [login]'s subscription, as Providers holds it now:
  /// null for Main's, for one whose credential is a token, and for one
  /// removed, whose file went with it.
  String? _fileOf(_Login login) => agents.subscriptions
      ?.ofAgent(login.vendor, login.subscription)
      ?.loginFile;

  /// Whether [kind]'s login's status is read (S371, S384): its program
  /// reads it with no model call (AccountPart.loginFlags), as every agent's
  /// does, Claude's, Codex's, Grok's and Antigravity's, and the server
  /// reads it ([loginStatus]).
  bool _readsStatus(AgentKind kind) =>
      loginStatus != null && programOf(kind)?.account?.loginFlags != null;

  /// Whether chat [chatId]'s try comes back on a new process as its
  /// login's does (S371; agents.md, Auto resume, the login): a login
  /// stopped it, and its login's status is read. The process it ends holds
  /// that login as it lost it, and its sign-in can hold its terminal
  /// blocked, as one chat's did for 39 minutes on 2026-12-07; the new one
  /// reads the stored login again.
  bool _relaunchesLogin(int chatId) {
    final chat = agents.chat(chatId);
    return chat != null &&
        _interruptionOf(chatId)?.cause == InterruptionCause.login &&
        _readsStatus(chat.agentKind);
  }

  /// Chat [chatId]'s login's status, read from now (S371): null for none.
  Future<LoginStatus?> _statusAt(int chatId) async {
    final chat = agents.chat(chatId);
    return chat == null ? null : _statusOf(chat);
  }

  /// [chat]'s login's status, read with its own credential, as its launch
  /// passes it (S371): a subscription's login file, or its token, the one
  /// added again under its name's for one removed (S391); null where it
  /// isn't read, or its read failed, logged.
  Future<LoginStatus?> _statusOf(Chat chat) async {
    final read = loginStatus;
    if (read == null || !_readsStatus(chat.agentKind)) return null;
    final login = _loginOf(chat);
    // A subscription removed under its process keeps no credential to read
    // its login with: unread, never Main's read in its place.
    final given = login.subscription == null
        ? (file: null, token: null)
        : agents.subscriptions?.loginOf(login.vendor, login.subscription);
    if (given == null) return null;
    try {
      return await read(chat.agentKind, file: given.file, token: given.token);
    } on AccountException catch (error) {
      _log(
        '${_nameOf(_loginOf(chat))}\'s login couldn\'t be read: '
        '${error.message}',
      );
      return null;
    }
  }

  /// Reads the status of each login a chat runs on (S371; agents.md, Auto
  /// resume, the login, ahead of time), as [_readLogin] does: at the
  /// server's start, then every [statusEvery]; never without [loginStatus].
  /// A login no chat runs on any more is looked at no more.
  Future<void> _readLogins() async {
    _statusTimer?.cancel();
    if (loginStatus == null) return;
    final byLogin = _chatsByLogin();
    _readAhead.retainAll(byLogin.keys);
    for (final MapEntry(key: login, value: chats) in byLogin.entries) {
      if (_closed) return;
      await _readLogin(login, chats);
    }
    if (_closed) return;
    _statusTimer = _timerAt(statusEvery, () => _track(_readLogins()));
  }

  /// Reads the status of each login on a subscription other than Main a
  /// chat runs on, as [_readLogins] does, once Providers' subscriptions
  /// change (S391): one added again under a removed one's name takes up
  /// its chats ([_loginOf]), and its login works, its chats a login stopped
  /// go on and its check settles; else its check stands. Main's, which no
  /// change of them touches, waits for the day's read.
  Future<void> _readSubscriptions() async {
    if (loginStatus == null) return;
    final byLogin = _chatsByLogin();
    _readAhead.retainAll(byLogin.keys);
    for (final MapEntry(key: login, value: chats) in byLogin.entries) {
      if (_closed) return;
      if (login.subscription == null) continue;
      await _readLogin(login, chats);
    }
  }

  /// The chats whose login's status is read, by their login: each one but
  /// those archived (S371).
  Map<_Login, List<Chat>> _chatsByLogin() {
    final logins = <_Login, List<Chat>>{};
    for (final chat in agents.chats.values) {
      if (!_readsStatus(chat.agentKind) ||
          _stateOf(chat.id!).archivedAt != null) {
        continue;
      }
      (logins[_loginOf(chat)] ??= []).add(chat);
    }
    return logins;
  }

  /// Reads [login]'s status as [chats], the chats on it, sign in (S371),
  /// as their launches pass its credential ([_statusOf]), and does what it
  /// says ([_loginRead]). Returns whether it works; null where it wasn't
  /// read, as a read that failed changes nothing.
  Future<bool?> _readLogin(_Login login, List<Chat> chats) async {
    final status = await _statusOf(chats.first);
    if (status == null || _closed) return null;
    await _inTurn(
      () => _loginRead(
        login,
        chats,
        out: !status.loggedIn,
        endsAt: status.expiresAt,
      ),
    );
    return status.loggedIn;
  }

  /// What [login]'s status, read for [chats], does (S371; agents.md, Auto
  /// resume, the login, ahead of time):
  ///
  /// - **[out]:** its check, "Log Claude in", waits for you before any
  ///   agent meets it, unless one is open: a chat it stopped holds it, or a
  ///   read before opened it. It opens in the chat whose agent last ran on
  ///   it, its coordinator's for a member.
  /// - **logged in:** it works. Each chat it stopped goes on, on a new
  ///   process, and its check settles ([_loginWorks]), as does one a read
  ///   opened. One that runs out [endsAt], within [aheadOf], three days,
  ///   has "Log Claude in before Jan 5" under Not blocking; once its date
  ///   moves on, as a new login moves it, that check settles.
  ///
  /// Its file is looked at while a check of its own stays open
  /// ([_watchLogins]), so a new login is read as it's written.
  Future<void> _loginRead(
    _Login login,
    List<Chat> chats, {
    required bool out,
    DateTime? endsAt,
  }) async {
    final decisions = this.decisions;
    final words = _loginWordsOf(chats.first);
    if (decisions == null || words == null || _closed) return;
    final open = await decisions.openServerChecks('login');
    final named = 'Log ${words.name}';
    final dated = '$named before ';
    final now = _now().toUtc();
    final ends = !out && endsAt != null && endsAt.isBefore(now.add(aheadOf))
        ? SaidDay(said: _dayOf(endsAt), at: endsAt)
        : null;
    final day = ends?.said;
    final held = _checkHeld(login);
    final ownOut = held
        ? null
        : open.where((check) => _named(check.question, named)).firstOrNull;
    for (final check in [
      if (!out) ?ownOut,
      for (final check in open)
        if (_named(check.question, dated, start: true) &&
            !_named(check.question, '$dated$day'))
          check,
    ]) {
      try {
        await decisions.settleServerCheck(check.id);
      } on Object catch (error) {
        _log('could not settle the login\'s check ${check.id}: $error');
      }
    }
    if (!out) await _loginWorks(login);
    final opens = [
      if (out && !held && ownOut == null)
        (
          waits: true,
          day: null,
          markdown:
              '# $named\n'
              '${words.whose} is out, and Ruddr can\'t log in for you. '
              '${words.run}. Once it works again, each agent it stopped '
              'resumes where it stopped, and this check settles itself.\n',
        ),
      if (day != null &&
          !open.any((check) => _named(check.question, '$dated$day')))
        (
          waits: false,
          day: ends,
          markdown:
              '# $dated$day\n'
              '${words.whose} runs out on $day, and Ruddr can\'t log in for '
              'you. ${words.run} before then, and this check settles itself '
              'once it runs past that day.\n',
        ),
    ];
    final last = _lastRan(chats);
    for (final (:waits, :day, :markdown) in opens) {
      try {
        await decisions.openServerCheck(
          last.coordinatorChatId ?? last.id!,
          topic: 'login',
          markdown: markdown,
          waits: waits,
          day: day,
        );
      } on Object catch (error) {
        _log('could not open the check for ${words.whose}: $error');
      }
    }
    if ((out && !held) || day != null) {
      _readAhead.add(login);
    } else {
      _readAhead.remove(login);
    }
    _watchLogins();
  }

  /// Whether [question], a login check's, is [name], or, with [start],
  /// starts with it, whatever their letters' case: a subscription's name is
  /// the same one in any case (Subscriptions.taken), as one added again as
  /// "second" stands for "Second" (S391).
  static bool _named(String question, String name, {bool start = false}) {
    final (a, b) = (question.toLowerCase(), name.toLowerCase());
    return start ? a.startsWith(b) : a == b;
  }

  /// Of [chats], the one whose agent last ran: its transcript's latest
  /// line the latest, else the newest chat.
  Chat _lastRan(List<Chat> chats) {
    DateTime? ranAt(Chat chat) => list.rowOf(chat.id!)?.latestLineAt;
    return chats.reduce((last, chat) {
      final (a, b) = (ranAt(last), ranAt(chat));
      if (a == null && b == null) return chat.id! > last.id! ? chat : last;
      if (a == null) return chat;
      if (b == null) return last;
      return b.isAfter(a) ? chat : last;
    });
  }

  /// [at]'s day as a login's check names it, in this machine's time: "Jan
  /// 5".
  static String _dayOf(DateTime at) {
    final local = at.toLocal();
    return '${shortMonthOf(local)} ${local.day}';
  }

  /// A chat that changed: paused, archived, held by Pause all, started
  /// fresh, or gone drops its interruption; any other may be ready now.
  /// A deleted chat is no longer its: [ChatDeletes] forgets its row.
  void _onChat(ChatChange change) {
    final chat = change.chat;
    if (_closed) return;
    // Its interruption went, as its record closed it (S168): no try waits
    // on the clock for it.
    if (change.gone || _interruptionOf(chat.id) == null) {
      _timers.remove(chat.id)?.cancel();
      // A login's check that waited for its try waits for it no more.
      if (_checksAfterTries.containsKey(chat.id)) _track(_tried(chat.id!));
      // Its run ends with it (S244): at the turn's end its transcripts
      // told since its stop, as that turn ended (S346), else why its chat
      // stands; the run that goes on as it went, by its id, unless a later
      // failure's interruption is kept by then, whose run that one is.
      if (!change.gone && agents.lostConnectionOf(chat.id!) != null) {
        final why = _endOf(chat);
        final run = _runOf(chat.id!);
        unawaited(
          _inTurnOf(chat.id!, () async {
            if (agents.chat(chat.id!) == null ||
                _interruptionOf(chat.id) != null) {
              return;
            }
            if (_turnEndRead(chat.id!) case (:final at, :final why)?) {
              await _turnEnds(chat.id!, why, at: at);
              return;
            }
            await _keepRun(chat.id!, null, run: run, endsFor: why);
          }),
        );
      }
      return;
    }
    // A usage limit's wait goes on through a fresh start (S539): the
    // fresh session would meet it too while its window reads out.
    if (_stateOf(chat.id!).freshing &&
        _interruptionOf(chat.id)?.cause == InterruptionCause.usageLimit) {
      unawaited(_inTurnOf(chat.id!, () => _freshUnderLimit(chat.id!)));
      return;
    }
    if (_dropsIt(chat)) {
      final run = _runOf(chat.id!);
      unawaited(
        _inTurnOf(chat.id!, () async {
          if (agents.chat(chat.id!) case final now? when _dropsIt(now)) {
            if (_interruptionOf(chat.id) != null) {
              await _clear(chat.id!, why: _endOf(now), run: run);
            }
          }
        }),
      );
    } else {
      _readyMaybe(chat.id);
    }
  }

  /// Whether [chat]'s interruption goes as it is: you paused or archived
  /// it, Pause all holds it, its session starts fresh, or it was deleted.
  /// A relaunch's pause isn't yours: it waits for its agent; nor is the
  /// end of the process a switch of subscriptions (S204) ended for its
  /// restart, whose new one hc refused: its next try launches it; nor a
  /// restart's pause, which keeps it (S233): its try resumes it.
  bool _dropsIt(Chat chat) => dropsInterruption(agents, chat);

  /// Why [chat]'s run of tries ends as its interruption goes, when neither
  /// an action of Ruddr's nor a turn's end read since its stop ended it
  /// first (S244, S346; rule 4), at the clock's time: as
  /// [dropsInterruption] reads its chat, else its agent ended, else its
  /// record closed it as a turn got through: back, naming no try.
  LostConnectionEnd _endOf(Chat chat) {
    final state = _stateOf(chat.id!);
    if (state.archivedAt != null) return LostConnectionEnd.archived;
    if (state.freshing) return LostConnectionEnd.fresh;
    if (state.pausing || state.pausedAt != null || state.inPauseAll) {
      return LostConnectionEnd.paused;
    }
    if (!(agents.agentOf(chat.id!)?.live ?? false)) {
      return LostConnectionEnd.ended;
    }
    return LostConnectionEnd.back;
  }

  /// Whether chat [chatId]'s agent takes a resume now: live, its turn
  /// ended, and nothing waits, but what waits behind the compaction its
  /// coordinator asked for, which waits for the turn the resume takes up
  /// (S165), and what others sent it while its usage limit holds it (S818).
  bool _ready(int chatId) {
    if (agents.chat(chatId) == null) return false;
    final state = _stateOf(chatId);
    if (state.relaunching || state.resuming || state.comingIn != null) {
      return false;
    }
    final record = agents.recordOf(chatId);
    return record != null &&
        record.rests(
          m.StillRuns.untold,
          failed: true,
          held: record.holdingCompaction != null || record.heldNow == 0,
        );
  }

  /// Tries each due chat whose agent is ready now: [chatId]'s, or every
  /// one for null.
  void _readyMaybe(int? chatId) {
    if (_closed) return;
    for (final due in [..._due]) {
      if (chatId == null || due == chatId) _track(_tryDue(due));
    }
  }

  /// Chat [chatId]'s try came: typed in once its agent is ready; past the
  /// 6 hours of a lost connection or capacity, it waits for you instead.
  /// One that finds its agent not ready as it goes in, or that its record
  /// refuses as what it waits on came meanwhile, gives its chat back, and
  /// looks again once it lets go (S249): a wake that came meanwhile is
  /// never lost. One hc refused waits for what changes next. As the server
  /// starts, one whose own transcripts aren't read yet, as your Resume or its
  /// login working times it by then, is timed again as it's taken up
  /// ([_takeUp]; S984). One whose agent hc lost waits till what that ran on is
  /// read, as its limit's room goes by its model (S987).
  Future<void> _tryDue(int chatId) async {
    if (_toTakeUp.containsKey(chatId)) return;
    if (agents.ranOnUnread(chatId)) {
      await agents.ranOnRead(chatId);
      if (_closed) return;
    }
    final chat = agents.chat(chatId);
    final interruption = _interruptionOf(chatId);
    final due = interruption?.nextTryAt;
    if (chat == null || interruption == null || due == null) {
      _due.remove(chatId);
      return;
    }
    // Pause all holds it: Resume all gives it its try (S696).
    if (agents.rowOf(chatId)?.inPauseAll ?? false) {
      _due.add(chatId);
      return;
    }
    final now = _now().toUtc();
    if (_unasked.contains(chatId)) {
      _due.remove(chatId);
      await _inTurn(() => _dropUnasked(chatId));
      return;
    }
    if (_givesUp(chatId, interruption, now)) {
      _due.remove(chatId);
      await _inTurn(() async {
        final current = _interruptionOf(chatId);
        if (current == null || current.nextTryAt == null) return;
        // Its own timer may be what found that the computer slept: that's
        // left out by now, and it's tried instead (S866).
        if (!_givesUp(chatId, current, now)) return _arm(chatId);
        await _keep(
          chatId,
          current.copyWith(nextTryAt: null, waitsForYouSince: now),
        );
        await agents.giveUp(chatId, at: now);
      });
      return;
    }
    if (due.isAfter(now)) {
      _due.remove(chatId);
      _arm(chatId);
      return;
    }
    _due.add(chatId);
    // A turn since its stop, yours or one that got through, decides
    // instead: its end clears it, or its failure times the next try. A
    // failure its transcripts read back, as one its tail opened after,
    // is heard as its tail tells one (S346): its run goes on, or another
    // cause takes it over.
    final row = list.rowOf(chatId);
    final last = interruption.lastAt;
    bool since(DateTime? at) => at != null && last != null && at.isAfter(last);
    if (list.lastTurnEndingOf(chatId) case TurnEnding(
      kind: TurnEndKind.failed,
      :final failure?,
    ) when since(failure.at)) {
      _due.remove(chatId);
      _onTail(chatId, TailTurnFailed(failure));
      return;
    }
    if (row != null && since(row.lastTurnEndedAt)) {
      _due.remove(chatId);
      await _inTurn(() => _through(chatId));
      return;
    }
    if (row != null && since(row.latestMessageAt)) return;
    // A limit's wait came to its time (S219): decided again against room
    // now, it goes on where it runs, moves, or waits on at its new time.
    if (_waitsByRules(chatId, interruption) &&
        !await _inTurn(() => _decideDue(chatId))) {
      _due.remove(chatId);
      return;
    }
    final agent = agents.agentOf(chatId);
    final state = _stateOf(chatId);
    // One that switches subscriptions (S204) ended its process for the
    // new one, which its try launches; one a restart paused, its try
    // resumes (S233); one starting fresh is tried on its fresh agent once
    // that's in (S539).
    if ((agent == null || !agent.live) &&
        !state.relaunching &&
        !state.resuming &&
        !_startsFresh(chatId) &&
        _interruptionOf(chatId)?.switchingTo == null &&
        !_fromPause(chatId)) {
      // Its agent ended: there's nothing left to resume.
      _due.remove(chatId);
      await _clear(chatId, why: LostConnectionEnd.ended, run: _runOf(chatId));
      return;
    }
    if (!_takesItNow(chatId) || !_typing.add(chatId)) return;
    _due.remove(chatId);
    _Tried? tried;
    // Whether it found its agent not ready as it went in (S249).
    var unready = false;
    try {
      tried = await _inTurn(() => _goesIn(chatId));
      if (tried == null) {
        unready = true;
        return;
      }
      // Its record types "Continue where you stopped." (S156, a try), on a
      // new process for one that comes back on one, as its record decides
      // (AgentService.tryAgain).
      final relaunches =
          _relaunchesLogin(chatId) || agents.triesOnNewProcess(chatId);
      if (!await agents.tryAgain(
        chatId,
        newProcess: _relaunchesLogin(chatId),
      )) {
        // Its record refused it, as what it waits on came while it went
        // in, or hc did.
        unready = !_takesItNow(chatId);
        await _notTyped(chatId, tried);
      } else if (!relaunches) {
        await _tried(chatId);
      }
      // One that comes back on a new process was tried once hc launched
      // it: its old one may still be stopping now ([_relaunched]; S391).
    } on Object catch (error) {
      _log('chat $chatId\'s resume didn\'t go in: $error');
      if (tried != null) await _notTyped(chatId, tried);
    } finally {
      _typing.remove(chatId);
      // One that gave its chat back, not ready as it went in, held it
      // while what made it ready came, whose wake found it typing or not
      // due yet, and went (S249): it looks once more, going on if ready by
      // now.
      if (unready && _due.contains(chatId) && _takesItNow(chatId)) {
        _readyMaybe(chatId);
      }
    }
  }

  /// Whether chat [chatId]'s [interruption] is a limit's wait its rules
  /// decide again at its time (S219): one of a subscription's, which your
  /// Resume doesn't try now.
  bool _waitsByRules(int chatId, Interruption interruption) {
    final chat = agents.chat(chatId);
    return interruption.cause == InterruptionCause.usageLimit &&
        interruption.waitsFor != null &&
        interruption.switchingTo == null &&
        chat != null &&
        _roomOf(chat) != null &&
        !_forced.contains(chatId);
  }

  /// Decides chat [chatId]'s limit's wait again, at its time (S219):
  /// whether its try is due now, going on where it runs or moving; a wait
  /// that goes on is timed anew.
  Future<bool> _decideDue(int chatId) async {
    final held = _interruptionOf(chatId);
    final chat = agents.chat(chatId);
    final room = chat == null ? null : _roomOf(chat);
    if (held == null || room == null || held.nextTryAt == null) return false;
    final next = await _decided(chatId, held, room: room);
    final going = next.copyWith(
      // Its time came: going on where it runs, it goes now.
      nextTryAt: next.waitsFor == null && next.switchingTo == null
          ? held.nextTryAt
          : next.nextTryAt,
    );
    if (!_same(going, held)) await _keep(chatId, going);
    final due = going.nextTryAt;
    return due != null && !due.isAfter(_now().toUtc());
  }

  /// Claims the move chat [chatId]'s [current] interruption makes (S219;
  /// server-reviewer's point 3): decided again against room as it goes, it
  /// runs from its next launch on the one it moves to, which may be another
  /// now; else it holds as decided, and nothing restarts. One whose
  /// process already ended for it, as hc refused its new one, claimed its
  /// subscription then, and goes on with it. Returns the interruption it
  /// goes with, or null for none.
  Future<Interruption?> _claim(int chatId, Interruption current) async {
    final chat = agents.chat(chatId);
    final room = chat == null ? null : _roomOf(chat);
    if (room == null || !(agents.agentOf(chatId)?.live ?? false)) {
      return current;
    }
    final answer = _answerInMove.remove(chatId);
    final on = agents.subscriptionRunning(chatId);
    final rooms = await room.rooms(model: agents.ownWeekOf(chatId));
    final hold = decideLimit(
      on: on,
      window: current.window,
      reset: current.resetsAt,
      rooms: rooms,
      pinned: _pinned(chatId),
      picked: _pickedOf(chatId, rooms),
    );
    final next = _holding(chatId, current, hold, on: on, room: room);
    if (hold case MovesNow(:final to)) {
      // The process that took its question's answer ends: its new one took
      // none.
      final moving = next.copyWith(answeredAt: null);
      await agents.switchSubscription(chatId, to.id);
      if (!_same(moving, current)) await _keep(chatId, moving);
      return moving;
    }
    _log('chat $chatId\'s move waits: $hold');
    // It stays where it runs: the answer its process took goes on there,
    // timed as Claude goes on by itself, and its line goes in its run.
    await _keep(chatId, next);
    if (answer != null && next.answeredAt != null) {
      await agents.limitAnswered(chatId, at: next.answeredAt!, answer: answer);
    }
    return null;
  }

  /// Chat [chatId]'s try, due now, goes in: counted before it's typed, so
  /// what its turn tells meanwhile, a failure or its end, comes after it.
  /// Its chat and its agent are looked at again as its turn comes, and once
  /// it's counted, right before it's typed: a chat you archived, paused or
  /// Pause all holds by then, or one started fresh or deleted, gets none,
  /// and its interruption goes ([_dropsIt]); an agent that works, waits on
  /// an Allow? or takes no typing then is tried once it's ready, the count
  /// taken back. None either when another of its cause went in less than a
  /// minute ago: it's timed a minute after that one. Returns its
  /// interruption before, and as it goes in.
  Future<_Tried?> _goesIn(int chatId) async {
    var current = _interruptionOf(chatId);
    final next = current?.nextTryAt;
    final now = _now().toUtc();
    if (current == null || next == null || next.isAfter(now)) return null;
    if (await _droppedNow(chatId)) return null;
    if (!_takesItNow(chatId)) {
      _due.add(chatId);
      return null;
    }
    final cause = current.cause;
    // A switch goes at once, apart from none (S204), where room is as it
    // claims it (S219).
    if (current.switchingTo != null) {
      final claimed = await _claim(chatId, current);
      if (claimed == null || claimed.switchingTo == null) return null;
      current = claimed;
    }
    final switches = current.switchingTo != null;
    if (_sentAt[cause] case final last?
        when !switches && now.isBefore(last.add(apart))) {
      await _keep(
        chatId,
        current.copyWith(nextTryAt: _slot(cause, chatId, last.add(apart))),
      );
      return null;
    }
    final going = current.copyWith(
      nextTryAt: null,
      attempt: (current.attempt ?? 0) + 1,
    );
    await _keep(chatId, going);
    final tried = (
      before: current,
      going: going,
      first: _triesFirst.remove(chatId),
    );
    // What came while it was written: from here to its typing, nothing
    // else is awaited.
    if (await _droppedNow(chatId)) return null;
    if (!_takesItNow(chatId)) {
      await _takeBack(chatId, tried);
      return null;
    }
    if (!switches) _sentAt[cause] = now;
    _forced.remove(chatId);
    return tried;
  }

  /// Whether chat [chatId] drops its interruption now ([_dropsIt]): its
  /// interruption goes, in the turn that asks.
  Future<bool> _droppedNow(int chatId) async {
    final chat = agents.chat(chatId);
    if (chat == null || !_dropsIt(chat)) return false;
    await _clear(chatId, why: _endOf(chat), run: _runOf(chatId));
    return true;
  }

  /// Whether chat [chatId]'s agent takes its resume now: ready, and hc's
  /// lane takes typing. One whose try comes back on a new process
  /// (AgentService.triesOnNewProcess) types nothing into the process it
  /// ends: its record's restart decides, as for one that switches
  /// subscriptions (S204), once its limit's question was answered or
  /// looked for in vain (S219; server-reviewer's point 1), so the process
  /// it ends took its answer, for one its login stopped at its own sign-in
  /// (S318), and for one its login stopped whose login's status is read
  /// (S371; [_relaunchesLogin]). One a restart paused has no process: its
  /// try resumes it (S233). None that Pause all holds (S696).
  bool _takesItNow(int chatId) {
    if (_stateOf(chatId).inPauseAll) return false;
    if (agents.triesOnNewProcess(chatId) ||
        _relaunchesLogin(chatId) ||
        _fromPause(chatId)) {
      final state = _stateOf(chatId);
      return agents.chat(chatId) != null &&
          !_answering.contains(chatId) &&
          !state.relaunching &&
          !state.resuming &&
          state.comingIn == null;
    }
    return _ready(chatId) && agents.takesTyping(chatId, resumes: true);
  }

  /// Chat [chatId]'s switch (S204) went in, and its new process didn't
  /// come: hc refused its launch, its old process gone; or the resume of
  /// one a restart paused didn't come (S233); or its new process came and
  /// took no "Continue where you stopped.", which hc refused: its try's
  /// move failed after the try came back (S233). Its try comes again after
  /// the waits a lost connection's take, and its record launches its
  /// session then, or types its note into the one that came; Resume tries
  /// it now. A restart's own, untried, goes on now from its pause, with the
  /// others of the restart ([_restartsFirst]), once all of a snapshot's are
  /// in.
  void _restartMissed(int chatId) {
    if (_closed || _typing.contains(chatId)) return;
    final missed = _interruptionOf(chatId);
    if (missed == null ||
        missed.cause == InterruptionCause.login ||
        missed.nextTryAt != null ||
        missed.waitsForYouSince != null) {
      return;
    }
    final record = agents.recordOf(chatId);
    if (record == null || record.openMove != null) return;
    final notLaunched =
        record.liveTerminal == null &&
        (missed.switchingTo != null || record.stand is m.Paused);
    if (!notLaunched && !(record.liveTerminal != null && _noteMissed(record))) {
      return;
    }
    _track(
      _inTurnOf(chatId, () async {
        final now = _interruptionOf(chatId);
        if (now == null || !_same(now, missed) || _typing.contains(chatId)) {
          return;
        }
        if (_untried(now) && _fromPause(chatId)) {
          // One snapshot's losses are timed together ([AgentService
          // .resynced]): the coordinators' first, whichever stored first.
          if (!agents.resyncing) await _restartsFirst();
          return;
        }
        final after = _waitOf(now, missed: 1);
        await _keep(
          chatId,
          now.copyWith(
            nextTryAt: _slot(now.cause, chatId, _now().toUtc().add(after)),
          ),
        );
      }),
    );
  }

  /// Whether [record]'s latest move is a try of its open interruption that
  /// failed: one that launched its agent, whose note hc refused on the
  /// terminal that came (S233), as its try had come back by then; or your
  /// own resume, or a relaunch, whose line of what its terminal ended hc
  /// refused so, which opened its interruption (S683).
  static bool _noteMissed(m.AgentRecord record) {
    final open = record.openInterruption;
    final last = record.moves.lastOrNull;
    if (open == null || last == null || last.phase != m.MovePhase.failed) {
      return false;
    }
    return switch (last.kind) {
      m.MoveKind.tryAgain => last.id > open.id,
      m.MoveKind.resume || m.MoveKind.relaunch => true,
      _ => false,
    };
  }

  /// Whether [interruption] is a restart's (S233) whose first try is yet
  /// to come.
  static bool _untried(Interruption interruption) =>
      interruption.cause == InterruptionCause.restart &&
      (interruption.attempt ?? 0) == 0;

  /// Each restart's interruption untried and untimed, as its record opened
  /// it while the server ran (S233; startup/p2 A), timed from now,
  /// coordinators before members, a minute apart: hc lost their terminals
  /// together. None while a lost terminal's transcript is still read
  /// ([_readLosses]; S452), whose restart may open one to go first; nor
  /// while hc is away or stopping ([AgentService.hcAway]; S772), which
  /// launches none: they go as it's back. A start takes its own up
  /// ([_takeUp]).
  Future<void> _restartsFirst() async {
    if (_lossReads.isNotEmpty || agents.hcAway) return;
    final now = _now().toUtc();
    final untimed = [
      for (final chat in agents.chats.values)
        if (_interruptionOf(chat.id) case final interruption?
            when _untried(interruption) &&
                interruption.nextTryAt == null &&
                interruption.waitsForYouSince == null &&
                !_toTakeUp.containsKey(chat.id) &&
                !_typing.contains(chat.id) &&
                _fromPause(chat.id))
          chat,
    ]..sort(_coordinatorsFirst);
    for (final chat in untimed) {
      final interruption = _interruptionOf(chat.id)!;
      await _keep(
        chat.id!,
        interruption.copyWith(
          nextTryAt: _slot(interruption.cause, chat.id!, now),
        ),
      );
    }
  }

  /// Reads, together, the transcript of each terminal hc lost whose restart
  /// waits on that read ([m.TerminalRec.lossUnread]; S452; startup.md, The
  /// agents after a restart): each one's record decides from it what goes
  /// on. Returns once every read under way is in, those begun before
  /// included.
  Future<void> _readLosses() {
    for (final chat in agents.chats.values) {
      _readLossOf(chat.id!);
    }
    return Future.wait([..._lossReads.values]);
  }

  /// Begins chat [chatId]'s read of its transcript for the terminal hc
  /// lost whose restart waits on it ([m.TerminalRec.lossUnread]), unless
  /// one is under way: at a start or a resync of hc ([_readLosses]), and as
  /// its record stores a loss hc told while it stayed up, a holder's
  /// (S452). What its record decides from it goes on as any of its moves
  /// does; and once the last one under way is in, the restarts that waited
  /// on it are timed ([_restartsFirst]), as a resync's are, whether it
  /// opened one or not.
  void _readLossOf(int chatId) {
    if (_lossReads.containsKey(chatId)) return;
    final lost = _unreadLoss(chatId);
    if (lost == null) return;
    final read = _readLoss(chatId, lost);
    _lossReads[chatId] = read;
    untilReadsOver(
      read.whenComplete(() {
        _lossReads.remove(chatId);
        // None once the server stops: what they'd go by may be unread (S983).
        if (_lossReads.isEmpty && !agents.resyncing && !ReadsOver.stands) {
          _track(_inTurn(_restartsFirst));
        }
      }),
    );
  }

  /// Chat [chatId]'s read of its transcript for its terminal [lost], which
  /// hc lost: one that gives no answer, as one that failed, one that
  /// couldn't tell whether its turn was open, or one past
  /// [lossReadWithin], goes by what its record last heard instead
  /// ([AgentService.tellLossUnread]). One that answers later tells
  /// nothing more.
  Future<void> _readLoss(int chatId, String lost) async {
    final bound = Completer<void>();
    final timer = _timer(lossReadWithin, () {
      if (!bound.isCompleted) bound.complete();
    });
    try {
      await Future.any([list.readLoss(chatId), bound.future]);
    } on ReadsOver {
      // Its loss stands unread, for the next start to read (S983).
      rethrow;
    } on Object catch (error) {
      _log('auto resume: chat $chatId\'s transcript wasn\'t read: $error');
    } finally {
      timer.cancel();
    }
    if (_unreadLoss(chatId) == lost) await agents.tellLossUnread(chatId, lost);
  }

  /// Chat [chatId]'s terminal hc lost whose restart waits on a read of its
  /// transcript ([m.TerminalRec.lossUnread]), or null.
  String? _unreadLoss(int chatId) =>
      switch (agents.recordOf(chatId)?.latestTerminal) {
        final t? when !t.live && t.lossUnread => t.address,
        _ => null,
      };

  /// Chat [chatId]'s try didn't go in: unless what came meanwhile changed
  /// it, its interruption is as it was, tried again once something changes.
  /// A sleep of the computer's meanwhile stays left out of its 6 hours
  /// (S866).
  Future<void> _notTyped(
    int chatId,
    _Tried tried,
  ) => _inTurn(() => _takeBack(chatId, tried));

  Future<void> _takeBack(
    int chatId,
    _Tried tried,
  ) async {
    final now = _interruptionOf(chatId);
    if (now == null || !_same(now, tried.going)) return;
    final before = tried.before.copyWith(
      asleepMs: now.asleepMs,
      triedBeforeSleep: now.triedBeforeSleep,
    );
    // It still has the try it was owed, and one since a wake meanwhile.
    if (tried.first || now.asleepMs != tried.going.asleepMs) {
      _triesFirst.add(chatId);
    }
    await _keepRun(chatId, before, run: _runOf(chatId));
    await agents.setInterruption(chatId, before);
    _due.add(chatId);
  }

  /// Whether [a] and [b] tell the same: a chat's change copies its
  /// interruption, so neither is the other's object. How long the computer
  /// slept in it is no change of it (S866): whoever goes on with one goes on
  /// with that as it is by then.
  static bool _same(Interruption a, Interruption b) =>
      a.cause == b.cause &&
      a.since == b.since &&
      a.lastAt == b.lastAt &&
      a.attempt == b.attempt &&
      a.nextTryAt == b.nextTryAt &&
      a.resetsAt == b.resetsAt &&
      a.waitsForYouSince == b.waitsForYouSince &&
      a.checkId == b.checkId &&
      a.answeredAt == b.answeredAt &&
      a.switchingTo == b.switchingTo &&
      a.window == b.window &&
      a.waitsFor == b.waitsFor &&
      a.waitsOn == b.waitsOn &&
      a.goesOnAt == b.goesOnAt &&
      a.waitsWindow == b.waitsWindow &&
      a.model == b.model;

  /// Whether chat [chatId]'s [interruption], a lost connection's or
  /// capacity's, has had its 6 hours by [now], and the try that comes first
  /// ([_triesFirst]).
  bool _givesUp(int chatId, Interruption interruption, DateTime now) =>
      triedCauses.contains(interruption.cause) &&
      !_triesFirst.contains(chatId) &&
      !now.isBefore(_givesUpAt(interruption, now));

  /// When [interruption] has had its 6 hours, the time the computer slept
  /// in them aside (S866); one that says not when it stopped counts from
  /// [now].
  DateTime _givesUpAt(Interruption interruption, DateTime now) =>
      (interruption.since ?? now)
          .add(giveUpAfter)
          .add(Duration(milliseconds: interruption.asleepMs ?? 0));

  /// The wait after [interruption]'s failed try, by how many went in, those
  /// its waits leave out since the computer woke aside (S866), but for
  /// [missed] that never did.
  Duration _waitOf(Interruption interruption, {int missed = 0}) => _wait(
    math.max(
      0,
      (interruption.attempt ?? missed) -
          (interruption.triedBeforeSleep ?? 0) -
          missed,
    ),
  );

  /// The wait after a failed try once [attempt] tries went in.
  Duration _wait(int attempt) => tries[attempt.clamp(0, tries.length - 1)];

  /// The first time at or after [due] that is [apart] from every other
  /// chat's next try of [cause], chat [chatId]'s aside, and those of
  /// [moving], which move next (S394); a lost connection's or capacity's
  /// no later than its give-up, which then comes at its time.
  DateTime _slot(
    InterruptionCause? cause,
    int chatId,
    DateTime due, {
    Set<int> moving = const {},
  }) {
    final taken = [
      for (final chat in agents.chats.values)
        if (_interruptionOf(chat.id) case final other?
            when chat.id != chatId &&
                !moving.contains(chat.id) &&
                other.cause == cause &&
                other.nextTryAt != null)
          other.nextTryAt!,
    ]..sort();
    var at = due;
    for (final other in taken) {
      if (other.difference(at).abs() < apart) at = other.add(apart);
    }
    return at;
  }

  /// [interruption], chat [chatId]'s, as its lines and its row say it: when
  /// its agent resumes ([resumesAtOf]; S855), and the model whose own week its
  /// window or its wait's is, by the name that week goes by (S502); none for
  /// the others. A model not in its plan keeps the model it names (S506).
  Interruption _asSaid(int chatId, Interruption interruption) =>
      interruption.copyWith(
        resumesAt: resumesAtOf(interruption),
        model: interruption.cause == InterruptionCause.notInPlan
            ? interruption.model
            : interruption.window == UsageWindowKind.model ||
                  interruption.waitsWindow == UsageWindowKind.model
            ? agents.ownWeekOf(chatId)
            : null,
      );

  /// Keeps [interruption] as chat [chatId]'s, as its lines and its row say it
  /// ([_asSaid]), and times what comes next.
  Future<void> _keep(
    int chatId,
    Interruption kept, {
    bool lifts = false,
  }) async {
    final interruption = _asSaid(chatId, kept);
    // Its wait's line first, so its row's wait reads it as it changes, and
    // its run's (S244).
    await _waitLine(chatId, interruption);
    await _keepRun(chatId, interruption, run: _runOf(chatId), opens: lifts);
    await agents.setInterruption(chatId, interruption, lifts: lifts);
    _arm(chatId);
  }

  /// Keeps chat [chatId]'s run of tries of a lost connection or capacity
  /// as its interruption comes to be [next] (S244; agents.md, Auto resume,
  /// In the chat, once), where neither an action of Ruddr's nor its
  /// transcript decided it first:
  ///
  /// - **One that Ruddr tries,** of a lost connection or capacity, not
  ///   given up: the run that goes on counts its tries as its interruption
  ///   does, and when the latest went in. None starts here but one that
  ///   [opens]: your Resume past its 6 hours, and one kept from before
  ///   runs were. A failure starts its own as it's read ([_runFails]).
  /// - **Any other, or none:** the run that goes on ends, why [endsFor]
  ///   says, at [endsAt], else as [next] tells: 6 hours given up, from
  ///   then, or a usage limit or the login taking over, at the failure it
  ///   took over on (S346); with none, at the clock's time (rule 4).
  ///
  /// It keeps the run that stopped at [run], by its id, alone: one that
  /// ended, or another going on now, takes nothing of it.
  Future<void> _keepRun(
    int chatId,
    Interruption? next, {
    required DateTime? run,
    LostConnectionEnd? endsFor,
    DateTime? endsAt,
    bool opens = false,
  }) {
    final going = agents.lostConnectionOf(chatId);
    final kept = going != null && going.since == run ? going : null;
    final cause = next?.cause;
    if (next == null ||
        cause == null ||
        !triedCauses.contains(cause) ||
        next.waitsForYouSince != null) {
      if (kept == null) return Future<void>.value();
      final why =
          endsFor ??
          switch (cause) {
            _ when next?.waitsForYouSince != null => LostConnectionEnd.gaveUp,
            InterruptionCause.usageLimit => LostConnectionEnd.usageLimit,
            InterruptionCause.login => LostConnectionEnd.login,
            _ => LostConnectionEnd.unknown,
          };
      return agents.endLostConnection(
        chatId,
        why,
        run: kept.since,
        at: endsAt ?? next?.waitsForYouSince ?? next?.lastAt,
      );
    }
    final tries = next.attempt ?? 0;
    if (kept == null) {
      if (!opens || going != null) return Future<void>.value();
      return agents.keepLostConnection(
        ChatLostConnection(
          chatId: chatId,
          cause: cause,
          since: (next.since ?? _now()).toUtc(),
          tries: tries,
        ),
      );
    }
    if (kept.cause == cause && kept.tries == tries) {
      return Future<void>.value();
    }
    return agents.keepLostConnection(
      kept.copyWith(
        cause: cause,
        tries: tries,
        lastTryAt: tries > kept.tries ? _now().toUtc() : kept.lastTryAt,
      ),
    );
  }

  /// The run of tries chat [chatId]'s interruption is in now, by its id
  /// (S244): the one that goes on while it's that interruption's own,
  /// begun as it began ([_ownRun]); with none held, the one that goes on.
  DateTime? _runOf(int chatId) {
    final run = agents.lostConnectionOf(chatId);
    if (run == null) return null;
    final held = _interruptionOf(chatId);
    return held == null || _ownRun(held, run) ? run.since : null;
  }

  /// Chat [chatId]'s interruption as a failure now counts on from it
  /// (S244; rule 1): of a lost connection or capacity, its start and its
  /// tries go on only within its own run, while that goes on ([_ownRun]),
  /// never across one that ended, as an action of Ruddr's, your interrupt
  /// or a turn that got through ended it, whatever its record still holds
  /// until hc tells it that turn ended. One that waits for you waits on,
  /// and another cause's is as its record holds it.
  Interruption? _goingOn(int chatId) {
    final held = _interruptionOf(chatId);
    if (held == null ||
        held.waitsForYouSince != null ||
        !triedCauses.contains(held.cause)) {
      return held;
    }
    final run = agents.lostConnectionOf(chatId);
    return run != null && _ownRun(held, run) ? held : null;
  }

  /// Whether [run] is [interruption]'s own: begun as it began, at its
  /// first failure, as each starts the other ([_runFails], [_failed]).
  static bool _ownRun(Interruption interruption, ChatLostConnection run) =>
      interruption.since == run.since;

  /// Records what chat [chatId]'s usage limit's hold waits for, as its rules
  /// decided it (S221; the limits page's `#desk`): what it waits for, the
  /// subscription it names and the minute its agent resumes at
  /// ([Interruption.resumesAt]). A wait that stands already takes no other
  /// line (AgentService.limitWaits). A move at once waits for nothing, and
  /// neither does going on where it runs, whose wait's line, if it had one,
  /// says it goes on now.
  ///
  /// The limit's own line says the reset it's held to first, as its window
  /// may read a later one since (S855).
  Future<void> _waitLine(int chatId, Interruption next) async {
    if (next.cause != InterruptionCause.usageLimit) return;
    if (next.switchingTo == null && next.resetsAt != null) {
      await agents.limitResetMoves(chatId, resetsAt: next.resetsAt!);
    }
    final waitsFor = next.waitsFor;
    if (waitsFor == null) {
      if (next.switchingTo == null) {
        await agents.limitWaitMoves(chatId, resumesAt: next.resumesAt);
      }
      return;
    }
    await agents.limitWaits(
      chatId,
      waitsFor: waitsFor,
      waitsOn: next.waitsOn,
      resumesAt: next.resumesAt,
      window: next.waitsWindow,
      model: next.model,
    );
  }

  /// Clears chat [chatId]'s interruption, its run of tries that stopped at
  /// [run] ending [why] (S244), none for none, at [at], its turn's own
  /// time, else the clock's (S346), and settles its login's check once no
  /// chat waits on it.
  Future<void> _clear(
    int chatId, {
    required LostConnectionEnd why,
    required DateTime? run,
    DateTime? at,
  }) async {
    _unasked.remove(chatId);
    _timers.remove(chatId)?.cancel();
    _due.remove(chatId);
    _triesFirst.remove(chatId);
    _forced.remove(chatId);
    _resumed.remove(chatId);
    _answerInMove.remove(chatId);
    final chat = agents.chat(chatId);
    final checkId = _interruptionOf(chatId)?.checkId;
    await _keepRun(chatId, null, run: run, endsFor: why, endsAt: at);
    await agents.setInterruption(chatId, null);
    if (chat == null || checkId == null) return;
    await _handOn(_loginOf(chat), checkId);
  }

  /// Gives [login]'s check [checkId] to another chat it stopped, which
  /// holds it from now; with none, it settles.
  Future<void> _handOn(_Login login, int checkId) async {
    final waiting = _loginStopped(login);
    if (waiting.isEmpty) {
      try {
        await decisions?.settleServerCheck(checkId);
      } on Object catch (error) {
        _log('could not settle the login\'s check $checkId: $error');
      }
    } else {
      await _keep(
        waiting.first.chat.id!,
        waiting.first.interruption.copyWith(checkId: checkId),
      );
    }
  }

  /// Times chat [chatId]'s next try, or its give-up when that comes first.
  void _arm(int chatId) {
    _timers.remove(chatId)?.cancel();
    final interruption = _interruptionOf(chatId);
    final next = interruption?.nextTryAt;
    if (_closed || interruption == null || next == null) return;
    var at = next;
    if (triedCauses.contains(interruption.cause) &&
        !_triesFirst.contains(chatId)) {
      final giveUp = _givesUpAt(interruption, next);
      if (giveUp.isBefore(at)) at = giveUp;
    }
    final after = at.difference(_now().toUtc());
    _timers[chatId] = _timerAt(after.isNegative ? Duration.zero : after, () {
      _timers.remove(chatId);
      _track(_tryDue(chatId));
    });
  }

  /// Looks at each login's file while it stops its chats, or while a
  /// check a read of its status opened waits (S371).
  void _watchLogins() {
    final waiting = {
      for (final chat in agents.chats.values)
        if (_interruptionOf(chat.id) case final interruption?
            when interruption.cause == InterruptionCause.login &&
                interruption.nextTryAt == null)
          _loginOf(chat),
      ..._readAhead,
    };
    if (waiting.isEmpty || _closed) {
      _loginTimer?.cancel();
      _loginTimer = null;
      return;
    }
    for (final login in waiting) {
      _loginSeen.putIfAbsent(login, () => _loginFileAt(login));
    }
    // Tracked, so a close waits for a look whose read is under way.
    _loginTimer ??= _timer(loginEvery, () {
      _loginTimer = null;
      _track(_lookAtLogins(waiting));
    });
  }

  Future<void> _lookAtLogins(Set<_Login> logins) async {
    final byLogin = _chatsByLogin();
    for (final login in logins) {
      final chats = byLogin[login];
      // A login whose status is read, and no chat runs on any more, is
      // looked at no more, whether its file changed or not (S371).
      if (_readsStatus(login.vendor) && chats == null) {
        _readAhead.remove(login);
        continue;
      }
      final at = _loginFileAt(login);
      if (at == null || at == _loginSeen[login]) continue;
      // Where its status is read, that read decides, as it does ahead of
      // time (S371): a new login settles its checks, and its chats go on.
      if (chats != null && _readsStatus(login.vendor)) {
        final works = await _readLogin(login, chats);
        if (_closed) return;
        if (works == null) continue;
        _loginSeen[login] = at;
        if (!works) {
          _log('${_nameOf(login)}\'s login file changed, and it still refuses');
        }
        continue;
      }
      // Where its program reads its login, only its word that the change
      // logged it in tries its chats ([loginStatus]).
      final works = await _loginReads(login);
      if (_closed) return;
      if (works == null) continue;
      _loginSeen[login] = at;
      if (!works) {
        _log('${_nameOf(login)}\'s login file changed, and it still refuses');
        continue;
      }
      await _inTurn(() => _loginWorks(login));
    }
    _watchLogins();
  }

  /// Whether [login] works now, as its program reads it ([loginStatus]):
  /// true where it reads none, as its file's change says it may; null
  /// where its read failed, logged.
  Future<bool?> _loginReads(_Login login) async {
    try {
      return (await loginStatus?.call(
            login.vendor,
            file: _fileOf(login),
          ))?.loggedIn ??
          true;
    } on AccountException catch (error) {
      _log('${_nameOf(login)}\'s login couldn\'t be read: ${error.message}');
      return null;
    }
  }

  /// [login]'s name in a log line: its vendor's, with its subscription's
  /// id for one other than Main.
  static String _nameOf(_Login login) => switch (login.subscription) {
    final id? => '${login.vendor.name} (subscription $id)',
    null => login.vendor.name,
  };

  /// When [login]'s file was last written: a subscription's own, else its
  /// vendor's ([loginFiles]); null for none, as a token's, which no file
  /// holds.
  DateTime? _loginFileAt(_Login login) {
    final path = login.subscription == null
        ? loginFiles[login.vendor]
        : _fileOf(login);
    if (path == null) return null;
    try {
      final file = File(path);
      return file.existsSync() ? file.lastModifiedSync() : null;
    } on FileSystemException {
      return null;
    }
  }
}

/// Whether [chat]'s interruption goes as it is (AutoResume): you paused
/// or archived it, Pause all holds it, its session starts fresh, or it
/// was deleted. A relaunch's pause isn't yours: it waits for its agent;
/// nor is the end of the process a switch of subscriptions (S204) ended
/// for its restart, whose new one hc refused: its next try launches it;
/// nor a restart's pause, or Pause all's hold on what was coming back, which
/// keep it ([keptThroughPause]).
bool dropsInterruption(AgentService agents, Chat chat) {
  final state = agents.rowOf(chat.id!) ?? const m.AgentColumns();
  final record = agents.recordOf(chat.id!);
  final restarts =
      record?.interruption?.switchingTo != null &&
      record?.stand is m.Interrupted;
  return ((state.pausing || state.pausedAt != null) &&
          !state.relaunching &&
          !restarts &&
          !keptThroughPause(agents, chat.id!)) ||
      (state.inPauseAll && !keptThroughPause(agents, chat.id!)) ||
      state.archivedAt != null ||
      state.freshing ||
      chat.deletedAt != null;
}

/// Whether chat [chatId]'s interruption is one a restart's pause kept
/// (S233; startup/p2 A): its agent paused with it open, as no other pause
/// keeps one but Pause all's hold on it (S696), or its try resuming it from
/// there, its row paused till that launch is in, or Pause all waiting for
/// that launch to stop it. Its run of tries goes on with it (S244).
bool keptThroughPause(AgentService agents, int chatId) {
  final record = agents.recordOf(chatId);
  return record != null &&
      record.openInterruption != null &&
      switch (record.stand) {
        m.Paused() || m.Moving(from: m.Paused()) => true,
        m.Pausing() => record.openPause!.onItsWay,
        _ => false,
      };
}

/// Whether chat [chatId]'s live items leave [item] out, its run of tries'
/// line standing for it (S244; agents.md, Auto resume, In the chat, once),
/// as its pages do ([standsFor]): the agent's error of a lost connection
/// or capacity, which AutoResume makes a run's, unless its chat drops it
/// or waits for you past its 6 hours; Ruddr's resume while a run goes on.
bool heldForLostConnection(AgentService agents, int chatId, ChatItem item) {
  if (triedCauses.contains(item.failureCause)) {
    final chat = agents.chat(chatId);
    return chat != null &&
        !dropsInterruption(agents, chat) &&
        agents.recordOf(chatId)?.interruption?.waitsForYouSince == null;
  }
  return item.ruddrResume == true && agents.lostConnectionOf(chatId) != null;
}

/// Whether chat [chatId]'s live items leave [item] out, a line of
/// Ruddr's standing for it as its pages have it: the agent's own error of
/// a usage limit that a limit's line does ([AgentService
/// .limitsStandForItem]; S855), or is about to, in its place under its id
/// (S204, S549: never drawn as the agent's words, in its chat or its
/// thread, before that line comes); or what a run of tries' line stands
/// for ([heldForLostConnection]). None is about to for a chat that drops its
/// interruption, or a turn nobody asked anything in, [unasked]: its agent's
/// own words tell that limit, as they come and in its pages.
bool heldFromLive(
  AgentService agents,
  int chatId,
  ChatItem item, {
  required bool unasked,
}) {
  if (item.failureCause != InterruptionCause.usageLimit) {
    return heldForLostConnection(agents, chatId, item);
  }
  if (agents.limitsStandForItem(chatId, item)) return true;
  final chat = agents.chat(chatId);
  return chat != null && !unasked && !dropsInterruption(agents, chat);
}

/// Which limit a usage limit's evidence is of, read while one holds its
/// chat (AutoResume._evidenceOf).
enum _Evidence {
  /// The limit held.
  held,

  /// An earlier limit of the chat's, read again.
  earlier,

  /// A later turn's or command's limit.
  newer,
}

/// A login whose refusal stops chats (S318, S319, S371): its [vendor]'s
/// own, Main's, with no subscription; or a [subscription]'s, by its id,
/// its login file for an agent whose subscriptions are login files, as
/// Grok's, its token for one whose are tokens, as Claude's. Each one's
/// checks and recovery are its own, and try its own chats alone.
typedef _Login = ({AgentKind vendor, int? subscription});
