import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';

/// The clock's start in the machine's tests.
final machineEpoch = DateTime.utc(2026, 11, 21, 9);

/// An agent's record driven through the machine as the service drives it
/// (S156): each move asked at [now] in [world], the record kept once moved,
/// every effect and log row kept in order.
final class AgentRun {
  AgentRun._(this.record, this.now, Moved first)
    : effects = [...first.effects],
      logs = [...first.logs];

  /// A chat launched on [kind], asked [by] you unless said: its record's
  /// first move, attempt 1, while Pause all stands with [allPaused].
  factory AgentRun.launched({
    AgentKind kind = AgentKind.claude,
    Asker by = Asker.you,
    bool allPaused = false,
  }) {
    final first =
        AgentMachine.first(
              FirstLaunch(kind, by: by),
              AgentWorld(now: machineEpoch, allPaused: allPaused),
            )
            as Moved;
    return AgentRun._(first.record, machineEpoch, first)..allPaused = allPaused;
  }

  /// A bring-in on [kind], its wait at [step], asked [by] you unless said,
  /// while Pause all stands with [allPaused].
  factory AgentRun.broughtIn(
    ComingIn step, {
    AgentKind kind = AgentKind.claude,
    Asker by = Asker.you,
    bool allPaused = false,
  }) {
    final first =
        AgentMachine.first(
              BringIn(kind, step: step, by: by),
              AgentWorld(now: machineEpoch, allPaused: allPaused),
            )
            as Moved;
    return AgentRun._(first.record, machineEpoch, first)..allPaused = allPaused;
  }

  /// One whose session ran nowhere as you brought it in (S944): at rest, no
  /// agent of its own yet.
  factory AgentRun.cameAtRest() {
    final first =
        AgentMachine.first(
              const BringInAtRest(AgentKind.claude),
              AgentWorld(now: machineEpoch),
            )
            as Moved;
    return AgentRun._(first.record, machineEpoch, first);
  }

  /// A launched one whose terminal [terminal] reported idle, its session
  /// known: Resting; with [leftRunning], that command of its running in the
  /// background still, which is work a pause ends (S783).
  factory AgentRun.restingOn(
    String terminal, {
    AgentKind kind = AgentKind.claude,
    String? leftRunning,
  }) => AgentRun.launched(kind: kind)
    ..askAll([
      Launched(1, terminal),
      SessionKnown(terminal),
      Reported(terminal, AgentState.idle),
      if (leftRunning != null) leaves(terminal, leftRunning),
    ]);

  /// [command] left running on [terminal], as its transcript's read tells it.
  static BackgroundRead leaves(String terminal, String command) =>
      BackgroundRead(
        terminal,
        running: {'${machineEpoch.toIso8601String()} $command'},
      );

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

