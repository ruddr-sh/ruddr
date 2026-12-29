import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../approvals/support/approval_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// A message you send while its agent waits on you, on an Allow? or a
/// question of its own (S755; SPEC §9.6): it's held, as one for a paused
/// agent is, and goes in by itself once you answered, in the order you sent
/// it, after what your answer does. Nor does another refusal of hc's reach
/// you in hc's words.
void main() {
  /// The words that went into each agent of [terminals] from here on, their
  /// Enter pressed, in order, as its terminal and those words.
  List<(String, String)> entered(FakeTerminals terminals) {
    final went = <(String, String)>[];
    terminals.answeringSend = (terminal, words) {
      went.add((terminal, words));
    };
    return went;
  }

  /// The words chat [chatId] shows waiting, in order.
  List<String> waitingIn(ApprovalWorld world, int chatId) => [
    for (final item in world.agents.heldOf(chatId)) item.text!,
  ];

  /// Waits until [count] messages [went] in.
  Future<void> taken(List<(String, String)> went, int count) =>
      until(() => went.length >= count, what: '$count messages in');

  /// [agentId]'s agent takes the answer to its Allow?: its dialog leaves its
  /// screen, and hc says it's [state].
  void takesAnswer(ApprovalWorld world, String agentId, String state) {
    world.terminals.screens[agentId] = claudeScreen('');
    world.terminals.status(agentId, state, turn: state == 'idle' ? 6 : null);
  }

  /// Tells [world]'s server [agentId]'s agent is [state], [kind] what blocks
  /// it, and waits for its record to have it.
  Future<void> told(
    ApprovalWorld world,
    AgentView agent,
    String state, {
    String? kind,
    int? turn,
  }) async {
    world.terminals.status(agent.id, state, kind: kind, turn: turn);
    await world.agents.until(
      agent.chatId,
      (record) => record.liveTerminal?.status.name == state,
      timeout: hangAfter,
    );
  }

  /// An agent of [kind] at work on [world], ready once before its turn, as
  /// one at work was.
  Future<AgentView> atWork(ApprovalWorld world, AgentKind kind) async {
    final agent = await world.launch(kind: kind);
    await told(world, agent, 'idle');
    await told(world, agent, 'working');
    return agent;
  }

  withServerpod(
    'A message sent while its agent waits on you',
    (sessionBuilder, _) {
      group('Given a Claude chat whose Allow? for `ls -la` waits,', () {
        late ApprovalWorld world;
        late AgentView agent;
        late String ask;
        late List<(String, String)> went;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          world.hookTakesReplies();
          went = entered(world.terminals);
          agent = await atWork(world, AgentKind.claude);
          world.block(agent.id, turn: 5);
          ask = await world.ask(agent.id);
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.asks ?? false,
            timeout: hangAfter,
          );
        });

        group('when you send it "Fix the parser.",', () {
          late bool waits;

          setUp(() async {
            waits = await world.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
            );
          });

          test(
            'then it waits, shown in its chat, and nothing is typed.',
            () {
              expect(
                [
                  waits,
                  waitingIn(world, agent.chatId),
                  world.terminals.typed,
                ],
                [
                  true,
                  ['Fix the parser.'],
                  isEmpty,
                ],
              );
            },
          );
        });

        test(
          'when you send it "Fix the parser.", then "And its tests.", and allow it, '
          'then both go in, once each, in that order.',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await world.agents.sendToChat(agent.chatId, 'And its tests.');

            await world.approvals.answer(ask, allow: true);
            takesAnswer(world, agent.id, 'working');
            await taken(went, 2);

            expect(went, [
              (agent.id, 'Fix the parser.'),
              (agent.id, 'And its tests.'),
            ]);
          },
        );

        test(
          'when you send it "Fix the parser.", and deny it, which ends its turn, '
          'then your message goes in.',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');

            await world.approvals.answer(ask, allow: false);
            takesAnswer(world, agent.id, 'idle');
            await taken(went, 1);

            expect(went, [(agent.id, 'Fix the parser.')]);
          },
        );

        test(
          'when you send it "Fix the parser.", then "And its tests.", cancel the first, and allow it, '
          'then the second alone goes in.',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await world.agents.sendToChat(agent.chatId, 'And its tests.');

            await world.agents.cancelHeld(
              agent.chatId,
              world.agents.heldOf(agent.chatId).first.id,
            );
            await world.approvals.answer(ask, allow: true);
            takesAnswer(world, agent.id, 'working');
            await taken(went, 1);

            expect(went, [(agent.id, 'And its tests.')]);
          },
        );

        test(
          'when you send it "Fix the parser.", the server starts again, and you allow it, '
          'then your message goes in.',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');

            final next = await world.restart();
            await next.approvals.answer(ask, allow: true);
            takesAnswer(next, agent.id, 'working');
            await taken(went, 1);

            expect(went, [(agent.id, 'Fix the parser.')]);
          },
        );

        group(
          'when you send it "Fix the parser.", and another agent sends it "Done.",',
          () {
            late Object told;

            setUp(() async {
              final other = await atWork(world, AgentKind.codex);
              await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              world.terminals.refuseSend = 'blocked';
              told = await world.agents
                  .sendToChat(agent.chatId, 'Done.', caller: other.id)
                  .then<Object>((waits) => waits, onError: (Object it) => it);
            });

            test(
              'then that agent is told it\'s blocked, its message not kept.',
              () {
                expect(
                  [told, waitingIn(world, agent.chatId)],
                  [
                    isA<AgentException>().having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.blocked,
                    ),
                    ['Fix the parser.'],
                  ],
                );
              },
            );
          },
        );
      });

      test(
        'Given a Codex chat at a permission it asks for on its own screen, '
        'when you send it "Fix the parser.", and answer the permission in its terminal, '
        'then your message goes in.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          final went = entered(world.terminals);
          final agent = await atWork(world, AgentKind.codex);
          await told(world, agent, 'blocked', kind: 'permission', turn: 5);

          await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
          world.terminals.status(agent.id, 'working');
          await taken(went, 1);

          expect(went, [(agent.id, 'Fix the parser.')]);
        },
      );

      test(
        'Given an Antigravity chat at its dialog to run `touch notes.txt`, which asks what to do instead once you deny it, working again, '
        'when you send it "Fix the parser.", and deny the dialog, saying "Use a scratch file.", '
        'then what you said goes in at that question, and your message after it.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          final went = entered(world.terminals);
          final agent = await atWork(world, AgentKind.antigravity);
          world.terminals
            ..screens[agent.id] =
                Kit.named(
                      'antigravity',
                    ).json('screens/permission.json')['text']!
                    as String
            ..onKeys = (terminal, _) {
              world.terminals.screens[terminal] =
                  '● Ran (touch notes.txt)\n\n'
                  'What should Antigravity CLI do instead?\n> ';
              world.terminals.status(terminal, 'idle');
            };
          await told(world, agent, 'blocked', kind: 'permission', turn: 5);
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
            what: 'its card',
          );

          await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
          await world.approvals.answer(
            'dialog:${agent.id}:5',
            allow: false,
            reason: 'Use a scratch file.',
          );
          await taken(went, 2);

          expect(went, [
            (agent.id, 'Use a scratch file.'),
            (agent.id, 'Fix the parser.'),
          ]);
        },
      );

      test(
        'Given an Antigravity chat at its dialog, '
        'when you deny it with "Use a scratch file.", and send it "Fix the parser." once the deny\'s keys have it ask what to do instead, '
        'then the reason goes in first, then your message.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          final went = entered(world.terminals);
          final agent = await atWork(world, AgentKind.antigravity);
          late final Future<bool> sent;
          world.terminals
            ..screens[agent.id] =
                Kit.named(
                      'antigravity',
                    ).json('screens/permission.json')['text']!
                    as String
            ..onKeys = (terminal, _) async {
              world.terminals.screens[terminal] =
                  '● Ran (touch notes.txt)\n\n'
                  'What should Antigravity CLI do instead?\n> ';
              await told(world, agent, 'idle');
              // Asked of its record, so it's in its lane, the deny's words
              // not typed yet.
              sent = world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              await world.agents.until(
                agent.chatId,
                (record) => record.liveAsks.any(
                  (ask) => ask.what == m.Typing.message,
                ),
                timeout: hangAfter,
              );
              await pumpEventQueue();
            };
          await told(world, agent, 'blocked', kind: 'permission', turn: 5);
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
            what: 'its card',
          );

          await world.approvals.answer(
            'dialog:${agent.id}:5',
            allow: false,
            reason: 'Use a scratch file.',
          );
          await sent;
          await taken(went, 2);

          expect(went, [
            (agent.id, 'Use a scratch file.'),
            (agent.id, 'Fix the parser.'),
          ]);
        },
      );

      group(
        'Given a Claude chat at its own question, and your message "Fix the parser." waiting,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<(String, String)> went;
          late Completer<void> refusing;
          late Completer<void> kept;

          /// Its agent asks you something, and its record has it.
          Future<void> asks() async {
            world.terminals.status(agent.id, 'blocked', kind: 'question');
            await world.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.blockedOnYou ?? false,
              timeout: hangAfter,
            );
          }

          setUp(() async {
            var refused = false;
            refusing = Completer<void>();
            kept = Completer<void>();
            addTearDown(() {
              if (!kept.isCompleted) kept.complete();
            });
            world = await PauseWorld.start(
              sessionBuilder,
              // The refusal's own write, held until the test lets it go.
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (refused && T == HeldMessage) {
                  refused = false;
                  refusing.complete();
                  await untilDone(kept.future, 'the refusal let go');
                }
                return action(sessionBuilder.build());
              },
            );
            went = entered(world.terminals);
            agent = await world.launch();
            world.terminals.screens[agent.id] = claudeScreen('');
            await world.status(agent.id, 'idle');
            await asks();
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method != 'terminal.send') return answer(method, params);
              world.core.onCall = answer;
              refused = true;
              throw FakeHcError('blocked', '${agent.id} is blocked');
            };
          });

          test(
            'when it goes on, hc refuses your message as it asks you something more, and you answer that before the refusal is over, '
            'then your message goes in at work, not at its next rest.',
            () async {
              await world.status(agent.id, 'working');
              await untilDone(refusing.future, 'the refusal\'s write');
              await asks();
              await world.status(agent.id, 'working');
              await pumpEventQueue();
              kept.complete();
              await taken(went, 1);

              expect(went, [(agent.id, 'Fix the parser.')]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at work, which asks for a permission that hc knows of and the server doesn\'t yet,',
        () {
          late ApprovalWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await atWork(world, AgentKind.codex);
            world.terminals.refuseSend = 'blocked';
          });

          test(
            'when you send it "Fix the parser." with the id app-1, '
            'then it waits, and its send is no refusal.',
            () async {
              final waits = await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser.',
                sendId: 'app-1',
              );
              final fate = await world.agents.sendOnce.fateOf('app-1');

              expect(
                [waits, waitingIn(world, agent.chatId), fate.kind],
                [
                  true,
                  ['Fix the parser.'],
                  SendFateKind.saved,
                ],
              );
            },
          );

          test(
            'when you send it "Fix the parser.", and allow it once the server knows, '
            'then your message goes in at work, not at its next rest.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              // As it's held, it's tried once more, before the server knows.
              await until(
                () =>
                    world.core.calls
                        .where((call) => call.$1 == 'terminal.send')
                        .length ==
                    2,
                what: 'it refused as it was held too',
              );
              await told(world, agent, 'blocked', kind: 'permission', turn: 5);

              world.terminals.refuseSend = null;
              await told(world, agent, 'working');
              await until(
                () => world.terminals.typed.isNotEmpty,
                what: 'its words typed at work',
              );

              expect(
                world.terminals.typed.first,
                '${agent.id} paste Fix the parser.',
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat at rest whose launch hc says is still settling, '
        'when you send it "Fix the parser.", and it settles, '
        'then your message waits, and goes in.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          final agent = await world.launch();
          await told(world, agent, 'idle');
          final went = entered(world.terminals);
          world.terminals.refuseSend = 'unavailable';

          final waits = await world.agents.sendToChat(
            agent.chatId,
            'Fix the parser.',
          );
          world.terminals.refuseSend = null;
          await taken(went, 1);

          expect(
            [waits, went],
            [
              true,
              [(agent.id, 'Fix the parser.')],
            ],
          );
        },
      );

      group(
        'Given a Claude chat at rest, and hc, which types what it\'s asked to but answers that it may already have completed, its registry slow,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late List<(String, String)> went;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            went = entered(world.terminals);
            agent = await world.launch();
            await told(world, agent, 'idle');
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              final result = answer(method, params);
              if (method != 'terminal.send') return result;
              throw FakeHcError(
                'unavailable',
                'registry persistence timed out; the operation may already '
                    'have completed',
              );
            };
          });

          test(
            'when you send it "Fix the parser.", '
            'then you\'re told its answer was lost, in Ruddr\'s words, and never that it was refused.',
            () async {
              final told = await world.agents
                  .sendToChat(agent.chatId, 'Fix the parser.')
                  .then<Object>((waits) => waits, onError: (Object it) => it);

              expect(
                told,
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.unavailable,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'hc\'s answer was lost, so it may have gone through',
                    ),
              );
            },
          );

          test(
            'when you send it "Fix the parser." with the id app-2, and that is sent again, its answer lost, '
            'then hc is asked to type it once.',
            () async {
              Future<Object> send() => world.agents
                  .sendToChat(agent.chatId, 'Fix the parser.', sendId: 'app-2')
                  .then<Object>((waits) => waits, onError: (Object it) => it);
              await send();
              await send();

              expect(went, [(agent.id, 'Fix the parser.')]);
            },
          );
        },
      );

      group(
        'Given a Claude chat whose Allow? waits, your message "Fix the parser." held for it,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await PauseWorld.start(sessionBuilder);
            (agent, path) = await idleChat(world, 's755-pause');
            await typedTurn(world, agent, path, 'Tune the brakes.');
            world.terminals.status(
              agent.id,
              'blocked',
              kind: 'question',
              turn: 5,
            );
            await world.agents.until(
              agent.chatId,
              (record) => record.waitsOnYou,
              timeout: hangAfter,
            );
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
          });

          test(
            'when you pause it, and then answer what it asks, '
            'then your message goes in before it pauses.',
            () async {
              // Done only once it's paused.
              world.pauses.pause(agent.chatId).ignore();
              await world.agents.until(
                agent.chatId,
                (record) => record.openPause != null,
                timeout: hangAfter,
              );
              final before = [...world.terminals.typed];

              await world.status(agent.id, 'working');
              await until(
                () => world.terminals.typed.length > before.length,
                what: 'your message in',
              );

              expect(
                [
                  world.terminals.typed[before.length],
                  world.agents.rowOf(agent.chatId)?.pausedAt,
                ],
                ['${agent.id} paste Fix the parser.', null],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
