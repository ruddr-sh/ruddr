import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../kept_then_told.dart';
import '../machine/late_start.dart';
import '../refusals.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../team/team_service.dart';
import '../tells_in_order.dart';
import '../word_list.dart';
import 'chat_list.dart';
import 'compactions.dart';
import 'pause_steps.dart';

/// Pauses one agent (SPEC §21): its terminal ends, its session stays on its
/// chat, and resuming relaunches it with that session. A coordinator's
/// pause takes its members. After a week without a turn, a chat's agents
/// pause on their own, unless one is blocked on you.
///
/// Each pause is its agent's record's (S156, S168): Pausing, with its
/// cause, its goal, its steps and its attempt, which its rules take
/// through
///
/// 1. the end of the step it's on (S699; handbrake/p1 A), the command it
///    runs or the message it writes, a minute after the pull at the latest
///    ([stopWithin]): it stops there, and goes on from there as it's back. A
///    rename's and an archive's wait for its turn's end and nothing to wait
///    (Resting); Pause now interrupts the turn instead, as does Pause now
///    joining a pause that waits;
/// 2. at rest, its compaction, when its context is over the idle rule's
///    threshold and its chat's switch leaves it on: the weekly pause's, and
///    Pause all's when it's asked to compact large contexts first (S708;
///    handbrake/p2 C), which stops the turn its step was in for it. It's its
///    record's compaction, which takes the asks the pause met, until its one
///    end, done or not seen (compaction.md, One path). No other pause
///    compacts: an agent resumed after more than an hour does, before its
///    first turn ([Compactor.comesBackLarge]);
/// 3. its mark, from which nothing is typed: a message typed before it
///    sends the pause back to 1;
/// 4. its terminal's end, which pauses the chat.
///
/// One deadline holds for every agent of a pull, kept in their records
/// ([m.PauseRec.by]), and one timer here, for the first of them: a restart
/// finds it as it stood.
///
/// Before the agent reports a session, the pause waits for one for
/// [sessionWithin]; an agent with none by then ends. This asks the moves
/// and waits on the records; it keeps nothing of its own, so a restart
/// finds each pause where its record stood.
///
/// Pause all (S95; shell.md, A handbrake, not a button) pauses every
/// running agent so, all at once, and Resume all, or its Cancel, brings
/// back what it holds. So does the machine's restart (S700; startup.md, The
/// agents after a restart), told by its boot and never by the server's own
/// start ([LateStart.restartedAt]), unless you turned that off
/// ([setResumesAfterRestart]).
final class Pauses {
  Pauses({
    required this.agents,
    required this.list,
    required this.compactor,
    required this.team,
    this.restart,
    this.sessionWithin = const Duration(minutes: 1),
    this.stopWithin = const Duration(minutes: 1),
    this.cutReadWithin = const Duration(seconds: 10),
    this.autoAfter = const Duration(days: 7),
    this.autoEvery = const Duration(hours: 1),
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? logLine,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _logLine = logLine ?? ((_) {}) {
    // A record's pause waits as long as this says for its session, and
    // compacts its agent over the idle rule's threshold (step 2).
    agents.pausesWait(session: sessionWithin);
    final steps = PauseSteps(agents: agents, list: list);
    agents
      ..pauseCompacts = compactor.isLarge
      ..untilStepOver = steps.untilOver
      ..untilCuttable = steps.untilCuttable;
  }

  final AgentService agents;
  final ChatList list;
  final Compactor compactor;
  final TeamService team;

  /// The server's record of the machine's boots, which tells its restart
  /// (S700); with none, no restart lifts a Pause all.
  final LateStart? restart;

  /// How long after its terminal started an agent may report its session.
  final Duration sessionWithin;

  /// How long after its pull an agent stops at the latest (S699).
  final Duration stopWithin;

  /// How long Resume all waits, at most, to be told whether a turn its pause
  /// cut had ended by itself (S852; [_untilCutRead]).
  final Duration cutReadWithin;

  /// How long without a turn before a chat's agents pause on their own.
  final Duration autoAfter;

  /// How often the server looks for agents to pause on their own.
  final Duration autoEvery;

  final DateTime Function() _now;
  final Timer Function(Duration duration, void Function() callback) _timer;
  final void Function(String message) _logLine;

  Timer? _auto;
  var _closed = false;

  /// The timer of the first minute that ends (S699; [m.PauseRec.by]), when
  /// it does, and the last one that did.
  Timer? _cut;
  DateTime? _cutAt;
  DateTime? _cutLast;

  /// The chats Resume all brings back (S699), those back already too, until
  /// all are; empty then.
  var _returning = const <int>[];

  /// Those of [_returning] that came back.
  final _cameBack = <int>{};

  /// Those of [_returning] that Pause all holds, let go of one after the
  /// other now: they're told as coming back before the first is (S771).
  final _lettingGo = <int>{};

  /// Pause all's pull while its records are still to hear it (S771): whom it
  /// takes, by when they stop, and whether it compacts first.
  ({List<int> takes, DateTime by, bool compactsFirst})? _pull;

  /// Completes once each record heard the last pull: a Cancel right after it
  /// lets go of all it took (S771).
  var _pulled = Future<void>.value();

  /// Whether the records are squared with hc ([AgentService.ready]), so that
  /// whom Pause all holds, and whom it would take, can be told.
  var _whole = false;

  /// When the machine restarted, which [watchAll] tells while [_returning]
  /// holds what that brought back (S700); null once you pulled Pause all
  /// since ([_restartOver]).
  DateTime? _restartedAt;

  /// Your switch, whether a restart of the machine lifts a Pause all (S700),
  /// read once ([_choiceRead]), and its writes, one after another.
  var _resumesAfterRestart = true;
  late final Future<void> _choiceRead = _readChoice();
  final _choices = Serial('pause choice');

  /// What [watchAll] told last, and each change of it.
  var _told = PauseAllTold(returning: const [], compactFirst: false);
  final _tells = TellsInOrder<PauseAllTold>();

  /// Each move of Pause all's hold on the language servers (S161), the
  /// chats' own ([AgentService.pauseAllMoves]): true as it holds the first,
  /// false as the last is let go. They stop for it, and none starts until
  /// it ends.
  Stream<bool> get allMoves => agents.pauseAllMoves;

  /// Every record's move ([AgentService.moved]): a weekly pause a turn
  /// called off calls off its team's.
  StreamSubscription<AgentMovedEvent>? _moved;

  /// Every record that goes ([AgentService.recordsGone]), a deleted chat's,
  /// which leaves whom Pause all holds and would take (S771).
  StreamSubscription<int>? _gone;

  /// Resumes each paused chat that holds a message that wakes it, and
  /// looks for agents to pause on their own now and every [autoEvery],
  /// once the server's state is whole ([AgentService.ready], S216): the
  /// records squared with hc's first snapshot. The choices a resume runs on
  /// are its launch's to wait for (S987). Each pause a restart cut short goes
  /// on as its record stood (S156, After a restart), and one Pause all holds
  /// stays paused, whatever waits for it (S696), but for the machine's restart,
  /// which lifts it ([_liftForRestart]).
  Future<void> start() async {
    if (_closed) return;
    _moved = agents.followWhole(agents.moved, _onMoved);
    _gone = agents.followWhole(agents.recordsGone, (_) => _readReturning());
    try {
      await _choiceRead;
      await agents.ready;
    } on AgentException catch (error) {
      _logLine('could not look at the paused chats: ${error.message}');
      return;
    }
    if (_closed) return;
    _auto = Timer.periodic(autoEvery, (_) => _autoPause());
    // The minute of each pull under way ends as it was to, and what Resume
    // all let go of still comes back (S699), one whose launch the server's
    // stop, or the machine's, cut short among it (S700): that one went again
    // as the records were squared with hc, and may have its terminal by now
    // (S761). The first word of whom it holds names whom it brings back too,
    // with nothing awaited between (S771).
    _armCut();
    _whole = true;
    final letGo = _chatsWhere(_returns);
    if (restart?.restartedAt case final restartedAt?) {
      await _liftForRestart(restartedAt, letGo: letGo);
      if (_closed) return;
    } else {
      _bringBack(letGo);
    }
    for (final chat in agents.chats.values.toList()) {
      final chatId = chat.id!;
      // One on its way back waits for its turn there, a member for its
      // coordinator, whatever message waits for it. One that couldn't come
      // back is tried again by a new word alone (S770).
      if (agents.recordOf(chatId)?.stand is m.Paused &&
          !agents.heldByAll(chatId) &&
          !agents.endedComingBack(chatId) &&
          !_returning.contains(chatId) &&
          agents.wakingHeld(chatId)) {
        unawaited(
          _logged(chatId, agents.resume(chatId, why: m.ResumeCause.restart)),
        );
      }
    }
    _autoPause();
  }

  Future<void> close() async {
    _closed = true;
    _auto?.cancel();
    _cut?.cancel();
    await _moved?.cancel();
    await _gone?.cancel();
    await _tells.close();
  }

  /// Lifts a Pause all that stands once the machine has restarted, at
  /// [restartedAt] (S700; handbrake/p3 A), as Resume all lifts it: one the
  /// restart cut while it still paused is held by now too. Those of [letGo],
  /// on their way back as it restarted, come back with them, and those back
  /// since are told among them, however fast each came (S761). With your
  /// switch off, what it holds waits for Resume all. A server that stops
  /// before each is back finds the restart again as it starts.
  Future<void> _liftForRestart(
    DateTime restartedAt, {
    required List<int> letGo,
  }) async {
    final lifts = _resumesAfterRestart && agents.pauseAllStands;
    if (!lifts && letGo.isEmpty) {
      _tell();
      return _restartOver();
    }
    _restartedAt = restartedAt;
    final back = _chatsWhere((record) => record.backLetGoSince(restartedAt));
    if (!lifts) return _bringBack(letGo, back: back, afterStart: true);
    _logLine('this machine restarted at $restartedAt: Pause all is lifted');
    await _lift(letGo: letGo, back: back, afterStart: true);
  }

  /// Whether [record]'s chat was let go of and isn't back yet.
  static bool _returns(m.AgentRecord record) =>
      record.comingBack || record.movesLetGo;

  /// The chats whose record [holds].
  List<int> _chatsWhere(bool Function(m.AgentRecord record) holds) => [
    for (final chat in agents.chats.values)
      if (agents.recordOf(chat.id!) case final record? when holds(record))
        chat.id!,
  ];

  /// The machine's restart brings nobody back, or you pulled Pause all since
  /// (S700): no later start goes by it.
  Future<void> _restartOver() async {
    _restartedAt = null;
    await restart?.restartOver();
  }

  /// What Pause all's sheet reads beside the chats' rows (S699; §21), now,
  /// then at each change: whom Pause all holds, or would take (S771), by when
  /// its last agent stops, while it pauses, the chats brought back, until all
  /// are, with when the machine restarted where that brought them, and your
  /// switch (S700).
  Stream<PauseAllTold> watchAll() => keptThenTold(
    before: () => _choiceRead,
    snapshot: () => _told,
    told: [_tells.stream],
  );

  /// Your switch (S700; shell.md, A handbrake, not a button): whether a
  /// Pause all that stands is lifted once the machine has restarted. It
  /// holds for the one that stands and for each after it, and [watchAll]
  /// tells it.
  Future<void> setResumesAfterRestart(bool on) async {
    await _choiceRead;
    await _choices.run(() async {
      await agents.withSession((session) async {
        final kept = await PauseAllChoice.db.findFirstRow(session);
        if (kept == null) {
          await PauseAllChoice.db.insertRow(
            session,
            PauseAllChoice(resumesAfterRestart: on),
          );
        } else {
          await PauseAllChoice.db.updateRow(
            session,
            kept.copyWith(resumesAfterRestart: on),
          );
        }
      });
      _resumesAfterRestart = on;
      _tell();
    });
  }

  /// Reads your switch as it's kept: on while you haven't turned it.
  Future<void> _readChoice() async {
    final kept = await agents.withSession(
      (session) => PauseAllChoice.db.findFirstRow(session),
    );
    _resumesAfterRestart = kept?.resumesAfterRestart ?? true;
    _tell();
  }

  void _tell() {
    final holds = !_whole
        ? null
        : [
            for (final chatId in agents.chats.keys)
              if (_holds(chatId)) chatId,
          ];
    final now = PauseAllTold(
      holds: holds,
      // Nobody asks while it holds any. As it brings them back, you may: an
      // agent whose terminal joined runs on its row, and is on its way here
      // until it reports.
      takes: holds == null
          ? null
          : holds.isEmpty
          ? _chatsWhere(_takes)
          : const [],
      stopsBy: _stopsBy(),
      returning: _returning,
      compactFirst: _compactsFirst(),
      restartedAt: _returning.isEmpty ? null : _restartedAt,
      resumesAfterRestart: _resumesAfterRestart,
    );
    if (now.stopsBy == _told.stopsBy &&
        now.compactFirst == _told.compactFirst &&
        now.restartedAt == _told.restartedAt &&
        now.resumesAfterRestart == _told.resumesAfterRestart &&
        _sameChats(now.holds, _told.holds) &&
        _sameChats(now.takes, _told.takes) &&
        _sameChats(now.returning, _told.returning)) {
      return;
    }
    _told = now;
    if (!_tells.isClosed) _tells.add(now);
  }

  static bool _sameChats(List<int>? these, List<int>? those) =>
      these?.length == those?.length && (these?.every(those!.contains) ?? true);

  /// Whether Pause all, pulled now, takes [record]'s agent: one that runs, is
  /// on its way or would come back by itself ([m.AgentRecord.goesOn]; S696),
  /// an archived chat's left to its archive.
  static bool _takes(m.AgentRecord record) =>
      record.goesOn && !record.archived && !record.deleted;

  /// Whether Pause all holds chat [chatId] (S771): from its pull, before its
  /// record heard it, until it's let go, before its record hears that. One
  /// deleted has no record, and leaves it at once.
  bool _holds(int chatId) {
    final record = agents.recordOf(chatId);
    if (record == null) return false;
    return (_pull?.takes.contains(chatId) ?? false) ||
        (!_lettingGo.contains(chatId) && AgentService.inPauseAll(record));
  }

  /// Whether the Pause all that stands was pulled with Compact large contexts
  /// first (S708), as each record it holds keeps it.
  bool _compactsFirst() =>
      (_pull?.compactsFirst ?? false) ||
      agents.chats.values.any(
        (chat) =>
            (agents.recordOf(chat.id!)?.pauses.lastOrNull?.compactsFirst ??
                false) &&
            (agents.rowOf(chat.id!)?.inPauseAll ?? false),
      );

  /// By when the last agent Pause all pauses stops: null once all have, and
  /// while one may compact first, whose end nobody knows (S708).
  DateTime? _stopsBy() {
    DateTime? last;
    for (final chat in agents.chats.values) {
      final pause = agents.recordOf(chat.id!)?.openPause;
      final by = pause?.by;
      if (by == null || !(agents.rowOf(chat.id!)?.inPauseAll ?? false)) {
        continue;
      }
      if (pause!.compactsFirst && pause.hurriedAt == null) return null;
      if (last == null || by.isAfter(last)) last = by;
    }
    // As it's pulled, no record has it yet.
    if (_pull case final pull? when last == null && !pull.compactsFirst) {
      last = pull.by;
    }
    return last?.toUtc();
  }

  /// Sets the one timer for the first minute that ends (S699): as it does,
  /// each agent still at its step is told, and its record cuts it there.
  void _armCut() {
    if (_closed) return;
    DateTime? first;
    for (final chat in agents.chats.values) {
      final pause = agents.recordOf(chat.id!)?.openPause;
      final by = pause == null || pause.marked ? null : pause.by;
      if (by == null || !(_cutLast?.isBefore(by) ?? true)) continue;
      if (first == null || by.isBefore(first)) first = by;
    }
    if (first == _cutAt && _cut != null) return;
    _cut?.cancel();
    _cutAt = first;
    if (first == null) {
      _cut = null;
      return;
    }
    final left = first.difference(_now());
    final by = first;
    _cut = _timer(left.isNegative ? Duration.zero : left, () {
      _cut = null;
      _cutLast = by;
      for (final chat in agents.chats.values.toList()) {
        final pause = agents.recordOf(chat.id!)?.openPause;
        if (pause == null || pause.marked) continue;
        if (pause.by case final its? when !its.isAfter(by)) {
          unawaited(_ask(chat.id!, m.PauseDue(by)));
        }
      }
      _armCut();
    });
  }

  /// Brings back [chatIds], which Resume all let go of, a coordinator before
  /// its members (S161), and tells [watchAll] of them until each is back or
  /// can't be (S699). [also] come back with them, untold; [back] are back
  /// already, told and left as they are (S761). [afterStart] is
  /// [_resumeInOrder]'s.
  void _bringBack(
    List<int> chatIds, {
    List<int> also = const [],
    List<int> back = const [],
    bool afterStart = false,
  }) {
    _returning = List.unmodifiable({..._returning, ...back, ...chatIds});
    _readReturning();
    unawaited(
      _resumeInOrder(
        [...chatIds, ...also],
        m.ResumeCause.all,
        afterStart: afterStart,
        // The pauses it let go of: a newer Pause all's it never takes.
        takes: (record) => switch (record.stand) {
          m.Paused(cause: m.PauseCause.pauseAll) =>
            record.donePause?.letGo ?? false,
          m.Interrupted() => true,
          _ => false,
        },
      ),
    );
  }

  /// Reads whom [_returning] waits for still: a chat you paused, archived or
  /// deleted since leaves it, and it's empty once each is back, or stays
  /// paused as it couldn't come back.
  void _readReturning() {
    if (_returning.isNotEmpty) {
      final still = <int>[];
      var waits = false;
      for (final chatId in _returning) {
        final record = agents.recordOf(chatId);
        if (record == null || record.deleted || record.archived) continue;
        // Pulled again since; or at rest with nothing to come back to, which
        // Resume all starts not (S783).
        if (_pull?.takes.contains(chatId) ?? false) continue;
        if (record.asleep) continue;
        if (_lettingGo.contains(chatId)) {
          still.add(chatId);
          waits = true;
          continue;
        }
        final stand = record.stand;
        final pause = record.openPause;
        // Paused again, by its pause or once it was back.
        if ((pause != null && pause.goal != m.PauseGoal.resume) ||
            record.heldByAll ||
            (stand is m.Paused && _cameBack.contains(chatId))) {
          continue;
        }
        still.add(chatId);
        if (_cameBack.contains(chatId)) continue;
        if (pause != null || record.comingBack || stand is m.Moving) {
          waits = true;
        } else if (stand is! m.Paused && stand is! m.Ended) {
          _cameBack.add(chatId);
        }
      }
      _returning = waits ? List.unmodifiable(still) : const [];
      if (_returning.isEmpty) _cameBack.clear();
    }
    _tell();
  }

  /// Pause all (S95; §21; shell.md, A handbrake, not a button): each
  /// agent's record that runs, is on its way or would come back by itself
  /// ([m.AgentRecord.goesOn]; S696) pauses for it, all at once, a
  /// coordinator beside its members rather than after them, one blocked on
  /// you once you answer (rule 3). With [now], each interrupts its turn,
  /// and joins a pause that waits. With [compactFirst], each over the
  /// threshold compacts once its step is over, then stops, however long that
  /// takes, until Pause now (S708; handbrake/p2 C); without, none does.
  /// Completes once each pause is under way.
  /// It stands from its pull until Resume all's, or until the last it
  /// holds is let go ([AgentService.pauseAllStands]): what you didn't start
  /// or resume yourself waits meanwhile.
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) {
    final pulled = _pullAll(now: now, compactsFirst: compactFirst && !now);
    _pulled = pulled.then((_) {}, onError: (_) {});
    return pulled;
  }

  Future<void> _pullAll({
    required bool now,
    required bool compactsFirst,
  }) async {
    await agents.untilRead();
    // Yours now, which no restart from before it lifts (S700).
    await _restartOver();
    final by = _now().add(stopWithin);
    // Told whole before the first record hears it (S771).
    final takes = _chatsWhere(_takes);
    final pull = takes.isEmpty
        ? null
        : (takes: takes, by: by, compactsFirst: compactsFirst);
    _pull = pull;
    _lettingGo.clear();
    _readReturning();
    await agents.pullingAll(
      holds: true,
      () => Future.wait([
        // One whose move is still under way too (S776): its record says in
        // its turn whether it goes on.
        for (final chatId in agents.chats.keys)
          if (agents.isMoving(chatId) ||
              (agents.recordOf(chatId)?.goesOn ?? false))
            _ask(
              chatId,
              _pauseOf(
                chatId,
                m.PauseCause.pauseAll,
                now: now,
                by: by,
                compactsFirst: compactsFirst,
              ),
            ),
      ]),
    );
    if (!identical(_pull, pull)) return;
    _pull = null;
    _readReturning();
  }

  /// Stops every agent for a Ruddr that's gone (A539; platform.md, *macOS*):
  /// as Pause all pauses them, each with its session, so that Resume all
  /// brings them back once Ruddr is: one that waits for your answer is paused
  /// with the rest, at the pull's minute ([stopWithin]). [within], past that
  /// minute, is for a pause that doesn't come through, as while hc doesn't
  /// answer: that agent's terminal is ended where it stands, its chat ended
  /// and not held, so that a message brings it back and Resume all doesn't.
  /// Completes once none runs, or was asked to end.
  Future<void> stopAll({Duration within = const Duration(minutes: 2)}) async {
    await pauseAll();
    List<int> running() => [
      for (final chat in agents.chats.values)
        if (_runs(chat.id!)) chat.id!,
    ];
    final until = _now().add(within);
    while (running().isNotEmpty && _now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await Future.wait([
      for (final chatId in running())
        if (agents.agentOf(chatId) case final agent?)
          _logged(chatId, agents.stop(agent.id)),
    ]);
  }

  /// A pause of chat [chatId] for [why], its session waited for until
  /// [sessionWithin] after its terminal started, by the pauses' clock, as
  /// before (§21), and its agent stopped by [by], its pull's one deadline
  /// (S699): none for one that waits for its turn's end.
  m.Pause _pauseOf(
    int chatId,
    m.PauseCause why, {
    required bool now,
    DateTime? by,
    bool compactsFirst = false,
  }) {
    final started = agents.startedAt(chatId) ?? _now();
    return m.Pause(
      why: why,
      now: now,
      by: by,
      compactsFirst: compactsFirst,
      sessionLeft: started.add(sessionWithin).difference(_now()),
    );
  }

  /// Pauses the running agents of [chatIds] (S129: a project's rename),
  /// all at once, each as [pause] pauses one, for the rename, after its
  /// turn's end, or with [now] at once, its turn interrupted as Pause now
  /// interrupts it, and completes once each is paused. Returns each of
  /// [chatIds] that's paused then and wasn't before: those it paused, and
  /// a member its coordinator's pause paused with it, as one whose launch
  /// hc answered only meanwhile. Pause all holds none of them: Resume all
  /// leaves them, and a restart finishes a pause under way.
  ///
  /// Throws [AgentException]: `blocked` while one of them is blocked, as
  /// [blockOf] names it, nothing paused; `stopped`, naming each, when one
  /// didn't pause, as one that reported no session, or ended, once the
  /// others' pauses ended and those it paused resumed ([resumeEach]).
  Future<List<int>> pauseEach(
    Iterable<int> chatIds, {
    bool now = false,
  }) async {
    await agents.untilRead();
    final asked = chatIds.toList();
    final pausedBefore = {
      for (final chatId in asked)
        if (agents.recordOf(chatId)?.stand is m.Paused) chatId,
    };
    final running = [
      for (final chatId in asked)
        if (_runs(chatId)) chatId,
    ];
    refuseBlocked(running);
    final errors = <int, String>{};
    // A member first: its coordinator's own pause, asked with it, waits
    // for it.
    final members = [
      for (final chatId in running)
        if (running.contains(agents.chat(chatId)?.coordinatorChatId)) chatId,
    ];
    await Future.wait([
      for (final chatId in members)
        _ask(chatId, _pauseOf(chatId, m.PauseCause.rename, now: now)),
    ]);
    await Future.wait([
      for (final chatId in running)
        pause(chatId, now: now, why: m.PauseCause.rename).catchError((
          Object error,
        ) {
          errors[chatId] = error is AgentException ? error.message : '$error';
        }),
    ]);
    final paused = [
      for (final chatId in asked)
        if (!pausedBefore.contains(chatId) &&
            agents.recordOf(chatId)?.stand is m.Paused)
          chatId,
    ];
    final failed = [
      for (final chatId in running)
        if (!paused.contains(chatId)) chatId,
    ];
    if (failed.isEmpty) return paused;
    await resumeEach(paused);
    throw refusal(
      AgentErrorKind.stopped,
      [
        for (final chatId in failed)
          'chat $chatId didn\'t pause'
              '${errors[chatId] == null ? '' : ': ${errors[chatId]}'}',
      ].join(' · '),
      says: 'Nothing changed, as ${namesOf(failed)} didn\'t pause. Try again.',
    );
  }

  /// Resumes each of [chatIds] that's paused, once its pause has ended,
  /// for the rename that paused it (S129), as [AgentService.resume] does,
  /// with its session in its folder, a coordinator before its members.
  /// Completes once each resume ended, with each chat that didn't resume
  /// and why: one that can't is logged, and stays paused.
  Future<Map<int, String>> resumeEach(List<int> chatIds) =>
      _resumeInOrder(chatIds, m.ResumeCause.rename);

  /// Resumes each of [chatIds] for [why], once its pause has ended, a
  /// coordinator before its members, as [resumeEach] does, and those of a
  /// team yet to start one after the other, their coordinator among
  /// [chatIds] or not. [afterStart], as the server
  /// starts, each waits for what its last terminal ended to be read, which
  /// it's told as it's back (S683): the reads begin as this does, and end
  /// within their own bound (AutoResume.lossReadWithin). One hc lost, as
  /// with this PC, waits for it whenever it's resumed: that read alone tells
  /// whether it has anything to come back to (S783); and so does one whose
  /// turn its pause cut (S852). Resume all's
  /// answers the pull it began under, whichever of them it's at (S776).
  Future<Map<int, String>> _resumeInOrder(
    List<int> chatIds,
    m.ResumeCause why, {
    bool Function(m.AgentRecord record) takes = _isPaused,
    bool afterStart = false,
  }) async {
    final failed = <int, String>{};
    final pull = agents.pullOfAll;
    Future<void> back(int chatId) async {
      if (!afterStart) {
        await agents.until(chatId, (record) => record.stand is! m.Pausing);
        await _untilCutRead(chatId);
      }
      final record = await agents.until(
        chatId,
        (record) =>
            record.stand is! m.Pausing &&
            !_unread(record, afterStart: afterStart),
      );
      if (record == null) return;
      final moves = record.movesLetGo;
      if (!moves && !takes(record)) return;
      try {
        if (moves) {
          await agents.untilBack(chatId);
        } else {
          await agents.resume(chatId, why: why, pull: pull);
        }
      } on Object catch (error) {
        // Pause all was pulled again since (S776): that pull has it, or the
        // Resume all after it.
        if (why == m.ResumeCause.all && pull != agents.pullOfAll) return;
        // Ruddr's own resume, as a rename's: it waits for Resume all.
        if (agents.rowOf(chatId)?.inPauseAll ?? false) return;
        _logLine('could not resume chat $chatId: $error');
        // Resume all's, let go of already: it stays paused, on its way no
        // longer (S699).
        if (agents.recordOf(chatId)?.comingBack ?? false) {
          await _ask(chatId, const m.NotBack());
        }
        failed[chatId] = error is AgentException ? error.message : '$error';
      }
    }

    // Those that ran come back together; those yet to start, which Pause all
    // held, one after the other, in the order they were asked (S696).
    Future<void> allBack(Iterable<int> chatIds) async {
      final ran = <int>[], toStart = <int>[];
      for (final chatId in chatIds) {
        final had = agents.recordOf(chatId)?.hadTerminal ?? false;
        (had ? ran : toStart).add(chatId);
      }
      toStart.sort();
      await Future.wait([
        ...ran.map(back),
        Future.forEach(toStart, back),
      ]);
    }

    final teams = <int?, List<int>>{};
    for (final chatId in chatIds) {
      (teams[agents.chat(chatId)?.coordinatorChatId] ??= []).add(chatId);
    }
    final leads = teams.remove(null) ?? const [];
    await Future.wait([
      for (final lead in leads)
        back(lead).then((_) => allBack(teams[lead] ?? const [])),
      // Their coordinator doesn't come back with them, as one that Pause all
      // took at rest (S783), and they keep their order all the same (S988).
      for (final MapEntry(key: lead, value: members) in teams.entries)
        if (!leads.contains(lead)) allBack(members),
    ]);
    return failed;
  }

  static bool _isPaused(m.AgentRecord record) => record.stand is m.Paused;

  /// Whether [record]'s resume waits for the read of what its last terminal
  /// ended ([_resumeInOrder]).
  static bool _unread(m.AgentRecord record, {required bool afterStart}) =>
      record.lossToRead ||
      (afterStart && (record.latestTerminal?.lossUnread ?? false));

  /// Whether [record]'s agent is paused, and its transcript is still to tell
  /// whether the turn its terminal's end cut had ended by itself (S852). One
  /// hc lost is told of as it comes back.
  static bool _cutUnread(m.AgentRecord record) =>
      record.stand is m.Paused &&
      record.lossToRead &&
      record.latestTerminal!.phase == m.TerminalPhase.ended;

  /// Completes once chat [chatId]'s cut turn was read ([_cutUnread]), or
  /// [cutReadWithin] passed, whatever became of that read: its record goes by
  /// what it last heard then, so its agent comes back.
  Future<void> _untilCutRead(int chatId) async {
    final record = agents.recordOf(chatId);
    if (record == null || !_cutUnread(record)) return;
    final terminal = record.latestTerminal!.address;
    final bound = Completer<void>();
    final timer = _timer(cutReadWithin, bound.complete);
    try {
      await Future.any([
        agents.until(chatId, (record) => !_cutUnread(record)),
        bound.future,
      ]);
    } finally {
      timer.cancel();
    }
    if (agents.recordOf(chatId) case final record? when _cutUnread(record)) {
      await agents.tellLossUnread(chatId, terminal);
    }
  }

  /// Calls off each pause of Pause all's still short of its mark, whose agent
  /// runs on, and returns those chats.
  Future<List<int>> _callOff() async {
    final pull = agents.pullOfAll;
    final short = _chatsWhere(
      (record) =>
          AgentService.inPauseAll(record) &&
          record.stand is m.Pausing &&
          !record.openPause!.marked,
    );
    await agents.pullingAll(
      holds: false,
      () => Future.wait([
        for (final chatId in short)
          _ask(chatId, m.Resume(why: m.ResumeCause.all, pull: pull)),
      ]),
    );
    return short;
  }

  /// What blocks [chatId]'s agent from pausing, as Pause all names it, or
  /// null: an Allow?, whoever has it, or hc's word that it's blocked, on
  /// its own dialog. Either holds its turn, and refuses its keys.
  String? blockOf(int chatId) {
    final agent = agents.agentOf(chatId);
    if (agent == null) return null;
    if (agent.pendingApprovals.firstOrNull case final ask?) {
      return 'chat $chatId\'s Allow?, ${ask.tool}: ${ask.summary}';
    }
    final status = agent.status;
    if (status?.state == AgentState.blocked) {
      final kind = status?.blockKind;
      return 'chat $chatId is blocked on its own dialog'
          '${kind == null ? '' : ' ($kind)'}';
    }
    return null;
  }

  /// Resume all, and Pause all's Cancel (S95; §21): each record Pause all
  /// holds resumes, as [AgentService.resume] does, with its session in its
  /// folder, a coordinator before its members: one paused comes back, one
  /// still short of its mark goes back where it was, one past it comes
  /// back after its stop (rule 4). Each interrupted agent takes its try.
  /// One that can't come back stays paused. One you pulled Pause all again
  /// after brings back nobody (S776): each step of it answers its own pull
  /// ([m.AgentMove.answers]). Where a turn Pause all just cut is still to be
  /// read, those short of their marks run on at once, and it says who had work
  /// under way once that read is in (S852; [_untilCutRead]). Returns the chats
  /// Pause all held, paused or pausing, as they stood, for the app to reopen
  /// their panels; the resumes go on, each failure logged.
  Future<List<int>> resumeAll() async {
    final pulled = _pulled;
    await agents.untilRead();
    await pulled;
    if (!identical(pulled, _pulled)) return const [];
    final cut = _chatsWhere(
      (record) => AgentService.inPauseAll(record) && _cutUnread(record),
    );
    final calledOff = cut.isEmpty ? const <int>[] : await _callOff();
    await Future.wait(cut.map(_untilCutRead));
    if (!identical(pulled, _pulled)) return const [];
    return _lift(
      back: calledOff,
      also: [
        for (final chat in agents.chats.values)
          if (agents.recordOf(chat.id!)?.stand is m.Interrupted) chat.id!,
      ],
    );
  }

  /// Resume all's lift, and a restart's (S700): each chat Pause all holds is
  /// let go of at once, then comes back in its order, with those of [letGo]
  /// already, [also] and [back], as [_bringBack] has them. Returns the chats
  /// it held, paused or past their marks, as they stood.
  Future<List<int>> _lift({
    List<int> letGo = const [],
    List<int> also = const [],
    List<int> back = const [],
    bool afterStart = false,
  }) async {
    final pull = agents.pullOfAll;
    final held = [
      for (final chat in agents.chats.values)
        if (agents.rowOf(chat.id!)?.inPauseAll ?? false) chat.id!,
    ];
    // It answers the paused ones, past their marks too: one pausing short
    // of its mark is called off.
    // One at rest has nothing to come back to (S783): let go of, it isn't
    // started, nor counted among those it brings back.
    final starts = [
      for (final chatId in held)
        if (!agents.restsOn(chatId)) chatId,
    ];
    final shown = [
      for (final chatId in starts)
        if (agents.recordOf(chatId) case final record?
            when record.stand is m.Paused ||
                (record.stand is m.Pausing && record.openPause!.marked))
          chatId,
    ];
    // Told as coming back before the first is let go, so that none is gone
    // from the count meanwhile (S771).
    _lettingGo.addAll(held);
    _returning = List.unmodifiable({
      ..._returning,
      ...back,
      ...letGo,
      ...starts,
    });
    _readReturning();
    // Its pauses short of their marks go back at once, all together, and
    // it lets go of the paused ones, which resume in turn (S161).
    await agents.pullingAll(
      holds: false,
      () => Future.wait([
        for (final chatId in held)
          if (agents.recordOf(chatId)?.stand is m.Pausing)
            _ask(chatId, m.Resume(why: m.ResumeCause.all, pull: pull))
          else if (agents.recordOf(chatId)?.stand is m.Paused)
            _ask(chatId, m.LetGo(pull: pull)),
      ]),
    );
    // Pulled again meanwhile: that pull has them all (S776).
    if (pull != agents.pullOfAll) return shown;
    _lettingGo.removeAll(held);
    _bringBack(
      [
        ...letGo,
        for (final chatId in held)
          if (!agents.asleep(chatId)) chatId,
      ],
      also: also,
      back: back,
      afterStart: afterStart,
    );
    return shown;
  }

  /// Archive (S101; agents.md, A chat's menu, Archived chats): chat
  /// [chatId]'s record takes the archived mark, a coordinator's members
  /// first, and each that runs pauses for it, a coordinator once its
  /// members have. One paused or ended already stays so. Completes once
  /// the marks are kept and the pauses are under way: true when chat
  /// [chatId] took its mark now, false for one archived already (S358). Its
  /// marks are now's, or [at], its project's as it goes with it (S837).
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `running` for one on its way, which takes no mark yet.
  Future<bool> archive(int chatId, {DateTime? at}) async {
    final team = await _teamOf(chatId);
    final move = m.Archive(at: at);
    if (agents.refusalOf(chatId, move) case final refused?
        when refused.kind != m.Refusal.shares) {
      throw refusal(
        AgentErrorKind.running,
        'chat $chatId: ${refused.reason}',
        says: refused.says,
      );
    }
    final lead = team.length > 1 && _runs(chatId);
    if (lead) await this.team.closeStarts(chatId);
    try {
      await Future.wait([
        for (final each in team)
          if (each != chatId) _ask(each, move),
      ]);
      return await _ask(chatId, move) is m.Moved;
    } finally {
      if (lead) this.team.openStarts(chatId);
    }
  }

  /// Reopen (S101; agents.md, Archived chats, Reopen at its foot): chat
  /// [chatId]'s record loses its archived mark, then a coordinator's
  /// members', and each one paused resumes with its session, as
  /// [AgentService.resume] does, the coordinator before its members; one
  /// whose pause is still under way goes back where it was, or comes back
  /// after its stop (rule 4). Completes once each is back; one that can't
  /// come back is logged, and stays as it is. Those still to come as you pull
  /// Pause all are reopened held by it, for its Resume all (S776). With
  /// [only], as a project's Reopen has it (S837), a member not among them
  /// stays archived, as you had it before.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> reopen(int chatId, {Set<int>? only}) async {
    final pull = agents.pullOfAll;
    final team = [
      for (final each in await _teamOf(chatId))
        if (each == chatId || (only?.contains(each) ?? true)) each,
    ];
    Future<void> back(int each) async {
      await _ask(each, m.Reopen(pull: pull));
      final stand = agents.recordOf(each)?.stand;
      if (stand is! m.Pausing && stand is! m.Moving) return;
      // Back as a resume is: hc's answer to its launch (S168, as before).
      try {
        await agents.untilBack(each);
      } on Object catch (error) {
        _logLine('could not resume chat $each as it reopened: $error');
      }
    }

    await back(chatId);
    await Future.wait([
      for (final each in team)
        if (each != chatId) back(each),
    ]);
  }

  /// Chat [chatId], then its members for a coordinator's.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<List<int>> _teamOf(int chatId) async {
    await agents.untilRead();
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    return [
      chatId,
      if (chat.coordinatorChatId == null)
        for (final member in agents.chats.values)
          if (member.coordinatorChatId == chatId) member.id!,
    ];
  }

