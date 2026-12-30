import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod(
    'The winning deny owns its reason',
    (builder, _) {
      group(
        'Given the owner is allowing a hook ask and its label write is held,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;
          late Completer<void> release;
          late Future<ApprovalAnswer> allowing;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id, what: 'printf fixture');
            release = Completer<void>();
            final arrived = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final normal = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.label' &&
                  (params['labels'] as Map).containsKey('ruddr.reply.$id')) {
                if (!arrived.isCompleted) arrived.complete();
                await release.future;
              }
              return normal(method, params);
            };
            world.terminals.onLabel = (terminal, labels) {
              if (labels['ruddr.reply.$id'] != 'allow') return;
              world.terminals.label(terminal, {
                'ruddr.ack.$id': 'allow',
                'ruddr.ask.$id': '',
                'ruddr.reply.$id': '',
              });
            };
            allowing = world.approvals.answer(id, allow: true);
            await untilDone(
              arrived.future,
              'hc asked to write the reply\'s label',
            );
          });

          group(
            'when a coordinator denies with a reason before the owner write completes,',
            () {
              late ApprovalAnswer refused;
              late List<Map<String, String>> replies;

              setUpAll(() async {
                refused = await world.approvals.answer(
                  id,
                  allow: false,
                  reason: 'Denied by your coordinator: Use the fixture.',
                );
                release.complete();
                await allowing;
                replies = [
                  for (final (method, params) in world.core.calls)
                    if (method == 'terminal.label' &&
                        (params['labels'] as Map).containsKey(
                          'ruddr.reply.$id',
                        ))
                      (params['labels'] as Map).cast<String, String>(),
                ];
              });

              test('then the deny reports the earlier Allow.', () {
                expect(
                  (refused.outcome, refused.allow),
                  (ApprovalOutcome.alreadyAnswered, true),
                );
              });

              test('then the only reply has no coordinator reason.', () {
                expect(replies, [
                  {'ruddr.reply.$id': 'allow'},
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator deny with a reason is waiting for its label write,',
        () {
          late ApprovalWorld world;
          late String id;
          late Completer<void> release;
          late Future<ApprovalAnswer> first;

          setUpAll(() async {
            world = await ApprovalWorld.start(builder);
            final agent = await world.launch();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id, what: 'printf fixture');
            release = Completer<void>();
            final arrived = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final normal = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.label' &&
                  (params['labels'] as Map).containsKey('ruddr.reply.$id')) {
                if (!arrived.isCompleted) arrived.complete();
                await release.future;
              }
              return normal(method, params);
            };
            world.terminals.onLabel = (terminal, labels) {
              if (labels['ruddr.reply.$id'] != 'deny') return;
              world.terminals.label(terminal, {
                'ruddr.ack.$id': 'deny',
                'ruddr.ask.$id': '',
                'ruddr.reply.$id': '',
                'ruddr.why.$id': '',
              });
            };
            first = world.approvals.answer(
              id,
              allow: false,
              reason: 'Denied by your coordinator: Use the fixture.',
            );
            await untilDone(
              arrived.future,
              'hc asked to write the reply\'s label',
            );
          });

          group(
            'when another deny carries different words and the first completes,',
            () {
              late ApprovalAnswer second;
              late List<Map<String, String>> replies;

              setUpAll(() async {
                second = await world.approvals.answer(
                  id,
                  allow: false,
                  reason: 'Denied by your coordinator: Try another folder.',
                );
                release.complete();
                await first;
                replies = [
                  for (final (method, params) in world.core.calls)
                    if (method == 'terminal.label' &&
                        (params['labels'] as Map).containsKey(
                          'ruddr.reply.$id',
                        ))
                      (params['labels'] as Map).cast<String, String>(),
                ];
              });

              test('then the repeat is already answered as Deny.', () {
                expect(
                  (second.outcome, second.allow),
                  (ApprovalOutcome.alreadyAnswered, false),
                );
              });

              test('then only the first deny and its reason are written.', () {
                expect(replies, [
                  {
                    'ruddr.reply.$id': 'deny',
                    'ruddr.why.$id':
                        'Denied by your coordinator: Use the fixture.',
                  },
                ]);
              });
            },
          );
        },
      );

      group('Given a hook ask that has expired before any answer,', () {
        late ApprovalWorld world;
        late String id;
        late int before;

        setUpAll(() async {
          world = await ApprovalWorld.start(builder);
          final agent = await world.launch();
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id, what: 'printf fixture');
          world.terminals.label(agent.id, {
            'ruddr.ask.$id': '',
            'ruddr.ack.$id': 'expired',
          });
          await until(() => !world.pendingIds(agent.id).contains(id));
          before = world.core.calls.length;
        });

        test(
          'when the coordinator denies it, '
          'then it is expired and writes no reply or reason.',
          () async {
            final answer = await world.approvals.answer(
              id,
              allow: false,
              reason: 'Denied by your coordinator: Use the fixture.',
            );
            final replies = [
              for (final (method, params) in world.core.calls.skip(before))
                if (method == 'terminal.label' &&
                    ((params['labels'] as Map).containsKey('ruddr.reply.$id') ||
                        (params['labels'] as Map).containsKey('ruddr.why.$id')))
                  params,
            ];

            expect(answer.outcome, ApprovalOutcome.expired);
            expect(replies, isEmpty);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
