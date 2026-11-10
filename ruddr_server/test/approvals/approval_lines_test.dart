import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// An Allow? that went keeps its line (S31): in its own chat's pages, with
/// what became of it, Allowed or Denied when the agent took that answer,
/// and No answer for anything else.
void main() {
  withServerpod('The line of an Allow? that went', (sessionBuilder, _) {
    group('Given a watched chat whose hook asks to run ls -la,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late List<ChatEvent> events;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.status(agent.id, 'working');
        events = _collect(world.streams.watch(agent.chatId));
        await until(() => events.isNotEmpty);
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id, what: 'ls -la');
      });

      group('when you allow it, and the hook takes your Allow,', () {
        late ChatItem line;
        late List<(String, ApprovalEnd?)> resolved;

        setUpAll(() async {
          world.hookTakesReplies();
          await world.approvals.answer(id, allow: true);
          line = await world.lineOnce(agent.chatId, id);
          await until(
            () => _ofKind(events, ChatEventKind.approvalResolved).isNotEmpty,
          );
          resolved = [
            for (final event in _ofKind(events, ChatEventKind.approvalResolved))
              for (final item in event.items ?? <ChatItem>[])
                (item.id, item.approvalEnd),
          ];
        });

        test(
          'then its chat\'s page shows its line as Allowed, with the tool and the command its card showed.',
          () {
            expect(
              (
                line.id,
                line.approvalEnd,
                line.approval?.tool,
                line.approval?.summary,
              ),
              ('approval:$id', ApprovalEnd.allowed, 'Bash', 'ls -la'),
            );
          },
        );

        test('then the stream\'s approvalResolved brings that line.', () {
          expect(resolved, [('approval:$id', ApprovalEnd.allowed)]);
        });
      });
    });

    group('Given a chat whose hook asks to run rm -rf build,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;

      setUp(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id, what: 'rm -rf build');
      });

      test(
        'when you deny it, and the hook takes your Deny, '
        'then its line is Denied.',
        () async {
          world.hookTakesReplies();
          await world.approvals.answer(id, allow: false);

          expect(
            (await world.lineOnce(agent.chatId, id)).approvalEnd,
            ApprovalEnd.denied,
          );
        },
      );

      test(
        'when the hook gives up on it, '
        'then its line is No answer.',
        () async {
          world.hookGivesUp(agent.id, id);

          expect(
            (await world.lineOnce(agent.chatId, id)).approvalEnd,
            ApprovalEnd.noAnswer,
          );
        },
      );

      test(
        'when its terminal ends, '
        'then its line is No answer.',
        () async {
          await world.agents.gateway.kill(agent.id);

          expect(
            (await world.lineOnce(agent.chatId, id)).approvalEnd,
            ApprovalEnd.noAnswer,
          );
        },
      );

      test(
        'when its page is read while it waits, '
        'then the page shows no line for it.',
        () async {
          expect(await world.approvalLinesOf(agent.chatId), isEmpty);
        },
      );
    });

    group(
      'Given a chat whose hook asks to run ls -la, and an agent moves past an ask after 100 ms out of blocked,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;

        setUp(() async {
          world = await ApprovalWorld.start(
            sessionBuilder,
            movedPastAfter: const Duration(milliseconds: 100),
          );
          agent = await world.launch();
          world.block(agent.id, turn: 1);
          id = await world.ask(agent.id);
        });

        test(
          'when it is answered in Claude\'s TUI and Claude moves on, '
          'then its line is No answer.',
          () async {
            world.terminals.status(agent.id, 'working', turn: 2);

            expect(
              (await world.lineOnce(agent.chatId, id)).approvalEnd,
              ApprovalEnd.noAnswer,
            );
          },
        );
      },
    );

    group('Given two chats, the first one\'s hook asking to run ls -la,', () {
      late ApprovalWorld world;
      late AgentView first;
      late AgentView second;
      late String id;

      setUp(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        first = await world.launch();
        second = await world.launch();
        world.block(first.id, turn: 1);
        id = await world.ask(first.id);
      });

      test(
        'when the hook gives up on it, '
        'then the second chat\'s page shows no line.',
        () async {
          world.hookGivesUp(first.id, id);
          await world.lineOnce(first.chatId, id);

          expect(await world.approvalLinesOf(second.chatId), isEmpty);
        },
      );
    });

    group(
      'Given a chat whose Claude agent hc reports blocked on its own dialog at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          id = 'dialog:${agent.id}:5';
          await until(() => world.pendingIds(agent.id).contains(id));
        });

        test(
          'when you allow it, and Claude moves on, '
          'then its line is Allowed.',
          () async {
            await world.approvals.answer(id, allow: true);
            world.terminals.status(agent.id, 'working', turn: 6);

            expect(
              (await world.lineOnce(agent.chatId, id)).approvalEnd,
              ApprovalEnd.allowed,
            );
          },
        );

        test(
          'when you deny it, and Claude moves on, '
          'then its line is Denied.',
          () async {
            await world.approvals.answer(id, allow: false);
            world.terminals.status(agent.id, 'working', turn: 6);

            expect(
              (await world.lineOnce(agent.chatId, id)).approvalEnd,
              ApprovalEnd.denied,
            );
          },
        );

        group(
          'when you allow it, and Claude moves on before hc answers its key,',
          () {
            late ChatItem line;

            setUp(() async {
              final keyAnswered = Completer<void>();
              addTearDown(() {
                if (!keyAnswered.isCompleted) keyAnswered.complete();
              });
              final normal = world.core.onCall;
              world.core.onCall = (method, params) {
                if (method != 'terminal.keys') return normal(method, params);
                world.terminals.status(agent.id, 'working', turn: 6);
                return keyAnswered.future.then((_) => normal(method, params));
              };
              final answering = world.approvals.answer(id, allow: true);
              line = await world.lineOnce(agent.chatId, id);
              keyAnswered.complete();
              await answering;
            });

            test('then its line is No answer.', () {
              expect(line.approvalEnd, ApprovalEnd.noAnswer);
            });
          },
        );

        test(
          'when Claude moves on with no answer from you, '
          'then its line is No answer.',
          () async {
            world.terminals.status(agent.id, 'working', turn: 6);

            expect(
              (await world.lineOnce(agent.chatId, id)).approvalEnd,
              ApprovalEnd.noAnswer,
            );
          },
        );
      },
    );

    group(
      'Given a chat whose Claude agent hc reports blocked on its own dialog for a command of 200 characters,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5, what: 'x' * 200);
          id = 'dialog:${agent.id}:5';
          await until(() => world.pendingIds(agent.id).contains(id));
        });

        test(
          'when Claude moves on, '
          'then its line keeps the command\'s first 160 characters.',
          () async {
            world.terminals.status(agent.id, 'working', turn: 6);

            expect(
              (await world.lineOnce(agent.chatId, id)).approval?.summary,
              'x' * 160,
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [stream]'s events as they come, cancelled after the test or group.
List<ChatEvent> _collect(Stream<ChatEvent> stream) {
  final events = <ChatEvent>[];
  final subscription = stream.listen(events.add);
  addTearDown(subscription.cancel);
  return events;
}

List<ChatEvent> _ofKind(List<ChatEvent> events, ChatEventKind kind) => [
  for (final event in events)
    if (event.kind == kind) event,
];
