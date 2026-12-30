import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod('Answering approvals', (sessionBuilder, endpoints) {
    (ApprovalOutcome, bool?) told(ApprovalAnswer answer) =>
        (answer.outcome, answer.allow);

    group('Given a Claude agent whose hook asks to run ls -la,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
        world.hookTakesReplies();
      });

      group('when you allow it and the hook takes the answer,', () {
        late ApprovalAnswer answer;

        setUpAll(() async {
          answer = await world.approvals.answer(id, allow: true);
        });

        test('then the answer is done, as Allow.', () {
          expect(told(answer), (ApprovalOutcome.done, true));
        });

        test('then the server wrote the reply once.', () {
          expect(world.repliesWritten, [
            (agent.id, 'ruddr.reply.$id', 'allow'),
          ]);
        });

        test('then its card is gone from the fleet.', () {
          expect(world.pendingIds(agent.id), isEmpty);
        });

        test(
          'then the hook\'s ack stays while Claude is still blocked, so no dialog card shows in its place.',
          () {
            expect(world.labelsOf(agent.id, id), {'ruddr.ack.$id': 'allow'});
          },
        );

        group('and Claude moves on and another device denies it,', () {
          late ApprovalAnswer later;

          setUpAll(() async {
            world.terminals.status(agent.id, 'working');
            await until(() => world.labelsOf(agent.id, id).isEmpty);
            later = await world.approvals.answer(id, allow: false);
          });

          test('then the ack is gone from hc.', () {
            expect(world.labelsOf(agent.id, id), isEmpty);
          });

          test('then the Deny gets already answered, with Allow.', () {
            expect(told(later), (ApprovalOutcome.alreadyAnswered, true));
          });
        });
      });
    });

    group('Given a Claude agent whose hook asks to run ls -la,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
        world.hookTakesReplies();
      });

      group(
        'when two devices answer at once, Allow first and Deny second,',
        () {
          late List<ApprovalAnswer> answers;

          setUpAll(() async {
            answers = await Future.wait([
              world.approvals.answer(id, allow: true),
              world.approvals.answer(id, allow: false),
            ]);
          });

          test('then the first is done, as Allow.', () {
            expect(told(answers[0]), (ApprovalOutcome.done, true));
          });

          test('then the second gets already answered, with Allow.', () {
            expect(told(answers[1]), (ApprovalOutcome.alreadyAnswered, true));
          });

          test('then only the first answer reached hc.', () {
            expect(world.repliesWritten, [
              (agent.id, 'ruddr.reply.$id', 'allow'),
            ]);
          });
        },
      );
    });

    group('Given a Claude agent whose hook asks to run ls -la,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
      });

      group('when the hook gives up just as your Allow lands,', () {
        late ApprovalAnswer answer;

        setUpAll(() async {
          world.terminals.onLabel = (terminal, labels) {
            if (labels['ruddr.reply.$id']?.isNotEmpty ?? false) {
              world.hookGivesUp(terminal, id);
            }
          };
          answer = await world.approvals.answer(id, allow: true);
          await until(() => world.labelsOf(agent.id, id).isEmpty);
        });

        test('then the answer is expired.', () {
          expect(told(answer), (ApprovalOutcome.expired, null));
        });

        test('then the stale reply and the ack are gone from hc.', () {
          expect(world.labelsOf(agent.id, id), isEmpty);
        });

        test('then its card is gone from the fleet.', () {
          expect(world.pendingIds(agent.id), isNot(contains(id)));
        });
      });
    });

    group('Given a Claude agent whose hook asked and gave up,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
        world.hookGivesUp(agent.id, id);
        await until(() => !world.pendingIds(agent.id).contains(id));
      });

      group('when you allow it,', () {
        late ApprovalAnswer answer;

        setUpAll(() async {
          answer = await world.approvals.answer(id, allow: true);
        });

        test('then the answer is expired at once.', () {
          expect(told(answer), (ApprovalOutcome.expired, null));
        });

        test('then no reply was written.', () {
          expect(world.repliesWritten, isEmpty);
        });
      });
    });

    group(
      'Given a Claude agent whose hook asks and has not read your Allow yet,',
      () {
        late ApprovalWorld first;
        late AgentView agent;
        late String id;
        late ApprovalAnswer waited;

        setUpAll(() async {
          first = await ApprovalWorld.start(
            sessionBuilder,
            ackWait: const Duration(milliseconds: 200),
          );
          agent = await first.launch();
          first.block(agent.id, turn: 1);
          id = await first.ask(agent.id);
          waited = await first.approvals.answer(id, allow: true);
        });

        test('when its waiting answer is read, '
            'then the answer is still answering, as Allow.', () {
          expect(told(waited), (ApprovalOutcome.answering, true));
        });

        group('when the server restarts and another device denies it,', () {
          late ApprovalWorld second;
          late ApprovalAnswer denied;

          setUpAll(() async {
            second = await first.restart();
            denied = await second.approvals.answer(id, allow: false);
          });

          test('then the restarted server still shows its card.', () {
            expect(second.pendingIds(agent.id), [id]);
          });

          test('then the Deny gets already answered, with Allow.', () {
            expect(told(denied), (ApprovalOutcome.alreadyAnswered, true));
          });

          test('then hc still holds only the first reply.', () {
            expect(first.labelsOf(agent.id, id)['ruddr.reply.$id'], 'allow');
          });

          group(
            'and the hook takes the Allow and a third answer comes,',
            () {
              late ApprovalAnswer later;

              setUpAll(() async {
                first.terminals.label(agent.id, {
                  'ruddr.ack.$id': 'allow',
                  'ruddr.ask.$id': '',
                  'ruddr.reply.$id': '',
                });
                await until(() => second.pendingIds(agent.id).isEmpty);
                later = await second.approvals.answer(id, allow: false);
              });

              test('then its card is gone.', () {
                expect(second.pendingIds(agent.id), isEmpty);
              });

              test('then the third gets already answered, with Allow.', () {
                expect(told(later), (ApprovalOutcome.alreadyAnswered, true));
              });
            },
          );
        });
      },
    );

    group(
      'Given a Claude agent whose hook took your Allow, and which moved on, '
      'while the server was away,',
      () {
        late ApprovalWorld first;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          first = await ApprovalWorld.start(
            sessionBuilder,
            ackWait: const Duration(milliseconds: 200),
          );
          agent = await first.launch();
          first.block(agent.id, turn: 1);
          id = await first.ask(agent.id);
          await first.approvals.answer(id, allow: true);
          await first.stop();
          await until(() => first.core.subscribers.isEmpty);
          first.terminals.label(agent.id, {
            'ruddr.ack.$id': 'allow',
            'ruddr.ask.$id': '',
            'ruddr.reply.$id': '',
          });
          first.terminals.status(agent.id, 'working');
        });

        group('when the server starts again and another device denies it,', () {
          late ApprovalWorld second;
          late ApprovalAnswer denied;

          setUpAll(() async {
            second = await first.restart();
            await until(() => second.labelsOf(agent.id, id).isEmpty);
            denied = await second.approvals.answer(id, allow: false);
          });

          test('then the ack was recorded and removed from hc.', () {
            expect(second.labelsOf(agent.id, id), isEmpty);
          });

          test('then the Deny gets already answered, with Allow.', () {
            expect(told(denied), (ApprovalOutcome.alreadyAnswered, true));
          });
        });
      },
    );

    group(
      'Given a Claude agent hc reports blocked on its own dialog at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          await world.dialogShows(agent.id);
        });

        group('when you allow it,', () {
          late ApprovalAnswer answer;

          setUpAll(() async {
            answer = await world.approvals.answer(
              'dialog:${agent.id}:5',
              allow: true,
            );
          });

          test('then the answer is done, as Allow.', () {
            expect(told(answer), (ApprovalOutcome.done, true));
          });

          test('then Enter was pressed in its terminal, once.', () {
            expect(world.terminals.pressed, ['${agent.id} enter']);
          });

          group(
            'and Claude moves on to a new dialog at turn 6, and a late Deny meant for the first comes,',
            () {
              late ApprovalAnswer late;

              setUpAll(() async {
                world.terminals.status(agent.id, 'working');
                world.block(agent.id, turn: 6, what: 'rm -rf build');
                await world.dialogShows(agent.id);
                late = await world.approvals.answer(
                  'dialog:${agent.id}:5',
                  allow: false,
                );
              });

              test('then the late Deny gets already answered, with Allow.', () {
                expect(told(late), (ApprovalOutcome.alreadyAnswered, true));
              });

              test('then nothing more was pressed.', () {
                expect(world.terminals.pressed, ['${agent.id} enter']);
              });

              test('then the new dialog still shows.', () {
                expect(world.pendingIds(agent.id), ['dialog:${agent.id}:6']);
              });
            },
          );
        });
      },
    );

    group(
      'Given a Claude agent that moved from its dialog at turn 5 to a new one at turn 6, neither answered through this server,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          world.terminals.status(agent.id, 'working');
          world.block(agent.id, turn: 6, what: 'rm -rf build');
          await world.dialogShows(agent.id);
        });

        test(
          'when an answer meant for the first dialog comes, '
          'then it is expired and presses nothing.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:5',
              allow: true,
            );

            expect(told(answer), (ApprovalOutcome.expired, null));
            expect(world.terminals.pressed, isEmpty);
          },
        );
      },
    );

    group(
      "Given a Claude agent whose hook's ask for git push was denied in its terminal, and whose hook asks for rm -rf build now,",
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String push;
        late String remove;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 1, what: 'git push');
          push = await world.ask(agent.id, what: 'git push');
          world.terminals.status(agent.id, 'working');
          await until(
            () => world.pendingIds(agent.id).isEmpty,
            what: "git push's card gone",
          );
          world.block(agent.id, turn: 2, what: 'rm -rf build');
          remove = await world.ask(agent.id, what: 'rm -rf build');
        });

        group('when an Allow meant for git push comes,', () {
          late ApprovalAnswer late;

          setUpAll(() async {
            late = await world.approvals.answer(push, allow: true);
          });

          test('then it is expired.', () {
            expect(told(late), (ApprovalOutcome.expired, null));
          });

          test('then no hook is given a reply.', () {
            expect(world.repliesWritten, isEmpty);
          });

          test('then rm -rf build is asked still.', () {
            expect(world.pendingIds(agent.id), [remove]);
          });
        });
      },
    );

    group('Given a Claude agent hc reports blocked on its own dialog,', () {
      late ApprovalWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 3);
        await world.dialogShows(agent.id);
      });

      test(
        'when you deny it, '
        'then the answer is done, as Deny, and Esc was pressed.',
        () async {
          final answer = await world.approvals.answer(
            'dialog:${agent.id}:3',
            allow: false,
          );

          expect(told(answer), (ApprovalOutcome.done, false));
          expect(world.terminals.pressed, ['${agent.id} esc']);
        },
      );
    });

    group('Given a Claude agent whose dialog closed without an answer,', () {
      late ApprovalWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 2);
        await world.dialogShows(agent.id);
        world.terminals.status(agent.id, 'working');
        await until(() => world.pendingIds(agent.id).isEmpty);
      });

      test(
        'when its card is allowed late, '
        'then the answer is expired and presses nothing.',
        () async {
          final answer = await world.approvals.answer(
            'dialog:${agent.id}:2',
            allow: true,
          );

          expect(told(answer), (ApprovalOutcome.expired, null));
          expect(world.terminals.pressed, isEmpty);
        },
      );
    });

    group(
      'Given a terminal of another server\'s chat on the same core, with a reply whose ask is gone and an ask of its own,',
      () {
        late ApprovalWorld world;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          final labels = {
            'app': 'ruddr',
            'ruddr.chat': '987654321',
            'ruddr.reply.a1': 'allow',
            'ruddr.ask.a2': '{"tool":"Bash","what":"ls"}',
          };
          final record = terminalRecord('t90', labels: labels);
          world.terminals.records['t90'] = record;
          world.core.terminals = world.terminals.records.values.toList();
          world.terminals.push('t90', 'created', record);
          await hcHolds(world.agents.gateway, address: 't90');
        });

        test(
          'when its ask is answered here, '
          'then the answer is expired and its labels stay as they were.',
          () async {
            final answer = await world.approvals.answer('a2', allow: true);

            expect(told(answer), (ApprovalOutcome.expired, null));
            expect(world.terminals.records['t90']!['labels'], {
              'app': 'ruddr',
              'ruddr.chat': '987654321',
              'ruddr.reply.a1': 'allow',
              'ruddr.ask.a2': '{"tool":"Bash","what":"ls"}',
            });
          },
        );
      },
    );

    group('Given a Claude agent whose hook asks, and a server serving it,', () {
      late ApprovalWorld world;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        RuddrServices.approvals = world.approvals;
        addTearDown(() => RuddrServices.approvals = null);
        final agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
        world.hookTakesReplies();
      });

      test(
        'when the app allows it through approvals.answer, '
        'then the answer is done, as Allow.',
        () async {
          final answer = await endpoints.approvals.answer(
            sessionBuilder,
            id,
            true,
          );

          expect(told(answer), (ApprovalOutcome.done, true));
        },
      );
    });

    group('Given a server with approvals,', () {
      late ApprovalWorld world;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
      });

      test(
        'when an id it never showed is answered, '
        'then the answer is expired.',
        () async {
          final answer = await world.approvals.answer(
            'a1794038400000000000',
            allow: true,
          );

          expect(told(answer), (ApprovalOutcome.expired, null));
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
