import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/packed.dart';
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Any of the four agents moves a chat to any other (S650; other-agents.md,
/// *A chat moves to another agent*): the next agent runs as any launch of
/// its kind, its program, and its first message names the agent it takes
/// the chat over from and that agent's own transcript, with your message
/// at its end.
void main() {
  withServerpod(
    'Each agent takes a chat over from each other',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A new world with [kind] in a chat, idle after a turn on
      /// [session], and [next] picked to take it over, its model and
      /// effort left out. Returns the world, the agent, and its
      /// transcript's path.
      Future<(PauseWorld, AgentView, String)> picked(
        AgentKind kind,
        AgentKind next, {
        required String session,
      }) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
        );
        final first = await idleIn(world, kind, session: session);
        final file = transcriptOf(world, first);
        await world.agents.pickAgent(first.chatId, NextAgent(agentKind: next));
        return (world, first, file);
      }

      group(
        'Given Claude in a chat, idle after a turn on session "s650-p1", with Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's650-p1',
            );
          });

          group('when your message "Look again." goes, and Codex comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p1-next',
                path: await newTranscript('s650-p1-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `codex` runs, and Codex is typed the note naming Claude and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('codex'),
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        contains(
                          'Claude\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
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
        'Given Claude in a chat, idle after a turn on session "s650-p2", with Grok picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.claude,
              AgentKind.grok,
              session: 's650-p2',
            );
          });

          group('when your message "Look again." goes, and Grok comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p2-next',
                path: await newTranscript('s650-p2-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `grok` runs, and Grok is typed the note naming Claude and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('grok'),
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        contains(
                          'Claude\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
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
        'Given Claude in a chat, idle after a turn on session "s650-p3", with Antigravity picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.claude,
              AgentKind.antigravity,
              session: 's650-p3',
            );
          });

          group(
            'when your message "Look again." goes, and Antigravity comes in,',
            () {
              late AgentView next;

              setUpAll(() async {
                await world.agents.sendToChat(first.chatId, 'Look again.');
                next = await movedAgentIn(
                  world,
                  first.chatId,
                  left: first,
                  session: 's650-p3-next',
                  path: await newTranscript('s650-p3-next'),
                );
                await until(
                  () => world.typedInto(next.id).isNotEmpty,
                  what: 'the next agent\'s first message',
                );
              });

              test(
                'then `agy` runs, and Antigravity is typed the note naming Claude and its transcript, with your message at its end.',
                () {
                  expect(
                    [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                    [
                      contains('agy'),
                      [
                        allOf(
                          startsWith('You take this chat over from Claude'),
                          contains(
                            'Claude\'s own transcript, with every command\'s '
                            'output:\n  $file  1 KB\n',
                          ),
                          endsWith('\n\nLook again.'),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Codex in a chat, idle after a turn on session "s650-p4", with Claude picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.codex,
              AgentKind.claude,
              session: 's650-p4',
            );
          });

          group('when your message "Look again." goes, and Claude comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p4-next',
                path: await newTranscript('s650-p4-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `claude` runs, and Claude is typed the note naming Codex and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('claude'),
                    [
                      allOf(
                        startsWith('You take this chat over from Codex'),
                        contains(
                          'Codex\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
                        // Each blank line typed into Claude holds a zero-width space (S369).
                        endsWith('\n\u200b\nLook again.'),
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
        'Given Codex in a chat, idle after a turn on session "s780-packed", which Codex packed away since, with Claude picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUp(() async {
            (world, first, file) = await picked(
              AgentKind.codex,
              AgentKind.claude,
              session: 's780-packed',
            );
            await packsAway(file);
          });

          test(
            'when your message "Look again." goes, and Claude comes in, '
            'then the note it\'s typed names the packed file, the one there to search.',
            () async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              final next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's780-packed-next',
                path: await newTranscript('s780-packed-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );

              expect(
                world.typedInto(next.id).single,
                contains(
                  'Codex\'s own transcript, with every command\'s '
                  'output:\n  $file.zst  1 KB\n',
                ),
              );
            },
          );
        },
      );

      group(
        'Given Codex in a chat, idle after a turn on session "s650-p5", with Grok picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.codex,
              AgentKind.grok,
              session: 's650-p5',
            );
          });

          group('when your message "Look again." goes, and Grok comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p5-next',
                path: await newTranscript('s650-p5-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `grok` runs, and Grok is typed the note naming Codex and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('grok'),
                    [
                      allOf(
                        startsWith('You take this chat over from Codex'),
                        contains(
                          'Codex\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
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
        'Given Codex in a chat, idle after a turn on session "s650-p6", with Antigravity picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.codex,
              AgentKind.antigravity,
              session: 's650-p6',
            );
          });

          group(
            'when your message "Look again." goes, and Antigravity comes in,',
            () {
              late AgentView next;

              setUpAll(() async {
                await world.agents.sendToChat(first.chatId, 'Look again.');
                next = await movedAgentIn(
                  world,
                  first.chatId,
                  left: first,
                  session: 's650-p6-next',
                  path: await newTranscript('s650-p6-next'),
                );
                await until(
                  () => world.typedInto(next.id).isNotEmpty,
                  what: 'the next agent\'s first message',
                );
              });

              test(
                'then `agy` runs, and Antigravity is typed the note naming Codex and its transcript, with your message at its end.',
                () {
                  expect(
                    [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                    [
                      contains('agy'),
                      [
                        allOf(
                          startsWith('You take this chat over from Codex'),
                          contains(
                            'Codex\'s own transcript, with every command\'s '
                            'output:\n  $file  1 KB\n',
                          ),
                          endsWith('\n\nLook again.'),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Grok in a chat, idle after a turn on session "s650-p7", with Claude picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.grok,
              AgentKind.claude,
              session: 's650-p7',
            );
          });

          group('when your message "Look again." goes, and Claude comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p7-next',
                path: await newTranscript('s650-p7-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `claude` runs, and Claude is typed the note naming Grok and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('claude'),
                    [
                      allOf(
                        startsWith('You take this chat over from Grok'),
                        contains(
                          'Grok\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
                        // Each blank line typed into Claude holds a zero-width space (S369).
                        endsWith('\n\u200b\nLook again.'),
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
        'Given Grok in a chat, idle after a turn on session "s650-p8", with Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.grok,
              AgentKind.codex,
              session: 's650-p8',
            );
          });

          group('when your message "Look again." goes, and Codex comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p8-next',
                path: await newTranscript('s650-p8-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `codex` runs, and Codex is typed the note naming Grok and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('codex'),
                    [
                      allOf(
                        startsWith('You take this chat over from Grok'),
                        contains(
                          'Grok\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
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
        'Given Grok in a chat, idle after a turn on session "s650-p9", with Antigravity picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.grok,
              AgentKind.antigravity,
              session: 's650-p9',
            );
          });

          group(
            'when your message "Look again." goes, and Antigravity comes in,',
            () {
              late AgentView next;

              setUpAll(() async {
                await world.agents.sendToChat(first.chatId, 'Look again.');
                next = await movedAgentIn(
                  world,
                  first.chatId,
                  left: first,
                  session: 's650-p9-next',
                  path: await newTranscript('s650-p9-next'),
                );
                await until(
                  () => world.typedInto(next.id).isNotEmpty,
                  what: 'the next agent\'s first message',
                );
              });

              test(
                'then `agy` runs, and Antigravity is typed the note naming Grok and its transcript, with your message at its end.',
                () {
                  expect(
                    [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                    [
                      contains('agy'),
                      [
                        allOf(
                          startsWith('You take this chat over from Grok'),
                          contains(
                            'Grok\'s own transcript, with every command\'s '
                            'output:\n  $file  1 KB\n',
                          ),
                          endsWith('\n\nLook again.'),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Antigravity in a chat, idle after a turn on session "s650-p10", with Claude picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.antigravity,
              AgentKind.claude,
              session: 's650-p10',
            );
          });

          group('when your message "Look again." goes, and Claude comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p10-next',
                path: await newTranscript('s650-p10-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `claude` runs, and Claude is typed the note naming Antigravity and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('claude'),
                    [
                      allOf(
                        startsWith('You take this chat over from Antigravity'),
                        contains(
                          'Antigravity\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
                        // Each blank line typed into Claude holds a zero-width space (S369).
                        endsWith('\n\u200b\nLook again.'),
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
        'Given Antigravity in a chat, idle after a turn on session "s650-p11", with Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.antigravity,
              AgentKind.codex,
              session: 's650-p11',
            );
          });

          group('when your message "Look again." goes, and Codex comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p11-next',
                path: await newTranscript('s650-p11-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `codex` runs, and Codex is typed the note naming Antigravity and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('codex'),
                    [
                      allOf(
                        startsWith('You take this chat over from Antigravity'),
                        contains(
                          'Antigravity\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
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
        'Given Antigravity in a chat, idle after a turn on session "s650-p12", with Grok picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String file;

          setUpAll(() async {
            (world, first, file) = await picked(
              AgentKind.antigravity,
              AgentKind.grok,
              session: 's650-p12',
            );
          });

          group('when your message "Look again." goes, and Grok comes in,', () {
            late AgentView next;

            setUpAll(() async {
              await world.agents.sendToChat(first.chatId, 'Look again.');
              next = await movedAgentIn(
                world,
                first.chatId,
                left: first,
                session: 's650-p12-next',
                path: await newTranscript('s650-p12-next'),
              );
              await until(
                () => world.typedInto(next.id).isNotEmpty,
                what: 'the next agent\'s first message',
              );
            });

            test(
              'then `grok` runs, and Grok is typed the note naming Antigravity and its transcript, with your message at its end.',
              () {
                expect(
                  [world.runsOf(first.chatId).last, world.typedInto(next.id)],
                  [
                    contains('grok'),
                    [
                      allOf(
                        startsWith('You take this chat over from Antigravity'),
                        contains(
                          'Antigravity\'s own transcript, with every command\'s '
                          'output:\n  $file  1 KB\n',
                        ),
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
    },
  );
}