  /// Starts pausing chat [chatId]'s agent (§21, The calls answer at once),
  /// as [pause] does, and completes once its record's pause is under way;
  /// at once for one paused already. Its row says pausing until the agent
  /// is paused; a pause that can't finish leaves it as its record says.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one whose record takes no pause, as one with
  /// no live agent.
  Future<void> begin(int chatId, {bool now = false}) async {
    if (!await _pauseTeam(chatId, m.PauseCause.you, now: now)) return;
    // One that can't finish leaves it as its record says, the log saying
    // why, as before.
    unawaited(
      _paused(chatId).then<void>(
        (_) {},
        onError: (Object error) {
          _logLine('chat $chatId\'s pause didn\'t finish: $error');
        },
      ),
    );
  }

  /// Pauses chat [chatId]'s agent (§21) for [why], and completes once it
  /// is paused; at once for one paused already. With [now], it interrupts
  /// the turn instead of waiting for its end. A coordinator first refuses
  /// new starts, lets those it accepted end, and asks its members' pauses,
  /// for whose ends its own waits. A second pause while one runs shares
  /// it; Pause now joins one that waits for its turn's end, which then
  /// interrupts it.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one whose record takes no pause, or whose
  /// pause ended another way, as its agent ending while it waited.
  Future<void> pause(
    int chatId, {
    bool now = false,
    m.PauseCause why = m.PauseCause.you,
  }) async {
    if (!await _pauseTeam(chatId, why, now: now)) return;
    await _paused(chatId);
  }

