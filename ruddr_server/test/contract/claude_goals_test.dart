import 'package:ruddr_server/src/generated/protocol.dart';

import '../chats/support/compaction_world.dart'
    show claudeInterrupt, claudePrompt, claudeTurnEnd;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart' show claudeIn;
import '../transcripts/support/goal_lines.dart' show claudeGoalStatus;
import 'support/goals.dart';

/// Claude's goal on a resume (S787), on the contract every agent that keeps one
/// holds: with no `/goal resume`, it goes on with the turn of Ruddr's own line.
void main() => goalsContract(
  _ClaudeGoal(),
  resumeInput: '<ruddr-resume>\nContinue where you stopped.\n</ruddr-resume>',
);

/// Claude's goal, as L182's probe recorded it.
final class _ClaudeGoal extends GoalAgent {
  @override
  AgentKind get kind => AgentKind.claude;

  @override
  Future<AgentView> launch(PauseWorld world, String session) =>
      claudeIn(world, session: session, state: 'idle');

  late String _objective;

  @override
  List<String> endsTurn(String session, DateTime at) => [
    claudeTurnEnd('end-${at.microsecondsSinceEpoch}', at),
  ];

  @override
  List<String> meets(String session, DateTime at) => [
    claudeGoalStatus(
      'met-${at.microsecondsSinceEpoch}',
      at,
      condition: _objective,
      met: true,
    ),
    claudeTurnEnd('end-${at.microsecondsSinceEpoch}', at),
  ];

  @override
  List<String> sets(String session, String objective, DateTime at) => [
    claudeGoalStatus(
      'set-${at.microsecondsSinceEpoch}',
      at,
      condition: _objective = objective,
      met: false,
      sentinel: true,
    ),
  ];

  @override
  List<String> stopped(String session, DateTime at) => [
    claudeInterrupt('stop-${at.microsecondsSinceEpoch}', at),
  ];

  @override
  List<String> takes(String session, String typed, DateTime at) => [
    claudePrompt('took-${at.microsecondsSinceEpoch}', typed, at),
  ];
}
