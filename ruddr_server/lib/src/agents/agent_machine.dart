/// An agent's state as one machine (S156; patches.md, `#sm-agent`, its
/// eight rules; the owner's patches/p1 A; round 7's records, patches/p3 A,
/// built to the agreed model in `.fidelity/s156-wt/.fidelity/s156-model.md`).
///
/// An agent's record is made of records ([AgentRec]): its launches,
/// terminals, turns, asks, held batches, compactions, moves, pauses and
/// interruptions, each with an id, a phase and a deadline where it waits.
/// Every feature asks the machine for a move: [AgentMachine.ask] applies it
/// as one step, in three parts (A2). A command reads where the agent stands
/// and is refused there and then if that doesn't allow it; a report finds
/// its own record by its id and changes only that one; then the rules carry
/// on from the records alone. Where it stands is worked out from its
/// records ([AgentRecord.stand], A3), never stored.
///
/// It's pure and synchronous: no hc, no database, no clock. What a step
/// needs done comes back as its effects, which the service runs once the
/// moved record and its log rows are stored, one move at a time per agent.
library;

import 'dart:convert';

import 'package:ruddr_client/refusal_words.dart' show sentenceOf;

import '../chats/limit_rules.dart' show limitLetGo;
import '../generated/protocol.dart'
    show
        AgentKind,
        AgentState,
        AgentStop,
        ComingIn,
        Interruption,
        InterruptionCause,
        MessageChip,
        PickPhase,
        RunsOn;
import '../transcripts/transcript_place.dart';
import 'agent_programs.dart' show programOf;
import 'no_effort.dart';

part 'agent_machine_columns.dart';
part 'agent_machine_commands.dart';
part 'agent_machine_moves.dart';
part 'agent_machine_record.dart';
part 'agent_machine_records.dart';
part 'agent_machine_recovery.dart';
part 'agent_machine_reports.dart';
part 'agent_machine_rules.dart';

/// What the rules read besides the record (S156): read-only facts, each as it
/// is when the step begins. The server's own works out only those a rule asks
/// for, so a rule asks for one last, once the record alone doesn't settle it
/// (S913).
interface class AgentWorld {
  const AgentWorld({
    required this.now,
    this.readTo,
    this.transcripts = const [],
    this.projectHeld = false,
    this.teamPausing = false,
    this.membersPausing = false,
    this.allPaused = false,
    this.pull = 0,
    this.workWaits = false,
    this.hadTurn = false,
    this.turnsRead = true,
    this.compacts = true,
    this.compactionOff = false,
    this.comesBackLarge = false,
    this.subscriptionOut = false,
    this.windows,
    this.model,
    this.goalGoing = false,
    this.goalOutOfUsage = false,
    this.marked = const {},
    this.answering = const {},
    this.waits = const AgentWaits(),
  });

  final DateTime now;

  /// Whether its session has a goal under way that its turn's stop would
  /// pause, as Codex's (S534; AgentProgram.stopPausesGoal).
  final bool goalGoing;

  /// Whether its session's goal stands stopped by its account's limit, which
  /// nobody paused (S534; GoalStands.outOfUsage).
  final bool goalOutOfUsage;

  /// Its asks whose [AskRec.gives] is marked given by now (S853): whichever
  /// move comes next lets it go, so no write is made for it.
  final Set<int> marked;

  /// Its terminals hc was given something to type into and hasn't answered
  /// for yet: whoever typed it is told whether it went in.
  final Set<String> answering;

  /// Where its chat's transcript was read to (S674): where what a move does
  /// stands among its lines, and a report no line of it tells. Null while
  /// none is read.
  final TranscriptPlace? readTo;

  /// The transcripts its live terminal's agent was on, by path, in the order
  /// it was, the one it's on last, as its sessions' labels name them (S674):
  /// what orders the lines of one against another's
  /// ([TerminalRec.transcripts]). One of its chat's not among them is from
  /// before that terminal.
  final List<String> transcripts;

  /// Whether a rename holds the agent's project: nothing starts a process
  /// in its folders but the rename's own moves.
  final bool projectHeld;

  /// Whether its coordinator's pause takes its team, from its pull until the
  /// last of it stopped: another agent's message wakes none of it, the
  /// coordinator included (S699).
  final bool teamPausing;

  /// Whether a coordinator's members still pause for it (S168): a pause of
  /// its own that waits for its turn's end marks once they're paused.
  final bool membersPausing;

  /// Whether Pause all stands (S696; §21): from its pull until the last
  /// agent it holds is let go. What runs meanwhile is what you let go or
  /// started yourself: every other start and resume waits for Resume all.
  final bool allPaused;

  /// Pause all's latest pull, by its count since the server started (S776):
  /// a return that answers an earlier one ([AgentMove.answers]) is overtaken.
  final int pull;

  /// Whether work waits for it outside its record (S783): what of yours, of
  /// another agent's, of a unit's, of a wake's or of a routine's is owed to
  /// it, or the unit it's to be handed next. What's held for it is its
  /// record's own ([AgentRecord.held]).
  final bool workWaits;

  /// Whether its session has had a turn, as its transcripts tell (S85):
  /// a pick compacts first only then, as Claude refuses to compact none,
  /// or once a turn typed into it ended.
  final bool hadTurn;

  /// Whether its transcripts were read, so [hadTurn] tells: a role's
  /// compaction waits for that (S133, as before), till its wait runs out.
  final bool turnsRead;

  /// Whether the chat's compaction switch is on (compaction-path/p3 A):
  /// off, Ruddr starts none on its own, the idle rule's, a pause's, a
  /// unit's or a pick's (`Chat.autoCompact`, else its agent's default).
  final bool compacts;

  /// Whether you turned that switch off, whatever its agent's default, which
  /// is the idle rule's (S708): a Pause all that compacts first, and a resume
  /// after more than an hour, take every agent's but such a chat's.
  final bool compactionOff;

  /// Whether its context is over the idle rule's threshold and its last turn
  /// more than an hour ago (S708; handbrake/p2 C): brought back so, it
  /// compacts before its first turn.
  final bool comesBackLarge;