  /// Completes once chat [chatId]'s pause under way is done: paused, or
  /// ended as Stop ends one, for an agent that reported no session in
  /// time (§21), as before.
  ///
  /// Throws [AgentException] `stopped` when it ended another way, as its
  /// agent ending while it waited.
  Future<void> _paused(int chatId) async {
    final record = await agents.until(
      chatId,
      (record) => record.stand is! m.Pausing,
    );
    if (record?.stand is m.Paused) return;
    if (record?.pauses.lastOrNull?.phase == m.PausePhase.ended) {
      // Stopped as Stop stops one: once its process ended.
      await agents.until(chatId, (record) => record.liveTerminal == null);
      return;
    }
    throw refusal(
      AgentErrorKind.stopped,
      'chat $chatId didn\'t pause: it stands '
      '${record?.stand.runtimeType ?? 'deleted'}',
      says: 'It didn\'t pause. Try again.',
    );
  }

  /// Asks chat [chatId]'s record to pause for [cause] (§21): a
  /// coordinator's members first, each for its coordinator's pause, whose
  /// own waits for theirs, the coordinator starting no new member until it
  /// ends. Completes once the asks are stored, with whether its pause goes
  /// on: false for one paused already.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one whose record takes no pause.
  Future<bool> _pauseTeam(
    int chatId,
    m.PauseCause cause, {
    required bool now,
  }) async {
    await agents.untilRead();
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    // One deadline for it and its team (S699), from the request: the weekly
    // pause has nobody at work, and a rename waits for each turn's end.
    final by = switch (cause) {
      m.PauseCause.you => _now().add(stopWithin),
      _ => null,
    };
    final move = _pauseOf(chatId, cause, now: now, by: by);
    switch (agents.refusalOf(chatId, move)) {
      // Paused already, or a pause goes on, which Pause now would hurry.
      case m.Refused(kind: m.Refusal.shares):
        return agents.recordOf(chatId)?.stand is m.Pausing;
      case final refused?:
        throw _refusedPause(chatId, refused);
      case null:
        break;
    }
    final coordinator = chat.coordinatorChatId == null;
    final m.Asked asked;
    if (coordinator) {
      // Its row says pausing from the request on, as before, while its
      // starts close, before its record takes the pause; and so does each
      // running member's, whose pause its own asks for, the members' first,
      // so that the team stands at rest from that request on, in Focus and
      // the phone's count, each one's turn going on as it does (S379).
      final marked = <int>[];
      void mark(int id) {
        if (marked.contains(id)) return;
        marked.add(id);
        list.pauseAsked(id, on: true);
      }

      _runningMembersOf(chatId).forEach(mark);
      mark(chatId);
      try {
        // No new member, those it started ended or in, then each of them.
        await team.closeStarts(chatId);
        final members = _runningMembersOf(chatId)..forEach(mark);
        final forTeam = switch (cause) {
          m.PauseCause.you => m.PauseCause.team,
          _ => cause,
        };
        await Future.wait([
          for (final member in members)
            _ask(member, _pauseOf(member, forTeam, now: now, by: by)),
        ]);
        asked = await agents.ask(chatId, move);
      } finally {
        // Each row as its record says from here: pausing once it took the
        // pause.
        for (final id in marked) {
          list.pauseAsked(id, on: false);
        }
        team.openStarts(chatId);
      }
    } else {
      asked = await agents.ask(chatId, move);
    }
    switch (asked) {
      case m.Moved():
        return true;
      case m.Refused(kind: m.Refusal.shares):
        return agents.recordOf(chatId)?.stand is m.Pausing;
      case final m.Refused refused:
        throw _refusedPause(chatId, refused);
    }
  }

