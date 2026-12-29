import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// A record that holds a name in each place one can stand (S888), its agent
/// at rest, every piece of its work over: what a newer Ruddr's stranger is
/// put in the places of, one at a time ([withEachStranger]).
///
/// A new place for a name goes in here too: the names the records are read
/// by are checked against it (newer_names_test).
AgentRecord recordOfEveryName(DateTime at) => AgentRecord(
  since: at,
  cause: const Cause(Asker.you, 'Pause'),
  kind: AgentKind.claude,
  attempt: 9,
  nextId: 60,
  pausedAt: at,
  choices: const Choices(
    pickBy: Asker.agent,
    roleBy: Asker.agent,
    relaunch: RelaunchCause.newCli,
    relaunchWhy: 'new CLI 2.1.330',
    owes: OwedLaunch.behind,
    next: NextChoice(AgentKind.codex, by: Asker.agent),
  ),
  launches: [
    LaunchRec(
      1,
      attempt: 1,
      comingIn: ComingIn.values.first,
      phase: LaunchPhase.ended,
      terminal: 't1',
      deadline: Deadline(const NoStatus(1), at),
      over: true,
    ),
  ],
  terminals: const [
    TerminalRec(
      2,
      address: 't1',
      phase: TerminalPhase.ended,
      session: true,
      firstStatus: true,
      closedSeq: 3,
    ),
  ],
  turns: const [TurnRec(4, terminal: 't1', phase: TurnPhase.ended)],
  asks: const [
    AskRec(
      5,
      what: Typing.message,
      terminal: 't1',
      phase: AskPhase.answered,
      ended: true,
    ),
  ],
  batches: const [HeldBatch(6, phase: BatchPhase.gone)],
  compactions: const [
    CompactionRec(
      7,
      attempt: 1,
      asks: [CompactionAsk(CompactionFor.you)],
      phase: CompactionPhase.compacted,
      tells: MoveKind.resume,
    ),
  ],
  moves: [
    for (final (index, from) in <AgentStand>[
      Starting(comingIn: ComingIn.values.first),
      const Running(),
      const Compacting(CompactCause.you),
      const Interrupted(),
      const Stopped(StopWhy.gaveUp),
      const Moving(
        MoveKind.relaunch,
        from: Running(),
        step: MoveStep.stopping,
      ),
      const Pausing(
        PauseCause.you,
        goal: PauseGoal.paused,
        step: PauseStep.turnEnd,
        back: Running(),
      ),
      const Paused(PauseCause.you),
      const Ended(),
    ].indexed)
      MoveRec(
        10 + index,
        attempt: 1,
        kind: MoveKind.resume,
        from: from,
        step: MoveStep.joining,
        phase: MovePhase.done,
        next: const NextChoice(AgentKind.codex, by: Asker.agent),
        left: AgentKind.codex,
      ),
  ],
  interruptions: [
    InterruptionRec(
      30,
      interruption: Interruption(cause: InterruptionCause.capacity),
      phase: InterruptionPhase.closed,
      ended: const {RestartEnded.turn, RestartEnded.commands},
    ),
  ],
  versionMoves: [
    VersionRec(
      31,
      target: '2.1.330',
      foundAt: at,
      phase: VersionPhase.settled,
    ),
  ],
  pauses: [
    PauseRec(
      40,
      attempt: 9,
      cause: PauseCause.you,
      goal: PauseGoal.paused,
      step: PauseStep.stop,
      phase: PausePhase.done,
      at: at,
    ),
  ],
  forYou: ForYou(ForYouKind.answer, at),
);

/// [json] with [stranger] in the place of each of its words in turn, by where
/// that stands, as `pauses.0.step`: each name, and with them the texts beside
/// them, which any word fits. A time is no word.
Map<String, Object?> withEachStranger(Object? json, String stranger) {
  final all = <String, Object?>{};
  void walk(Object? at, String place, Object? Function(Object? it) put) {
    String under(Object key) => place.isEmpty ? '$key' : '$place.$key';
    switch (at) {
      case final Map<Object?, Object?> map:
        for (final MapEntry(:key, :value) in map.entries) {
          walk(value, under(key!), (it) => put({...map, key: it}));
        }
      case final List<Object?> list:
        for (final (index, value) in list.indexed) {
          walk(value, under(index), (it) => put([...list]..[index] = it));
        }
      case final String word when DateTime.tryParse(word) == null:
        all[place] = put(stranger);
    }
  }

  walk(json, '', (it) => it);
  return all;
}
