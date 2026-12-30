import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexTurnAborted;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// A lost connection or capacity is one line in its chat (S244; agents.md,
/// Auto resume, In the chat, once): Ruddr's, where the turn stopped,
/// counting its tries, with the agent's last words, in place of what each
/// try drew, the agent's error, its stop and Ruddr's "Continue where you
/// stopped."; once a try gets through, it closes, and the turn goes on
/// under it. A coordinator hears of a member's only at the give-up.
void main() {
  withServerpod('A lost connection\'s line', (builder, _) {
    /// Each of [agent]'s next tries goes in at its time and fails there, in
    /// the words of [words], one each, as Claude writes it: its note's
    /// line, then its API error line of [error] and [apiError].
    Future<void> triesFail(
      ResumeWorld world,
      _Agent agent,
      List<String> words, {
      required String error,
      String? apiError,
    }) async {
      for (final (index, said) in words.indexed) {
        final attempt = index + 1;
        final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
        world.clock.moveTo(next);
        await until(
          () =>
              world
                  .typedInto(agent.agentId)
                  .where((text) => text == resumeNote)
                  .length ==
              attempt,
        );
        await until(
          () => world.interruptionOf(agent.chatId)?.attempt == attempt,
        );
        await world.writes(agent.path, [
          claudePrompt('n$attempt', resumeNote, next),
          claudeApiError(
            'e$attempt',
            said,
            next,
            error: error,
            apiError: apiError,
          ),
        ]);
        await until(() => world.interruptionOf(agent.chatId)?.lastAt == next);
      }
    }

    /// [agent]'s turn, begun with [prompt] at 17:00, ends then on its API
    /// error line in [words], of [error] and [apiError], hc's error on it
    /// told first, as Claude's StopFailure comes before its line: then the
    /// agent's [saying] in that turn, read before its error line is
    /// written, so the server reads hc's error with the turn still open.
    Future<void> stopsAt1700(
      ResumeWorld world,
      _Agent agent, {
      required String prompt,
      required String saying,
      required String words,
      required String error,
      String? apiError,
    }) async {
      await world.writes(agent.path, [
        claudePrompt('p1', prompt, DateTime.utc(2026, 11, 20, 17)),
      ]);
      await until(
        () =>
            world.chats.agents.recordOf(agent.chatId)?.liveTerminal?.begunAt ==
            DateTime.utc(2026, 11, 20, 17),
      );
      await world.status(agent.agentId, 'error');
      await world.writes(agent.path, [
        claudeReply(
          'w0',
          saying,
          DateTime.utc(2026, 11, 20, 17),
          tokens: 2000,
        ),
      ]);
      await until(
        () => world.chats.list.rowOf(agent.chatId)?.latestMessage == saying,
      );
      await world.writes(agent.path, [
        claudeApiError(
          'e0',
          words,
          DateTime.utc(2026, 11, 20, 17),
          error: error,
          apiError: apiError,
        ),
      ]);
      await until(() => world.interruptionOf(agent.chatId) != null);
    }

    /// The lost connection lines in [items].
    List<LostConnectionLine?> linesIn(List<ChatItem> items) => [
      for (final item in items)
        if (item.kind == ChatItemKind.lostConnection) item.lostConnection,
    ];

    /// [agent]'s first try goes in at 17:01, and its transcript begins its
    /// turn there, as the agent works on it.
    Future<void> firstTryBegins(ResumeWorld world, _Agent agent) async {
      world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
      await until(() => world.typedInto(agent.agentId).contains(resumeNote));
      await world.status(agent.agentId, 'working');
      await world.writes(agent.path, [
        claudePrompt('n1', resumeNote, DateTime.utc(2026, 11, 20, 17, 1)),
      ]);
      await until(
        () =>
            world.chats.agents.recordOf(agent.chatId)?.liveTerminal?.begunAt ==
            DateTime.utc(2026, 11, 20, 17, 1),
      );
    }

    /// [agent], Codex's, loses its connection at 17:00, as Codex ends a
    /// turn that failed on it; then its first try goes in at 17:01, and its
    /// transcript begins its turn there, as the agent works on it.
    Future<void> codexFirstTryBegins(ResumeWorld world, _Agent agent) async {
      await world.writes(agent.path, [
        codexFailedEnd(
          DateTime.utc(2026, 11, 20, 17),
          'response_stream_disconnected',
          message: 'stream disconnected before completion',
        ),
      ]);
      await until(() => world.interruptionOf(agent.chatId) != null);
      world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
      await until(() => world.typedInto(agent.agentId).contains(resumeNote));
      await world.status(agent.agentId, 'working');
      await world.writes(agent.path, [
        codexPrompt('n1', resumeNote, DateTime.utc(2026, 11, 20, 17, 1)),
      ]);
      await until(
        () =>
            world.chats.agents.recordOf(agent.chatId)?.liveTerminal?.begunAt ==
            DateTime.utc(2026, 11, 20, 17, 1),
      );
    }

    /// You send [text] to [agent] while it works: typed into its queue.
    Future<void> queues(ResumeWorld world, _Agent agent, String text) async {
      await world.chats.agents.sendToChat(agent.chatId, text);
      await until(() => world.typedInto(agent.agentId).contains(text));
    }

    /// What each try draws among [items]: the agent's API errors, and
    /// Ruddr's resumes.
    List<String?> triesIn(List<ChatItem> items) => [
      for (final item in items)
        if ((item.text?.startsWith('API Error') ?? false) ||
            item.ruddrResume == true)
          item.text,
    ];

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, hc saying error while its turn goes on in its transcript,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        final stops = <AgentStop?>[];
        final live = <ChatItem>[];

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-line');
          final rows = world.chats.list.changes.listen((event) {
            if (event.row case final row? when row.chatId == agent.chatId) {
              stops.add(row.stopped);
            }
          });
          addTearDown(rows.cancel);
          var opened = false;
          final watching = world.chats.streams.watch(agent.chatId).listen((
            event,
          ) {
            opened = true;
            live.addAll(event.items ?? const []);
          });
          addTearDown(watching.cancel);
          await until(() => opened);
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words:
                'API Error: Can\'t reach the API server — check your internet '
                'or DNS (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
        });

        group(
          'when its three tries fail, at 17:01, 17:03 and 17:08, the last saying "API Error: Connection refused (ECONNREFUSED)",',
          () {
            late List<ChatItem> page;
            late List<ChatItem> told;
            late List<AgentStop?> stopped;

            setUpAll(() async {
              await triesFail(
                world,
                agent,
                [
                  'API Error: Can\'t reach the API server (EAI_AGAIN)',
                  'API Error: Can\'t reach the API server (EAI_AGAIN)',
                  'API Error: Connection refused (ECONNREFUSED)',
                ],
                error: 'server_error',
                apiError: 'connection_failed',
              );
              await until(
                () =>
                    world.chats.agents
                        .lostConnectionOf(agent.chatId)
                        ?.wordsAt ==
                    DateTime.utc(2026, 11, 20, 17, 8),
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
              told = List.of(live);
              stopped = List.of(stops);
            });

            test(
              'then its page holds one lost connection line, since 17:00, of 3 tries, in the last words, told at 17:08, still trying.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.cause,
                        line?.since,
                        line?.tries,
                        line?.words,
                        line?.wordsAt,
                        line?.endedAt,
                      ),
                  ],
                  [
                    (
                      InterruptionCause.connection,
                      DateTime.utc(2026, 11, 20, 17),
                      3,
                      'API Error: Connection refused (ECONNREFUSED)',
                      DateTime.utc(2026, 11, 20, 17, 8),
                      null,
                    ),
                  ],
                );
              },
            );

            test(
              'then its page holds its prompt and its words, then the line, and none of the agent\'s errors or Ruddr\'s resumes.',
              () {
                expect(
                  [for (final item in page) (item.kind, item.text)],
                  [
                    (ChatItemKind.userText, 'Run the server\'s suite.'),
                    (ChatItemKind.assistantText, 'Running the suite.'),
                    (ChatItemKind.lostConnection, null),
                  ],
                );
              },
            );

            test(
              'then its live items hold none of the agent\'s errors or Ruddr\'s resumes.',
              () {
                expect(triesIn(told), isEmpty);
              },
            );

            test(
              'then its live items tell the line as its page holds it.',
              () {
                expect(
                  linesIn(told).last?.toJson(),
                  linesIn(page).single?.toJson(),
                );
              },
            );

            test('then its row never says its agent stopped.', () {
              expect(stopped.nonNulls, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, and whose three tries failed, at 17:01, 17:03 and 17:08,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-back');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await triesFail(
            world,
            agent,
            [
              'API Error: Can\'t reach the API server (EAI_AGAIN)',
              'API Error: Can\'t reach the API server (EAI_AGAIN)',
              'API Error: Can\'t reach the API server (EAI_AGAIN)',
            ],
            error: 'server_error',
            apiError: 'connection_failed',
          );
        });

        group(
          'when its fourth try, at 17:18, gets through, replying "The suite passes." and ending its turn at 17:19,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
              world.clock.moveTo(next);
              await until(
                () => world.interruptionOf(agent.chatId)?.attempt == 4,
              );
              await world.status(agent.agentId, 'working');
              await world.writes(agent.path, [
                claudePrompt('n4', resumeNote, next),
                claudeReply(
                  'r4',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 18, 30),
                  tokens: 2000,
                ),
              ]);
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 19));
              await world.writes(agent.path, [
                claudeTurnEnd('end', DateTime.utc(2026, 11, 20, 17, 19)),
              ]);
              await world.status(agent.agentId, 'idle');
              await until(
                () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line says the connection was lost from 17:00 to 17:19, back at 17:18 on the 4th try.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.since,
                        line?.endedAt,
                        line?.endedFor,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17),
                      DateTime.utc(2026, 11, 20, 17, 19),
                      LostConnectionEnd.back,
                      DateTime.utc(2026, 11, 20, 17, 18),
                      4,
                    ),
                  ],
                );
              },
            );

            test(
              'then the turn\'s reply follows the line on its page, none of its tries drawn.',
              () {
                expect(
                  [for (final item in page) (item.kind, item.text)],
                  [
                    (ChatItemKind.userText, 'Run the server\'s suite.'),
                    (ChatItemKind.assistantText, 'Running the suite.'),
                    (ChatItemKind.lostConnection, null),
                    (ChatItemKind.assistantText, 'The suite passes.'),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn capacity stopped at 17:00, as its API error line of a server error tells it,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('capacity-line');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: 529 Overloaded',
            error: 'server_error',
          );
        });

        group(
          'when its one try fails at 17:01, saying "API Error: 500 Internal server error",',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              await triesFail(world, agent, [
                'API Error: 500 Internal server error',
              ], error: 'server_error');
              await until(
                () =>
                    world.chats.agents.lostConnectionOf(agent.chatId)?.tries ==
                    1,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page holds one line of capacity, since 17:00, of 1 try, in those words.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (line?.cause, line?.since, line?.tries, line?.words),
                  ],
                  [
                    (
                      InterruptionCause.capacity,
                      DateTime.utc(2026, 11, 20, 17),
                      1,
                      'API Error: 500 Internal server error',
                    ),
                  ],
                );
              },
            );

            test(
              'then its page holds none of the agent\'s errors or Ruddr\'s resumes.',
              () {
                expect(triesIn(page), isEmpty);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex agent whose turn ended on a lost connection at 17:00, in Codex\'s words "stream disconnected before completion",',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent(
            'codex-lost-line',
            kind: AgentKind.codex,
          );
          await world.writes(agent.path, [
            codexFailedEnd(
              DateTime.utc(2026, 11, 20, 17),
              'response_stream_disconnected',
              message: 'stream disconnected before completion',
            ),
          ]);
          await until(() => world.interruptionOf(agent.chatId) != null);
        });

        test(
          'when its chat\'s page is read, '
          'then it holds one lost connection line, since 17:00, of no try yet, in Codex\'s words.',
          () async {
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) != null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.cause, line?.since, line?.tries, line?.words),
              ],
              [
                (
                  InterruptionCause.connection,
                  DateTime.utc(2026, 11, 20, 17),
                  0,
                  'stream disconnected before completion',
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, and whose one try failed at 17:01,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-one-try');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await triesFail(
            world,
            agent,
            [
              'API Error: Can\'t reach the API server (EAI_AGAIN)',
            ],
            error: 'server_error',
            apiError: 'connection_failed',
          );
        });

        test(
          'when you archive its chat at 17:02, '
          'then its page\'s line ends at 17:02, archived, of 1 try, back on none.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
            await world.chats.agents.ask(agent.chatId, const m.Archive());
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries, line?.backOn),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 2),
                  LostConnectionEnd.archived,
                  1,
                  null,
                ),
              ],
            );
          },
        );

        test(
          'when you press stop at 17:02, between its tries, '
          'then its page\'s line goes on, of 1 try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
            await world.chats.agents.interrupt(agent.agentId);
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [(null, null, 1)],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator and its member "implementer", whose turn a lost connection stopped at 17:00, hc saying error while its turn goes on in its transcript, Ruddr giving up after 10 minutes,',
      () {
        late ResumeWorld world;
        late Teammate coordinator;
        late _Agent member;
        final stops = <AgentStop?>[];

        /// What its coordinator was typed of its member's stops.
        List<String> stopsTyped() => [
          for (final text in world.typedInto(coordinator.agent.id))
            if (text.contains('implementer stopped')) text,
        ];

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
            calls: true,
            roles: await teamRoles(),
            giveUpAfter: const Duration(minutes: 10),
          );
          coordinator = await coordinatorIn(world.chats);
          final started = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
          final path = await world.chats.recordFor(
            started.agent,
            const [],
            session: 'member-lost',
          );
          await readyIn(world.chats, started);
          final task = sends(
            world.chats.core,
          ).firstWhere((send) => send.$1 == started.agent.id);
          member = (
            agentId: started.agent.id,
            chatId: started.chatId,
            path: path,
          );
          final rows = world.chats.list.changes.listen((event) {
            if (event.row case final row? when row.chatId == member.chatId) {
              stops.add(row.stopped);
            }
          });
          addTearDown(rows.cancel);
          await stopsAt1700(
            world,
            member,
            // Its task, as Claude records what hc typed.
            prompt: switch (task) {
              (_, final String text, final String caller) =>
                '<hc from="$caller">$text</hc>',
              (_, final text, _) => '$text',
            },
            saying: 'Looking at the parser.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
        });

        group('when its three tries fail, at 17:01, 17:03 and 17:08,', () {
          late List<String> told;
          late List<AgentStop?> stopped;

          setUpAll(() async {
            await triesFail(
              world,
              member,
              [
                'API Error: Can\'t reach the API server (EAI_AGAIN)',
                'API Error: Can\'t reach the API server (EAI_AGAIN)',
                'API Error: Can\'t reach the API server (EAI_AGAIN)',
              ],
              error: 'server_error',
              apiError: 'connection_failed',
            );
            await world.calls!.settled;
            told = [
              ...stopsTyped(),
              for (final owed in world.chats.asks.owedTo(coordinator.chatId))
                owed.line,
            ];
            stopped = List.of(stops);
          });

          test('then its row never says its agent stopped.', () {
            expect(stopped.nonNulls, isEmpty);
          });

          test(
            'then its coordinator is given no line of a stop, and owed none.',
            () {
              expect(told, isEmpty);
            },
          );

          group('and Ruddr gives up at 17:10,', () {
            late String watched;
            late String stop;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 10));
              watched = await world.decisionWorld!.nextWatch(coordinator);
              final row = await MemberAsk.db.findFirstRow(
                builder.build(),
                where: (t) =>
                    t.chatId.equals(member.chatId) &
                    t.type.equals(CallType.stopped) &
                    t.item.equals(
                      '${member.chatId}:interrupted:'
                      '${DateTime.utc(2026, 11, 20, 17).millisecondsSinceEpoch}',
                    ),
              );
              stop = 's${row?.id}';
            });

            test(
              'then its coordinator is typed one line, of its give-up, saying why it stopped (S834).',
              () {
                expect(
                  watched,
                  'implementer stopped: Lost connection for 1 hour (stop $stop) · '
                  'ruddr agent forward implementer $stop',
                );
              },
            );
          });
        });
      },
    );

    group(
      'Given a Claude agent whose usage limit stopped its turn at 17:00, resetting at 02:00,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('limit-then-lost');
          await world.writes(agent.path, [
            claudeApiError(
              'limit',
              'You\'ve hit your limit · resets 2am',
              DateTime.utc(2026, 11, 20, 17),
              error: 'rate_limit',
              apiError: 'usage_limit_reached',
              resetsAt: DateTime.utc(2026, 11, 21, 2),
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(
            () =>
                world.interruptionOf(agent.chatId)?.cause ==
                InterruptionCause.usageLimit,
          );
        });

        group(
          'when its try after the reset loses the connection at 02:01, and its next try goes in at 02:02,',
          () {
            late Interruption? told;
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 21, 2, 1));
              await until(
                () => world.typedInto(agent.agentId).contains(resumeNote),
              );
              await world.writes(agent.path, [
                claudePrompt(
                  'limit-resume',
                  resumeNote,
                  DateTime.utc(2026, 11, 21, 2, 1),
                ),
                claudeApiError(
                  'lost',
                  'API Error: Connection refused',
                  DateTime.utc(2026, 11, 21, 2, 1),
                  error: 'server_error',
                  apiError: 'connection_failed',
                ),
              ]);
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.cause ==
                    InterruptionCause.connection,
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 21, 2, 2));
              await until(
                () =>
                    world
                            .typedInto(agent.agentId)
                            .where((text) => text == resumeNote)
                            .length ==
                        2 ||
                    world.interruptionOf(agent.chatId)?.waitsForYouSince !=
                        null,
              );
              await until(
                () =>
                    world.chats.agents.lostConnectionOf(agent.chatId)?.tries ==
                        1 ||
                    world.interruptionOf(agent.chatId)?.waitsForYouSince !=
                        null,
              );
              told = world.interruptionOf(agent.chatId);
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test('then its line starts at 02:01, of 1 try.', () {
              expect(
                [for (final line in linesIn(page)) (line?.since, line?.tries)],
                [(DateTime.utc(2026, 11, 21, 2, 1), 1)],
              );
            });

            test(
              'then its 6 hours count from 02:01, and it doesn\'t wait for you.',
              () {
                expect(
                  (told?.since, told?.waitsForYouSince),
                  (DateTime.utc(2026, 11, 21, 2, 1), null),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-first-try');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
        });

        test(
          'when you press Escape in its terminal at 17:01:15, its transcript telling the interrupt, '
          'then its page\'s line ends at 17:01:15, interrupted, of 1 try, back on none.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
            await world.writes(agent.path, [
              claudeInterrupt('stopped', DateTime.utc(2026, 11, 20, 17, 1, 15)),
            ]);
            await world.status(agent.agentId, 'idle');
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries, line?.backOn),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  LostConnectionEnd.interrupted,
                  1,
                  null,
                ),
              ],
            );
          },
        );

        test(
          'when you pause it at 17:01:15, then press Escape at 17:01:20, its transcript telling the interrupt before its pause takes its interruption, '
          'then its page\'s line ends at 17:01:15, paused, of 1 try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
            await world.chats.agents.ask(agent.chatId, const m.Pause());
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 20));
            await world.writes(agent.path, [
              claudeInterrupt('stopped', DateTime.utc(2026, 11, 20, 17, 1, 20)),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            await until(() => world.interruptionOf(agent.chatId) == null);
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  LostConnectionEnd.paused,
                  1,
                ),
              ],
            );
          },
        );

        test(
          'when you pause it now at 17:01:15, its transcript telling the interrupt once its pause took its interruption, '
          'then its page\'s line ends at 17:01:15, paused, of 1 try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
            await world.chats.agents.ask(
              agent.chatId,
              const m.Pause(now: true),
            );
            await until(() => world.interruptionOf(agent.chatId) == null);
            await world.writes(agent.path, [
              claudeInterrupt('stopped', DateTime.utc(2026, 11, 20, 17, 1, 15)),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  LostConnectionEnd.paused,
                  1,
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-interrupt-send');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
        });

        group(
          'when you interrupt that try and send "Check only the parser." at 17:01:15, and it gets through, its transcript holding the interrupt at 17:01:16, the message, its reply and its turn\'s end, read together,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
              await world.chats.agents.interrupt(agent.agentId);
              await world.chats.agents.sendToChat(
                agent.chatId,
                'Check only the parser.',
              );
              await until(
                () => world
                    .typedInto(agent.agentId)
                    .contains('Check only the parser.'),
              );
              await world.writes(agent.path, [
                claudeInterrupt(
                  'stopped',
                  DateTime.utc(2026, 11, 20, 17, 1, 16),
                ),
                claudePrompt(
                  'sent',
                  'Check only the parser.',
                  DateTime.utc(2026, 11, 20, 17, 1, 16),
                ),
                claudeReply(
                  'parser',
                  'The parser passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  tokens: 2000,
                ),
                claudeTurnEnd(
                  'sent-end',
                  DateTime.utc(2026, 11, 20, 17, 1, 21),
                ),
              ]);
              await world.readThrough(agent.chatId, agent.path);
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:01:15, interrupted, of 1 try, back on none.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 15),
                      LostConnectionEnd.interrupted,
                      1,
                      null,
                    ),
                  ],
                );
              },
            );

            test(
              'then the message and its reply go on under the line on its page.',
              () {
                expect(
                  [
                    for (final item in page.skipWhile(
                      (item) => item.kind != ChatItemKind.lostConnection,
                    ))
                      (item.kind, item.text),
                  ],
                  containsAllInOrder([
                    (ChatItemKind.lostConnection, null),
                    (ChatItemKind.userText, 'Check only the parser.'),
                    (ChatItemKind.assistantText, 'The parser passes.'),
                  ]),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-interrupt-send-lost');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
        });

        group(
          'when you interrupt that try and send "Check only the parser." at 17:01:15, and the message, begun at 17:01:16, loses its connection at 17:01:17, '
          'and its transcript holds the interrupt, the message and its error, read together, hc telling the error,',
          () {
            late List<ChatItem> page;
            late Interruption? interruption;
            final told = <LostConnectionLine?>[];

            setUpAll(() async {
              final watch = world.chats.agents.liveLines
                  .where((live) => live.chatId == agent.chatId)
                  .listen((live) => told.add(live.line.lostConnection));
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
              await world.chats.agents.interrupt(agent.agentId);
              await world.chats.agents.sendToChat(
                agent.chatId,
                'Check only the parser.',
              );
              await until(
                () => world
                    .typedInto(agent.agentId)
                    .contains('Check only the parser.'),
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 17));
              await world.writes(agent.path, [
                claudeInterrupt(
                  'stopped',
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                ),
                claudePrompt(
                  'sent',
                  'Check only the parser.',
                  DateTime.utc(2026, 11, 20, 17, 1, 16),
                ),
                claudeApiError(
                  'e-sent',
                  'API Error: Connection refused',
                  DateTime.utc(2026, 11, 20, 17, 1, 17),
                  error: 'server_error',
                  apiError: 'connection_failed',
                ),
              ]);
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.lastAt ==
                    DateTime.utc(2026, 11, 20, 17, 1, 17),
              );
              await world.status(agent.agentId, 'error');
              await world.readThrough(agent.chatId, agent.path);
              interruption = world.interruptionOf(agent.chatId);
              page = (await world.chats.streams.page(agent.chatId)).items;
              await watch.cancel();
            });

            test(
              'then its page holds two lines: the first ends at 17:01:15, interrupted, of 1 try, and the second, from 17:01:17, goes on, of no try yet.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.since,
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17),
                      DateTime.utc(2026, 11, 20, 17, 1, 15),
                      LostConnectionEnd.interrupted,
                      1,
                    ),
                    (DateTime.utc(2026, 11, 20, 17, 1, 17), null, null, 0),
                  ],
                );
              },
            );

            test(
              'then the second line, as it was told live, never counted a try.',
              () {
                expect(
                  [
                    for (final line in told)
                      if (line?.since == DateTime.utc(2026, 11, 20, 17, 1, 17))
                        line?.tries,
                  ],
                  allOf(isNotEmpty, everyElement(0)),
                );
              },
            );

            test(
              'then its interruption is the message\'s own, from 17:01:17, no try in yet, its first a minute on, at 17:02:17.',
              () {
                expect(
                  (
                    interruption?.since,
                    interruption?.attempt,
                    interruption?.nextTryAt,
                  ),
                  (
                    DateTime.utc(2026, 11, 20, 17, 1, 17),
                    0,
                    DateTime.utc(2026, 11, 20, 17, 2, 17),
                  ),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and "Check only the parser." queued for it,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-back-then-interrupt');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
          await queues(world, agent, 'Check only the parser.');
        });

        group(
          'when its try ends at 17:01:05, the queued message begins, and you press Escape at 17:01:15, its transcript holding all of it, read together,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
              await world.writes(agent.path, [
                claudeReply(
                  'passes',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 5),
                  tokens: 2000,
                ),
                claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 5)),
                claudePrompt(
                  'sent',
                  'Check only the parser.',
                  DateTime.utc(2026, 11, 20, 17, 1, 6),
                ),
                claudeInterrupt(
                  'stopped',
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                ),
              ]);
              await world.readThrough(agent.chatId, agent.path);
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:01:05, back at 17:01 on the 1st try, the later interrupt not its.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 5),
                      LostConnectionEnd.back,
                      DateTime.utc(2026, 11, 20, 17, 1),
                      1,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and "Check only the parser." queued for it,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-back-then-lost');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
          await queues(world, agent, 'Check only the parser.');
        });

        group(
          'when its try ends at 17:01:05, and the queued message begins at 17:01:06 and loses its connection at 17:01:07, its transcript holding all of it, read together,',
          () {
            late List<ChatItem> page;
            final told = <LostConnectionLine?>[];

            setUpAll(() async {
              final watch = world.chats.agents.liveLines
                  .where((live) => live.chatId == agent.chatId)
                  .listen((live) => told.add(live.line.lostConnection));
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 7));
              await world.writes(agent.path, [
                claudeReply(
                  'passes',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 5),
                  tokens: 2000,
                ),
                claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 5)),
                claudePrompt(
                  'sent',
                  'Check only the parser.',
                  DateTime.utc(2026, 11, 20, 17, 1, 6),
                ),
                claudeApiError(
                  'e-sent',
                  'API Error: Connection refused',
                  DateTime.utc(2026, 11, 20, 17, 1, 7),
                  error: 'server_error',
                  apiError: 'connection_failed',
                ),
              ]);
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.lastAt ==
                    DateTime.utc(2026, 11, 20, 17, 1, 7),
              );
              await world.readThrough(agent.chatId, agent.path);
              page = (await world.chats.streams.page(agent.chatId)).items;
              await watch.cancel();
            });

            test(
              'then its page holds two lines: the first ends at 17:01:05, back on the 1st try, and the second, from 17:01:07, goes on, of no try yet.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.since,
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17),
                      DateTime.utc(2026, 11, 20, 17, 1, 5),
                      LostConnectionEnd.back,
                      1,
                      1,
                    ),
                    (DateTime.utc(2026, 11, 20, 17, 1, 7), null, null, 0, null),
                  ],
                );
              },
            );

            test(
              'then the second line, as it was told live, never counted a try.',
              () {
                expect(
                  [
                    for (final line in told)
                      if (line?.since == DateTime.utc(2026, 11, 20, 17, 1, 7))
                        line?.tries,
                  ],
                  allOf(isNotEmpty, everyElement(0)),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and "Check only the parser." and "Run the lint." queued for it,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-limit-then-yours');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
          await queues(world, agent, 'Check only the parser.');
          await queues(world, agent, 'Run the lint.');
        });

        group(
          'when the try stops at 17:01:05 on its usage limit, "Check only the parser." begins at 17:01:06 and gets through at 17:01:10, '
          'and "Run the lint." begins at 17:01:11 and loses its connection at 17:01:12, its transcript holding all of it, read together,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 12));
              await world.writes(agent.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your limit · resets 7:30pm',
                  DateTime.utc(2026, 11, 20, 17, 1, 5),
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
                ),
                claudePrompt(
                  'parser',
                  'Check only the parser.',
                  DateTime.utc(2026, 11, 20, 17, 1, 6),
                ),
                claudeReply(
                  'parser-passes',
                  'The parser passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 10),
                  tokens: 2000,
                ),
                claudeTurnEnd(
                  'parser-end',
                  DateTime.utc(2026, 11, 20, 17, 1, 10),
                ),
                claudePrompt(
                  'lint',
                  'Run the lint.',
                  DateTime.utc(2026, 11, 20, 17, 1, 11),
                ),
                claudeApiError(
                  'e-lint',
                  'API Error: Connection refused',
                  DateTime.utc(2026, 11, 20, 17, 1, 12),
                  error: 'server_error',
                  apiError: 'connection_failed',
                ),
              ]);
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.lastAt ==
                    DateTime.utc(2026, 11, 20, 17, 1, 12),
              );
              await world.readThrough(agent.chatId, agent.path);
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page holds two lines: the first ends at 17:01:10, back on your message, naming no try, '
              'and the second, from 17:01:12, goes on, its limit\'s end never reaching it.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.since,
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17),
                      DateTime.utc(2026, 11, 20, 17, 1, 10),
                      LostConnectionEnd.back,
                      1,
                      null,
                    ),
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 12),
                      null,
                      null,
                      0,
                      null,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and the server restarted at 17:01:10,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          final first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-restart-try');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(first, agent);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
          await first.close();
          world = await ResumeWorld.start(
            builder,
            clock: first.clock,
            core: first.chats.core,
            terminals: first.chats.terminals,
          );
        });

        group(
          'when the try gets through at 17:01:20, its transcript read at 17:01:25,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
              await world.writes(agent.path, [
                claudeReply(
                  'passes',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  tokens: 2000,
                ),
                claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 20)),
              ]);
              await until(
                () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:01:20, back, of 1 try, naming none.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 20),
                      LostConnectionEnd.back,
                      1,
                      null,
                      null,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and the server restarted at 17:01:10, its tail held from opening,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late Completer<void> opens;

        setUpAll(() async {
          opens = Completer<void>();
          final first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-restart-row-first');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(first, agent);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
          await first.close();
          world = await ResumeWorld.start(
            builder,
            clock: first.clock,
            core: first.chats.core,
            terminals: first.chats.terminals,
            tailPace: (_) => opens.future,
          );
        });

        group(
          'when the try gets through at 17:01:20, and its tail opens after it at 17:01:25, its row reading it then,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
              await world.writes(agent.path, [
                claudeReply(
                  'passes',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  tokens: 2000,
                ),
                claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 20)),
              ]);
              opens.complete();
              await until(
                () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:01:20, back, of 1 try, naming none.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 20),
                      LostConnectionEnd.back,
                      1,
                      null,
                      null,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and the server stopped at 17:01:10,',
      () {
        late ResumeWorld first;
        late _Agent agent;

        setUp(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-try-ends-while-down');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(first, agent);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
          await first.close();
        });

        test(
          'when the try gets through at 17:01:20 while the server is down, hc saying its agent rests, and the server starts again at 17:01:25, '
          'then its page\'s line ends at 17:01:20, back, of 1 try, naming none.',
          () async {
            await first.writes(agent.path, [
              claudeReply(
                'passes',
                'The suite passes.',
                DateTime.utc(2026, 11, 20, 17, 1, 15),
                tokens: 2000,
              ),
              claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 20)),
            ]);
            first.chats.terminals.status(agent.agentId, 'idle');
            first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
            final world = await ResumeWorld.start(
              builder,
              clock: first.clock,
              core: first.chats.core,
              terminals: first.chats.terminals,
            );
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (
                    line?.endedAt,
                    line?.endedFor,
                    line?.tries,
                    line?.backAt,
                    line?.backOn,
                  ),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  LostConnectionEnd.back,
                  1,
                  null,
                  null,
                ),
              ],
            );
          },
        );

        test(
          'when you press Escape on the try at 17:01:20 while the server is down, hc saying its agent rests, and the server starts again at 17:01:25, '
          'then its page\'s line ends at 17:01:20, interrupted, of 1 try.',
          () async {
            await first.writes(agent.path, [
              claudeInterrupt('esc', DateTime.utc(2026, 11, 20, 17, 1, 20)),
            ]);
            first.chats.terminals.status(agent.agentId, 'idle');
            first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
            final world = await ResumeWorld.start(
              builder,
              clock: first.clock,
              core: first.chats.core,
              terminals: first.chats.terminals,
            );
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  LostConnectionEnd.interrupted,
                  1,
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Codex agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and the server stopped at 17:01:10,',
      () {
        late ResumeWorld first;
        late _Agent agent;

        setUp(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent(
            'lost-codex-try-ends-while-down',
            kind: AgentKind.codex,
          );
          await codexFirstTryBegins(first, agent);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
          await first.close();
        });

        test(
          'when you press Escape on the try at 17:01:20 while the server is down, hc saying its agent rests, and the server starts again at 17:01:25, '
          'then its page\'s line ends at 17:01:20, interrupted, of 1 try.',
          () async {
            await first.writes(agent.path, [
              codexTurnAborted(DateTime.utc(2026, 11, 20, 17, 1, 20)),
            ]);
            first.chats.terminals.status(agent.agentId, 'idle');
            first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
            final world = await ResumeWorld.start(
              builder,
              clock: first.clock,
              core: first.chats.core,
              terminals: first.chats.terminals,
            );
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  LostConnectionEnd.interrupted,
                  1,
                ),
              ],
            );
          },
        );

        test(
          'when the try loses its connection again at 17:01:20 while the server is down, hc saying its agent rests, and the server starts again at 17:01:25, '
          'then its page\'s line isn\'t closed as getting through.',
          () async {
            await first.writes(agent.path, [
              codexFailedEnd(
                DateTime.utc(2026, 11, 20, 17, 1, 20),
                'response_stream_disconnected',
                message: 'stream disconnected before completion',
              ),
            ]);
            first.chats.terminals.status(agent.agentId, 'idle');
            first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
            final world = await ResumeWorld.start(
              builder,
              clock: first.clock,
              core: first.chats.core,
              terminals: first.chats.terminals,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.tries, line?.endedFor == LostConnectionEnd.back),
              ],
              [(1, false)],
            );
          },
        );
      },
    );

    group(
      'Given a Codex agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, and the server restarted at 17:01:10, its tail held from opening,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late Completer<void> opens;

        setUpAll(() async {
          opens = Completer<void>();
          final first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent(
            'lost-codex-try-fails-before-tail',
            kind: AgentKind.codex,
          );
          await codexFirstTryBegins(first, agent);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
          await first.close();
          world = await ResumeWorld.start(
            builder,
            clock: first.clock,
            core: first.chats.core,
            terminals: first.chats.terminals,
            tailPace: (_) => opens.future,
          );
        });

        group(
          'when the try loses its connection again at 17:01:20, and its tail opens after it at 17:01:25, its row reading it then,',
          () {
            late List<ChatItem> page;
            late Interruption? interruption;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
              await world.writes(agent.path, [
                codexFailedEnd(
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  'response_stream_disconnected',
                  message: 'stream disconnected before completion',
                ),
              ]);
              opens.complete();
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.lastAt ==
                    DateTime.utc(2026, 11, 20, 17, 1, 20),
              );
              interruption = world.interruptionOf(agent.chatId);
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test('then its page\'s line goes on, of 1 try.', () {
              expect(
                [
                  for (final line in linesIn(page))
                    (line?.endedAt, line?.endedFor, line?.tries),
                ],
                [(null, null, 1)],
              );
            });

            test(
              'then its next try is due 2 minutes after that failure, at 17:03:20.',
              () {
                expect(
                  interruption?.nextTryAt,
                  DateTime.utc(2026, 11, 20, 17, 3, 20),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, and its first try begun at 17:01, hc saying it works,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-try-fails-otherwise');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(world, agent);
        });

        test(
          'when the try hits its usage limit at 17:01:20, resetting at 19:30, its line read at 17:01:25, '
          'then its page\'s line ends at 17:01:20, for the usage limit, of 1 try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
            await world.writes(agent.path, [
              claudeApiError(
                'limit',
                'You\'ve hit your limit · resets 7:30pm',
                DateTime.utc(2026, 11, 20, 17, 1, 20),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () =>
                  world.interruptionOf(agent.chatId)?.cause ==
                      InterruptionCause.usageLimit &&
                  world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  LostConnectionEnd.usageLimit,
                  1,
                ),
              ],
            );
          },
        );

        test(
          'when the try fails at 17:01:20 on "Prompt is too long", which Ruddr doesn\'t resume, its line read at 17:01:25, '
          'then its page\'s line ends at 17:01:20, failed, of 1 try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
            await world.writes(agent.path, [
              claudeApiError(
                'too-long',
                'Prompt is too long',
                DateTime.utc(2026, 11, 20, 17, 1, 20),
                error: 'invalid_request',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 20),
                  LostConnectionEnd.failed,
                  1,
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try due at 17:01, your "Check only the parser." begun in it at 17:00:30, and the server restarted at 17:00:35, its tail held from opening,',
      () {
        late ResumeWorld world;
        late _Agent agent;
        late Completer<void> opens;

        setUpAll(() async {
          opens = Completer<void>();
          final first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-restart-yours-closes');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
          await queues(first, agent, 'Check only the parser.');
          await first.status(agent.agentId, 'working');
          await first.writes(agent.path, [
            claudePrompt(
              'sent',
              'Check only the parser.',
              DateTime.utc(2026, 11, 20, 17, 0, 30),
            ),
          ]);
          await until(
            () =>
                first.chats.agents
                    .recordOf(agent.chatId)
                    ?.liveTerminal
                    ?.begunAt ==
                DateTime.utc(2026, 11, 20, 17, 0, 30),
          );
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 35));
          await first.close();
          world = await ResumeWorld.start(
            builder,
            clock: first.clock,
            core: first.chats.core,
            terminals: first.chats.terminals,
            tailPace: (_) => opens.future,
          );
        });

        group(
          'when your turn gets through at 17:00:40, and its tail opens after it at 17:00:45, its row reading it then,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 45));
              await world.writes(agent.path, [
                claudeReply(
                  'parser',
                  'The parser passes.',
                  DateTime.utc(2026, 11, 20, 17, 0, 38),
                  tokens: 2000,
                ),
                claudeTurnEnd(
                  'sent-end',
                  DateTime.utc(2026, 11, 20, 17, 0, 40),
                ),
              ]);
              opens.complete();
              await until(
                () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:00:40, back, of no try, naming none.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 0, 40),
                      LostConnectionEnd.back,
                      0,
                      null,
                      null,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01, the server restarted at 17:01:10, its tail opening only once the restart read its transcript and the agent wrote "Running the tests." at 17:01:12, and its row reading that line as the tail opens,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          final first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-restart-tail-first');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(first, agent);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
          await first.close();
          final opens = Completer<void>();
          world = await ResumeWorld.start(
            builder,
            clock: first.clock,
            core: first.chats.core,
            terminals: first.chats.terminals,
            tailPace: (_) => opens.future,
          );
          await world.chats.list.summarized;
          await world.writes(agent.path, [
            claudeReply(
              'tests',
              'Running the tests.',
              DateTime.utc(2026, 11, 20, 17, 1, 12),
              tokens: 2000,
            ),
          ]);
          opens.complete();
          await until(
            () =>
                world.chats.list.rowOf(agent.chatId)?.latestMessage ==
                'Running the tests.',
          );
        });

        group(
          'when the try gets through at 17:01:20, its transcript read at 17:01:25 by its tail alone,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
              await world.writes(agent.path, [
                claudeReply(
                  'passes',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  tokens: 2000,
                ),
                claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 20)),
              ]);
              await until(
                () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:01:20, back, of 1 try, naming none.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 20),
                      LostConnectionEnd.back,
                      1,
                      null,
                      null,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try typed at 17:01, and the server stopped at 17:01:05, before its transcript began that try,',
      () {
        late ResumeWorld first;
        late _Agent agent;

        setUpAll(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-try-told-at-restart');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
          await until(
            () => first.typedInto(agent.agentId).contains(resumeNote),
          );
          await first.status(agent.agentId, 'working');
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 5));
          await first.close();
        });

        group(
          'when its transcript begins that try at 17:01 while the server is down, the server starts again at 17:01:10, its tail telling that turn as it opens, and the try gets through at 17:01:20, its transcript read at 17:01:25,',
          () {
            late List<ChatItem> page;

            setUpAll(() async {
              await first.writes(agent.path, [
                claudePrompt(
                  'n1',
                  resumeNote,
                  DateTime.utc(2026, 11, 20, 17, 1),
                ),
              ]);
              first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 10));
              final world = await ResumeWorld.start(
                builder,
                clock: first.clock,
                core: first.chats.core,
                terminals: first.chats.terminals,
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 25));
              await world.writes(agent.path, [
                claudeReply(
                  'passes',
                  'The suite passes.',
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  tokens: 2000,
                ),
                claudeTurnEnd('n1-end', DateTime.utc(2026, 11, 20, 17, 1, 20)),
              ]);
              await until(
                () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page\'s line ends at 17:01:20, at that try\'s turn\'s end, back, of 1 try, naming none.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (
                        line?.endedAt,
                        line?.endedFor,
                        line?.tries,
                        line?.backAt,
                        line?.backOn,
                      ),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 20),
                      LostConnectionEnd.back,
                      1,
                      null,
                      null,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try begun at 17:01,',
      () {
        late ResumeWorld first;
        late _Agent agent;

        setUpAll(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-stop-restart');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await firstTryBegins(first, agent);
        });

        group(
          'when you press its stop button at 17:01:15, its transcript telling the interrupt, and the server restarts at 17:02, before hc tells its agent at rest,',
          () {
            late ResumeWorld world;
            late List<ChatItem> page;

            setUpAll(() async {
              first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
              await first.chats.agents.interrupt(agent.agentId);
              await first.writes(agent.path, [
                claudeInterrupt(
                  'stopped',
                  DateTime.utc(2026, 11, 20, 17, 1, 16),
                ),
              ]);
              await first.readThrough(agent.chatId, agent.path);
              first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
              await first.close();
              world = await ResumeWorld.start(
                builder,
                clock: first.clock,
                core: first.chats.core,
                terminals: first.chats.terminals,
              );
              await world.readThrough(agent.chatId, agent.path);
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test(
              'then its page holds its one line, ended at 17:01:15, interrupted, of 1 try, and no run starts again.',
              () {
                expect(
                  [
                    for (final line in linesIn(page))
                      (line?.endedAt, line?.endedFor, line?.tries),
                  ],
                  [
                    (
                      DateTime.utc(2026, 11, 20, 17, 1, 15),
                      LostConnectionEnd.interrupted,
                      1,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try due at 17:01, as the server stopped at 17:00:30,',
      () {
        late ResumeWorld first;
        late _Agent agent;

        setUpAll(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await first.idleAgent('lost-restart-pause');
          await stopsAt1700(
            first,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
          await first.readThrough(agent.chatId, agent.path);
          first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
          await first.close();
        });

        group(
          'when the server starts again at 17:05 on an hc that keeps its terminal finished for the reason host_shutdown, '
          'and its try resumes its agent from the restart\'s pause,',
          () {
            late ResumeWorld world;
            late List<ChatItem> page;

            setUpAll(() async {
              first.chats.terminals.finishedAway(
                agent.agentId,
                reason: 'host_shutdown',
              );
              first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
              world = await ResumeWorld.start(
                builder,
                clock: first.clock,
                core: first.chats.core,
                terminals: first.chats.terminals,
              );
              await until(
                () =>
                    world.chats.core.calls
                        .where(
                          (call) =>
                              call.$1 == 'terminal.run' &&
                              (call.$2['labels'] as Map?)?['ruddr.chat'] ==
                                  '${agent.chatId}',
                        )
                        .length ==
                    2,
                what: 'its resume',
              );
              page = (await world.chats.streams.page(agent.chatId)).items;
            });

            test('then its page holds its one line, from 17:00, going on.', () {
              expect(
                [
                  for (final line in linesIn(page))
                    (line?.since, line?.endedAt, line?.endedFor),
                ],
                [(DateTime.utc(2026, 11, 20, 17), null, null)],
              );
            });
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try due at 17:01,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('lost-first-wait');
          await stopsAt1700(
            world,
            agent,
            prompt: 'Run the server\'s suite.',
            saying: 'Running the suite.',
            words: 'API Error: Can\'t reach the API server (EAI_AGAIN)',
            error: 'server_error',
            apiError: 'connection_failed',
          );
        });

        test(
          'when you send "Check only the parser." at 17:00:30, and it gets through, its reply at 17:00:35 and its turn\'s end at 17:00:40, '
          'then its page\'s line ends at 17:00:40, back, of no try, back on none.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await queues(world, agent, 'Check only the parser.');
            await world.writes(agent.path, [
              claudePrompt(
                'sent',
                'Check only the parser.',
                DateTime.utc(2026, 11, 20, 17, 0, 30),
              ),
              claudeReply(
                'parser',
                'The parser passes.',
                DateTime.utc(2026, 11, 20, 17, 0, 35),
                tokens: 2000,
              ),
              claudeTurnEnd(
                'sent-end',
                DateTime.utc(2026, 11, 20, 17, 0, 40),
              ),
            ]);
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (
                    line?.endedAt,
                    line?.endedFor,
                    line?.tries,
                    line?.backAt,
                    line?.backOn,
                  ),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 0, 40),
                  LostConnectionEnd.back,
                  0,
                  null,
                  null,
                ),
              ],
            );
          },
        );

        test(
          'when you send "Check only the parser." at 17:00:30, and stop its turn at 17:00:40, its transcript telling the interrupt at 17:00:41, '
          'then its page\'s line ends at 17:00:40, interrupted, of no try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await queues(world, agent, 'Check only the parser.');
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudePrompt(
                'sent',
                'Check only the parser.',
                DateTime.utc(2026, 11, 20, 17, 0, 30),
              ),
            ]);
            await until(
              () =>
                  world.chats.agents
                      .recordOf(agent.chatId)
                      ?.liveTerminal
                      ?.begunAt ==
                  DateTime.utc(2026, 11, 20, 17, 0, 30),
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 40));
            await world.chats.agents.interrupt(agent.agentId);
            await world.writes(agent.path, [
              claudeInterrupt('stopped', DateTime.utc(2026, 11, 20, 17, 0, 41)),
            ]);
            await world.status(agent.agentId, 'idle');
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 0, 40),
                  LostConnectionEnd.interrupted,
                  0,
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Codex agent whose turn ended on a lost connection at 17:00, its first try begun at 17:01,',
      () {
        late ResumeWorld world;
        late _Agent agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent(
            'codex-lost-interrupted',
            kind: AgentKind.codex,
          );
          await world.writes(agent.path, [
            codexFailedEnd(
              DateTime.utc(2026, 11, 20, 17),
              'response_stream_disconnected',
              message: 'stream disconnected before completion',
            ),
          ]);
          await until(
            () => world.chats.agents.lostConnectionOf(agent.chatId) != null,
          );
          world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
          await until(
            () => world.typedInto(agent.agentId).contains(resumeNote),
          );
          await world.status(agent.agentId, 'working');
          await world.writes(agent.path, [
            codexPrompt('n1', resumeNote, DateTime.utc(2026, 11, 20, 17, 1)),
          ]);
          await until(
            () =>
                world.chats.agents
                    .recordOf(agent.chatId)
                    ?.liveTerminal
                    ?.begunAt ==
                DateTime.utc(2026, 11, 20, 17, 1),
          );
        });

        test(
          'when you press Escape at 17:01:15, its transcript telling its turn aborted, '
          'then its page\'s line ends at 17:01:15, interrupted, of 1 try.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1, 15));
            await world.writes(agent.path, [
              codexTurnAborted(DateTime.utc(2026, 11, 20, 17, 1, 15)),
            ]);
            await until(
              () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
            );
            final page = (await world.chats.streams.page(agent.chatId)).items;

            expect(
              [
                for (final line in linesIn(page))
                  (line?.endedAt, line?.endedFor, line?.tries),
              ],
              [
                (
                  DateTime.utc(2026, 11, 20, 17, 1, 15),
                  LostConnectionEnd.interrupted,
                  1,
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a chat of 25 turns whose map was cut through its connection error at 17:00, before that error\'s run was recorded,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(
            builder,
            now: () => DateTime.utc(2026, 11, 20, 16),
            recordedLines: (chatId) =>
                world.agents.lostConnectionLinesOf(chatId),
          );
          final agent = await world.launch();
          chatId = agent.chatId;
          final began = DateTime.utc(2026, 11, 20, 16);
          await world.recordFor(agent, [
            for (var turn = 0; turn < 25; turn++) ...[
              claudePrompt(
                'p$turn',
                'Check case $turn.',
                began.add(Duration(minutes: turn)),
              ),
              claudeReply(
                'r$turn',
                'Case $turn passed.',
                began.add(Duration(minutes: turn, seconds: 10)),
                tokens: 2000,
              ),
              claudeTurnEnd(
                'e$turn',
                began.add(Duration(minutes: turn, seconds: 20)),
              ),
            ],
            claudePrompt(
              'p-lost',
              'Check the full suite.',
              DateTime.utc(2026, 11, 20, 17),
            ),
            claudeApiError(
              'e-lost',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 17),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ], session: 'cut-before-run');
          await world.streams.map(chatId);
        });

        group('when its run is recorded and its map read again,', () {
          late ChatMap map;

          setUpAll(() async {
            await world.agents.keepLostConnection(
              ChatLostConnection(
                chatId: chatId,
                cause: InterruptionCause.connection,
                since: DateTime.utc(2026, 11, 20, 17),
                tries: 0,
                words: 'API Error: Connection refused',
              ),
            );
            map = await world.streams.map(chatId);
          });

          test(
            'then its stretches count the 51 messages its pages draw, the error left out.',
            () {
              expect(
                map.stretches.fold(0, (sum, stretch) => sum + stretch.messages),
                51,
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