  /// Why chat [chatId]'s pause was [refused]: one with no agent running
  /// says so as before (§21).
  AgentException _refusedPause(int chatId, m.Refused refused) =>
      agents.recordOf(chatId)?.liveTerminal == null
      ? refusal(
          AgentErrorKind.stopped,
          'chat $chatId has no agent running to pause',
          says: 'It has no agent running to pause.',
        )
      : refusal(
          AgentErrorKind.stopped,
          'chat $chatId: ${refused.reason}',
          says: refused.says,
        );

  /// A record's move: a pull's minute and what Resume all brings back are
  /// read again (S699), and a weekly pause a turn called off calls off its
  /// team's too, short of their marks (§21): a marked one still pauses.
  void _onMoved(AgentMovedEvent event) {
    final pause = event.before.openPause;
    if (pause != null ||
        event.moved.record.openPause != null ||
        _returning.isNotEmpty) {
      _armCut();
      _readReturning();
    } else if (_movesSets(event.chatId, event.moved.record)) {
      _tell();
    }
    if (pause == null || pause.cause != m.PauseCause.weekly) return;
    final after = event.moved.record.pauses
        .where((it) => it.id == pause.id)
        .firstOrNull;
    if (after?.phase != m.PausePhase.cancelled) return;
    final chat = agents.chat(event.chatId);
    if (chat == null) return;
    final lead = chat.coordinatorChatId ?? event.chatId;
    final team = [
      lead,
      for (final member in agents.chats.values)
        if (member.coordinatorChatId == lead) member.id!,
    ];
    for (final each in team) {
      if (each == event.chatId) continue;
      final open = agents.recordOf(each)?.openPause;
      if (open != null &&
          open.cause == m.PauseCause.weekly &&
          !open.marked &&
          open.goal != m.PauseGoal.archived) {
        unawaited(_ask(each, const m.CancelPause()));
      }
    }
    _logLine('chat ${event.chatId} had a turn: its auto-pause ends');
    // Its pause stopped short, as its log said before.
    _logLine(
      'chat ${event.chatId}\'s auto-pause stopped: a turn called it off',
    );
  }

