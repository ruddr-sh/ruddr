import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/agents.dart';

// The agents as the server's registry describes them, in its order (A147):
// a sentence names them in that order, and what runs on an agent none
// chose runs on the first.

void main() {
  test('Given the registry describing Claude, Codex and Plover, '
      "when a chat's agents Plover and Claude are named as whose, "
      "then they read Claude's and Plover's, in the registry's order.", () {
    final names = withPlover.namesOf([
      plover.kind,
      AgentKind.claude,
    ], suffix: "'s");

    expect(names, "Claude's and Plover's");
  });

  test('Given the registry describing Claude, Codex and Plover, '
      'when every agent is named, '
      'then they read Claude, Codex and Plover.', () {
    final names = withPlover.namesOf(withPlover.kinds);

    expect(names, 'Claude, Codex and Plover');
  });

  test('Given the registry describing Plover alone, '
      'when the agent a new chat runs on is read, '
      'then it is Plover.', () {
    const agents = Agents([plover]);

    expect(agents.first, plover.kind);
  });

  test('Given the registry not read yet, '
      'when Plover is described, '
      'then it stands as Agent, able to do nothing an agent may lack.', () {
    final agent = Agents.none.of(plover.kind);

    expect((agent.name, agent.can.isEmpty), ('Agent', true));
  });
}
