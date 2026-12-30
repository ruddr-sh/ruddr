import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/agents_here.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show AccountException;
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/sign_in_world.dart';
import 'support/subscriptions.dart';

/// Whether each agent here is signed in, in three answers (S864; startup.md,
/// The first minutes): in or out, as it said itself, or not known, as it
/// didn't answer, or hasn't yet, with why. The app asks for a sign-in only
/// where the agent says that you're out, and what nobody chose runs on goes by
/// the same three.
void main() {
  /// What [world]'s sign-ins tell of each agent here: `in`, `out`, or why it
  /// isn't known, `asked` for one with no answer yet.
  String told(SignInWorld world) => world.signIns.answers!
      .map(
        (each) =>
            '${each.agent.name}: '
            '${switch (each.signedIn) {
              true => 'in',
              false => 'out',
              null => each.why ?? 'asked',
            }}',
      )
      .join(', ');

  withServerpod('Whether an agent says you are signed out', (builder, _) {
    /// The server's sign-ins on a machine with [here], its logins read as
    /// [world] says.
    Future<SignInWorld> machineWith(Set<AgentKind> here) async {
      final world = await SignInWorld.make();
      await world.serverStarts(
        await keptSubscriptions(builder, logins: world.folders),
        readsAs: null,
        here: here,
      );
      return world;
    }

    test(
      "Given a machine with Claude, whose check of your sign-in doesn't answer in its time, "
      "when it's asked whether you're signed in, "
      "then it didn't say, as it took too long to answer.",
      () async {
        final world = await machineWith({AgentKind.claude});
        world
          ..ownFails.add(AgentKind.claude)
          ..ownFailure = const AccountException(
            "Claude didn't answer within 20 s",
            tookTooLong: true,
          );

        await world.signIns.readOwn();

        expect(told(world), 'claude: it took too long to answer');
      },
    );

    group(
      "Given a machine with Claude, whose check of your sign-in ends saying \"no keyring\",",
      () {
        late SignInWorld world;

        setUp(() async {
          world = await machineWith({AgentKind.claude});
          world
            ..ownFails.add(AgentKind.claude)
            ..ownFailure = const AccountException(
              'Claude ended with 2: no keyring',
            );
        });

        test("when it's asked whether you're signed in, "
            "then it didn't say, and why, in its words.", () async {
          await world.signIns.readOwn();

          expect(told(world), 'claude: Claude ended with 2: no keyring');
        });

        test(
          "when it's asked, and asked again once its check answers that you're in, "
          'then nothing asks for a sign-in.',
          () async {
            await world.signIns.readOwn();
            world.ownFails.clear();
            world.ownIn[AgentKind.claude] = true;

            await world.signIns.readOwn(only: [AgentKind.claude]);

            expect(told(world), 'claude: in');
          },
        );

        test(
          "when it's asked, and asked again once its check answers that you're out, "
          'then Claude itself says so.',
          () async {
            await world.signIns.readOwn();
            world.ownFails.clear();

            await world.signIns.readOwn(only: [AgentKind.claude]);

            expect(told(world), 'claude: out');
          },
        );

        test("when it's asked, "
            'then the apps are told.', () async {
          await world.signIns.readOwn(only: []);
          var changes = 0;
          world.signIns.onChange = () => changes++;

          await world.signIns.readOwn();

          expect(changes, 1);
        });
      },
    );

    test("Given a machine with Codex, where you're signed in, "
        'when its check fails later, '
        "then you're in still.", () async {
      final world = await machineWith({AgentKind.codex});
      world.ownIn[AgentKind.codex] = true;
      await world.signIns.readOwn();
      world.ownFails.add(AgentKind.codex);

      await world.signIns.readOwn();

      expect(told(world), 'codex: in');
    });

    group(
      "Given a machine with Claude and Codex, signed in to both, Claude's check not answering in its time,",
      () {
        late SignInWorld world;

        setUp(() async {
          world = await machineWith({AgentKind.claude, AgentKind.codex});
          world
            ..ownIn[AgentKind.codex] = true
            ..ownFails.add(AgentKind.claude)
            ..ownFailure = const AccountException(
              "Claude didn't answer within 20 s",
              tookTooLong: true,
            );
        });

        test(
          'when the server starts and asks both, '
          'then what nobody chose runs on Claude, the first of the two.',
          () async {
            await world.signIns.readOwn();

            final here = AgentsHere(
              has: {AgentKind.claude, AgentKind.codex}.contains,
              signedIn: world.signIns.isIn,
            );
            expect(here.first, AgentKind.claude);
          },
        );

        test(
          'when the server starts and asks both, '
          "then Claude's descriptor says that it isn't known, and Codex's that you're in.",
          () async {
            await world.signIns.readOwn();

            final described = descriptorsOf(
              null,
              here: AgentsHere(
                has: {AgentKind.claude, AgentKind.codex}.contains,
                signedIn: world.signIns.isIn,
              ),
            );
            expect(
              [
                for (final agent in described)
                  if (agent.here ?? false)
                    '${agent.kind.name} ${agent.signedIn}',
              ],
              ['claude null', 'codex true'],
            );
          },
        );

        test(
          'when the server starts and asks both, '
          'then an app from before S864 is told of Claude as signed out, as it was.',
          () async {
            await world.signIns.readOwn();

            expect(world.signIns.signedOut, [AgentKind.claude]);
          },
        );
      },
    );

    test("Given a machine with Antigravity, which said you're out, "
        'when its check fails later, '
        "then it didn't say.", () async {
      final world = await machineWith({AgentKind.antigravity});
      await world.signIns.readOwn();
      world.ownFails.add(AgentKind.antigravity);

      await world.signIns.readOwn();

      expect(told(world), 'antigravity: its read timed out');
    });

    group(
      'Given a machine with no agent, and Grok installed while the server runs,',
      () {
        late SignInWorld world;

        setUp(() async {
          final here = <AgentKind>{};
          world = await machineWith(here);
          await world.signIns.readOwn();
          here.add(AgentKind.grok);
        });

        test('when nothing has asked Grok yet, '
            "then it's told as asked, not as signed out by its own word.", () {
          expect(told(world), 'grok: asked');
        });

        test("when Grok says that you're out, "
            'then Grok itself says so.', () async {
          await world.signIns.readOwn(only: [AgentKind.grok]);

          expect(told(world), 'grok: out');
        });
      },
    );
  });
}
