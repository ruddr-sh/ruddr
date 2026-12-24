import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show codexPrompt, codexReply, codexTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A chat moves to another agent with its next message, and back (S650;
/// other-agents.md, *A chat moves to another agent*; design page 112;
/// handover/p1 A and p2 A): another agent picked waits on the chat and
/// starts nothing; the next message stops the agent it leaves, typed
/// nothing more, and launches the next one as Start fresh's path does, its
/// first message the page's note with that message at its end; each agent
/// a chat had keeps its session, and going back resumes it, told where
/// what it missed begins.
void main() {
  withServerpod(
    'A chat moves to another agent with its next message',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given Claude in a chat, idle after a turn on session "s650-a",',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-a', state: 'idle');
          });

          group('when Codex is picked to take it over on terra · high,', () {
            setUpAll(() async {
              await world.agents.pickAgent(
                claude.chatId,
                NextAgent(
                  agentKind: AgentKind.codex,
                  runsOn: RunsOn(model: 'terra', effort: 'high'),
                ),
              );
            });

            test(
              'then nothing starts, Claude is typed nothing, and its row names Codex on terra · high, in no role, on Main.',
              () {
                expect(
                  [
                    world.runsOf(claude.chatId).length,
                    world.typedInto(claude.id),
                    world.list.rowOf(claude.chatId)!.agentKind,
                    world.list.rowOf(claude.chatId)!.nextAgent?.toJson(),
                  ],
                  [
                    1,
                    isEmpty,
                    AgentKind.claude,
                    NextAgent(
                      agentKind: AgentKind.codex,
                      runsOn: RunsOn(
                        model: 'terra',
                        effort: 'high',
                        id: 'gpt-6.1-terra',
                      ),
                      subscription: 'Main',
                    ).toJson(),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude in a chat, idle after a turn on session "s650-b1", with Codex picked to take it over on terra · high,',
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
            claude = await claudeIn(world, session: 's650-b1', state: 'idle');
            claudeFile = transcriptOf(world, claude);
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
          });

          group(
            'when your message "Look again." goes, and Codex comes in on session "s650-b2", idle,',
            () {
              late AgentView codex;
              late ChatPage page;

              setUpAll(() async {
                await world.agents.sendToChat(claude.chatId, 'Look again.');
                codex = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's650-b2',
                  path: await newTranscript('s650-b2'),
                );
                await until(
                  () => world.typedInto(codex.id).isNotEmpty,
                  what: 'Codex\'s first message',
                );
                page = await world.streams.page(claude.chatId);
              });

              test(
                'then Claude\'s agent is stopped, and was typed nothing of it.',
                () {
                  expect(
                    [world.callsTo(claude.id), world.typedInto(claude.id)],
                    [contains('terminal.kill'), isEmpty],
                  );
                },
              );

              test(
                'then Codex runs on gpt-6.1-terra at high, on a new session.',
                () {
                  expect(
                    world.runsOf(claude.chatId).last,
                    allOf(
                      containsAllInOrder([
                        'codex',
                        '-m',
                        'gpt-6.1-terra',
                        '-c',
                        'model_reasoning_effort=high',
                      ]),
                      isNot(contains('resume')),
                    ),
                  );
                },
              );

              test(
                'then Codex is typed the note of the move, naming Claude, since when it had the chat, and its transcript, with your message at its end.',
                () {
                  final since = noteClock(
                    world.chatOf(claude.chatId).createdAt,
                  );
                  expect(world.typedInto(codex.id), [
                    'You take this chat over from Claude (Haiku), which had '
                        'it since $since. The folder, the branch and the person you '
                        'work for are the same.\n'
                        '\n'
                        'Claude\'s own transcript, with every command\'s '
                        'output:\n'
                        '  $claudeFile  1 KB\n'
                        'Search it for what was said and done. Never write in '
                        'it.\n'
                        '\n'
                        'The files as they stand are right where the two '
                        'differ. Only the message below asks something of '
                        'you.\n'
                        '\n'
                        'Look again.',
                  ]);
                },
              );

              test(
                'then its row is Codex\'s, and no other agent waits.',
                () {
                  final row = world.list.rowOf(claude.chatId)!;
                  expect(
                    [row.agentKind, row.nextAgent],
                    [AgentKind.codex, null],
                  );
                },
              );

              test(
                'then its chat shows the line from Claude to Codex on terra · high.',
                () {
                  expect(
                    [
                      for (final item in page.items)
                        if (item.kind == ChatItemKind.switchedAgent)
                          item.agentSwitch?.toJson(),
                    ],
                    [
                      AgentSwitch(
                        from: AgentKind.claude,
                        to: AgentKind.codex,
                        runsOn: RunsOn(
                          model: 'terra',
                          effort: 'high',
                          id: 'gpt-6.1-terra',
                        ),
                      ).toJson(),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat moved from Claude, on Opus at high on session "s650-c1", to Codex on terra · high, on session "s650-c2", whose turn ended, with Claude picked again, its model and effort left out,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late AgentView codex;
          late String claudeFile;
          late String codexFile;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(
              world,
              session: 's650-c1',
              model: 'claude-opus-5-5',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            claudeFile = transcriptOf(world, claude);
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            codexFile = await newTranscript('s650-c2');
            codex = await movedAgentIn(
              world,
              claude.chatId,
              left: claude,
              session: 's650-c2',
              path: codexFile,
            );
            await until(
              () => world.typedInto(codex.id).isNotEmpty,
              what: 'Codex\'s first message',
            );
            final at = DateTime.now().toUtc();
            await appendLines(codexFile, [
              codexPrompt('prompt-s650-c2', 'Look again.', at),
              codexReply('reply-s650-c2', 'Two findings.', at),
              codexTurnEnd(at),
            ]);
            await world.status(codex.id, 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.claude, runsOn: null),
            );
          });

          test(
            'then its row names Claude on what it kept, Opus at high, on Main.',
            () {
              expect(
                world.list.rowOf(claude.chatId)!.nextAgent?.toJson(),
                NextAgent(
                  agentKind: AgentKind.claude,
                  runsOn: RunsOn(
                    model: 'Opus',
                    effort: 'high',
                    id: 'claude-opus-5-5',
                  ),
                  subscription: 'Main',
                ).toJson(),
              );
            },
          );

          group('when your message "Back to you." goes,', () {
            late AgentView back;
            late ChatPage page;

            setUpAll(() async {
              await world.agents.sendToChat(claude.chatId, 'Back to you.');
              back = await movedAgentIn(
                world,
                claude.chatId,
                left: codex,
                session: 's650-c1',
                path: claudeFile,
              );
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'Claude\'s first message',
              );
              page = await world.streams.page(claude.chatId);
            });

            test(
              'then Claude resumes session "s650-c1" on Opus at high.',
              () {
                expect(
                  world.runsOf(claude.chatId).last,
                  allOf(
                    containsAllInOrder(['--resume', 's650-c1']),
                    containsAllInOrder([
                      '--model',
                      'claude-opus-5-5',
                      '--effort',
                      'high',
                    ]),
                  ),
                );
              },
            );

            test(
              'then Claude is typed the note of getting the chat back from Codex, since the line that moved it there, naming Codex\'s transcript, with your message at its end.',
              () {
                final since = noteClock(
                  page.items
                      .firstWhere(
                        (item) => item.kind == ChatItemKind.switchedAgent,
                      )
                      .at,
                );
                // Each blank line typed into Claude holds a zero-width space,
                // which its line drops (S369).
                expect(world.typedInto(back.id), [
                  'You have this chat back from Codex (terra, high), which '
                      'had it since $since. The folder, the branch and the '
                      'person you work for are the same.\n'
                      '\u200b\n'
                      'Codex\'s own transcript, with every command\'s '
                      'output:\n'
                      '  $codexFile  1 KB\n'
                      'Search it for what was said and done. Never write in '
                      'it.\n'
                      '\u200b\n'
                      'The files as they stand are right where the two '
                      'differ. Only the message below asks something of '
                      'you.\n'
                      '\u200b\n'
                      'Back to you.',
                ]);
              },
            );

            test(
              'then Codex\'s agent is stopped, and its row is Claude\'s again.',
              () {
                expect(
                  [
                    world.callsTo(codex.id),
                    world.list.rowOf(claude.chatId)!.agentKind,
                    world.list.rowOf(claude.chatId)!.nextAgent,
                  ],
                  [contains('terminal.kill'), AgentKind.claude, null],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude in a chat, idle after a turn on session "s650-d", with Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-d', state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'luna', effort: 'low'),
              ),
            );
          });

          group(
            'when Claude is picked again, and your message "Still you." goes,',
            () {
              setUpAll(() async {
                await world.agents.pickAgent(
                  claude.chatId,
                  NextAgent(agentKind: AgentKind.claude),
                );
                await world.agents.sendToChat(claude.chatId, 'Still you.');
                await until(
                  () => world.typedInto(claude.id).contains('Still you.'),
                  what: 'your message typed into Claude',
                );
              });

              test(
                'then no other agent waits, nothing else runs, and Claude is typed your message alone.',
                () {
                  expect(
                    [
                      world.list.rowOf(claude.chatId)!.nextAgent,
                      world.runsOf(claude.chatId).length,
                      world.typedInto(claude.id),
                    ],
                    [
                      null,
                      1,
                      ['Still you.'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude in a chat, idle after a turn on session "s650-d2", with Codex picked to take it over, and hc refusing Codex\'s first typing as still starting,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late List<String> tried;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-d2', state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            tried = [];
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method == 'terminal.send' &&
                  '${params['text']}'.endsWith('Look again.')) {
                tried.add('${params['text']}');
                if (tried.length == 1) {
                  throw FakeHcError('unavailable', 'still starting');
                }
              }
              return answer(method, params);
            };
          });

          group('when your message "Look again." goes,', () {
            setUpAll(() async {
              await world.agents.sendToChat(claude.chatId, 'Look again.');
              await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's650-d2-codex',
                path: await newTranscript('s650-d2-codex'),
              );
              await until(
                () => tried.length == 2,
                what: 'Codex\'s second typing',
              );
            });

            test(
              'then the typing hc takes holds the note of the move ahead of your message, as the one it refused did.',
              () {
                expect(tried, [
                  allOf(
                    startsWith('You take this chat over from Claude'),
                    endsWith('\n\nLook again.'),
                  ),
                  tried.first,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude in a chat, idle after a turn on session "s650-d3", with Codex picked to take it over, hc refusing Codex\'s first typing as still starting, '
        'and Codex asking for a permission as the words of your message come into its box,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(world, session: 's650-d3', state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            var refused = false;
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (!refused &&
                  method == 'terminal.send' &&
                  '${params['text']}'.endsWith('Look again.')) {
                refused = true;
                throw FakeHcError('unavailable', 'still starting');
              }
              return answer(method, params);
            };
            world.terminals.onPaste = (terminal, words) {
              if (words.endsWith('Look again.')) {
                world.terminals.status(
                  terminal,
                  'blocked',
                  kind: 'permission',
                  turn: 5,
                );
              }
            };
          });

          group(
            'when your message "Look again." goes, Codex comes in and then works, its words go into its box, and its permission is then allowed (S661),',
            () {
              late AgentView codex;
              late List<String> asking;

              /// What the server typed into Codex's box, and its Enters, in
              /// order.
              List<String> typedInCodex() => [
                for (final each in world.terminals.typed)
                  if (each.startsWith('${codex.id} ')) each,
              ];

              setUpAll(() async {
                await world.agents.sendToChat(claude.chatId, 'Look again.');
                codex = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's650-d3-codex',
                  path: await newTranscript('s650-d3-codex'),
                );
                world.terminals.status(codex.id, 'working');
                await until(
                  () => typedInCodex().isNotEmpty,
                  what: 'its words in its box',
                );
                asking = typedInCodex();
                world.terminals.status(codex.id, 'working');
                await until(
                  () => typedInCodex().length == 2,
                  what: 'its Enter',
                );
              });

              test(
                'then its words went into its box at work with the note of the move ahead of your message, and no Enter went while it asked.',
                () {
                  expect(asking, [
                    allOf(
                      startsWith(
                        '${codex.id} paste You take this chat over from Claude',
                      ),
                      endsWith('\n\nLook again.'),
                    ),
                  ]);
                },
              );

              test(
                'then its one Enter went once the permission was allowed.',
                () {
                  expect(typedInCodex(), [asking.single, '${codex.id} enter']);
                },
              );
            },
          );
        },
      );
    },
  );
}
