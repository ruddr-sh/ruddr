import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// What moves a chat to the agent picked for it (S650; other-agents.md, *A
/// chat moves to another agent*): the next message, yours, another
/// agent's mail, or your note or answer; an agent at work ends its turn
/// first, typed nothing more meanwhile, as Start fresh waits for it
/// (L445).
void main() {
  withServerpod(
    'What moves a chat to another agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A new world with Claude in a chat on session [session], hc saying
      /// [state], and Codex picked to take it over on terra · high.
      Future<(PauseWorld, AgentView)> claudeWithCodexPicked(
        String session, {
        required String state,
        bool decisions = false,
      }) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
          decisions: decisions,
        );
        final claude = await claudeIn(world, session: session, state: state);
        await world.agents.pickAgent(
          claude.chatId,
          NextAgent(
            agentKind: AgentKind.codex,
            runsOn: RunsOn(model: 'terra', effort: 'high'),
          ),
        );
        return (world, claude);
      }

      /// The id of [question], "A. Left" or "B. Right", that [claude]'s
      /// agent asks you on its topic, waiting on your answer.
      Future<int> asked(
        PauseWorld world,
        AgentView claude,
        String question,
      ) async {
        await world.decisions!.open(
          tokenOf(world.core, claude.chatId),
          topic: 'way',
          kind: DecisionKind.one,
          waits: true,
          markdown: '$question\n## A. Left {rec}\n## B. Right',
        );
        final rows = await Decision.db.find(
          builder.build(),
          where: (t) => t.chatId.equals(claude.chatId),
        );
        return rows.single.id!;
      }

      group(
        'Given Claude at work on a turn on session "s650-e1", with Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-e1',
              state: 'working',
            );
          });

          group('when your message "After this." goes,', () {
            setUpAll(() async {
              await world.agents.sendToChat(claude.chatId, 'After this.');
              await until(
                () => world.agents.heldOf(claude.chatId).isNotEmpty,
                what: 'your message held',
              );
            });

            test(
              'then Claude is neither stopped nor typed it while its turn runs, and nothing else runs.',
              () {
                expect(
                  [
                    world.callsTo(claude.id),
                    world.typedInto(claude.id),
                    world.runsOf(claude.chatId).length,
                  ],
                  [isNot(contains('terminal.kill')), isEmpty, 1],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude at work on a turn on session "s650-e2", with Codex picked to take it over, and your message "After this." held while it works,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String claudeFile;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-e2',
              state: 'working',
            );
            claudeFile = transcriptOf(world, claude);
            await world.agents.sendToChat(claude.chatId, 'After this.');
            await until(
              () => world.agents.heldOf(claude.chatId).isNotEmpty,
              what: 'your message held',
            );
          });

          group('when its turn ends,', () {
            late AgentView codex;

            setUpAll(() async {
              await appendLines(claudeFile, [
                claudeTurnEnd('end-s650-e2-2', DateTime.now().toUtc()),
              ]);
              await world.status(claude.id, 'idle');
              codex = await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's650-e2-codex',
                path: await newTranscript('s650-e2-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );
            });

            test(
              'then Claude is stopped, typed nothing of it, and Codex is typed it at the end of the note of the move.',
              () {
                expect(
                  [
                    world.callsTo(claude.id),
                    world.typedInto(claude.id),
                    world.typedInto(codex.id),
                  ],
                  [
                    contains('terminal.kill'),
                    isEmpty,
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        endsWith('\n\nAfter this.'),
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
        'Given Claude idle after a turn on session "s650-f", with Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-f',
              state: 'idle',
            );
          });

          group(
            'when another agent\'s mail "The release is cut." comes for it,',
            () {
              late AgentView codex;
              late AgentView other;

              setUpAll(() async {
                other = await world.launch();
                await world.agents.sendToChat(
                  claude.chatId,
                  'The release is cut.',
                  caller: other.id,
                );
                codex = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's650-f-codex',
                  path: await newTranscript('s650-f-codex'),
                );
                await until(
                  () => world.typedInto(codex.id).isNotEmpty,
                  what: 'Codex\'s first message',
                );
              });

              test(
                'then Claude is stopped, typed nothing of it, and Codex is typed it, from that agent, at the end of the note of the move.',
                () {
                  final sent = [
                    for (final (method, params) in world.core.calls)
                      if (method == 'terminal.send' &&
                          params['terminal'] == codex.id)
                        params,
                  ];
                  expect(
                    [
                      world.callsTo(claude.id),
                      world.typedInto(claude.id),
                      [for (final each in sent) each['text']],
                      [for (final each in sent) each['caller']],
                    ],
                    [
                      contains('terminal.kill'),
                      isEmpty,
                      [
                        allOf(
                          startsWith('You take this chat over from Claude'),
                          endsWith('\n\nThe release is cut.'),
                        ),
                      ],
                      [other.id],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude idle after a turn on session "s650-g1", its question "Which way?" open, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-g1',
              state: 'idle',
              decisions: true,
            );
            question = await asked(world, claude, '# Which way?');
          });

          group('when you answer it A, "Go left.",', () {
            late AgentView codex;

            setUpAll(() async {
              await world.decisions!.answer(
                question,
                version: 1,
                options: ['A'],
                note: 'Go left.',
              );
              codex = await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's650-g1-codex',
                path: await newTranscript('s650-g1-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first typing',
              );
            });

            test(
              'then Claude is stopped, typed nothing of it, and Codex is typed your answer at the end of the note of the move.',
              () {
                expect(
                  [
                    world.callsTo(claude.id),
                    world.typedInto(claude.id),
                    world.typedInto(codex.id),
                  ],
                  [
                    contains('terminal.kill'),
                    isEmpty,
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        endsWith(
                          '\n\n<ruddr-watch>\n'
                          'way/p1 answer n1: A · “Go left.” · '
                          'ruddr decision settle way/p1 A\n'
                          '</ruddr-watch>',
                        ),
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
        'Given Claude idle after a turn on session "s650-g3", its question "Which way?" open, and Codex picked to take it over, but not installed here,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-g3',
              state: 'idle',
              decisions: true,
            );
            world.agents.installedVersion = (kind) =>
                kind == AgentKind.codex ? null : '2.1.330';
            question = await asked(world, claude, '# Which way?');
          });

          group('when you answer it A, "Go left.",', () {
            setUpAll(() async {
              await world.decisions!.answer(
                question,
                version: 1,
                options: ['A'],
                note: 'Go left.',
              );
              await until(
                () => world.typedInto(claude.id).isNotEmpty,
                what: 'Claude\'s typing',
              );
            });

            test(
              'then Claude, the first agent, is typed your answer and never stopped, as the move fails (other-agents.md, A move that fails).',
              () {
                expect(
                  [world.callsTo(claude.id), world.typedInto(claude.id)],
                  [
                    isNot(contains('terminal.kill')),
                    [
                      '<ruddr-watch>\n'
                          'way/p1 answer n1: A · “Go left.” · '
                          'ruddr decision settle way/p1 A\n'
                          '</ruddr-watch>',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude paused after a turn on session "s650-g4", its question "Which way?" open, and Codex picked to take it over, but not installed here,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-g4',
              state: 'idle',
              decisions: true,
            );
            question = await asked(world, claude, '# Which way?');
            await world.pauses.pause(claude.chatId);
            world.agents.installedVersion = (kind) =>
                kind == AgentKind.codex ? null : '2.1.330';
          });

          group('when you answer it A, "Go left.",', () {
            late AgentView back;

            setUpAll(() async {
              await world.decisions!.answer(
                question,
                version: 1,
                options: ['A'],
                note: 'Go left.',
              );
              back = await world.readyResumed(claude);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'Claude\'s typing once it\'s back',
              );
            });

            test(
              'then Claude, the first agent, resumes its session "s650-g4" for it and is typed your answer, Codex never launched, as the move fails (other-agents.md, A move that fails).',
              () {
                expect(
                  [
                    world.runsOf(claude.chatId).last,
                    world
                        .runsOf(claude.chatId)
                        .any(
                          (argv) => argv.contains('codex'),
                        ),
                    world.typedInto(back.id),
                  ],
                  [
                    allOf(contains('claude'), contains('s650-g4')),
                    false,
                    [
                      '<ruddr-watch>\n'
                          'way/p1 answer n1: A · “Go left.” · '
                          'ruddr decision settle way/p1 A\n'
                          '</ruddr-watch>',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude at work on a turn on session "s650-g2", its question "Which way?" open, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-g2',
              state: 'working',
              decisions: true,
            );
            question = await asked(world, claude, '# Which way?');
          });

          group('when you answer it A, "Go left.", and its turn ends,', () {
            late AgentView codex;

            setUpAll(() async {
              await world.decisions!.answer(
                question,
                version: 1,
                options: ['A'],
                note: 'Go left.',
              );
              await until(
                () => world.agents.recordOf(claude.chatId)?.handsOver ?? false,
                what: 'the move your answer asks',
              );
              await appendLines(transcriptOf(world, claude), [
                claudeTurnEnd('end-s650-g2', DateTime.now().toUtc()),
              ]);
              await world.status(claude.id, 'idle');
              codex = await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's650-g2-codex',
                path: await newTranscript('s650-g2-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first typing',
              );
            });

            test(
              'then Claude is stopped, typed nothing of it during its turn or after, and Codex is typed your answer at the end of the note of the move.',
              () {
                expect(
                  [
                    world.callsTo(claude.id),
                    world.typedInto(claude.id),
                    world.typedInto(codex.id),
                  ],
                  [
                    contains('terminal.kill'),
                    isEmpty,
                    [
                      allOf(
                        startsWith('You take this chat over from Claude'),
                        endsWith(
                          '\n\n<ruddr-watch>\n'
                          'way/p1 answer n1: A · “Go left.” · '
                          'ruddr decision settle way/p1 A\n'
                          '</ruddr-watch>',
                        ),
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
        'Given Claude at work on a turn on session "s650-e3", with Codex picked to take it over, and your message "After this." held while it works,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (world, claude) = await claudeWithCodexPicked(
              's650-e3',
              state: 'working',
            );
            await world.agents.sendToChat(claude.chatId, 'After this.');
            await until(
              () => world.agents.heldOf(claude.chatId).isNotEmpty,
              what: 'your message held',
            );
          });

          group('when you cancel it, and its turn ends,', () {
            setUpAll(() async {
              await world.agents.cancelHeld(
                claude.chatId,
                world.agents.heldOf(claude.chatId).single.id,
              );
              await appendLines(transcriptOf(world, claude), [
                claudeTurnEnd('end-s650-e3', DateTime.now().toUtc()),
              ]);
              await world.status(claude.id, 'idle');
              // At rest with its work read, as a move waits for it (L445).
              await until(() {
                final record = world.agents.recordOf(claude.chatId);
                final live = record?.liveTerminal;
                return record != null &&
                    (record.openMove != null ||
                        (record.settledWith(held: 0) &&
                            live != null &&
                            live.tasksRead &&
                            !live.holdsLaunch));
              }, what: 'its rest taken, its work read');
            });

            test(
              'then no move opens to stop Claude, nothing else runs, and Codex still waits to take it over.',
              () {
                expect(
                  [
                    world.agents.recordOf(claude.chatId)?.openMove?.kind,
                    world.runsOf(claude.chatId).length,
                    world.list.rowOf(claude.chatId)!.nextAgent?.agentKind,
                  ],
                  [null, 1, AgentKind.codex],
                );
              },
            );
          });
        },
      );
    },
  );
}
