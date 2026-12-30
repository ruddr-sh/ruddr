@Timeout(Duration(minutes: 3))
library;

import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod(
    'Unconfirmed answers remain taken',
    (builder, _) {
      group(
        'Given hc wrote Allow but lost its response and no reply-label events arrive,',
        () {
          late ApprovalWorld world;
          late AgentView waiting;
          late String request;
          late List<String> others;
          late Object first;

          setUpAll(() async {
            final replyTimeout = TimerGate(const Duration(seconds: 30));
            // Keep the simulated transport stall within its heartbeat
            // deadline independently of the host's load during the replay.
            final heartbeat = TimerGate(const Duration(seconds: 45));
            world = await heartbeat.run(
              () => ApprovalWorld.start(builder, ackWait: Duration.zero),
            );
            waiting = await world.launch();
            world.block(waiting.id, turn: 1);
            request = await world.ask(waiting.id, what: 'printf waiting');
            final base = DateTime.now().microsecondsSinceEpoch * 1000;
            others = [for (var i = 0; i < 4096; i++) 'a${base + i}'];
            // All asks are known before the event channel stalls. No event
            // overtakes a reply: only RPC responses flow during the answers.
            // Distribute the requests so each terminal's RPC response stays
            // small; this is one cache-boundary scenario across the fleet.
            for (var offset = 0; offset < others.length; offset += 256) {
              final active = await world.launch();
              world.block(active.id, turn: 1);
              final requests = others.skip(offset).take(256).toList();
              final seen = next<HcChanged>(
                world.agents.gateway,
                (event) =>
                    event.terminal.address == active.id &&
                    event.terminal.labels.containsKey(
                      'ruddr.ask.${requests.last}',
                    ),
              );
              world.terminals.label(active.id, {
                for (final id in requests)
                  'ruddr.ask.$id': jsonEncode({
                    'tool': 'Bash',
                    'what': 'printf other',
                  }),
              });
              await seen;
              world.dialogWaitEnds();
            }
            final written = Completer<void>();
            final normal = world.core.onCall;
            var loseFirst = true;
            world.core.onCall = (method, params) {
              final labels = params['labels'];
              if (method == 'terminal.label' &&
                  labels is Map &&
                  labels.keys.any(
                    (key) => '$key'.startsWith('ruddr.reply.'),
                  )) {
                final address = params['terminal'] as String;
                final record = world.terminals.records[address]!;
                record['labels'] = {
                  ...(record['labels'] as Map).cast<String, String>(),
                  ...labels.cast<String, String>(),
                };
                if (address == waiting.id && loseFirst) {
                  loseFirst = false;
                  written.complete();
                  return FakeHcCore.noReply;
                }
                return record;
              }
              return normal(method, params);
            };

            final allowing = replyTimeout.run(() async {
              try {
                return await world.approvals.answer(request, allow: true);
              } on Object catch (error) {
                return error;
              }
            });
            await untilDone(written.future, 'hc to write Allow');
            await until(() => replyTimeout.pending);
            replyTimeout.fire();
            first = await allowing;
          });

          group(
            'when 4096 other pending requests are answered and a second device denies the waiting request,',
            () {
              late int answering;
              late ApprovalAnswer second;
              late String? stored;

              setUpAll(() async {
                answering = 0;
                for (final id in others) {
                  final answer = await world.approvals.answer(id, allow: true);
                  if (answer.outcome == ApprovalOutcome.answering &&
                      answer.allow == true) {
                    answering++;
                  }
                }

                second = await world.approvals.answer(request, allow: false);
                stored = world.labelsOf(
                  waiting.id,
                  request,
                )['ruddr.reply.$request'];
              });

              test(
                'then the other requests have their first answers awaiting acknowledgement.',
                () {
                  expect(
                    first,
                    isA<AgentException>().having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.unavailable,
                    ),
                  );
                  expect(answering, 4096);
                },
              );

              test('then the second device still gets the first Allow.', () {
                expect(
                  (second.outcome, second.allow),
                  (ApprovalOutcome.alreadyAnswered, true),
                );
              });

              test('then hc still holds Allow for the waiting hook.', () {
                expect(stored, 'allow');
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
