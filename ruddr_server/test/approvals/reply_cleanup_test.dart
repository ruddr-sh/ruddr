import 'dart:async';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/mirror.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// A reply hc never confirmed is kept as taken until its approval ends
/// (SPEC §10), and its approval ends with its terminal: the server keeps
/// nothing of it after that.
void main() {
  withServerpod('A reply hc never confirmed', (sessionBuilder, endpoints) {
    /// A world with one blocked Claude whose request's reply hc takes but
    /// never answers, the answer's call having timed out.
    Future<
      ({ApprovalWorld world, AgentView agent, String request, Object first})
    >
    lostReply(String what) async {
      final world = await ApprovalWorld.start(sessionBuilder);
      final agent = await world.launch();
      world.block(agent.id, turn: 1);
      final request = await world.ask(agent.id, what: what);
      final taken = Completer<void>();
      final normal = world.core.onCall;
      world.core.onCall = (method, params) {
        final labels = params['labels'];
        if (method == 'terminal.label' &&
            labels is Map &&
            labels.containsKey('command.reply.$request')) {
          taken.complete();
          return FakeHcCore.noReply;
        }
        return normal(method, params);
      };
      final callTimeout = TimerGate(const Duration(seconds: 30));
      final answering = callTimeout.run(
        () => _outcome(world.approvals.answer(request, allow: true)),
      );
      await taken.future;
      await until(() => callTimeout.pending);
      callTimeout.fire();
      return (
        world: world,
        agent: agent,
        request: request,
        first: await answering,
      );
    }

    group('Given an Allow whose reply hc took but never answered,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String request;
      late Object first;
      late int keptBefore;

      setUpAll(() async {
        (:world, :agent, :request, :first) = await lostReply('printf lost');
        keptBefore = world.approvals.unconfirmedReplies;
      });

      test(
        'when nothing more comes, '
        'then the answer was unavailable and the server keeps its reply as taken.',
        () {
          expect((first as AgentException).kind, AgentErrorKind.unavailable);
          expect(keptBefore, 1);
        },
      );

      group('when its terminal is killed and removed,', () {
        late ApprovalAnswer later;
        late int kept;

        setUpAll(() async {
          await world.agents.gateway.kill(agent.id);
          final removed = next<HcRemoved>(world.agents.gateway);
          await world.agents.gateway.rm(agent.id);
          await removed;
          later = await world.approvals.answer(request, allow: false);
          kept = world.approvals.unconfirmedReplies;
        });

        test('then a later answer is expired.', () {
          expect(later.outcome, ApprovalOutcome.expired);
        });

        test('then the server keeps no reply of it.', () {
          expect(kept, 0);
        });
      });
    });

    group('Given another Allow whose reply hc took but never answered,', () {
      late ApprovalWorld world;
      late AgentView agent;

      setUpAll(() async {
        (:world, :agent, request: _, first: _) = await lostReply(
          'printf ended',
        );
      });

      test(
        'when its agent\'s program ends, its terminal kept, '
        'then the server keeps no reply of it.',
        () async {
          await world.agents.gateway.kill(agent.id);
          await until(
            () => !(world.agents.gateway.terminals[agent.id]?.live ?? true),
          );

          expect(world.approvals.unconfirmedReplies, 0);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
