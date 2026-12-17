import 'dart:async';

import 'package:hc_client/testing.dart' show FakeHcError;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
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
      'Given an open chat whose Claude agent hc reports blocked on its own dialog at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;
        late List<ChatEvent> events;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          id = 'dialog:${agent.id}:5';
          await until(
            () => world.pendingIds(agent.id).contains(id),
            what: 'its card',
          );
          events = await watching(world, agent.chatId);
        });

        group(
          'when you allow it, Claude moves on before hc answers its key, and then hc answers it (S499),',
          () {
            late List<ApprovalEnd?> whileKeying;
            late ChatItem reopened;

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
              await until(
                () => events.any(
                  (event) => event.status?.state == AgentState.working,
                ),
                what: 'the open chat to see Claude move on',
              );
              whileKeying = liveEnds(events, id);
              keyAnswered.complete();
              await answering;
              await until(
                () => liveEnds(events, id).isNotEmpty,
                what: 'the open chat to get its line',
              );
              reopened = await world.lineOnce(agent.chatId, id);
            });

            test(
              'then the open chat gets no line of it while its key is on its way.',
              () {
                expect(whileKeying, isEmpty);
              },
            );

            test('then the open chat gets its line, Allowed.', () {
              expect(liveEnds(events, id), [ApprovalEnd.allowed]);
            });

            test('then the chat opened again reads its line Allowed.', () {
              expect(reopened.approvalEnd, ApprovalEnd.allowed);
            });
          },
        );
      },
    );

    group(
      'Given an open chat whose Grok agent hc reports blocked on its own dialog asking to write probe text to notes.txt, as Grok 2.0.15 drew it, at turn 1,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;
        late List<ChatEvent> events;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          world.terminals.screens[agent.id] =
              Kit.named('grok').json('screens/command.json')['text']! as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Write probe text to notes.txt',
            turn: 1,
          );
          id = 'dialog:${agent.id}:1';
          await until(
            () => world.pendingIds(agent.id).contains(id),
            what: 'its card',
          );
          events = await watching(world, agent.chatId);
        });

        group(
          'when you allow it, Grok moves on before hc answers its key, as its dialog goes on its one key, and then hc answers it (S499),',
          () {
            late ChatItem reopened;

            setUp(() async {
              final keyAnswered = Completer<void>();
              addTearDown(() {
                if (!keyAnswered.isCompleted) keyAnswered.complete();
              });
              final normal = world.core.onCall;
              world.core.onCall = (method, params) {
                if (method != 'terminal.keys') return normal(method, params);
                world.terminals.status(agent.id, 'working', turn: 1);
                return keyAnswered.future.then((_) => normal(method, params));
              };
              final answering = world.approvals.answer(id, allow: true);
              await until(
                () => events.any(
                  (event) => event.status?.state == AgentState.working,
                ),
                what: 'the open chat to see Grok move on',
              );
              keyAnswered.complete();
              await answering;
              await until(
                () => liveEnds(events, id).isNotEmpty,
                what: 'the open chat to get its line',
              );
              reopened = await world.lineOnce(agent.chatId, id);
            });

            test('then the open chat gets its line, Allowed.', () {
              expect(liveEnds(events, id), [ApprovalEnd.allowed]);
            });

            test('then the chat opened again reads its line Allowed.', () {
              expect(reopened.approvalEnd, ApprovalEnd.allowed);
            });
          },
        );

        test(
          'when you allow it, Grok moves on before hc answers its key, hc answers it, and the server starts again (S499), '
          'then the chat opened on it reads its line Allowed.',
          () async {
            final keyAnswered = Completer<void>();
            addTearDown(() {
              if (!keyAnswered.isCompleted) keyAnswered.complete();
            });
            final normal = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method != 'terminal.keys') return normal(method, params);
              world.terminals.status(agent.id, 'working', turn: 1);
              return keyAnswered.future.then((_) => normal(method, params));
            };
            final answering = world.approvals.answer(id, allow: true);
            await until(
              () => !world.pendingIds(agent.id).contains(id),
              what: 'the dialog to go',
            );
            keyAnswered.complete();
            await answering;
            await world.lineOnce(agent.chatId, id);
            world = await world.restart();

            expect(
              (await world.lineOnce(agent.chatId, id)).approvalEnd,
              ApprovalEnd.allowed,
            );
          },
        );

        group(
          'when you allow it, Grok moves on before hc answers its key, and then hc refuses its key (S499),',
          () {
            late Object? answered;

            setUp(() async {
              final keyAnswered = Completer<void>();
              addTearDown(() {
                if (!keyAnswered.isCompleted) keyAnswered.complete();
              });
              final normal = world.core.onCall;
              world.core.onCall = (method, params) {
                if (method != 'terminal.keys') return normal(method, params);
                world.terminals.status(agent.id, 'working', turn: 1);
                return keyAnswered.future.then<Object?>(
                  (_) => throw FakeHcError('failed', 'the key didn\'t go'),
                );
              };
              final answering = world.approvals
                  .answer(id, allow: true)
                  .then<Object?>((answer) => answer, onError: (Object e) => e);
              await until(
                () => events.any(
                  (event) => event.status?.state == AgentState.working,
                ),
                what: 'the open chat to see Grok move on',
              );
              keyAnswered.complete();
              answered = await answering;
              await until(
                () => liveEnds(events, id).isNotEmpty,
                what: 'the open chat to get its line',
              );
            });

            test('then your Allow fails.', () {
              expect(answered, isA<AgentException>());
            });

            test('then the open chat gets its line, No answer.', () {
              expect(liveEnds(events, id), [ApprovalEnd.noAnswer]);
            });
          },
        );
      },
    );

    group(
      'Given an open chat whose Antigravity agent hc reports blocked on its recorded dialog asking to run `touch notes.txt`, at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late String id;
        late List<ChatEvent> events;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.antigravity);
          world.terminals.screens[agent.id] =
              Kit.named('antigravity').json('screens/permission.json')['text']!
                  as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Approve Bash: touch notes.txt',
            turn: 5,
          );
          id = 'dialog:${agent.id}:5';
          await until(
            () => world.pendingIds(agent.id).contains(id),
            what: 'its card',
          );
          events = await watching(world, agent.chatId);
        });

        group(
          'when you allow it, Antigravity moves on before hc answers its keys, and then hc answers them (S499),',
          () {
            late ChatItem reopened;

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
              await until(
                () => events.any(
                  (event) => event.status?.state == AgentState.working,
                ),
                what: 'the open chat to see Antigravity move on',
              );
              keyAnswered.complete();
              await answering;
              await until(
                () => liveEnds(events, id).isNotEmpty,
                what: 'the open chat to get its line',
              );
              reopened = await world.lineOnce(agent.chatId, id);
            });

            test('then the open chat gets its line, Allowed.', () {
              expect(liveEnds(events, id), [ApprovalEnd.allowed]);
            });

            test('then the chat opened again reads its line Allowed.', () {
              expect(reopened.approvalEnd, ApprovalEnd.allowed);
            });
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

/// The events of a stream of chat [chatId] opened now, once its resync
/// came (mechanics only).
Future<List<ChatEvent>> watching(ApprovalWorld world, int chatId) async {
  final events = <ChatEvent>[];
  final watch = world.streams.watch(chatId).listen(events.add);
  addTearDown(watch.cancel);
  await until(
    () => events.any((event) => event.kind == ChatEventKind.resync),
    what: 'its resync',
  );
  return events;
}

/// The ends of approval [id]'s lines [events] brought live, after their
/// resync, in order.
List<ApprovalEnd?> liveEnds(List<ChatEvent> events, String id) => [
  for (final event in events)
    if (event.kind != ChatEventKind.resync)
      for (final line in event.items ?? const <ChatItem>[])
        if (line.approval?.id == id) line.approvalEnd,
];
