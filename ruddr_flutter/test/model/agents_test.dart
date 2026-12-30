import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/agents.dart';

// The agents as the server's registry describes them, in its order (A147):
// a sentence names them in that order, and what runs on an agent none
// chose runs on the first that's on the PC and signed in (A652), as the
// server says it too (agents_here_test.dart).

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

  group("Given a PC with all four of the registry's agents, signed in,", () {
    final agents = FakeAgents.on(
      here: {
        AgentKind.claude,
        AgentKind.codex,
        FakeAgents.antigravity.kind,
        FakeAgents.grok.kind,
      },
    );

    test('when a start names no agent, '
        'then it runs on Claude, the first.', () {
      expect(agentOn(null, agents), AgentKind.claude);
    });

    test('when a start names Codex, '
        'then it runs on Codex.', () {
      expect(agentOn(AgentKind.codex, agents), AgentKind.codex);
    });
  });

  group("Given a PC with Codex alone, of the registry's four,", () {
    final agents = FakeAgents.on(here: {AgentKind.codex});

    test('when a start names no agent, '
        'then it runs on Codex.', () {
      expect(agentOn(null, agents), AgentKind.codex);
    });

    test('when a start names Claude, '
        'then it runs on Codex.', () {
      expect(agentOn(AgentKind.claude, agents), AgentKind.codex);
    });
  });

  test(
    "Given a PC with Codex and Grok, of the registry's four, Codex signed out, "
    'when a start names no agent, '
    'then it runs on Grok, the first signed in.',
    () {
      final agents = FakeAgents.on(
        here: {AgentKind.codex, FakeAgents.grok.kind},
        signedOut: {AgentKind.codex},
      );

      expect(agentOn(null, agents), FakeAgents.grok.kind);
    },
  );

  test('Given a PC with Codex and Grok, both signed out, '
      'when a start names no agent, '
      'then it runs on Codex, the first of the two.', () {
    final agents = FakeAgents.on(
      here: {AgentKind.codex, FakeAgents.grok.kind},
      signedOut: {AgentKind.codex, FakeAgents.grok.kind},
    );

    expect(agentOn(null, agents), AgentKind.codex);
  });

  test("Given a PC with none of the registry's agents, "
      'when a start names Codex, '
      'then it stands on Codex, whose start says why it fails.', () {
    final agents = FakeAgents.on(here: {});

    expect(agentOn(AgentKind.codex, agents), AgentKind.codex);
  });

  test(
    "Given a server from before A652, which doesn't say which agents its PC has, "
    'when a start names Codex, '
    'then it runs on Codex.',
    () {
      expect(agentOn(AgentKind.codex, FakeAgents.registry), AgentKind.codex);
    },
  );
}