  /// Whether the subscription its process runs on has no room now (S219):
  /// Ruddr types nothing of its own into it, no compaction and no pick,
  /// until it has.
  final bool subscriptionOut;

  /// The auto-compact windows its agent's settings save now (S596), for an
  /// agent whose running session takes them only by its own command
  /// (AgentProgram.windowCommand), Claude's; null for any other.
  final CompactWindows? windows;

  /// The model its session runs on now, by its id, as its chat keeps it
  /// (S85), else its agent's default as its settings name it: the one
  /// [windows] gives its window. Null where neither names one.
  final String? model;

  /// How long its waits are.
  final AgentWaits waits;
}

/// How long the machine's waits are (S168): the server's own, which a test
/// shortens.
final class AgentWaits {
  const AgentWaits({
    this.noStatus = AgentMachine.noStatusAfter,
    this.noTerminal = AgentMachine.noTerminalAfter,
    this.noSession = AgentMachine.noSessionAfter,
    this.roleCompact = AgentMachine.roleCompactWithin,
    this.notSeen = AgentMachine.notSeenWithin,
  });

  /// How long a start that hc tells nothing of is given, once its terminal
  /// runs, before it's called (S677): its one limit.
  final Duration noStatus;

  /// Starting's wait for a terminal once hc's answer was lost.
  final Duration noTerminal;

  /// Pausing's wait for a session.
  final Duration noSession;

  /// How long a role's compaction waits for its `/compact` to go in.
  final Duration roleCompact;

  /// How long every compaction waits for its proof once its `/compact` was
  /// handed to hc: with none, it isn't seen (compaction-path/p2 A).
  final Duration notSeen;
}

/// What a move asked of a record gives (S156).
sealed class Asked {
  const Asked();
}

/// The move applied: the record as it moved, its log rows, and what the
/// service runs once [record] is stored.
final class Moved extends Asked {
  const Moved(
    this.record, {
    required this.logs,
    required this.effects,
    required this.stores,
    this.reported,
  });

  final AgentRecord record;
  final List<MoveLog> logs;
  final List<AgentEffect> effects;

  /// Whether what's stored of the record moved ([AgentRecord.toJson]):
  /// stored with [logs] in one transaction before [effects] run.
  final bool stores;

  /// A report's step: the record as its report's own part left it, before
  /// the rules (A2): only its own record changed, and the ones it opens.
  final AgentRecord? reported;

  @override
  String toString() => 'Moved($record, $logs, $effects)';
}

/// How a refusal reads.
enum Refusal {
  /// The rules refuse it here.
  refused,

  /// An outcome or a report of another attempt or terminal.
  stale,

  /// An equal move is under way: it shares it.
  shares,
}

/// The move refused, the record as it was.
final class Refused extends Asked {
  const Refused(this.reason, {this.kind = Refusal.refused, this.words});

  final String reason;

  /// [reason] for a person (`refusal`; S839), where it's in the record's own
  /// words; null where it reads well to both.
  final String? words;

  /// What the refusal says to a person.
  String get says => words ?? sentenceOf(reason);

  final Refusal kind;

  @override
  String toString() => 'Refused(${kind.name}: $reason)';
}

/// The machine (S156).
abstract final class AgentMachine {
  /// How long a start that hc tells nothing of is given, once its terminal
  /// runs, before it's called (SPEC §8.3; S677). A start is judged by what hc
  /// tells, never by how long it takes: four times the longest of the 1,290
  /// this was measured on, 70 s, on a machine at work.
  static const noStatusAfter = Duration(minutes: 5);

  /// A launch's wait for a terminal once hc's answer was lost: as long as
  /// any start is given, since a slow disk that loses the answer holds hc's
  /// word of the terminal back too (S763).
  static const noTerminalAfter = noStatusAfter;

  /// How many times a start whose agent is mute runs again by itself
  /// ([TerminalRec.mute]; S763), before it's called as one that told
  /// nothing.
  static const startsAgainAtMost = 3;

  /// Pausing's wait for a session.
  static const noSessionAfter = Duration(minutes: 1);

  /// How long a role's compaction waits for its `/compact` to go in.
  static const roleCompactWithin = Duration(minutes: 2);

  /// How long every compaction waits for its proof once its `/compact` was
  /// handed to hc (compaction-path/p2 A): with none, it isn't seen, its
  /// holds let go, and every caller waiting for it goes on. Its `/compact`
  /// goes in only at rest, so the limit never races the agent's work.
  static const notSeenWithin = Duration(minutes: 10);

  /// The refusal while a rename holds the project.
  static const heldByRename =
      'its project is being renamed: the rename resumes it once its folder '
      'moved';

  /// The refusal of a return that a later pull of Pause all has overtaken.
  static const overtaken = 'Pause all was pulled again since';

  /// A record's first move: a launch or a bring-in, refused while a rename
  /// holds its project. One you didn't ask yourself waits while Pause all
  /// stands (S696): it's Paused for it, nothing launched, and starts as it's
  /// resumed, a session coming in from where it waits.
  static Asked first(FirstMove move, AgentWorld world) {
    if (world.projectHeld) {
      return const Refused(
        'its project is being renamed: start it once its folder moved',
      );
    }
    // At rest, with nothing to start, whether Pause all stands or not (S944).
    if (move is BringInAtRest) {
      return Moved(
        _atRest(move, world),
        logs: [
          MoveLog(
            move: 'bringIn',
            cause: move.cause,
            at: world.now,
            from: null,
            to: AgentPhase.paused,
          ),
        ],
        effects: const [],
        stores: true,
      );
    }
    if (world.allPaused && move.cause.who != Asker.you) {
      final waits = _first(move, world, launches: move is BringIn);
      final held = _Step(waits, const Pause(why: PauseCause.pauseAll), world);
      _Commands.holdForAll(held);
      return Moved(
        held.record,
        logs: [
          MoveLog(
            move: move is BringIn ? 'bringIn' : 'launch',
            cause: move.cause,
            at: world.now,
            from: null,
            to: AgentPhase.paused,
          ),
        ],
        effects: const [],
        stores: true,
      );
    }
    return Moved(
      _first(move, world, launches: true),
      logs: [
        MoveLog(
          move: move is BringIn ? 'bringIn' : 'launch',
          cause: move.cause,
          at: world.now,
          from: null,
          to: AgentPhase.starting,
        ),
      ],
      effects: [if (move is FirstLaunch) const Launch(1, LaunchKind.first)],
      stores: true,
    );
  }

