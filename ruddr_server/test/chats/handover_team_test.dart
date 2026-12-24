import 'package:ruddr_server/src/generated/protocol.dart';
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
            late AgentView codex;

            setUpAll(() async {
              await world.agents.sendToChat(
                member.chatId,
                'Go on.',
                caller: coordinator.id,
              );
              codex = await movedAgentIn(
                world,
                member.chatId,
                left: member,
                session: 's650-m2-codex',
                path: await newTranscript('s650-m2-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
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