  /// Whether chat [chatId]'s [record] stands otherwise than [watchAll] told
  /// it last, among those Pause all holds or those it would take (S771): a
  /// new chat's record has no move that says it came.
  bool _movesSets(int chatId, m.AgentRecord record) {
    final PauseAllTold(:holds, :takes) = _told;
    if (holds == null || takes == null) return false;
    return holds.contains(chatId) != AgentService.inPauseAll(record) ||
        (holds.isEmpty && takes.contains(chatId) != _takes(record));
  }

  /// Whether [chatId]'s record runs a terminal of its own now.
  bool _runs(int chatId) => agents.recordOf(chatId)?.liveTerminal != null;

  /// Coordinator [chatId]'s members whose agents run now.
  List<int> _runningMembersOf(int chatId) => [
    for (final member in agents.chats.values)
      if (member.coordinatorChatId == chatId && _runs(member.id!)) member.id!,
  ];

  /// Throws [AgentException] `blocked` while the running agent of one of
  /// [chatIds] is blocked, as [blockOf] names it: what [pauseEach] refuses
  /// before it pauses anything, which a caller that answers before it
  /// pauses asks first (S358; ProjectRenames.rename's `underWay`).
  void refuseBlocked(Iterable<int> chatIds) {
    final blocks = {
      for (final chatId in chatIds)
        if (_runs(chatId)) chatId: ?blockOf(chatId),
    };
    if (blocks.isEmpty) return;
    final several = blocks.length > 1;
    throw refusal(
      AgentErrorKind.blocked,
      'nothing paused: answer ${several ? 'them' : 'it'} '
      'first · ${blocks.values.join(' · ')}',
      says:
          'Nothing changed, as ${namesOf(blocks.keys)} '
          '${several ? 'wait' : 'waits'} for your answer. Answer '
          '${several ? 'them' : 'it'} first.',
    );
  }