  /// The record [move] makes, its first launch sent, or, with no
  /// [launches], none yet.
  static AgentRecord _first(
    FirstMove move,
    AgentWorld world, {
    required bool launches,
  }) => AgentRecord(
    since: world.now,
    cause: move.cause,
    kind: move.kind,
    nextId: 2,
    launches: [
      if (launches)
        LaunchRec(
          1,
          attempt: 1,
          first: true,
          comingIn: move is BringIn ? move.step : null,
          // A bring-in may wait where it runs: it starts with its terminal.
          at: move is BringIn ? null : world.now,
          // A bring-in runs on the session it brings in, as its row has
          // it: Detach pauses it there (S168, detach_test).
          session: move is BringIn,
        ),
    ],
  );

  /// The record of a session that comes in at rest (S944), as a restart
  /// leaves an agent that was ([AgentRecord.asleep]; S783).
  static AgentRecord _atRest(BringInAtRest move, AgentWorld world) =>
      AgentRecord(
        since: world.now,
        cause: move.cause,
        kind: move.kind,
        nextId: 2,
        pausedAt: world.now,
        pauses: const [
          PauseRec(
            1,
            attempt: 1,
            cause: PauseCause.server,
            goal: PauseGoal.paused,
            step: PauseStep.stop,
            phase: PausePhase.done,
            rests: true,
          ),
        ],
        cameAtRest: true,
      );

  /// Whether [move] is a report, hc's word, the lane's, the transcript's
  /// or a wait's end, or the records squared with hc, rather than a
  /// command: what happened, which a failed write can't take back.
  static bool reports(AgentMove move) =>
      _Reports.reports(move) || move is Recovered || move is ForYouCame;

  /// Asks [move] of [record]: one step (A2).
  static Asked ask(AgentRecord record, AgentMove move, AgentWorld world) {
    if (record.deleted) return const Refused('deleted');
    final step = _Step(record, move, world);
    // What brings an agent back answers the pull it was asked under (S776):
    // one Pause all was pulled again since brings back nobody. Reopen still
    // takes its chat out of the archive ([_Commands._reopen]).
    if (step.overtaken && move is! Reopen) return const Refused(overtaken);
    AgentRecord? reported;
    if (_Reports.reports(move)) {
      if (_Reports.apply(step) case final refused?) return refused;
      reported = step.record;
    } else if (move case final Recovered recovered) {
      _Recovery.apply(step, recovered);
    } else if (move is TeamMoved ||
        move is PauseDue ||
        move is RoomChanged ||
        move is GoalMoved ||
        move is WindowChanged) {
      // Nothing of its own: the rules look again.
    } else if (move case TranscriptsRead(
      :final lost?,
      :final atRest?,
      :final endedIn,
      :final turnIn,
      :final left,
      :final calls,
      :final goalGoing,
      forLoss: true,
    )) {
      _readAfterLoss(
        step,
        lost,
        atRest: atRest,
        endedIn: endedIn,
        turnIn: turnIn,
        left: left,
        calls: calls,
        goalGoing: goalGoing,
      );
    } else if (move is TranscriptsRead) {
      // Nothing of its own: the rules look again.
    } else if (move case LossUnread(:final lost)) {
      _readAfterLoss(step, lost);
    } else if (move is LimitMet) {
      _limitMet(step);
    } else if (move case final ForYouCame came) {
      if (_forYou(step, came) case final refused?) return refused;
    } else if (_Commands.apply(step) case final refused?) {
      return refused;
    }
    _Rules.run(step);
    return step.finish(reported);
  }

