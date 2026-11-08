import 'dart:async';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod('Approval race regressions', (sessionBuilder, endpoints) {
    group(
      'Given a hook request with a reply that the hook has not acknowledged,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          world = await ApprovalWorld.start(
            sessionBuilder,
            ackWait: const Duration(milliseconds: 50),
          );
          agent = await world.launch();
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id);
          await world.approvals.answer(id, allow: true);
        });

        group(
          'when the agent leaves blocked for more than two seconds without an ack,',
          () {
            late List<String> pending;
            late Map<String, String> labels;
            late ApprovalAnswer lateAnswer;
            late List<ChatEvent> events;

            setUpAll(() async {
              events = [];
              final subscription = world.streams
                  .watch(agent.chatId)
                  .listen(events.add);
              addTearDown(subscription.cancel);
              await until(() => events.isNotEmpty);
              world.terminals.status(agent.id, 'working');
              await until(
                () =>
                    world.agents.agents[agent.id]?.status?.state ==
                    AgentState.working,
              );
              await until(
                () =>
                    world.pendingIds(agent.id).isEmpty &&
                    world.labelsOf(agent.id, id).isEmpty &&
                    events.any(
                      (event) => event.kind == ChatEventKind.approvalResolved,
                    ),
              );
              pending = world.pendingIds(agent.id);
              labels = world.labelsOf(agent.id, id);
              lateAnswer = await world.approvals.answer(id, allow: false);
            });

            test(
              'then the stale card is gone and its ask and reply are removed.',
              () {
                expect(pending, isEmpty);
                expect(labels, isEmpty);
              },
            );

            test('then the chat resolves that card once.', () {
              expect(
                [
                  for (final event in events)
                    if (event.kind == ChatEventKind.approvalResolved)
                      event.approvalId,
                ],
                [id],
              );
            });

            test('then a late answer is expired.', () {
              expect(lateAnswer.outcome, ApprovalOutcome.expired);
            });
          },
        );
      },
    );

    group(
      'Given an unanswered hook request whose agent moved on while the server was away,',
      () {
        late ApprovalWorld first;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          first = await ApprovalWorld.start(sessionBuilder);
          agent = await first.launch();
          first.block(agent.id, turn: 1);
          id = await first.ask(agent.id);
          await first.stop();
          await until(() => first.core.subscribers.isEmpty);
          first.terminals.status(agent.id, 'working');
          await Future<void>.delayed(const Duration(milliseconds: 2200));
        });

        test(
          'when the server restarts and has observed the request past its grace period, '
          'then the stale request is absent from the fleet and hc.',
          () async {
            final second = await first.restart();
            await until(
              () =>
                  second.pendingIds(agent.id).isEmpty &&
                  second.labelsOf(agent.id, id).isEmpty,
            );

            expect(second.pendingIds(agent.id), isEmpty);
            expect(second.labelsOf(agent.id, id), isEmpty);
          },
        );
      },
    );

    group(
      'Given an unanswered hook request whose agent remains blocked, and a 1 s window for moving past it,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;
        late DateTime now;

        setUpAll(() async {
          now = DateTime.now();
          world = await ApprovalWorld.start(
            sessionBuilder,
            movedPastAfter: const Duration(seconds: 1),
            now: () => now,
          );
          agent = await world.launch();
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id);
        });

        test(
          'when the agent briefly works and returns to blocked at once, '
          'then the request remains pending a second past the original deadline.',
          () async {
            world.terminals.status(agent.id, 'working');
            await until(() => world.stateOf(agent.id) == 'working');
            final workedAt =
                world.agents.gateway.terminals[agent.id]!.statusMs!;
            world.block(agent.id, turn: 2);
            await until(() => world.stateOf(agent.id) == 'blocked');
            now = DateTime.fromMillisecondsSinceEpoch(workedAt).add(
              const Duration(seconds: 2),
            );
            world.terminals.label(agent.id, {'command.source': 'startup'});
            await until(
              () =>
                  world
                      .agents
                      .gateway
                      .terminals[agent.id]!
                      .labels['command.source'] ==
                  'startup',
            );

            expect(world.pendingIds(agent.id), [id]);
            expect(world.labelsOf(agent.id, id).keys, ['command.ask.$id']);
          },
        );
      },
    );

    group(
      'Given a dialog already allowed while hc still reports the same blocked turn,',
      () {
        late ApprovalWorld first;
        late AgentView agent;
        late String id;
        late ApprovalAnswer allowed;

        setUpAll(() async {
          first = await ApprovalWorld.start(sessionBuilder);
          agent = await first.launch();
          first.block(agent.id, turn: 5);
          id = 'dialog:${agent.id}:5';
          await until(() => first.pendingIds(agent.id).contains(id));
          allowed = await first.approvals.answer(id, allow: true);
        });

        group(
          'when the server restarts and another device denies the same dialog,',
          () {
            late ApprovalAnswer later;

            setUpAll(() async {
              final second = await first.restart();
              later = await second.approvals.answer(id, allow: false);
            });

            test('then the first Allow still wins.', () {
              expect(allowed.outcome, ApprovalOutcome.done);
              expect(
                (later.outcome, later.allow),
                (ApprovalOutcome.alreadyAnswered, true),
              );
            });

            test('then only the original Enter was pressed.', () {
              expect(first.terminals.pressed, ['${agent.id} enter']);
            });
          },
        );
      },
    );

    group(
      'Given a dialog whose first key reply will be lost after hc presses the key,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          id = 'dialog:${agent.id}:5';
          await until(() => world.pendingIds(agent.id).contains(id));
          final normal = world.core.onCall;
          var loseReply = true;
          world.core.onCall = (method, params) {
            final result = normal(method, params);
            if (method == 'terminal.keys' && loseReply) {
              loseReply = false;
              world.core.subscribers.single.drop();
              return FakeHcCore.noReply;
            }
            return result;
          };
        });

        test(
          'when Allow loses its reply and another device denies after reconnect, '
          'then the same dialog receives no second key.',
          () async {
            AgentException? failure;
            try {
              await world.approvals.answer(id, allow: true);
            } on AgentException catch (error) {
              failure = error;
            }
            await until(
              () =>
                  world.core.connections >= 2 && world.agents.gateway.connected,
            );
            await world.approvals.answer(id, allow: false);

            expect(failure?.kind, AgentErrorKind.unavailable);
            expect(world.terminals.pressed, ['${agent.id} enter']);
          },
        );
      },
    );

    group(
      'Given a dialog whose fresh terminal read belongs to a stranger,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          id = 'dialog:${agent.id}:5';
          await until(() => world.pendingIds(agent.id).contains(id));
          final normal = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method == 'terminal.get') {
              final record = world.terminals.records[agent.id]!;
              record['labels'] = {
                ...(record['labels'] as Map).cast<String, String>(),
                'command.chat': '987654321',
              };
            }
            return normal(method, params);
          };
        });

        test(
          'when the stale card is allowed before the label event arrives, '
          'then the answer expires without pressing the stranger\'s keys.',
          () async {
            final answer = await world.approvals.answer(id, allow: true);

            expect(world.terminals.pressed, isEmpty);
            expect(answer.outcome, ApprovalOutcome.expired);
          },
        );
      },
    );

    group(
      'Given a successful hook ack received while the server was away and Claude is still moving on,',
      () {
        late ApprovalWorld first;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          first = await ApprovalWorld.start(sessionBuilder);
          agent = await first.launch();
          first.block(agent.id, turn: 5);
          id = await first.ask(agent.id);
          await first.stop();
          await until(() => first.core.subscribers.isEmpty);
          first.terminals.label(agent.id, {
            'command.ack.$id': 'allow',
            'command.ask.$id': '',
          });
          await Future<void>.delayed(ApprovalWorld.dialogAfter * 2);
        });

        test(
          'when the server rebuilds the same blocked turn from its snapshot, '
          'then no replacement dialog card appears for the acknowledged request.',
          () async {
            final second = await first.restart();
            await Future<void>.delayed(ApprovalWorld.dialogAfter * 2);

            expect(second.pendingIds(agent.id), isEmpty);
          },
        );
      },
    );

    group('Given a server with no pending request of a missing id,', () {
      late ApprovalWorld world;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
      });

      test(
        'when two devices answer that missing id at once, '
        'then both answers are expired and neither claims a winning decision.',
        () async {
          final answers = await Future.wait([
            world.approvals.answer('already-gone', allow: true),
            world.approvals.answer('already-gone', allow: false),
          ]);

          expect(answers.map((answer) => (answer.outcome, answer.allow)), [
            (ApprovalOutcome.expired, null),
            (ApprovalOutcome.expired, null),
          ]);
          expect(world.repliesWritten, isEmpty);
        },
      );
    });
    group(
      'Given a hook request with an Allow awaiting its ack, and a 1 s window for moving past it,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;
        late DateTime now;

        setUpAll(() async {
          now = DateTime.now();
          world = await ApprovalWorld.start(
            sessionBuilder,
            ackWait: const Duration(milliseconds: 50),
            movedPastAfter: const Duration(seconds: 1),
            now: () => now,
          );
          agent = await world.launch();
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id);
          await world.approvals.answer(id, allow: true);
        });

        test(
          'when the agent moves on and its successful ack arrives at once, '
          'then expiry does not replace the acknowledged Allow.',
          () async {
            world.terminals.status(agent.id, 'working');
            await until(() => world.stateOf(agent.id) == 'working');
            final workedAt =
                world.agents.gateway.terminals[agent.id]!.statusMs!;
            world.terminals.label(agent.id, {
              'command.ack.$id': 'allow',
              'command.ask.$id': '',
              'command.reply.$id': '',
            });
            await until(
              () => !world.agents.gateway.terminals[agent.id]!.labels
                  .containsKey('command.ask.$id'),
            );
            now = DateTime.fromMillisecondsSinceEpoch(workedAt).add(
              const Duration(seconds: 2),
            );
            world.terminals.label(agent.id, {'command.source': 'startup'});
            await until(
              () =>
                  world
                      .agents
                      .gateway
                      .terminals[agent.id]!
                      .labels['command.source'] ==
                  'startup',
            );
            final later = await world.approvals.answer(id, allow: false);

            expect(
              (later.outcome, later.allow),
              (ApprovalOutcome.alreadyAnswered, true),
            );
            expect(world.pendingIds(agent.id), isEmpty);
          },
        );
      },
    );

    group('Given a hook answer waiting while hc disconnects,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;
      late Future<ApprovalAnswer> pending;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
        pending = world.approvals.answer(id, allow: true);
        await until(
          () =>
              world
                  .agents
                  .gateway
                  .terminals[agent.id]
                  ?.labels['command.reply.$id'] ==
              'allow',
        );
        await world.core.down();
        await until(() => !world.agents.gateway.connected);
      });

      test(
        'when the reconnect snapshot includes the successful ack and the finished terminal, '
        'then the original answer is done as Allow.',
        () async {
          final record = world.terminals.records[agent.id]!;
          record['state'] = 'finished';
          final labels =
              {
                  ...(record['labels'] as Map).cast<String, String>(),
                  'command.ack.$id': 'allow',
                }
                ..remove('command.ask.$id')
                ..remove('command.reply.$id');
          record['labels'] = labels;
          await world.core.restart(
            seq: 0,
            terminals: world.terminals.records.values.toList(),
          );
          final answer = await pending;

          expect((answer.outcome, answer.allow), (ApprovalOutcome.done, true));
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
