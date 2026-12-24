import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// The clock's start in the machine's tests.
final machineEpoch = DateTime.utc(2026, 11, 21, 9);

/// An agent's record driven through the machine as the service drives it
/// (S156): each move asked at [now] in [world], the record kept once moved,
/// every effect and log row kept in order.
final class AgentRun {
  AgentRun._(this.record, this.now, Moved first)
    : effects = [...first.effects],
      logs = [...first.logs];

  /// A chat launched on [kind]: its record's first move, attempt 1.
  factory AgentRun.launched({AgentKind kind = AgentKind.claude}) {
    final first =
        AgentMachine.first(FirstLaunch(kind), AgentWorld(now: machineEpoch))
            as Moved;
    return AgentRun._(first.record, machineEpoch, first);
  }

  /// A bring-in on [kind], its wait at [step].
  factory AgentRun.broughtIn(
    ComingIn step, {
    AgentKind kind = AgentKind.claude,
  }) {
    final first =
        AgentMachine.first(
              BringIn(kind, step: step),
              AgentWorld(now: machineEpoch),
            )
            as Moved;
    return AgentRun._(first.record, machineEpoch, first);
  }

  /// A launched one whose terminal [terminal] reported idle, its session
  /// known: Resting.
  factory AgentRun.restingOn(
    String terminal, {
    AgentKind kind = AgentKind.claude,
  }) => AgentRun.launched(kind: kind)
    ..askAll([
      Launched(1, terminal),
      SessionKnown(terminal),
      Reported(terminal, AgentState.idle),
    ]);

  /// A resting one on [terminal] given a task, which it works on.
  factory AgentRun.workingOn(
    String terminal, {
    AgentKind kind = AgentKind.claude,
  }) => AgentRun.restingOn(terminal, kind: kind)
    ..askAll([
      Typed(terminal),
      LaneAnswered(terminal),
      Reported(terminal, AgentState.working),
    ]);

  /// A working one on [terminal] whose Allow? waits for you.
  factory AgentRun.blockedOn(String terminal) =>
      AgentRun.workingOn(terminal)
        ..ask(Reported(terminal, AgentState.blocked, asks: true));

  /// A working one on [terminal] whose turn ended short on [interruption],
  /// hc saying idle.
  factory AgentRun.interruptedOn(String terminal, Interruption interruption) =>
      AgentRun.workingOn(terminal)..askAll([
        TurnFailed(terminal, interruption),
        Reported(terminal, AgentState.idle),
      ]);

  /// A resting one on [terminal] paused for [why]: its pause compacted
  /// nothing, and its terminal ended.
  factory AgentRun.pausedFrom(
    String terminal, {
    PauseCause why = PauseCause.you,
    AgentKind kind = AgentKind.claude,
  }) {
    final run = AgentRun.restingOn(terminal, kind: kind)..ask(Pause(why: why));
    return run..askAll([
      PauseCompacts(run.attempt, compacts: false),
      ProcessEnded(terminal),
    ]);
  }

  /// A resting one on [terminal] whose process ended with [exitCode], its
  /// session kept.
  factory AgentRun.endedFrom(String terminal, {required int? exitCode}) =>
      AgentRun.restingOn(terminal)
        ..ask(ProcessEnded(terminal, exitCode: exitCode));

  AgentRecord record;
  DateTime now;

  /// Whether a rename holds its project.
  bool projectHeld = false;

  /// Whether its coordinator's pause takes its team.
  bool teamPausing = false;

  /// Whether its session has had a turn, as its transcripts tell.
  bool hadTurn = false;

  /// Whether its chat's compaction switch is on (compaction-path/p3 A).
  bool compacts = true;

  /// Whether the subscription its process runs on has no room now (S219).
  bool subscriptionOut = false;

  /// The auto-compact windows its agent's settings save now (S596); none
  /// for an agent whose sessions take none by a command.
  CompactWindows? windows;

  /// The model its session runs on now, by its id (S596).
  String? model;

  /// Every effect asked, in order.
  final List<AgentEffect> effects;

  /// Every log row, in order.
  final List<MoveLog> logs;

  AgentWorld get world => AgentWorld(
    now: now,
    projectHeld: projectHeld,
    teamPausing: teamPausing,
    hadTurn: hadTurn,
    compacts: compacts,
    subscriptionOut: subscriptionOut,
    windows: windows,
    model: model,
  );

  /// The attempt under way.
  int get attempt => record.attempt;

  /// The id of the latest typing it asked, as its reports name it.
  int get lastAsk => record.lastAsk!;

  /// The id of the latest held batch, as its held typing and its
  /// `HeldGone` name it.
  int get lastBatch => record.lastBatch!;

  AgentPhase get phase => record.phase;

  /// Asks [move], keeping what it moved.
  Asked ask(AgentMove move) {
    final asked = AgentMachine.ask(record, move, world);
    if (asked case Moved(:final record, :final effects, :final logs)) {
      this.record = record;
      this.effects.addAll(effects);
      this.logs.addAll(logs);
    }
    return asked;
  }

  /// Asks each of [moves], in order.
  void askAll(Iterable<AgentMove> moves) {
    for (final move in moves) {
      ask(move);
    }
  }

  /// Lets [by] pass.
  void pass(Duration by) => now = now.add(by);

  /// The server's restart: the record read back from what's stored, then
  /// told hc's [terminals], those it keeps [finished], and the messages a
  /// server before S168 [held] for it, on disk alone.
  Asked restart(
    List<HcTerminal> terminals, {
    List<HcTerminal> finished = const [],
    bool sessionHeld = false,
    int held = 0,
  }) {
    record = AgentRecord.fromJson(
      (jsonDecode(jsonEncode(record.toJson())) as Map).cast(),
    );
    return ask(
      Recovered(
        terminals,
        finished: finished,
        sessionHeld: sessionHeld,
        held: held,
      ),
    );
  }

  /// hc coming back while the server runs, its record as it holds it,
  /// then told hc's [terminals], and those it keeps [finished] (S147).
  Asked hcBack(
    List<HcTerminal> terminals, {
    List<HcTerminal> finished = const [],
  }) => ask(Recovered(terminals, finished: finished, restart: false));
}

/// An interruption auto resume keeps for [cause], read at [at].
Interruption interruptionOf(InterruptionCause cause, DateTime at) =>
    Interruption(
      cause: cause,
      since: at,
      lastAt: at,
      attempt: 0,
      nextTryAt: at.add(const Duration(minutes: 1)),
    );

/// [record] as a server before S220 stored it: its asks waiting in
/// Claude's queue with no time of their queueing (AskRec.queuedAt).
AgentRecord storedBeforeS220(AgentRecord record) {
  final json = (jsonDecode(jsonEncode(record.toJson())) as Map)
      .cast<String, Object?>();
  for (final ask in (json['asks'] as List? ?? const []).cast<Map>()) {
    ask.remove('queuedAt');
  }
  return AgentRecord.fromJson(json);
}
