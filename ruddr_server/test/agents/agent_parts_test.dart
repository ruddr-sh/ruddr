import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// What each agent's own parts give the pieces that use them (S180;
/// other-agents.md, *What each agent offers*): a piece types what the
/// part gives, never a command of its own, and the subscriptions' rows
/// are the agent's the registry names, whatever its order.
void main() {
  test(
    'Given Claude\'s program, '
    'when it gives the line its compaction with the focus "the parser" types, '
    'then the line is /compact with the focus as its instructions.',
    () {
      expect(
        programOf(AgentKind.claude)!.compactLine('the parser'),
        '/compact the parser',
      );
    },
  );

  test(
    'Given Codex\'s program, '
    'when it gives the line its compaction with the focus "the parser" types, '
    'then the line is a bare /compact, the focus left out of it.',
    () {
      expect(programOf(AgentKind.codex)!.compactLine('the parser'), '/compact');
    },
  );

  test(
    'Given Claude\'s program, '
    'when it gives the keys that pull its queue back into a box of 2 lines, '
    'then they are Up, then Ctrl+U and Backspace twice.',
    () {
      expect(programOf(AgentKind.claude)!.queuePull!.keysFor(2), [
        'up',
        'ctrl+u',
        'backspace',
        'ctrl+u',
        'backspace',
      ]);
    },
  );

  test(
    'Given the subscriptions Ruddr keeps, whose rows hold Claude\'s tokens, '
    'when the agent they belong to is read, '
    'then it is Claude, whose program takes a credential by process.',
    () {
      expect(subscribedAgent, AgentKind.claude);
      expect(programOf(subscribedAgent)!.credentialVariable, isNotNull);
    },
  );
}
