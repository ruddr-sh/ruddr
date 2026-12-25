import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import 'agent_run.dart';

/// What a pause's and a resume's tests ask of a run and read of it, as the
/// service tells and runs them (S699, S708): mechanics alone.

/// Whether [run]'s pause ended [terminal].
bool ends(AgentRun run, String terminal) =>
    run.effects.contains(EndTerminal(terminal));

/// What [run] typed into [terminal], in order.
List<Typing> typingsOf(AgentRun run, String terminal) => [
  for (final effect in run.effects)
    if (effect case TypeIn(
      :final what,
      terminal: final into,
    ) when into == terminal)
      what,
];

/// A Claude in a turn its transcript began, on [terminal], hc saying it works.
AgentRun atWorkOn(String terminal, {AgentKind kind = AgentKind.claude}) {
  final run = AgentRun.restingOn(terminal, kind: kind);
  return run..askAll([
    TurnBegan(terminal, at: run.now),
    Typed(terminal, at: run.now),
    Reported(terminal, AgentState.working),
  ]);
}

/// [run]'s [terminal] gone at its pause's end, its transcript, read once more,
/// ending in a turn still open, with [calls] running in it.
void endsInTurn(
  AgentRun run,
  String terminal, {
  Set<String> calls = const {},
}) => run.askAll([
  ProcessEnded(terminal, killed: true),
  TranscriptsRead(lost: terminal, atRest: false, calls: calls, forLoss: true),
]);

/// [run]'s [terminal] gone at its pause's end, its transcript, read once more,
/// ending at rest.
void endsAtRest(AgentRun run, String terminal) => run.askAll([
  ProcessEnded(terminal, killed: true),
  TranscriptsRead(lost: terminal, atRest: true, forLoss: true),
]);

/// [run], on its way back, up and at rest on [terminal].
void upOn(AgentRun run, String terminal) => run.askAll([
  Launched(run.attempt, terminal),
  SessionKnown(terminal),
  Reported(terminal, AgentState.idle),
]);

/// [run] resumed by you on [terminal], up and at rest there.
void resumesOn(AgentRun run, String terminal) {
  run.ask(const Resume());
  upOn(run, terminal);
}

/// [run]'s `/compact`, asked last, handed to hc on [terminal], its agent at
/// work on it.
void compactsOn(AgentRun run, String terminal) {
  final ask = run.lastAsk;
  run.askAll([
    Handed(terminal, ask: ask, at: run.now),
    Typed(terminal, ask: ask),
    LaneAnswered(terminal, ask: ask),
    Reported(terminal, AgentState.working),
  ]);
}

/// [run]'s compaction under way on [terminal] done: its line in its
/// transcript, its agent at rest.
void compactedOn(AgentRun run, String terminal) => run.askAll([
  Compacted(terminal, at: run.now),
  Reported(terminal, AgentState.idle),
]);

/// [run]'s turn on [terminal] stopped by its agent's stop key, for its pause,
/// at [calls]: its transcript's line of it, then hc's word.
void stopsTurnOf(
  AgentRun run,
  String terminal, {
  Set<String> calls = const {},
}) => run.askAll([
  TurnEnded(terminal),
  TurnCut(run.attempt, stopped: true, calls: calls),
  TurnEnded(terminal, at: run.now),
  Reported(terminal, AgentState.idle),
]);
