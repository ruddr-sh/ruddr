import 'package:ruddr_server/src/claude/claude_keeps.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:test/test.dart';

/// What the agents keep by a folder's path, found for the server's user as
/// the system's reader tells it (S271), never read from `/proc` apart.
void main() {
  test(
    'Given the server\'s environment naming /scratch/tmp as Claude\'s temporary folder, '
    'when the agents\' keeps are found for the server\'s user, 1000, '
    'then Claude\'s scratchpads are kept in /scratch/tmp/claude-1000.',
    () {
      final keeps = AgentKeeps.of(
        {'CLAUDE_CODE_TMPDIR': '/scratch/tmp'},
        '/home/me',
        userId: 1000,
      );

      expect(
        keeps.agents.whereType<ClaudeKeeps>().single.temp,
        '/scratch/tmp/claude-1000',
      );
    },
  );
}