  /// The restart that lost its terminal [lost] decides what goes on, once
  /// a read of its session's transcript since tells it (S452; startup.md,
  /// The agents after a restart; [TranscriptsRead]): whether its turn was
  /// open then ([atRest]), as its record may not know, a turn ended, or
  /// begun, while the server was down, and what its agent left running
  /// past its turn there ([left]), a command that ended or a wake set
  /// meanwhile included, and whether its goal was under way ([goalGoing];
  /// S787). Only a read made for that loss tells it
  /// ([TranscriptsRead.forLoss]): one begun while the loss was still being
  /// stored read nothing of [left]. A read that gives no answer, either of
  /// them, goes by what its record last heard of that terminal
  /// ([LossUnread]).
  /// Its loss decides once ([TerminalRec.lossUnread]): a read that comes
  /// later tells nothing more. A turn open, or its own work left running
  /// past its turn ([TerminalRec.leftRunning]), opens the restart's
  /// interruption for what it ended, its try resuming it from the pause,
  /// while nothing came after that loss but the server's pause of it, or
  /// Pause all's hold (S696), and no other interruption is open, unless
  /// that terminal last waited on you, as on your Allow?
  /// ([TerminalRec.waitedOnYou]): its turn goes on once you answer, never
  /// by itself. Else it stays paused, and so does one a pause ended (S683),
  /// whose read its resume tells of.
  static void _readAfterLoss(
    _Step step,
    String lost, {
    bool? atRest,
    TranscriptPlace? endedIn,
    TranscriptPlace? turnIn,
    WorkLeft? left,
    Set<String> calls = const {},
    bool? goalGoing,
  }) {
    final record = step.record;
    final heard = record.latestTerminal;
    if (heard == null ||
        heard.live ||
        heard.address != lost ||
        !heard.lossUnread) {
      return;
    }
    // A turn its transcript leaves open that hc's rest ended is over (S732),
    // unless it began past that one, with the server down.
    final newer = turnIn != null && heard.isPast(heard.endedIn, turnIn);
    final rest =
        (atRest ?? !heard.inTurn) ||
        (!heard.inTurn && heard.restEnded && !newer);
    final t =
        (left == null
                ? heard
                : _Handle.tasksRead(
                    heard,
                    left.running,
                    left.wakes,
                    left.crons,
                  ))
            .copyWith(lossUnread: false, goalGoing: goalGoing);
    // One a pause ended comes back as you resume it, never by itself: its
    // resume tells what its terminal ended, a turn only a restart cut
    // (S683; [TerminalRec.owesLine]).
    // One a pause cut in its turn is told which of that turn's calls ended
    // with it too (S699), as it had them where it stopped that turn to
    // compact it, whose transcript ends at rest by then (S708).
    if (record.pauses.where((it) => it.took == heard.id).lastOrNull
        case final took?) {
      // The turn its end cut ended by itself (S852), unless that's the end of
      // one before what it cut, as before your `/compact`.
      final pause =
          took.cutByItsEnd && endedIn != null && heard.endsAnew(endedIn)
          ? took.copyWith(cuts: false)
          : took;
      if (!identical(pause, took)) step.pause(pause);
      step.terminal(
        t.copyWith(
          inTurn: !rest || pause.cut,
          tasks: (rest || !pause.cuts) && !pause.cut
              ? null
              : {...t.tasks, ...calls, ...pause.cutCalls},
        ),
      );
      // One Resume all let go of before this was read (S783).
      if (step.record.comingBack && step.nothingToResume) {
        _Commands.letRest(step);
      }
      return;
    }
    step.terminal(t);
    if (rest && !t.leftRunning) {
      _restFound(step, t);
      return;
    }
    final closed = t.closedSeq ?? 0;
    if (record.openInterruption != null ||
        record.archived ||
        record.openMove != null ||
        record.openPause != null ||
        t.phase != TerminalPhase.lost ||
        !record.hasSession ||
        !t.firstStatus ||
        t.waitedOnYou ||
        record.moves.any((it) => it.id > closed) ||
        // Pause all's hold leaves it to be told, its try waiting (S696).
        record.pauses.any(
          (it) =>
              it.id > closed &&
              it.cause != PauseCause.server &&
              it.cause != PauseCause.pauseAll,
        )) {
      return;
    }
    _Rules.restartOpens(step, _Rules.restartEnded(t, turn: !rest));
  }

  /// The restart that lost [t] ended nothing (S783; startup.md, The agents
  /// after a restart): its agent was at rest, and stays so, with nothing to
  /// come back to. One that waited on you, or that another pause than the
  /// server's or Pause all's took since, stays paused.
  static void _restFound(_Step step, TerminalRec t) {
    final record = step.record;
    final pause = record.donePause;
    if (pause == null ||
        (pause.cause != PauseCause.server &&
            pause.cause != PauseCause.pauseAll) ||
        t.phase != TerminalPhase.lost ||
        t.waitedOnYou ||
        !record.hasSession ||
        !t.firstStatus ||
        record.archived ||
        record.openMove != null ||
        record.openInterruption != null) {
      return;
    }
    step.pause(pause.copyWith(rests: true));
    if (record.comingBack && step.nothingToResume) _Commands.letRest(step);
  }

  /// Its usage limit's question met a `/compact` of Ruddr's under way
  /// (S219): that compaction is owed again, past the readies its terminal
  /// has had, typed again once its subscription has room; but the idle
  /// rule's alone, which nobody waits for, goes (S782).
  static void _limitMet(_Step step) {
    final live = step.record.liveTerminal;
    if (live == null) return;
    for (final it in step.record.compactions.toList()) {
      if (it.open &&
          it.terminal == live.address &&
          (it.phase == CompactionPhase.asked ||
              it.phase == CompactionPhase.typed)) {
        step.compaction(
          it.asks.every((ask) => ask.cause == CompactionFor.idle)
              ? it.copyWith(phase: CompactionPhase.skipped, deadline: null)
              : _Handle.compactBack(it, live.readies),
        );
      }
    }
  }

  /// [came] on [record] (S211): kept when it's newer than the event the
  /// record holds, its time as it came; else stale, as an event's time is
  /// written once and the newest stands. The rules read none of it, but they
  /// look again as after any step, for what came due by the clock (S751).
  static Refused? _forYou(_Step step, ForYouCame came) {
    final at = came.at.toUtc();
    if (step.record.forYou case final kept? when !at.isAfter(kept.at)) {
      return const Refused(
        'an event for you as new came before',
        kind: Refusal.stale,
      );
    }
    step.record = step.record.copyWith(forYou: ForYou(came.kind, at));
    return null;
  }

  /// The record a chat row's state columns made (S167; the migration, by
  /// combination): [rowOf] gives them back. Its since and cause are [at]'s
  /// and [cause]; [session] is whether the row holds a session. The
  /// columns went (S170): a row from before its record is given the
  /// record of an end alone.
  static AgentRecord recordOf(
    AgentColumns columns, {
    required AgentKind kind,
    required bool session,
    required DateTime at,
    required Cause cause,
  }) => _Columns.recordOf(
    columns,
    kind: kind,
    session: session,
    at: at,
    cause: cause,
  );

  /// The state a chat's row held in its columns, from [record] alone
  /// (S167): its projection, which readers read (S170).
  static AgentColumns rowOf(AgentRecord record) => _Columns.rowOf(record);

  /// Where what waits for [record]'s agent, a pick or a role, stands as it
  /// applies (S237; polish.md, *A model or effort on its way*), from what's
  /// open, never kept: [PickPhase.compacting] while the compaction the pick
  /// asked for runs, [PickPhase.switching] while the move that applies it
  /// is open, the pick's commands typed or a launch that takes them; null
  /// while it waits, and with none. Each ends with its compaction or its
  /// move: a pick its session never names is refused, and its move with
  /// it.
  static PickPhase? pickStepOf(AgentRecord record) {
    final row = rowOf(record);
    if (row.pick == null && row.takesRole == null) return null;
    final move = record.openMove;
    return switch (record.stand) {
      // Every launch takes the pick and the role that wait
      // ([_Commands.launch]); a try typed into its live session takes none.
      Moving()
          when move != null &&
              (move.kind != MoveKind.tryAgain || move.stops != null) =>
        PickPhase.switching,
      Compacting()
          when record.compactions.any(
            (it) => it.open && it.asked(CompactionFor.pick),
          ) =>
        PickPhase.compacting,
      _ => null,
    };
  }

