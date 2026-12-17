import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// Every agent's login, read as Claude's is (S384; agents.md, Auto resume,
/// the login; other-agents.md, Version, log in): each agent's own read of
/// its login with no session, Grok's `whoami`, Codex's `login status` and
/// Antigravity's `usage`, is read once a day and at a login's stop, so a
/// stop on a login that still works relaunches its chat with no check, and
/// a login that works again brings its chats back with no file of its
/// changed. hc's word that an agent is blocked on its sign-in is its login's
/// stop, as Antigravity's start logged out has it, writing no conversation.
/// Grok's and Antigravity's reads play their kits' recordings; Codex's is a
/// stand-in that answers in the words Codex 0.169 printed (S384's probe).
void main() {
  withServerpod('Every agent\'s login', (builder, _) {
    /// Each agent's login's status as the server reads it through its own
    /// part, its program the one [logins] gives its kind; closed after the
    /// group (mechanics only).
    Future<LoginStatus?> Function(
      AgentKind vendor, {
      String? file,
      String? token,
    })
    statusFrom(Map<AgentKind, List<String>> logins) {
      final accounts = ProviderAccounts(logins: logins);
      addTearDown(accounts.close);
      return accounts.loginStatus;
    }

    /// The terminals [world]'s hc was asked to end, in order (mechanics
    /// only).
    List<String> endedIn(ResumeWorld world) => [
      for (final (method, params) in world.chats.core.calls)
        if (method == 'terminal.kill') params['terminal']! as String,
    ];

    /// [agent] of [world], a Grok chat's, blocked on its sign-in as hc
    /// reports it, its transcript then stopping on its login as Grok's kit
    /// recorded it (mechanics only).
    Future<void> grokStopsOnSignIn(
      ResumeWorld world,
      ({String agentId, int chatId, String path}) agent,
    ) async {
      world.chats.terminals.status(
        agent.agentId,
        'blocked',
        kind: 'auth',
        msg: 'Sign in to Grok',
      );
      await world.chats.agents.until(
        agent.chatId,
        (record) => record.liveTerminal?.status == AgentState.blocked,
      );
      await world.writes(
        agent.path,
        Kit.named('grok').lines('transcripts/login.jsonl'),
      );
      await until(() => world.interruptionOf(agent.chatId) != null);
    }

    /// Waits for chat [chatId]'s relaunch, then has it report in at rest on
    /// session [session], its transcript [path], from [source], as the
    /// server's mirror labels a Grok terminal, and waits for the resume
    /// note to go into it: the relaunch's terminal (mechanics only).
    Future<String> grokBack(
      ResumeWorld world,
      int chatId, {
      required String session,
      required String path,
    }) async {
      await until(
        () => world.runsFor(chatId).length == 2,
        what: 'its relaunch',
      );
      final back = world.latestTerminalOf(chatId);
      await world.chats.labelSession(
        back,
        sessionId: session,
        path: path,
        source: 'startup',
      );
      await world.status(back, 'idle');
      await until(
        () => world.typedInto(back).contains(resumeNote),
        what: 'the resume note on its new process',
      );
      return back;
    }

    group(
      'Given a Grok agent of a project at rest on Dec 17 at 06:08:42, its session never made, its login\'s file not there, and Grok\'s whoami answering as its kit recorded it logged in,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {
              AgentKind.grok: '${(await scratchFolder()).path}/auth.json',
            },
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loginStatus: statusFrom({
              AgentKind.grok: Player(
                Kit.named('grok'),
              ).program('login/logged_in.jsonl'),
            }),
          );
          agent = await world.idleAgent('s384-grok', kind: AgentKind.grok);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        group(
          'when hc holds it blocked on its sign-in, its recorded transcript stopping on its login, the clock comes to 06:09:15, and its new process reports in at rest,',
          () {
            late String back;

            setUpAll(() async {
              await grokStopsOnSignIn(world, agent);
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 9, 15));
              back = await grokBack(
                world,
                agent.chatId,
                session: 's384-grok',
                path: agent.path,
              );
            });

            test(
              'then its process comes back, its sign-in\'s process ended.',
              () {
                expect(
                  [world.runsFor(agent.chatId).length, endedIn(world)],
                  [
                    2,
                    [agent.agentId],
                  ],
                );
              },
            );

            test(
              'then "Continue where you stopped." goes into its new process alone, as at any login\'s stop, its agent having had no turn before it (the coordinator\'s answer 2 on S384).',
              () {
                expect(
                  [
                    world.typedInto(agent.agentId).contains(resumeNote),
                    world.typedInto(back),
                  ],
                  [
                    false,
                    [resumeNote],
                  ],
                );
              },
            );

            test('then no check opens.', () {
              expect(world.decisions!.decisionIn(projectId, 'login/c1'), null);
            });
          },
        );
      },
    );

    group(
      'Given a Grok agent of a project at rest on Dec 17 at 06:08:42, its session never made, its login\'s file not there, and Grok\'s whoami answering as its kit recorded it logged out,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;
        var whoami = 'login/logged_out.jsonl';

        setUpAll(() async {
          final player = Player(Kit.named('grok'));
          final loggedIn = statusFrom({
            AgentKind.grok: player.program('login/logged_in.jsonl'),
          });
          final loggedOut = statusFrom({
            AgentKind.grok: player.program('login/logged_out.jsonl'),
          });
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {
              AgentKind.grok: '${(await scratchFolder()).path}/auth.json',
            },
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loginStatus: (vendor, {file, token}) =>
                (whoami == 'login/logged_in.jsonl' ? loggedIn : loggedOut)(
                  vendor,
                  file: file,
                  token: token,
                ),
          );
          agent = await world.idleAgent('s384-grok-day', kind: AgentKind.grok);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        group(
          'when hc holds it blocked on its sign-in, its recorded transcript stopping on its login,',
          () {
            setUpAll(() async {
              await grokStopsOnSignIn(world, agent);
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1') != null,
                what: 'its check',
              );
            });

            test(
              'then "Log Grok in" waits for you in its chat, its agent waiting on it.',
              () {
                final check = world.decisions!.decisionIn(
                  projectId,
                  'login/c1',
                );

                expect(
                  (
                    check?.question,
                    check?.state,
                    world.interruptionOf(agent.chatId)?.checkId,
                  ),
                  ('Log Grok in', DecisionState.waiting, check?.id),
                );
              },
            );

            group(
              'and whoami then answers as its kit recorded it logged in, its login\'s file still not there, the day\'s read comes on Dec 18 at 06:08:42, and its new process reports in at rest,',
              () {
                setUpAll(() async {
                  whoami = 'login/logged_in.jsonl';
                  world.clock.moveTo(DateTime.utc(2026, 12, 18, 6, 8, 42));
                  await grokBack(
                    world,
                    agent.chatId,
                    session: 's384-grok-day',
                    path: agent.path,
                  );
                  await until(
                    () =>
                        world.decisions!
                            .decisionIn(projectId, 'login/c1')
                            ?.state ==
                        DecisionState.settled,
                    what: 'its check settled',
                  );
                });

                test(
                  'then its process comes back, its sign-in\'s process ended.',
                  () {
                    expect(
                      [world.runsFor(agent.chatId).length, endedIn(world)],
                      [
                        2,
                        [agent.agentId],
                      ],
                    );
                  },
                );

                test('then its check is settled.', () {
                  expect(
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                    DecisionState.settled,
                  );
                });
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex agent of a project at work on gpt-6-luna at medium effort, on Dec 8 at 12:00, and Codex\'s login status saying "Logged in using ChatGPT",',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 8, 12)),
            checks: true,
            loginStatus: statusFrom({
              AgentKind.codex: [
                '/bin/sh',
                '-c',
                'echo "Logged in using ChatGPT" >&2',
              ],
            }),
          );
          agent = await world.idleAgent(
            's384-codex',
            kind: AgentKind.codex,
            model: 'gpt-6-luna',
            effort: 'medium',
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await world.status(agent.agentId, 'working');
        });

        group(
          'when its turn stops on a login its API refused, with a 401, hc saying it\'s blocked, and its new process reports in at rest,',
          () {
            late List<List<String>> runs;
            late String back;

            setUpAll(() async {
              await world.writes(agent.path, [
                codexFailedEnd(DateTime.utc(2026, 12, 8, 12), {
                  'http_connection_failed': {'http_status_code': 401},
                }),
              ]);
              await world.status(agent.agentId, 'blocked');
              await until(
                () => world.runsFor(agent.chatId).length == 2,
                what: 'its relaunch',
              );
              runs = world.runsFor(agent.chatId);
              back = world.latestTerminalOf(agent.chatId);
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).contains(resumeNote),
                what: 'the resume note on its new process',
              );
            });

            test(
              'then its process comes back resuming its session on gpt-6-luna at medium effort.',
              () {
                expect(
                  [
                    runs.last,
                    runs.last.skipWhile((word) => word != 'resume').take(2),
                  ],
                  [
                    containsAllInOrder([
                      '-m',
                      'gpt-6-luna',
                      '-c',
                      'model_reasoning_effort=medium',
                    ]),
                    ['resume', 's384-codex'],
                  ],
                );
              },
            );

            test(
              'then "Continue where you stopped." goes into its new process alone.',
              () {
                expect(
                  [world.typedInto(back), world.typedInto(agent.agentId)],
                  [
                    [resumeNote],
                    isEmpty,
                  ],
                );
              },
            );

            test('then no check opens.', () {
              expect(world.decisions!.decisionIn(projectId, 'login/c1'), null);
            });
          },
        );
      },
    );

    group(
      'Given an Antigravity agent of a project launched now, its login\'s file not there, and its usage answering as its kit recorded it logged out while that file isn\'t there, and logged in once it is,',
      () {
        late ResumeWorld world;
        late ({String id, int chatId}) agent;
        late String login;
        late int projectId;
        late DateTime launchedAt;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/antigravity-oauth-token';
          final player = Player(Kit.named('antigravity'));
          final loggedIn = statusFrom({
            AgentKind.antigravity: player.program('usage/logged_in.jsonl'),
          });
          final loggedOut = statusFrom({
            AgentKind.antigravity: player.program('usage/logged_out.jsonl'),
          });
          // hc dates its words by this machine's clock, so the test's
          // starts there.
          launchedAt = DateTime.now().toUtc();
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(launchedAt),
            checks: true,
            loginFiles: {AgentKind.antigravity: login},
            loginStatus: (vendor, {file, token}) =>
                (File(login).existsSync() ? loggedIn : loggedOut)(
                  vendor,
                  file: file,
                  token: token,
                ),
          );
          final launched = await world.chats.launch(
            kind: AgentKind.antigravity,
          );
          agent = (id: launched.id, chatId: launched.chatId);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        group(
          'when hc holds it blocked on its sign-in, "Sign in required", as agy 1.5.26 logged out is at once,',
          () {
            late DateTime? blockedAt;

            setUpAll(() async {
              world.chats.terminals.status(
                agent.id,
                'blocked',
                kind: 'auth',
                msg: 'Sign in required',
              );
              await until(
                () => world.interruptionOf(agent.chatId)?.checkId != null,
                what: 'its stop holding its check',
              );
              blockedAt = world.chats.agents
                  .recordOf(agent.chatId)
                  ?.liveTerminal
                  ?.blockedAt;
            });

            test(
              'then its turn stops on its login as that block began, with no next try but your check.',
              () {
                final interruption = world.interruptionOf(agent.chatId);

                expect(
                  (
                    interruption?.cause,
                    interruption?.lastAt,
                    interruption?.nextTryAt,
                    blockedAt != null,
                  ),
                  (InterruptionCause.login, blockedAt, null, true),
                );
              },
            );

            test('then "Log Antigravity in" waits for you in its chat.', () {
              final check = world.decisions!.decisionIn(projectId, 'login/c1');

              expect(
                (check?.question, check?.state, check?.chatId),
                ('Log Antigravity in', DecisionState.waiting, agent.chatId),
              );
            });

            group(
              'and its login\'s file is then written 30 minutes after its launch, the clock comes 30 seconds later, and its new process reports in at rest,',
              () {
                late String back;

                setUpAll(() async {
                  final written = launchedAt.add(const Duration(minutes: 30));
                  world.clock.moveTo(written);
                  await File(login).writeAsString('made-up');
                  world.clock.moveTo(
                    written.add(const Duration(seconds: 30)),
                  );
                  await until(
                    () => world.runsFor(agent.chatId).length == 2,
                    what: 'its relaunch',
                  );
                  back = world.latestTerminalOf(agent.chatId);
                  await world.status(back, 'idle');
                  await until(
                    () => world.typedInto(back).contains(resumeNote),
                    what: 'the resume note on its new process',
                  );
                  await until(
                    () =>
                        world.decisions!
                            .decisionIn(projectId, 'login/c1')
                            ?.state ==
                        DecisionState.settled,
                    what: 'its check settled',
                  );
                });

                test(
                  'then "Continue where you stopped." goes into its new process alone, as at any login\'s stop (the coordinator\'s answer 2 on S384).',
                  () {
                    expect(
                      [
                        world.typedInto(agent.id).contains(resumeNote),
                        world.typedInto(back),
                      ],
                      [
                        false,
                        [resumeNote],
                      ],
                    );
                  },
                );

                test(
                  'then its process comes back, its sign-in\'s process ended.',
                  () {
                    expect(
                      [world.runsFor(agent.chatId).length, endedIn(world)],
                      [
                        2,
                        [agent.id],
                      ],
                    );
                  },
                );

                test('then its check is settled.', () {
                  expect(
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                    DecisionState.settled,
                  );
                });
              },
            );
          },
        );
      },
    );

    group(
      'Given an Antigravity agent of a project launched now, its usage answering as its kit recorded it logged out, and hc holding it blocked on its own question, which its record has read,',
      () {
        late ResumeWorld world;
        late ({String id, int chatId}) agent;
        late int projectId;

        setUpAll(() async {
          final player = Player(Kit.named('antigravity'));
          // hc dates its words by this machine's clock, so the test's
          // starts there.
          final at = DateTime.now().toUtc();
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            checks: true,
            loginStatus: statusFrom({
              AgentKind.antigravity: player.program('usage/logged_out.jsonl'),
            }),
          );
          final launched = await world.chats.launch(
            kind: AgentKind.antigravity,
          );
          agent = (id: launched.id, chatId: launched.chatId);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          world.chats.terminals.status(
            agent.id,
            'blocked',
            kind: 'question',
            since: at,
          );
          await world.chats.agents.until(
            agent.chatId,
            (record) =>
                record.liveTerminal?.status == AgentState.blocked &&
                record.liveTerminal?.blockLooked == true,
          );
        });

        group(
          'when hc\'s block on it turns to its sign-in, "Sign in required",',
          () {
            setUpAll(() async {
              world.chats.terminals.status(
                agent.id,
                'blocked',
                kind: 'auth',
                msg: 'Sign in required',
              );
              // hc's change alone tells it, well before any later move of
              // its record would read it (one came 46 s on before S384's
              // round 2).
              await until(
                () => world.interruptionOf(agent.chatId)?.checkId != null,
                what: 'its stop holding its check, from hc\'s change alone',
                within: const Duration(seconds: 12),
              );
            });

            test(
              'then its turn stops on its login, and "Log Antigravity in" waits for you in its chat.',
              () {
                final check = world.decisions!.decisionIn(
                  projectId,
                  'login/c1',
                );

                expect(
                  (
                    world.interruptionOf(agent.chatId)?.cause,
                    check?.question,
                    check?.state,
                  ),
                  (
                    InterruptionCause.login,
                    'Log Antigravity in',
                    DecisionState.waiting,
                  ),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex agent of a project at rest, kept by a server that read no login\'s status and stopped on Dec 7 at 12:00, and Codex\'s login status saying "Not logged in",',
      () {
        late ResumeWorld first;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
          );
          agent = await first.idleAgent(
            's384-codex-start',
            kind: AgentKind.codex,
          );
          projectId = first.chats.agents.chat(agent.chatId)!.projectId!;
          await first.close();
        });

        group('when the server starts again at 12:05,', () {
          late ResumeWorld world;

          setUpAll(() async {
            first.clock.moveTo(DateTime.utc(2026, 12, 7, 12, 5));
            world = await ResumeWorld.start(
              builder,
              clock: first.clock,
              checks: true,
              core: first.chats.core,
              terminals: first.chats.terminals,
              loginStatus: statusFrom({
                AgentKind.codex: [
                  '/bin/sh',
                  '-c',
                  'echo "Not logged in" >&2; exit 1',
                ],
              }),
            );
            await until(
              () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
              what: 'its check',
            );
          });

          test('then "Log Codex in" waits for you in its chat.', () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');

            expect(
              (check?.question, check?.state, check?.chatId),
              ('Log Codex in', DecisionState.waiting, agent.chatId),
            );
          });
        });
      },
    );

    group(
      'Given a Codex agent of a project at rest on Dec 7 at 12:00, and Codex\'s login status saying "Not logged in",',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginStatus: statusFrom({
              AgentKind.codex: [
                '/bin/sh',
                '-c',
                'echo "Not logged in" >&2; exit 1',
              ],
            }),
          );
          agent = await world.idleAgent(
            's384-codex-day',
            kind: AgentKind.codex,
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        group('when the day\'s read comes on Dec 8 at 12:00,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 12, 8, 12));
            await until(
              () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
              what: 'its check',
            );
          });

          test(
            'then "Log Codex in" waits for you in its chat, its agent stopped by nothing.',
            () {
              final check = world.decisions!.decisionIn(projectId, 'login/c1');

              expect(
                (
                  check?.question,
                  check?.state,
                  check?.chatId,
                  world.interruptionOf(agent.chatId),
                ),
                ('Log Codex in', DecisionState.waiting, agent.chatId, null),
              );
            },
          );
        });
      },
    );

    group(
      'Given an Antigravity agent of a project at rest, kept by a server that read no login\'s status and stopped on Dec 7 at 12:00, and its usage answering as its kit recorded it logged out,',
      () {
        late ResumeWorld first;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
          );
          agent = await first.idleAgent(
            's384-antigravity-start',
            kind: AgentKind.antigravity,
          );
          projectId = first.chats.agents.chat(agent.chatId)!.projectId!;
          await first.close();
        });

        group('when the server starts again at 12:05,', () {
          late ResumeWorld world;

          setUpAll(() async {
            first.clock.moveTo(DateTime.utc(2026, 12, 7, 12, 5));
            world = await ResumeWorld.start(
              builder,
              clock: first.clock,
              checks: true,
              core: first.chats.core,
              terminals: first.chats.terminals,
              loginStatus: statusFrom({
                AgentKind.antigravity: Player(
                  Kit.named('antigravity'),
                ).program('usage/logged_out.jsonl'),
              }),
            );
            await until(
              () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
              what: 'its check',
            );
          });

          test('then "Log Antigravity in" waits for you in its chat.', () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');

            expect(
              (check?.question, check?.state, check?.chatId),
              ('Log Antigravity in', DecisionState.waiting, agent.chatId),
            );
          });
        });
      },
    );

    group(
      'Given an Antigravity agent of a project at rest on Dec 7 at 12:00, and its usage answering as its kit recorded it logged out,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginStatus: statusFrom({
              AgentKind.antigravity: Player(
                Kit.named('antigravity'),
              ).program('usage/logged_out.jsonl'),
            }),
          );
          agent = await world.idleAgent(
            's384-antigravity-day',
            kind: AgentKind.antigravity,
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        group('when the day\'s read comes on Dec 8 at 12:00,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 12, 8, 12));
            await until(
              () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
              what: 'its check',
            );
          });

          test(
            'then "Log Antigravity in" waits for you in its chat, its agent stopped by nothing.',
            () {
              final check = world.decisions!.decisionIn(projectId, 'login/c1');

              expect(
                (
                  check?.question,
                  check?.state,
                  check?.chatId,
                  world.interruptionOf(agent.chatId),
                ),
                (
                  'Log Antigravity in',
                  DecisionState.waiting,
                  agent.chatId,
                  null,
                ),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
