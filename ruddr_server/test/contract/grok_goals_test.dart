import 'package:ruddr_server/src/generated/protocol.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart' show grokIn;
import '../grok/support/grok_lines.dart' show grokTurn, grokUser;
import '../transcripts/support/goal_lines.dart'
    show grokGoal, grokGoalEnded, grokGoalStep;
import 'support/goals.dart';

/// Grok's goal on a resume (S787), on the contract every agent that keeps one
/// holds: its stop pauses it as your `/goal pause` does, so Ruddr's own record
/// alone tells its pause from yours.
void main() => goalsContract(
  _GrokGoal(),
  resumeInput: '/goal resume',
  betweenTurns: ['/goal resume'],
);

/// Grok's goal, as its mirror writes it (S530's and S541's probes).
final class _GrokGoal extends GoalAgent {
  @override
  AgentKind get kind => AgentKind.grok;

  @override
  String? get writing => 'Responding';

  @override
  Future<AgentView> launch(PauseWorld world, String session) =>
      grokIn(world, session: session, state: 'idle');

  late String _objective;
  var _item = 10;
  var _turn = 1;

  @override
  List<String> sets(String session, String objective, DateTime at) {
    _objective = objective;
    return [
      grokUser(session, ++_item, '/goal $objective', at),
      grokGoal(objective: objective, status: 'active'),
    ];
  }

  @override
  List<String> endsTurn(String session, DateTime at) => [
    grokTurn(session, ++_turn, at),
  ];

  @override
  List<String> meets(String session, DateTime at) => [
    grokGoal(objective: _objective, status: 'complete'),
    grokTurn(session, ++_turn, at),
  ];

  @override
  List<String> stopped(String session, DateTime at) => [
    grokGoalStep('g-1', at, step: 'paused', by: 'you'),
    grokGoal(objective: _objective, status: 'paused'),
    grokTurn(session, ++_turn, at),
  ];

  @override
  List<String> takes(String session, String typed, DateTime at) => [
    if (typed != '/goal resume') grokUser(session, ++_item, typed, at),
    grokGoalStep('g-1', at, step: 'resumed', by: 'you'),
    grokGoal(objective: _objective, status: 'active'),
  ];

  @override
  List<String> killed(String session, DateTime at) => [
    grokGoal(objective: _objective, status: 'paused'),
    grokGoalEnded('g-1', at),
  ];
}