  /// The state's fields on the wire, from [record] alone.
  static AgentWire wireOf(AgentRecord record) {
    final stand = record.stand;
    // One whose agent was mute starts still, as its terminal ends (S763).
    final again =
        stand is Moving &&
        stand.step == MoveStep.stopping &&
        record.openMove!.mutes > 0;
    final launching =
        stand is Moving &&
        (stand.step == MoveStep.launching ||
            stand.step == MoveStep.joining ||
            again);
    return AgentWire(
      hadTerminal: record.hadTerminal,
      pausedAt: switch (stand) {
        Paused() => record.pausedAt,
        Moving(:final kind, :final from)
            when launching && kind != MoveKind.tryAgain && from is! Ended =>
          record.pausedAt,
        _ => null,
      },
      pausing:
          stand is Pausing ||
          (stand is Moving && stand.step == MoveStep.stopping && !again),
      compactingSince: switch (stand) {
        Compacting(:final typedAt) => typedAt,
        Pausing(:final compactingSince) => compactingSince,
        _ => null,
      },
      resuming: launching || record.comingBack,
      inPauseAll: switch (stand) {
        Pausing(:final cause, goal: PauseGoal.paused) =>
          cause == PauseCause.pauseAll || record.openPause!.thenAll,
        // Resume all let go of it: paused, held no longer.
        Paused(cause: PauseCause.pauseAll) =>
          !(record.donePause?.letGo ?? false),
        Moving(from: Paused(cause: PauseCause.pauseAll)) =>
          launching && !(record.donePause?.letGo ?? false),
        _ => false,
      },
      comingIn: stand is Starting ? stand.comingIn : null,
      archivedAt: record.archivedAt,
      interruption: record.shownInterruption,
      // What its row names until its agent runs on it: the one that waits,
      // else its open move's (S237).
      pick: rowOf(record).pick,
      pickStep: pickStepOf(record),
      startingSince: record.startingSince,
    );
  }

  /// Why [record]'s agent stopped, as its chat's row says it (S213;
  /// shell.md, *At work is the agent's own turn*): its machine's stop,
  /// read as it is, never guessed from hc's word. An error, no status
  /// after its launch, and an exit its program made itself are its
  /// Stopped stands (an exit Stopped as an end: [Ended.exited]); a block
  /// no Allow? answers is its Blocked's, read as its own dialog until it
  /// goes on. With no live terminal, any other end, an interruption's
  /// too, reads `exited`, as before: the app has no terminal to watch,
  /// and the row says it while hc lists that terminal. Only the first
  /// need you (ChatList.stopNeedingYou). Paused, it has none but the exit
  /// of the program that was to bring it back
  /// ([AgentRecord.endedComingBack]; S770). Pausing, on its way or running,
  /// it has none. Its kind is its identity's ([stopIdentityOf]).
  static AgentStop? stopOf(AgentRecord record) => stopIdentityOf(record)?.kind;

  /// [record]'s stop, whole ([stopOf]): its kind, its terminal, and for
  /// an error or its own question, its episode's date.
  ///
  /// A stop's identity comes from its machine record. It is the kind and
  /// terminal, when there is one, plus the recorded episode date for an
  /// error or an own question. Recovery restores a legacy error and its
  /// date in the same move, using hc's snapshot date as the old server
  /// did. Until that move, an undated legacy error has no stop identity.
  ///
  /// The row's stopped and stopNeedingYou and the decisions to call or
  /// clear use that identity. Startup exposes the first rows and lets call
  /// consumers act on those rows once recovery has applied and stored the
  /// first hc snapshot. A stop that still waits and whose original
  /// identity recovery restores keeps its existing call and push. Resolved
  /// and new stops follow SPEC §24.
  ///
  /// A usage limit that holds it is no stop (S219; subscriptions.md, The
  /// switch, at the limit): hc's error and its block on that limit's
  /// question are the limit's, in a wait and in a move alike. A block of
  /// an agent whose limit asks a question is one once its screen was
  /// looked at and showed none ([TerminalRec.blockLooked]).
  static StopIdentity? stopIdentityOf(AgentRecord record) {
    final live = record.liveTerminal;
    final latest = record.latestTerminal;
    final limit =
        record.openInterruption?.interruption.cause ==
        InterruptionCause.usageLimit;
    final looked = record.blockIsLooked;
    return switch (record.stand) {
      // Its program ended as it was to come back, whoever asked (S770).
      Paused() when record.endedComingBack => (
        kind: AgentStop.exited,
        terminal: latest!.address,
        at: null,
      ),
      // Its launch's, whatever it went on from (S604).
      Stopped(why: StopWhy.noStatus) => (
        kind: AgentStop.noStatus,
        terminal: live?.address,
        at: null,
      ),
      // Its question as it starts, whatever it went on from: its own
      // dialog. One on its Allow? card is none, as for any blocked agent.
      Stopped(why: StopWhy.asks) => switch (live) {
        TerminalRec(:final address, blockedAt: final at?) when looked => (
          kind: AgentStop.ownDialog,
          terminal: address,
          at: at,
        ),
        _ => null,
      },
      _ when limit && live != null => null,
      Stopped(why: StopWhy.error) => switch (live) {
        TerminalRec(:final address, errorAt: final at?) => (
          kind: AgentStop.error,
          terminal: address,
          at: at,
        ),
        _ => null,
      },
      // A launch whose answer hc lost, ended with no terminal ever (§8.3).
      _
          when live == null &&
              record.endedAt != null &&
              (latest == null || latest.address.isEmpty) =>
        (kind: AgentStop.noStatus, terminal: null, at: null),
      Ended() || Interrupted() || Stopped()
          when live == null && latest != null =>
        (kind: AgentStop.exited, terminal: latest.address, at: null),
      _ => switch (live) {
        TerminalRec(:final address, blockedAt: final at?) when looked => (
          kind: AgentStop.ownDialog,
          terminal: address,
          at: at,
        ),
        _ => null,
      },
    };
  }

