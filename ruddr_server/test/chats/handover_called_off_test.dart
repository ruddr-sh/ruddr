import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentPhase;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show LoginStatus;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show failureOf, teamRoles, tokenOf;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Another agent picked while a chat is on its way to one, whose first
/// message isn't in (S746; other-agents.md, *It moves with your next
/// message*), at each step of that move: the first agent still stopping, the
/// next one's run asked of hc and not answered, up at its sign-in, or in with
/// nothing typed yet. The one on its way ends before any other runs, and the
/// chat goes to the one you picked, or is the first agent's again, with what
/// you sent.
void main() {
  withServerpod(
    'An agent picked while a chat is on its way to another',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// Each agent [world]'s hc runs in [first]'s chat from now on, and each
      /// it ends there for the server, by its program, as they come: other
      /// scenarios' chats, in the same database, aside (mechanics only).
      List<String> stepsIn(PauseWorld world, AgentView first) {
        final steps = <String>[];
        final programs = {first.id: first.kind.name};
        world.terminals.onRun = (terminal) {
          final run = world.terminals.records[terminal]!;
          if ((run['labels']! as Map)['ruddr.chat'] != '${first.chatId}') {
            return;
          }
          final program = [
            'claude',
            'codex',
            'grok',
          ].firstWhere((run['argv']! as List).contains);
          programs[terminal] = program;
          steps.add('$program runs');
        };
        final answer = world.core.onCall;
        world.core.onCall = (method, params) {
          if (programs[params['terminal']] case final program?
              when method == 'terminal.kill') {
            steps.add('$program ends');
          }
          return answer(method, params);
        };
        return steps;
      }

      /// A new world with Claude in a chat, idle after a turn on [session],
      /// Grok picked to take it over, and what hc does since (mechanics
      /// only).
      Future<({PauseWorld world, AgentView claude, List<String> steps})>
      grokPicked({required String session}) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
        );
        final claude = await idleIn(world, AgentKind.claude, session: session);
        final steps = stepsIn(world, claude);
        await world.agents.pickAgent(
          claude.chatId,
          NextAgent(agentKind: AgentKind.grok),
        );
        return (world: world, claude: claude, steps: steps);
      }

      /// Holds what [world]'s hc does for each call that [matches], till the
      /// returned completer completes (mechanics only).
      Completer<void> holding(
        PauseWorld world,
        bool Function(String method, Map<String, Object?> params) matches,
      ) {
        final release = Completer<void>();
        final answer = world.core.onCall;
        world.core.onCall = (method, params) =>
            !release.isCompleted && matches(method, params)
            ? release.future.then((_) => answer(method, params))
            : answer(method, params);
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        return release;
      }

      /// The terminal [kind]'s agent comes up in, in the chat [first] was
      /// in, once it has (mechanics only).
      Future<String> up(
        PauseWorld world,
        AgentView first,
        AgentKind kind,
      ) async {
        await until(
          () => switch (world.agentOf(first.chatId)) {
            final agent? =>
              agent.kind == kind && agent.live && agent.id != first.id,
            null => false,
          },
          what: '${kind.name} in chat ${first.chatId}',
        );
        return world.agentOf(first.chatId)!.id;
      }

      /// hc saying the agent in terminal [agent] of [chatId]'s chat asks to
      /// sign in, as its record has it (mechanics only).
      Future<void> asksToSignIn(
        PauseWorld world,
        int chatId,
        String agent,
      ) async {
        world.terminals.status(agent, 'blocked', kind: 'auth', msg: 'Sign in');
        await world.agents.until(
          chatId,
          (record) => record.liveTerminal?.status == AgentState.blocked,
          timeout: hangAfter,
        );
      }

      /// What the agent in terminal [agent] is typed once it's idle, as soon
      /// as anything is (mechanics only).
      Future<List<String>> typedOnce(PauseWorld world, String agent) async {
        await world.status(agent, 'idle');
        await until(
          () => world.typedInto(agent).isNotEmpty,
          what: 'what $agent is typed',
        );
        return world.typedInto(agent);
      }

      /// The agents [chatId]'s thread says it switched to, in order
      /// (mechanics only).
      Future<List<AgentKind?>> switchesIn(
        PauseWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.streams.page(chatId)).items)
          if (item.kind == ChatItemKind.switchedAgent) item.agentSwitch?.to,
      ];

      /// Whose chat [chatId]'s is on its row, whom its card names to take it
      /// over, and the session its row in the database keeps (mechanics
      /// only).
      Future<List<Object?>> standsAs(PauseWorld world, int chatId) async {
        final row = world.list.rowOf(chatId)!;
        final kept = await Chat.db.findById(builder.build(), chatId);
        return [
          row.agentKind,
          row.nextAgent?.agentKind,
          kept?.agentKind,
          kept?.sessionId,
        ];
      }

      /// The lines [coordinator] is owed of its members' moves (mechanics
      /// only).
      List<String> linesTo(PauseWorld world, AgentView coordinator) => [
        for (final each in world.agents.handoverOwedTo(coordinator.chatId))
          each.line,
      ];

      /// A new world with a coordinator on Claude and its member
      /// implementer, on Claude too, idle after its task on [session],
      /// moved to Grok by its coordinator's pick and mail, and Grok up at
      /// its sign-in (mechanics only).
      Future<({PauseWorld world, AgentView coordinator, AgentView member})>
      memberMoving({required String session}) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
        );
        final coordinator = await claudeIn(
          world,
          session: '$session-lead',
          state: 'idle',
        );
        final member = await memberIn(
          world,
          coordinator,
          role: 'implementer',
          task: 'Fix the parser',
          session: session,
        );
        await world.team.pickAgent(
          tokenOf(world.core, coordinator.chatId),
          'implementer',
          'grok',
        );
        await world.agents.sendToChat(
          member.chatId,
          'Go on.',
          caller: coordinator.id,
        );
        await asksToSignIn(
          world,
          member.chatId,
          await up(world, member, AgentKind.grok),
        );
        return (world: world, coordinator: coordinator, member: member);
      }

      group(
        'Given Claude idle after a turn on session "s746-stop-codex", with Grok picked to take it over, your message "Look again." gone, and Claude still stopping,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;
          late Completer<void> release;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-stop-codex',
            );
            release = holding(
              world,
              (method, params) =>
                  method == 'terminal.kill' && params['terminal'] == claude.id,
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await until(
              () => world.callsTo(claude.id).contains('terminal.kill'),
              what: 'Claude\'s end asked of hc',
            );
          });

          group('when you pick Codex, and Claude has stopped,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              release.complete();
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.codex),
              );
            });

            test(
              'then Codex alone runs once Claude has stopped, Claude never back between.',
              () {
                expect(steps, [
                  'claude ends',
                  'codex runs',
                ]);
              },
            );

            test(
              'then the chat is Codex\'s, its card naming no other agent, and its thread says it switched to Codex alone.',
              () async {
                expect(
                  [
                    ...(await standsAs(world, claude.chatId)).take(3),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.codex,
                    null,
                    AgentKind.codex,
                    [AgentKind.codex],
                  ],
                );
              },
            );

            test(
              'then Codex is typed your message once, at the end of the note that it takes the chat over from Claude.',
              () {
                expect(typed, [
                  allOf(
                    startsWith('You take this chat over from Claude'),
                    endsWith('\n\nLook again.'),
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-stop-claude", with Grok picked to take it over, your message "Look again." gone, and Claude still stopping,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;
          late Completer<void> release;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-stop-claude',
            );
            release = holding(
              world,
              (method, params) =>
                  method == 'terminal.kill' && params['terminal'] == claude.id,
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await until(
              () => world.callsTo(claude.id).contains('terminal.kill'),
              what: 'Claude\'s end asked of hc',
            );
          });

          group('when you pick Claude again, and Claude has stopped,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );
              release.complete();
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.claude),
              );
            });

            test(
              'then no other agent runs, and Claude resumes session "s746-stop-claude".',
              () {
                expect(
                  [steps, world.runsOf(claude.chatId).last],
                  [
                    [
                      'claude ends',
                      'claude runs',
                    ],
                    containsAllInOrder([
                      'claude',
                      '--resume',
                      's746-stop-claude',
                    ]),
                  ],
                );
              },
            );

            test(
              'then the chat is Claude\'s as it was, its card naming no other agent, and its thread says nothing of a switch.',
              () async {
                expect(
                  [
                    ...await standsAs(world, claude.chatId),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.claude,
                    null,
                    AgentKind.claude,
                    's746-stop-claude',
                    isEmpty,
                  ],
                );
              },
            );

            test('then Claude is typed your message alone, once.', () {
              expect(typed, ['Look again.']);
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-run-codex", with Grok picked to take it over, your message "Look again." gone, and Grok\'s run asked of hc, which hasn\'t answered,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;
          late Completer<void> release;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-run-codex',
            );
            release = holding(
              world,
              (method, params) =>
                  method == 'terminal.run' &&
                  (params['argv']! as List).contains('grok'),
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await until(
              () => world.runsOf(claude.chatId).last.contains('grok'),
              what: 'Grok\'s run asked of hc',
            );
          });

          group('when you pick Codex, and hc answers,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              release.complete();
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.codex),
              );
            });

            test(
              'then Grok ends, and only then Codex runs, Claude never back between.',
              () {
                expect(steps, [
                  'claude ends',
                  'grok runs',
                  'grok ends',
                  'codex runs',
                ]);
              },
            );

            test(
              'then the chat is Codex\'s, its card naming no other agent, and its thread says it switched to Codex alone.',
              () async {
                expect(
                  [
                    ...(await standsAs(world, claude.chatId)).take(3),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.codex,
                    null,
                    AgentKind.codex,
                    [AgentKind.codex],
                  ],
                );
              },
            );

            test(
              'then Codex is typed your message once, at the end of the note that it takes the chat over from Claude.',
              () {
                expect(typed, [
                  allOf(
                    startsWith('You take this chat over from Claude'),
                    endsWith('\n\nLook again.'),
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-run-claude", with Grok picked to take it over, your message "Look again." gone, and Grok\'s run asked of hc, which hasn\'t answered,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;
          late Completer<void> release;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-run-claude',
            );
            release = holding(
              world,
              (method, params) =>
                  method == 'terminal.run' &&
                  (params['argv']! as List).contains('grok'),
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await until(
              () => world.runsOf(claude.chatId).last.contains('grok'),
              what: 'Grok\'s run asked of hc',
            );
          });

          group('when you pick Claude again, and hc answers,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );
              release.complete();
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.claude),
              );
            });

            test(
              'then Grok ends, and only then Claude resumes session "s746-run-claude".',
              () {
                expect(
                  [steps, world.runsOf(claude.chatId).last],
                  [
                    [
                      'claude ends',
                      'grok runs',
                      'grok ends',
                      'claude runs',
                    ],
                    containsAllInOrder([
                      'claude',
                      '--resume',
                      's746-run-claude',
                    ]),
                  ],
                );
              },
            );

            test(
              'then the chat is Claude\'s as it was, its card naming no other agent, and its thread says nothing of a switch.',
              () async {
                expect(
                  [
                    ...await standsAs(world, claude.chatId),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.claude,
                    null,
                    AgentKind.claude,
                    's746-run-claude',
                    isEmpty,
                  ],
                );
              },
            );

            test('then Claude is typed your message alone, once.', () {
              expect(typed, ['Look again.']);
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-sign-codex", with Grok picked to take it over, your message "Look again." gone, and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-sign-codex',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            final grok = await up(world, claude, AgentKind.grok);
            await asksToSignIn(world, claude.chatId, grok);
          });

          group('when you pick Codex,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.codex),
              );
            });

            test(
              'then Grok ends, and only then Codex runs, Claude never back between.',
              () {
                expect(steps, [
                  'claude ends',
                  'grok runs',
                  'grok ends',
                  'codex runs',
                ]);
              },
            );

            test(
              'then the chat is Codex\'s, its card naming no other agent, and its thread says it switched to Codex alone.',
              () async {
                expect(
                  [
                    ...(await standsAs(world, claude.chatId)).take(3),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.codex,
                    null,
                    AgentKind.codex,
                    [AgentKind.codex],
                  ],
                );
              },
            );

            test(
              'then Codex is typed your message once, at the end of the note that it takes the chat over from Claude.',
              () {
                expect(typed, [
                  allOf(
                    startsWith('You take this chat over from Claude'),
                    endsWith('\n\nLook again.'),
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-sign-claude", with Grok picked to take it over, your message "Look again." gone, and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-sign-claude',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            final grok = await up(world, claude, AgentKind.grok);
            await asksToSignIn(world, claude.chatId, grok);
          });

          group('when you pick Claude again,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.claude),
              );
            });

            test(
              'then Grok ends, and only then Claude resumes session "s746-sign-claude".',
              () {
                expect(
                  [steps, world.runsOf(claude.chatId).last],
                  [
                    [
                      'claude ends',
                      'grok runs',
                      'grok ends',
                      'claude runs',
                    ],
                    containsAllInOrder([
                      'claude',
                      '--resume',
                      's746-sign-claude',
                    ]),
                  ],
                );
              },
            );

            test(
              'then the chat is Claude\'s as it was, its card naming no other agent, and its thread says nothing of a switch.',
              () async {
                expect(
                  [
                    ...await standsAs(world, claude.chatId),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.claude,
                    null,
                    AgentKind.claude,
                    's746-sign-claude',
                    isEmpty,
                  ],
                );
              },
            );

            test('then Claude is typed your message alone, once.', () {
              expect(typed, ['Look again.']);
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-in-codex", with Grok picked to take it over, your message "Look again." gone, and Grok in, at work as it starts, typed nothing yet,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-in-codex',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            final grok = await up(world, claude, AgentKind.grok);
            await world.status(grok, 'working');
          });

          group('when you pick Codex,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.codex),
              );
            });

            test(
              'then Grok ends, and only then Codex runs, Claude never back between.',
              () {
                expect(steps, [
                  'claude ends',
                  'grok runs',
                  'grok ends',
                  'codex runs',
                ]);
              },
            );

            test(
              'then the chat is Codex\'s, its card naming no other agent, and its thread says it switched to Codex alone.',
              () async {
                expect(
                  [
                    ...(await standsAs(world, claude.chatId)).take(3),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.codex,
                    null,
                    AgentKind.codex,
                    [AgentKind.codex],
                  ],
                );
              },
            );

            test(
              'then Codex is typed your message once, at the end of the note that it takes the chat over from Claude.',
              () {
                expect(typed, [
                  allOf(
                    startsWith('You take this chat over from Claude'),
                    endsWith('\n\nLook again.'),
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-in-claude", with Grok picked to take it over, your message "Look again." gone, and Grok in, at work as it starts, typed nothing yet,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-in-claude',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            final grok = await up(world, claude, AgentKind.grok);
            await world.status(grok, 'working');
          });

          group('when you pick Claude again,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.claude),
              );
            });

            test(
              'then Grok ends, and only then Claude resumes session "s746-in-claude".',
              () {
                expect(
                  [steps, world.runsOf(claude.chatId).last],
                  [
                    [
                      'claude ends',
                      'grok runs',
                      'grok ends',
                      'claude runs',
                    ],
                    containsAllInOrder([
                      'claude',
                      '--resume',
                      's746-in-claude',
                    ]),
                  ],
                );
              },
            );

            test(
              'then the chat is Claude\'s as it was, its card naming no other agent, and its thread says nothing of a switch.',
              () async {
                expect(
                  [
                    ...await standsAs(world, claude.chatId),
                    await switchesIn(world, claude.chatId),
                  ],
                  [
                    AgentKind.claude,
                    null,
                    AgentKind.claude,
                    's746-in-claude',
                    isEmpty,
                  ],
                );
              },
            );

            test('then Claude is typed your message alone, once.', () {
              expect(typed, ['Look again.']);
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-two", with Grok picked to take it over, your messages "First." and "Second." gone, and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (:world, :claude, steps: _) = await grokPicked(session: 's746-two');
            await world.agents.sendToChat(claude.chatId, 'First.');
            await world.agents.sendToChat(claude.chatId, 'Second.');
            await asksToSignIn(
              world,
              claude.chatId,
              await up(world, claude, AgentKind.grok),
            );
          });

          group('when you pick Codex, and it comes in,', () {
            late String typed;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              final codex = await up(world, claude, AgentKind.codex);
              await world.status(codex, 'idle');
              await until(
                () => world.typedInto(codex).join('\n').contains('Second.'),
                what: 'both messages in Codex',
              );
              typed = world.typedInto(codex).join('\n');
            });

            test('then Codex is typed both, in the order you sent them.', () {
              expect(
                typed.indexOf('First.'),
                allOf(isNonNegative, lessThan(typed.indexOf('Second.'))),
              );
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-none1", with Grok picked to take it over, Grok up at its sign-in for your message, and that message cancelled,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-none1',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await asksToSignIn(
              world,
              claude.chatId,
              await up(world, claude, AgentKind.grok),
            );
            await world.agents.cancelHeld(
              claude.chatId,
              world.agents.heldOf(claude.chatId).single.id,
            );
          });

          group('when you pick Codex, and it comes in idle,', () {
            late String codex;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              codex = await up(world, claude, AgentKind.codex);
              await world.status(codex, 'idle');
            });

            test(
              'then the chat is Codex\'s, Grok ended before it ran, and it waits for your next message.',
              () {
                expect(
                  [
                    world.list.rowOf(claude.chatId)?.agentKind,
                    steps.sublist(1),
                    world.typedInto(codex),
                  ],
                  [
                    AgentKind.codex,
                    ['grok runs', 'grok ends', 'codex runs'],
                    isEmpty,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-none2", with Grok picked to take it over, Grok up at its sign-in for your message, and that message cancelled,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (:world, :claude, steps: _) = await grokPicked(
              session: 's746-none2',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await asksToSignIn(
              world,
              claude.chatId,
              await up(world, claude, AgentKind.grok),
            );
            await world.agents.cancelHeld(
              claude.chatId,
              world.agents.heldOf(claude.chatId).single.id,
            );
          });

          group('when you pick Claude again, and it\'s back idle,', () {
            late String back;

            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.claude),
              );
              back = await up(world, claude, AgentKind.claude);
              await world.status(back, 'idle');
              await world.agents.until(
                claude.chatId,
                (record) => record.phase == AgentPhase.resting,
                timeout: hangAfter,
              );
            });

            test(
              'then Claude rests on session "s746-none2", as before the move, typed nothing.',
              () {
                expect(
                  [
                    world.runsOf(claude.chatId).last,
                    world.agents.recordOf(claude.chatId)?.phase,
                    world.typedInto(back),
                  ],
                  [
                    containsAllInOrder(['claude', '--resume', 's746-none2']),
                    AgentPhase.resting,
                    isEmpty,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-race", with Grok picked to take it over, and your message "Look again." being typed into Grok, hc yet to answer,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String grok;
          late Completer<void> answer;

          setUpAll(() async {
            (:world, :claude, steps: _) = await grokPicked(
              session: 's746-race',
            );
            answer = Completer();
            final typing = Completer<void>();
            world.terminals.answeringSend = (terminal, text) {
              if (!typing.isCompleted) typing.complete();
              return answer.future;
            };
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            grok = await up(world, claude, AgentKind.grok);
            await world.status(grok, 'idle');
            await typing.future.timeout(hangAfter);
          });

          group('when you pick Codex, and hc takes that message,', () {
            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(agentKind: AgentKind.codex),
              );
              answer.complete();
              await world.agents.until(
                claude.chatId,
                (record) => record.stillMoving == null,
                timeout: hangAfter,
              );
            });

            test(
              'then the chat is Grok\'s, never ended, with your message in it once, and Codex waits to take it over with your next one.',
              () {
                final row = world.list.rowOf(claude.chatId)!;
                expect(
                  [
                    row.agentKind,
                    row.nextAgent?.agentKind,
                    world.callsTo(grok).contains('terminal.kill'),
                    world.typedInto(grok),
                  ],
                  [
                    AgentKind.grok,
                    AgentKind.codex,
                    false,
                    [endsWith('Look again.')],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-start", with Grok picked to take it over, your message "Look again." gone, Grok up at its sign-in, Codex picked since, and the server stopped before hc ended Grok,',
        () {
          late PauseWorld before;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (world: before, :claude, :steps) = await grokPicked(
              session: 's746-start',
            );
            await before.agents.sendToChat(claude.chatId, 'Look again.');
            final grok = await up(before, claude, AgentKind.grok);
            await asksToSignIn(before, claude.chatId, grok);
            final answer = before.core.onCall;
            before.core.onCall = (method, params) =>
                method == 'terminal.kill' && params['terminal'] == grok
                ? Completer<Object?>().future
                : answer(method, params);
            await before.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
            await until(
              () => before.callsTo(grok).contains('terminal.kill'),
              what: 'Grok\'s end asked of hc',
            );
            await before.close();
            before.core.onCall = answer;
          });

          group('when the server starts again, and Codex comes in,', () {
            late PauseWorld after;
            late List<String> typed;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
                models: await listing(handoverModels),
              );
              typed = await typedOnce(
                after,
                await up(after, claude, AgentKind.codex),
              );
            });

            test('then Grok ended first, and Codex ran once.', () {
              expect(steps.sublist(1), [
                'grok runs',
                'grok ends',
                'codex runs',
              ]);
            });

            test(
              'then the chat is Codex\'s, typed your message once, at the end of the note that it takes the chat over from Claude.',
              () {
                expect(
                  [after.list.rowOf(claude.chatId)?.agentKind, typed],
                  [
                    AgentKind.codex,
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        endsWith('\n\nLook again.'),
                      ),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-twice", with Grok picked to take it over, your message "Look again." gone, and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(
              session: 's746-twice',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await asksToSignIn(
              world,
              claude.chatId,
              await up(world, claude, AgentKind.grok),
            );
          });

          group('when you pick Codex twice, and it comes in,', () {
            late List<String> typed;

            setUpAll(() async {
              await Future.wait([
                world.agents.pickAgent(
                  claude.chatId,
                  NextAgent(agentKind: AgentKind.codex),
                ),
                world.agents.pickAgent(
                  claude.chatId,
                  NextAgent(agentKind: AgentKind.codex),
                ),
              ]);
              typed = await typedOnce(
                world,
                await up(world, claude, AgentKind.codex),
              );
            });

            test('then Codex runs once, and is typed your message once.', () {
              expect(
                [steps.where((step) => step == 'codex runs'), typed],
                [hasLength(1), hasLength(1)],
              );
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-last", with Grok picked to take it over, your message "Look again." gone, Grok up at its sign-in, and Codex\'s login slow to read,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> steps;
          late Completer<void> read;

          setUpAll(() async {
            (:world, :claude, :steps) = await grokPicked(session: 's746-last');
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await asksToSignIn(
              world,
              claude.chatId,
              await up(world, claude, AgentKind.grok),
            );
            read = Completer();
            world.agents.loginStatus = (kind, {file, token}) async {
              await read.future.timeout(hangAfter);
              return const LoginStatus(loggedIn: true);
            };
          });

          group(
            'when you pick Codex, then Claude again, and that login reads as in,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final picks = [
                  world.agents.pickAgent(
                    claude.chatId,
                    NextAgent(agentKind: AgentKind.codex),
                  ),
                  world.agents.pickAgent(
                    claude.chatId,
                    NextAgent(agentKind: AgentKind.claude),
                  ),
                ];
                await pumpEventQueue();
                read.complete();
                await Future.wait(picks).timeout(hangAfter);
                typed = await typedOnce(
                  world,
                  await up(world, claude, AgentKind.claude),
                );
              });

              test(
                'then your last pick stands: Claude is back, typed your message, and Codex never ran.',
                () {
                  expect(
                    [typed, steps.contains('codex runs')],
                    [
                      ['Look again.'],
                      false,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude idle after a turn on session "s746-out", with Grok picked to take it over, your message "Look again." gone, Grok up at its sign-in, and Codex\'s login read as out,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String grok;

          setUpAll(() async {
            (:world, :claude, steps: _) = await grokPicked(session: 's746-out');
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            grok = await up(world, claude, AgentKind.grok);
            await asksToSignIn(world, claude.chatId, grok);
            world.agents.loginStatus = (kind, {file, token}) async =>
                const LoginStatus(loggedIn: false);
          });

          group('when you pick Codex,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.pickAgent(
                  claude.chatId,
                  NextAgent(agentKind: AgentKind.codex),
                ),
              );
            });

            test(
              'then the pick is refused, as Codex isn\'t signed in here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Codex isn\'t signed in here',
                );
              },
            );

            test('then Grok is still on its way, never ended.', () {
              final row = world.list.rowOf(claude.chatId)!;
              expect(
                [
                  row.agentKind,
                  row.nextAgent,
                  world.callsTo(grok).contains('terminal.kill'),
                ],
                [AgentKind.grok, null, false],
              );
            });
          });
        },
      );

      group(
        'Given Claude idle on Haiku after a turn on session "s746-named", with Grok picked to take it over, your message "Look again." gone, and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (:world, :claude, steps: _) = await grokPicked(
              session: 's746-named',
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await asksToSignIn(
              world,
              claude.chatId,
              await up(world, claude, AgentKind.grok),
            );
          });

          group('when you pick Claude again, on Opus at high,', () {
            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(
                  agentKind: AgentKind.claude,
                  runsOn: RunsOn(model: 'Opus', effort: 'high'),
                ),
              );
              await up(world, claude, AgentKind.claude);
              await until(
                () => world.list.rowOf(claude.chatId)?.pick != null,
                what: 'your pick on its row',
              );
            });

            test('then Claude is back, with Opus at high picked for it.', () {
              final row = world.list.rowOf(claude.chatId)!;
              expect(
                [row.agentKind, row.pick?.model, row.pick?.effort],
                [AgentKind.claude, 'Opus', 'high'],
              );
            });
          });
        },
      );

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "s746-m1", its coordinator having picked Grok for it and mailed "Go on.", and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            (:world, :coordinator, :member) = await memberMoving(
              session: 's746-m1',
            );
          });

          group(
            'when its coordinator picks Codex for it with `ruddr agent pick implementer --agent codex --model terra --effort high`, and Codex has the mail,',
            () {
              late String line;

              setUpAll(() async {
                line = await world.team.pickAgent(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'codex',
                  model: 'terra',
                  effort: 'high',
                );
                await typedOnce(
                  world,
                  await up(world, member, AgentKind.codex),
                );
                await until(
                  () => linesTo(world, coordinator).isNotEmpty,
                  what: 'its coordinator\'s line',
                );
              });

              test(
                'then its line says the implementer moves to Codex · terra · high instead.',
                () {
                  expect(
                    line,
                    'implementer moves to Codex · terra · high instead, '
                    'chat ${member.chatId}',
                  );
                },
              );

              test(
                'then its coordinator hears of the move to Codex alone.',
                () {
                  expect(linesTo(world, coordinator), [
                    'implementer moved to Codex · terra · high',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "s746-m2", its coordinator having picked Grok for it and mailed "Go on.", and Grok up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            (:world, :coordinator, :member) = await memberMoving(
              session: 's746-m2',
            );
          });

          group(
            'when its coordinator picks Claude for it again with `ruddr agent pick implementer --agent claude`, and Claude has the mail,',
            () {
              late String line;
              late List<String> typed;

              setUpAll(() async {
                line = await world.team.pickAgent(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'claude',
                );
                typed = await typedOnce(
                  world,
                  await up(world, member, AgentKind.claude),
                );
              });

              test('then its line says the implementer stays with Claude.', () {
                expect(
                  line,
                  'implementer stays with Claude Code, chat ${member.chatId}',
                );
              });

              test(
                'then Claude is typed the mail alone, and its coordinator hears of no move.',
                () {
                  expect(
                    [typed, linesTo(world, coordinator)],
                    [
                      ['<hc from="${coordinator.id}">Go on.</hc>'],
                      isEmpty,
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
  );
}
