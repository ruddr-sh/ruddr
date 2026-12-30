import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod(
    'Answers across delayed transport',
    (builder, _) {
      group(
        'Given hc writes a hook reply but loses its RPC response and delays its label event,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String request;
          late TimerGate replyTimeout;
          late TimerGate ackWait;
          late Completer<void> written;

          setUpAll(() async {
            replyTimeout = TimerGate(const Duration(seconds: 30));
            ackWait = TimerGate(const Duration(hours: 2));
            world = await ApprovalWorld.start(builder, ackWait: ackWait.delay);
            agent = await world.launch();
            world.block(agent.id, turn: 1);
            request = await world.ask(agent.id, what: 'printf fixture');
            written = Completer<void>();
            final normal = world.core.onCall;
            var first = true;
            world.core.onCall = (method, params) {
              final labels = params['labels'];
              if (method == 'terminal.label' &&
                  labels is Map &&
                  labels.containsKey('ruddr.reply.$request')) {
                final record = world.terminals.records[agent.id]!;
                record['labels'] = {
                  ...(record['labels'] as Map).cast<String, String>(),
                  ...labels.cast<String, String>(),
                };
                if (first) {
                  first = false;
                  written.complete();
                  return FakeHcCore.noReply;
                }
                return record;
              }
              return normal(method, params);
            };
          });

          group(
            'when Allow times out and another device then denies the request,',
            () {
              late Object first;
              late ApprovalAnswer second;
              late String? stored;

              setUpAll(() async {
                final allowing = replyTimeout.run(
                  () => outcome(world.approvals.answer(request, allow: true)),
                );
                await untilDone(written.future, 'hc to write the reply');
                await until(() => replyTimeout.pending);
                replyTimeout.fire();
                first = await allowing;
                var done = false;
                final denying = ackWait.run(
                  () => world.approvals.answer(request, allow: false),
                );
                unawaited(denying.then((_) => done = true));
                await until(() => done || ackWait.pending);
                if (ackWait.pending) ackWait.fire();
                second = await denying;
                stored =
                    (world.terminals.records[agent.id]!['labels']
                            as Map)['ruddr.reply.$request']
                        as String?;
              });

              test('then the lost answer is reported as unavailable.', () {
                expect(
                  first,
                  isA<AgentException>().having(
                    (e) => e.kind,
                    'kind',
                    AgentErrorKind.unavailable,
                  ),
                );
              });

              test('then the second device gets the first Allow.', () {
                expect(
                  (second.outcome, second.allow),
                  (ApprovalOutcome.alreadyAnswered, true),
                );
              });

              test('then hc still holds Allow for the hook.', () {
                expect(stored, 'allow');
              });
            },
          );
        },
      );

      group(
        'Given Claude shows its dialog while the answer-label RPC is delayed,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late Completer<void> written;
          late Completer<void> release;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch();
            world.block(agent.id, turn: 5);
            await world.dialogShows(agent.id);
            written = Completer<void>();
            release = Completer<void>();
            final normal = world.core.onCall;
            world.core.onCall = (method, params) async {
              final result = normal(method, params);
              final labels = params['labels'];
              if (method == 'terminal.label' &&
                  labels is Map &&
                  labels['ruddr.dialog.5'] == 'allow') {
                written.complete();
                await release.future;
              }
              return result;
            };
          });

          group(
            'when its terminal becomes another server\'s before the label reply arrives,',
            () {
              late ApprovalAnswer answer;
              late List<String> keys;

              setUpAll(() async {
                final allowing = world.approvals.answer(
                  'dialog:${agent.id}:5',
                  allow: true,
                );
                await untilDone(
                  written.future,
                  'hc asked to write the answer\'s label',
                );
                world.terminals.label(agent.id, {'ruddr.chat': '-123'});
                await until(() => world.agents.agentOf(agent.chatId) == null);
                release.complete();
                answer = await allowing;
                keys = List.of(world.terminals.pressed);
              });

              test('then the answer expires.', () {
                expect(answer.outcome, ApprovalOutcome.expired);
              });

              test('then no key is sent to the other server\'s terminal.', () {
                expect(keys, isEmpty);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

Future<Object> outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