  /// The stop [record] stands in as its chat keeps it (S747; chat.md): its
  /// stop as its row says it ([stopIdentityOf]), an exit only its program's
  /// own with a code other than 0 ([AgentRecord.exitedItself]), never an end
  /// someone made it or hc's loss, nor a clean one, which is over as it comes
  /// ([endsCleanly]); else, for a model its plan leaves out, the
  /// interruption that waits for you (S506). A lost connection or capacity
  /// it gave up on is none: its run's own line says so (S244). Null for
  /// none.
  static StandingStop? standingStopOf(AgentRecord record) =>
      switch (stopIdentityOf(record)) {
        (kind: AgentStop.exited, terminal: _, at: _)
            when !record.exitedItself =>
          null,
        (:final kind, terminal: _, :final at) => (
          kind: kind,
          cause: null,
          model: null,
          at: at,
        ),
        null => switch (record.interruption) {
          Interruption(
            cause: InterruptionCause.notInPlan,
            :final model,
            waitsForYouSince: final since?,
          ) =>
            (
              kind: null,
              cause: InterruptionCause.notInPlan,
              model: model,
              at: since,
            ),
          _ => null,
        },
      };

  /// Whether [record]'s agent ended by its program's own exit with code 0
  /// (S747), as by its own `/exit`: a stop that needs nothing (S213). One
  /// that ended so as it was to come back is none (S770).
  static bool endedCleanly(AgentRecord record) =>
      stopIdentityOf(record)?.kind == AgentStop.exited &&
      !record.endedComingBack &&
      switch (record.latestTerminal) {
        TerminalRec(ownEnd: true, exitCode: 0) => true,
        _ => false,
      };

  /// Whether [after] ended so ([endedCleanly]) since [before], as last
  /// stored: its latest terminal's end came between them.
  static bool endsCleanly(AgentRecord? before, AgentRecord after) =>
      endedCleanly(after) &&
      before?.terminalAt(after.latestTerminal!.address)?.phase !=
          TerminalPhase.ended;
}

/// A stop's identity ([AgentMachine.stopIdentityOf]): its [kind], its
/// [terminal] when it had one, and [at], its episode's date, for an error
/// or its own question.
typedef StopIdentity = ({AgentStop kind, String? terminal, DateTime? at});

/// The stop a record stands in as its chat keeps it
/// ([AgentMachine.standingStopOf]): its [kind], or the [cause] of the
/// interruption that waits for you, with the [model] it names; and [at],
/// when it began, null for one its record doesn't date.
typedef StandingStop = ({
  AgentStop? kind,
  InterruptionCause? cause,
  String? model,
  DateTime? at,
});

/// One step as it applies: the record as its parts move it, its effects,
/// and the cause its stand's change is told with.
final class _Step {
  _Step(this.before, this.move, this.world) : record = before;

  final AgentRecord before;
  final AgentMove move;
  final AgentWorld world;
  AgentRecord record;
  final effects = <AgentEffect>[];

  /// A command's or a rule's own cause for where the agent goes; the
  /// move's when null.
  Cause? cause;

  /// Whether a move failed in this step: its record dated at it.
  bool moveFailed = false;

  DateTime get now => world.now;

  /// Whether Pause all was pulled again since the pull [move] answers (S776).
  bool get overtaken => switch (move.answers) {
    final pull? => pull != world.pull,
    null => false,
  };

  /// [AgentRecord.nothingToResume], as this step has the record.
  bool get nothingToResume =>
      record.nothingToResume(workWaits: world.workWaits);

  /// Where [line], one of its chat's transcripts', stands for its live
  /// terminal (S674), or for [terminal], which may have ended (S857); with
  /// none, where this step does, past each line read by now
  /// ([AgentWorld.readTo]). A line of a transcript its terminal's agent was
  /// never on is from before that terminal, as an earlier session's of a chat
  /// started fresh: it stands before every line of its own.
  Place place([TranscriptPlace? line, String? terminal]) {
    final t = terminal == null
        ? record.liveTerminal
        : record.terminalAt(terminal);
    if (t == null) return Place.start;
    // One that ended with another since went on to no transcript.
    final on = t.id == record.latestTerminal?.id ? _listed(t) : t.transcripts;
    final at = line ?? world.readTo;
    if (at == null) {
      return t.newest.isAfter(Place.start) ? t.newest : Place.start;
    }
    final nth = on.lastIndexOf(at.path);
    if (nth >= 0) return Place(nth, at.offset);
    return line == null ? Place.start : Place.before(at.offset);
  }

  /// The transcripts of [t], its live terminal, those its agent moved to
  /// since listed too, one it went back to again ([AgentWorld.transcripts]).
  List<String> _listed(TerminalRec t) {
    final on = t.listing(world.transcripts);
    if (on.length == t.transcripts.length) return t.transcripts;
    terminal(t.copyWith(transcripts: on));
    return on;
  }

  /// Where [line], a message's its transcripts hold ([Took]), stands for
  /// [terminal], as [place] has it. One from before its launch resumed that
  /// transcript stands before every line of its own, whoever reads it whole
  /// (S857): it's no message's typed since, the same words or not.
  Place placeOfTook(TranscriptPlace? line, String terminal) =>
      line != null &&
          (record.terminalAt(terminal)?.isBeforeLaunch(line) ?? false)
      ? Place.before(line.offset)
      : place(line, terminal);

  AgentStand get stand => record.stand;

  /// The next id from the record's one counter.
  int id() {
    final id = record.nextId;
    record = record.copyWith(nextId: id + 1);
    return id;
  }