  /// A resting one on [terminal] paused for [why], with [leftRunning] as
  /// [AgentRun.restingOn] has it: its pause compacted nothing, and its
  /// terminal ended.
  factory AgentRun.pausedFrom(
    String terminal, {
    PauseCause why = PauseCause.you,
    AgentKind kind = AgentKind.claude,
    String? leftRunning,
  }) {
    final run = AgentRun.restingOn(
      terminal,
      kind: kind,
      leftRunning: leftRunning,
    )..ask(Pause(why: why));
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

  /// The wall's clock, which [step] steps and [pass] moves on.
  DateTime now;

  /// How far the wall's clock is from the steady one its transcript is
  /// written by ([step]).
  var _stepped = Duration.zero;

  /// How many moves were asked, each past those before it at one moment.
  var _asked = 0;

  /// The path of the transcript its agent writes.
  static const transcript = '/scratch/atlas.jsonl';

  /// The transcripts its terminal's labels name, the one it's on last; none
  /// before its session named one, or once its terminal went.
  final transcripts = [transcript];

  /// Whether a rename holds its project.
  bool projectHeld = false;

  /// Its terminals hc hasn't answered for yet ([AgentWorld.answering]).
  Set<String> answering = const {};

  /// Whether its coordinator's pause takes its team.
  bool teamPausing = false;

  /// Whether the members of its team still pause for it, a coordinator's.
  bool membersPausing = false;

  /// Whether Pause all stands: it holds a chat, this one or another (S696).
  bool allPaused = false;

  /// Pause all's latest pull, by its count (S776).
  int pull = 0;

  /// Whether work waits for it outside its record: a unit, a member's ask, a
  /// wake or a routine (S783).
  bool workWaits = false;

  /// Whether its session has had a turn, as its transcripts tell.
  bool hadTurn = false;

  /// Whether its chat's compaction switch is on (compaction-path/p3 A).
  bool compacts = true;

  /// Whether you turned that switch off, whatever its agent's default
  /// (S708).
  bool compactionOff = false;

  /// Whether its context is over the threshold and its last turn more than an
  /// hour ago (S708).
  bool comesBackLarge = false;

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

  AgentWorld get world => _worldAt(now);

  /// The world as [move] is told: its transcript read to the line that
  /// tells it, one written as it's dated, and now for any other.
  AgentWorld _worldOf(AgentMove move) => _worldAt(switch (move) {
    Typed(:final at?) ||
    Took(:final at) ||
    Pulled(:final at?) ||
    TurnBegan(:final at) ||
    TurnEnded(:final at?) ||
    TurnFailed(interruption: Interruption(lastAt: final at?)) ||
    Compacted(:final at?) ||
    AsksRead(endedAt: final at) ||
    Handed(:final at) => at,
    _ => now,
  });

  AgentWorld _worldAt(DateTime at) => AgentWorld(
    now: now,
    readTo: _placeOf(at),
    transcripts: transcripts,
    projectHeld: projectHeld,
    answering: answering,
    teamPausing: teamPausing,
    membersPausing: membersPausing,
    // It stands while it holds this one, whatever else it holds.
    allPaused: allPaused || AgentMachine.rowOf(record).inPauseAll,
    pull: pull,
    workWaits: workWaits,
    hadTurn: hadTurn,
    compacts: compacts,
    compactionOff: compactionOff,
    comesBackLarge: comesBackLarge,
    subscriptionOut: subscriptionOut,
    windows: windows,
    model: model,
  );

  /// Where what's written or done at [at] stands: in the order of the
  /// steady clock, and of one moment, in the order asked.
  TranscriptPlace _placeOf(DateTime at) => TranscriptPlace(
    transcripts.lastOrNull ?? transcript,
    at.subtract(_stepped).difference(machineEpoch).inMilliseconds * 1000000 +
        _asked,
  );

  /// Where a line its transcript gets now stands, past those before it.
  TranscriptPlace writtenNow() {
    _asked++;
    return _placeOf(now);
  }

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
    _asked++;
    final asked = AgentMachine.ask(record, move, _worldOf(move));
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

  /// Steps the wall's clock by [by], no time passing.
  void step(Duration by) {
    now = now.add(by);
    _stepped += by;
  }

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

/// [record] as a server before S770 stored it: no terminal of it says
/// whether its session had nothing in it (TerminalRec.blank).
AgentRecord storedBeforeS770(AgentRecord record) {
  final json = (jsonDecode(jsonEncode(record.toJson())) as Map)
      .cast<String, Object?>();
  for (final terminal in (json['terminals'] as List).cast<Map>()) {
    terminal.remove('blank');
  }
  return AgentRecord.fromJson(json);
}

/// [record] as a server before S674 stored it, each line and typing by its
/// date alone: a turn with that of the ask that began it, or its own
/// line's, and no place anywhere.
AgentRecord storedBeforeS674(AgentRecord record) {
  final json = (jsonDecode(jsonEncode(record.toJson())) as Map)
      .cast<String, Object?>();
  List<Map<String, Object?>> of(String key) => [
    for (final it in json[key] as List? ?? const [])
      (it as Map).cast<String, Object?>(),
  ];
  final asks = {for (final ask in of('asks')) ask['id']: ask};
  for (final turn in of('turns')) {
    if (asks[turn.remove('ask')] case final ask?) turn['at'] = ask['at'];
    turn.remove('begunIn');
  }
  for (final ask in asks.values) {
    ['from', 'queuedIn', 'takenIn'].forEach(ask.remove);
  }
  for (final terminal in of('terminals')) {
    if (terminal['readTo'] != null) terminal['readTo'] = terminal['readToAt'];
    ['transcripts', 'begunIn', 'endedIn', 'readToAt'].forEach(terminal.remove);
    (terminal['holdsFrom'] as Map?)?.remove('place');
    if (terminal['proven'] case final Map<Object?, Object?> proven) {
      terminal['proven'] = {
        for (final line in proven.keys) line: '2026-11-21T09:00:00.000Z',
      };
    }
  }
  for (final compaction in of('compactions')) {
    compaction.remove('typedIn');
  }
  return AgentRecord.fromJson(json);
}
