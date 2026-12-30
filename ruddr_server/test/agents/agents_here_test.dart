import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/agents_here.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// Which agents a machine has, and which are signed in (A652): what a start
/// that names none, or one that isn't there, runs on, as the app says it too
/// (`ruddr_flutter/test/model/agents_test.dart`), and what each descriptor
/// tells of it.
void main() {
  /// A machine with [here] alone, [out] those of them whose login isn't in,
  /// null while none was read.
  AgentsHere machineWith(Set<AgentKind> here, {List<AgentKind>? out}) =>
      AgentsHere(
        has: here.contains,
        signedIn: (kind) => out == null ? null : !out.contains(kind),
      );

  group('Given a machine with all four agents, signed in,', () {
    final here = machineWith(AgentKind.values.toSet(), out: []);

    test('when a start names no agent, '
        'then it runs on Claude, the registry\'s first.', () {
      expect(here.first, AgentKind.claude);
    });

    test('when a start names Codex, '
        'then it runs on Codex.', () {
      expect(here.on(AgentKind.codex), AgentKind.codex);
    });
  });

  group('Given a machine with Codex alone,', () {
    final here = machineWith({AgentKind.codex}, out: []);

    test('when a start names no agent, '
        'then it runs on Codex.', () {
      expect(here.first, AgentKind.codex);
    });

    test('when a start names Claude, '
        'then it runs on Codex.', () {
      expect(here.on(AgentKind.claude), AgentKind.codex);
    });

    test(
      'when its agents are described, '
      'then Codex alone is there, signed in, and no login is told of the rest.',
      () {
        final described = descriptorsOf(null, here: here);

        expect(
          {
            for (final agent in described)
              agent.kind.name: '${agent.here} ${agent.signedIn}',
          },
          {
            'claude': 'false null',
            'codex': 'true true',
            'antigravity': 'false null',
            'grok': 'false null',
          },
        );
      },
    );
  });

  test('Given a machine with Codex, signed out, and Grok, '
      'when a start names no agent, '
      'then it runs on Grok, the first signed in.', () {
    final here = machineWith(
      {AgentKind.codex, AgentKind.grok},
      out: [AgentKind.codex],
    );

    expect(here.first, AgentKind.grok);
  });

  test('Given a machine with Codex and Grok, both signed out, '
      'when a start names no agent, '
      'then it runs on Codex, the first of the two.', () {
    final here = machineWith(
      {AgentKind.codex, AgentKind.grok},
      out: [AgentKind.codex, AgentKind.grok],
    );

    expect(here.first, AgentKind.codex);
  });

  test('Given a machine with Codex and Grok, no login read yet, '
      'when a start names no agent, '
      'then it runs on Codex, the first of the two.', () {
    final here = machineWith({AgentKind.codex, AgentKind.grok});

    expect(here.first, AgentKind.codex);
  });

  test('Given a machine with no agent, '
      'when a start names Codex, '
      'then it stays on Codex, whose launch says why it fails.', () {
    final here = machineWith({}, out: []);

    expect(here.on(AgentKind.codex), AgentKind.codex);
  });
}
