import 'package:ruddr_server/src/generated/protocol.dart';

import '../chats/support/compaction_world.dart'
    show codexPrompt, codexTurnAborted, codexTurnEnd;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart' show codexIn;
import '../codex/support/codex_goals.dart';
import 'support/goals.dart';

/// Codex's goal on a resume (S534, S787), on the contract every agent that keeps
/// one holds: its own store tells it.
void main() => goalsContract(
  _CodexGoal(),
  resumeInput: '/goal resume',
  betweenTurns: const [],
);

/// Codex's goal, as S534's probe recorded it.
final class _CodexGoal extends GoalAgent {
  late CodexGoals _goals;
  late DateTime _setAt;
  late String _objective;

  @override
  AgentKind get kind => AgentKind.codex;

  @override
  Map<AgentKind, String> get homes => {AgentKind.codex: _goals.home};

  @override
  Future<void> start() async => _goals = await CodexGoals.start();

  @override
  Future<AgentView> launch(PauseWorld world, String session) =>
      codexIn(world, session: session, state: 'idle');

  void _stands(String session, String status, DateTime at) => _goals.put(
    session,
    objective: _objective,
    status: status,
    setAt: _setAt,
    changedAt: at,
  );

  @override
  List<String> sets(String session, String objective, DateTime at) {
    _setAt = at;
    _objective = objective;
    _stands(session, 'active', at);
    return [
      codexGoalUpdated(at, objective: objective, status: 'active'),
      codexTurnStarts(at),
      codexGoalTurn('turn-${at.microsecondsSinceEpoch}', at),
    ];
  }

  @override
  List<String> endsTurn(String session, DateTime at) => [codexTurnEnd(at)];

  @override
  List<String> meets(String session, DateTime at) {
    _stands(session, 'complete', at);
    return [
      codexGoalUpdated(
        at,
        objective: _objective,
        status: 'complete',
        setAt: _setAt,
      ),
      codexTurnEnd(at),
    ];
  }

  @override
  List<String> stopped(String session, DateTime at) {
    _stands(session, 'paused', at);
    return [
      codexGoalUpdated(
        at,
        objective: _objective,
        status: 'paused',
        setAt: _setAt,
      ),
      codexTurnAborted(at),
    ];
  }

  @override
  List<String> takes(String session, String typed, DateTime at) {
    _stands(session, 'active', at);
    return [
      if (typed == '/goal resume')
        codexGoalNoteLine(
          'note-${at.microsecondsSinceEpoch}',
          'User set goal status: "active".',
          at,
        )
      else
        codexPrompt('took-${at.microsecondsSinceEpoch}', typed, at),
      codexTurnStarts(at),
    ];
  }
}