  void effect(AgentEffect effect) => effects.add(effect);

  /// [move]'s timer: asked as an effect, its deadline for the record that
  /// waits.
  Deadline arm(Duration after, AttemptMove move) {
    effects.add(After(after, move));
    return Deadline(move, now.add(after));
  }

  /// A new operation (a move, a pause, a compaction) counts the attempt
  /// up: an older launch still waiting is over, its wait gone, and so is a
  /// move whose agent reported nothing ([AgentRecord.silentMove]).
  int pass() {
    leaveSilent();
    final attempt = record.attempt + 1;
    record = record.copyWith(
      attempt: attempt,
      launches: [
        for (final it in record.launches)
          it.waits ? it.copyWith(over: true, deadline: null) : it,
      ],
    );
    return attempt;
  }

  /// Its move whose agent told nothing, or asks something as it starts, if
  /// one is open, is over ([AgentRecord.silentMove]; S604, S677), and so is
  /// its launch's wait: it was in, so the pause it came from is over too, and
  /// what it took waits for the next one.
  void leaveSilent() {
    final move = record.silentMove;
    if (move == null) return;
    moveRec(move.copyWith(phase: MovePhase.over));
    if (record.launchOf(move.attempt) case final it? when it.waits) {
      launch(it.copyWith(over: true, deadline: null));
    }
    giveBack(move);
    dropPauses();
  }

  /// What [move]'s launch took waits for the next, unless newer came
  /// meanwhile.
  void giveBack(MoveRec move) {
    final choices = record.choices;
    record = record.copyWith(
      choices: choices.copyWith(
        pick: choices.pick ?? move.pick,
        role: choices.role ?? move.role,
      ),
    );
  }

  /// Its pauses done are behind it: it stands paused by none.
  void dropPauses() => record = record.copyWith(
    pauses: [
      for (final it in record.pauses)
        if (it.phase != PausePhase.done) it,
    ],
  );

  // Each kind's record, opened or changed by its id.

  void launch(LaunchRec it) =>
      record = record.copyWith(launches: _put(record.launches, it));

  void terminal(TerminalRec it) =>
      record = record.copyWith(terminals: _put(record.terminals, it));

  void turn(TurnRec it) =>
      record = record.copyWith(turns: _put(record.turns, it));

  void ask(AskRec it) => record = record.copyWith(asks: _put(record.asks, it));

  void batch(HeldBatch it) =>
      record = record.copyWith(batches: _put(record.batches, it));

  void compaction(CompactionRec it) =>
      record = record.copyWith(compactions: _put(record.compactions, it));

  void moveRec(MoveRec it) =>
      record = record.copyWith(moves: _put(record.moves, it));

  void pause(PauseRec it) =>
      record = record.copyWith(pauses: _put(record.pauses, it));

  void interruption(InterruptionRec it) =>
      record = record.copyWith(interruptions: _put(record.interruptions, it));

  void versionMove(VersionRec it) =>
      record = record.copyWith(versionMoves: _put(record.versionMoves, it));

  /// [it], of whichever kind, opened or changed by its id.
  void put(AgentRec it) => switch (it) {
    final LaunchRec it => launch(it),
    final TerminalRec it => terminal(it),
    final TurnRec it => turn(it),
    final AskRec it => ask(it),
    final HeldBatch it => batch(it),
    final CompactionRec it => compaction(it),
    final MoveRec it => moveRec(it),
    final PauseRec it => pause(it),
    final InterruptionRec it => interruption(it),
    final VersionRec it => versionMove(it),
  };

  /// Closes its open interruption.
  void closeInterruption() {
    if (record.openInterruption case final it?) {
      interruption(it.copyWith(phase: InterruptionPhase.closed));
    }
  }

  /// The step's end: the closed records no longer needed go, its stand's
  /// change is logged, dated and told why.
  Moved finish(AgentRecord? reported) {
    // The message this step's line shows went in, by its ask alone (S857).
    if (move case Took(
      :final line?,
      draws: true,
      :final at,
      :final place,
      :final queued,
    )) {
      for (final it in record.asks) {
        final was = before.asks.where((was) => was.id == it.id).firstOrNull;
        if (queued
            ? it.queuedAt != null && was?.queuedAt == null
            : it.line != null && was?.line == null) {
          effect(
            WentIn(
              it.id,
              terminal: it.terminal,
              line: line,
              at: at,
              held: it.held,
              send: it.send,
              queued: queued,
              place: place,
            ),
          );
        }
      }
    }
    // Each message the app sent with its id that its own line proved
    // typed in this step (S307), before the closed asks go.
    for (final it in record.asks) {
      if (it case AskRec(
        :final send?,
        :final line?,
      ) when before.asks.every((was) => was.id != it.id || was.line == null)) {
        effect(SendTyped(send, line));
      }
    }
    // Each message that went in with no line that draws it (S752).
    for (final it in record.asks) {
      if (_wentInUnseen(it)) {
        effect(
          WentInUnseen(
            it.id,
            at: _unseenAt(it),
            form: it.form,
            send: it.send,
            held: it.held,
            after: it.awaits ? it.from ?? Place.start : null,
          ),
        );
      }
    }
    if (world.marked.isNotEmpty) {
      for (final it in record.asks) {
        if (it.gives != null && world.marked.contains(it.id)) {
          ask(it.copyWith(marked: true));
        }
      }
    }
    final proved = {
      for (final it in record.asks)
        if (it.line != null) it.id,
    };
    record = _kept(record);
    // Each send that stands with no line, which none comes for any more.
    for (final was in before.asks) {
      if (was case AskRec(:final send?, awaits: true)
          when was.phase != AskPhase.refused &&
              !proved.contains(was.id) &&
              !record.asks.any((it) => it.id == was.id && it.awaits)) {
        effect(Lineless(send));
      }
    }
    final from = before.stand;
    final to = record.stand;
    if (before.liveTerminal != null &&
        record.liveTerminal == null &&
        to is! Ended &&
        !_ownLaunchLost()) {
      record = record.copyWith(pausedAt: now);
    } else if (moveFailed && (to is Paused || to is Interrupted)) {
      record = record.copyWith(pausedAt: now);
    }
    if (to is Ended && from is! Ended) {
      record = record.copyWith(endedAt: now);
    } else if (from is Ended && to is! Ended) {
      // Back from its end, as a late terminal of its first launch brings
      // it (S168).
      record = record.copyWith(endedAt: null);
    }
    final logs = <MoveLog>[];
    if (from != to) {
      final why = cause ?? move.cause;
      final sameMove =
          from is Moving &&
          to is Moving &&
          before.openMove?.id == record.openMove?.id;
      final samePause =
          from is Pausing &&
          to is Pausing &&
          before.openPause?.id == record.openPause?.id;
      if (!sameMove && !samePause) {
        record = record.copyWith(since: now, cause: why);
      }
      logs.add(
        MoveLog(
          move: move.name,
          cause: why,
          at: now,
          from: before.phase,
          to: record.phase,
        ),
      );
    } else if (!move.turn) {
      // Every move but the turn's own is logged, its record moved or not.
      logs.add(
        MoveLog(
          move: move.name,
          cause: move.cause,
          at: now,
          from: before.phase,
          to: record.phase,
        ),
      );
    }
    return Moved(
      record,
      logs: logs,
      effects: List.unmodifiable(effects),
      stores: jsonEncode(before.toJson()) != jsonEncode(record.toJson()),
      reported: reported,
    );
  }

