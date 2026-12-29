import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show LoginStatus;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A team's chats move to another agent too (S650, item 7): a coordinator
/// moves a member with `ruddr agent pick <member> --agent <agent>`, as your
/// pick on its card does, the member keeping its name, its team and its
/// role, and its coordinator told once it moved; a coordinator moved keeps
/// its team.
void main() {
  withServerpod(
    'A team\'s chats move to another agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// The lines [coordinator]'s agent is owed of its members' moves, in
      /// order (mechanics only).
      List<String> linesTo(PauseWorld world, AgentView coordinator) => [
        for (final each in world.agents.handoverOwedTo(coordinator.chatId))
          each.line,
      ];

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "s650-m1",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            coordinator = await claudeIn(
              world,
              session: 's650-m1-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's650-m1',
            );
          });

          group(
            'when its coordinator picks Codex for it with `ruddr agent pick implementer --agent codex --model terra --effort high`,',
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
              });

              test(
                'then its line says the implementer moves to Codex · terra · high with its next message, and its row names Codex in the role implementer, on Main, nothing started.',
                () {
                  expect(
                    [
                      line,
                      world.list.rowOf(member.chatId)!.nextAgent?.toJson(),
                      world.runsOf(member.chatId).length,
                    ],
                    [
                      'implementer moves to Codex · terra · high with its '
                          'next message, chat ${member.chatId}',
                      NextAgent(
                        agentKind: AgentKind.codex,
                        runsOn: RunsOn(
                          model: 'terra',
                          effort: 'high',
                          id: 'gpt-6.1-terra',
                        ),
                        role: 'implementer',
                        subscription: 'Main',
                      ).toJson(),
                      1,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "l702-m1", on a server that writes Codex\'s terra and high,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            coordinator = await claudeIn(
              world,
              session: 'l702-m1-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 'l702-m1',
            );
          });

          test(
            'when its coordinator picks Codex for it with `ruddr agent pick implementer --agent codex --model Terra --effort High`, '
            'then its line says it moves to Codex · terra · high, as the lists write them (L702).',
            () async {
              final line = await world.team.pickAgent(
                tokenOf(world.core, coordinator.chatId),
                'implementer',
                'codex',
                model: 'Terra',
                effort: 'High',
              );

              expect(
                line,
                'implementer moves to Codex · terra · high with its next '
                'message, chat ${member.chatId}',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "s650-m2", with Codex picked for it by its coordinator,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            coordinator = await claudeIn(
              world,
              session: 's650-m2-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's650-m2',
            );
            await world.team.pickAgent(
              tokenOf(world.core, coordinator.chatId),
              'implementer',
              'codex',
              model: 'terra',
              effort: 'high',
            );
          });

          group('when its coordinator\'s mail "Go on." moves it,', () {
            setUpAll(() async {
              await world.agents.sendToChat(
                member.chatId,
                'Go on.',
                caller: coordinator.id,
              );
              await movedAgentIn(
                world,
                member.chatId,
                left: member,
                session: 's650-m2-codex',
                path: await newTranscript('s650-m2-codex'),
              );
              await until(
                () => linesTo(world, coordinator).isNotEmpty,
                what: 'its coordinator\'s line',
              );
            });

            test(
              'then Codex runs in the role implementer, the chat keeps its name and its team, and the coordinator\'s row lists it.',
              () {
                final chat = world.chatOf(member.chatId);
                expect(
                  [
                    chat.agentKind,
                    chat.role,
                    chat.memberName,
                    chat.coordinatorChatId,
                    [
                      for (final each
                          in world.list.rowOf(coordinator.chatId)!.members ??
                              const <TeamMember>[])
                        each.chatId,
                    ],
                  ],
                  [
                    AgentKind.codex,
                    'implementer',
                    'implementer',
                    coordinator.chatId,
                    [member.chatId],
                  ],
                );
              },
            );

            test(
              'then its coordinator is owed the line "implementer moved to Codex · terra · high".',
              () {
                expect(
                  [
                    for (final each in world.agents.handoverOwedTo(
                      coordinator.chatId,
                    ))
                      each.line,
                  ],
                  ['implementer moved to Codex · terra · high'],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "s738-m1", with Codex picked for it by its coordinator, which isn\'t signed in here,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            coordinator = await claudeIn(
              world,
              session: 's738-m1-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's738-m1',
            );
            world.agents.loginStatus = (kind, {file, token}) async =>
                LoginStatus(loggedIn: kind != AgentKind.codex);
            await world.team.pickAgent(
              tokenOf(world.core, coordinator.chatId),
              'implementer',
              'codex',
            );
          });

          group(
            'when its coordinator sends it "Go on.", then "And test it.", and picks Codex and sends "Now?" again,',
            () {
              late List<String> afterTwo;
              late List<String> afterAnew;

              setUpAll(() async {
                for (final mail in ['Go on.', 'And test it.']) {
                  await world.agents.sendToChat(
                    member.chatId,
                    mail,
                    caller: coordinator.id,
                  );
                }
                afterTwo = linesTo(world, coordinator);
                await world.team.pickAgent(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'claude',
                );
                await world.team.pickAgent(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'codex',
                );
                await world.agents.sendToChat(
                  member.chatId,
                  'Now?',
                  caller: coordinator.id,
                );
                afterAnew = linesTo(world, coordinator);
              });

              test(
                'then it hears once for each pick that the implementer couldn\'t move to Codex, why, and that it\'s still on Claude.',
                () {
                  const line =
                      'implementer couldn\'t move to Codex: Codex isn\'t '
                      'signed in here; it\'s still on Claude';
                  expect(
                    [afterTwo, afterAnew],
                    [
                      [line],
                      [line, line],
                    ],
                  );
                },
              );

              test(
                'then the implementer is Claude\'s, neither stopped nor kept from its mail.',
                () {
                  expect(
                    [
                      world.chatOf(member.chatId).agentKind,
                      world.callsTo(member.id).contains('terminal.kill'),
                      world.typedInto(member.id),
                    ],
                    [
                      AgentKind.claude,
                      false,
                      contains(contains('Go on.')),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude, and its member implementer on Claude, idle after its task on session "s738-m2", with Codex picked for it by its coordinator, and its mail "Go on." gone, Codex up at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            coordinator = await claudeIn(
              world,
              session: 's738-m2-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's738-m2',
            );
            await world.team.pickAgent(
              tokenOf(world.core, coordinator.chatId),
              'implementer',
              'codex',
            );
            await world.agents.sendToChat(
              member.chatId,
              'Go on.',
              caller: coordinator.id,
            );
            await until(
              () =>
                  world.agentOf(member.chatId)?.id != member.id &&
                  world.agentOf(member.chatId) != null,
              what: 'Codex in the implementer\'s chat',
            );
          });

          group('when Codex\'s process ends there,', () {
            late List<String> before;

            setUpAll(() async {
              before = linesTo(world, coordinator);
              world.terminals.exit(world.agentOf(member.chatId)!.id);
              await until(
                () => linesTo(world, coordinator).isNotEmpty,
                what: 'its coordinator\'s line',
              );
            });

            test(
              'then its coordinator hears one line, that the implementer couldn\'t move to Codex, why, and that it\'s on Claude again, and never that it moved.',
              () {
                expect(
                  [before, linesTo(world, coordinator)],
                  [
                    isEmpty,
                    [
                      'implementer couldn\'t move to Codex: its process '
                          'ended; it\'s on Claude again',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator on Claude, idle after a turn on session "s650-m3-lead", with its member implementer, and Codex picked for the coordinator,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            coordinator = await claudeIn(
              world,
              session: 's650-m3-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's650-m3',
            );
            await world.agents.pickAgent(
              coordinator.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
          });

          group('when your message "Plan the next round." moves it,', () {
            late AgentView codex;

            setUpAll(() async {
              await world.agents.sendToChat(
                coordinator.chatId,
                'Plan the next round.',
              );
              codex = await movedAgentIn(
                world,
                coordinator.chatId,
                left: coordinator,
                session: 's650-m3-codex',
                path: await newTranscript('s650-m3-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );
            });

            test(
              'then Codex runs as the coordinator, and its member runs on in its team, never stopped.',
              () {
                expect(
                  [
                    world.chatOf(coordinator.chatId).agentKind,
                    world.chatOf(member.chatId).coordinatorChatId,
                    world.callsTo(member.id),
                    world.agentOf(member.chatId)?.id,
                  ],
                  [
                    AgentKind.codex,
                    coordinator.chatId,
                    isNot(contains('terminal.kill')),
                    member.id,
                  ],
                );
              },
            );
          });
        },
      );
    },
  );
}
