import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The agent picked to take a chat over, as its record keeps it across a
/// restart and an update (S650, A526).
void main() {
  test(
    'Given Codex waiting to take a chat over on gpt-6.1-terra at high, as a server from before A526 kept it, '
    'when a server from A526 on reads it, '
    'then Codex waits on gpt-6.1-terra at high.',
    () {
      final next = NextChoice.fromJson({
        'kind': 'codex',
        'pick': {'model': 'gpt-6.1-terra', 'effort': 'high'},
        'chosen': true,
      });

      expect(
        next,
        const NextChoice(
          AgentKind.codex,
          model: 'gpt-6.1-terra',
          effort: 'high',
          chosen: true,
        ),
      );
    },
  );

  test(
    'Given Codex waiting to take a chat over at high alone, '
    'when its record is kept and read again, '
    'then Codex waits at high, on no model named.',
    () {
      const waiting = NextChoice(AgentKind.codex, effort: 'high');

      final read = NextChoice.fromJson(waiting.toJson());

      expect(read, waiting);
    },
  );
}