  /// Whether [it], a message's ask, closed in this step as one that went in
  /// with no line that draws it (S752): taken with none, or typed for sure
  /// and closed by a later message's take (S207).
  bool _wentInUnseen(AskRec it) {
    if (!it.isMessage || it.open || it.line != null) return false;
    final was = before.asks.where((was) => was.id == it.id).firstOrNull;
    if (was == null || was.awaits || !was.open && !was.unread) return false;
    return switch (it.phase) {
      AskPhase.answered => true,
      AskPhase.superseded => was.phase == AskPhase.typed && !it.unsure,
      _ => false,
    };
  }

  /// When [it], which went in with no line that draws it, did, as its chat
  /// stands it (S752): as it was typed, at its agent's rest; typed as its
  /// agent worked, by the end of that turn, or just before the turn begun
  /// since.
  DateTime _unseenAt(AskRec it) {
    final at = it.at ?? now;
    final t = record.terminalAt(it.terminal);
    if (it.midTurnAt == null || t == null) return at;
    if (t.begunAt case final begun? when begun.isAfter(at)) {
      return begun.subtract(const Duration(milliseconds: 1));
    }
    if (t.endedAt case final ended? when ended.isAfter(at)) return ended;
    return at;
  }

  /// Whether the terminal that closed was its open move's own, lost while
  /// it joined: the move waits for its replay, its record dated as before.
  bool _ownLaunchLost() {
    final move = record.openMove;
    final closed = before.liveTerminal;
    return move != null &&
        closed != null &&
        record.launchOf(move.attempt)?.terminal == null &&
        closed.label == move.attempt;
  }
}

List<T> _put<T extends AgentRec>(List<T> list, T it) {
  final index = list.indexWhere((other) => other.id == it.id);
  if (index < 0) return [...list, it];
  return [...list]..[index] = it;
}

/// What a step keeps of [record]: every open record, the newest of each
/// kind (an ask's by what it types), and a refused held batch until it
/// goes (A1's retention); and the pause or the move that took its latest
/// terminal's end, by which that end stays read (S751): without it, the end
/// would read as its agent's own. An interruption is the newest alone: a
/// newer failure takes the place of the one before it, open or closed. A move
/// to another agent stays until that one has its first message, and with it
/// the last terminal of the agent it left (S738; [MoveRec.leftOn]). So does a
/// message's ask that closed with no line of it ([AskRec.unread]), and its
/// terminal with it, until its line is read, or none can come.
AgentRecord _kept(AgentRecord record) {
  final latest = record.latestTerminal?.id;
  final moving = record.stillMoving;
  List<T> keep<T extends AgentRec>(
    List<T> list, {
    int? too,
    bool Function(T it)? reads,
  }) {
    if (list.isEmpty) return list;
    final newest = list.map((it) => it.id).reduce((a, b) => a > b ? a : b);
    final kept = [
      for (final it in list)
        if (it.open ||
            it.id == newest ||
            it.id == too ||
            (reads?.call(it) ?? false) ||
            (latest != null &&
                switch (it) {
                  PauseRec(:final took) ||
                  MoveRec(:final took) => took == latest,
                  _ => false,
                }))
          it,
    ];
    return kept.length == list.length ? list : kept;
  }

  // Until its transcripts were read to their end since it ended, or another
  // terminal came and went: what they show may be one's own line (S857;
  // [ReadToEnd]).
  final reads = {
    for (final it in record.terminals.reversed.take(2)) it.address,
  };
  final unread = {
    for (final it in record.asks)
      if (it.unread && reads.contains(it.terminal)) it.terminal,
  };
  final asks = [
    for (final it in record.asks)
      if (it.open ||
          it.unread && unread.contains(it.terminal) ||
          it.gives != null ||
          it.id ==
              record.asks
                  .where((other) => other.what == it.what)
                  .map((other) => other.id)
                  .reduce((a, b) => a > b ? a : b))
        it,
  ];
  return record.copyWith(
    launches: keep(record.launches),
    terminals: keep(
      record.terminals,
      too: moving?.leftOn,
      reads: (it) => unread.contains(it.address),
    ),
    turns: keep(record.turns),
    asks: asks.length == record.asks.length ? record.asks : asks,
    batches: keep(record.batches),
    compactions: keep(record.compactions),
    moves: keep(record.moves, too: moving?.id),
    pauses: keep(record.pauses),
    interruptions: record.interruptions.length < 2
        ? record.interruptions
        : [record.interruptions.last],
    versionMoves: keep(record.versionMoves),
  );
}