  /// The names [chatIds] show, as a refusal tells them to a person (S839):
  /// `reviewer and tester`; an agent for a chat with no name yet.
  String namesOf(Iterable<int> chatIds) => wordList([
    for (final chatId in chatIds) list.shownNameOf(chatId) ?? 'an agent',
  ]);

  /// Asks [move] of chat [chatId]'s record; its refusal is the record's
  /// log's, and a failure to store it is logged.
  Future<m.Asked?> _ask(int chatId, m.AgentMove move) async {
    try {
      return await agents.ask(chatId, move);
    } on Object catch (error) {
      _logLine('could not ask chat $chatId\'s ${move.name}: $error');
      return null;
    }
  }

  /// Pauses the agents of each chat that had no turn for [autoAfter],
  /// unless one of them, a coordinator's members included, is in a turn,
  /// as one blocked on you is (§21). A turn in any of them, but the pause's
  /// own `/compact`, ends it: an agent already marked still pauses, the
  /// rest stay live ([_onMoved]).
  void _autoPause() {
    final due = _now().subtract(autoAfter);
    for (final chat in agents.chats.values.toList()) {
      final chatId = chat.id!;
      // A member's team pauses with its coordinator.
      if (chat.coordinatorChatId case final coordinator?
          when _runs(coordinator)) {
        continue;
      }
      if (!_runs(chatId) || agents.recordOf(chatId)?.stand is m.Pausing) {
        continue;
      }
      final team = [
        chatId,
        for (final member in agents.chats.values)
          if (member.coordinatorChatId == chatId && _runs(member.id!))
            member.id!,
      ];
      if (!team.every((each) => _lastTurn(each).isBefore(due))) continue;
      if (team.any((each) => !_resting(each))) continue;
      _logLine('chat $chatId had no turn for $autoAfter: pausing it');
      unawaited(
        _logged(chatId, _pauseTeam(chatId, m.PauseCause.weekly, now: false)),
      );
    }
  }

  /// Whether [chatId]'s agent is out of any turn: its record at rest.
  bool _resting(int chatId) =>
      agents.recordOf(chatId)?.phase == m.AgentPhase.resting;

  /// When [chatId]'s agent last had a turn, or began, or came back.
  DateTime _lastTurn(int chatId) => [
    agents.chat(chatId)!.createdAt,
    ?list.lastTurnEndedAtOf(chatId),
    ?agents.lastResumedAt(chatId),
  ].reduce((a, b) => a.isAfter(b) ? a : b);

  Future<void> _logged(int chatId, Future<Object?> step) => step.then<void>(
    (_) {},
    onError: (Object error) {
      _logLine('could not finish chat $chatId\'s pause or resume: $error');
    },
  );
}
