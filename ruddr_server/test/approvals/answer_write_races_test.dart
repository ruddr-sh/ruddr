import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// An answer is taken once, from the moment its write succeeds, and
/// Claude's own dialog gets its key only while it still shows, checked
/// again after the answer's label is written (SPEC §10).
void main() {
  withServerpod('Answers around their writes', (sessionBuilder, endpoints) {
    group(
      'Given a hook\'s request whose reply label reaches the mirror late,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String request;
        late TimerGate ackWait;

        setUpAll(() async {
          ackWait = TimerGate(const Duration(hours: 3));
          world = await ApprovalWorld.start(
            sessionBuilder,
            ackWait: ackWait.delay,
          );
          agent = await world.launch();
          world.block(agent.id, turn: 1);
          request = await world.ask(agent.id, what: 'printf fixture');
          final normal = world.core.onCall;
          world.core.onCall = (method, params) {
            final labels = params['labels'];
            if (method == 'terminal.label' &&
                labels is Map &&
                labels.containsKey('ruddr.reply.$request')) {
              // hc writes the label and answers, but sends no event yet.
              final record = world.terminals.records[agent.id]!;
              record['labels'] = {
                ...(record['labels'] as Map).cast<String, String>(),
                ...labels.cast<String, String>(),
              };
              return record;
            }
            return normal(method, params);
          };
        });

        group(
          'when Allow is still answering and a second device then denies,',
          () {
            late ApprovalAnswer first;
            late ApprovalAnswer second;
            late String? reply;

            setUpAll(() async {
              final allowing = ackWait.run(
                () => world.approvals.answer(request, allow: true),
              );
              await until(() => ackWait.pending);
              ackWait.fire();
              first = await allowing;
              var done = false;
              final denying = ackWait.run(
                () => world.approvals.answer(request, allow: false),
              );
              unawaited(denying.then((_) => done = true));
              await until(() => done || ackWait.pending);
              if (ackWait.pending) ackWait.fire();
              second = await denying;
              reply =
                  (world.terminals.records[agent.id]!['labels']
                          as Map)['ruddr.reply.$request']
                      as String?;
            });

            test('then the first answer says it is answering.', () {
              expect(
                (first.outcome, first.allow),
                (ApprovalOutcome.answering, true),
              );
            });

            test('then the second gets the first\'s Allow.', () {
              expect(
                (second.outcome, second.allow),
                (ApprovalOutcome.alreadyAnswered, true),
              );
            });

            test('then hc still holds the Allow for the hook.', () {
              expect(reply, 'allow');
            });
          },
        );
      },
    );

    group('Given Claude showing its own dialog at turn 5,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late Completer<void> written;
      late Completer<void> answered;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 5);
        await until(
          () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
        );
        written = Completer<void>();
        answered = Completer<void>();
        final normal = world.core.onCall;
        world.core.onCall = (method, params) async {
          final result = normal(method, params);
          final labels = params['labels'];
          if (method == 'terminal.label' &&
              labels is Map &&
              labels['ruddr.dialog.5'] == 'allow') {
            written.complete();
            await answered.future;
          }
          return result;
        };
      });

      group(
        'when Claude moves on to another dialog while hc answers Allow\'s label,',
        () {
          late ApprovalAnswer answer;
          late List<String> keys;

          setUpAll(() async {
            final allowing = world.approvals.answer(
              'dialog:${agent.id}:5',
              allow: true,
            );
            await written.future;
            world.terminals.status(agent.id, 'working', turn: 6);
            world.block(agent.id, turn: 7, what: 'a different command');
            await hcHolds(
              world.agents.gateway,
              address: agent.id,
              shows: (terminal) => terminal.turn == 7,
            );
            answered.complete();
            answer = await allowing;
            keys = List.of(world.terminals.pressed);
          });

          test('then the answer expired.', () {
            expect(answer.outcome, ApprovalOutcome.expired);
          });

          test('then no key reached the new dialog.', () {
            expect(keys, isEmpty);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
