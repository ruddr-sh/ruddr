import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// A reply hc never confirmed is kept as taken until its approval ends
/// (SPEC §10), and an ask gone with no ack has expired: its reply goes with
/// it, though its terminal stays live.
void main() {
  withServerpod('A reply whose ask goes', (sessionBuilder, _) {
    group('Given an Allow whose reply hc took but never answered, '
        'its call timed out,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String request;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        request = await world.ask(agent.id, what: 'printf vanished');
        final taken = Completer<void>();
        final normal = world.core.onCall;
        world.core.onCall = (method, params) {
          final labels = params['labels'];
          if (method == 'terminal.label' &&
              labels is Map &&
              labels.containsKey('ruddr.reply.$request')) {
            taken.complete();
            return FakeHcCore.noReply;
          }
          return normal(method, params);
        };
        final callTimeout = TimerGate(const Duration(seconds: 30));
        final answering = callTimeout.run(() async {
          try {
            await world.approvals.answer(request, allow: true);
          } on AgentException {
            // Unavailable: the call had no answer.
          }
        });
        await untilDone(taken.future, 'hc to take the reply');
        await until(() => callTimeout.pending);
        callTimeout.fire();
        await answering;
      });

      group('when its ask leaves the terminal with no ack, '
          'the agent\'s program still running,', () {
        late ApprovalAnswer later;
        late int kept;

        setUpAll(() async {
          final changed = next<HcChanged>(
            world.agents.gateway,
            (event) => !event.terminal.labels.containsKey('ruddr.ask.$request'),
          );
          world.terminals.label(agent.id, {'ruddr.ask.$request': ''});
          await changed;
          kept = world.approvals.unconfirmedReplies;
          later = await world.approvals.answer(request, allow: false);
        });

        test('then the server keeps no reply of it.', () {
          expect(kept, 0);
        });

        test('then a later answer is expired.', () {
          expect(later.outcome, ApprovalOutcome.expired);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
