import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show failureOf, teamRoles;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A move to another agent that fails leaves the first agent as it was,
/// what moved it unsent, and says why (S650, item 8; the coordinator's
/// answer): what can be checked before the first agent stops refuses the
/// message, with nothing moved; a next agent that doesn't come in puts
/// the chat back on the first, resumed on its session, your message back
/// in its box, refused, and another agent's mail going to the first agent
/// once it's back.
void main() {
  withServerpod(
    'A move to another agent that fails',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// Has hc refuse every run of Codex in [world], "no room for it".
      void refuseCodex(PauseWorld world) {
        final answer = world.core.onCall;
        world.core.onCall = (method, params) =>
            method == 'terminal.run' &&
                (params['argv'] as List?)?.contains('codex') == true
            ? throw FakeHcError('refused', 'no room for it')
            : answer(method, params);
      }

      group(
        'Given Claude idle after a turn on session "s650-h1", with Codex picked to take it over, whose run hc refuses,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String claudeFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-h1', state: 'idle');
            claudeFile = transcriptOf(world, claude);
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            refuseCodex(world);
          });

          group(
            'when your message "Look again." goes, sent as "s650-h1-send",',
            () {
              late AgentView back;
              late SendFate fate;
              late ChatPage page;

              setUpAll(() async {
                await world.agents.sendToChat(
                  claude.chatId,
                  'Look again.',
                  sendId: 's650-h1-send',
                );
                back = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's650-h1',
                  path: claudeFile,
                );
                await until(
                  () async =>
                      (await world.agents.sendOnce.fateOf(
                        's650-h1-send',
                      )).kind ==
                      SendFateKind.refused,
                  what: 'your message refused',
                );
                fate = await world.agents.sendOnce.fateOf('s650-h1-send');
                page = await world.streams.page(claude.chatId);
              });

              test(
                'then the chat is Claude\'s again, no other agent waits, and Claude resumes session "s650-h1".',
                () {
                  final row = world.list.rowOf(claude.chatId)!;
                  expect(
                    [
                      row.agentKind,
                      row.nextAgent,
                      world.runsOf(claude.chatId).last,
                    ],
                    [
                      AgentKind.claude,
                      null,
                      containsAllInOrder(['--resume', 's650-h1']),
                    ],
                  );
                },
              );

              test(
                'then your message is refused, back in its box, saying it couldn\'t move to Codex and why, and Claude is typed none of it.',
                () {
                  expect(
                    [fate.kind, fate.reason, world.typedInto(back.id)],
                    [
                      SendFateKind.refused,
                      allOf(
                        startsWith('it couldn\'t move to Codex: '),
                        contains('no room for it'),
                      ),
                      isEmpty,
                    ],
                  );
                },
              );

              test('then its chat shows no line of a move.', () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.switchedAgent) item.id,
                  ],
                  isEmpty,
                );
              });
            },
          );
        },
      );

      group(
        'Given Claude idle after a turn on session "s650-h2", with Codex picked to take it over, whose run hc refuses,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String claudeFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-h2', state: 'idle');
            claudeFile = transcriptOf(world, claude);
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            refuseCodex(world);
          });

          group(
            'when another agent\'s mail "The release is cut." moves it,',
            () {
              late AgentView back;
              late AgentView other;

              setUpAll(() async {
                other = await world.launch();
                await world.agents.sendToChat(
                  claude.chatId,
                  'The release is cut.',
                  caller: other.id,
                );
                back = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's650-h2',
                  path: claudeFile,
                );
                await until(
                  () => world.typedInto(back.id).isNotEmpty,
                  what: 'Claude\'s first message',
                );
              });

              test(
                'then Claude, back on its session, is typed that mail alone, once.',
                () {
                  expect(world.typedInto(back.id), [
                    '<hc from="${other.id}">The release is cut.</hc>',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude idle after a turn on session "s650-h3", with Codex picked to take it over in the role reviewer, whose file is gone since,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-h3', state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
                role: 'reviewer',
              ),
            );
            await File('${world.agents.roles!.directory}/reviewer.md').delete();
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(claude.chatId, 'Look again.'),
              );
            });

            test(
              'then it is refused as invalid, Claude is neither stopped nor typed it, and nothing else runs.',
              () {
                expect(
                  [
                    (failure as AgentException?)?.kind,
                    world.callsTo(claude.id),
                    world.typedInto(claude.id),
                    world.runsOf(claude.chatId).length,
                  ],
                  [
                    AgentErrorKind.invalid,
                    isNot(contains('terminal.kill')),
                    isEmpty,
                    1,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s650-h4", in no role, pinned to its subscription by you, with Codex picked to take it over in the role reviewer, whose run hc refuses,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String claudeFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-h4', state: 'idle');
            claudeFile = transcriptOf(world, claude);
            await world.agents.pinSubscription(
              claude.chatId,
              pinned: true,
              by: 'you',
            );
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
                role: 'reviewer',
              ),
            );
            refuseCodex(world);
          });

          group(
            'when your message "Look again." goes, sent as "s650-h4-send",',
            () {
              setUpAll(() async {
                await world.agents.sendToChat(
                  claude.chatId,
                  'Look again.',
                  sendId: 's650-h4-send',
                );
                await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's650-h4',
                  path: claudeFile,
                );
              });

              test(
                'then the chat is Claude\'s in no role, still pinned by you, and Claude resumes given no role.',
                () {
                  final chat = world.chatOf(claude.chatId);
                  expect(
                    [
                      chat.agentKind,
                      chat.role,
                      chat.pinnedAt != null,
                      chat.pinnedBy,
                      world.runsOf(claude.chatId).last.join(' '),
                    ],
                    [
                      AgentKind.claude,
                      null,
                      true,
                      'you',
                      isNot(contains('You review the change.')),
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
